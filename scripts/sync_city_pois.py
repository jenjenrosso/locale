#!/usr/bin/env python3
"""
Locale — Çanakkale Belediyesi Açık Veri (CKAN) Şehir Noktaları (POI) Senkron Betiği.

Çanakkale Belediyesi Açık Veri Portalı'ndan (acikveri.canakkale.bel.tr) aşağıdaki
katmanları retry mekanizmasıyla çeker, temizler ve:
  1. Mobil/Web için kompakt JSON asset üretir (`assets/data/canakkale_pois.json`)
  2. İsteğe bağlı olarak Supabase `public.city_pois` tablosuna senkronize eder.

Katmanlar:
  - bus_stop  : Toplu Taşıma Durakları (stops.json)
  - kent_kart : Kent Kart Bayii Noktaları (allkiosk.json)
  - wifi      : Ücretsiz Belediye Wi-Fi Noktaları (KML)
  - assembly  : Afet Toplanma Alanları (KML)

Lisans: Çanakkale Açık Veri Lisansı (https://acikveri.canakkale.bel.tr/)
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
    "LocalePOISync/1.0 (+https://github.com/jenjenrosso/locale; "
    "contact: mskaraoglu@wensyslab.com)"
)

SOURCE_NAME = "Çanakkale Belediyesi Açık Veri Portalı"
SOURCE_LICENSE = "Çanakkale Açık Veri Lisansı"

RESOURCES = {
    "bus_stop": {
        "format": "stops_json",
        "url": "https://acikveri.canakkale.bel.tr/dataset/f7f67c77-e4b0-467c-8998-2724afb670f0/resource/862dfaa0-1d27-49b3-bb8e-6026308fed1d/download/stops.json",
    },
    "kent_kart": {
        "format": "kiosk_json",
        "url": "https://acikveri.canakkale.bel.tr/dataset/4b7499b0-3edf-48b1-a245-1df2adb8878d/resource/d77db9ff-1ffa-477a-bc45-c1a047e08ee7/download/allkiosk.json",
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


def clean_text(raw: str | None) -> str:
    if not raw:
        return ""
    text = re.sub(r"<[^>]+>", " ", str(raw))
    return re.sub(r"\s+", " ", text).strip()


def title_case_tr(text: str) -> str:
    """Tamamı BÜYÜK HARF belediye adlarını okunaklı Türkçe başlık biçimine çevirir."""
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
    # Çanakkale ili kaba sınırları (Bozcaada/Gökçeada/Gelibolu/Biga dahil)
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

        # Nokta veya çokgen koordinatları (çokgende merkez noktası alınır)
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
            }
        )

    return pois


def fetch_all_canakkale_pois() -> list[dict[str, Any]]:
    session = requests.Session()
    session.headers["User-Agent"] = USER_AGENT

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
                default_sub = (
                    "Ücretsiz Belediye Wi-Fi Noktası"
                    if category == "wifi"
                    else "Afet ve Acil Durum Toplanma Alanı"
                )
                items = parse_kml_points(resp.text, category, default_sub)
            else:
                items = []
            print(f"[OK] {category}: {len(items)} nokta", file=sys.stderr)
            all_pois.extend(items)
        except Exception as exc:  # noqa: BLE001
            print(f"[WARN] {category} çekilemedi: {exc}", file=sys.stderr)
    return all_pois


def upsert_supabase_pois(city_id: str, pois: list[dict[str, Any]]) -> None:
    supabase_url = os.environ.get("SUPABASE_URL", "").rstrip("/")
    service_key = os.environ.get("SUPABASE_SERVICE_ROLE_KEY", "")
    if not supabase_url or not service_key:
        raise RuntimeError("SUPABASE_URL ve SUPABASE_SERVICE_ROLE_KEY ortam değişkenleri gerekli.")

    headers = {
        "apikey": service_key,
        "Authorization": f"Bearer {service_key}",
        "Content-Type": "application/json",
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
            "source_name": SOURCE_NAME,
            "source_license": SOURCE_LICENSE,
        }
        for p in pois
    ]

    endpoint = f"{supabase_url}/rest/v1/city_pois?on_conflict=external_id"
    batch_size = 100
    for i in range(0, len(rows), batch_size):
        batch = rows[i : i + batch_size]
        resp = requests.post(endpoint, headers=headers, json=batch, timeout=30)
        if resp.status_code not in (200, 201, 204):
            raise RuntimeError(f"Supabase POI yazım hatası ({resp.status_code}): {resp.text[:300]}")


def main() -> int:
    parser = argparse.ArgumentParser(description="Çanakkale Belediyesi Açık Veri POI senkronizasyonu")
    parser.add_argument(
        "--output",
        default="assets/data/canakkale_pois.json",
        help="Üretilecek yerel JSON asset dosya yolu",
    )
    parser.add_argument(
        "--push-supabase",
        action="store_true",
        help="Supabase public.city_pois tablosuna da upsert yap",
    )
    args = parser.parse_args()

    pois = fetch_all_canakkale_pois()
    if not pois:
        print("Hiç POI çekilemedi.", file=sys.stderr)
        return 1

    payload = {
        "city_id": "canakkale",
        "source_name": SOURCE_NAME,
        "source_license": SOURCE_LICENSE,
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
