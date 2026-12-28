-- ============================================================================
-- Locale — Etkinlik Mekan Koordinat Önbelleği (Geocoding Cache)
-- Migration: 010_venue_geocode_cache.sql
-- ============================================================================
-- Koordinat içermeyen etkinlik kaynaklarının (Biletinial, belediyeler,
-- üniversiteler, federasyonlar, fuarlar) mekan adlarını OSM POI paketleri ve
-- Nominatim ile bir kez çözüp kalıcı olarak saklar. Yalnızca service_role erişir.

CREATE TABLE IF NOT EXISTS public.venue_geocode_cache (
  city_id TEXT NOT NULL,
  norm_venue TEXT NOT NULL,
  raw_venue TEXT NOT NULL,
  lat DOUBLE PRECISION,
  lng DOUBLE PRECISION,
  source TEXT NOT NULL DEFAULT 'osm_poi'
    CHECK (source IN ('existing_event', 'osm_poi', 'nominatim', 'not_found')),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (city_id, norm_venue)
);

CREATE INDEX IF NOT EXISTS idx_venue_geocode_cache_city
  ON public.venue_geocode_cache (city_id);

ALTER TABLE public.venue_geocode_cache ENABLE ROW LEVEL SECURITY;

COMMENT ON TABLE public.venue_geocode_cache IS
  'Persistent per-city venue name -> lat/lng cache for automatic event map pinning (service_role only).';
