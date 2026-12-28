#!/usr/bin/env python3
"""
Locale — Otomatik Etkinlik Mekan Koordinat Çözümleyici (Venue Geocoder).

Koordinat (`lat/lng`) içermeyen etkinlik kaynakları (Biletinial, belediyeler,
üniversiteler, spor federasyonları, fuar merkezleri) için mekan adından gerçek
harita koordinatı üretir:
  - Katman 0: Kalıcı Supabase önbelleği (`public.venue_geocode_cache`)
  - Katman 1: 81 İl statik OSM POI CDN paketi (`jenjenrosso.github.io/locale/pois/{il}.json`)
  - Katman 2: Kibar Nominatim fallback (şehir merkezinden <= 100 km doğrulamalı,
              koşu başına sınırlı ve sonucu kalıcı önbelleğe yazılır)
"""

from __future__ import annotations

import datetime as dt
import math
import re
import time
from typing import TYPE_CHECKING, Any

import requests

if TYPE_CHECKING:
    from sync_events import SyncedEvent

OSM_POI_CDN_TEMPLATE = "https://jenjenrosso.github.io/locale/pois/{city_id}.json"
NOMINATIM_SEARCH_URL = "https://nominatim.openstreetmap.org/search"
USER_AGENT = "LocaleVenueGeocoder/1.0 (+https://github.com/jenjenrosso/locale)"

_TR_MAP = str.maketrans("ÇĞİÖŞÜçğıöşüI", "cgiosucgiosui")
_COORD_URL_RE = re.compile(r"q=(-?\d+\.\d+),(-?\d+\.\d+)")
_SUBVENUE_SUFFIX_RE = re.compile(
    r"\s*(?:-|\||/|,)?\s*(?:büyük|buyuk|küçük|kucuk|ana|oda|cep|konferans|tiyatro|konser|sergi|çok amaçlı|cok amacli)?\s*"
    r"(?:salon(?:u)?|sahne(?:si)?|amfi(?:si)?|stüdyo(?:su)?|studyo(?:su)?|fuar alanı|alanı)\s*$",
    re.I,
)
_NOISE_POI_CATEGORIES = frozenset({"bus_stop", "tram_stop", "atm", "pharmacy", "fuel"})
_STOP_TOKENS = frozenset({"ve", "ile", "belediyesi", "il", "merkez", "turkiye", "türkiye"})


def normalize_venue_key(raw: str | None) -> str:
    if not raw:
        return ""
    s = raw.strip().translate(_TR_MAP).lower()
    s = re.sub(r"[^a-z0-9]+", " ", s).strip()
    return s


def extract_coords_from_maps_url(url: str | None) -> tuple[float, float] | None:
    if not url:
        return None
    m = _COORD_URL_RE.search(url)
    if not m:
        return None
    try:
        lat, lng = float(m.group(1)), float(m.group(2))
        if 35.5 <= lat <= 42.5 and 25.5 <= lng <= 45.0:
            return (lat, lng)
    except ValueError:
        pass
    return None


def haversine_km(lat1: float, lng1: float, lat2: float, lng2: float) -> float:
    r = 6371.0
    p1, p2 = math.radians(lat1), math.radians(lat2)
    dp = math.radians(lat2 - lat1)
    dl = math.radians(lng2 - lng1)
    a = math.sin(dp / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ** 2
    return 2 * r * math.asin(math.sqrt(a))


def is_generic_venue(norm_venue: str, city_cfg: dict[str, Any]) -> bool:
    if len(norm_venue) < 4:
        return True
    if any(k in norm_venue for k in ("online", "cevrimici", "belirlenecek", "zoom", "youtube")):
        return True
    city_norm = normalize_venue_key(city_cfg.get("name", ""))
    generic = {city_norm, "merkez", f"merkez {city_norm}", f"{city_norm} merkez"}
    for dist in city_cfg.get("districts") or []:
        dn = normalize_venue_key(dist)
        if dn:
            generic.add(dn)
            generic.add(f"{dn} {city_norm}")
            generic.add(f"{city_norm} {dn}")
    return norm_venue in generic


def match_venue_in_osm_pois(
    norm_venue: str,
    pois: list[dict[str, Any]],
) -> tuple[float, float] | None:
    """OSM POI listesinden en yüksek eşleşen mekanın koordinatını döndürür."""
    if not norm_venue or not pois:
        return None

    stripped = normalize_venue_key(_SUBVENUE_SUFFIX_RE.sub("", norm_venue))
    candidates = [norm_venue] + ([stripped] if stripped and stripped != norm_venue and len(stripped) >= 5 else [])

    # 1) Birebir eşleşme (gürültülü kategoriler hariç, tam eşleşmede kabul)
    for cand in candidates:
        for p in pois:
            if p["norm"] == cand and p["category"] not in _NOISE_POI_CATEGORIES:
                return (p["lat"], p["lng"])

    # 2) Token örtüşmesi (>= 2 anlamlı kelime ve >= 0.72 kapsama)
    v_tokens = {t for t in norm_venue.split() if len(t) >= 3 and t not in _STOP_TOKENS}
    if len(v_tokens) < 2:
        return None

    best_score = 0.0
    best_coord: tuple[float, float] | None = None
    for p in pois:
        if p["category"] in _NOISE_POI_CATEGORIES:
            continue
        p_tokens = p["tokens"]
        if len(p_tokens) < 2:
            continue
        inter = v_tokens & p_tokens
        if len(inter) < 2:
            continue
        # Küçük kümenin en az %75'i örtüşmeli (örn. "Bartın Kültür Merkezi" ⊂ "Bartın Kültür Merkezi Küçük Salon")
        overlap = len(inter) / min(len(v_tokens), len(p_tokens))
        jaccard = len(inter) / len(v_tokens | p_tokens)
        score = 0.65 * overlap + 0.35 * jaccard
        if overlap >= 0.75 and score > best_score:
            best_score = score
            best_coord = (p["lat"], p["lng"])

    return best_coord if best_score >= 0.68 else None


class VenueGeocoder:
    def __init__(
        self,
        *,
        supabase_url: str = "",
        service_role_key: str = "",
        enable_nominatim: bool = True,
        max_nominatim_per_city: int = 8,
    ) -> None:
        self.supabase_url = supabase_url.rstrip("/")
        self.service_role_key = service_role_key
        self.enable_nominatim = enable_nominatim
        self.max_nominatim_per_city = max_nominatim_per_city

        self.http = requests.Session()
        self.http.headers.update({"User-Agent": USER_AGENT, "Accept-Language": "tr-TR,tr;q=0.9"})

        self._sb: requests.Session | None = None
        if self.supabase_url and self.service_role_key:
            self._sb = requests.Session()
            self._sb.headers.update(
                {
                    "apikey": self.service_role_key,
                    "Authorization": f"Bearer {self.service_role_key}",
                    "Content-Type": "application/json",
                }
            )

        self._cache_loaded_cities: set[str] = set()
        # city_id -> {norm_venue: (lat, lng) | None}
        self._cache: dict[str, dict[str, tuple[float, float] | None]] = {}
        self._osm_pois: dict[str, list[dict[str, Any]]] = {}
        self._pending_upserts: list[dict[str, Any]] = []
        self._last_nominatim_ts = 0.0

    def _load_city_cache(self, city_id: str) -> dict[str, tuple[float, float] | None]:
        if city_id in self._cache_loaded_cities:
            return self._cache.setdefault(city_id, {})
        self._cache_loaded_cities.add(city_id)
        city_map = self._cache.setdefault(city_id, {})
        if self._sb is None:
            return city_map
        try:
            resp = self._sb.get(
                f"{self.supabase_url}/rest/v1/venue_geocode_cache",
                params={"select": "norm_venue,lat,lng,source", "city_id": f"eq.{city_id}", "limit": 2000},
                timeout=15,
            )
            resp.raise_for_status()
            for r in resp.json():
                nv = r.get("norm_venue")
                if not nv:
                    continue
                if r.get("lat") is not None and r.get("lng") is not None:
                    city_map[nv] = (float(r["lat"]), float(r["lng"]))
                else:
                    city_map[nv] = None
        except Exception:
            pass
        return city_map

    def _load_osm_pois(self, city_id: str) -> list[dict[str, Any]]:
        if city_id in self._osm_pois:
            return self._osm_pois[city_id]
        indexed: list[dict[str, Any]] = []
        try:
            url = OSM_POI_CDN_TEMPLATE.format(city_id=city_id)
            resp = self.http.get(url, timeout=(5, 12))
            if resp.status_code == 200:
                data = resp.json()
                raw_items = data.get("items") if isinstance(data, dict) else (data if isinstance(data, list) else [])
                for it in raw_items or []:
                    if not isinstance(it, dict):
                        continue
                    name = it.get("name")
                    lat, lng = it.get("lat"), it.get("lng")
                    if not name or lat is None or lng is None:
                        continue
                    nv = normalize_venue_key(str(name))
                    if len(nv) < 4:
                        continue
                    tokens = {t for t in nv.split() if len(t) >= 3 and t not in _STOP_TOKENS}
                    indexed.append(
                        {
                            "norm": nv,
                            "tokens": tokens,
                            "category": str(it.get("category") or "").lower(),
                            "lat": float(lat),
                            "lng": float(lng),
                        }
                    )
        except Exception:
            pass
        self._osm_pois[city_id] = indexed
        return indexed

    def _query_nominatim(self, raw_venue: str, city_cfg: dict[str, Any]) -> tuple[float, float] | None:
        wait = 1.1 - (time.monotonic() - self._last_nominatim_ts)
        if wait > 0:
            time.sleep(wait)
        self._last_nominatim_ts = time.monotonic()

        city_name = city_cfg.get("name", "")
        c_lat = city_cfg.get("center_lat")
        c_lng = city_cfg.get("center_lng")
        try:
            resp = self.http.get(
                NOMINATIM_SEARCH_URL,
                params={
                    "q": f"{raw_venue}, {city_name}, Türkiye",
                    "format": "json",
                    "limit": 3,
                    "countrycodes": "tr",
                },
                timeout=(5, 10),
            )
            if resp.status_code != 200:
                return None
            for cand in resp.json() or []:
                lat = float(cand["lat"])
                lng = float(cand["lon"])
                if not (35.5 <= lat <= 42.5 and 25.5 <= lng <= 45.0):
                    continue
                if c_lat is not None and c_lng is not None:
                    if haversine_km(float(c_lat), float(c_lng), lat, lng) > 100.0:
                        continue
                return (lat, lng)
        except Exception:
            return None
        return None

    def _queue_cache_write(
        self,
        city_id: str,
        norm_venue: str,
        raw_venue: str,
        coords: tuple[float, float] | None,
        source: str,
    ) -> None:
        self._pending_upserts.append(
            {
                "city_id": city_id,
                "norm_venue": norm_venue,
                "raw_venue": raw_venue[:200],
                "lat": coords[0] if coords else None,
                "lng": coords[1] if coords else None,
                "source": source if coords else "not_found",
                "updated_at": dt.datetime.now(dt.timezone.utc).isoformat(),
            }
        )

    def flush_cache(self) -> int:
        if not self._pending_upserts or self._sb is None:
            self._pending_upserts.clear()
            return 0
        # Deduplicate by (city_id, norm_venue) before upsert
        dedup: dict[tuple[str, str], dict[str, Any]] = {}
        for row in self._pending_upserts:
            dedup[(row["city_id"], row["norm_venue"])] = row
        rows = list(dedup.values())
        self._pending_upserts.clear()
        written = 0
        for i in range(0, len(rows), 100):
            batch = rows[i : i + 100]
            try:
                resp = self._sb.post(
                    f"{self.supabase_url}/rest/v1/venue_geocode_cache",
                    headers={"Prefer": "resolution=merge-duplicates,return=minimal"},
                    json=batch,
                    timeout=20,
                )
                resp.raise_for_status()
                written += len(batch)
            except Exception:
                pass
        return written

    def resolve(
        self,
        city_id: str,
        raw_venue: str,
        city_cfg: dict[str, Any],
        *,
        allow_nominatim: bool = True,
    ) -> tuple[float, float] | None:
        norm = normalize_venue_key(raw_venue)
        if is_generic_venue(norm, city_cfg):
            return None

        city_cache = self._load_city_cache(city_id)
        if norm in city_cache:
            return city_cache[norm]

        # Alt-salon eki kırpılmış versiyonu önbellekte var mı?
        stripped = normalize_venue_key(_SUBVENUE_SUFFIX_RE.sub("", norm))
        if stripped and stripped != norm and stripped in city_cache and city_cache[stripped] is not None:
            return city_cache[stripped]

        # Katman 1: 81 İl OSM POI CDN paketi
        pois = self._load_osm_pois(city_id)
        osm_hit = match_venue_in_osm_pois(norm, pois)
        if osm_hit is not None:
            city_cache[norm] = osm_hit
            self._queue_cache_write(city_id, norm, raw_venue, osm_hit, "osm_poi")
            return osm_hit

        # Katman 2: Kibar Nominatim fallback
        if allow_nominatim and self.enable_nominatim:
            nom_hit = self._query_nominatim(raw_venue, city_cfg)
            city_cache[norm] = nom_hit
            self._queue_cache_write(city_id, norm, raw_venue, nom_hit, "nominatim")
            return nom_hit

        return None

    def enrich_events(
        self,
        events: list[SyncedEvent],
        city_id: str,
        city_cfg: dict[str, Any],
    ) -> int:
        """
        Koordinatı eksik etkinliklere mekan adından otomatik `lat/lng` ve
        kesin koordinatlı `location_maps_url` ekler. Dönüş: zenginleştirilen adet.
        """
        enriched = 0
        nominatim_used = 0
        for ev in events:
            # Zaten kesin koordinatı varsa dokunma (ama lat/lng alanlarını doldur)
            existing = extract_coords_from_maps_url(ev.location_maps_url)
            if existing is not None:
                ev.lat, ev.lng = existing
                continue
            if not ev.location_name:
                continue

            norm = normalize_venue_key(ev.location_name)
            city_cache = self._load_city_cache(city_id)
            already_cached = norm in city_cache
            can_nom = self.enable_nominatim and (nominatim_used < self.max_nominatim_per_city)
            coords = self.resolve(
                city_id,
                ev.location_name,
                city_cfg,
                allow_nominatim=can_nom,
            )
            if not already_cached and can_nom and norm in city_cache and city_cache[norm] is not None:
                # Nominatim kullanıldıysa sayacı ilerlet (OSM hit'te artmaması için son yazılan kaynağa bak)
                if self._pending_upserts and self._pending_upserts[-1].get("source") == "nominatim":
                    nominatim_used += 1
            elif not already_cached and can_nom and norm in city_cache and city_cache[norm] is None:
                nominatim_used += 1

            if coords is not None:
                ev.lat, ev.lng = coords
                ev.location_maps_url = f"https://maps.google.com/?q={coords[0]:.6f},{coords[1]:.6f}"
                enriched += 1

        self.flush_cache()
        return enriched
