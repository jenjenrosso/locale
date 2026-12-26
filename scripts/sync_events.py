#!/usr/bin/env python3
"""
Locale — Günlük Etkinlik Senkronizasyon Betiği.

Desteklenen kaynaklar (öncelik sırası):
  1. belediye    — Çanakkale Belediyesi aylık kültür-sanat programları (HTML)
  2. comu        — ÇOMÜ duyurular (HTML + etkinlik anahtar kelime filtresi)
  3. enjoyvent   — Enjoyvent Public API (JSON, anahtarsız, çok şehirli)
  4. etkinlikio  — Etkinlik.io RSS (XML, anahtarsız, çok şehirli)

Kullanım:
  python scripts/sync_events.py --dry-run --output /tmp/events.json
  python scripts/sync_events.py --city canakkale --sources enjoyvent,etkinlikio
"""

from __future__ import annotations

import argparse
import dataclasses
import datetime as dt
import email.utils
import html
import json
import os
import pathlib
import re
import sys
import time
import unicodedata
import urllib.parse
import xml.etree.ElementTree as ET
from typing import Any
from zoneinfo import ZoneInfo

import requests
from bs4 import BeautifulSoup

TR_TZ = ZoneInfo("Europe/Istanbul")
UTC_TZ = dt.timezone.utc

USER_AGENT = (
    "LocaleEventSync/1.0 (+https://github.com/jenjenrosso/locale; "
    "contact: mskaraoglu@wensyslab.com)"
)

SOURCE_PRIORITY = {
    "belediye": 1,
    "comu": 2,
    "biletimgo": 3,
    "enjoyvent": 4,
    "bilettakvimi": 5,
    "etkinlikio": 6,
}

TR_MONTHS = {
    "ocak": 1,
    "subat": 2,
    "şubat": 2,
    "mart": 3,
    "nisan": 4,
    "mayis": 5,
    "mayıs": 5,
    "haziran": 6,
    "temmuz": 7,
    "agustos": 8,
    "ağustos": 8,
    "eylul": 9,
    "eylül": 9,
    "ekim": 10,
    "kasim": 11,
    "kasım": 11,
    "aralik": 12,
    "aralık": 12,
}

COMU_EVENT_KEYWORDS = (
    "etkinlik",
    "sergi",
    "konser",
    "tiyatro",
    "panel",
    "konferans",
    "atölye",
    "atolye",
    "sempozyum",
    "festival",
    "dinleti",
    "söyleşi",
    "soylesi",
    "şenlik",
    "senlik",
    "turnuva",
    "gösteri",
    "gosteri",
    "resital",
)


@dataclasses.dataclass
class SyncedEvent:
    source: str
    business_key: str
    city_id: str
    district: str
    title: str
    description: str
    event_start_at: dt.datetime  # UTC
    expires_at: dt.datetime  # UTC
    source_url: str
    source_label: str
    price_type: str  # 'free' | 'paid'
    price_text: str
    location_name: str
    location_maps_url: str
    image_url: str | None = None
    ticket_url: str | None = None

    def to_post_payload(self, business_id: str) -> dict[str, Any]:
        meta: dict[str, Any] = {
            "price_type": self.price_type,
            "price_text": self.price_text,
            "location_name": self.location_name,
            "location_maps_url": self.location_maps_url,
            "source_url": self.source_url,
            "source_name": self.source_label,
        }
        if self.ticket_url:
            meta["ticket_url"] = self.ticket_url
        return {
            "business_id": business_id,
            "city_id": self.city_id,
            "district": self.district,
            "type": "event",
            "title": self.title,
            "description": self.description,
            "image_url": self.image_url,
            "status": "active",
            "starts_at": dt.datetime.now(UTC_TZ).isoformat(),
            "expires_at": self.expires_at.astimezone(UTC_TZ).isoformat(),
            "event_start_at": self.event_start_at.astimezone(UTC_TZ).isoformat(),
            "meta": meta,
        }


# ---------------------------------------------------------------------------
# Normalizasyon ve Doğrulama Yardımcıları
# ---------------------------------------------------------------------------

def clean_whitespace(text: str) -> str:
    return re.sub(r"\s+", " ", html.unescape(text or "")).strip()


def normalize_tr_key(text: str) -> str:
    text = (text or "").lower().strip()
    replacements = {
        "ç": "c",
        "ğ": "g",
        "ı": "i",
        "i̇": "i",
        "ö": "o",
        "ş": "s",
        "ü": "u",
    }
    for src, dst in replacements.items():
        text = text.replace(src, dst)
    text = unicodedata.normalize("NFKD", text)
    text = "".join(ch for ch in text if not unicodedata.combining(ch))
    return re.sub(r"[^a-z0-9]+", " ", text).strip()


def slugify(text: str, max_len: int = 48) -> str:
    slug = normalize_tr_key(text).replace(" ", "-")
    return slug[:max_len].strip("-") or "etkinlik"


def clamp_title(title: str) -> str:
    cleaned = clean_whitespace(title)
    if len(cleaned) <= 80:
        return cleaned
    return cleaned[:77].rstrip(" ,;:-") + "..."


def build_attributed_description(
    body: str,
    source_label: str,
    source_url: str,
) -> str:
    attribution = f"\n\nKaynak: {source_label} — {source_url}"
    max_body = max(10, 2000 - len(attribution))
    cleaned_body = clean_whitespace(body)
    if len(cleaned_body) < 10:
        cleaned_body = f"{source_label} tarafından duyurulan etkinlik."
    if len(cleaned_body) > max_body:
        cleaned_body = cleaned_body[: max_body - 3].rstrip() + "..."
    return cleaned_body + attribution


def sanitize_image_url(url: str | None) -> str | None:
    if not url:
        return None
    u = url.strip()
    if not (u.startswith("https://") or u.startswith("http://")):
        return None
    # Flutter Android'de eski cihazlarda .avif çözme hatasını önlemek için atlanır.
    parsed_path = urllib.parse.urlparse(u).path.lower()
    if parsed_path.endswith(".avif"):
        return None
    return u


def resolve_district(
    city_cfg: dict[str, Any],
    *hints: str | None,
) -> str:
    districts: list[str] = city_cfg["districts"]
    keyword_map: dict[str, str] = city_cfg.get("venue_district_keywords", {})

    combined = " ".join((h or "") for h in hints).lower()
    for kw, dist in keyword_map.items():
        if kw.lower() in combined and dist in districts:
            return dist

    for h in hints:
        if not h:
            continue
        for dist in districts:
            if normalize_tr_key(h) == normalize_tr_key(dist):
                return dist

    return city_cfg["default_district"]


def build_maps_url(
    location_name: str,
    city_name: str,
    lat: float | None = None,
    lon: float | None = None,
) -> str:
    if lat is not None and lon is not None:
        return f"https://maps.google.com/?q={lat},{lon}"
    query = urllib.parse.quote_plus(f"{location_name}, {city_name}".strip(", "))
    return f"https://www.google.com/maps/search/?api=1&query={query}"


def is_within_sync_window(
    event_start_utc: dt.datetime,
    now_utc: dt.datetime | None = None,
) -> bool:
    now = now_utc or dt.datetime.now(UTC_TZ)
    # 001_initial_schema.sql trigger'ı 90 günden ilerisini reddeder; 89 gün güvenli tampon.
    return now < event_start_utc <= now + dt.timedelta(days=89)


def parse_turkish_date_time(
    text: str,
    default_year: int | None = None,
) -> dt.datetime | None:
    """
    "18 Aralık 2026 20:00", "18.12.2026 Saat: 19.30" veya "22 Aralık" gibi
    Türkçe tarih ifadelerini UTC `datetime` nesnesine çevirir.
    """
    if not text:
        return None
    now_tr = dt.datetime.now(TR_TZ)
    year_fallback = default_year or now_tr.year
    lower = text.lower()

    hour, minute = 19, 0
    time_match = re.search(r"\b([01]?\d|2[0-3])[:.]([0-5]\d)\b", lower)
    if time_match:
        hour, minute = int(time_match.group(1)), int(time_match.group(2))

    # 1) "18 Aralık 2026", "18 Aralık" veya "1Aralık 2026"
    month_pattern = "|".join(TR_MONTHS.keys())
    m = re.search(
        rf"\b(\d{{1,2}})\s*({month_pattern})(?:\s+(\d{{4}}))?\b",
        lower,
    )
    if m:
        day = int(m.group(1))
        month = TR_MONTHS[m.group(2)]
        year = int(m.group(3)) if m.group(3) else year_fallback
        try:
            tr_dt = dt.datetime(year, month, day, hour, minute, tzinfo=TR_TZ)
            # Yıl verilmemişse ve tarih >30 gün geçmişteyse sonraki yıla sar.
            if not m.group(3) and tr_dt < now_tr - dt.timedelta(days=30):
                tr_dt = tr_dt.replace(year=year + 1)
            return tr_dt.astimezone(UTC_TZ)
        except ValueError:
            return None

    # 2) "18.12.2026" veya "18/12/2026"
    m2 = re.search(r"\b(\d{1,2})[./](\d{1,2})[./](\d{4})\b", lower)
    if m2:
        day, month, year = int(m2.group(1)), int(m2.group(2)), int(m2.group(3))
        try:
            return dt.datetime(year, month, day, hour, minute, tzinfo=TR_TZ).astimezone(UTC_TZ)
        except ValueError:
            return None

    return None


def http_get_with_retry(
    session: requests.Session,
    url: str,
    *,
    params: dict[str, Any] | None = None,
    timeout: int = 20,
    retries: int = 3,
) -> requests.Response:
    last_exc: Exception | None = None
    for attempt in range(1, retries + 1):
        try:
            resp = session.get(url, params=params, timeout=timeout)
            if resp.status_code == 429:
                wait = int(resp.headers.get("Retry-After", "3"))
                time.sleep(min(wait, 15))
                continue
            resp.raise_for_status()
            return resp
        except Exception as exc:
            last_exc = exc
            if attempt < retries:
                time.sleep(attempt * 1.5)
    assert last_exc is not None
    raise last_exc


# ---------------------------------------------------------------------------
# Kaynak Adaptörleri
# ---------------------------------------------------------------------------

def parse_enjoyvent_event(
    item: dict[str, Any],
    detail: dict[str, Any] | None,
    city_id: str,
    city_cfg: dict[str, Any],
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    """Enjoyvent Public API event objesini (çoklu seans dahil) SyncedEvent listesine çevirir."""
    results: list[SyncedEvent] = []
    title = clamp_title(item.get("title") or "")
    if len(title) < 3:
        return results

    event_url = (item.get("url") or "").strip()
    if not event_url:
        slug = item.get("slug") or item.get("id")
        event_url = f"https://enjoyvent.com/etkinlik/{slug}"

    categories = [
        clean_whitespace(c.get("title") or "")
        for c in (item.get("categories") or [])
        if isinstance(c, dict) and c.get("title")
    ]
    cat_prefix = f"Kategori: {', '.join(categories[:2])}. " if categories else ""

    raw_desc = ""
    if detail and isinstance(detail.get("description"), str):
        raw_desc = BeautifulSoup(detail["description"], "html.parser").get_text(" ")

    image_url = sanitize_image_url(item.get("image_url"))

    sessions = item.get("sessions") or []
    if not sessions and item.get("starts_at"):
        sessions = [{"starts_at": item["starts_at"], "ends_at": item.get("ends_at")}]

    for sess in sessions:
        starts_raw = sess.get("starts_at")
        if not starts_raw:
            continue
        try:
            start_dt = dt.datetime.fromisoformat(starts_raw).astimezone(UTC_TZ)
        except ValueError:
            continue
        if not is_within_sync_window(start_dt, now_utc=now_utc):
            continue

        venue = sess.get("venue") or item.get("venue") or {}
        venue_name = clean_whitespace(venue.get("name") or city_cfg["name"])
        district = resolve_district(
            city_cfg,
            venue_name,
            venue.get("address"),
            venue.get("district"),
        )
        lat = venue.get("latitude")
        lon = venue.get("longitude")
        maps_url = build_maps_url(
            venue_name,
            city_cfg["name"],
            lat=float(lat) if isinstance(lat, (int, float)) else None,
            lon=float(lon) if isinstance(lon, (int, float)) else None,
        )

        ends_raw = sess.get("ends_at")
        end_dt: dt.datetime | None = None
        if ends_raw:
            try:
                candidate = dt.datetime.fromisoformat(ends_raw).astimezone(UTC_TZ)
                if candidate >= start_dt:
                    end_dt = candidate
            except ValueError:
                end_dt = None
        expires_dt = end_dt or (start_dt + dt.timedelta(hours=6))

        price_info = sess.get("price") or item.get("price") or {}
        if isinstance(price_info, dict) and price_info.get("is_free") is True:
            price_type = "free"
            price_text = "Ücretsiz"
        elif isinstance(price_info, dict) and price_info.get("known") is True:
            amount = price_info.get("min") or price_info.get("amount") or price_info.get("value")
            price_type = "paid"
            price_text = f"{amount} TL'den başlayan" if amount else "Bilet bilgisi kaynak sitede"
        else:
            price_type = "paid"
            price_text = "Bilet bilgisi kaynak sitede"

        session_tag = (
            sess.get("local_date")
            or start_dt.astimezone(TR_TZ).strftime("%Y-%m-%d-%H%M")
        )
        source_url = f"{event_url}#{session_tag}"
        raw_ticket_url = (
            sess.get("ticket_url")
            or item.get("ticket_url")
            or (detail.get("ticket_url") if isinstance(detail, dict) else None)
            or event_url
        )
        ticket_url = (
            str(raw_ticket_url).strip()
            if isinstance(raw_ticket_url, str) and raw_ticket_url.strip().startswith(("http://", "https://"))
            else None
        )
        desc_body = clean_whitespace(raw_desc) or f"{title} — {venue_name} etkinliği."
        description = build_attributed_description(
            f"{cat_prefix}{desc_body}",
            "Enjoyvent",
            event_url,
        )

        results.append(
            SyncedEvent(
                source="enjoyvent",
                business_key="tickets",
                city_id=city_id,
                district=district,
                title=title,
                description=description,
                event_start_at=start_dt,
                expires_at=expires_dt,
                source_url=source_url,
                source_label="Enjoyvent",
                price_type=price_type,
                price_text=price_text,
                location_name=venue_name,
                location_maps_url=maps_url,
                image_url=image_url,
                ticket_url=ticket_url,
            )
        )

    return results


def fetch_enjoyvent(
    session: requests.Session,
    city_id: str,
    city_cfg: dict[str, Any],
    *,
    fetch_details: bool = True,
    existing_source_urls: set[str] | None = None,
    max_pages: int = 3,
    max_new_details: int = 40,
) -> list[SyncedEvent]:
    slug = city_cfg.get("enjoyvent_city_slug") or city_cfg.get("enjoyvent_slug")
    if not slug:
        return []

    events: list[SyncedEvent] = []
    detail_calls = 0
    page = 1
    while page <= max_pages:
        resp = http_get_with_retry(
            session,
            "https://api.enjoyvent.com/public/v1/events",
            params={"city": slug, "per_page": 50, "page": page, "sort": "soonest"},
        )
        payload = resp.json()
        items = (
            payload.get("results")
            or payload.get("events")
            or payload.get("data")
            or []
        )
        if not items:
            break

        for item in items:
            # Delta Fetch: etkinliğin senkron penceresindeki tüm seansları zaten
            # Supabase'de varsa detay endpoint'ine tekrar istek atma.
            already_present = False
            if existing_source_urls:
                preview = parse_enjoyvent_event(item, None, city_id, city_cfg)
                if preview and all(ev.source_url in existing_source_urls for ev in preview):
                    already_present = True
                    events.extend(preview)
                    continue

            detail = None
            if (
                fetch_details
                and not already_present
                and item.get("id")
                and detail_calls < max_new_details
            ):
                try:
                    time.sleep(0.15)
                    d_resp = http_get_with_retry(
                        session,
                        f"https://api.enjoyvent.com/public/v1/events/{item['id']}",
                        retries=2,
                    )
                    detail_json = d_resp.json()
                    detail = detail_json.get("event") or detail_json.get("data") or detail_json
                    detail_calls += 1
                except Exception:
                    detail = None
            events.extend(parse_enjoyvent_event(item, detail, city_id, city_cfg))

        pagination = payload.get("pagination") or {}
        total_pages = int(pagination.get("total_pages") or 1)
        if page >= total_pages:
            break
        page += 1
        time.sleep(0.3)

    return events


def parse_etkinlikio_rss(
    xml_text: str,
    city_id: str,
    city_cfg: dict[str, Any],
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    results: list[SyncedEvent] = []
    root = ET.fromstring(xml_text)

    for item in root.findall("./channel/item"):
        title = clamp_title(item.findtext("title") or "")
        link = (item.findtext("link") or "").strip()
        pub_date_raw = (item.findtext("pubDate") or "").strip()
        raw_desc = item.findtext("description") or ""
        category = clean_whitespace(item.findtext("category") or "")

        if len(title) < 3 or not link or not pub_date_raw:
            continue

        try:
            start_dt = email.utils.parsedate_to_datetime(pub_date_raw)
            if start_dt.tzinfo is None:
                start_dt = start_dt.replace(tzinfo=TR_TZ)
            start_dt = start_dt.astimezone(UTC_TZ)
        except Exception:
            continue

        if not is_within_sync_window(start_dt, now_utc=now_utc):
            continue

        desc_plain = clean_whitespace(
            BeautifulSoup(raw_desc, "html.parser").get_text(" ")
        )
        enclosure = item.find("enclosure")
        image_url = sanitize_image_url(
            enclosure.attrib.get("url") if enclosure is not None else None
        )

        district = resolve_district(city_cfg, title, desc_plain)
        cat_prefix = f"Kategori: {category}. " if category else ""
        description = build_attributed_description(
            f"{cat_prefix}{desc_plain}",
            "Etkinlik.io",
            link,
        )

        results.append(
            SyncedEvent(
                source="etkinlikio",
                business_key="tickets",
                city_id=city_id,
                district=district,
                title=title,
                description=description,
                event_start_at=start_dt,
                expires_at=start_dt + dt.timedelta(hours=6),
                source_url=link,
                source_label="Etkinlik.io",
                price_type="paid",
                price_text="Bilet bilgisi kaynak sitede",
                location_name=f"{district}, {city_cfg['name']}",
                location_maps_url=build_maps_url(district, city_cfg["name"]),
                image_url=image_url,
                ticket_url=link,
            )
        )

    return results


def fetch_etkinlikio(
    session: requests.Session,
    city_id: str,
    city_cfg: dict[str, Any],
) -> list[SyncedEvent]:
    sehir_id = city_cfg.get("etkinlikio_city_id")
    if not sehir_id:
        return []
    resp = http_get_with_retry(
        session,
        "https://etkinlik.io/rss/sorgu",
        params={"sehirIds": sehir_id},
    )
    return parse_etkinlikio_rss(resp.text, city_id, city_cfg)


def parse_belediye_program_html(
    html_text: str,
    article_url: str,
    city_id: str,
    city_cfg: dict[str, Any],
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    """Çanakkale Belediyesi aylık kültür-sanat program sayfasından etkinlik bloklarını ayıklar."""
    soup = BeautifulSoup(html_text, "html.parser")
    og_image_tag = soup.find("meta", attrs={"property": "og:image"})
    og_image = sanitize_image_url(
        og_image_tag.get("content") if og_image_tag else None
    )

    for tag in soup.find_all(["script", "style", "nav", "header", "footer"]):
        tag.decompose()

    content = soup.find("article") or soup.find("main") or soup.body
    if content is None:
        return []

    lines = [
        clean_whitespace(el.get_text(" "))
        for el in content.find_all(["p", "h2", "h3", "h4", "li"])
    ]
    lines = [ln for ln in lines if ln]

    results: list[SyncedEvent] = []
    title_lines: list[str] = []
    block_lines: list[str] = []

    subtitle_prefix_re = re.compile(
        r"^(Şef|Yöneten|Yazan|Konuşmacı|Konuk|Eğitmen|Moderatör)\s*[:\-]",
        re.I,
    )

    def flush_block() -> None:
        nonlocal title_lines, block_lines
        if not title_lines or not block_lines:
            title_lines = []
            block_lines = []
            return

        # "Şef: ..." gibi alt satırları tek başına başlık yapma; üst başlıkla birleştir.
        if len(title_lines) >= 2 and subtitle_prefix_re.match(title_lines[-1]):
            raw_title = f"{title_lines[-2]} ({title_lines[-1]})"
        else:
            raw_title = title_lines[-1]

        joined = " | ".join(block_lines)
        start_dt = parse_turkish_date_time(joined)
        if start_dt and is_within_sync_window(start_dt, now_utc=now_utc):
            place_match = re.search(
                r"(?:Yer|Mekân|Mekan)\s*[:\-]\s*([^|\n]{3,90})",
                joined,
                flags=re.I,
            )
            venue_name = (
                clean_whitespace(
                    re.split(
                        r"\b(?:Saat|Tarih|Sergi\s+Süresi|Açılış|Katılım)\s*[:\-]",
                        place_match.group(1),
                        flags=re.I,
                    )[0]
                )
                if place_match
                else "Çanakkale Belediyesi Kültür Merkezi"
            )
            district = resolve_district(city_cfg, venue_name, joined)
            is_free = (
                "ücretsiz" in joined.lower()
                or "ucretsiz" in joined.lower()
                or "ücretli" not in joined.lower()
            )
            slug = slugify(f"{raw_title}-{start_dt.strftime('%Y%m%d')}")
            source_url = f"{article_url}#{slug}"
            desc_body = " • ".join(block_lines)
            results.append(
                SyncedEvent(
                    source="belediye",
                    business_key="belediye",
                    city_id=city_id,
                    district=district,
                    title=clamp_title(raw_title),
                    description=build_attributed_description(
                        desc_body,
                        "Çanakkale Belediyesi",
                        article_url,
                    ),
                    event_start_at=start_dt,
                    expires_at=start_dt + dt.timedelta(hours=6),
                    source_url=source_url,
                    source_label="Çanakkale Belediyesi",
                    price_type="free" if is_free else "paid",
                    price_text="Ücretsiz" if is_free else "Ücretli (Detay kaynak sitede)",
                    location_name=venue_name,
                    location_maps_url=build_maps_url(venue_name, city_cfg["name"]),
                    image_url=og_image,
                )
            )

        title_lines = []
        block_lines = []

    meta_re = re.compile(
        r"^(Tarih|Saat|Yer|Mekân|Mekan|Açılış|Sergi\s+Süresi|Katılım|Not)\s*[:\-]",
        re.I,
    )

    for line in lines:
        if meta_re.match(line) or parse_turkish_date_time(line):
            block_lines.append(line)
        else:
            if block_lines and title_lines:
                flush_block()
            if 4 <= len(line) <= 100 and not line.lower().startswith("kaynak"):
                title_lines.append(line)
                if len(title_lines) > 2:
                    title_lines = title_lines[-2:]

    flush_block()
    return results


def fetch_belediye(
    session: requests.Session,
    city_id: str,
    city_cfg: dict[str, Any],
) -> list[SyncedEvent]:
    if not city_cfg.get("belediye_enabled"):
        return []

    list_url = "https://www.canakkale.bel.tr/tr/sayfa/1140-tum-haberler"
    # Site içi POST arama ile aylık kültür-sanat programlarını bul.
    resp = session.post(
        list_url,
        data={"araKelime": "Kültür Sanat Etkinlikleri"},
        timeout=20,
    )
    resp.raise_for_status()
    soup = BeautifulSoup(resp.text, "html.parser")

    candidate_urls: list[str] = []
    for a in soup.find_all("a", href=True):
        href = a["href"]
        text = clean_whitespace(a.get_text(" ")).lower()
        if "kultur-sanat-etkinlik" in href.lower() or "kültür sanat etkinlik" in text:
            full_url = urllib.parse.urljoin("https://www.canakkale.bel.tr/", href)
            if full_url not in candidate_urls:
                candidate_urls.append(full_url)

    events: list[SyncedEvent] = []
    for url in candidate_urls[:2]:
        time.sleep(0.5)
        art_resp = http_get_with_retry(session, url)
        events.extend(parse_belediye_program_html(art_resp.text, url, city_id, city_cfg))
    return events


def fetch_comu(
    session: requests.Session,
    city_id: str,
    city_cfg: dict[str, Any],
) -> list[SyncedEvent]:
    if not city_cfg.get("comu_enabled"):
        return []

    base_url = "https://www.comu.edu.tr/"
    events: list[SyncedEvent] = []
    seen_links: set[str] = set()

    for page in (1, 2):
        list_url = f"{base_url}duyurular.html" if page == 1 else f"{base_url}duyurular-{page}.html"
        resp = http_get_with_retry(session, list_url)
        soup = BeautifulSoup(resp.text, "html.parser")

        for a in soup.find_all("a", href=True):
            href = a["href"]
            if "duyuru-" not in href:
                continue
            title = clean_whitespace(a.get_text(" "))
            if len(title) < 4:
                continue
            lower_title = title.lower()
            if not any(kw in lower_title for kw in COMU_EVENT_KEYWORDS):
                continue

            full_url = urllib.parse.urljoin(base_url, href)
            if full_url in seen_links:
                continue
            seen_links.add(full_url)

            time.sleep(0.4)
            try:
                det_resp = http_get_with_retry(session, full_url, retries=2)
            except Exception:
                continue

            det_soup = BeautifulSoup(det_resp.text, "html.parser")
            og_img = det_soup.find("meta", attrs={"property": "og:image"})
            image_url = sanitize_image_url(
                urllib.parse.urljoin(base_url, og_img["content"])
                if og_img and og_img.get("content")
                else None
            )
            body_el = (
                det_soup.find("div", class_=re.compile(r"content|detay|haber|duyuru", re.I))
                or det_soup.find("article")
                or det_soup.body
            )
            body_text = clean_whitespace(body_el.get_text(" ")) if body_el else ""
            start_dt = parse_turkish_date_time(body_text) or parse_turkish_date_time(title)
            if not start_dt or not is_within_sync_window(start_dt):
                continue

            district = resolve_district(city_cfg, title, body_text)
            events.append(
                SyncedEvent(
                    source="comu",
                    business_key="comu",
                    city_id=city_id,
                    district=district,
                    title=clamp_title(title),
                    description=build_attributed_description(
                        body_text[:1200],
                        "ÇOMÜ",
                        full_url,
                    ),
                    event_start_at=start_dt,
                    expires_at=start_dt + dt.timedelta(hours=6),
                    source_url=full_url,
                    source_label="ÇOMÜ",
                    price_type="free",
                    price_text="Ücretsiz",
                    location_name="ÇOMÜ Yerleşkesi",
                    location_maps_url=build_maps_url("ÇOMÜ Terzioğlu Yerleşkesi", city_cfg["name"]),
                    image_url=image_url,
                )
            )

    return events


# ---------------------------------------------------------------------------
# Kaynaklar Arası Tekilleştirme (Deduplication)
# ---------------------------------------------------------------------------

def deduplicate_events(events: list[SyncedEvent]) -> list[SyncedEvent]:
    """
    Aynı etkinliği farklı kaynaklardan (örn. Enjoyvent + Etkinlik.io) geldiğinde
    kaynak önceliğine göre tekilleştirir (Resmî > Enjoyvent > Etkinlik.io).
    """
    ordered = sorted(
        events,
        key=lambda e: (SOURCE_PRIORITY.get(e.source, 99), e.event_start_at),
    )

    seen_urls: set[str] = set()
    seen_fingerprints: set[tuple[str, str]] = set()
    unique: list[SyncedEvent] = []

    for ev in ordered:
        if ev.source_url in seen_urls:
            continue
        tr_day = ev.event_start_at.astimezone(TR_TZ).strftime("%Y-%m-%d")
        norm_title = normalize_tr_key(ev.title)
        fp = (norm_title, tr_day)
        if fp in seen_fingerprints:
            continue

        seen_urls.add(ev.source_url)
        seen_fingerprints.add(fp)
        unique.append(ev)

    return unique


# ---------------------------------------------------------------------------
# Supabase Senkronizasyon Katmanı (service_role)
# ---------------------------------------------------------------------------

class SupabaseSyncClient:
    def __init__(self, url: str, service_role_key: str) -> None:
        self.base_url = url.rstrip("/")
        self.session = requests.Session()
        self.session.headers.update(
            {
                "apikey": service_role_key,
                "Authorization": f"Bearer {service_role_key}",
                "Content-Type": "application/json",
            }
        )

    def ensure_ghost_business(
        self,
        city_id: str,
        biz_cfg: dict[str, Any],
    ) -> str:
        resp = self.session.get(
            f"{self.base_url}/rest/v1/businesses",
            params={
                "select": "id",
                "city_id": f"eq.{city_id}",
                "name": f"eq.{biz_cfg['name']}",
                "owner_user_id": "is.null",
                "limit": 1,
            },
            timeout=20,
        )
        resp.raise_for_status()
        rows = resp.json()
        if rows:
            return rows[0]["id"]

        insert_resp = self.session.post(
            f"{self.base_url}/rest/v1/businesses",
            headers={"Prefer": "return=representation"},
            json={
                "owner_user_id": None,
                "city_id": city_id,
                "district": biz_cfg["district"],
                "name": biz_cfg["name"],
                "description": biz_cfg.get("description", ""),
                "category": biz_cfg["category"],
                "phone": biz_cfg["phone"],
                "maps_url": biz_cfg.get("maps_url"),
                "address": biz_cfg.get("address"),
                "verification_status": "approved",
                "approved_at": dt.datetime.now(UTC_TZ).isoformat(),
            },
            timeout=20,
        )
        insert_resp.raise_for_status()
        return insert_resp.json()[0]["id"]

    def fetch_active_city_ids(self) -> list[str]:
        """Supabase `public.cities` tablosundan aktif şehir id listesini döndürür."""
        resp = self.session.get(
            f"{self.base_url}/rest/v1/cities",
            params={
                "select": "id",
                "is_active": "eq.true",
                "order": "sort_order.asc,name.asc",
                "limit": 200,
            },
            timeout=20,
        )
        resp.raise_for_status()
        return [row["id"] for row in resp.json() if row.get("id")]

    def fetch_existing_source_urls(self, city_id: str) -> dict[str, str]:
        """Dönüş: {source_url: post_id} (aktif/yaklaşan etkinlikler için sayfalanmış sorgu)."""
        mapping: dict[str, str] = {}
        offset = 0
        page_size = 1000
        now_iso = (dt.datetime.now(UTC_TZ) - dt.timedelta(days=2)).isoformat()
        while True:
            resp = self.session.get(
                f"{self.base_url}/rest/v1/posts",
                params={
                    "select": "id,meta",
                    "city_id": f"eq.{city_id}",
                    "type": "eq.event",
                    "expires_at": f"gt.{now_iso}",
                    "limit": page_size,
                    "offset": offset,
                },
                timeout=20,
            )
            resp.raise_for_status()
            rows = resp.json()
            for row in rows:
                meta = row.get("meta") or {}
                src = meta.get("source_url")
                if isinstance(src, str) and src:
                    mapping[src] = row["id"]
            if len(rows) < page_size:
                break
            offset += page_size
        return mapping

    def upsert_events(
        self,
        city_id: str,
        city_cfg: dict[str, Any],
        events: list[SyncedEvent],
        *,
        existing_urls: dict[str, str] | None = None,
    ) -> dict[str, int]:
        if not events:
            return {"inserted": 0, "skipped_existing": 0}

        existing = (
            dict(existing_urls)
            if existing_urls is not None
            else self.fetch_existing_source_urls(city_id)
        )
        new_events = [ev for ev in events if ev.source_url not in existing]
        skipped = len(events) - len(new_events)
        if not new_events:
            return {"inserted": 0, "skipped_existing": skipped}

        biz_ids: dict[str, str] = {}
        needed_keys = {ev.business_key for ev in new_events}
        for key in needed_keys:
            cfg = city_cfg["ghost_businesses"][key]
            biz_ids[key] = self.ensure_ghost_business(city_id, cfg)

        inserted = 0
        for ev in new_events:
            biz_id = biz_ids[ev.business_key]
            payload = ev.to_post_payload(biz_id)
            resp = self.session.post(
                f"{self.base_url}/rest/v1/posts",
                headers={"Prefer": "return=minimal"},
                json=payload,
                timeout=20,
            )
            if resp.status_code == 409:
                skipped += 1
                continue
            resp.raise_for_status()
            existing[ev.source_url] = "inserted"
            inserted += 1

        return {"inserted": inserted, "skipped_existing": skipped}


# ---------------------------------------------------------------------------
# 81 İl Konfigürasyon Birleştirme (cities_tr.json + sources.json)
# ---------------------------------------------------------------------------

def load_all_city_configs(config_dir: pathlib.Path | None = None) -> dict[str, dict[str, Any]]:
    """
    `cities_tr.json` içindeki 81 ilin tamamını yükler ve `sources.json` içindeki
    şehre özel eklentiler (Belediye, ÇOMÜ, BiletimGO, özel hayalet kurumlar vb.)
    ile birleştirir.
    """
    base_dir = config_dir or (pathlib.Path(__file__).resolve().parent / "config")
    merged: dict[str, dict[str, Any]] = {}

    cities_tr_path = base_dir / "cities_tr.json"
    if cities_tr_path.exists():
        raw_tr = json.loads(cities_tr_path.read_text(encoding="utf-8"))
        for c in raw_tr.get("cities") or []:
            cid = c["id"]
            cname = c["name"]
            districts = list(c.get("districts") or ["Merkez"])
            default_district = c.get("default_district") or districts[0]
            center_lat = c.get("center_lat")
            center_lng = c.get("center_lng")
            maps_url = (
                f"https://maps.google.com/?q={center_lat},{center_lng}"
                if center_lat is not None and center_lng is not None
                else None
            )
            merged[cid] = {
                "id": cid,
                "name": cname,
                "plate_code": c.get("plate_code"),
                "districts": districts,
                "default_district": default_district,
                "is_active": bool(c.get("is_active", True)),
                "center_lat": center_lat,
                "center_lng": center_lng,
                "enjoyvent_city_slug": c.get("enjoyvent_slug") or cid,
                "etkinlikio_city_id": c.get("etkinlikio_city_id"),
                "belediye_enabled": False,
                "comu_enabled": False,
                "biletimgo_venues": [],
                "bilettakvimi_venues": [],
                "venue_district_keywords": {},
                "ghost_businesses": {
                    "tickets": {
                        "name": f"{cname} Kültür & Etkinlik Rehberi",
                        "category": "etkinlik_mekani",
                        "district": default_district,
                        "phone": "+908500000000",
                        "maps_url": maps_url,
                        "address": f"{default_district}, {cname}",
                        "description": (
                            f"{cname} genelindeki konser, tiyatro, stand-up ve "
                            "kültür-sanat etkinlikleri derlemesi."
                        ),
                    }
                },
            }

    sources_path = base_dir / "sources.json"
    if sources_path.exists():
        raw_sources = json.loads(sources_path.read_text(encoding="utf-8"))
        for cid, override in (raw_sources.get("cities") or {}).items():
            if cid not in merged:
                merged[cid] = dict(override)
                continue
            base = merged[cid]
            for key, val in override.items():
                if key == "ghost_businesses" and isinstance(val, dict):
                    combined_ghosts = dict(base.get("ghost_businesses") or {})
                    combined_ghosts.update(val)
                    base["ghost_businesses"] = combined_ghosts
                elif key == "venue_district_keywords" and isinstance(val, dict):
                    combined_kw = dict(base.get("venue_district_keywords") or {})
                    combined_kw.update(val)
                    base["venue_district_keywords"] = combined_kw
                else:
                    base[key] = val

    return merged


# ---------------------------------------------------------------------------
# CLI Giriş Noktası
# ---------------------------------------------------------------------------

def write_step_summary(
    city_reports: list[dict[str, Any]],
    dry_run: bool,
) -> None:
    summary_path = os.environ.get("GITHUB_STEP_SUMMARY")
    total_unique = sum(r["total_unique"] for r in city_reports)
    total_inserted = sum((r.get("db_result") or {}).get("inserted", 0) for r in city_reports)
    total_skipped = sum((r.get("db_result") or {}).get("skipped_existing", 0) for r in city_reports)
    cities_with_events = sum(1 for r in city_reports if r["total_unique"] > 0)

    lines = [
        f"## Locale Etkinlik Senkronizasyonu ({len(city_reports)} şehir{' — DRY RUN' if dry_run else ''})",
        "",
        f"- **Etkinlik bulunan şehir:** `{cities_with_events}/{len(city_reports)}`",
        f"- **Tekilleştirme sonrası toplam etkinlik:** `{total_unique}`",
    ]
    if not dry_run:
        lines.append(f"- **Yeni eklenen:** `{total_inserted}`")
        lines.append(f"- **Zaten mevcut (atlanan):** `{total_skipped}`")
    lines.extend([
        "",
        "| Şehir | Çekilen (Tekil) | Yeni | Atlanan | Hatalar |",
        "|---|---:|---:|---:|---|",
    ])

    for rep in city_reports:
        errs = [
            f"{s['source']}: {s['error']}"
            for s in rep["stats"]
            if s.get("error")
        ]
        if len(city_reports) > 10 and rep["total_unique"] == 0 and not errs:
            continue
        db_res = rep.get("db_result") or {}
        err_text = "; ".join(errs).replace("|", "/")[:120] if errs else "-"
        lines.append(
            f"| `{rep['city_id']}` ({rep['city_name']}) | {rep['total_unique']} "
            f"| {db_res.get('inserted', 0)} | {db_res.get('skipped_existing', 0)} | {err_text} |"
        )

    text = "\n".join(lines) + "\n"
    print(text)
    if summary_path:
        with open(summary_path, "a", encoding="utf-8") as fh:
            fh.write(text)


def _extract_jsonld_events(html_text: str) -> list[dict[str, Any]]:
    """HTML içindeki <script type='application/ld+json'> Event nesnelerini çıkarır."""
    soup = BeautifulSoup(html_text, "html.parser")
    events: list[dict[str, Any]] = []
    for script in soup.find_all("script", attrs={"type": re.compile(r"ld\+json", re.I)}):
        raw = (script.string or script.get_text() or "").strip()
        if not raw:
            continue
        try:
            data = json.loads(raw)
        except json.JSONDecodeError:
            continue
        nodes = data if isinstance(data, list) else [data]
        for node in nodes:
            if not isinstance(node, dict):
                continue
            if "@graph" in node and isinstance(node["@graph"], list):
                nodes.extend(n for n in node["@graph"] if isinstance(n, dict))
                continue
            t = node.get("@type")
            types = t if isinstance(t, list) else [t]
            if any(isinstance(x, str) and "event" in x.lower() for x in types):
                events.append(node)
    return events


def _parse_iso_dt_tr(raw: str | None) -> dt.datetime | None:
    if not raw or not isinstance(raw, str):
        return None
    val = raw.strip().replace("Z", "+00:00")
    try:
        parsed = dt.datetime.fromisoformat(val)
    except ValueError:
        return None
    if parsed.tzinfo is None:
        parsed = parsed.replace(tzinfo=TR_TZ)
    return parsed.astimezone(UTC_TZ)


def _extract_offer_price(offers: Any) -> tuple[str, str]:
    items = offers if isinstance(offers, list) else ([offers] if isinstance(offers, dict) else [])
    prices: list[float] = []
    for o in items:
        if not isinstance(o, dict):
            continue
        for k in ("lowPrice", "price", "highPrice"):
            v = o.get(k)
            if v is not None:
                try:
                    num = float(str(v).replace(",", "."))
                    if num >= 0:
                        prices.append(num)
                except ValueError:
                    pass
    if prices:
        min_p = min(prices)
        if min_p == 0:
            return "free", "Ücretsiz"
        formatted = f"{int(min_p):,}".replace(",", ".")
        return "paid", f"{formatted} TL'den başlayan"
    return "paid", "Bilet bilgisi kaynak sitede"


def _extract_offer_url(offers: Any) -> str | None:
    items = offers if isinstance(offers, list) else ([offers] if isinstance(offers, dict) else [])
    for o in items:
        if not isinstance(o, dict):
            continue
        raw = o.get("url")
        if isinstance(raw, str) and raw.strip().startswith(("http://", "https://")):
            return raw.strip()
    return None


def fetch_biletimgo_venues(
    session: requests.Session,
    city_id: str,
    city_cfg: dict[str, Any],
) -> list[SyncedEvent]:
    venues = city_cfg.get("biletimgo_venues") or []
    if not venues:
        return []

    results: list[SyncedEvent] = []
    for venue in venues:
        venue_url = venue["url"]
        venue_name = venue["name"]
        venue_district = venue.get("district") or city_cfg["default_district"]
        lat = venue.get("lat")
        lng = venue.get("lng")

        resp = http_get_with_retry(session, venue_url)
        soup = BeautifulSoup(resp.text, "html.parser")

        detail_links: list[str] = []
        for a in soup.find_all("a", href=True):
            href = a["href"]
            if "/etkinlik/" not in href:
                continue
            full_url = urllib.parse.urljoin("https://www.biletimgo.com/", href)
            if full_url not in detail_links:
                detail_links.append(full_url)

        for link in detail_links[:15]:
            time.sleep(0.3)
            try:
                det_resp = http_get_with_retry(session, link, retries=2)
            except Exception:
                continue
            ld_events = _extract_jsonld_events(det_resp.text)
            if not ld_events:
                continue
            ev = ld_events[0]
            title = clamp_title(ev.get("name") or "")
            start_dt = _parse_iso_dt_tr(ev.get("startDate"))
            if len(title) < 3 or not start_dt or not is_within_sync_window(start_dt):
                continue

            end_dt = _parse_iso_dt_tr(ev.get("endDate"))
            expires_dt = end_dt if (end_dt and end_dt >= start_dt) else (start_dt + dt.timedelta(hours=6))
            raw_img = ev.get("image")
            if isinstance(raw_img, list) and raw_img:
                raw_img = raw_img[0]
            if isinstance(raw_img, dict):
                raw_img = raw_img.get("url")
            image_url = sanitize_image_url(raw_img if isinstance(raw_img, str) else None)

            price_type, price_text = _extract_offer_price(ev.get("offers"))
            ticket_url = _extract_offer_url(ev.get("offers")) or link
            raw_desc = clean_whitespace(
                BeautifulSoup(str(ev.get("description") or ""), "html.parser").get_text(" ")
            )
            desc_body = raw_desc or f"{title} — {venue_name} etkinliği."

            results.append(
                SyncedEvent(
                    source="biletimgo",
                    business_key="tickets",
                    city_id=city_id,
                    district=venue_district,
                    title=title,
                    description=build_attributed_description(desc_body, "BiletimGO", link),
                    event_start_at=start_dt,
                    expires_at=expires_dt,
                    source_url=link,
                    source_label="BiletimGO",
                    price_type=price_type,
                    price_text=price_text,
                    location_name=venue_name,
                    location_maps_url=build_maps_url(venue_name, city_cfg["name"], lat=lat, lon=lng),
                    image_url=image_url,
                    ticket_url=ticket_url,
                )
            )
    return results


def fetch_bilettakvimi_venues(
    session: requests.Session,
    city_id: str,
    city_cfg: dict[str, Any],
) -> list[SyncedEvent]:
    venues = city_cfg.get("bilettakvimi_venues") or []
    if not venues:
        return []

    results: list[SyncedEvent] = []
    for venue in venues:
        venue_url = venue["url"]
        venue_name = venue["name"]
        venue_district = venue.get("district") or city_cfg["default_district"]
        lat = venue.get("lat")
        lng = venue.get("lng")

        resp = http_get_with_retry(session, venue_url)
        soup = BeautifulSoup(resp.text, "html.parser")

        detail_links: list[str] = []
        city_prefix = f"/{city_id}/"
        for a in soup.find_all("a", href=True):
            href = a["href"]
            if city_prefix not in href or href.rstrip("/").endswith(f"/{city_id}"):
                continue
            full_url = urllib.parse.urljoin("https://bilettakvimi.com/", href)
            if full_url not in detail_links:
                detail_links.append(full_url)

        for link in detail_links[:15]:
            time.sleep(0.3)
            try:
                det_resp = http_get_with_retry(session, link, retries=2)
            except Exception:
                continue
            ld_events = _extract_jsonld_events(det_resp.text)
            if not ld_events:
                continue
            ev = ld_events[0]
            title = clamp_title(ev.get("name") or "")
            start_dt = _parse_iso_dt_tr(ev.get("startDate"))
            if len(title) < 3 or not start_dt or not is_within_sync_window(start_dt):
                continue

            end_dt = _parse_iso_dt_tr(ev.get("endDate"))
            expires_dt = end_dt if (end_dt and end_dt >= start_dt) else (start_dt + dt.timedelta(hours=6))
            raw_img = ev.get("image")
            if isinstance(raw_img, list) and raw_img:
                raw_img = raw_img[0]
            if isinstance(raw_img, dict):
                raw_img = raw_img.get("url")
            image_url = sanitize_image_url(raw_img if isinstance(raw_img, str) else None)

            price_type, price_text = _extract_offer_price(ev.get("offers"))
            ticket_url = _extract_offer_url(ev.get("offers")) or link
            raw_desc = clean_whitespace(
                BeautifulSoup(str(ev.get("description") or ""), "html.parser").get_text(" ")
            )
            desc_body = raw_desc or f"{title} — {venue_name} etkinliği."

            results.append(
                SyncedEvent(
                    source="bilettakvimi",
                    business_key="tickets",
                    city_id=city_id,
                    district=venue_district,
                    title=title,
                    description=build_attributed_description(desc_body, "Bilet Takvimi", link),
                    event_start_at=start_dt,
                    expires_at=expires_dt,
                    source_url=link,
                    source_label="Bilet Takvimi",
                    price_type=price_type,
                    price_text=price_text,
                    location_name=venue_name,
                    location_maps_url=build_maps_url(venue_name, city_cfg["name"], lat=lat, lon=lng),
                    image_url=image_url,
                    ticket_url=ticket_url,
                )
            )
    return results


def sync_single_city(
    session: requests.Session,
    city_id: str,
    city_cfg: dict[str, Any],
    requested_sources: list[str],
    *,
    client: SupabaseSyncClient | None,
    dry_run: bool,
    fetch_details: bool,
    max_new_details: int,
) -> tuple[dict[str, Any], list[SyncedEvent]]:
    existing_urls: dict[str, str] | None = None
    if client is not None:
        try:
            existing_urls = client.fetch_existing_source_urls(city_id)
        except Exception as exc:
            print(f"[WARN] {city_id} mevcut URL sorgusu hatası: {exc}", file=sys.stderr)
            existing_urls = None

    existing_url_set = set(existing_urls.keys()) if existing_urls else None

    all_events: list[SyncedEvent] = []
    source_stats: list[dict[str, Any]] = []

    for src in requested_sources:
        try:
            if src == "belediye":
                fetched = fetch_belediye(session, city_id, city_cfg)
            elif src == "comu":
                fetched = fetch_comu(session, city_id, city_cfg)
            elif src == "biletimgo":
                fetched = fetch_biletimgo_venues(session, city_id, city_cfg)
            elif src == "enjoyvent":
                fetched = fetch_enjoyvent(
                    session,
                    city_id,
                    city_cfg,
                    fetch_details=fetch_details,
                    existing_source_urls=existing_url_set,
                    max_new_details=max_new_details,
                )
            elif src == "bilettakvimi":
                fetched = fetch_bilettakvimi_venues(session, city_id, city_cfg)
            elif src == "etkinlikio":
                fetched = fetch_etkinlikio(session, city_id, city_cfg)
            else:
                source_stats.append({"source": src, "fetched": 0, "error": "Bilinmeyen kaynak"})
                continue

            all_events.extend(fetched)
            source_stats.append({"source": src, "fetched": len(fetched), "error": None})
        except Exception as exc:
            source_stats.append({"source": src, "fetched": 0, "error": str(exc)})

    unique_events = deduplicate_events(all_events)
    db_result: dict[str, int] | None = None
    if not dry_run and client is not None:
        try:
            db_result = client.upsert_events(
                city_id,
                city_cfg,
                unique_events,
                existing_urls=existing_urls,
            )
        except Exception as exc:
            source_stats.append({"source": "supabase_upsert", "fetched": 0, "error": str(exc)})
            db_result = {"inserted": 0, "skipped_existing": 0}

    report = {
        "city_id": city_id,
        "city_name": city_cfg.get("name", city_id),
        "stats": source_stats,
        "total_unique": len(unique_events),
        "db_result": db_result,
    }
    return report, unique_events


def main() -> int:
    parser = argparse.ArgumentParser(description="Locale 81 İl günlük etkinlik senkronizasyonu")
    parser.add_argument(
        "--city",
        default="all-active",
        help="Şehir slug, virgüllü liste (ör. canakkale,istanbul) veya 'all-active' (varsayılan: all-active)",
    )
    parser.add_argument(
        "--sources",
        default="belediye,comu,biletimgo,enjoyvent,bilettakvimi,etkinlikio",
        help="Virgülle ayrılmış kaynak listesi",
    )
    parser.add_argument("--dry-run", action="store_true", help="DB'ye yazmadan yalnızca önizle")
    parser.add_argument("--no-details", action="store_true", help="Enjoyvent detay çağrılarını atla")
    parser.add_argument(
        "--max-new-details",
        type=int,
        default=30,
        help="Şehir başına yeni etkinlikler için en fazla Enjoyvent detay isteği (varsayılan: 30)",
    )
    parser.add_argument("--output", default="", help="Çıktı JSON dosya yolu")
    args = parser.parse_args()

    all_cities = load_all_city_configs()
    if not all_cities:
        print("HATA: Şehir konfigürasyonu bulunamadı.", file=sys.stderr)
        return 1

    supabase_url = os.environ.get("SUPABASE_URL", "").strip()
    service_key = os.environ.get("SUPABASE_SERVICE_ROLE_KEY", "").strip()
    client: SupabaseSyncClient | None = None
    if supabase_url and service_key:
        client = SupabaseSyncClient(supabase_url, service_key)
    elif not args.dry_run:
        print(
            "HATA: SUPABASE_URL ve SUPABASE_SERVICE_ROLE_KEY ortam değişkenleri gerekli.",
            file=sys.stderr,
        )
        return 1

    raw_city_arg = args.city.strip()
    if raw_city_arg == "all-active":
        target_city_ids: list[str] = []
        if client is not None:
            try:
                target_city_ids = [
                    cid for cid in client.fetch_active_city_ids() if cid in all_cities
                ]
            except Exception as exc:
                print(
                    f"[WARN] Supabase aktif şehirler çekilemedi, cities_tr.json kullanılacak: {exc}",
                    file=sys.stderr,
                )
        if not target_city_ids:
            target_city_ids = [
                cid for cid, cfg in all_cities.items() if cfg.get("is_active", True)
            ]
    else:
        target_city_ids = [c.strip() for c in raw_city_arg.split(",") if c.strip()]
        unknown = [c for c in target_city_ids if c not in all_cities]
        if unknown:
            print(f"Bilinmeyen şehir(ler): {', '.join(unknown)}", file=sys.stderr)
            return 1

    requested_sources = [s.strip() for s in args.sources.split(",") if s.strip()]
    session = requests.Session()
    session.headers.update({"User-Agent": USER_AGENT, "Accept-Language": "tr-TR,tr;q=0.9"})

    city_reports: list[dict[str, Any]] = []
    exported_events: list[dict[str, Any]] = []

    for idx, cid in enumerate(target_city_ids):
        city_cfg = all_cities[cid]
        report, unique_events = sync_single_city(
            session,
            cid,
            city_cfg,
            requested_sources,
            client=client,
            dry_run=args.dry_run,
            fetch_details=not args.no_details,
            max_new_details=args.max_new_details,
        )
        city_reports.append(report)
        if args.output:
            for ev in unique_events:
                exported_events.append(
                    {
                        **dataclasses.asdict(ev),
                        "event_start_at": ev.event_start_at.isoformat(),
                        "expires_at": ev.expires_at.isoformat(),
                    }
                )
        if idx + 1 < len(target_city_ids):
            time.sleep(0.2)

    if args.output:
        out_path = pathlib.Path(args.output)
        out_path.parent.mkdir(parents=True, exist_ok=True)
        out_path.write_text(
            json.dumps(
                {
                    "cities_count": len(city_reports),
                    "generated_at": dt.datetime.now(UTC_TZ).isoformat(),
                    "reports": city_reports,
                    "total_unique": len(exported_events),
                    "events": exported_events,
                },
                ensure_ascii=False,
                indent=2,
            ),
            encoding="utf-8",
        )

    write_step_summary(city_reports, args.dry_run)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
