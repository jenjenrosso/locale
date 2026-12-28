#!/usr/bin/env python3
"""
Locale — Türkiye Geneli 81 İl Günlük Etkinlik Senkronizasyon Betiği.

Desteklenen 81 il kaynakları (öncelik sırası):
  1. major_events — Türkiye geneli büyük maraton/spor etkinlikleri (major_events_tr.json)
  2. official_api — Büyükşehir & ilçe yapısal API / ICS / Next.js / WP-JSON kaynakları
  3. official_ssr — Büyükşehir, il ve büyük ilçe SSR etkinlik takvimleri
  4. official_gsb — 81 il Gençlik ve Spor İl Müdürlüğü `/duyurular` şablonu
  5. official_tsf — 81 il Türkiye Satranç Federasyonu (TSF) RSS/SSR + ulusal takvim
  6. biletinial   — Biletinial 81 İl SSR (tiyatro, müzik, stand-up, opera-bale, spor)
  7. enjoyvent    — Enjoyvent Public API (JSON, anahtarsız, 81 il)
  8. mobilet      — Mobilet Public Search API (JSON, anahtarsız, 81 il)
  9. biletimgo    — BiletimGO 81 İl Şehir Etkinlikleri SSR
 10. biletcom     — Bilet.com Etkinlik & Müze/Deneyim (SSR + ld+json)
 11. passo        — Passo Public Events API (JSON, anahtarsız, 81 il)
 12. biletix      — Biletix Public Solr API (JSON, anahtarsız, 81 il)
 13. etkinlikio   — Etkinlik.io RSS (XML, anahtarsız, 81 il)

Kullanım:
  python scripts/sync_events.py --dry-run --output /tmp/events.json
  python scripts/sync_events.py --city all-active --sources major_events,official_api,official_ssr,official_gsb,official_tsf,biletinial,enjoyvent,mobilet,biletimgo,biletcom,passo,biletix,etkinlikio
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

import official_adapters as oa
import source_health as sh
import venue_geocoder as vg

TR_TZ = ZoneInfo("Europe/Istanbul")
UTC_TZ = dt.timezone.utc

USER_AGENT = (
    "LocaleEventSync/1.0 (+https://github.com/jenjenrosso/locale; "
    "contact: mskaraoglu@wensyslab.com)"
)

SOURCE_PRIORITY = {
    "major_events": 1,
    "official_api": 2,
    "official_ssr": 3,
    "official_gsb": 4,
    "official_tsf": 5,
    "biletinial": 6,
    "enjoyvent": 7,
    "mobilet": 8,
    "biletimgo": 9,
    "biletcom": 10,
    "passo": 11,
    "biletix": 12,
    "etkinlikio": 13,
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
    lat: float | None = None
    lng: float | None = None

    def to_post_payload(self, business_id: str) -> dict[str, Any]:
        now_utc = dt.datetime.now(UTC_TZ)
        start_utc = self.event_start_at.astimezone(UTC_TZ)
        expires_utc = self.expires_at.astimezone(UTC_TZ)
        if expires_utc < start_utc:
            expires_utc = start_utc + dt.timedelta(hours=6)
        if expires_utc <= now_utc:
            expires_utc = now_utc + dt.timedelta(hours=1)
        meta: dict[str, Any] = {
            "price_type": self.price_type,
            "price_text": self.price_text,
            "location_name": self.location_name,
            "location_maps_url": self.location_maps_url,
            "source_url": self.source_url,
            "source_name": self.source_label,
        }
        if self.lat is not None and self.lng is not None:
            meta["lat"] = round(float(self.lat), 6)
            meta["lng"] = round(float(self.lng), 6)
        if (expires_utc - start_utc) >= dt.timedelta(hours=24):
            meta["event_end_at"] = expires_utc.isoformat()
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
            "starts_at": now_utc.isoformat(),
            "expires_at": expires_utc.isoformat(),
            "event_start_at": start_utc.isoformat(),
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
        norm_h = normalize_tr_key(h)
        for dist in districts:
            if norm_h == normalize_tr_key(dist):
                return dist

    # Tam eşleşme yoksa mekân/başlık içinde tam kelime olarak geçen ilçe adını yakala.
    for h in hints:
        if not h:
            continue
        norm_h = normalize_tr_key(h)
        if not norm_h:
            continue
        for dist in sorted(districts, key=len, reverse=True):
            norm_d = normalize_tr_key(dist)
            if len(norm_d) >= 3 and re.search(rf"\b{re.escape(norm_d)}\b", norm_h):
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
            price_type, price_text = oa.detect_price_info(
                f"{title} {raw_desc}",
                default_municipal_free=False,
            )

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
    max_pages: int = 35,
    max_new_details: int = 40,
) -> list[SyncedEvent]:
    slug = city_cfg.get("enjoyvent_city_slug") or city_cfg.get("enjoyvent_slug")
    if not slug:
        return []

    events: list[SyncedEvent] = []
    detail_calls = 0
    page = 1
    now_utc = dt.datetime.now(UTC_TZ)
    max_window_utc = now_utc + dt.timedelta(days=89)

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

        page_has_in_window = False
        page_all_past_window = True

        for item in items:
            # sort=soonest olduğundan 90 günü aşan sayfalarda erken çık.
            first_start = None
            raw_sessions = item.get("sessions") or []
            if raw_sessions and isinstance(raw_sessions[0], dict):
                first_start = _parse_iso_dt_tr(raw_sessions[0].get("starts_at"))
            elif item.get("starts_at"):
                first_start = _parse_iso_dt_tr(item.get("starts_at"))
            if first_start is None or first_start <= max_window_utc:
                page_all_past_window = False

            # Delta Fetch: etkinliğin senkron penceresindeki tüm seansları zaten
            # Supabase'de varsa detay endpoint'ine tekrar istek atma.
            already_present = False
            if existing_source_urls:
                preview = parse_enjoyvent_event(item, None, city_id, city_cfg, now_utc=now_utc)
                if preview:
                    page_has_in_window = True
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
                    time.sleep(0.12)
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
            parsed_item = parse_enjoyvent_event(item, detail, city_id, city_cfg, now_utc=now_utc)
            if parsed_item:
                page_has_in_window = True
            events.extend(parsed_item)

        pagination = payload.get("pagination") or {}
        total_pages = int(pagination.get("total_pages") or 1)
        if page >= total_pages or (page_all_past_window and not page_has_in_window):
            break
        page += 1
        time.sleep(0.15)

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

        p_type, p_text = oa.detect_price_info(
            f"{title} {desc_plain}",
            default_municipal_free=False,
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
                price_type=p_type,
                price_text=p_text,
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


def fetch_major_events(
    city_id: str,
    city_cfg: dict[str, Any],
    *,
    now_utc: dt.datetime | None = None,
    config_path: pathlib.Path | None = None,
) -> list[SyncedEvent]:
    """
    `scripts/config/major_events_tr.json` dosyasındaki Türkiye geneli büyük maraton/spor
    etkinliklerinden seçili ile ait ve 90 günlük penceredeki kayıtları döndürür.
    """
    path = config_path or (
        pathlib.Path(__file__).resolve().parent / "config" / "major_events_tr.json"
    )
    if not path.exists():
        return []

    raw = json.loads(path.read_text(encoding="utf-8"))
    results: list[SyncedEvent] = []
    for item in raw.get("events") or []:
        if (item.get("city_id") or "").strip().lower() != city_id:
            continue
        start_dt = _parse_iso_dt_tr(item.get("starts_at"))
        if not start_dt or not is_within_sync_window(start_dt, now_utc=now_utc):
            continue

        title = clamp_title(item.get("title") or "")
        if len(title) < 3:
            continue
        duration_hours = int(item.get("duration_hours") or 6)
        expires_dt = start_dt + dt.timedelta(hours=max(1, duration_hours))
        source_url = (item.get("source_url") or "").strip()
        if not source_url:
            continue
        ticket_url = (item.get("ticket_url") or source_url).strip()
        source_label = (item.get("source_label") or "Resmî Takvim").strip()
        location_name = (item.get("location_name") or city_cfg["name"]).strip()
        lat = item.get("lat")
        lng = item.get("lng")
        district = resolve_district(
            city_cfg,
            item.get("district"),
            location_name,
        )
        desc_body = clean_whitespace(item.get("description") or f"{title} — {location_name}")
        results.append(
            SyncedEvent(
                source="major_events",
                business_key="tickets",
                city_id=city_id,
                district=district,
                title=title,
                description=build_attributed_description(
                    desc_body,
                    source_label,
                    source_url,
                ),
                event_start_at=start_dt,
                expires_at=expires_dt,
                source_url=f"{source_url}#{item.get('id') or slugify(title)}",
                source_label=source_label,
                price_type=(item.get("price_type") or "paid").strip(),
                price_text=(item.get("price_text") or "Kayıt bilgisi resmi sitede").strip(),
                location_name=location_name,
                location_maps_url=build_maps_url(
                    location_name,
                    city_cfg["name"],
                    lat=lat,
                    lon=lng,
                ),
                image_url=sanitize_image_url(item.get("image_url")),
                ticket_url=ticket_url,
            )
        )
    return results


# ---------------------------------------------------------------------------
# 81 İl Biletix Public Solr & Mobilet Public Search API Adaptörleri
# ---------------------------------------------------------------------------

_TR_CITY_ALIASES = {
    "icel": "mersin",
    "afyon": "afyonkarahisar",
    "izmit": "kocaeli",
    "adapazari": "sakarya",
    "antakya": "hatay",
    "urfa": "sanliurfa",
    "antep": "gaziantep",
    "maras": "kahramanmaras",
    "kmaras": "kahramanmaras",
}

_BILETIX_JUNK_PATTERNS = (
    "test ",
    " test",
    "webbox",
    "deneme",
    "sepet kampanyas",
    "profil type",
)

_SPORT_TITLE_RE = re.compile(
    r"(?<![a-zçğıöşü])(?:"
    r"yoga|pilates|maraton|koşu|kosu|bisiklet\s+turu|su\s+bisikleti|"
    r"turnuva|basketbol|voleybol|futbol|tenis|yüzme|yuzme|"
    r"balon\s+turu|yamaç\s+paraşüt|yamac\s+parasut|kano|fight\s+night"
    r")(?![a-zçğıöşü])",
    re.I,
)

_BILETIX_CATEGORY_LABELS = {
    "MUSIC": "Müzik / Konser",
    "ART": "Sahne / Sanat",
    "SPORT": "Spor / Aktivite",
    "FAMILY": "Aile / Çocuk",
    "OTHER": "Atölye / Etkinlik",
}

_BILETIX_DOCS_CACHE: dict[str, list[dict[str, Any]]] = {}
_MOBILET_HITS_CACHE: dict[str, list[dict[str, Any]]] = {}


def _first_str(val: Any) -> str:
    if isinstance(val, list):
        return clean_whitespace(str(val[0])) if val else ""
    return clean_whitespace(str(val or ""))


def _city_matches_target(raw_city: str, city_cfg: dict[str, Any]) -> bool:
    norm_raw = normalize_tr_key(raw_city)
    if not norm_raw:
        return False
    norm_raw = _TR_CITY_ALIASES.get(norm_raw, norm_raw)
    target = normalize_tr_key(city_cfg["name"])
    return norm_raw == target


def parse_biletix_docs(
    docs: list[dict[str, Any]],
    city_id: str,
    city_cfg: dict[str, Any],
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    """
    Biletix Public Solr (`type:event`, `status:s01_onsale`) belgelerini seçili il
    için `SyncedEvent` listesine dönüştürür. Aynı mekân + başlık altındaki çoklu
    seansları en yakın yaklaşan tarihe indirger.
    """
    now = now_utc or dt.datetime.now(UTC_TZ)
    grouped: dict[tuple[str, str], dict[str, Any]] = {}

    for doc in docs:
        if not isinstance(doc, dict):
            continue
        raw_city = _first_str(doc.get("city"))
        if not _city_matches_target(raw_city, city_cfg):
            continue

        title = clamp_title(_first_str(doc.get("name")))
        if len(title) < 3:
            continue
        t_low = title.lower()
        if t_low in {"test", "deneme"} or any(p in t_low for p in _BILETIX_JUNK_PATTERNS):
            continue

        venue = _first_str(doc.get("venue")) or city_cfg["name"]
        if normalize_tr_key(venue) in {"online", "online etkinlik", "cevrimici"}:
            continue

        start_dt = _parse_iso_dt_tr(_first_str(doc.get("start")))
        if not start_dt or not is_within_sync_window(start_dt, now_utc=now):
            continue
        end_dt = _parse_iso_dt_tr(_first_str(doc.get("end")))
        ev_id = _first_str(doc.get("id"))
        if not ev_id:
            continue

        key = (normalize_tr_key(title), normalize_tr_key(venue))
        existing = grouped.get(key)
        if existing is None:
            grouped[key] = {
                "doc": doc,
                "title": title,
                "venue": venue,
                "start_dt": start_dt,
                "end_dt": end_dt,
                "ev_id": ev_id,
                "count": 1,
            }
        else:
            existing["count"] += 1
            if start_dt < existing["start_dt"]:
                existing["doc"] = doc
                existing["start_dt"] = start_dt
                existing["end_dt"] = end_dt
                existing["ev_id"] = ev_id

    results: list[SyncedEvent] = []
    for entry in grouped.values():
        doc = entry["doc"]
        title = entry["title"]
        venue = entry["venue"]
        start_dt: dt.datetime = entry["start_dt"]
        end_dt: dt.datetime | None = entry["end_dt"]
        ev_id = entry["ev_id"]
        count = entry["count"]

        cat = _first_str(doc.get("category")).upper()
        cat_label = _BILETIX_CATEGORY_LABELS.get(cat, "Etkinlik")
        t_low = title.lower()
        is_sport = cat == "SPORT" or bool(_SPORT_TITLE_RE.search(title))
        business_key = "official_sports" if is_sport else "tickets"

        expires_dt = start_dt + dt.timedelta(hours=4)
        if end_dt and end_dt > expires_dt:
            max_exp = now + dt.timedelta(days=89, hours=23)
            expires_dt = min(end_dt, max_exp)

        ev_url = f"https://www.biletix.com/etkinlik/{ev_id}/TURKIYE/tr"
        raw_img = _first_str(doc.get("image_url"))
        img_candidate = (
            raw_img
            if raw_img.startswith(("http://", "https://"))
            else (
                f"https://www.biletix.com/static/images/live/event/eventimages/{raw_img}"
                if raw_img
                else None
            )
        )
        img_url = sanitize_image_url(img_candidate)

        raw_desc = _first_str(doc.get("description"))
        if raw_desc and "<" in raw_desc:
            raw_desc = clean_whitespace(BeautifulSoup(raw_desc, "html.parser").get_text(" "))
        session_note = f" ({count} seans — diğer tarihler Biletix'te.)" if count > 1 else ""
        desc_body = (
            f"Kategori: {cat_label}. {raw_desc[:500] if raw_desc else f'{title} — {venue}.'}{session_note}"
        )

        district = resolve_district(city_cfg, venue, title)
        is_free = "ücretsiz" in t_low or "ucretsiz" in t_low
        results.append(
            SyncedEvent(
                source="biletix",
                business_key=business_key,
                city_id=city_id,
                district=district,
                title=title,
                description=build_attributed_description(desc_body, "Biletix", ev_url),
                event_start_at=start_dt,
                expires_at=expires_dt,
                source_url=ev_url,
                source_label="Biletix",
                price_type="free" if is_free else "paid",
                price_text="Ücretsiz" if is_free else "Bilet bilgisi Biletix'te",
                location_name=venue,
                location_maps_url=build_maps_url(venue, city_cfg["name"]),
                image_url=img_url,
                ticket_url=ev_url,
            )
        )

    return results


def fetch_biletix(
    session: requests.Session,
    city_id: str,
    city_cfg: dict[str, Any],
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    """
    Biletix Public Solr üzerinden tüm Türkiye'nin gelecek 90 günlük aktif
    etkinliklerini süreç başına yalnızca bir kez (3 sayfada) indirip önbellekler.
    """
    now = now_utc or dt.datetime.now(UTC_TZ)
    cache_key = "all_tr"
    if cache_key not in _BILETIX_DOCS_CACHE:
        start_iso = (now - dt.timedelta(hours=2)).strftime("%Y-%m-%dT%H:%M:%SZ")
        end_iso = (now + dt.timedelta(days=89, hours=20)).strftime("%Y-%m-%dT%H:%M:%SZ")
        all_docs: list[dict[str, Any]] = []
        s = requests.Session()
        s.headers.update(
            {
                "User-Agent": (
                    "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 "
                    "(KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36"
                ),
                "Accept-Language": "tr-TR,tr;q=0.9",
            }
        )
        try:
            page_size = 1000
            for page_idx in range(4):
                resp = http_get_with_retry(
                    s,
                    "https://www.biletix.com/solr/tr/select/",
                    params={
                        "q": "*:*",
                        "fq": [
                            "type:event",
                            "status:s01_onsale",
                            f"start:[{start_iso} TO {end_iso}]",
                        ],
                        "rows": page_size,
                        "start": page_idx * page_size,
                        "sort": "start asc",
                        "fl": "id,name,city,venue,category,subcategory,start,end,image_url,description",
                        "wt": "json",
                    },
                    timeout=15,
                )
                payload = resp.json().get("response") or {}
                docs = payload.get("docs") or []
                all_docs.extend(docs)
                num_found = int(payload.get("numFound") or 0)
                if len(all_docs) >= num_found or len(docs) < page_size:
                    break
        finally:
            s.close()
        _BILETIX_DOCS_CACHE[cache_key] = all_docs

    return parse_biletix_docs(_BILETIX_DOCS_CACHE[cache_key], city_id, city_cfg, now_utc=now)


def parse_mobilet_hits(
    hits: list[dict[str, Any]],
    city_id: str,
    city_cfg: dict[str, Any],
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    """
    Mobilet Public Search API (`POST /event/searchEvent`) kayıtlarını seçili il
    için `SyncedEvent` listesine dönüştürür.
    """
    now = now_utc or dt.datetime.now(UTC_TZ)
    min_start = now - dt.timedelta(hours=6)
    max_start = now + dt.timedelta(days=89, hours=20)
    grouped: dict[tuple[str, str], dict[str, Any]] = {}
    seen_ids: set[Any] = set()

    for hit in hits:
        if not isinstance(hit, dict):
            continue
        ev_id = hit.get("eventId")
        if not ev_id or ev_id in seen_ids:
            continue

        tag = clean_whitespace(str(hit.get("eventTag") or "")).upper()
        if tag in {"SOLDOUT", "CANCELLED", "POSTPONED", "PAST", "EXPIRED"}:
            continue

        loc_obj = hit.get("eventLocation") if isinstance(hit.get("eventLocation"), dict) else {}
        city_obj = loc_obj.get("city") if isinstance(loc_obj.get("city"), dict) else {}
        raw_city = clean_whitespace(str(city_obj.get("cityName") or ""))
        if not _city_matches_target(raw_city, city_cfg):
            continue

        title = clamp_title(str(hit.get("eventName") or ""))
        if len(title) < 3:
            continue

        # En yakın geçerli seans tarihini seç (çoklu seans / uzun sergi desteği)
        candidate_dates: list[dt.datetime] = []
        for ed in hit.get("eventDates") or []:
            if isinstance(ed, dict):
                d_dt = _parse_iso_dt_tr(ed.get("eventStartDate"))
                if d_dt and min_start <= d_dt <= max_start:
                    candidate_dates.append(d_dt)
        candidate_dates.sort()

        start_dt: dt.datetime | None = candidate_dates[0] if candidate_dates else None
        end_dt: dt.datetime | None = None
        end_ts = hit.get("eventEndDateTimestamp")
        if isinstance(end_ts, (int, float)) and end_ts > 0:
            end_dt = dt.datetime.fromtimestamp(end_ts, tz=UTC_TZ)

        if start_dt is None:
            start_ts = hit.get("eventStartDateTimestamp")
            if isinstance(start_ts, (int, float)) and start_ts > 0:
                start_dt = dt.datetime.fromtimestamp(start_ts, tz=UTC_TZ)
            else:
                start_dt = _parse_iso_dt_tr(hit.get("eventDate"))

        if start_dt is None:
            continue
        # Devam eden çok günlü sergi (start geçmişte ama end gelecekte) ise aktif tut
        if start_dt < min_start:
            if end_dt and end_dt > now + dt.timedelta(hours=1):
                start_dt = now
            else:
                continue
        if start_dt > max_start:
            continue

        seen_ids.add(ev_id)
        venue = clean_whitespace(str(loc_obj.get("locationName") or "")) or city_cfg["name"]
        key = (normalize_tr_key(title), normalize_tr_key(venue))
        existing = grouped.get(key)
        sess_add = max(1, len(candidate_dates))
        if existing is None:
            grouped[key] = {
                "hit": hit,
                "ev_id": ev_id,
                "title": title,
                "venue": venue,
                "start_dt": start_dt,
                "end_dt": end_dt,
                "tag": tag,
                "sessions": sess_add,
            }
        else:
            existing["sessions"] += sess_add
            if start_dt < existing["start_dt"]:
                existing["hit"] = hit
                existing["ev_id"] = ev_id
                existing["start_dt"] = start_dt
                existing["end_dt"] = end_dt
                existing["tag"] = tag

    results: list[SyncedEvent] = []
    for entry in grouped.values():
        hit = entry["hit"]
        ev_id = entry["ev_id"]
        title = entry["title"]
        venue = entry["venue"]
        start_dt = entry["start_dt"]
        end_dt = entry["end_dt"]
        tag = entry["tag"]
        sessions = entry["sessions"]

        expires_dt = start_dt + dt.timedelta(hours=4)
        if end_dt and end_dt > expires_dt:
            expires_dt = min(end_dt, max_start)

        is_parent = bool(hit.get("isParent"))
        ev_url = (
            f"https://mobilet.com/tr/parent-event-detail/{ev_id}/"
            if is_parent
            else f"https://mobilet.com/tr/event/{ev_id}/"
        )

        type_obj = hit.get("eventType") if isinstance(hit.get("eventType"), dict) else {}
        type_name = clean_whitespace(str(type_obj.get("eventTypeName") or ""))
        t_low = title.lower()
        is_sport = normalize_tr_key(type_name) == "spor" or bool(_SPORT_TITLE_RE.search(title))
        business_key = "official_sports" if is_sport else "tickets"

        img_obj = hit.get("eventHorizontalImage") if isinstance(hit.get("eventHorizontalImage"), dict) else {}
        img_url = sanitize_image_url(img_obj.get("url"))

        is_free = tag == "FREE" or "ücretsiz" in t_low or "ucretsiz" in t_low
        cat_prefix = f"Kategori: {type_name}. " if type_name else ""
        sess_note = f" ({sessions} seans — diğer tarihler Mobilet'te.)" if sessions > 1 else ""
        desc_body = f"{cat_prefix}{title} — {venue}.{sess_note}"

        district = resolve_district(city_cfg, venue, title)
        results.append(
            SyncedEvent(
                source="mobilet",
                business_key=business_key,
                city_id=city_id,
                district=district,
                title=title,
                description=build_attributed_description(desc_body, "Mobilet", ev_url),
                event_start_at=start_dt,
                expires_at=expires_dt,
                source_url=ev_url,
                source_label="Mobilet",
                price_type="free" if is_free else "paid",
                price_text="Ücretsiz" if is_free else "Bilet bilgisi Mobilet'te",
                location_name=venue,
                location_maps_url=build_maps_url(venue, city_cfg["name"]),
                image_url=img_url,
                ticket_url=ev_url,
            )
        )

    return results


def fetch_mobilet(
    session: requests.Session,
    city_id: str,
    city_cfg: dict[str, Any],
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    """
    Mobilet Public Search API üzerinden tüm Türkiye'nin aktif etkinliklerini
    süreç başına yalnızca bir kez (~3 sayfada) indirip önbellekler.
    """
    now = now_utc or dt.datetime.now(UTC_TZ)
    cache_key = "all_tr"
    if cache_key not in _MOBILET_HITS_CACHE:
        all_hits: list[dict[str, Any]] = []
        s = requests.Session()
        s.headers.update(
            {
                "User-Agent": (
                    "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 "
                    "(KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36"
                ),
                "Accept": "application/json, text/plain, */*",
                "Content-Type": "application/json",
                "Origin": "https://mobilet.com",
                "Referer": "https://mobilet.com/",
            }
        )
        try:
            limit = 100
            for page_idx in range(10):
                resp = s.post(
                    "https://api-v2.mobilet.com/event/searchEvent",
                    json={"search": "", "offset": page_idx * limit, "limit": limit},
                    timeout=12,
                )
                resp.raise_for_status()
                data = resp.json().get("data") or {}
                hits = data.get("hits") or []
                all_hits.extend(hits)
                est_total = int(data.get("estimatedTotalHits") or 0)
                if len(all_hits) >= est_total or len(hits) < limit:
                    break
        finally:
            s.close()
        _MOBILET_HITS_CACHE[cache_key] = all_hits

    return parse_mobilet_hits(_MOBILET_HITS_CACHE[cache_key], city_id, city_cfg, now_utc=now)


# ---------------------------------------------------------------------------
# 81 İl Passo, Biletinial, BiletimGO ve Bilet.com Adaptörleri
# ---------------------------------------------------------------------------

_PASSO_CITY_MAP_CACHE: dict[str, dict[str, int]] = {}
_BILETCOM_EVENTS_CACHE: dict[str, list[dict[str, Any]]] = {}

_BILETINIAL_CATEGORIES: tuple[tuple[str, str], ...] = (
    ("tiyatro", "Tiyatro"),
    ("muzik", "Müzik / Konser"),
    ("stand-up", "Stand-Up"),
    ("opera-bale", "Opera / Bale"),
    ("spor", "Spor"),
)

_BILETCOM_NON_EVENT_SLUGS = {
    "aktivite",
    "akvaryum",
    "arama",
    "cocuk",
    "festival",
    "hayvanat-bahcesi",
    "konser",
    "muze",
    "sergi",
    "spor",
    "stand-up",
    "tiyatro",
    "istanbul",
    "ankara",
    "izmir",
    "antalya",
    "bursa",
    "canakkale",
    "adana",
    "mersin",
    "eskisehir",
    "konya",
    "kocaeli",
    "gaziantep",
    "samsun",
    "trabzon",
    "mugla",
    "aydin",
    "denizli",
    "tekirdag",
    "balikesir",
}

_BROWSER_UA_STR = (
    "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 "
    "(KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36"
)


def parse_passo_events(
    items: list[dict[str, Any]],
    city_id: str,
    city_cfg: dict[str, Any],
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    """Passo Public Events API (`allevents`) yanıtını `SyncedEvent` listesine çevirir."""
    now = now_utc or dt.datetime.now(UTC_TZ)
    grouped: dict[tuple[str, str], dict[str, Any]] = {}

    for it in items:
        if not isinstance(it, dict):
            continue
        if it.get("cancelled") is True or it.get("eventType") == 2:
            continue
        ev_id = it.get("id")
        seo = clean_whitespace(str(it.get("seoUrl") or ""))
        raw_date = clean_whitespace(str(it.get("date") or ""))
        if not ev_id or not raw_date or raw_date.startswith("0001-"):
            continue
        start_dt = _parse_iso_dt_tr(raw_date)
        if not start_dt or not is_within_sync_window(start_dt, now_utc=now):
            continue
        end_dt = _parse_iso_dt_tr(str(it.get("endDate") or ""))

        raw_name = re.sub(
            rf"\s*\|\s*{re.escape(city_cfg['name'])}\s*$",
            "",
            str(it.get("name") or ""),
            flags=re.I,
        )
        title = clamp_title(raw_name)
        if len(title) < 3:
            continue
        venue = clean_whitespace(str(it.get("venueName") or "")) or city_cfg["name"]

        key = (normalize_tr_key(title), normalize_tr_key(venue))
        existing = grouped.get(key)
        if existing is None:
            grouped[key] = {
                "item": it,
                "ev_id": ev_id,
                "seo": seo,
                "title": title,
                "venue": venue,
                "start_dt": start_dt,
                "end_dt": end_dt,
                "count": 1,
            }
        else:
            existing["count"] += 1
            if start_dt < existing["start_dt"]:
                existing["item"] = it
                existing["ev_id"] = ev_id
                existing["seo"] = seo
                existing["start_dt"] = start_dt
                existing["end_dt"] = end_dt

    results: list[SyncedEvent] = []
    for entry in grouped.values():
        it = entry["item"]
        ev_id = entry["ev_id"]
        seo = entry["seo"]
        title = entry["title"]
        venue = entry["venue"]
        start_dt: dt.datetime = entry["start_dt"]
        end_dt: dt.datetime | None = entry["end_dt"]
        count = entry["count"]

        expires_dt = start_dt + dt.timedelta(hours=4)
        if end_dt and end_dt > expires_dt:
            expires_dt = min(end_dt, now + dt.timedelta(days=89, hours=20))

        ev_url = (
            f"https://www.passo.com.tr/tr/etkinlik/{seo}/{ev_id}"
            if seo
            else f"https://www.passo.com.tr/tr/etkinlik/{ev_id}"
        )
        t_low = title.lower()
        is_sport = bool(_SPORT_TITLE_RE.search(title)) or it.get("isEntertainment") is False
        business_key = "official_sports" if is_sport else "tickets"

        is_free = "ücretsiz" in t_low or "ucretsiz" in t_low
        sess_note = f" ({count} seans — diğer tarihler Passo'da.)" if count > 1 else ""
        desc_body = f"{title} — {venue}.{sess_note}"
        district = resolve_district(city_cfg, venue, title)

        # Not: image.passo.com.tr Referer olmadan 403 döndüğü için image_url=None bırakılır.
        results.append(
            SyncedEvent(
                source="passo",
                business_key=business_key,
                city_id=city_id,
                district=district,
                title=title,
                description=build_attributed_description(desc_body, "Passo", ev_url),
                event_start_at=start_dt,
                expires_at=expires_dt,
                source_url=ev_url,
                source_label="Passo",
                price_type="free" if is_free else "paid",
                price_text="Ücretsiz" if is_free else "Bilet bilgisi Passo'da",
                location_name=venue,
                location_maps_url=build_maps_url(venue, city_cfg["name"]),
                image_url=None,
                ticket_url=ev_url,
            )
        )
    return results


def fetch_passo(
    session: requests.Session,
    city_id: str,
    city_cfg: dict[str, Any],
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    """Passo Public API üzerinden 81 ilin aktif etkinliklerini çeker."""
    now = now_utc or dt.datetime.now(UTC_TZ)
    s = requests.Session()
    s.headers.update(
        {
            "User-Agent": _BROWSER_UA_STR,
            "Accept": "application/json, text/plain, */*",
            "Content-Type": "application/json",
            "Accept-Language": "tr-TR,tr;q=0.9",
        }
    )
    try:
        if "cities" not in _PASSO_CITY_MAP_CACHE:
            rc = s.get("https://ticketingweb.passo.com.tr/api/passoweb/getcities", timeout=10)
            rc.raise_for_status()
            mapping: dict[str, int] = {}
            for c in (rc.json().get("valueList") or []):
                if isinstance(c, dict) and c.get("id") and c.get("name"):
                    norm = normalize_tr_key(str(c["name"]))
                    norm = _TR_CITY_ALIASES.get(norm, norm)
                    mapping[norm] = int(c["id"])
            _PASSO_CITY_MAP_CACHE["cities"] = mapping

        city_map = _PASSO_CITY_MAP_CACHE["cities"]
        target_norm = normalize_tr_key(city_cfg["name"])
        passo_city_id = city_map.get(target_norm)
        if not passo_city_id:
            return []

        all_items: list[dict[str, Any]] = []
        page_size = 100
        for page_idx in range(5):
            rp = s.post(
                "https://ticketingweb.passo.com.tr/api/passoweb/allevents",
                json={
                    "CountRequired": True,
                    "HastagId": None,
                    "CityId": passo_city_id,
                    "date": None,
                    "VenueId": None,
                    "GenreId": None,
                    "LanguageId": 618,
                    "from": page_idx * page_size,
                    "size": page_size,
                },
                timeout=12,
            )
            rp.raise_for_status()
            payload = rp.json()
            chunk = payload.get("valueList") or []
            all_items.extend(chunk)
            total = int(payload.get("totalItemCount") or 0)
            if len(all_items) >= total or len(chunk) < page_size:
                break
        return parse_passo_events(all_items, city_id, city_cfg, now_utc=now)
    finally:
        s.close()


def parse_biletinial_html(
    html_text: str,
    city_id: str,
    city_cfg: dict[str, Any],
    category_slug: str,
    category_label: str,
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    """Biletinial `li.hpv2-event-card` SSR kartlarını `SyncedEvent` listesine çevirir."""
    if not html_text:
        return []
    now = now_utc or dt.datetime.now(UTC_TZ)
    soup = BeautifulSoup(html_text, "html.parser")
    results: list[SyncedEvent] = []
    seen_urls: set[str] = set()

    for card in soup.select("li.hpv2-event-card"):
        h3_a = card.select_one("h3 a[href]") or card.select_one("a.hpv2-event-card__visual[href]")
        if h3_a is None:
            continue
        raw_href = (h3_a.get("href") or "").strip()
        if not raw_href:
            continue
        ev_url = urllib.parse.urljoin("https://biletinial.com", raw_href)
        if ev_url in seen_urls:
            continue

        title = clamp_title(clean_whitespace(h3_a.get_text(" ") or h3_a.get("title") or ""))
        if len(title) < 3:
            continue

        card_text = clean_whitespace(card.get_text(" "))
        parsed_dt = oa.parse_turkish_date_range(card_text, now_utc=now)
        if parsed_dt is None:
            continue
        start_dt, end_dt = parsed_dt
        if not oa.is_event_active_in_window(start_dt, end_dt, now_utc=now):
            continue

        expires_dt = start_dt + dt.timedelta(hours=4)
        if end_dt and end_dt > expires_dt:
            expires_dt = min(end_dt, now + dt.timedelta(days=89, hours=20))

        addr = card.select_one("address")
        venue = clean_whitespace(addr.get_text(" ")) if addr else city_cfg["name"]
        if not venue:
            venue = city_cfg["name"]

        img_tag = card.select_one("img")
        raw_img = (img_tag.get("src") or img_tag.get("data-src")) if img_tag else None
        img_url = sanitize_image_url(
            urllib.parse.urljoin("https://biletinial.com", raw_img.strip())
            if isinstance(raw_img, str) and raw_img.strip()
            else None
        )

        # Başlangıç Fiyatı ₺850 / 850 TL
        price_type = "paid"
        price_text = "Bilet bilgisi Biletinial'da"
        low_txt = card_text.lower()
        if "ücretsiz" in low_txt or "ucretsiz" in low_txt:
            price_type = "free"
            price_text = "Ücretsiz"
        else:
            m_price = re.search(r"₺\s*([\d.]+(?:,\d+)?)|([\d.]+(?:,\d+)?)\s*(?:₺|TL)", card_text)
            if m_price:
                raw_num = (m_price.group(1) or m_price.group(2) or "").strip()
                if raw_num in {"0", "0,00"}:
                    price_type = "free"
                    price_text = "Ücretsiz"
                elif raw_num:
                    price_text = f"{raw_num} TL'den başlayan"

        is_sport = category_slug == "spor" or bool(_SPORT_TITLE_RE.search(title))
        business_key = "official_sports" if is_sport else "tickets"
        district = resolve_district(city_cfg, venue, title)

        seen_urls.add(ev_url)
        results.append(
            SyncedEvent(
                source="biletinial",
                business_key=business_key,
                city_id=city_id,
                district=district,
                title=title,
                description=build_attributed_description(
                    f"Kategori: {category_label}. {title} — {venue}.",
                    "Biletinial",
                    ev_url,
                ),
                event_start_at=start_dt,
                expires_at=expires_dt,
                source_url=ev_url,
                source_label="Biletinial",
                price_type=price_type,
                price_text=price_text,
                location_name=venue,
                location_maps_url=build_maps_url(venue, city_cfg["name"]),
                image_url=img_url,
                ticket_url=ev_url,
            )
        )
    return results


def fetch_biletinial(
    session: requests.Session,
    city_id: str,
    city_cfg: dict[str, Any],
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    """Biletinial 5 kategori sayfasını (tiyatro, müzik, stand-up, opera-bale, spor) eşzamanlı çeker."""
    from concurrent.futures import ThreadPoolExecutor

    now = now_utc or dt.datetime.now(UTC_TZ)

    def _fetch_cat(cat_pair: tuple[str, str]) -> list[SyncedEvent]:
        cat_slug, cat_label = cat_pair
        s = requests.Session()
        s.headers.update({"User-Agent": _BROWSER_UA_STR, "Accept-Language": "tr-TR,tr;q=0.9"})
        try:
            url = f"https://biletinial.com/tr-tr/{cat_slug}/{city_id}"
            resp = s.get(url, timeout=(5, 10))
            if resp.status_code != 200:
                return []
            return parse_biletinial_html(
                resp.text, city_id, city_cfg, cat_slug, cat_label, now_utc=now
            )
        except Exception:
            return []
        finally:
            s.close()

    results: list[SyncedEvent] = []
    seen_urls: set[str] = set()
    with ThreadPoolExecutor(max_workers=len(_BILETINIAL_CATEGORIES)) as pool:
        for chunk in pool.map(_fetch_cat, _BILETINIAL_CATEGORIES):
            for ev in chunk:
                if ev.source_url not in seen_urls:
                    seen_urls.add(ev.source_url)
                    results.append(ev)
    return results


def parse_biletimgo_html(
    html_text: str,
    city_id: str,
    city_cfg: dict[str, Any],
    base_url: str,
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    """BiletimGO `/sehir-etkinlikleri/{city_id}` `li.sehiretkli` kartlarını ayrıştırır."""
    if not html_text:
        return []
    now = now_utc or dt.datetime.now(UTC_TZ)
    soup = BeautifulSoup(html_text, "html.parser")
    results: list[SyncedEvent] = []
    seen_urls: set[str] = set()

    for li in soup.select("li.sehiretkli"):
        a_tag = li.select_one("a.get-ticket[href]") or li.select_one("a[href*='/etkinlik/']")
        if a_tag is None:
            continue
        raw_href = (a_tag.get("href") or "").strip()
        if not raw_href:
            continue
        ev_url = urllib.parse.urljoin(base_url, raw_href)
        if ev_url in seen_urls:
            continue

        title = clamp_title(clean_whitespace(li.get("data-etkinlikadi") or ""))
        venue_el = li.select_one(".info p span")
        venue = clean_whitespace(venue_el.get_text(" ")) if venue_el else city_cfg["name"]
        if len(title) < 3:
            p_el = li.select_one(".info p")
            if p_el:
                raw_p = clean_whitespace(p_el.get_text(" "))
                if venue and venue in raw_p:
                    raw_p = raw_p.replace(venue, "").strip()
                title = clamp_title(raw_p)
        if len(title) < 3:
            continue

        day_s = clean_whitespace((li.select_one(".date .day") or BeautifulSoup("", "html.parser")).get_text())
        mo_s = clean_whitespace((li.select_one(".date .month") or BeautifulSoup("", "html.parser")).get_text())
        yr_s = clean_whitespace((li.select_one(".date .year") or BeautifulSoup("", "html.parser")).get_text())
        date_str = f"{day_s} {mo_s} {yr_s}".strip()
        parsed_dt = oa.parse_turkish_date_range(date_str, now_utc=now)
        if parsed_dt is None:
            continue
        start_dt, end_dt = parsed_dt
        if not is_within_sync_window(start_dt, now_utc=now):
            continue

        img_tag = li.select_one("img[src]")
        raw_img = (img_tag.get("src") or "").strip() if img_tag else ""
        img_url = sanitize_image_url(urllib.parse.urljoin(base_url, raw_img) if raw_img else None)

        t_low = title.lower()
        is_free = "ücretsiz" in t_low or "ucretsiz" in t_low
        is_sport = bool(_SPORT_TITLE_RE.search(title))
        business_key = "official_sports" if is_sport else "tickets"
        district = resolve_district(city_cfg, venue, title)

        seen_urls.add(ev_url)
        results.append(
            SyncedEvent(
                source="biletimgo",
                business_key=business_key,
                city_id=city_id,
                district=district,
                title=title,
                description=build_attributed_description(
                    f"{title} — {venue}.",
                    "BiletimGO",
                    ev_url,
                ),
                event_start_at=start_dt,
                expires_at=end_dt or (start_dt + dt.timedelta(hours=5)),
                source_url=ev_url,
                source_label="BiletimGO",
                price_type="free" if is_free else "paid",
                price_text="Ücretsiz" if is_free else "Bilet bilgisi BiletimGO'da",
                location_name=venue or city_cfg["name"],
                location_maps_url=build_maps_url(venue or city_cfg["name"], city_cfg["name"]),
                image_url=img_url,
                ticket_url=ev_url,
            )
        )
    return results


def fetch_biletimgo(
    session: requests.Session,
    city_id: str,
    city_cfg: dict[str, Any],
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    """BiletimGO `/sehir-etkinlikleri/{city_id}` sayfasını çeker."""
    url = f"https://www.biletimgo.com/sehir-etkinlikleri/{city_id}"
    s = requests.Session()
    s.headers.update({"User-Agent": _BROWSER_UA_STR, "Accept-Language": "tr-TR,tr;q=0.9"})
    try:
        resp = s.get(url, timeout=(5, 10))
        if resp.status_code != 200:
            return []
        return parse_biletimgo_html(resp.text, city_id, city_cfg, url, now_utc=now_utc)
    except Exception:
        return []
    finally:
        s.close()


def parse_biletcom_cached_records(
    records: list[dict[str, Any]],
    city_id: str,
    city_cfg: dict[str, Any],
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    """Bilet.com önbelleğe alınmış `ld+json` etkinlik kayıtlarını hedef ile göre filtreler."""
    now = now_utc or dt.datetime.now(UTC_TZ)
    results: list[SyncedEvent] = []
    seen_urls: set[str] = set()

    for rec in records:
        ev_url = rec.get("url") or ""
        if not ev_url or ev_url in seen_urls:
            continue
        raw_city = clean_whitespace(str(rec.get("city") or ""))
        venue = clean_whitespace(str(rec.get("venue") or ""))
        title = clamp_title(str(rec.get("title") or ""))
        if len(title) < 3:
            continue

        # Şehir eşleştirme: önce ld+json addressLocality, yoksa başlık/mekân
        if raw_city:
            if not _city_matches_target(raw_city, city_cfg):
                continue
        else:
            target_norm = normalize_tr_key(city_cfg["name"])
            if target_norm not in normalize_tr_key(f"{title} {venue}"):
                continue

        start_dt = _parse_iso_dt_tr(rec.get("start_date"))
        end_dt = _parse_iso_dt_tr(rec.get("end_date"))
        if start_dt is None:
            continue
        if not oa.is_event_active_in_window(start_dt, end_dt, now_utc=now):
            continue

        expires_dt = start_dt + dt.timedelta(hours=8)
        if end_dt and end_dt > expires_dt:
            expires_dt = min(end_dt, now + dt.timedelta(days=89, hours=20))

        price_type = rec.get("price_type") or "paid"
        price_text = rec.get("price_text") or "Bilet bilgisi Bilet.com'da"
        desc = clean_whitespace(str(rec.get("description") or f"{title} — {venue or city_cfg['name']}."))
        loc = venue or city_cfg["name"]
        district = resolve_district(city_cfg, loc, title)
        is_sport = bool(_SPORT_TITLE_RE.search(title))

        seen_urls.add(ev_url)
        results.append(
            SyncedEvent(
                source="biletcom",
                business_key="official_sports" if is_sport else "tickets",
                city_id=city_id,
                district=district,
                title=title,
                description=build_attributed_description(desc[:500], "Bilet.com", ev_url),
                event_start_at=start_dt,
                expires_at=expires_dt,
                source_url=ev_url,
                source_label="Bilet.com",
                price_type=price_type,
                price_text=price_text,
                location_name=loc,
                location_maps_url=build_maps_url(loc, city_cfg["name"]),
                image_url=sanitize_image_url(rec.get("image_url")),
                ticket_url=ev_url,
            )
        )
    return results


def fetch_biletcom(
    session: requests.Session,
    city_id: str,
    city_cfg: dict[str, Any],
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    """
    Bilet.com `/etkinlik` vitrinindeki tüm aktif etkinlik/müze/deneyim sayfalarının
    `schema.org ld+json` verilerini süreç başına yalnızca bir kez paralel indirip önbellekler.
    """
    from concurrent.futures import ThreadPoolExecutor

    now = now_utc or dt.datetime.now(UTC_TZ)
    cache_key = "all_tr"
    if cache_key not in _BILETCOM_EVENTS_CACHE:
        records: list[dict[str, Any]] = []
        s = requests.Session()
        s.headers.update({"User-Agent": _BROWSER_UA_STR, "Accept-Language": "tr-TR,tr;q=0.9"})
        try:
            resp = s.get("https://www.bilet.com/etkinlik", timeout=(5, 12))
            resp.raise_for_status()
            soup = BeautifulSoup(resp.text, "html.parser")
            card_hints: dict[str, dict[str, str | None]] = {}
            for a in soup.find_all("a", href=True):
                h = (a.get("href") or "").strip()
                m = re.match(r"^https://www\.bilet\.com/etkinlik/([a-z0-9\-]+)$", h)
                if not m:
                    continue
                slug = m.group(1)
                if slug in _BILETCOM_NON_EVENT_SLUGS:
                    continue
                txt = clean_whitespace(a.get_text(" "))
                img = a.find("img")
                img_u = (img.get("src") or img.get("data-src")) if img else None
                m_p = re.search(r"([\d.]+(?:,\d+)?)\s*TL", txt)
                price_hint = f"{m_p.group(1)} TL'den başlayan" if m_p else None
                prev = card_hints.get(h) or {}
                card_hints[h] = {
                    "price_hint": price_hint or prev.get("price_hint"),
                    "image_hint": img_u or prev.get("image_hint"),
                }

            def _fetch_detail(item: tuple[str, dict[str, str | None]]) -> dict[str, Any] | None:
                url, hints = item
                ds = requests.Session()
                ds.headers.update({"User-Agent": _BROWSER_UA_STR, "Accept-Language": "tr-TR,tr;q=0.9"})
                try:
                    dr = ds.get(url, timeout=(5, 10))
                    if dr.status_code != 200:
                        return None
                    ld_evs = _extract_jsonld_events(dr.text)
                    if not ld_evs:
                        return None
                    ev = ld_evs[0]
                    loc = ev.get("location") if isinstance(ev.get("location"), dict) else {}
                    addr = loc.get("address") if isinstance(loc.get("address"), dict) else {}
                    p_type, p_text = _extract_offer_price(ev.get("offers"))
                    if p_text == "Bilet bilgisi kaynak sitede" and hints.get("price_hint"):
                        p_text = str(hints["price_hint"])
                    elif p_text == "Bilet bilgisi kaynak sitede":
                        p_text = "Bilet bilgisi Bilet.com'da"
                    img_val = hints.get("image_hint") or ev.get("image")
                    if isinstance(img_val, list) and img_val:
                        img_val = img_val[0]
                    return {
                        "url": url,
                        "title": ev.get("name"),
                        "description": ev.get("description"),
                        "start_date": ev.get("startDate"),
                        "end_date": ev.get("endDate"),
                        "venue": loc.get("name"),
                        "city": addr.get("addressLocality"),
                        "image_url": img_val if isinstance(img_val, str) else None,
                        "price_type": p_type,
                        "price_text": p_text,
                    }
                except Exception:
                    return None
                finally:
                    ds.close()

            with ThreadPoolExecutor(max_workers=8) as pool:
                for rec in pool.map(_fetch_detail, list(card_hints.items())[:50]):
                    if rec:
                        records.append(rec)
        except Exception:
            records = []
        finally:
            s.close()
        _BILETCOM_EVENTS_CACHE[cache_key] = records

    return parse_biletcom_cached_records(_BILETCOM_EVENTS_CACHE[cache_key], city_id, city_cfg, now_utc=now)


# ---------------------------------------------------------------------------
# Kaynaklar Arası Tekilleştirme (Deduplication)
# ---------------------------------------------------------------------------

def _event_fingerprint(title: str, event_start_at: dt.datetime) -> tuple[str, str]:
    """(alphanumeric_normalized_title, YYYY-MM-DD in Europe/Istanbul) parmak izi."""
    compact = re.sub(r"[^a-z0-9]+", "", normalize_tr_key(title))
    tr_day = event_start_at.astimezone(TR_TZ).strftime("%Y-%m-%d")
    return (compact, tr_day)


def _source_rank_from_url(source_url: str | None) -> int:
    u = (source_url or "").lower()
    if "biletinial.com" in u:
        return 8
    if "enjoyvent.com" in u:
        return 7
    if "mobilet.com" in u:
        return 6
    if "biletimgo.com" in u:
        return 5
    if "bilet.com" in u:
        return 4
    if "passo.com.tr" in u:
        return 3
    if "biletix.com" in u:
        return 2
    if "etkinlik.io" in u:
        return 1
    return 9  # resmî / belediye / üniversite / federasyon / fuar


def _event_quality_score(
    image_url: str | None,
    price_type: str | None,
    price_text: str | None,
    source_url: str | None,
) -> tuple[int, int, int]:
    """
    Aynı etkinlik birden fazla kaynaktan geldiğinde en zengin kartı seçmek için
    kalite skoru: (gerçek_afiş_var_mı, kesin_fiyat_veya_ücretsiz_mi, kaynak_önceliği).
    """
    has_img = 1 if (image_url and str(image_url).strip()) else 0
    has_price = 1 if (
        price_type == "free"
        or (price_text and bool(re.search(r"\d", str(price_text))))
    ) else 0
    return (has_img, has_price, _source_rank_from_url(source_url))


def deduplicate_events(events: list[SyncedEvent]) -> list[SyncedEvent]:
    """
    Aynı etkinliği farklı kaynaklardan (örn. Biletinial + Biletix + Etkinlik.io)
    geldiğinde kalite skoruna (afiş > fiyat > kaynak önceliği) göre tekilleştirir.
    """
    ordered = sorted(
        events,
        key=lambda e: (
            -_event_quality_score(e.image_url, e.price_type, e.price_text, e.source_url)[0],
            -_event_quality_score(e.image_url, e.price_type, e.price_text, e.source_url)[1],
            SOURCE_PRIORITY.get(e.source, 99),
            e.event_start_at,
        ),
    )

    seen_urls: set[str] = set()
    seen_fingerprints: set[tuple[str, str]] = set()
    unique: list[SyncedEvent] = []

    for ev in ordered:
        if ev.source_url in seen_urls:
            continue
        fp = _event_fingerprint(ev.title, ev.event_start_at)
        if fp[0] and fp in seen_fingerprints:
            continue

        seen_urls.add(ev.source_url)
        if fp[0]:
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

    def fetch_existing_city_events(
        self, city_id: str
    ) -> tuple[dict[str, str], dict[tuple[str, str], dict[str, Any]]]:
        """
        Dönüş:
          - url_map: {source_url: post_id}
          - fp_map : {(norm_title, YYYY-MM-DD): {"id": post_id, "score": (img, price, rank)}}
        Farklı zamanlarda çalışan kaynaklar (örn. Biletix vs Biletinial) arasında
        tekrarlı ilan oluşmasını veritabanı düzeyinde engeller.
        """
        url_map: dict[str, str] = {}
        fp_map: dict[tuple[str, str], dict[str, Any]] = {}
        offset = 0
        page_size = 1000
        now_iso = (dt.datetime.now(UTC_TZ) - dt.timedelta(days=2)).isoformat()
        while True:
            resp = self.session.get(
                f"{self.base_url}/rest/v1/posts",
                params={
                    "select": "id,title,image_url,event_start_at,meta",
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
                    url_map[src] = row["id"]
                raw_start = row.get("event_start_at")
                raw_title = row.get("title") or ""
                if raw_start and raw_title:
                    parsed_dt = _parse_iso_dt_tr(raw_start)
                    if parsed_dt is not None:
                        fp = _event_fingerprint(raw_title, parsed_dt)
                        if fp[0]:
                            score = _event_quality_score(
                                row.get("image_url"),
                                meta.get("price_type"),
                                meta.get("price_text"),
                                src if isinstance(src, str) else None,
                            )
                            prev_fp = fp_map.get(fp)
                            if prev_fp is None or score > prev_fp["score"]:
                                fp_map[fp] = {"id": row["id"], "score": score}
            if len(rows) < page_size:
                break
            offset += page_size
        return url_map, fp_map

    def fetch_existing_source_urls(self, city_id: str) -> dict[str, str]:
        """Geriye dönük uyumlu yardımcı: {source_url: post_id}."""
        url_map, _ = self.fetch_existing_city_events(city_id)
        return url_map

    def upsert_events(
        self,
        city_id: str,
        city_cfg: dict[str, Any],
        events: list[SyncedEvent],
        *,
        existing_urls: dict[str, str] | None = None,
        existing_fingerprints: dict[tuple[str, str], dict[str, Any]] | None = None,
    ) -> dict[str, int]:
        if not events:
            return {"inserted": 0, "skipped_existing": 0, "upgraded": 0}

        if existing_urls is None or existing_fingerprints is None:
            fetched_urls, fetched_fps = self.fetch_existing_city_events(city_id)
            existing = dict(existing_urls) if existing_urls is not None else fetched_urls
            fp_map = dict(existing_fingerprints) if existing_fingerprints is not None else fetched_fps
        else:
            existing = dict(existing_urls)
            fp_map = dict(existing_fingerprints)

        to_insert: list[SyncedEvent] = []
        to_upgrade: list[tuple[str, SyncedEvent, tuple[int, int, int]]] = []
        skipped = 0

        for ev in events:
            if ev.source_url in existing:
                skipped += 1
                continue
            fp = _event_fingerprint(ev.title, ev.event_start_at)
            ev_score = _event_quality_score(ev.image_url, ev.price_type, ev.price_text, ev.source_url)
            if fp[0] and fp in fp_map:
                if ev_score > fp_map[fp]["score"]:
                    to_upgrade.append((fp_map[fp]["id"], ev, ev_score))
                    fp_map[fp] = {"id": fp_map[fp]["id"], "score": ev_score}
                else:
                    skipped += 1
                continue
            to_insert.append(ev)
            if fp[0]:
                fp_map[fp] = {"id": "pending", "score": ev_score}

        if not to_insert and not to_upgrade:
            return {"inserted": 0, "skipped_existing": skipped, "upgraded": 0}

        biz_ids: dict[str, str] = {}
        needed_keys = {ev.business_key for ev in to_insert} | {ev.business_key for _, ev, _ in to_upgrade}
        for key in needed_keys:
            cfg = city_cfg["ghost_businesses"][key]
            biz_ids[key] = self.ensure_ghost_business(city_id, cfg)

        upgraded = 0
        for post_id, ev, _ in to_upgrade:
            biz_id = biz_ids[ev.business_key]
            payload = ev.to_post_payload(biz_id)
            patch_body = {
                "title": payload["title"],
                "description": payload["description"],
                "image_url": payload["image_url"],
                "event_start_at": payload["event_start_at"],
                "expires_at": payload["expires_at"],
                "meta": payload["meta"],
            }
            resp = self.session.patch(
                f"{self.base_url}/rest/v1/posts",
                params={"id": f"eq.{post_id}"},
                headers={"Prefer": "return=minimal"},
                json=patch_body,
                timeout=20,
            )
            if resp.status_code == 409:
                skipped += 1
                continue
            resp.raise_for_status()
            existing[ev.source_url] = post_id
            upgraded += 1

        inserted = 0
        for ev in to_insert:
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

        return {"inserted": inserted, "skipped_existing": skipped, "upgraded": upgraded}

    def cleanup_expired_bot_events(self, retention_days: int = 14) -> int:
        """
        Süresi `retention_days` (varsayılan 14) günden önce dolmuş yalnızca bot/otomasyon
        etkinliklerini (`meta->>source_url IS NOT NULL`) siler; topluluk/kullanıcı
        paylaşımlarına dokunmaz. Supabase 500 MB ücretsiz kotasını korur.
        """
        cutoff_iso = (dt.datetime.now(UTC_TZ) - dt.timedelta(days=retention_days)).isoformat()
        resp = self.session.delete(
            f"{self.base_url}/rest/v1/posts",
            params={
                "type": "eq.event",
                "expires_at": f"lt.{cutoff_iso}",
                "meta->>source_url": "not.is.null",
            },
            headers={"Prefer": "return=representation"},
            timeout=30,
        )
        resp.raise_for_status()
        deleted = resp.json()
        return len(deleted) if isinstance(deleted, list) else 0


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
                    },
                    "official_culture": {
                        "name": f"{cname} Belediye & Kültür Takvimi",
                        "category": "etkinlik_mekani",
                        "district": default_district,
                        "phone": "+908500000000",
                        "maps_url": maps_url,
                        "address": f"{default_district}, {cname}",
                        "description": (
                            f"{cname} belediyelerinin resmî kültür, sanat, "
                            "sergi, konser ve atölye etkinlik duyuruları."
                        ),
                    },
                    "official_sports": {
                        "name": f"{cname} Gençlik ve Spor Duyuruları",
                        "category": "spor_salonu",
                        "district": default_district,
                        "phone": "+908500000000",
                        "maps_url": maps_url,
                        "address": f"{default_district}, {cname}",
                        "description": (
                            f"{cname} Gençlik ve Spor İl Müdürlüğü resmî spor, "
                            "turnuva, koşu ve gençlik etkinlik duyuruları."
                        ),
                    },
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
    official_cfg: dict[str, Any] | None = None,
    official_telemetry: list[dict[str, Any]] | None = None,
    geocoder: vg.VenueGeocoder | None = None,
) -> tuple[dict[str, Any], list[SyncedEvent]]:
    existing_urls: dict[str, str] | None = None
    existing_fps: dict[tuple[str, str], dict[str, Any]] | None = None
    if client is not None:
        try:
            existing_urls, existing_fps = client.fetch_existing_city_events(city_id)
        except Exception as exc:
            print(f"[WARN] {city_id} mevcut etkinlik sorgusu hatası: {exc}", file=sys.stderr)
            existing_urls = None
            existing_fps = None

    existing_url_set = set(existing_urls.keys()) if existing_urls else None
    loaded_official_cfg = official_cfg

    all_events: list[SyncedEvent] = []
    source_stats: list[dict[str, Any]] = []

    for src in requested_sources:
        try:
            if src == "major_events":
                fetched = fetch_major_events(city_id, city_cfg)
            elif src == "official_api":
                if loaded_official_cfg is None:
                    loaded_official_cfg = oa.load_official_sources_config()
                fetched = oa.fetch_official_api_events(
                    session,
                    city_id,
                    city_cfg,
                    config=loaded_official_cfg,
                    telemetry=official_telemetry,
                )
            elif src == "official_ssr":
                if loaded_official_cfg is None:
                    loaded_official_cfg = oa.load_official_sources_config()
                fetched = oa.fetch_official_ssr_events(
                    session,
                    city_id,
                    city_cfg,
                    config=loaded_official_cfg,
                    telemetry=official_telemetry,
                )
            elif src == "official_gsb":
                if loaded_official_cfg is None:
                    loaded_official_cfg = oa.load_official_sources_config()
                fetched = oa.fetch_official_gsb_events(
                    session,
                    city_id,
                    city_cfg,
                    config=loaded_official_cfg,
                )
            elif src == "official_tsf":
                if loaded_official_cfg is None:
                    loaded_official_cfg = oa.load_official_sources_config()
                fetched = oa.fetch_official_tsf_events(
                    session,
                    city_id,
                    city_cfg,
                    config=loaded_official_cfg,
                )
            elif src == "biletinial":
                fetched = fetch_biletinial(session, city_id, city_cfg)
            elif src == "enjoyvent":
                fetched = fetch_enjoyvent(
                    session,
                    city_id,
                    city_cfg,
                    fetch_details=fetch_details,
                    existing_source_urls=existing_url_set,
                    max_new_details=max_new_details,
                )
            elif src == "mobilet":
                fetched = fetch_mobilet(session, city_id, city_cfg)
            elif src == "biletimgo":
                fetched = fetch_biletimgo(session, city_id, city_cfg)
            elif src == "biletcom":
                fetched = fetch_biletcom(session, city_id, city_cfg)
            elif src == "passo":
                fetched = fetch_passo(session, city_id, city_cfg)
            elif src == "biletix":
                fetched = fetch_biletix(session, city_id, city_cfg)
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
    if geocoder is not None and unique_events:
        try:
            geocoder.enrich_events(unique_events, city_id, city_cfg)
        except Exception as exc:
            print(f"[WARN] {city_id} mekan geocoding hatası: {exc}", file=sys.stderr)
    db_result: dict[str, int] | None = None
    if not dry_run and client is not None:
        try:
            db_result = client.upsert_events(
                city_id,
                city_cfg,
                unique_events,
                existing_urls=existing_urls,
                existing_fingerprints=existing_fps,
            )
        except Exception as exc:
            source_stats.append({"source": "supabase_upsert", "fetched": 0, "error": str(exc)})
            db_result = {"inserted": 0, "skipped_existing": 0, "upgraded": 0}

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
        help="Şehir slug, virgüllü liste (ör. izmir,istanbul) veya 'all-active' (varsayılan: all-active)",
    )
    parser.add_argument(
        "--sources",
        default="major_events,official_api,official_ssr,official_gsb,official_tsf,biletinial,enjoyvent,mobilet,biletimgo,biletcom,passo,biletix,etkinlikio",
        help="Virgülle ayrılmış 81 il kaynak listesi",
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
    official_cfg = oa.load_official_sources_config()
    session = requests.Session()
    session.headers.update({"User-Agent": USER_AGENT, "Accept-Language": "tr-TR,tr;q=0.9"})

    city_reports: list[dict[str, Any]] = []
    exported_events: list[dict[str, Any]] = []
    official_telemetry: list[dict[str, Any]] = []
    geocoder = vg.VenueGeocoder(
        supabase_url=supabase_url,
        service_role_key=service_key,
        enable_nominatim=not args.dry_run,
        max_nominatim_per_city=8,
    )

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
            official_cfg=official_cfg,
            official_telemetry=official_telemetry,
            geocoder=geocoder,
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

    # Veri kaynağı sağlık takibi & bozulma alarmı (GitHub Issue + e-posta)
    if not args.dry_run and supabase_url and service_key:
        try:
            health_res = sh.run_health_check_and_alert(
                supabase_url,
                service_key,
                city_reports,
                official_telemetry,
                requested_sources,
                dry_run=args.dry_run,
            )
            health_line = (
                f"\n### Kaynak Sağlık Özeti\n"
                f"- **Değerlendirilen kaynak:** `{health_res['evaluated']}`\n"
                f"- **🔴 Bozuk (2+ gün veri yok / hata):** `{health_res['broken']}`\n"
                f"- **🟡 Ani çöküş uyarısı:** `{health_res['warnings']}`\n"
                f"- **✅ Düzelen:** `{health_res['recovered']}`\n"
            )
            if health_res.get("issue_url"):
                health_line += f"- **Alarm Issue:** {health_res['issue_url']}\n"
            print(health_line)
            summary_path = os.environ.get("GITHUB_STEP_SUMMARY")
            if summary_path:
                with open(summary_path, "a", encoding="utf-8") as fh:
                    fh.write(health_line)
        except Exception as exc:
            print(f"[WARN] Kaynak sağlık kontrolü hatası: {exc}", file=sys.stderr)

    # 14 günden eski süresi dolmuş bot etkinliklerini otomatik temizle
    if not args.dry_run and client is not None:
        try:
            purged = client.cleanup_expired_bot_events(retention_days=14)
            if purged > 0:
                print(f"[CLEANUP] 14 günden eski {purged} geçmiş bot etkinliği temizlendi.")
        except Exception as exc:
            print(f"[WARN] Geçmiş etkinlik temizleme hatası: {exc}", file=sys.stderr)

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
