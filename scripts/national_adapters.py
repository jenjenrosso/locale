#!/usr/bin/env python3
"""
Locale — Ulusal Çok-Şehirli Resmî & Spor Federasyonu Adaptörleri (Paket 2).

Tek geçişli önbellekli (81 il boyunca kaynak başına 1 HTTP isteği):
  1. GSB E-Genç (`e-genc.gsb.gov.tr`)              — 81 il ücretsiz gençlik/kültür/spor faaliyetleri
  2. Türkiye Badminton Federasyonu                 — gömülü JSON faaliyet takvimi
  3. Türkiye Yüzme Federasyonu (TYF)               — SSR yarışma tablosu
  4. Türkiye Masa Tenisi Federasyonu (TMTF)        — SSR takvim kartları
  5. Türkiye Okçuluk Federasyonu                   — WordPress REST + detay tarih/il çıkarımı
  6. Türkiye Oryantiring Federasyonu               — SSR duyuru kartları
  7. Türkiye Dağcılık Federasyonu (TDF)            — Google Sheets CSV (çok-illi fan-out)
  8. Devlet Tiyatroları (`devtiyatro.gov.tr`)      — plays-sitemap.xml + ld+json TheaterEvent
"""

from __future__ import annotations

import csv
import datetime as dt
import html
import io
import json
import re
import urllib.parse
from concurrent.futures import ThreadPoolExecutor
from typing import TYPE_CHECKING, Any

import requests
from bs4 import BeautifulSoup

import official_adapters as oa

if TYPE_CHECKING:
    from sync_events import SyncedEvent

UTC_TZ = dt.timezone.utc
TR_TZ = dt.timezone(dt.timedelta(hours=3))

# Çalışma başına tek geçişli önbellekler (81 il döngüsünde tekrar istek atmaz)
_BADMINTON_CACHE: dict[str, list[dict[str, Any]] | None] = {}
_TYF_CACHE: dict[str, str | None] = {}
_TMTF_CACHE: dict[str, str | None] = {}
_OKCULUK_CACHE: dict[str, list[dict[str, Any]] | None] = {}
_ORYANTIRING_CACHE: dict[str, str | None] = {}
_TDF_CACHE: dict[str, str | None] = {}
_DEVTIYATRO_CACHE: dict[str, list[dict[str, Any]] | None] = {}
_NATIONAL_ERRORS: dict[str, str | None] = {}
_EGENC_CONSECUTIVE_NET_ERRORS = 0


def reset_caches() -> None:
    global _EGENC_CONSECUTIVE_NET_ERRORS
    _BADMINTON_CACHE.clear()
    _TYF_CACHE.clear()
    _TMTF_CACHE.clear()
    _OKCULUK_CACHE.clear()
    _ORYANTIRING_CACHE.clear()
    _TDF_CACHE.clear()
    _DEVTIYATRO_CACHE.clear()
    _NATIONAL_ERRORS.clear()
    _EGENC_CONSECUTIVE_NET_ERRORS = 0


def _city_matches(text: str, city_cfg: dict[str, Any]) -> bool:
    """Metnin hedef ile ait olup olmadığını kelime sınırı + Türkçe normalize ile kontrol eder."""
    if not text:
        return False
    import sync_events as se

    norm_text = se.normalize_tr_key(text)
    target = se.normalize_tr_key(city_cfg["name"])
    if re.search(rf"(?:^|\b){re.escape(target)}(?:\b|$)", norm_text):
        return True
    # Alias: Afyon -> Afyonkarahisar, Maraş -> Kahramanmaraş, Antep -> Gaziantep, Urfa -> Şanlıurfa, İçel -> Mersin
    aliases = {
        "afyonkarahisar": ("afyon",),
        "kahramanmaras": ("maras", "k.maras", "kmaras"),
        "gaziantep": ("antep",),
        "sanliurfa": ("urfa",),
        "mersin": ("icel",),
        "kocaeli": ("izmit",),
        "sakarya": ("adapazari",),
        "hatay": ("antakya", "iskenderun"),
    }
    for alias in aliases.get(city_cfg.get("id", ""), ()):
        if re.search(rf"(?:^|\b){re.escape(alias)}(?:\b|$)", norm_text):
            return True
    return False


def _parse_iso_date(raw: str | None) -> dt.datetime | None:
    if not raw or not isinstance(raw, str):
        return None
    s = raw.strip()
    m = re.match(r"^(\d{4})-(\d{2})-(\d{2})(?:[T ](\d{2}):(\d{2}))?", s)
    if not m:
        return None
    try:
        y, mo, d = int(m.group(1)), int(m.group(2)), int(m.group(3))
        hh = int(m.group(4)) if m.group(4) else 10
        mm = int(m.group(5)) if m.group(5) else 0
        return dt.datetime(y, mo, d, hh, mm, tzinfo=TR_TZ).astimezone(UTC_TZ)
    except ValueError:
        return None


# ---------------------------------------------------------------------------
# 1. Türkiye Badminton Federasyonu (gömülü JSON dizi)
# ---------------------------------------------------------------------------

def parse_badminton_items(
    items: list[dict[str, Any]],
    city_id: str,
    city_cfg: dict[str, Any],
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    now = now_utc or dt.datetime.now(UTC_TZ)
    results: list[SyncedEvent] = []
    seen_urls: set[str] = set()

    for it in items:
        if not isinstance(it, dict):
            continue
        loc_raw = oa._clean(str(it.get("y") or ""))
        if not loc_raw or "türkiye" not in oa._tr_lower(loc_raw) and "turkiye" not in loc_raw.lower():
            # Yurt dışı organizasyonları ele
            if not _city_matches(loc_raw, city_cfg):
                continue
        if not _city_matches(loc_raw, city_cfg):
            continue

        title = oa._clean(str(it.get("n") or ""))
        if len(title) < 4:
            continue
        start_dt = _parse_iso_date(it.get("a"))
        end_dt = _parse_iso_date(it.get("b")) or start_dt
        if start_dt is None:
            continue
        if end_dt:
            end_dt = end_dt.replace(hour=20, minute=59)

        ev_url = oa._clean(str(it.get("u") or "")) or "https://www.badminton.org.tr/faaliyet-takvimi"
        if ev_url in seen_urls:
            continue

        venue = loc_raw.replace(", Türkiye", "").strip()
        ev = oa._build_event(
            source="official_api",
            business_key="official_sports",
            city_id=city_id,
            city_cfg=city_cfg,
            institution="Türkiye Badminton Federasyonu",
            title=title,
            body=f"Türkiye Badminton Federasyonu faaliyet takvimi. Yer: {venue}.",
            start_utc=start_dt,
            end_utc=end_dt,
            source_url=ev_url,
            location_name=venue,
            price_type="paid",
            price_text="Bilgi federasyon sitesinde",
            now_utc=now,
        )
        if ev:
            seen_urls.add(ev_url)
            results.append(ev)
    return results


def fetch_badminton_events(
    session: requests.Session,
    city_id: str,
    city_cfg: dict[str, Any],
    *,
    url: str = "https://www.badminton.org.tr/faaliyet-takvimi",
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    if url not in _BADMINTON_CACHE:
        s = oa._worker_session(session)
        try:
            resp = oa._http_get_soft(s, url, timeout=(5, 12), retries=1)
            resp.encoding = "utf-8"
            m = re.search(r'\[\{"n":.*?\}\]', resp.text, re.S)
            _BADMINTON_CACHE[url] = json.loads(m.group(0)) if m else []
            _NATIONAL_ERRORS["official:nat_badminton"] = None
        except Exception as exc:
            _BADMINTON_CACHE[url] = None
            _NATIONAL_ERRORS["official:nat_badminton"] = str(exc)[:300]
        finally:
            s.close()
    items = _BADMINTON_CACHE.get(url)
    if not items:
        return []
    return parse_badminton_items(items, city_id, city_cfg, now_utc=now_utc)


# ---------------------------------------------------------------------------
# 2. Türkiye Yüzme Federasyonu (TYF) — SSR tablo
# ---------------------------------------------------------------------------

def parse_tyf_yuzme_html(
    html_text: str,
    city_id: str,
    city_cfg: dict[str, Any],
    base_url: str = "https://www.tyf.gov.tr/spor/yuzme/yarismalar.html",
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    if not html_text:
        return []
    now = now_utc or dt.datetime.now(UTC_TZ)
    soup = BeautifulSoup(html_text, "html.parser")
    results: list[SyncedEvent] = []
    seen_ids: set[str] = set()

    for sp in soup.select("span[data-id][data-name]"):
        cid_val = (sp.get("data-id") or "").strip()
        title = oa._clean(sp.get("data-name") or sp.get_text(" "))
        if not cid_val or cid_val in seen_ids or len(title) < 4:
            continue
        tr = sp.find_parent("tr")
        row_text = oa._clean(tr.get_text(" ")) if tr else title
        # "05.02.2027 - 07.02.2027 / Giresun"
        m = re.search(r"(\d{2}\.\d{2}\.\d{4})\s*[-–]\s*(\d{2}\.\d{2}\.\d{4})\s*/\s*([A-Za-zÇĞİÖŞÜçğıöşü\s]+)", row_text)
        if not m:
            continue
        city_part = oa._clean(m.group(3)).split("Türkiye")[0].split("İl Temsilciliği")[0].strip()
        if not _city_matches(city_part, city_cfg):
            continue

        parsed_dt = oa.parse_turkish_date_range(f"{m.group(1)} - {m.group(2)}", now_utc=now)
        if parsed_dt is None:
            continue
        start_dt, end_dt = parsed_dt
        ev_url = f"https://www.tyf.gov.tr/spor/yuzme/yarismalar/sporcu-listesi/{cid_val}"

        ev = oa._build_event(
            source="official_api",
            business_key="official_sports",
            city_id=city_id,
            city_cfg=city_cfg,
            institution="Türkiye Yüzme Federasyonu (TYF)",
            title=title,
            body=f"Türkiye Yüzme Federasyonu yarışma takvimi. Şehir: {city_cfg['name']} (sporcu katılımı vizeye tabidir).",
            start_utc=start_dt,
            end_utc=end_dt,
            source_url=ev_url,
            location_name=city_cfg["name"],
            price_type="paid",
            price_text="Bilgi TYF'de",
            now_utc=now,
        )
        if ev:
            seen_ids.add(cid_val)
            results.append(ev)
    return results


def fetch_tyf_yuzme_events(
    session: requests.Session,
    city_id: str,
    city_cfg: dict[str, Any],
    *,
    url: str = "https://www.tyf.gov.tr/spor/yuzme/yarismalar.html",
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    if url not in _TYF_CACHE:
        s = oa._worker_session(session)
        try:
            resp = oa._http_get_soft(s, url, timeout=(5, 12), retries=1)
            resp.encoding = "utf-8"
            _TYF_CACHE[url] = resp.text
            _NATIONAL_ERRORS["official:nat_tyf_yuzme"] = None
        except Exception as exc:
            _TYF_CACHE[url] = None
            _NATIONAL_ERRORS["official:nat_tyf_yuzme"] = str(exc)[:300]
        finally:
            s.close()
    html_text = _TYF_CACHE.get(url)
    if not html_text:
        return []
    return parse_tyf_yuzme_html(html_text, city_id, city_cfg, url, now_utc=now_utc)


# ---------------------------------------------------------------------------
# 3. Türkiye Masa Tenisi Federasyonu (TMTF) — SSR <article> kartları
# ---------------------------------------------------------------------------

_SHORT_TR_MONTHS = {
    "oca": "Ocak",
    "sub": "Şubat",
    "şub": "Şubat",
    "mar": "Mart",
    "nis": "Nisan",
    "may": "Mayıs",
    "haz": "Haziran",
    "tem": "Temmuz",
    "agu": "Ağustos",
    "ağu": "Ağustos",
    "eyl": "Eylül",
    "eki": "Ekim",
    "kas": "Kasım",
    "ara": "Aralık",
}


def parse_tmtf_html(
    html_text: str,
    city_id: str,
    city_cfg: dict[str, Any],
    base_url: str = "https://tmtf.gov.tr/takvim",
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    if not html_text:
        return []
    now = now_utc or dt.datetime.now(UTC_TZ)
    soup = BeautifulSoup(html_text, "html.parser")
    results: list[SyncedEvent] = []
    seen_urls: set[str] = set()

    for art in soup.find_all("article"):
        if art.get("data-scope") == "intl":
            continue
        a = art.find("a", href=re.compile(r"/takvim/"))
        if not a:
            continue
        ev_url = urllib.parse.urljoin(base_url, (a.get("href") or "").strip())
        if ev_url in seen_urls:
            continue

        title = oa._clean(a.get_text(" "))
        if len(title) < 4:
            continue

        # Konum satırı: <p>Ankara · Yenimahalle Spor Kompleksi · Turnuva</p>
        loc_p = art.find("p")
        loc_line = oa._clean(loc_p.get_text(" ")) if loc_p else ""
        loc_parts = [p.strip() for p in loc_line.split("·") if p.strip()]
        loc_primary = loc_parts[0] if loc_parts else loc_line
        if not _city_matches(loc_primary, city_cfg):
            continue

        # Tarih bloğu: <strong>16–17</strong><span>Oca</span>
        strong = art.find("strong")
        span = art.find("span")
        if not strong or not span:
            continue
        day_txt = oa._clean(strong.get_text(" "))
        mon_abbr = oa._tr_lower(oa._clean(span.get_text(" ")))[:3]
        mon_full = _SHORT_TR_MONTHS.get(mon_abbr)
        if not mon_full:
            continue

        parsed_dt = oa.parse_turkish_date_range(f"{day_txt} {mon_full}", now_utc=now)
        if parsed_dt is None:
            continue
        start_dt, end_dt = parsed_dt

        venue = " — ".join(loc_parts[:2]) if len(loc_parts) >= 2 else loc_primary
        ev = oa._build_event(
            source="official_api",
            business_key="official_sports",
            city_id=city_id,
            city_cfg=city_cfg,
            institution="Türkiye Masa Tenisi Federasyonu (TMTF)",
            title=title,
            body=f"Türkiye Masa Tenisi Federasyonu takvimi. {loc_line}",
            start_utc=start_dt,
            end_utc=end_dt,
            source_url=ev_url,
            location_name=venue,
            price_type="paid",
            price_text="Bilgi TMTF'de",
            now_utc=now,
        )
        if ev:
            seen_urls.add(ev_url)
            results.append(ev)
    return results


def fetch_tmtf_events(
    session: requests.Session,
    city_id: str,
    city_cfg: dict[str, Any],
    *,
    url: str = "https://tmtf.gov.tr/takvim",
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    if url not in _TMTF_CACHE:
        s = oa._worker_session(session)
        try:
            resp = oa._http_get_soft(s, url, timeout=(5, 12), retries=1)
            resp.encoding = "utf-8"
            _TMTF_CACHE[url] = resp.text
            _NATIONAL_ERRORS["official:nat_tmtf"] = None
        except Exception as exc:
            _TMTF_CACHE[url] = None
            _NATIONAL_ERRORS["official:nat_tmtf"] = str(exc)[:300]
        finally:
            s.close()
    html_text = _TMTF_CACHE.get(url)
    if not html_text:
        return []
    return parse_tmtf_html(html_text, city_id, city_cfg, url, now_utc=now_utc)


# ---------------------------------------------------------------------------
# 4. Türkiye Okçuluk Federasyonu — WP REST + detay sayfası
# ---------------------------------------------------------------------------

def fetch_okculuk_events(
    session: requests.Session,
    city_id: str,
    city_cfg: dict[str, Any],
    *,
    url: str = "https://www.okculuk.org.tr/wp-json/wp/v2/yarisma?per_page=15&_fields=id,title,link,date",
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    now = now_utc or dt.datetime.now(UTC_TZ)
    if url not in _OKCULUK_CACHE:
        s = oa._worker_session(session)
        parsed_records: list[dict[str, Any]] = []
        try:
            resp = oa._http_get_soft(s, url, timeout=(5, 12), retries=1)
            items = resp.json() if isinstance(resp.json(), list) else []
            for it in items[:6]:
                link = (it.get("link") or "").strip()
                title = html.unescape(oa._clean((it.get("title") or {}).get("rendered") or ""))
                if not link or len(title) < 4:
                    continue
                try:
                    d_resp = oa._http_get_soft(s, link, timeout=(6, 15), retries=1)
                    d_resp.encoding = "utf-8"
                    dsoup = BeautifulSoup(d_resp.text, "html.parser")
                    body_node = dsoup.find("main") or dsoup.body or dsoup
                    text = oa._clean(body_node.get_text(" "))
                    parsed_records.append({"title": title, "link": link, "text": text})
                except Exception:
                    continue
            _OKCULUK_CACHE[url] = parsed_records
            _NATIONAL_ERRORS["official:nat_okculuk"] = None
        except Exception as exc:
            _OKCULUK_CACHE[url] = None
            _NATIONAL_ERRORS["official:nat_okculuk"] = str(exc)[:300]
        finally:
            s.close()

    records = _OKCULUK_CACHE.get(url) or []
    results: list[SyncedEvent] = []
    for rec in records:
        text = rec["text"]
        # "20 - 24 Ocak 2027 tarihleri arasında Samsun"
        m = re.search(
            r"(\d{1,2}\s*[-–]\s*\d{1,2}\s+[A-Za-zÇĞİÖŞÜçğıöşü]+\s+202[6-9])\s+tarihleri\s+arasında\s+([A-Za-zÇĞİÖŞÜçğıöşü\s]{3,40})",
            text,
            re.I,
        )
        if not m:
            continue
        date_str, place_str = m.group(1), m.group(2)
        if not _city_matches(place_str, city_cfg):
            continue
        parsed_dt = oa.parse_turkish_date_range(date_str, now_utc=now)
        if parsed_dt is None:
            continue
        start_dt, end_dt = parsed_dt
        ev = oa._build_event(
            source="official_api",
            business_key="official_sports",
            city_id=city_id,
            city_cfg=city_cfg,
            institution="Türkiye Okçuluk Federasyonu",
            title=rec["title"],
            body=f"Türkiye Okçuluk Federasyonu yarışma programı ({date_str}, {city_cfg['name']}).",
            start_utc=start_dt,
            end_utc=end_dt,
            source_url=rec["link"],
            location_name=city_cfg["name"],
            price_type="paid",
            price_text="Bilgi TOF'ta",
            now_utc=now,
        )
        if ev:
            results.append(ev)
    return results


# ---------------------------------------------------------------------------
# 5. Türkiye Oryantiring Federasyonu — SSR .tof-news duyuru kartları
# ---------------------------------------------------------------------------

def parse_oryantiring_html(
    html_text: str,
    city_id: str,
    city_cfg: dict[str, Any],
    base_url: str = "https://oryantiring.org.tr/faaliyet-takvimi",
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    if not html_text:
        return []
    now = now_utc or dt.datetime.now(UTC_TZ)
    soup = BeautifulSoup(html_text, "html.parser")
    results: list[SyncedEvent] = []
    seen_keys: set[str] = set()

    for idx, card in enumerate(soup.select(".tof-news")):
        h2 = card.select_one("h2, .tof-news-title")
        title = oa._clean(h2.get_text(" ")) if h2 else ""
        full_text = oa._clean(card.get_text(" "))
        if len(title) < 4:
            continue
        if not _city_matches(full_text, city_cfg):
            continue
        parsed_dt = oa.parse_turkish_date_range(full_text, now_utc=now)
        if parsed_dt is None:
            continue
        start_dt, end_dt = parsed_dt
        dedupe_k = f"{city_id}:{start_dt.strftime('%Y-%m-%d')}"
        if dedupe_k in seen_keys:
            continue

        a = card.find("a", href=True)
        raw_href = (a.get("href") or "").strip() if a else ""
        if raw_href and not raw_href.startswith(("#", "javascript:")):
            ev_url = urllib.parse.urljoin(base_url, raw_href)
        else:
            ev_url = f"{base_url}#tof-{city_id}-{start_dt.strftime('%Y%m%d')}-{idx}"

        ev = oa._build_event(
            source="official_api",
            business_key="official_sports",
            city_id=city_id,
            city_cfg=city_cfg,
            institution="Türkiye Oryantiring Federasyonu",
            title=title,
            body=full_text[:350],
            start_utc=start_dt,
            end_utc=end_dt,
            source_url=ev_url,
            location_name=city_cfg["name"],
            price_type="paid",
            price_text="Bilgi TOF'ta",
            now_utc=now,
        )
        if ev:
            seen_keys.add(dedupe_k)
            results.append(ev)
    return results


def fetch_oryantiring_events(
    session: requests.Session,
    city_id: str,
    city_cfg: dict[str, Any],
    *,
    url: str = "https://oryantiring.org.tr/faaliyet-takvimi",
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    if url not in _ORYANTIRING_CACHE:
        s = oa._worker_session(session)
        try:
            resp = oa._http_get_soft(s, url, timeout=(5, 12), retries=1)
            resp.encoding = "utf-8"
            _ORYANTIRING_CACHE[url] = resp.text
            _NATIONAL_ERRORS["official:nat_oryantiring"] = None
        except Exception as exc:
            _ORYANTIRING_CACHE[url] = None
            _NATIONAL_ERRORS["official:nat_oryantiring"] = str(exc)[:300]
        finally:
            s.close()
    html_text = _ORYANTIRING_CACHE.get(url)
    if not html_text:
        return []
    return parse_oryantiring_html(html_text, city_id, city_cfg, url, now_utc=now_utc)


# ---------------------------------------------------------------------------
# 6. Türkiye Dağcılık Federasyonu (TDF) — Google Sheets CSV (çok-illi fan-out)
# ---------------------------------------------------------------------------

def parse_tdf_csv(
    csv_text: str,
    city_id: str,
    city_cfg: dict[str, Any],
    base_url: str = "https://tdf.tr/faaliyet-programi/",
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    if not csv_text:
        return []
    now = now_utc or dt.datetime.now(UTC_TZ)
    results: list[SyncedEvent] = []
    seen_urls: set[str] = set()

    reader = csv.reader(io.StringIO(csv_text))
    for row_idx, row in enumerate(reader):
        if row_idx == 0 or len(row) < 4:
            continue
        no_col = oa._clean(row[0])
        title = oa._clean(row[1])
        place = oa._clean(row[2])
        date_txt = oa._clean(row[3])
        if len(title) < 4 or not place or not date_txt:
            continue
        if "belirlenecek" in oa._tr_lower(place):
            continue
        if not _city_matches(place, city_cfg):
            continue

        parsed_dt = oa.parse_turkish_date_range(date_txt, now_utc=now)
        if parsed_dt is None:
            continue
        start_dt, end_dt = parsed_dt

        slug_no = re.sub(r"[^0-9a-z]+", "", no_col.lower()) or str(row_idx)
        ev_url = f"{base_url}#tdf-{slug_no}-{city_id}-{start_dt.strftime('%Y%m%d')}"
        if ev_url in seen_urls:
            continue

        ev = oa._build_event(
            source="official_api",
            business_key="official_sports",
            city_id=city_id,
            city_cfg=city_cfg,
            institution="Türkiye Dağcılık Federasyonu (TDF)",
            title=title,
            body=f"Türkiye Dağcılık Federasyonu 2027 faaliyet programı. Yer: {place} · Tarih: {date_txt}.",
            start_utc=start_dt,
            end_utc=end_dt,
            source_url=ev_url,
            location_name=place,
            price_type="paid",
            price_text="Bilgi TDF'de",
            now_utc=now,
        )
        if ev:
            seen_urls.add(ev_url)
            results.append(ev)
    return results


def fetch_tdf_events(
    session: requests.Session,
    city_id: str,
    city_cfg: dict[str, Any],
    *,
    csv_url: str = "https://docs.google.com/spreadsheets/d/1bikrMjqNrMdWIq-b1EODt97KY_sqXpOp/gviz/tq?tqx=out:csv",
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    if csv_url not in _TDF_CACHE:
        s = oa._worker_session(session)
        try:
            resp = oa._http_get_soft(s, csv_url, timeout=(6, 15), retries=1)
            resp.encoding = "utf-8"
            _TDF_CACHE[csv_url] = resp.text
            _NATIONAL_ERRORS["official:nat_tdf"] = None
        except Exception as exc:
            _TDF_CACHE[csv_url] = None
            _NATIONAL_ERRORS["official:nat_tdf"] = str(exc)[:300]
        finally:
            s.close()
    csv_text = _TDF_CACHE.get(csv_url)
    if not csv_text:
        return []
    return parse_tdf_csv(csv_text, city_id, city_cfg, now_utc=now_utc)


# ---------------------------------------------------------------------------
# 7. Devlet Tiyatroları — plays-sitemap.xml + application/ld+json TheaterEvent
# ---------------------------------------------------------------------------

def parse_devtiyatro_play_html(html_text: str, page_url: str) -> list[dict[str, Any]]:
    """Tek bir DT oyun sayfasından tüm TheaterEvent ld+json gösterimlerini çıkarır."""
    if not html_text or "ld+json" not in html_text.lower():
        return []
    soup = BeautifulSoup(html_text, "html.parser")
    found: list[dict[str, Any]] = []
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
            t = str(node.get("@type") or "")
            if "event" not in t.lower():
                continue
            name = oa._clean(str(node.get("name") or ""))
            start_s = str(node.get("startDate") or "")
            loc = node.get("location") if isinstance(node.get("location"), dict) else {}
            addr = loc.get("address") if isinstance(loc.get("address"), dict) else {}
            locality = oa._clean(str(addr.get("addressLocality") or ""))
            venue = oa._clean(str(loc.get("name") or ""))
            offers = node.get("offers")
            offer_url = None
            if isinstance(offers, dict):
                offer_url = offers.get("url")
            elif isinstance(offers, list) and offers and isinstance(offers[0], dict):
                offer_url = offers[0].get("url")
            img = node.get("image")
            if isinstance(img, list):
                img = img[0] if img else None
            elif isinstance(img, dict):
                img = img.get("url")
            if name and start_s and locality:
                found.append(
                    {
                        "name": name,
                        "startDate": start_s,
                        "endDate": str(node.get("endDate") or ""),
                        "locality": locality,
                        "venue": venue,
                        "url": page_url,
                        "ticket_url": offer_url if isinstance(offer_url, str) and offer_url.startswith("http") else page_url,
                        "image": img if isinstance(img, str) and img.startswith("http") else None,
                    }
                )
    return found


def fetch_devtiyatro_events(
    session: requests.Session,
    city_id: str,
    city_cfg: dict[str, Any],
    *,
    sitemap_url: str = "https://www.devtiyatro.gov.tr/plays-sitemap.xml",
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    now = now_utc or dt.datetime.now(UTC_TZ)
    if sitemap_url not in _DEVTIYATRO_CACHE:
        s = oa._worker_session(session)
        all_showings: list[dict[str, Any]] = []
        try:
            resp = oa._http_get_soft(s, sitemap_url, timeout=(6, 15), retries=1)
            locs = re.findall(r"<loc>(https?://[^<]+/oyunlar/[^<]+)</loc>", resp.text)

            def _fetch_play(u: str) -> list[dict[str, Any]]:
                ws = oa._worker_session(session)
                try:
                    r = oa._http_get_soft(ws, u, timeout=(4, 8), retries=0)
                    r.encoding = "utf-8"
                    return parse_devtiyatro_play_html(r.text, u)
                except Exception:
                    return []
                finally:
                    ws.close()

            with ThreadPoolExecutor(max_workers=12) as pool:
                for chunk in pool.map(_fetch_play, locs[:320]):
                    all_showings.extend(chunk)
            _DEVTIYATRO_CACHE[sitemap_url] = all_showings
            _NATIONAL_ERRORS["official:nat_devlet_tiyatrosu"] = None
        except Exception as exc:
            _DEVTIYATRO_CACHE[sitemap_url] = None
            _NATIONAL_ERRORS["official:nat_devlet_tiyatrosu"] = str(exc)[:300]
        finally:
            s.close()

    showings = _DEVTIYATRO_CACHE.get(sitemap_url) or []
    results: list[SyncedEvent] = []
    # Aynı oyunun aynı şehirde onlarca seansını en yakın 3 gösterimle sınırla
    per_play_count: dict[str, int] = {}
    for sh_item in sorted(showings, key=lambda x: x.get("startDate") or ""):
        if not _city_matches(sh_item.get("locality") or "", city_cfg):
            continue
        start_dt = _parse_iso_date(sh_item.get("startDate"))
        if start_dt is None:
            continue
        if not oa.is_event_active_in_window(start_dt, None, now_utc=now):
            continue

        play_key = oa._tr_lower(sh_item["name"])
        if per_play_count.get(play_key, 0) >= 3:
            continue

        ev_url = f"{sh_item['url']}#{start_dt.strftime('%Y%m%d%H%M')}"
        ev = oa._build_event(
            source="official_api",
            business_key="official_culture",
            city_id=city_id,
            city_cfg=city_cfg,
            institution="Devlet Tiyatroları Genel Müdürlüğü",
            title=sh_item["name"],
            body=f"Devlet Tiyatroları gösterimi. Sahne: {sh_item.get('venue') or city_cfg['name']}.",
            start_utc=start_dt,
            end_utc=None,
            source_url=ev_url,
            location_name=sh_item.get("venue") or city_cfg["name"],
            price_type="paid",
            price_text="Bilet Devlet Tiyatroları / Biletinial'da",
            image_url=sh_item.get("image"),
            ticket_url=sh_item.get("ticket_url"),
            now_utc=now,
        )
        if ev:
            per_play_count[play_key] = per_play_count.get(play_key, 0) + 1
            results.append(ev)
    return results


# ---------------------------------------------------------------------------
# 8. GSB E-Genç (`e-genc.gsb.gov.tr`) — 81 İl Ücretsiz Faaliyetler
# ---------------------------------------------------------------------------

def parse_egenc_list_cards(html_fragment: str) -> list[dict[str, Any]]:
    """E-Genç `_FaaliyetTableListe` JSON Result HTML'inden başlık, görsel ve detay linklerini çıkarır."""
    if not html_fragment:
        return []
    soup = BeautifulSoup(html_fragment, "html.parser")
    cards: list[dict[str, Any]] = []
    seen_hrefs: set[str] = set()
    for a in soup.find_all("a", href=re.compile(r"FaaliyetDetay", re.I)):
        href = (a.get("href") or "").strip()
        if not href or href in seen_hrefs:
            continue
        seen_hrefs.add(href)
        parent = a.find_parent(["li", "article", "div"]) or a
        title_el = (
            parent.select_one(".offices_list_bottom_title")
            or parent.find(["h1", "h2", "h3", "h4", "h5", "strong"])
        )
        raw_title = oa._clean(title_el.get_text(" ")) if title_el else oa._clean(a.get_text(" "))
        title = re.sub(r"\s*#+\s*$", "", raw_title).strip()
        title = re.sub(r"\s+Faaliyet\s+Keşfet$", "", title, flags=re.I).strip()
        img_el = parent.select_one("img.resim, img")
        img_src = (img_el.get("src") or "").strip() if img_el else ""
        if not img_src or "foto-cekiliyor" in img_src.lower():
            img_url = None
        else:
            img_url = urllib.parse.urljoin("https://e-genc.gsb.gov.tr/", img_src)
        cards.append({"href": href, "title": title, "image": img_url})
    return cards


def parse_egenc_detail_html(
    html_text: str,
    fallback_title: str,
    detail_url: str,
    city_id: str,
    city_cfg: dict[str, Any],
    *,
    image_url: str | None = None,
    now_utc: dt.datetime | None = None,
) -> SyncedEvent | None:
    if not html_text:
        return None
    now = now_utc or dt.datetime.now(UTC_TZ)
    soup = BeautifulSoup(html_text, "html.parser")
    for noise in soup.find_all(["header", "nav", "footer", "script", "style", "noscript"]):
        noise.decompose()

    h1 = soup.find(["h1", "h2", "h3"])
    title = re.sub(r"\s*#+\s*$", "", fallback_title).strip()
    if len(title) < 4:
        title = re.sub(r"\s*#+\s*$", "", oa._clean(h1.get_text(" ") if h1 else "")).strip()
    if len(title) < 4:
        return None
    # İç oda rezervasyonu / kurum içi ziyaret gibi genel kullanıcıya hitap etmeyen başlıkları ele
    if re.fullmatch(
        r"(?:spor\s+salonu|kütüphane|kutuphane|hali\s+saha|halı\s+saha|derslik|etüt|etut|kitap\s+kafe)\s*\d*",
        oa._tr_lower(title),
    ) or re.search(r"ceza\s+infaz|merkez\s+ziyareti", oa._tr_lower(title)):
        return None

    text = oa._clean(soup.get_text(" "))
    # Önce yapısal Başlangıç / Bitiş Tarihi alanlarını ara
    start_m = re.search(r"Başlangıç\s+Tarihi\s*[:\-]?\s*(\d{2}\.\d{2}\.\d{4})", text, re.I)
    end_m = re.search(r"Bitiş\s+Tarihi\s*[:\-]?\s*(\d{2}\.\d{2}\.\d{4})", text, re.I)
    if start_m:
        date_expr = f"{start_m.group(1)} - {end_m.group(1)}" if end_m else start_m.group(1)
    else:
        dates = re.findall(r"\b(\d{2}\.\d{2}\.\d{4})\b", text)
        if not dates:
            return None
        date_expr = f"{dates[0]} - {dates[1]}" if len(dates) >= 2 else dates[0]

    parsed_dt = oa.parse_turkish_date_range(date_expr, now_utc=now)
    if parsed_dt is None:
        return None
    start_dt, end_dt = parsed_dt

    # Önce "GSB ... GENÇLİK MERKEZİ / GENÇ OFİS" kalıbını başlık kirliliği olmadan yakala
    loc_m = re.search(
        r"GSB\s+[A-ZÇĞİÖŞÜa-zçğıöşü0-9\-']+(?:\s+[A-ZÇĞİÖŞÜa-zçğıöşü0-9\-']+){0,6}\s+"
        r"(?:GENÇLİK\s+MERKEZİ|GENÇ\s+OFİS[İI]?)",
        text,
        re.I,
    ) or re.search(
        r"[A-ZÇĞİÖŞÜa-zçğıöşü0-9\-']+(?:\s+[A-ZÇĞİÖŞÜa-zçğıöşü0-9\-']+){0,4}\s+"
        r"(?:GENÇLİK\s+MERKEZİ|GENÇ\s+OFİS[İI]?)",
        text,
        re.I,
    )
    venue = oa._clean(loc_m.group(0)) if loc_m else f"{city_cfg['name']} Gençlik Merkezi"
    # Navbar / jenerik çöp koruması
    if any(bad in oa._tr_lower(venue) for bad in ("faaliyetler", "yeni başvuru", "kampları", "alo gsb", "e-genç")):
        venue = f"{city_cfg['name']} Gençlik Merkezi"

    is_sport = oa.has_keyword(title, oa.SPORTS_EVENT_KEYWORDS)

    return oa._build_event(
        source="official_api",
        business_key="official_sports" if is_sport else "official_culture",
        city_id=city_id,
        city_cfg=city_cfg,
        institution="GSB E-Genç (Gençlik Merkezleri)",
        title=title,
        body=f"Gençlik ve Spor Bakanlığı E-Genç ücretsiz faaliyeti. Yer: {venue}.",
        start_utc=start_dt,
        end_utc=end_dt,
        source_url=detail_url,
        location_name=venue,
        price_type="free",
        price_text="Ücretsiz (GSB E-Genç)",
        image_url=image_url,
        now_utc=now,
    )


def fetch_egenc_events(
    session: requests.Session,
    city_id: str,
    city_cfg: dict[str, Any],
    *,
    list_url: str = "https://e-genc.gsb.gov.tr/Faaliyet/_FaaliyetTableListe",
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    global _EGENC_CONSECUTIVE_NET_ERRORS
    if _EGENC_CONSECUTIVE_NET_ERRORS >= 5:
        return []
    plate = city_cfg.get("plate_code")
    if not plate:
        return []

    s = oa._worker_session(session)
    try:
        resp = s.post(
            list_url,
            headers={"X-Requested-With": "XMLHttpRequest"},
            data={
                "page": "1",
                "baslangic_tarihi": "",
                "bitis_tarihi": "",
                "il_id": str(int(plate)),
                "ilce_id": "",
                "faaliyet_ad": "",
            },
            timeout=(8, 15),
        )
        resp.raise_for_status()
        payload = resp.json()
        _EGENC_CONSECUTIVE_NET_ERRORS = 0
        _NATIONAL_ERRORS["official:nat_egenc_gsb"] = None
    except Exception as exc:
        _EGENC_CONSECUTIVE_NET_ERRORS += 1
        _NATIONAL_ERRORS["official:nat_egenc_gsb"] = str(exc)[:300]
        s.close()
        return []

    cards = parse_egenc_list_cards(str(payload.get("Result") or ""))[:12]
    if not cards:
        s.close()
        return []

    def _fetch_detail(card: dict[str, Any]) -> SyncedEvent | None:
        detail_url = urllib.parse.urljoin("https://e-genc.gsb.gov.tr/", card["href"])
        ws = oa._worker_session(session)
        try:
            dr = oa._http_get_soft(ws, detail_url, timeout=(6, 12), retries=1)
            dr.encoding = "utf-8"
            return parse_egenc_detail_html(
                dr.text,
                card["title"],
                detail_url,
                city_id,
                city_cfg,
                image_url=card.get("image"),
                now_utc=now_utc,
            )
        except Exception:
            return None
        finally:
            ws.close()

    results: list[SyncedEvent] = []
    with ThreadPoolExecutor(max_workers=4) as pool:
        for ev in pool.map(_fetch_detail, cards):
            if ev is not None:
                results.append(ev)
    s.close()
    return results


# ---------------------------------------------------------------------------
# Toplu Orkestratör (official_adapters.fetch_official_api_events'ten çağrılır)
# ---------------------------------------------------------------------------

def fetch_all_national_events(
    session: requests.Session,
    city_id: str,
    city_cfg: dict[str, Any],
    *,
    config: dict[str, Any] | None = None,
    now_utc: dt.datetime | None = None,
    telemetry: list[dict[str, Any]] | None = None,
) -> list[SyncedEvent]:
    cfg = config or oa.load_official_sources_config()
    nat = cfg.get("national_paket2") or {}
    if not nat.get("enabled", True):
        return []

    all_events: list[SyncedEvent] = []
    runners: list[tuple[str, str, str, Any]] = [
        (
            "official:nat_egenc_gsb",
            "GSB E-Genç (81 İl Ücretsiz)",
            nat.get("egenc_url", "https://e-genc.gsb.gov.tr/Faaliyet/_FaaliyetTableListe"),
            lambda: fetch_egenc_events(
                session,
                city_id,
                city_cfg,
                list_url=nat.get("egenc_url", "https://e-genc.gsb.gov.tr/Faaliyet/_FaaliyetTableListe"),
                now_utc=now_utc,
            ),
        ),
        (
            "official:nat_badminton",
            "Türkiye Badminton Federasyonu",
            nat.get("badminton_url", "https://www.badminton.org.tr/faaliyet-takvimi"),
            lambda: fetch_badminton_events(
                session,
                city_id,
                city_cfg,
                url=nat.get("badminton_url", "https://www.badminton.org.tr/faaliyet-takvimi"),
                now_utc=now_utc,
            ),
        ),
        (
            "official:nat_tyf_yuzme",
            "Türkiye Yüzme Federasyonu (TYF)",
            nat.get("tyf_url", "https://www.tyf.gov.tr/spor/yuzme/yarismalar.html"),
            lambda: fetch_tyf_yuzme_events(
                session,
                city_id,
                city_cfg,
                url=nat.get("tyf_url", "https://www.tyf.gov.tr/spor/yuzme/yarismalar.html"),
                now_utc=now_utc,
            ),
        ),
        (
            "official:nat_tmtf",
            "Türkiye Masa Tenisi Federasyonu (TMTF)",
            nat.get("tmtf_url", "https://tmtf.gov.tr/takvim"),
            lambda: fetch_tmtf_events(
                session,
                city_id,
                city_cfg,
                url=nat.get("tmtf_url", "https://tmtf.gov.tr/takvim"),
                now_utc=now_utc,
            ),
        ),
        (
            "official:nat_okculuk",
            "Türkiye Okçuluk Federasyonu",
            nat.get("okculuk_url", "https://www.okculuk.org.tr/wp-json/wp/v2/yarisma?per_page=15&_fields=id,title,link,date"),
            lambda: fetch_okculuk_events(
                session,
                city_id,
                city_cfg,
                url=nat.get("okculuk_url", "https://www.okculuk.org.tr/wp-json/wp/v2/yarisma?per_page=15&_fields=id,title,link,date"),
                now_utc=now_utc,
            ),
        ),
        (
            "official:nat_oryantiring",
            "Türkiye Oryantiring Federasyonu",
            nat.get("oryantiring_url", "https://oryantiring.org.tr/faaliyet-takvimi"),
            lambda: fetch_oryantiring_events(
                session,
                city_id,
                city_cfg,
                url=nat.get("oryantiring_url", "https://oryantiring.org.tr/faaliyet-takvimi"),
                now_utc=now_utc,
            ),
        ),
        (
            "official:nat_tdf",
            "Türkiye Dağcılık Federasyonu (TDF)",
            nat.get("tdf_csv_url", "https://docs.google.com/spreadsheets/d/1bikrMjqNrMdWIq-b1EODt97KY_sqXpOp/gviz/tq?tqx=out:csv"),
            lambda: fetch_tdf_events(
                session,
                city_id,
                city_cfg,
                csv_url=nat.get("tdf_csv_url", "https://docs.google.com/spreadsheets/d/1bikrMjqNrMdWIq-b1EODt97KY_sqXpOp/gviz/tq?tqx=out:csv"),
                now_utc=now_utc,
            ),
        ),
        (
            "official:nat_devlet_tiyatrosu",
            "Devlet Tiyatroları Genel Müdürlüğü",
            nat.get("devtiyatro_sitemap_url", "https://www.devtiyatro.gov.tr/plays-sitemap.xml"),
            lambda: fetch_devtiyatro_events(
                session,
                city_id,
                city_cfg,
                sitemap_url=nat.get("devtiyatro_sitemap_url", "https://www.devtiyatro.gov.tr/plays-sitemap.xml"),
                now_utc=now_utc,
            ),
        ),
    ]

    for key, label, src_url, fn in runners:
        try:
            chunk = fn()
        except Exception as exc:
            chunk = []
            _NATIONAL_ERRORS[key] = str(exc)[:300]
        all_events.extend(chunk)
        if telemetry is not None:
            telemetry.append(
                {
                    "source_key": key,
                    "source_group": "nationwide",
                    "display_name": label,
                    "city_id": None,
                    "source_url": src_url,
                    "fetched": len(chunk),
                    "error": _NATIONAL_ERRORS.get(key),
                    "scope": "nationwide",
                }
            )
    return all_events
