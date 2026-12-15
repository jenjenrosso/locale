-- ============================================================================
-- Locale — Etkinlik Otomasyonu Tekilleştirme İndeksi
-- Migration: 002_event_sync.sql
-- ============================================================================

-- Aynı kaynak URL'sine sahip etkinliğin eşzamanlı veya tekrarlanan çalışmalarda
-- ikinci kez eklenmesini veritabanı seviyesinde engeller.
create unique index if not exists idx_posts_meta_source_url_unique
  on public.posts ((meta ->> 'source_url'))
  where meta ->> 'source_url' is not null
    and meta ->> 'source_url' <> '';
