#!/usr/bin/env python3
"""
Locale — Türkiye Geneli 81 İl Şehir Noktaları (Nöbetçi Eczane + OSM Statik Paketler + Çanakkale Açık Veri)
Senkronizasyon Betiği.

Katmanlar:
  1) Günlük Nöbetçi Eczane (81 İl — eczaneadresi.com, ücretsiz, e-Devlet/TİTCK, CC BY 4.0):
     - `--only-duty-pharmacy --all-active --push-supabase`
     - Eksik koordinatları Supabase `public.pharmacy_geocode_cache` + Nominatim ile kalıcı önbellekler.
  2) Statik Şehir POI Paketleri (81 İl — OSM Overpass + Çanakkale Belediyesi Açık Veri):
     - `--build-osm-packs --cities all-active --out-dir /tmp/pois_out`
     - Her il için `pois/{city_id}.json` üretir (GitHub Pages CDN üzerinden 7 gün cihaz önbellekli servis edilir).
  3) Tek Şehir Yerel Asset Üretimi (Çanakkale fallback):
     - `--output assets/data/canakkale_pois.json`
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import math
import os
import pathlib
import re
import sys
import time
import xml.etree.ElementTree as ET
from typing import Any

import requests

USER_AGENT = (
    "LocalePOISync/2.0 (+https://github.com/jenjenrosso/locale; "
    "contact: mskaraoglu@wensyslab.com)"
)

SOURCE_NAME_BEL = "Çanakkale Belediyesi Açık Veri Portalı"
SOURCE_LICENSE_BEL = "Çanakkale Açık Veri Lisansı"
SOURCE_NAME_OSM = "OpenStreetMap Katkıcıları"
SOURCE_LICENSE_OSM = "ODbL"
SOURCE_NAME_ECZANE = "Veri: Eczane Adresi"
SOURCE_LICENSE_ECZANE = "CC BY 4.0 (e-Devlet / TİTCK)"

RESOURCES_CANAKKALE = {
    "bus_stop": {
        "format": "stops_json",
        "url": "https://acikveri.canakkale.bel.tr/dataset/f7f67c77-e4b0-467c-8998-2724afb670f0/resource/862dfaa0-1d27-49b3-bb8e-6026308fed1d/download/stops.json",
    },
    "kent_kart": {
        "format": "kiosk_json",
        "url": "https://acikveri.canakkale.bel.tr/dataset/4b7499b0-3edf-48b1-a245-1df2adb8878d/resource/d77db9ff-1ffa-477a-bc45-c1a047e08ee7/download/allkiosk.json",
    },
    "smart_kiosk": {
        "format": "kml",
        "url": "https://acikveri.canakkale.bel.tr/dataset/1ba2f2d0-a30f-4724-abe3-bfb4543292fe/resource/f36acd5d-2931-46c9-9dd0-c46e8d5eeb29/download/akll-vezne-.kml",
    },
    "wifi": {
        "format": "kml",
        "url": "https://acikveri.canakkale.bel.tr/dataset/ba21d01c-40d8-4803-9bb4-8a101892813f/resource/43218c09-f3c3-4203-abda-373fb788346e/download/wifi-noktalar.kml",
    },
    "assembly": {
        "format": "kml",
        "url": "https://acikveri.canakkale.bel.tr/dataset/76bf57e6-c945-4347-89db-974f8aa469c5/resource/ceedd12d-3dee-455b-a470-a56651146e91/download/afet-toplanma-yerleri.kml",
    },
}

CANAKKALE_DISTRICT_CENTERS: dict[str, tuple[float, float]] = {
    "merkez": (40.1467, 26.4086),
    "kepez": (40.0972, 26.3736),
    "biga": (40.2281, 27.2422),
    "gelibolu": (40.4103, 26.6708),
    "can": (40.0331, 27.0522),
    "çan": (40.0331, 27.0522),
    "ezine": (39.7867, 26.3347),
    "ayvacik": (39.6011, 26.4047),
    "ayvacık": (39.6011, 26.4047),
    "bozcaada": (39.8350, 26.0714),
    "gokceada": (40.1931, 25.9086),
    "gökçeada": (40.1931, 25.9086),
    "bayramic": (39.8114, 26.6111),
    "bayramiç": (39.8114, 26.6111),
    "lapseki": (40.3442, 26.6856),
    "yenice": (39.9308, 27.2583),
    "eceabat": (40.1836, 26.3578),
}

OVERPASS_ENDPOINTS = (
    "https://maps.mail.ru/osm/tools/overpass/api/interpreter",
    "https://overpass-api.de/api/interpreter",
    "https://overpass.kumi.systems/api/interpreter",
)


def load_cities_tr(config_dir: pathlib.Path | None = None) -> dict[str, dict[str, Any]]:
    base = config_dir or (pathlib.Path(__file__).resolve().parent / "config")
    path = base / "cities_tr.json"
    raw = json.loads(path.read_text(encoding="utf-8"))
    return {c["id"]: c for c in (raw.get("cities") or [])}


def clean_text(raw: str | None) -> str:
    if not raw:
        return ""
    text = re.sub(r"<[^>]+>", " ", str(raw))
    return re.sub(r"\s+", " ", text).strip()


def title_case_tr(text: str) -> str:
    cleaned = clean_text(text)
    if not cleaned:
        return ""
    if cleaned != cleaned.upper():
        return cleaned

    lower_map = str.maketrans({"I": "ı", "İ": "i"})
    upper_map = str.maketrans({"ı": "I", "i": "İ"})

    words = []
    for word in cleaned.split(" "):
        if not word:
            continue
        low = word.translate(lower_map).lower()
        first = low[0].translate(upper_map).upper()
        words.append(first + low[1:])
    return " ".join(words)


def valid_turkiye_coord(lat: float | None, lng: float | None) -> bool:
    if lat is None or lng is None:
        return False
    return 35.5 <= lat <= 42.5 and 25.4 <= lng <= 45.2


def valid_canakkale_coord(lat: float | None, lng: float | None) -> bool:
    if lat is None or lng is None:
        return False
    return 39.4 <= lat <= 40.75 and 25.5 <= lng <= 27.6


def valid_city_bbox_coord(
    lat: float | None,
    lng: float | None,
    city_cfg: dict[str, Any] | None,
) -> bool:
    if not valid_turkiye_coord(lat, lng):
        return False
    if not city_cfg:
        return True
    s = city_cfg.get("bbox_south")
    w = city_cfg.get("bbox_west")
    n = city_cfg.get("bbox_north")
    e = city_cfg.get("bbox_east")
    if None in (s, w, n, e):
        return True
    # Komşu ilçe kenarları için ±0.25 derece güvenli tampon.
    assert lat is not None and lng is not None
    return (s - 0.25) <= lat <= (n + 0.25) and (w - 0.25) <= lng <= (e + 0.25)


def parse_float(val: Any) -> float | None:
    try:
        return float(str(val).strip().replace(",", "."))
    except (TypeError, ValueError):
        return None


def http_get_retry(session: requests.Session, url: str, retries: int = 4) -> requests.Response:
    last_err: Exception | None = None
    for attempt in range(1, retries + 1):
        try:
            resp = session.get(url, timeout=30)
            if resp.status_code == 200:
                return resp
            last_err = RuntimeError(f"HTTP {resp.status_code}")
        except Exception as exc:  # noqa: BLE001
            last_err = exc
        time.sleep(1.5 * attempt)
    raise RuntimeError(f"{url} indirilemedi: {last_err}")


# ---------------------------------------------------------------------------
# Çanakkale Belediyesi Açık Veri Parser'ları
# ---------------------------------------------------------------------------

def parse_stops_json(payload: dict[str, Any]) -> list[dict[str, Any]]:
    pois: list[dict[str, Any]] = []
    seen: set[str] = set()
    for item in payload.get("busStopList") or []:
        stop_id = clean_text(item.get("stopId"))
        name = title_case_tr(item.get("stopName"))
        lat = parse_float(item.get("lat"))
        lng = parse_float(item.get("lon") or item.get("lng"))
        if not name or not valid_canakkale_coord(lat, lng):
            continue
        assert lat is not None and lng is not None
        key = f"bus_stop:{stop_id or name}:{lat:.5f},{lng:.5f}"
        if key in seen:
            continue
        seen.add(key)
        pois.append(
            {
                "id": f"bus_{stop_id}" if stop_id else f"bus_{len(pois) + 1}",
                "category": "bus_stop",
                "name": name,
                "lat": round(lat, 6),
                "lng": round(lng, 6),
                "subtitle": f"Durak No: {stop_id}" if stop_id else "Belediye Otobüs Durağı",
                "source_name": SOURCE_NAME_BEL,
                "source_license": SOURCE_LICENSE_BEL,
            }
        )
    return pois


def parse_kiosk_json(payload: dict[str, Any]) -> list[dict[str, Any]]:
    pois: list[dict[str, Any]] = []
    seen: set[str] = set()
    for item in payload.get("kioskList") or []:
        termno = clean_text(item.get("termno"))
        name = title_case_tr(item.get("title") or item.get("owner"))
        address = title_case_tr(item.get("address"))
        district = title_case_tr(item.get("district"))
        lat = parse_float(item.get("lat"))
        lng = parse_float(item.get("lng") or item.get("lon"))
        if not name or not valid_canakkale_coord(lat, lng):
            continue
        assert lat is not None and lng is not None
        key = f"kent_kart:{termno or name}:{lat:.5f},{lng:.5f}"
        if key in seen:
            continue
        seen.add(key)
        subtitle = address or (f"{district} Kent Kart Bayii" if district else "Ulaşım Kartı Dolum Noktası")
        pois.append(
            {
                "id": f"kiosk_{termno}" if termno else f"kiosk_{len(pois) + 1}",
                "category": "kent_kart",
                "name": name,
                "lat": round(lat, 6),
                "lng": round(lng, 6),
                "subtitle": subtitle,
                "source_name": SOURCE_NAME_BEL,
                "source_license": SOURCE_LICENSE_BEL,
            }
        )
    return pois


def parse_kml_points(kml_text: str, category: str, default_subtitle: str) -> list[dict[str, Any]]:
    root = ET.fromstring(kml_text)
    pois: list[dict[str, Any]] = []
    seen: set[str] = set()

    for idx, pm in enumerate(root.iter()):
        if not pm.tag.endswith("Placemark"):
            continue
        name = ""
        desc = ""
        coords_text = ""

        for child in pm.iter():
            tag = child.tag.split("}")[-1]
            if tag == "name" and not name and child.text:
                name = title_case_tr(child.text)
            elif tag == "description" and not desc and child.text:
                desc = clean_text(child.text)
            elif tag == "coordinates" and not coords_text and child.text:
                coords_text = child.text.strip()

        if not coords_text:
            continue

        pairs: list[tuple[float, float]] = []
        for token in re.split(r"\s+", coords_text):
            parts = token.split(",")
            if len(parts) < 2:
                continue
            lng = parse_float(parts[0])
            lat = parse_float(parts[1])
            if valid_canakkale_coord(lat, lng):
                assert lat is not None and lng is not None
                pairs.append((lat, lng))

        if not pairs:
            continue

        avg_lat = sum(p[0] for p in pairs) / len(pairs)
        avg_lng = sum(p[1] for p in pairs) / len(pairs)
        if not name:
            name = f"{default_subtitle} #{idx + 1}"

        key = f"{category}:{name}:{avg_lat:.5f},{avg_lng:.5f}"
        if key in seen:
            continue
        seen.add(key)
        pois.append(
            {
                "id": f"{category}_{len(pois) + 1}",
                "category": category,
                "name": name,
                "lat": round(avg_lat, 6),
                "lng": round(avg_lng, 6),
                "subtitle": desc[:140] if desc else default_subtitle,
                "source_name": SOURCE_NAME_BEL,
                "source_license": SOURCE_LICENSE_BEL,
            }
        )

    return pois


def fetch_canakkale_municipal_pois(session: requests.Session) -> list[dict[str, Any]]:
    all_pois: list[dict[str, Any]] = []
    for category, cfg in RESOURCES_CANAKKALE.items():
        try:
            resp = http_get_retry(session, cfg["url"])
            fmt = cfg["format"]
            if fmt == "stops_json":
                items = parse_stops_json(resp.json())
            elif fmt == "kiosk_json":
                items = parse_kiosk_json(resp.json())
            elif fmt == "kml":
                default_sub = {
                    "smart_kiosk": "7/24 Akıllı Vezne (Su Yükleme & Ödeme)",
                    "wifi": "Ücretsiz Belediye Wi-Fi Noktası",
                    "assembly": "Afet ve Acil Durum Toplanma Alanı",
                }.get(category, "Belediye Noktası")
                items = parse_kml_points(resp.text, category, default_sub)
            else:
                items = []
            print(f"[OK] canakkale/{category}: {len(items)} nokta", file=sys.stderr)
            all_pois.extend(items)
        except Exception as exc:  # noqa: BLE001
            print(f"[WARN] canakkale/{category} çekilemedi: {exc}", file=sys.stderr)
    return all_pois


# ---------------------------------------------------------------------------
# 81 İl OpenStreetMap Overpass Statik POI Paketleri
# ---------------------------------------------------------------------------

def _sq_dist(lat1: float, lng1: float, lat2: float, lng2: float) -> float:
    return (lat1 - lat2) ** 2 + (lng1 - lng2) ** 2


def fetch_osm_overpass_pois_for_city(
    session: requests.Session,
    city_cfg: dict[str, Any],
    *,
    include_bus_stops: bool = True,
    max_per_category: int = 450,
) -> list[dict[str, Any]]:
    """OpenStreetMap Overpass API'den seçili ilin bbox'ı için pratik harita noktalarını çeker."""
    s = city_cfg["bbox_south"]
    w = city_cfg["bbox_west"]
    n = city_cfg["bbox_north"]
    e = city_cfg["bbox_east"]
    bbox = f"{s:.4f},{w:.4f},{n:.4f},{e:.4f}"

    bus_clause = f'  node["highway"="bus_stop"]({bbox});\n' if include_bus_stops else ""
    query = (
        "[out:json][timeout:35];\n(\n"
        f"{bus_clause}"
        f'  node["amenity"~"^(atm|bank|parking|charging_station|taxi|ferry_terminal|hospital|clinic)$"]({bbox});\n'
        f'  way["amenity"~"^(parking|hospital|clinic|ferry_terminal)$"]({bbox});\n'
        ");\nout center tags;\n"
    )

    elements: list[dict[str, Any]] = []
    for endpoint in OVERPASS_ENDPOINTS:
        for attempt in range(2):
            try:
                resp = session.post(
                    endpoint,
                    data={"data": query},
                    headers={"Accept": "application/json"},
                    timeout=45,
                )
                if resp.status_code == 200 and resp.text.strip().startswith("{"):
                    elements = resp.json().get("elements") or []
                    print(
                        f"[OK] OSM {city_cfg['id']} ({endpoint}): {len(elements)} ham kayıt",
                        file=sys.stderr,
                    )
                    break
            except Exception as exc:  # noqa: BLE001
                print(f"[WARN] Overpass {city_cfg['id']} {endpoint}: {exc}", file=sys.stderr)
            time.sleep(2.0 * (attempt + 1))
        if elements:
            break

    cat_map = {
        "atm": ("atm", "ATM"),
        "bank": ("atm", "Banka Şubesi & ATM"),
        "parking": ("parking", "Otopark"),
        "charging_station": ("ev_charging", "Elektrikli Araç Şarj İstasyonu"),
        "taxi": ("taxi", "Taksi Durağı"),
        "ferry_terminal": ("ferry", "Feribot / İskele"),
        "hospital": ("health", "Hastane"),
        "clinic": ("health", "Sağlık Kurumu"),
    }

    by_category: dict[str, list[dict[str, Any]]] = {}
    seen: set[str] = set()
    for el in elements:
        tags = el.get("tags") or {}
        if tags.get("highway") == "bus_stop":
            category, default_label = "bus_stop", "Otobüs Durağı"
        else:
            amenity = tags.get("amenity")
            if amenity not in cat_map:
                continue
            category, default_label = cat_map[amenity]

        lat = parse_float(el.get("lat") or (el.get("center") or {}).get("lat"))
        lng = parse_float(el.get("lon") or (el.get("center") or {}).get("lon"))
        if not valid_city_bbox_coord(lat, lng, city_cfg):
            continue
        assert lat is not None and lng is not None

        raw_name = (
            tags.get("name")
            or tags.get("brand")
            or tags.get("operator")
            or default_label
        )
        name = clean_text(raw_name)[:115] or default_label

        sub_parts = []
        if tags.get("operator") and tags.get("operator") != raw_name:
            sub_parts.append(clean_text(tags["operator"]))
        if tags.get("addr:street"):
            sub_parts.append(clean_text(tags["addr:street"]))
        if tags.get("fee") == "no":
            sub_parts.append("Ücretsiz")
        elif tags.get("fee") == "yes":
            sub_parts.append("Ücretli")
        subtitle = " • ".join(sub_parts) if sub_parts else default_label

        key = f"{category}:{name.lower()}:{lat:.4f},{lng:.4f}"
        if key in seen:
            continue
        seen.add(key)

        osm_id = f"{el.get('type', 'n')}_{el.get('id', len(seen))}"
        by_category.setdefault(category, []).append(
            {
                "id": f"osm_{category}_{osm_id}",
                "category": category,
                "name": name,
                "lat": round(lat, 6),
                "lng": round(lng, 6),
                "subtitle": subtitle[:200],
                "source_name": SOURCE_NAME_OSM,
                "source_license": SOURCE_LICENSE_OSM,
            }
        )

    # Büyükşehirlerde JSON paket boyutunu hafif tutmak için kategori başına
    # şehir merkezine en yakın `max_per_category` kayıt seçilir.
    c_lat = city_cfg.get("center_lat", 39.0)
    c_lng = city_cfg.get("center_lng", 35.0)
    pois: list[dict[str, Any]] = []
    for cat, items in by_category.items():
        if len(items) > max_per_category:
            items.sort(key=lambda p: _sq_dist(p["lat"], p["lng"], c_lat, c_lng))
            items = items[:max_per_category]
        pois.extend(items)
    return pois


# ---------------------------------------------------------------------------
# 81 İl Nöbetçi Eczane (Eczane Adresi + Kalıcı Supabase Geocode Cache)
# ---------------------------------------------------------------------------

def _norm_pharmacy_key(name: str, dist: str) -> tuple[str, str]:
    n = re.sub(r"\beczanesi\b", "", name.lower()).strip()
    n = re.sub(r"[^a-z0-9çğıöşü]", "", n)
    d = re.sub(r"[^a-z0-9çğıöşü]", "", dist.lower().strip())
    return (n, d)


def fetch_eczaneadresi_duty_pharmacies(
    session: requests.Session,
    city_slug: str,
) -> list[dict[str, Any]]:
    """eczaneadresi.com (e-Devlet / TİTCK, CC BY 4.0) üzerinden nöbetçi eczaneleri çeker."""
    resp = session.get(
        "https://eczaneadresi.com/api/public/v1/duty-pharmacies",
        params={"city": city_slug, "limit": 200},
        headers={"Accept": "application/json"},
        timeout=25,
    )
    resp.raise_for_status()
    data = resp.json()
    return list(data.get("pharmacies") or [])


def _geocode_pharmacy_nominatim(
    session: requests.Session,
    name: str,
    address: str,
    dist: str,
    city_cfg: dict[str, Any],
) -> tuple[float, float] | None:
    """Eksik koordinatlı nöbetçi eczaneyi OpenStreetMap Nominatim ile adresinden bulur."""
    city_name = city_cfg["name"]
    queries: list[str] = []
    if address:
        queries.append(f"{address}, {dist}, {city_name}, Türkiye")
    queries.append(f"{name} Eczanesi, {dist}, {city_name}, Türkiye")

    for q in queries:
        try:
            time.sleep(1.1)  # Nominatim kullanım politikası (max 1 istek/sn)
            r = session.get(
                "https://nominatim.openstreetmap.org/search",
                params={"q": q, "format": "json", "limit": 1},
                headers={"User-Agent": USER_AGENT},
                timeout=10,
            )
            if r.status_code == 200:
                arr = r.json()
                if arr:
                    lat = parse_float(arr[0].get("lat"))
                    lng = parse_float(arr[0].get("lon"))
                    if valid_city_bbox_coord(lat, lng, city_cfg):
                        assert lat is not None and lng is not None
                        return (lat, lng)
        except Exception:  # noqa: BLE001
            pass
    return None


def _radial_offset(index: int, radius: float = 0.00055) -> tuple[float, float]:
    angle = (index % 12) * (math.pi / 6.0)
    ring = 1 + (index // 12) * 0.6
    return (radius * ring * math.cos(angle), radius * ring * math.sin(angle))


def load_supabase_geocode_cache(
    supabase_url: str,
    service_key: str,
) -> dict[tuple[str, str, str], tuple[float, float]]:
    """Supabase `public.pharmacy_geocode_cache` tablosunu tek seferde RAM'e yükler."""
    headers = {
        "apikey": service_key,
        "Authorization": f"Bearer {service_key}",
    }
    cache: dict[tuple[str, str, str], tuple[float, float]] = {}
    offset = 0
    page_size = 1000
    while True:
        resp = requests.get(
            f"{supabase_url}/rest/v1/pharmacy_geocode_cache",
            params={
                "select": "city_id,norm_name,district,lat,lng",
                "limit": page_size,
                "offset": offset,
            },
            headers=headers,
            timeout=25,
        )
        if resp.status_code == 404:
            # 007 migration henüz uygulanmamışsa sessizce boş cache ile devam et.
            return cache
        resp.raise_for_status()
        rows = resp.json()
        for row in rows:
            lat = parse_float(row.get("lat"))
            lng = parse_float(row.get("lng"))
            if valid_turkiye_coord(lat, lng):
                assert lat is not None and lng is not None
                key = (row["city_id"], row["norm_name"], row.get("district") or "")
                cache[key] = (lat, lng)
        if len(rows) < page_size:
            break
        offset += page_size
    return cache


def upsert_supabase_geocode_cache(
    supabase_url: str,
    service_key: str,
    entries: list[dict[str, Any]],
) -> None:
    if not entries:
        return
    headers = {
        "apikey": service_key,
        "Authorization": f"Bearer {service_key}",
        "Content-Type": "application/json",
        "Prefer": "resolution=merge-duplicates,return=minimal",
    }
    endpoint = f"{supabase_url}/rest/v1/pharmacy_geocode_cache?on_conflict=city_id,norm_name,district"
    for i in range(0, len(entries), 100):
        batch = entries[i : i + 100]
        resp = requests.post(endpoint, headers=headers, json=batch, timeout=25)
        if resp.status_code not in (200, 201, 204):
            print(
                f"[WARN] pharmacy_geocode_cache yazılamadı ({resp.status_code}): {resp.text[:200]}",
                file=sys.stderr,
            )
            return


def fetch_duty_pharmacies_for_city(
    session: requests.Session,
    city_cfg: dict[str, Any],
    *,
    geocode_cache: dict[tuple[str, str, str], tuple[float, float]] | None = None,
    nominatim_budget: list[int] | None = None,
    new_cache_entries: list[dict[str, Any]] | None = None,
) -> tuple[list[dict[str, Any]], dict[str, int]]:
    """
    Seçili il için eczaneadresi.com üzerinden günlük nöbetçi eczaneleri çeker.
    Koordinatı eksik olanları önce kalıcı cache'ten, yoksa kalan Nominatim bütçesiyle çözer.
    """
    city_id = city_cfg["id"]
    raw_items = fetch_eczaneadresi_duty_pharmacies(session, city_id)

    pois: list[dict[str, Any]] = []
    seen_keys: set[tuple[str, str]] = set()
    stats = {"api_coords": 0, "cache_hits": 0, "nominatim_hits": 0, "fallbacks": 0}

    for idx, item in enumerate(raw_items):
        name = title_case_tr(item.get("name"))
        # Kaynak API'deki bilinen "EATA / EEATA" yazım hatasını düzelt.
        name = re.sub(r"\bE+ata\b", "Ata", name, flags=re.IGNORECASE)
        dist = title_case_tr(item.get("district"))
        address = clean_text(item.get("address"))
        phone = clean_text(item.get("phoneE164") or item.get("phone"))
        if not name:
            continue

        norm_name, norm_dist = _norm_pharmacy_key(name, dist)
        key = (norm_name, norm_dist)
        if key in seen_keys:
            continue
        seen_keys.add(key)

        lat: float | None = None
        lng: float | None = None

        c1 = parse_float(item.get("lat"))
        c2 = parse_float(item.get("lng"))
        if valid_city_bbox_coord(c1, c2, city_cfg):
            lat, lng = c1, c2
            stats["api_coords"] += 1

        cache_key = (city_id, norm_name, norm_dist)
        if (lat is None or lng is None) and geocode_cache is not None and cache_key in geocode_cache:
            lat, lng = geocode_cache[cache_key]
            stats["cache_hits"] += 1

        if (lat is None or lng is None) and (nominatim_budget is None or nominatim_budget[0] > 0):
            if nominatim_budget is not None:
                nominatim_budget[0] -= 1
            geo = _geocode_pharmacy_nominatim(session, name, address, dist, city_cfg)
            if geo is not None:
                lat, lng = geo
                stats["nominatim_hits"] += 1
                if geocode_cache is not None:
                    geocode_cache[cache_key] = geo
                if new_cache_entries is not None:
                    new_cache_entries.append(
                        {
                            "city_id": city_id,
                            "norm_name": norm_name,
                            "district": norm_dist,
                            "lat": round(lat, 6),
                            "lng": round(lng, 6),
                            "source": "nominatim",
                            "updated_at": dt.datetime.now(dt.timezone.utc).isoformat(),
                        }
                    )

        if lat is None or lng is None:
            stats["fallbacks"] += 1
            if city_id == "canakkale" and dist.lower().strip() in CANAKKALE_DISTRICT_CENTERS:
                fb = CANAKKALE_DISTRICT_CENTERS[dist.lower().strip()]
            else:
                fb = (city_cfg["center_lat"], city_cfg["center_lng"])
            d_lat, d_lng = _radial_offset(idx)
            lat = fb[0] + d_lat
            lng = fb[1] + d_lng

        display_name = name if "eczane" in name.lower() else f"{name} Eczanesi"
        sub_parts = [p for p in (dist, phone, address) if p]
        pois.append(
            {
                "id": f"duty_pharmacy_{idx + 1}_{re.sub(r'[^a-z0-9]', '', norm_name)[:20]}",
                "category": "duty_pharmacy",
                "name": display_name[:115],
                "lat": round(lat, 6),
                "lng": round(lng, 6),
                "subtitle": " • ".join(sub_parts)[:220],
                "source_name": SOURCE_NAME_ECZANE,
                "source_license": SOURCE_LICENSE_ECZANE,
            }
        )

    return pois, stats


# ---------------------------------------------------------------------------
# Supabase Yazım Katmanı
# ---------------------------------------------------------------------------

def fetch_active_city_ids_supabase(supabase_url: str, service_key: str) -> list[str]:
    resp = requests.get(
        f"{supabase_url}/rest/v1/cities",
        params={
            "select": "id",
            "is_active": "eq.true",
            "order": "sort_order.asc,name.asc",
            "limit": 200,
        },
        headers={"apikey": service_key, "Authorization": f"Bearer {service_key}"},
        timeout=20,
    )
    resp.raise_for_status()
    return [row["id"] for row in resp.json() if row.get("id")]


def upsert_supabase_pois(
    city_id: str,
    pois: list[dict[str, Any]],
    *,
    replace_categories: list[str] | None = None,
) -> None:
    supabase_url = os.environ.get("SUPABASE_URL", "").rstrip("/")
    service_key = os.environ.get("SUPABASE_SERVICE_ROLE_KEY", "")
    if not supabase_url or not service_key:
        raise RuntimeError("SUPABASE_URL ve SUPABASE_SERVICE_ROLE_KEY ortam değişkenleri gerekli.")

    headers = {
        "apikey": service_key,
        "Authorization": f"Bearer {service_key}",
        "Content-Type": "application/json",
    }

    if replace_categories:
        for cat in replace_categories:
            del_url = f"{supabase_url}/rest/v1/city_pois?city_id=eq.{city_id}&category=eq.{cat}"
            d_resp = requests.delete(del_url, headers=headers, timeout=20)
            if d_resp.status_code not in (200, 204):
                raise RuntimeError(
                    f"Eski {city_id}/{cat} kayıtları silinemedi ({d_resp.status_code}): {d_resp.text[:200]}"
                )

    if not pois:
        return

    upsert_headers = {
        **headers,
        "Prefer": "resolution=merge-duplicates,return=minimal",
    }
    rows = [
        {
            "external_id": f"{city_id}:{p['id']}",
            "city_id": city_id,
            "category": p["category"],
            "name": p["name"],
            "subtitle": p.get("subtitle", ""),
            "lat": p["lat"],
            "lng": p["lng"],
            "source_name": p.get("source_name", SOURCE_NAME_OSM),
            "source_license": p.get("source_license", SOURCE_LICENSE_OSM),
        }
        for p in pois
    ]

    endpoint = f"{supabase_url}/rest/v1/city_pois?on_conflict=external_id"
    for i in range(0, len(rows), 100):
        batch = rows[i : i + 100]
        resp = requests.post(endpoint, headers=upsert_headers, json=batch, timeout=30)
        if resp.status_code not in (200, 201, 204):
            raise RuntimeError(f"Supabase POI yazım hatası ({resp.status_code}): {resp.text[:300]}")


def _write_github_summary(markdown: str) -> None:
    print(markdown)
    summary_path = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary_path:
        with open(summary_path, "a", encoding="utf-8") as fh:
            fh.write(markdown + "\n")


def _resolve_target_cities(
    all_cities: dict[str, dict[str, Any]],
    city_arg: str,
    *,
    all_active: bool,
) -> list[str]:
    if all_active or city_arg.strip() == "all-active":
        supabase_url = os.environ.get("SUPABASE_URL", "").strip().rstrip("/")
        service_key = os.environ.get("SUPABASE_SERVICE_ROLE_KEY", "").strip()
        if supabase_url and service_key:
            try:
                active = fetch_active_city_ids_supabase(supabase_url, service_key)
                valid = [cid for cid in active if cid in all_cities]
                if valid:
                    return valid
            except Exception as exc:  # noqa: BLE001
                print(f"[WARN] Supabase aktif şehirler alınamadı, cities_tr.json kullanılacak: {exc}", file=sys.stderr)
        return list(all_cities.keys())

    ids = [c.strip() for c in city_arg.split(",") if c.strip()]
    unknown = [c for c in ids if c not in all_cities]
    if unknown:
        raise ValueError(f"Bilinmeyen şehir(ler): {', '.join(unknown)}")
    return ids


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Locale 81 İl şehir noktaları (Nöbetçi Eczane & OSM Statik Paketler) senkronizasyonu"
    )
    parser.add_argument(
        "--city",
        default="canakkale",
        help="Şehir slug, virgüllü liste veya 'all-active'",
    )
    parser.add_argument(
        "--all-active",
        action="store_true",
        help="Tüm aktif 81 il için çalıştır",
    )
    parser.add_argument(
        "--output",
        default="assets/data/canakkale_pois.json",
        help="Tek şehir yerel JSON asset dosya yolu",
    )
    parser.add_argument(
        "--push-supabase",
        action="store_true",
        help="Supabase public.city_pois tablosuna yaz",
    )
    parser.add_argument(
        "--only-duty-pharmacy",
        action="store_true",
        help="Yalnızca Eczane Adresi günlük nöbetçi eczanelerini çek ve Supabase'de yenile",
    )
    parser.add_argument(
        "--max-nominatim",
        type=int,
        default=55,
        help="Çalıştırma başına en fazla yeni Nominatim geocode isteği (varsayılan: 55)",
    )
    parser.add_argument(
        "--build-osm-packs",
        action="store_true",
        help="Seçili şehirler için statik CDN JSON paketleri üret (<out-dir>/{city_id}.json)",
    )
    parser.add_argument(
        "--out-dir",
        default="/tmp/pois_packs",
        help="--build-osm-packs çıktı klasörü",
    )
    args = parser.parse_args()

    all_cities = load_cities_tr()
    session = requests.Session()
    session.headers["User-Agent"] = USER_AGENT

    # MOD 1: 81 İl Günlük Nöbetçi Eczane Senkronizasyonu
    if args.only_duty_pharmacy:
        target_ids = _resolve_target_cities(all_cities, args.city, all_active=args.all_active)
        supabase_url = os.environ.get("SUPABASE_URL", "").strip().rstrip("/")
        service_key = os.environ.get("SUPABASE_SERVICE_ROLE_KEY", "").strip()

        geocode_cache: dict[tuple[str, str, str], tuple[float, float]] = {}
        if supabase_url and service_key:
            try:
                geocode_cache = load_supabase_geocode_cache(supabase_url, service_key)
                print(f"[INFO] pharmacy_geocode_cache yüklendi: {len(geocode_cache)} kayıt", file=sys.stderr)
            except Exception as exc:  # noqa: BLE001
                print(f"[WARN] Geocode cache okunamadı: {exc}", file=sys.stderr)

        budget = [args.max_nominatim]
        new_cache_entries: list[dict[str, Any]] = []
        total_pharmacies = 0
        total_cache_hits = 0
        total_nominatim = 0
        total_fallbacks = 0
        failed_cities: list[str] = []

        for idx, cid in enumerate(target_ids):
            city_cfg = all_cities[cid]
            try:
                pharmacies, st = fetch_duty_pharmacies_for_city(
                    session,
                    city_cfg,
                    geocode_cache=geocode_cache,
                    nominatim_budget=budget,
                    new_cache_entries=new_cache_entries,
                )
                total_pharmacies += len(pharmacies)
                total_cache_hits += st["cache_hits"]
                total_nominatim += st["nominatim_hits"]
                total_fallbacks += st["fallbacks"]
                if args.push_supabase and pharmacies:
                    upsert_supabase_pois(cid, pharmacies, replace_categories=["duty_pharmacy"])
                print(
                    f"[OK] {cid}: {len(pharmacies)} eczane "
                    f"(api={st['api_coords']}, cache={st['cache_hits']}, nom={st['nominatim_hits']}, fb={st['fallbacks']})",
                    file=sys.stderr,
                )
            except Exception as exc:  # noqa: BLE001
                failed_cities.append(f"{cid}: {exc}")
                print(f"[WARN] {cid} nöbetçi eczane hatası: {exc}", file=sys.stderr)
            if idx + 1 < len(target_ids):
                time.sleep(0.25)

        if args.push_supabase and supabase_url and service_key and new_cache_entries:
            upsert_supabase_geocode_cache(supabase_url, service_key, new_cache_entries)
            print(f"[OK] pharmacy_geocode_cache güncellendi (+{len(new_cache_entries)} yeni koordinat)", file=sys.stderr)

        summary_lines = [
            f"## Nöbetçi Eczane Senkronizasyonu ({len(target_ids)} il — Eczane Adresi)",
            "",
            f"- **Toplam nöbetçi eczane:** `{total_pharmacies}`",
            f"- **Kalıcı cache isabeti:** `{total_cache_hits}`",
            f"- **Yeni Nominatim geocode (cache'e yazıldı):** `{total_nominatim}`",
            f"- **Şehir/ilçe merkezi fallback:** `{total_fallbacks}`",
            f"- **Hatalı il sayısı:** `{len(failed_cities)}`",
        ]
        if failed_cities:
            summary_lines.append("")
            summary_lines.append("**Uyarılar:** " + "; ".join(failed_cities[:15]))
        _write_github_summary("\n".join(summary_lines))
        return 0 if total_pharmacies > 0 or not failed_cities else 1

    # MOD 2: 81 İl Statik OSM (+ Çanakkale Belediye) JSON CDN Paketleri
    if args.build_osm_packs:
        target_ids = _resolve_target_cities(all_cities, args.city, all_active=args.all_active)
        out_dir = pathlib.Path(args.out_dir)
        out_dir.mkdir(parents=True, exist_ok=True)
        manifest: dict[str, Any] = {
            "generated_at": dt.datetime.now(dt.timezone.utc).isoformat(),
            "cities": {},
        }
        for idx, cid in enumerate(target_ids):
            city_cfg = all_cities[cid]
            pois: list[dict[str, Any]] = []
            include_osm_bus = True
            source_name = SOURCE_NAME_OSM
            source_license = SOURCE_LICENSE_OSM

            if cid == "canakkale":
                muni = fetch_canakkale_municipal_pois(session)
                pois.extend(muni)
                if any(p["category"] == "bus_stop" for p in muni):
                    include_osm_bus = False
                source_name = f"{SOURCE_NAME_BEL} & {SOURCE_NAME_OSM}"
                source_license = f"{SOURCE_LICENSE_BEL} & {SOURCE_LICENSE_OSM}"

            osm_items = fetch_osm_overpass_pois_for_city(
                session,
                city_cfg,
                include_bus_stops=include_osm_bus,
            )
            pois.extend(osm_items)

            payload = {
                "city_id": cid,
                "source_name": source_name,
                "source_license": source_license,
                "source_url": "https://www.openstreetmap.org/",
                "generated_at": manifest["generated_at"],
                "count": len(pois),
                "items": pois,
            }
            out_file = out_dir / f"{cid}.json"
            out_file.write_text(
                json.dumps(payload, ensure_ascii=False, separators=(",", ":")),
                encoding="utf-8",
            )
            manifest["cities"][cid] = {"count": len(pois), "bytes": out_file.stat().st_size}
            print(f"[PACK] {out_file.name}: {len(pois)} nokta ({out_file.stat().st_size} B)", file=sys.stderr)
            if idx + 1 < len(target_ids):
                time.sleep(1.5)

        (out_dir / "index.json").write_text(
            json.dumps(manifest, ensure_ascii=False, indent=2),
            encoding="utf-8",
        )
        _write_github_summary(
            f"## Statik Şehir POI Paketleri ({len(target_ids)} il)\n\n"
            f"- Toplam nokta: `{sum(c['count'] for c in manifest['cities'].values())}`"
        )
        return 0

    # MOD 3: Tek Şehir Yerel Asset Üretimi (varsayılan: Çanakkale)
    cid = args.city.strip()
    if cid not in all_cities:
        print(f"Bilinmeyen şehir: {cid}", file=sys.stderr)
        return 1
    city_cfg = all_cities[cid]
    pois = []
    include_osm_bus = True
    if cid == "canakkale":
        pois.extend(fetch_canakkale_municipal_pois(session))
        if any(p["category"] == "bus_stop" for p in pois):
            include_osm_bus = False
    pois.extend(fetch_osm_overpass_pois_for_city(session, city_cfg, include_bus_stops=include_osm_bus))
    if not pois:
        print("Hiç POI çekilemedi.", file=sys.stderr)
        return 1

    payload = {
        "city_id": cid,
        "source_name": f"{SOURCE_NAME_BEL} & {SOURCE_NAME_OSM}" if cid == "canakkale" else SOURCE_NAME_OSM,
        "source_license": f"{SOURCE_LICENSE_BEL} & {SOURCE_LICENSE_OSM}" if cid == "canakkale" else SOURCE_LICENSE_OSM,
        "source_url": "https://acikveri.canakkale.bel.tr/" if cid == "canakkale" else "https://www.openstreetmap.org/",
        "count": len(pois),
        "items": pois,
    }
    out_path = pathlib.Path(args.output)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(
        json.dumps(payload, ensure_ascii=False, separators=(",", ":")),
        encoding="utf-8",
    )
    print(f"Yazıldı: {out_path} ({len(pois)} nokta, {out_path.stat().st_size} bayt)")

    if args.push_supabase:
        upsert_supabase_pois(cid, pois)
        print(f"Supabase city_pois güncellendi ({len(pois)} kayıt).")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
