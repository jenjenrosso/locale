-- ============================================================================
-- Locale — Veri Kaynağı Sağlık & Anomali İzleme Tablosu
-- Migration: 009_sync_source_health.sql
-- ============================================================================
-- Normalde veri üreten etkinlik kaynaklarında sayfa/API yapısı değişikliği,
-- ani hacim çöküşü veya üst üste 2+ gün veri gelmemesi durumlarını izlemek
-- için günlük çalışma durumunu tutar. Yalnızca service_role erişir.

CREATE TABLE IF NOT EXISTS public.sync_source_health (
  source_key TEXT PRIMARY KEY,
  source_group TEXT NOT NULL,
  display_name TEXT NOT NULL,
  city_id TEXT,
  source_url TEXT,
  last_run_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  last_run_date DATE NOT NULL,
  last_count INTEGER NOT NULL DEFAULT 0,
  last_error TEXT,
  last_nonzero_at TIMESTAMPTZ,
  last_nonzero_count INTEGER NOT NULL DEFAULT 0,
  rolling_avg DOUBLE PRECISION NOT NULL DEFAULT 0,
  consecutive_zero_days INTEGER NOT NULL DEFAULT 0,
  consecutive_error_days INTEGER NOT NULL DEFAULT 0,
  status TEXT NOT NULL DEFAULT 'never_active'
    CHECK (status IN ('healthy', 'never_active', 'warning_drop', 'broken', 'recovered')),
  alert_reason TEXT,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_sync_source_health_status
  ON public.sync_source_health (status);

CREATE INDEX IF NOT EXISTS idx_sync_source_health_group
  ON public.sync_source_health (source_group);

ALTER TABLE public.sync_source_health ENABLE ROW LEVEL SECURITY;

COMMENT ON TABLE public.sync_source_health IS
  'Tracks daily per-source event fetch health for breakage & 2-day outage alerting (service_role only).';
