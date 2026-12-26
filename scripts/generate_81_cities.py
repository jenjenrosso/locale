#!/usr/bin/env python3
"""
Locale — 81 İl Master Veri & SQL Migration (007_turkiye_81_cities.sql) Üretici.

Canlı resmî kaynaklardan:
  - eczaneadresi.com/api/public/v1/iller (+ ?city=...) : 81 il, plaka kodu ve resmî ilçeler
  - api.enjoyvent.com/public/v1/cities                 : Enjoyvent şehir slug eşleşmeleri
  - etkinlik.io/rss/bilgi                              : Etkinlik.io sehirIds eşleşmeleri
  - Sabit doğrulanmış Türkiye 81 il merkez koordinatları ve bbox aralıkları

Çıktılar:
  - scripts/config/cities_tr.json
  - supabase/migrations/007_turkiye_81_cities.sql
"""

from __future__ import annotations

import json
import pathlib
import re
import sys
import time
from typing import Any

import requests

# Türkiye 81 il doğrulanmış il merkezi (lat, lng) ve yaklaşık il bbox yarıçapı (derece)
PROVINCE_COORDS: dict[int, tuple[float, float, float]] = {
    1: (37.0000, 35.3213, 0.65),   # Adana
    2: (37.7648, 38.2786, 0.50),   # Adıyaman
    3: (38.7507, 30.5567, 0.70),   # Afyonkarahisar
    4: (39.7191, 43.0503, 0.65),   # Ağrı
    5: (40.6499, 35.8353, 0.45),   # Amasya
    6: (39.9334, 32.8597, 0.85),   # Ankara
    7: (36.8969, 30.7133, 0.90),   # Antalya
    8: (41.1828, 41.8183, 0.50),   # Artvin
    9: (37.8560, 27.8416, 0.60),   # Aydın
    10: (39.6484, 27.8826, 0.75),  # Balıkesir
    11: (40.1451, 29.9799, 0.40),  # Bilecik
    12: (38.8855, 40.4966, 0.50),  # Bingöl
    13: (38.4006, 42.1095, 0.55),  # Bitlis
    14: (40.7350, 31.6061, 0.55),  # Bolu
    15: (37.7203, 30.2908, 0.55),  # Burdur
    16: (40.1885, 29.0610, 0.65),  # Bursa
    17: (40.1553, 26.4142, 0.65),  # Çanakkale
    18: (40.6013, 33.6134, 0.55),  # Çankırı
    19: (40.5506, 34.9556, 0.65),  # Çorum
    20: (37.7765, 29.0864, 0.65),  # Denizli
    21: (37.9144, 40.2306, 0.70),  # Diyarbakır
    22: (41.6771, 26.5557, 0.60),  # Edirne
    23: (38.6810, 39.2264, 0.60),  # Elazığ
    24: (39.7500, 39.5000, 0.65),  # Erzincan
    25: (39.9055, 41.2658, 0.80),  # Erzurum
    26: (39.7767, 30.5206, 0.65),  # Eskişehir
    27: (37.0662, 37.3833, 0.50),  # Gaziantep
    28: (40.9128, 38.3895, 0.55),  # Giresun
    29: (40.4603, 39.4814, 0.50),  # Gümüşhane
    30: (37.5744, 43.7408, 0.55),  # Hakkari
    31: (36.2023, 36.1613, 0.55),  # Hatay
    32: (37.7648, 30.5566, 0.55),  # Isparta
    33: (36.8121, 34.6415, 0.80),  # Mersin
    34: (41.0082, 28.9784, 0.55),  # İstanbul
    35: (38.4237, 27.1428, 0.70),  # İzmir
    36: (40.6013, 43.0975, 0.60),  # Kars
    37: (41.3887, 33.7827, 0.65),  # Kastamonu
    38: (38.7312, 35.4787, 0.75),  # Kayseri
    39: (41.7333, 27.2167, 0.50),  # Kırklareli
    40: (39.1425, 34.1709, 0.50),  # Kırşehir
    41: (40.7654, 29.9408, 0.45),  # Kocaeli
    42: (37.8746, 32.4932, 1.00),  # Konya
    43: (39.4167, 29.9833, 0.65),  # Kütahya
    44: (38.3552, 38.3095, 0.65),  # Malatya
    45: (38.6191, 27.4289, 0.70),  # Manisa
    46: (37.5858, 36.9371, 0.70),  # Kahramanmaraş
    47: (37.3212, 40.7245, 0.60),  # Mardin
    48: (37.2153, 28.3636, 0.80),  # Muğla
    49: (38.7432, 41.5064, 0.55),  # Muş
    50: (38.6244, 34.7239, 0.45),  # Nevşehir
    51: (37.9667, 34.6833, 0.50),  # Niğde
    52: (40.9839, 37.8764, 0.55),  # Ordu
    53: (41.0201, 40.5234, 0.45),  # Rize
    54: (40.7569, 30.3781, 0.45),  # Sakarya
    55: (41.2867, 36.3300, 0.65),  # Samsun
    56: (37.9333, 41.9500, 0.50),  # Siirt
    57: (42.0231, 35.1531, 0.55),  # Sinop
    58: (39.7477, 37.0179, 0.90),  # Sivas
    59: (40.9833, 27.5167, 0.55),  # Tekirdağ
    60: (40.3167, 36.5500, 0.60),  # Tokat
    61: (41.0015, 39.7178, 0.50),  # Trabzon
    62: (39.1079, 39.5401, 0.50),  # Tunceli
    63: (37.1591, 38.7969, 0.75),  # Şanlıurfa
    64: (38.6823, 29.4082, 0.45),  # Uşak
    65: (38.4891, 43.4089, 0.80),  # Van
    66: (39.8181, 34.8147, 0.65),  # Yozgat
    67: (41.4564, 31.7987, 0.40),  # Zonguldak
    68: (38.3687, 34.0370, 0.55),  # Aksaray
    69: (40.2552, 40.2249, 0.40),  # Bayburt
    70: (37.1759, 33.2287, 0.55),  # Karaman
    71: (39.8468, 33.5153, 0.45),  # Kırıkkale
    72: (37.8812, 41.1351, 0.45),  # Batman
    73: (37.5164, 42.4611, 0.55),  # Şırnak
    74: (41.6344, 32.3375, 0.35),  # Bartın
    75: (41.1105, 42.7022, 0.45),  # Ardahan
    76: (39.9167, 44.0333, 0.45),  # Iğdır
    77: (40.6500, 29.2667, 0.30),  # Yalova
    78: (41.2061, 32.6204, 0.40),  # Karabük
    79: (36.7184, 37.1212, 0.30),  # Kilis
    80: (37.0742, 36.2478, 0.40),  # Osmaniye
    81: (40.8438, 31.1565, 0.35),  # Düzce
}

# Popüler şehirleri şehir seçici üstüne al (geri kalanlar alfabetik)
POPULAR_SORT_ORDER: dict[str, int] = {
    "canakkale": 1,
    "istanbul": 2,
    "ankara": 3,
    "izmir": 4,
    "bursa": 5,
    "antalya": 6,
    "eskisehir": 7,
    "adana": 8,
    "konya": 9,
    "gaziantep": 10,
    "mersin": 11,
    "kocaeli": 12,
    "balikesir": 13,
    "mugla": 14,
    "aydin": 15,
    "tekirdag": 16,
    "edirne": 17,
    "samsun": 18,
    "trabzon": 19,
    "kayseri": 20,
}


def norm_tr(s: str) -> str:
    rep = str.maketrans({
        "Ç": "c", "ç": "c", "Ğ": "g", "ğ": "g",
        "İ": "i", "I": "i", "ı": "i",
        "Ö": "o", "ö": "o", "Ş": "s", "ş": "s",
        "Ü": "u", "ü": "u",
    })
    return re.sub(r"[^a-z0-9]", "", s.translate(rep).lower())


def sql_quote(val: str) -> str:
    return "'" + val.replace("'", "''") + "'"


def main() -> int:
    session = requests.Session()
    session.headers["User-Agent"] = "LocaleCityGenerator/1.0"

    print("1/3 Eczane Adresi /iller çekiliyor...", file=sys.stderr)
    r_iller = session.get("https://eczaneadresi.com/api/public/v1/iller", timeout=20)
    r_iller.raise_for_status()
    iller = r_iller.json()["iller"]
    assert len(iller) == 81, f"81 il bekleniyordu, {len(iller)} geldi"

    print("2/3 Enjoyvent & Etkinlik.io şehir eşleşmeleri çekiliyor...", file=sys.stderr)
    r_ev = session.get("https://api.enjoyvent.com/public/v1/cities", timeout=20)
    r_ev.raise_for_status()
    ev_by_norm: dict[str, str] = {}
    for c in r_ev.json().get("cities") or []:
        if c.get("country") == "TR" and c.get("slug"):
            ev_by_norm[norm_tr(c["name"])] = c["slug"]
            ev_by_norm[norm_tr(c["slug"])] = c["slug"]

    r_eio = session.get("https://etkinlik.io/rss/bilgi", timeout=20)
    r_eio.raise_for_status()
    eio_by_norm: dict[str, int] = {}
    for m in re.finditer(
        r'name="sehir\[(\d+)\]"[^>]*>\s*<span>([^<]+)</span>',
        r_eio.text,
    ):
        cid = int(m.group(1))
        cname = m.group(2).strip()
        eio_by_norm[norm_tr(cname)] = cid
    # Bilinen takma ad eşlemeleri (Afyon -> Afyonkarahisar, İçel -> Mersin)
    if "afyon" in eio_by_norm:
        eio_by_norm["afyonkarahisar"] = eio_by_norm["afyon"]
    if "afyon" in ev_by_norm:
        ev_by_norm["afyonkarahisar"] = ev_by_norm["afyon"]

    print("3/3 81 ilin resmî ilçe listeleri çekiliyor...", file=sys.stderr)
    cities_out: list[dict[str, Any]] = []
    for idx, il in enumerate(iller, start=1):
        slug = il["slug"]
        name = il["name"]
        plaka = int(il["plaka"])

        r_dist = session.get(
            "https://eczaneadresi.com/api/public/v1/iller",
            params={"city": slug},
            timeout=20,
        )
        r_dist.raise_for_status()
        raw_districts = [d["name"].strip() for d in (r_dist.json().get("ilceler") or []) if d.get("name")]

        # Çanakkale'de mevcut Kepez filtresini koru
        if slug == "canakkale" and "Kepez" not in raw_districts:
            if "Merkez" in raw_districts:
                pos = raw_districts.index("Merkez") + 1
                raw_districts.insert(pos, "Kepez")
            else:
                raw_districts.insert(0, "Kepez")

        # Merkez varsa en başa al
        if "Merkez" in raw_districts:
            raw_districts = ["Merkez"] + [d for d in raw_districts if d != "Merkez"]

        lat, lng, delta = PROVINCE_COORDS[plaka]
        nkey = norm_tr(name)
        ev_slug = ev_by_norm.get(nkey) or ev_by_norm.get(norm_tr(slug)) or slug
        eio_id = eio_by_norm.get(nkey) or eio_by_norm.get(norm_tr(slug))
        sort_order = POPULAR_SORT_ORDER.get(slug, 100 + plaka)

        cities_out.append(
            {
                "id": slug,
                "name": name,
                "plate_code": plaka,
                "districts": raw_districts,
                "default_district": raw_districts[0] if raw_districts else "Merkez",
                "is_active": True,
                "sort_order": sort_order,
                "center_lat": round(lat, 5),
                "center_lng": round(lng, 5),
                "bbox_south": round(lat - delta, 4),
                "bbox_west": round(lng - delta * 1.25, 4),
                "bbox_north": round(lat + delta, 4),
                "bbox_east": round(lng + delta * 1.25, 4),
                "enjoyvent_slug": ev_slug,
                "etkinlikio_city_id": eio_id,
            }
        )
        if idx % 20 == 0:
            print(f"  {idx}/81 tamamlandı...", file=sys.stderr)
        time.sleep(0.05)

    cities_out.sort(key=lambda c: (c["sort_order"], c["plate_code"]))

    root = pathlib.Path(__file__).resolve().parent.parent
    cfg_path = root / "scripts" / "config" / "cities_tr.json"
    cfg_path.write_text(
        json.dumps({"cities": cities_out}, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    print(f"[OK] {cfg_path} yazıldı ({len(cities_out)} il)", file=sys.stderr)

    # SQL Migration 007 üret
    lines: list[str] = [
        "-- ============================================================================",
        "-- Locale — Türkiye Geneli 81 İl Master Verisi & Eczane Koordinat Önbelleği",
        "-- Migration: 007_turkiye_81_cities.sql",
        "-- ============================================================================",
        "",
        "-- 1. public.cities tablosuna koordinat, plaka, bbox ve ulusal kaynak alanları",
        "alter table public.cities add column if not exists plate_code int;",
        "alter table public.cities add column if not exists center_lat double precision;",
        "alter table public.cities add column if not exists center_lng double precision;",
        "alter table public.cities add column if not exists bbox_south double precision;",
        "alter table public.cities add column if not exists bbox_west double precision;",
        "alter table public.cities add column if not exists bbox_north double precision;",
        "alter table public.cities add column if not exists bbox_east double precision;",
        "alter table public.cities add column if not exists enjoyvent_slug text;",
        "alter table public.cities add column if not exists etkinlikio_city_id int;",
        "",
        "-- 2. Kalıcı Eczane Koordinat Önbelleği (81 ilde Nominatim çağrısını tek sefere indirir)",
        "create table if not exists public.pharmacy_geocode_cache (",
        "  city_id text not null references public.cities(id) on delete cascade,",
        "  norm_name text not null,",
        "  district text not null default '',",
        "  lat double precision not null check (lat between 35.5 and 42.5),",
        "  lng double precision not null check (lng between 25.4 and 45.2),",
        "  source text not null default 'nominatim',",
        "  updated_at timestamptz not null default now(),",
        "  primary key (city_id, norm_name, district)",
        ");",
        "",
        "alter table public.pharmacy_geocode_cache enable row level security;",
        "",
        'drop policy if exists "pharmacy_geocode_cache_admin_all" on public.pharmacy_geocode_cache;',
        'create policy "pharmacy_geocode_cache_admin_all" on public.pharmacy_geocode_cache',
        "  for all to authenticated",
        "  using (public.is_admin())",
        "  with check (public.is_admin());",
        "",
        "-- 3. Harita viewport sorguları için hızlandırılmış indeks",
        "create index if not exists idx_city_pois_city_cat_lat_lng",
        "  on public.city_pois (city_id, category, lat, lng);",
        "",
        "-- 4. 81 İl Master Verisi (Tamamı aktif)",
        "insert into public.cities (",
        "  id, name, plate_code, districts, is_active, sort_order,",
        "  center_lat, center_lng, bbox_south, bbox_west, bbox_north, bbox_east,",
        "  enjoyvent_slug, etkinlikio_city_id",
        ") values",
    ]

    val_rows: list[str] = []
    for c in cities_out:
        arr_sql = "array[" + ", ".join(sql_quote(d) for d in c["districts"]) + "]::text[]"
        eio_sql = str(c["etkinlikio_city_id"]) if c["etkinlikio_city_id"] is not None else "null"
        val_rows.append(
            f"  ({sql_quote(c['id'])}, {sql_quote(c['name'])}, {c['plate_code']}, {arr_sql}, true, {c['sort_order']}, "
            f"{c['center_lat']}, {c['center_lng']}, {c['bbox_south']}, {c['bbox_west']}, {c['bbox_north']}, {c['bbox_east']}, "
            f"{sql_quote(c['enjoyvent_slug'])}, {eio_sql})"
        )

    lines.append(",\n".join(val_rows))
    lines.extend([
        "on conflict (id) do update set",
        "  name = excluded.name,",
        "  plate_code = excluded.plate_code,",
        "  districts = excluded.districts,",
        "  is_active = excluded.is_active,",
        "  sort_order = excluded.sort_order,",
        "  center_lat = excluded.center_lat,",
        "  center_lng = excluded.center_lng,",
        "  bbox_south = excluded.bbox_south,",
        "  bbox_west = excluded.bbox_west,",
        "  bbox_north = excluded.bbox_north,",
        "  bbox_east = excluded.bbox_east,",
        "  enjoyvent_slug = excluded.enjoyvent_slug,",
        "  etkinlikio_city_id = excluded.etkinlikio_city_id;",
        "",
    ])

    mig_path = root / "supabase" / "migrations" / "007_turkiye_81_cities.sql"
    mig_path.write_text("\n".join(lines), encoding="utf-8")
    print(f"[OK] {mig_path} yazıldı", file=sys.stderr)
    missing_eio = [c["name"] for c in cities_out if c["etkinlikio_city_id"] is None]
    print(f"Etkinlik.io ID eşleşmeyen iller ({len(missing_eio)}): {missing_eio}", file=sys.stderr)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
