#!/usr/bin/env python3
"""
Locale — Çanakkale Şehir Noktaları (Belediye Açık Veri + OSM Overpass + CollectAPI Nöbetçi Eczane)
Senkronizasyon Betiği.

Katmanlar:
  Belediye Açık Veri (acikveri.canakkale.bel.tr):
    - bus_stop     : Toplu Taşıma Durakları (stops.json)
    - kent_kart    : Kent Kart Bayii Noktaları (allkiosk.json)
    - smart_kiosk  : Akıllı Vezne / Su Yükleme Sistemleri (KML)
    - wifi         : Ücretsiz Belediye Wi-Fi Noktaları (KML)
    - assembly     : Afet Toplanma Alanları (KML)
  OpenStreetMap Overpass API:
    - atm          : ATM & Banka Şubeleri
    - parking      : Otoparklar
    - ev_charging  : Elektrikli Araç Şarj İstasyonları
    - taxi         : Taksi Durakları
    - ferry        : Feribot / İskeleler
    - health       : Hastane & Sağlık Kurumları
  CollectAPI (COLLECTAPI_KEY ortam değişkeni varsa):
    - duty_pharmacy: Günlük Nöbetçi Eczaneler (`--only-duty-pharmacy` ile günlük çalışır)
"""

from __future__ import annotations

import argparse
import json
import os
import pathlib
import re
import sys
import time
import xml.etree.ElementTree as ET
from typing import Any

import requests

USER_AGENT = (
    "LocalePOISync/1.1 (+https://github.com/jenjenrosso/locale; "
    "contact: mskaraoglu@wensyslab.com)"
)

SOURCE_NAME_BEL = "Çanakkale Belediyesi Açık Veri Portalı"
SOURCE_LICENSE_BEL = "Çanakkale Açık Veri Lisansı"
SOURCE_NAME_OSM = "OpenStreetMap Katkıcıları"
SOURCE_LICENSE_OSM = "ODbL"
SOURCE_NAME_COLLECT = "CollectAPI Nöbetçi Eczane"

RESOURCES = {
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

OVERPASS_ENDPOINTS = (
    "https://maps.mail.ru/osm/tools/overpass/api/interpreter",
    "https://overpass-api.de/api/interpreter",
    "https://overpass.kumi.systems/api/interpreter",
)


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


def valid_canakkale_coord(lat: float | None, lng: float | None) -> bool:
    if lat is None or lng is None:
        return False
    return 39.4 <= lat <= 40.75 and 25.5 <= lng <= 27.6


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
        key = f"kent_kart:{termno or name}:{lat:.5f},{lng:.5f}"
        if key in seen:
            continue
        seen.add(key)
        subtitle = address or (f"{district} Kent Kart Bayii" if district else "Kent Kart Dolum Noktası")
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


def fetch_osm_overpass_pois(session: requests.Session) -> list[dict[str, Any]]:
    """OpenStreetMap Overpass API'den Çanakkale günlük acil & pratik noktalarını çeker."""
    query = """
[out:json][timeout:30];
(
  node["amenity"~"^(atm|bank|parking|charging_station|taxi|ferry_terminal|hospital|clinic)$"](39.55,25.65,40.55,27.45);
  way["amenity"~"^(parking|hospital|clinic|ferry_terminal)$"](39.55,25.65,40.55,27.45);
);
out center tags;
"""
    elements: list[dict[str, Any]] = []
    for endpoint in OVERPASS_ENDPOINTS:
        for attempt in range(2):
            try:
                resp = session.post(
                    endpoint,
                    data={"data": query},
                    headers={"Accept": "application/json"},
                    timeout=35,
                )
                if resp.status_code == 200 and resp.text.strip().startswith("{"):
                    elements = resp.json().get("elements") or []
                    print(f"[OK] OSM Overpass ({endpoint}): {len(elements)} ham kayıt", file=sys.stderr)
                    break
            except Exception as exc:  # noqa: BLE001
                print(f"[WARN] Overpass {endpoint}: {exc}", file=sys.stderr)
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

    pois: list[dict[str, Any]] = []
    seen: set[str] = set()
    for el in elements:
        tags = el.get("tags") or {}
        amenity = tags.get("amenity")
        if amenity not in cat_map:
            continue
        category, default_label = cat_map[amenity]
        lat = parse_float(el.get("lat") or (el.get("center") or {}).get("lat"))
        lng = parse_float(el.get("lon") or (el.get("center") or {}).get("lon"))
        if not valid_canakkale_coord(lat, lng):
            continue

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

        osm_id = f"{el.get('type', 'n')}_{el.get('id', len(pois))}"
        pois.append(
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
    return pois


def _norm_pharmacy_key(name: str, dist: str) -> tuple[str, str]:
    n = re.sub(r"\beczanesi\b", "", name.lower()).strip()
    n = re.sub(r"[^a-z0-9çğıöşü]", "", n)
    d = re.sub(r"[^a-z0-9çğıöşü]", "", dist.lower().strip())
    return (n, d)


def fetch_eczaneadresi_duty_pharmacies(
    session: requests.Session,
    city_slug: str = "canakkale",
) -> list[dict[str, Any]]:
    """eczaneadresi.com (e-Devlet / TİTCK) üzerinden Merkez dahil nöbetçi eczaneleri çeker."""
    resp = session.get(
        "https://eczaneadresi.com/api/public/v1/duty-pharmacies",
        params={"city": city_slug, "limit": 100},
        headers={"Accept": "application/json"},
        timeout=20,
    )
    resp.raise_for_status()
    data = resp.json()
    return list(data.get("pharmacies") or [])


def _geocode_pharmacy_nominatim(
    session: requests.Session,
    name: str,
    address: str,
    dist: str,
) -> tuple[float, float] | None:
    """Eksik koordinatlı nöbetçi eczaneyi OpenStreetMap Nominatim ile adresinden bulur."""
    queries = []
    if address:
        queries.append(f"{address}, {dist}, Çanakkale, Türkiye")
    queries.append(f"{name} Eczanesi, {dist}, Çanakkale, Türkiye")

    for q in queries:
        try:
            r = session.get(
                "https://nominatim.openstreetmap.org/search",
                params={"q": q, "format": "json", "limit": 1},
                headers={"User-Agent": "LocaleCanakkaleBot/1.0"},
                timeout=8,
            )
            if r.status_code == 200:
                arr = r.json()
                if arr:
                    lat = parse_float(arr[0].get("lat"))
                    lng = parse_float(arr[0].get("lon"))
                    if valid_canakkale_coord(lat, lng):
                        return (lat, lng)  # type: ignore[return-value]
        except Exception:  # noqa: BLE001
            pass
    return None


def fetch_collectapi_duty_pharmacies(session: requests.Session, city_name: str = "Çanakkale") -> list[dict[str, Any]]:
    """eczaneadresi.com (Merkez dahil) + CollectAPI (koordinat zenginleştirme) ile nöbetçi eczaneleri çeker."""
    fallback_centers: dict[str, tuple[float, float]] = {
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

    # 1. CollectAPI koordinat/kayıt havuzu (opsiyonel, anahtar varsa)
    collect_by_key: dict[tuple[str, str], tuple[float, float]] = {}
    collect_items: list[dict[str, Any]] = []
    api_key = os.environ.get("COLLECTAPI_KEY", "").strip()
    if api_key:
        try:
            resp = session.get(
                "https://api.collectapi.com/health/dutyPharmacy",
                params={"il": city_name},
                headers={
                    "authorization": f"apikey {api_key}",
                    "content-type": "application/json",
                },
                timeout=20,
            )
            if resp.status_code == 200:
                collect_items = list(resp.json().get("result") or [])
                for ci in collect_items:
                    cname = title_case_tr(ci.get("name"))
                    cdist = title_case_tr(ci.get("dist"))
                    cloc = clean_text(ci.get("loc"))
                    if cname and "," in cloc:
                        s1, s2 = cloc.split(",", 1)
                        c1, c2 = parse_float(s1), parse_float(s2)
                        if valid_canakkale_coord(c1, c2):
                            collect_by_key[_norm_pharmacy_key(cname, cdist)] = (c1, c2)  # type: ignore[assignment]
                        elif valid_canakkale_coord(c2, c1):
                            collect_by_key[_norm_pharmacy_key(cname, cdist)] = (c2, c1)  # type: ignore[assignment]
        except Exception as exc:  # noqa: BLE001
            print(f"[WARN] CollectAPI hatası (eczaneadresi ile devam): {exc}", file=sys.stderr)

    # 2. Birincil kaynak: eczaneadresi.com (Merkez dahil, ücretsiz, e-Devlet/TİTCK)
    ea_items: list[dict[str, Any]] = []
    try:
        ea_items = fetch_eczaneadresi_duty_pharmacies(session, "canakkale")
    except Exception as exc:  # noqa: BLE001
        print(f"[WARN] eczaneadresi.com hatası: {exc}", file=sys.stderr)

    pois: list[dict[str, Any]] = []
    seen_keys: set[tuple[str, str]] = set()
    source_rows = ea_items if ea_items else collect_items
    used_ea = bool(ea_items)

    for idx, item in enumerate(source_rows):
        name = title_case_tr(item.get("name"))
        name = re.sub(r"\bE+ata\b", "Ata", name, flags=re.IGNORECASE)
        dist = title_case_tr(item.get("district") if used_ea else item.get("dist"))
        address = clean_text(item.get("address"))
        phone = clean_text(item.get("phoneE164") or item.get("phone"))
        if not name:
            continue

        key = _norm_pharmacy_key(name, dist)
        if key in seen_keys:
            continue
        seen_keys.add(key)

        lat: float | None = None
        lng: float | None = None

        if used_ea:
            c1 = parse_float(str(item.get("lat"))) if item.get("lat") is not None else None
            c2 = parse_float(str(item.get("lng"))) if item.get("lng") is not None else None
            if valid_canakkale_coord(c1, c2):
                lat, lng = c1, c2
            elif key in collect_by_key:
                lat, lng = collect_by_key[key]
        else:
            loc = clean_text(item.get("loc"))
            if "," in loc:
                lat_s, lng_s = loc.split(",", 1)
                c1, c2 = parse_float(lat_s), parse_float(lng_s)
                if valid_canakkale_coord(c1, c2):
                    lat, lng = c1, c2
                elif valid_canakkale_coord(c2, c1):
                    lat, lng = c2, c1

        if lat is None or lng is None:
            geo = _geocode_pharmacy_nominatim(session, name, address, dist)
            if geo is not None:
                lat, lng = geo

        if lat is None or lng is None:
            dist_key = dist.lower().strip()
            fb = fallback_centers.get(dist_key, (40.1467, 26.4086))
            offset = (idx % 5) * 0.0004
            lat = fb[0] + offset
            lng = fb[1] + offset

        display_name = name if "eczane" in name.lower() else f"{name} Eczanesi"
        sub_parts = [p for p in (dist, phone, address) if p]
        pois.append(
            {
                "id": f"duty_pharmacy_{idx + 1}_{re.sub(r'[^a-z0-9]', '', name.lower())[:20]}",
                "category": "duty_pharmacy",
                "name": display_name[:115],
                "lat": round(lat, 6),
                "lng": round(lng, 6),
                "subtitle": " • ".join(sub_parts)[:220],
                "source_name": "Veri: Eczane Adresi" if used_ea else SOURCE_NAME_COLLECT,
                "source_license": "CC BY 4.0 (e-Devlet / TİTCK)" if used_ea else "CollectAPI",
            }
        )

    dists_found = sorted({title_case_tr(i.get("district") or i.get("dist")) for i in source_rows if (i.get("district") or i.get("dist"))})
    print(
        f"[OK] duty_pharmacy: {len(pois)} nöbetçi eczane (kaynak: {'Eczane Adresi' if used_ea else 'CollectAPI'}, ilçeler: {', '.join(dists_found)})",
        file=sys.stderr,
    )
    return pois


def fetch_all_static_canakkale_pois(session: requests.Session) -> list[dict[str, Any]]:
    all_pois: list[dict[str, Any]] = []
    for category, cfg in RESOURCES.items():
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
            print(f"[OK] {category}: {len(items)} nokta", file=sys.stderr)
            all_pois.extend(items)
        except Exception as exc:  # noqa: BLE001
            print(f"[WARN] {category} çekilemedi: {exc}", file=sys.stderr)

    all_pois.extend(fetch_osm_overpass_pois(session))
    return all_pois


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
                raise RuntimeError(f"Eski {cat} kayıtları silinemedi ({d_resp.status_code}): {d_resp.text[:200]}")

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
            "source_name": p.get("source_name", SOURCE_NAME_BEL),
            "source_license": p.get("source_license", SOURCE_LICENSE_BEL),
        }
        for p in pois
    ]

    endpoint = f"{supabase_url}/rest/v1/city_pois?on_conflict=external_id"
    for i in range(0, len(rows), 100):
        batch = rows[i : i + 100]
        resp = requests.post(endpoint, headers=upsert_headers, json=batch, timeout=30)
        if resp.status_code not in (200, 201, 204):
            raise RuntimeError(f"Supabase POI yazım hatası ({resp.status_code}): {resp.text[:300]}")


def main() -> int:
    parser = argparse.ArgumentParser(description="Çanakkale şehir noktaları (POI) senkronizasyonu")
    parser.add_argument(
        "--output",
        default="assets/data/canakkale_pois.json",
        help="Üretilecek yerel JSON asset dosya yolu",
    )
    parser.add_argument(
        "--push-supabase",
        action="store_true",
        help="Supabase public.city_pois tablosuna da yaz",
    )
    parser.add_argument(
        "--only-duty-pharmacy",
        action="store_true",
        help="Yalnızca CollectAPI günlük nöbetçi eczanelerini çek ve Supabase'de yenile",
    )
    args = parser.parse_args()

    session = requests.Session()
    session.headers["User-Agent"] = USER_AGENT

    if args.only_duty_pharmacy:
        pharmacies = fetch_collectapi_duty_pharmacies(session, "Çanakkale")
        if args.push_supabase and pharmacies:
            upsert_supabase_pois("canakkale", pharmacies, replace_categories=["duty_pharmacy"])
            print(f"Supabase duty_pharmacy yenilendi ({len(pharmacies)} eczane).")
        return 0

    pois = fetch_all_static_canakkale_pois(session)
    if not pois:
        print("Hiç POI çekilemedi.", file=sys.stderr)
        return 1

    payload = {
        "city_id": "canakkale",
        "source_name": f"{SOURCE_NAME_BEL} & {SOURCE_NAME_OSM}",
        "source_license": f"{SOURCE_LICENSE_BEL} & {SOURCE_LICENSE_OSM}",
        "source_url": "https://acikveri.canakkale.bel.tr/",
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
        upsert_supabase_pois("canakkale", pois)
        print(f"Supabase city_pois güncellendi ({len(pois)} kayıt).")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
