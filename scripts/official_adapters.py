#!/usr/bin/env python3
"""
Locale — Türkiye Geneli Resmî Kurum (Büyükşehir, İl/İlçe Belediyesi, 81 İl GSB ve 81 İl TSF)
Modüler Etkinlik Adaptörleri.

Tek konfigürasyondan (`scripts/config/official_sources_tr.json`) beslenir:
  - official_api : Yapısal JSON / ICS / Next.js / WordPress REST kaynakları (Dalga 1)
  - official_ssr : Ortak SSR etkinlik takvimi kart ayrıştırıcısı (Dalga 2)
  - official_gsb : 81 il ortak Gençlik ve Spor İl Müdürlüğü `/duyurular` adaptörü (Dalga 3)
  - official_tsf : 81 il Türkiye Satranç Federasyonu (TSF) RSS/SSR + ulusal takvim adaptörü (Dalga 4)
"""

from __future__ import annotations

import datetime as dt
import email.utils
import html
import json
import pathlib
import re
import threading
import urllib.parse
import xml.etree.ElementTree as ET
from typing import TYPE_CHECKING, Any

import requests
from bs4 import BeautifulSoup, Tag

if TYPE_CHECKING:
    from sync_events import SyncedEvent

TR_TZ = dt.timezone(dt.timedelta(hours=3))
UTC_TZ = dt.timezone.utc

# Uzun ve kısaltılmış Türkçe ay adları (ASCII ve Türkçe karakterli)
TR_MONTHS_EXTENDED: dict[str, int] = {
    "ocak": 1,
    "oca": 1,
    "şubat": 2,
    "subat": 2,
    "şub": 2,
    "sub": 2,
    "mart": 3,
    "mar": 3,
    "nisan": 4,
    "nis": 4,
    "mayıs": 5,
    "mayis": 5,
    "may": 5,
    "haziran": 6,
    "haz": 6,
    "temmuz": 7,
    "tem": 7,
    "ağustos": 8,
    "agustos": 8,
    "ağu": 8,
    "agu": 8,
    "eylül": 9,
    "eylul": 9,
    "eyl": 9,
    "ekim": 10,
    "eki": 10,
    "kasım": 11,
    "kasim": 11,
    "kas": 11,
    "aralık": 12,
    "aralik": 12,
    "ara": 12,
}

# Uzun adlar önce eşleşsin diye uzunluğa göre sıralı regex kalıbı
_MONTH_PATTERN = "|".join(sorted(TR_MONTHS_EXTENDED.keys(), key=len, reverse=True))
_MONTH_SUFFIX = r"(?:['’][a-zçğıöşü]{1,5})?(?![a-zçğıöşü])"

# Geçmiş zamanlı haber / etkinlik özeti veya idari duyuru filtreleri
PAST_TENSE_PATTERNS = (
    "gerçekleştirildi",
    "gerceklestirildi",
    "gerçekleşti",
    "gerceklesti",
    "tamamlandı",
    "tamamlandi",
    "sona erdi",
    "düzenlendi",
    "duzenlendi",
    "buluştu",
    "bulustu",
    "damga vurdu",
    "büyük ilgi gördü",
    "buyuk ilgi gordu",
    "coşkuyla kutlandı",
    "coskuyla kutlandi",
    "renkli görüntülere sahne oldu",
    "ödüllerini aldı",
    "odullerini aldi",
    "madalya kazandı",
    "madalya kazandi",
    "dereceye girdi",
    "şampiyon oldu",
    "sampiyon oldu",
    "başarıyla sonuçlandı",
    "basariyla sonuclandi",
    "ağırladı",
    "agirladi",
    "ziyaret etti",
    "dolu bir gece",
    "geçmiş etkinlik",
    "gecmis etkinlik",
)

NON_EVENT_ADMIN_PATTERNS = (
    "ihale",
    "meclis toplantı",
    "meclis toplanti",
    "meclis gündem",
    "meclis gundem",
    "meclis karar",
    "encümen",
    "encumen",
    "askı ilanı",
    "aski ilani",
    "imar planı",
    "imar plani",
    "su kesintisi",
    "elektrik kesintisi",
    "vefat",
    "taziye",
    "başsağlığı",
    "bassagligi",
    "sınav sonucu",
    "sinav sonucu",
    "sınav sonuç",
    "sinav sonuc",
    "mülakat",
    "mulakat",
    "personel alım",
    "personel alim",
    "memur alım",
    "memur alim",
    "işçi alım",
    "isci alim",
    "kura sonucu",
    "atama duyuru",
    "görevlendirme",
    "gorevlendirme",
    "yurt başvuru",
    "yurt basvuru",
    "burs başvuru",
    "burs basvuru",
    "kredi başvuru",
    "kredi basvuru",
    "nöbetçi eczane",
    "nobetci eczane",
    "ücret tarifesi",
    "ucret tarifesi",
    "rayiç bedel",
    "rayic bedel",
    "haftalık spor bülteni",
    "haftalik spor bulteni",
    "haftalık bülten",
    "haftalik bulten",
)

CULTURE_EVENT_KEYWORDS = (
    "etkinlik",
    "konser",
    "tiyatro",
    "sergi",
    "festival",
    "atölye",
    "atolye",
    "söyleşi",
    "soylesi",
    "gösteri",
    "gosteri",
    "dinleti",
    "resital",
    "şenlik",
    "senlik",
    "panayır",
    "panayir",
    "panel",
    "konferans",
    "sempozyum",
    "seminer",
    "sinema",
    "film gösterim",
    "bando",
    "mehteran",
    "opera",
    "bale",
    "stand-up",
    "standup",
    "müzikal",
    "muzikal",
    "turnuva",
    "maraton",
    "koşu",
    "kosu",
    "yürüyüş",
    "yuruyus",
    "bisiklet",
    "pilates",
    "yoga",
    "kamp",
    "fuar",
    "rota",
    "gezi",
)

SPORTS_EVENT_KEYWORDS = (
    "turnuva",
    "şampiyona",
    "sampiyona",
    "yarış",
    "yaris",
    "maraton",
    "koşu",
    "kosu",
    "yürüyüş",
    "yuruyus",
    "bisiklet",
    "müsabaka",
    "musabaka",
    "etkinlik",
    "festival",
    "şenlik",
    "senlik",
    "kamp",
    "spor okulu",
    "yaz spor",
    "kış spor",
    "yüzme",
    "yuzme",
    "atletizm",
    "basketbol",
    "voleybol",
    "futbol",
    "tenis",
    "satranç",
    "satranc",
    "okçuluk",
    "okculuk",
    "güreş",
    "gures",
    "pilates",
    "yoga",
    "doğa yürüyüş",
    "doga yuruyus",
)

FREE_HINTS = (
    "ücretsiz",
    "ucretsiz",
    "halka açık",
    "halka acik",
    "katılım ücretsiz",
    "katilim ucretsiz",
    "giriş ücretsiz",
    "giris ucretsiz",
    "ücretsizdir",
    "ucretsizdir",
    "bedelsiz",
)

PAID_HINTS = (
    "ücretli",
    "ucretli",
    "biletix",
    "bubilet",
    "biletinial",
    "passo",
    "mobilet",
    "passo.com",
    "tl'den",
    "₺",
)

API_ADAPTERS = {
    "izmir_openapi",
    "izmir_acikveri",
    "ics_calendar",
    "ics_monthly",
    "konya_nextjs",
    "samsun_api",
    "hatay_api",
    "sanliurfa_api",
    "wp_json",
    "besiktas_api",
    "kultur_istanbul_ajax",
    "akm_api",
    "ibb_strapi",
    "operabale_api",
    "balcova_api",
    "selcuk_api",
    "tribe_events_api",
    "gebze_json",
    "kocaeli_muze_api",
    "denizli_api",
    "mezitli_api",
    "balikesir_api",
    "serdivan_strapi",
    "ilkadim_api",
    "baun_api",
    "agri_etas",
}

SSR_ADAPTERS = {"ssr_calendar"}


# ---------------------------------------------------------------------------
# Ortak Yardımcılar (Tarih Aralığı, Fiyat, Filtre, Pencere)
# ---------------------------------------------------------------------------

def _clean(text: str | None) -> str:
    return re.sub(r"\s+", " ", html.unescape(text or "")).strip()


def _tr_lower(text: str | None) -> str:
    if not text:
        return ""
    return text.replace("İ", "i").replace("I", "ı").lower()


def is_past_tense_or_non_event(title: str, body: str = "") -> bool:
    t_low = _tr_lower(title)
    combined = f"{t_low} {_tr_lower(body[:300])}"
    if any(p in t_low for p in PAST_TENSE_PATTERNS):
        return True
    if any(p in combined for p in NON_EVENT_ADMIN_PATTERNS):
        return True
    return False


def has_keyword(text: str, keywords: tuple[str, ...]) -> bool:
    low = _tr_lower(text)
    return any(kw in low for kw in keywords)


def detect_price_info(
    text: str,
    *,
    is_free_flag: bool | None = None,
    price_value: Any = None,
    ticket_url: str | None = None,
    default_municipal_free: bool = False,
) -> tuple[str, str]:
    """
    Ücretsiz/ücretli tespiti yapar.
    Öncelik: açık bool flag -> sayısal fiyat -> metin ipucu -> bilet linki -> varsayılan.
    """
    if is_free_flag is True:
        return "free", "Ücretsiz"
    if is_free_flag is False:
        return "paid", "Bilet bilgisi kaynak sitede"

    if price_value is not None and str(price_value).strip() != "":
        raw_p = str(price_value).strip()
        low_p = _tr_lower(raw_p)
        if any(h in low_p for h in FREE_HINTS) or raw_p in ("0", "0.0", "0.00"):
            return "free", "Ücretsiz"
        num_m = re.search(r"(\d+(?:[.,]\d+)?)", raw_p)
        if num_m:
            try:
                val = float(num_m.group(1).replace(",", "."))
                if val == 0:
                    return "free", "Ücretsiz"
                formatted = f"{int(round(val)):,}".replace(",", ".")
                return "paid", f"{formatted} TL'den başlayan"
            except ValueError:
                pass

    low_txt = _tr_lower(text)
    has_free = any(h in low_txt for h in FREE_HINTS)
    has_paid = any(h in low_txt for h in PAID_HINTS) or bool(
        re.search(r"\b\d{2,5}\s*(?:tl|₺)\b", low_txt)
    )
    if has_free and not has_paid:
        return "free", "Ücretsiz"
    if has_paid:
        return "paid", "Bilet bilgisi kaynak sitede"

    if ticket_url and any(
        dom in ticket_url.lower()
        for dom in ("biletix", "bubilet", "biletinial", "passo", "mobilet", "bilet")
    ):
        return "paid", "Bilet bilgisi kaynak sitede"

    if default_municipal_free:
        return "free", "Ücretsiz / Detay kaynak sitede"

    return "paid", "Bilet bilgisi kaynak sitede"


def is_event_active_in_window(
    event_start_utc: dt.datetime,
    expires_utc: dt.datetime | None = None,
    now_utc: dt.datetime | None = None,
) -> bool:
    """
    90 günlük başlangıç sınırı + devam eden uzun süreli sergiler için esnek pencere.
    Supabase constraint'leri:
      - event_start_at <= now() + 90 days
      - expires_at > now() (starts_at)
      - expires_at >= event_start_at
    """
    now = now_utc or dt.datetime.now(UTC_TZ)
    max_start = now + dt.timedelta(days=89)
    if event_start_utc > max_start:
        return False
    if expires_utc is not None:
        if expires_utc > now and expires_utc >= event_start_utc:
            return event_start_utc >= now - dt.timedelta(days=365)
        return False
    return now < event_start_utc


def _safe_tr_dt(year: int, month: int, day: int, hour: int, minute: int) -> dt.datetime | None:
    try:
        return dt.datetime(year, month, day, hour, minute, tzinfo=TR_TZ)
    except ValueError:
        return None


def _resolve_yearless_date(
    month: int,
    day: int,
    hour: int,
    minute: int,
    now_tr: dt.datetime,
    default_year: int | None,
) -> dt.datetime | None:
    base_year = default_year or now_tr.year
    cand = _safe_tr_dt(base_year, month, day, hour, minute)
    if cand is None:
        return None
    # Yıl belirtilmemişse ve tarih >35 gün geçmişteyse gelecek yıla sar (örn. Aralıkta "16 Oca").
    if default_year is None and cand < now_tr - dt.timedelta(days=35):
        rolled = _safe_tr_dt(base_year + 1, month, day, hour, minute)
        if rolled is not None:
            return rolled
    return cand


def parse_turkish_date_range(
    text: str,
    *,
    default_year: int | None = None,
    now_utc: dt.datetime | None = None,
) -> tuple[dt.datetime, dt.datetime | None] | None:
    """
    Türkçe tekil tarih, saat aralığı veya çok günlü tarih aralığını (sergi/festival)
    UTC `(start_utc, end_utc_or_none)` olarak ayrıştırır.

    Örnekler:
      - "2 Nisan - 31 Aralık 2026"
      - "29 Ara - 07 Şub"
      - "18-20 Aralık 2026"
      - "24 Aralık 2026 - 01 Ocak 2027"
      - "18.12.2026 - 25.12.2026"
      - "27 Aralık 2026 13:00 - 14:30"
      - "29 Aralık’tan itibaren"
      - "16 Oca 09:00"
    """
    if not text:
        return None

    now = now_utc or dt.datetime.now(UTC_TZ)
    now_tr = now.astimezone(TR_TZ)
    low = _tr_lower(text)

    # Saat aralığı: "13:00 - 14:30" veya tek saat "Saat: 19:30" / "09:00"
    start_hour, start_min = 10, 0
    end_hour, end_min = None, None
    time_range_m = re.search(
        r"\b([01]?\d|2[0-3])[:.]([0-5]\d)\s*[-–—]\s*([01]?\d|2[0-3])[:.]([0-5]\d)\b",
        low,
    )
    if time_range_m:
        start_hour, start_min = int(time_range_m.group(1)), int(time_range_m.group(2))
        end_hour, end_min = int(time_range_m.group(3)), int(time_range_m.group(4))
    else:
        time_m = re.search(r"\b([01]?\d|2[0-3])[:.]([0-5]\d)\b", low)
        if time_m:
            start_hour, start_min = int(time_m.group(1)), int(time_m.group(2))
        else:
            start_hour, start_min = 19, 0

    # 1) İki farklı ay / tam aralık: "2 Nisan [2026] - 31 Aralık [2026]" veya "29 Ara - 07 Şub"
    m_full_range = re.search(
        rf"\b(\d{{1,2}})\s*({_MONTH_PATTERN}){_MONTH_SUFFIX}(?:\s+(\d{{4}}))?"
        rf"\s*[-–—]\s*"
        rf"(\d{{1,2}})\s*({_MONTH_PATTERN}){_MONTH_SUFFIX}(?:\s+(\d{{4}}))?",
        low,
    )
    if m_full_range:
        d1, mo1_s, y1_s, d2, mo2_s, y2_s = m_full_range.groups()
        mo1 = TR_MONTHS_EXTENDED[mo1_s]
        mo2 = TR_MONTHS_EXTENDED[mo2_s]
        y1 = int(y1_s) if y1_s else None
        y2 = int(y2_s) if y2_s else None
        if y1 is None and y2 is not None:
            y1 = y2 - 1 if mo1 > mo2 else y2
        elif y1 is not None and y2 is None:
            y2 = y1 + 1 if mo2 < mo1 else y1

        if y1 is not None and y2 is not None:
            s_dt = _safe_tr_dt(y1, mo1, int(d1), start_hour, start_min)
            e_dt = _safe_tr_dt(y2, mo2, int(d2), 23, 59)
        else:
            s_dt = _resolve_yearless_date(mo1, int(d1), start_hour, start_min, now_tr, default_year)
            if s_dt is None:
                return None
            e_year = s_dt.year + (1 if mo2 < mo1 else 0)
            e_dt = _safe_tr_dt(e_year, mo2, int(d2), 23, 59)
        if s_dt and e_dt and e_dt >= s_dt:
            return s_dt.astimezone(UTC_TZ), e_dt.astimezone(UTC_TZ)

    # 2) Aynı ay içinde gün aralığı: "18-20 Aralık 2026", "18 - 20 Ara" veya "2/3 Ocak 2027"
    m_same_mo = re.search(
        rf"\b(\d{{1,2}})\s*[-–—/]\s*(\d{{1,2}})\s*({_MONTH_PATTERN}){_MONTH_SUFFIX}(?:\s+(\d{{4}}))?",
        low,
    )
    if m_same_mo:
        d1, d2, mo_s, y_s = m_same_mo.groups()
        mo = TR_MONTHS_EXTENDED[mo_s]
        if int(d1) <= 31 and int(d2) <= 31 and int(d2) >= int(d1):
            if y_s:
                s_dt = _safe_tr_dt(int(y_s), mo, int(d1), start_hour, start_min)
                e_dt = _safe_tr_dt(int(y_s), mo, int(d2), 23, 59)
            else:
                s_dt = _resolve_yearless_date(mo, int(d1), start_hour, start_min, now_tr, default_year)
                e_dt = _safe_tr_dt(s_dt.year, mo, int(d2), 23, 59) if s_dt else None
            if s_dt and e_dt and e_dt >= s_dt:
                return s_dt.astimezone(UTC_TZ), e_dt.astimezone(UTC_TZ)

    # 3) Sayısal tarih aralığı: "18.12.2026 - 25.12.2026"
    m_num_range = re.search(
        r"\b(\d{1,2})[./](\d{1,2})[./](\d{4})\s*[-–—]\s*(\d{1,2})[./](\d{1,2})[./](\d{4})\b",
        low,
    )
    if m_num_range:
        d1, mo1, y1, d2, mo2, y2 = (int(x) for x in m_num_range.groups())
        s_dt = _safe_tr_dt(y1, mo1, d1, start_hour, start_min)
        e_dt = _safe_tr_dt(y2, mo2, d2, 23, 59)
        if s_dt and e_dt and e_dt >= s_dt:
            return s_dt.astimezone(UTC_TZ), e_dt.astimezone(UTC_TZ)

    # 4) Tekil yazılı Türkçe tarih: "27 Aralık 2026", "29 Aralık’tan", "16 Oca"
    m_single = re.search(
        rf"\b(\d{{1,2}})\s*({_MONTH_PATTERN}){_MONTH_SUFFIX}(?:\s+(\d{{4}}))?",
        low,
    )
    if m_single:
        d_s, mo_s, y_s = m_single.groups()
        mo = TR_MONTHS_EXTENDED[mo_s]
        if y_s:
            s_dt = _safe_tr_dt(int(y_s), mo, int(d_s), start_hour, start_min)
        else:
            s_dt = _resolve_yearless_date(mo, int(d_s), start_hour, start_min, now_tr, default_year)
        if s_dt:
            e_dt = (
                _safe_tr_dt(s_dt.year, s_dt.month, s_dt.day, end_hour, end_min)
                if end_hour is not None and end_min is not None
                else None
            )
            if e_dt and e_dt < s_dt:
                e_dt = None
            return s_dt.astimezone(UTC_TZ), (e_dt.astimezone(UTC_TZ) if e_dt else None)

    # 5) Tekil sayısal tarih: "27.12.2026", "27/12/2026", "27-12-2026" veya "2026-12-27"
    m_num = re.search(r"\b(\d{1,2})[./-](\d{1,2})[./-](\d{4})\b", low)
    if m_num:
        d, mo, y = int(m_num.group(1)), int(m_num.group(2)), int(m_num.group(3))
        s_dt = _safe_tr_dt(y, mo, d, start_hour, start_min)
        if s_dt:
            e_dt = (
                _safe_tr_dt(y, mo, d, end_hour, end_min)
                if end_hour is not None and end_min is not None
                else None
            )
            return s_dt.astimezone(UTC_TZ), (e_dt.astimezone(UTC_TZ) if e_dt and e_dt >= s_dt else None)

    m_iso = re.search(r"\b(20\d{2})-(\d{2})-(\d{2})\b", low)
    if m_iso:
        y, mo, d = int(m_iso.group(1)), int(m_iso.group(2)), int(m_iso.group(3))
        s_dt = _safe_tr_dt(y, mo, d, start_hour, start_min)
        if s_dt:
            return s_dt.astimezone(UTC_TZ), None

    return None


def _parse_iso_dt(raw: str | None) -> dt.datetime | None:
    if not raw or not isinstance(raw, str):
        return None
    val = raw.strip().replace("Z", "+00:00")
    # "2026-12-27 16:00" formatı da desteklenir
    try:
        parsed = dt.datetime.fromisoformat(val)
    except ValueError:
        return None
    if parsed.tzinfo is None:
        parsed = parsed.replace(tzinfo=TR_TZ)
    return parsed.astimezone(UTC_TZ)


def _format_end_date_note(start_utc: dt.datetime, end_utc: dt.datetime | None) -> str:
    if end_utc is None or (end_utc - start_utc) < dt.timedelta(hours=24):
        return ""
    tr_end = end_utc.astimezone(TR_TZ)
    months_tr = (
        "",
        "Ocak",
        "Şubat",
        "Mart",
        "Nisan",
        "Mayıs",
        "Haziran",
        "Temmuz",
        "Ağustos",
        "Eylül",
        "Ekim",
        "Kasım",
        "Aralık",
    )
    return f"Bitiş Tarihi: {tr_end.day} {months_tr[tr_end.month]} {tr_end.year}. "


def _build_event(
    *,
    source: str,
    business_key: str,
    city_id: str,
    city_cfg: dict[str, Any],
    institution: str,
    title: str,
    body: str,
    start_utc: dt.datetime,
    end_utc: dt.datetime | None,
    source_url: str,
    location_name: str,
    district_hint: str | None = None,
    price_type: str = "free",
    price_text: str = "Ücretsiz / Detay kaynak sitede",
    image_url: str | None = None,
    ticket_url: str | None = None,
    now_utc: dt.datetime | None = None,
) -> SyncedEvent | None:
    import sync_events as se

    clamped_title = se.clamp_title(title)
    if len(clamped_title) < 3:
        return None

    now = now_utc or dt.datetime.now(UTC_TZ)
    expires_utc = end_utc if (end_utc and end_utc >= start_utc) else (start_utc + dt.timedelta(hours=6))
    if not is_event_active_in_window(start_utc, expires_utc, now_utc=now):
        return None

    district = se.resolve_district(
        city_cfg,
        district_hint,
        location_name,
        clamped_title,
    )
    clean_loc = _clean(location_name) or f"{district}, {city_cfg['name']}"
    end_note = _format_end_date_note(start_utc, end_utc)
    desc_body = f"{end_note}{_clean(body)}" if _clean(body) else f"{end_note}{clamped_title} — {clean_loc}."
    description = se.build_attributed_description(desc_body, institution, source_url)

    return se.SyncedEvent(
        source=source,
        business_key=business_key,
        city_id=city_id,
        district=district,
        title=clamped_title,
        description=description,
        event_start_at=start_utc,
        expires_at=expires_utc,
        source_url=source_url,
        source_label=institution,
        price_type=price_type,
        price_text=price_text,
        location_name=clean_loc,
        location_maps_url=se.build_maps_url(clean_loc, city_cfg["name"]),
        image_url=se.sanitize_image_url(image_url),
        ticket_url=ticket_url,
    )


def _http_get_soft(
    session: requests.Session,
    url: str,
    *,
    params: dict[str, Any] | None = None,
    headers: dict[str, str] | None = None,
    timeout: float | tuple[float, float] = (5, 10),
    retries: int = 2,
    verify: bool = True,
) -> requests.Response:
    last_exc: Exception | None = None
    for attempt in range(1, retries + 1):
        try:
            resp = session.get(url, params=params, headers=headers, timeout=timeout, verify=verify)
            resp.raise_for_status()
            return resp
        except Exception as exc:
            last_exc = exc
            if attempt < retries:
                continue
    assert last_exc is not None
    raise last_exc


# ---------------------------------------------------------------------------
# DALGA 1 — Yapısal API / ICS / Next.js / WordPress REST Adaptörleri
# ---------------------------------------------------------------------------

def parse_izmir_openapi(
    items: list[dict[str, Any]],
    source_cfg: dict[str, Any],
    city_cfg: dict[str, Any],
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    results: list[SyncedEvent] = []
    inst = source_cfg["institution"]
    site_url = source_cfg.get("site_url", "https://kultursanat.izmir.bel.tr/").rstrip("/")

    for it in items:
        if not isinstance(it, dict):
            continue
        title = _clean(it.get("Adi"))
        if not title or is_past_tense_or_non_event(title):
            continue
        start_dt = _parse_iso_dt(it.get("EtkinlikBaslamaTarihi"))
        end_dt = _parse_iso_dt(it.get("EtkinlikBitisTarihi"))
        if start_dt is None and end_dt is not None:
            start_dt = end_dt - dt.timedelta(hours=4)
        if start_dt is None:
            continue

        slug = _clean(it.get("EtkinlikUrl"))
        ev_url = f"{site_url}/Etkinlikler/{slug}" if slug else f"{site_url}/#izmir-{it.get('Id')}"
        ticket_raw = _clean(it.get("BiletSatisLinki"))
        ticket_url = ticket_raw if ticket_raw.startswith(("http://", "https://")) else None
        p_type, p_text = detect_price_info(
            _clean(it.get("KisaAciklama")),
            is_free_flag=it.get("UcretsizMi") if isinstance(it.get("UcretsizMi"), bool) else None,
            ticket_url=ticket_url,
            default_municipal_free=True,
        )
        tur = _clean(it.get("Tur"))
        body = f"{f'Kategori: {tur}. ' if tur else ''}{_clean(it.get('KisaAciklama'))}"
        ev = _build_event(
            source="official_api",
            business_key="official_culture",
            city_id=source_cfg["city_id"],
            city_cfg=city_cfg,
            institution=inst,
            title=title,
            body=body,
            start_utc=start_dt,
            end_utc=end_dt,
            source_url=ev_url,
            location_name=_clean(it.get("EtkinlikMerkezi")) or city_cfg["name"],
            price_type=p_type,
            price_text=p_text,
            image_url=it.get("Resim") or it.get("KucukAfis"),
            ticket_url=ticket_url,
            now_utc=now_utc,
        )
        if ev:
            results.append(ev)
    return results


def parse_izmir_acikveri(
    items: list[dict[str, Any]],
    source_cfg: dict[str, Any],
    city_cfg: dict[str, Any],
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    results: list[SyncedEvent] = []
    inst = source_cfg["institution"]
    site_url = source_cfg.get("site_url", "https://kultursanat.izmir.bel.tr/").rstrip("/")

    for it in items:
        if not isinstance(it, dict):
            continue
        title = _clean(it.get("ad"))
        if not title or is_past_tense_or_non_event(title):
            continue

        short_desc = _clean(it.get("kisaAciklama"))
        full_html = it.get("aciklama") or ""
        full_desc = _clean(BeautifulSoup(full_html, "html.parser").get_text(" ")) if full_html else ""

        start_dt = _parse_iso_dt(it.get("sonrakiSeansBaslangic"))
        end_dt = _parse_iso_dt(it.get("sonrakiSeansBitis"))
        if start_dt is None:
            parsed = parse_turkish_date_range(f"{short_desc} {full_desc[:300]}", now_utc=now_utc)
            if parsed:
                start_dt, end_dt = parsed
        if start_dt is None:
            continue

        loc = city_cfg["name"]
        loc_m = re.search(r"yer\s*[:\-]\s*([^\r\n|]{3,80})", it.get("kisaAciklama") or "", re.I)
        if loc_m:
            loc = _clean(loc_m.group(1))

        cats = [
            _clean(c.get("ad") if isinstance(c, dict) else str(c))
            for c in (it.get("kategoriler") or it.get("turler") or [])
        ]
        cats = [c for c in cats if c]
        cat_prefix = f"Kategori: {', '.join(cats[:2])}. " if cats else ""
        p_type, p_text = detect_price_info(
            f"{short_desc} {full_desc}",
            default_municipal_free=True,
        )
        ev_id = it.get("id") or title
        ev_url = f"{site_url}/#izmir-av-{urllib.parse.quote(str(ev_id))}"
        ev = _build_event(
            source="official_api",
            business_key="official_culture",
            city_id=source_cfg["city_id"],
            city_cfg=city_cfg,
            institution=inst,
            title=title,
            body=f"{cat_prefix}{full_desc or short_desc}",
            start_utc=start_dt,
            end_utc=end_dt,
            source_url=ev_url,
            location_name=loc,
            price_type=p_type,
            price_text=p_text,
            image_url=it.get("gorselUrl"),
            now_utc=now_utc,
        )
        if ev:
            results.append(ev)
    return results


def _parse_ics_dt(raw_key: str, raw_val: str) -> tuple[dt.datetime | None, bool]:
    val = raw_val.strip()
    is_date_only = "VALUE=DATE" in raw_key.upper() or (len(val) == 8 and val.isdigit())
    if is_date_only and len(val) >= 8 and val[:8].isdigit():
        y, mo, d = int(val[0:4]), int(val[4:6]), int(val[6:8])
        tr_dt = _safe_tr_dt(y, mo, d, 10, 0)
        return (tr_dt.astimezone(UTC_TZ) if tr_dt else None), True

    m = re.match(r"^(\d{4})(\d{2})(\d{2})T(\d{2})(\d{2})(\d{2})?(Z)?$", val)
    if not m:
        return None, False
    y, mo, d, hh, mm = int(m.group(1)), int(m.group(2)), int(m.group(3)), int(m.group(4)), int(m.group(5))
    is_z = bool(m.group(7))
    tz = UTC_TZ if is_z else TR_TZ
    try:
        return dt.datetime(y, mo, d, hh, mm, tzinfo=tz).astimezone(UTC_TZ), False
    except ValueError:
        return None, False


def _unescape_ics(val: str) -> str:
    return (
        val.replace("\\n", " ")
        .replace("\\N", " ")
        .replace("\\,", ",")
        .replace("\\;", ";")
        .replace("\\\\", "\\")
        .strip()
    )


def parse_ics_calendar(
    ics_text: str,
    source_cfg: dict[str, Any],
    city_cfg: dict[str, Any],
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    """RFC 5545 VCALENDAR/VEVENT (Bursa BB ve benzeri belediye ICS takvimleri)."""
    # Satır katlamasını aç (RFC 5545: CRLF + space/tab)
    unfolded = re.sub(r"\r?\n[ \t]", "", ics_text or "")
    lines = unfolded.splitlines()

    events: list[dict[str, tuple[str, str]]] = []
    cur: dict[str, tuple[str, str]] | None = None
    for line in lines:
        stripped = line.strip()
        if stripped == "BEGIN:VEVENT":
            cur = {}
            continue
        if stripped == "END:VEVENT":
            if cur is not None:
                events.append(cur)
            cur = None
            continue
        if cur is None or ":" not in line:
            continue
        key_part, val_part = line.split(":", 1)
        base_key = key_part.split(";", 1)[0].upper().strip()
        cur[base_key] = (key_part, val_part)

    results: list[SyncedEvent] = []
    inst = source_cfg["institution"]
    site_url = source_cfg.get("site_url") or source_cfg["url"]

    for item in events:
        summary = _clean(_unescape_ics(item.get("SUMMARY", ("", ""))[1]))
        if not summary or is_past_tense_or_non_event(summary):
            continue
        if "DTSTART" not in item:
            continue
        start_dt, start_date_only = _parse_ics_dt(*item["DTSTART"])
        if start_dt is None:
            continue

        end_dt: dt.datetime | None = None
        if "DTEND" in item:
            parsed_end, end_date_only = _parse_ics_dt(*item["DTEND"])
            if parsed_end is not None:
                # RFC 5545 VALUE=DATE DTEND exclusive'dir; 1 dakika geriye çek.
                if end_date_only and parsed_end > start_dt:
                    parsed_end = parsed_end - dt.timedelta(minutes=1)
                elif start_date_only and parsed_end == start_dt:
                    parsed_end = start_dt + dt.timedelta(hours=10)
                end_dt = parsed_end

        desc = _clean(_unescape_ics(item.get("DESCRIPTION", ("", ""))[1]))
        loc = _clean(_unescape_ics(item.get("LOCATION", ("", ""))[1])) or city_cfg["name"]
        cats = _clean(_unescape_ics(item.get("CATEGORIES", ("", ""))[1]))
        uid = _clean(item.get("UID", ("", ""))[1])

        ev_url = _clean(item.get("URL", ("", ""))[1])
        if not ev_url.startswith(("http://", "https://")):
            url_m = re.search(r"https?://\S+", desc)
            ev_url = url_m.group(0).rstrip(".,);") if url_m else f"{site_url}#{urllib.parse.quote(uid or summary)}"

        p_type, p_text = detect_price_info(
            f"{summary} {desc}",
            default_municipal_free=True,
        )
        cat_prefix = f"Kategori: {cats}. " if cats else ""
        ev = _build_event(
            source="official_api",
            business_key="official_culture",
            city_id=source_cfg["city_id"],
            city_cfg=city_cfg,
            institution=inst,
            title=summary,
            body=f"{cat_prefix}{desc}",
            start_utc=start_dt,
            end_utc=end_dt,
            source_url=ev_url,
            location_name=loc,
            district_hint=source_cfg.get("district"),
            price_type=p_type,
            price_text=p_text,
            now_utc=now_utc,
        )
        if ev:
            results.append(ev)
    return results


def parse_konya_nextjs(
    html_text: str,
    source_cfg: dict[str, Any],
    city_cfg: dict[str, Any],
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    soup = BeautifulSoup(html_text or "", "html.parser")
    script = soup.find("script", id="__NEXT_DATA__")
    if not script or not (script.string or script.get_text()):
        return []
    try:
        data = json.loads(script.string or script.get_text())
    except json.JSONDecodeError:
        return []

    pp = data.get("props", {}).get("pageProps", {})
    raw_events = (pp.get("events") or []) + (pp.get("featuredEvents") or [])
    seen_ids: set[Any] = set()
    results: list[SyncedEvent] = []
    inst = source_cfg["institution"]
    site_url = source_cfg.get("site_url", "https://kultursanatkonya.com/").rstrip("/")

    for it in raw_events:
        if not isinstance(it, dict):
            continue
        eid = it.get("id")
        if eid in seen_ids:
            continue
        seen_ids.add(eid)

        name_field = it.get("name")
        title = _clean(name_field.get("tr") if isinstance(name_field, dict) else str(name_field or ""))
        if not title or is_past_tense_or_non_event(title):
            continue

        start_dt = _parse_iso_dt(it.get("startedAt"))
        end_dt = _parse_iso_dt(it.get("endedAt"))
        if start_dt is None:
            continue

        desc_field = it.get("longDesc") or it.get("shortDesc")
        raw_desc = desc_field.get("tr") if isinstance(desc_field, dict) else str(desc_field or "")
        desc_plain = _clean(BeautifulSoup(raw_desc, "html.parser").get_text(" ")) if raw_desc else ""

        venue = _clean(it.get("venueName")) or city_cfg["name"]
        ticket_raw = _clean(it.get("buyTicketUrl"))
        ticket_url = ticket_raw if ticket_raw.startswith(("http://", "https://")) else None
        p_type, p_text = detect_price_info(
            f"{title} {desc_plain}",
            price_value=it.get("price"),
            ticket_url=ticket_url,
            default_municipal_free=True,
        )
        ev_url = f"{site_url}/etkinlik/{eid}" if eid else site_url
        ev = _build_event(
            source="official_api",
            business_key="official_culture",
            city_id=source_cfg["city_id"],
            city_cfg=city_cfg,
            institution=inst,
            title=title,
            body=desc_plain,
            start_utc=start_dt,
            end_utc=end_dt,
            source_url=ev_url,
            location_name=venue,
            price_type=p_type,
            price_text=p_text,
            image_url=it.get("posterUrl"),
            ticket_url=ticket_url,
            now_utc=now_utc,
        )
        if ev:
            results.append(ev)
    return results


def parse_samsun_api(
    payload: dict[str, Any],
    source_cfg: dict[str, Any],
    city_cfg: dict[str, Any],
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    items = payload.get("data") if isinstance(payload, dict) else []
    if not isinstance(items, list):
        return []

    results: list[SyncedEvent] = []
    inst = source_cfg["institution"]
    base_host = "https://www.samsun.bel.tr"

    for it in items:
        if not isinstance(it, dict):
            continue
        title = _clean(it.get("title"))
        if not title or is_past_tense_or_non_event(title):
            continue
        slug = (it.get("slug") or "").lstrip("/")
        base_url = f"{base_host}/{slug}" if slug else source_cfg.get("site_url", base_host)
        content_plain = _clean(
            BeautifulSoup(it.get("content") or "", "html.parser").get_text(" ")
        )
        img = it.get("image")
        if isinstance(img, dict):
            img = img.get("url") or img.get("path")
        if isinstance(img, str) and img.startswith("/"):
            img = f"{base_host}{img}"

        p_type, p_text = detect_price_info(
            f"{title} {content_plain}",
            default_municipal_free=True,
        )

        seans_groups = it.get("seanslar") or []
        emitted = False
        for grp in seans_groups:
            if not isinstance(grp, dict):
                continue
            tesis = grp.get("tesis") or {}
            venue_name = _clean(tesis.get("name") or it.get("location")) or city_cfg["name"]
            dist_hint = _clean(tesis.get("ilIlce")) or None
            for idx, seans in enumerate(grp.get("seanslar") or []):
                if not isinstance(seans, dict) or not seans.get("tarih"):
                    continue
                date_str = str(seans["tarih"]).strip()[:10]
                b_saat = (seans.get("baslangicSaati") or "19:00").strip()[:5]
                e_saat = (seans.get("bitisSaati") or "").strip()[:5]
                start_dt = _parse_iso_dt(f"{date_str}T{b_saat}:00")
                end_dt = _parse_iso_dt(f"{date_str}T{e_saat}:00") if e_saat else None
                if start_dt is None:
                    continue
                ev = _build_event(
                    source="official_api",
                    business_key="official_culture",
                    city_id=source_cfg["city_id"],
                    city_cfg=city_cfg,
                    institution=inst,
                    title=title,
                    body=content_plain,
                    start_utc=start_dt,
                    end_utc=end_dt,
                    source_url=f"{base_url}#{date_str}-{idx}",
                    location_name=venue_name,
                    district_hint=dist_hint,
                    price_type=p_type,
                    price_text=p_text,
                    image_url=img if isinstance(img, str) else None,
                    now_utc=now_utc,
                )
                if ev:
                    results.append(ev)
                    emitted = True

        if not emitted and not is_past_tense_or_non_event(title, content_plain):
            parsed = parse_turkish_date_range(f"{title} {content_plain[:400]}", now_utc=now_utc)
            if parsed:
                ev = _build_event(
                    source="official_api",
                    business_key="official_culture",
                    city_id=source_cfg["city_id"],
                    city_cfg=city_cfg,
                    institution=inst,
                    title=title,
                    body=content_plain,
                    start_utc=parsed[0],
                    end_utc=parsed[1],
                    source_url=base_url,
                    location_name=_clean(it.get("location")) or city_cfg["name"],
                    price_type=p_type,
                    price_text=p_text,
                    image_url=img if isinstance(img, str) else None,
                    now_utc=now_utc,
                )
                if ev:
                    results.append(ev)
    return results


def parse_hatay_api(
    payload: dict[str, Any],
    source_cfg: dict[str, Any],
    city_cfg: dict[str, Any],
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    items = payload.get("data") if isinstance(payload, dict) else []
    if not isinstance(items, list):
        return []
    results: list[SyncedEvent] = []
    base_host = "https://www.hatay.bel.tr"
    inst = source_cfg["institution"]

    for it in items:
        if not isinstance(it, dict):
            continue
        title = _clean(it.get("name"))
        if not title or is_past_tense_or_non_event(title):
            continue
        start_dt = _parse_iso_dt(it.get("date"))
        if start_dt is None:
            continue
        ev_url = urllib.parse.urljoin(base_host, (it.get("url") or "").strip())
        img = it.get("image")
        if isinstance(img, str) and img.startswith("/"):
            img = urllib.parse.urljoin(base_host, img)
        ev = _build_event(
            source="official_api",
            business_key="official_culture",
            city_id=source_cfg["city_id"],
            city_cfg=city_cfg,
            institution=inst,
            title=title,
            body=f"{title} — {inst} etkinliği.",
            start_utc=start_dt,
            end_utc=None,
            source_url=ev_url,
            location_name=city_cfg["name"],
            price_type="free",
            price_text="Ücretsiz / Detay kaynak sitede",
            image_url=img if isinstance(img, str) else None,
            now_utc=now_utc,
        )
        if ev:
            results.append(ev)
    return results


def parse_sanliurfa_api(
    payload: dict[str, Any],
    source_cfg: dict[str, Any],
    city_cfg: dict[str, Any],
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    items = payload.get("events") if isinstance(payload, dict) else []
    if not isinstance(items, list):
        return []
    results: list[SyncedEvent] = []
    base_host = "https://www.sanliurfa.bel.tr"
    inst = source_cfg["institution"]

    for it in items:
        if not isinstance(it, dict):
            continue
        title = _clean(it.get("title") or it.get("name") or it.get("baslik"))
        if not title or is_past_tense_or_non_event(title):
            continue
        start_dt = _parse_iso_dt(it.get("start") or it.get("date") or it.get("baslangic"))
        end_dt = _parse_iso_dt(it.get("end") or it.get("bitis"))
        if start_dt is None:
            parsed = parse_turkish_date_range(str(it.get("date") or title), now_utc=now_utc)
            if parsed:
                start_dt, end_dt = parsed
        if start_dt is None:
            continue
        raw_url = (it.get("url") or it.get("link") or "").strip()
        ev_url = (
            urllib.parse.urljoin(base_host, raw_url)
            if raw_url
            else f"{base_host}/etkinlikler#{urllib.parse.quote(title)}"
        )
        desc = _clean(it.get("description") or it.get("aciklama") or "")
        loc = _clean(it.get("location") or it.get("yer")) or city_cfg["name"]
        p_type, p_text = detect_price_info(f"{title} {desc}", default_municipal_free=True)
        ev = _build_event(
            source="official_api",
            business_key="official_culture",
            city_id=source_cfg["city_id"],
            city_cfg=city_cfg,
            institution=inst,
            title=title,
            body=desc,
            start_utc=start_dt,
            end_utc=end_dt,
            source_url=ev_url,
            location_name=loc,
            price_type=p_type,
            price_text=p_text,
            image_url=it.get("image"),
            now_utc=now_utc,
        )
        if ev:
            results.append(ev)
    return results


def parse_wp_json(
    items: list[dict[str, Any]],
    source_cfg: dict[str, Any],
    city_cfg: dict[str, Any],
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    """
    WordPress REST API (`event_listing`, `etkinlik` CPT veya `posts`) ayrıştırıcısı.
    Yayın tarihini (`date`) etkinlik tarihi sanmaz — başlık veya gövdeden gerçek
    gelecek/devam eden etkinlik tarihini çıkarır, geçmiş haber özetlerini reddeder.
    """
    if not isinstance(items, list):
        return []
    results: list[SyncedEvent] = []
    inst = source_cfg["institution"]
    require_kw = bool(source_cfg.get("require_event_keyword", False))

    for it in items:
        if not isinstance(it, dict):
            continue
        raw_title = (it.get("title") or {}).get("rendered") if isinstance(it.get("title"), dict) else it.get("title")
        title = _clean(BeautifulSoup(str(raw_title or ""), "html.parser").get_text(" "))
        link = (it.get("link") or "").strip()
        if len(title) < 3 or not link:
            continue

        raw_content = (it.get("content") or {}).get("rendered") if isinstance(it.get("content"), dict) else ""
        raw_excerpt = (it.get("excerpt") or {}).get("rendered") if isinstance(it.get("excerpt"), dict) else ""
        content_plain = _clean(BeautifulSoup(raw_content or raw_excerpt, "html.parser").get_text(" "))

        if is_past_tense_or_non_event(title, content_plain):
            continue
        if require_kw and not has_keyword(f"{title} {content_plain[:250]}", CULTURE_EVENT_KEYWORDS):
            continue

        # Yayın yılı bilgisini bağlam olarak kullan, ama asıl tarihi metinden çıkar.
        pub_dt = _parse_iso_dt(it.get("date"))
        parsed = parse_turkish_date_range(
            f"{title} {content_plain[:700]}",
            now_utc=now_utc,
        )
        if parsed is None:
            continue
        start_dt, end_dt = parsed

        # Eğer yazı 45 günden eskiyse ve metinde yıl yoksa eski arşivi gelecek yıl sanma.
        now = now_utc or dt.datetime.now(UTC_TZ)
        if pub_dt and pub_dt < now - dt.timedelta(days=45):
            if not re.search(r"\b202[6-9]\b", f"{title} {content_plain[:700]}"):
                continue

        # Featured image (_embedded['wp:featuredmedia'])
        image_url: str | None = None
        embedded = it.get("_embedded")
        if isinstance(embedded, dict):
            media = embedded.get("wp:featuredmedia")
            if isinstance(media, list) and media and isinstance(media[0], dict):
                image_url = media[0].get("source_url")
        if not image_url and raw_content:
            img_tag = BeautifulSoup(raw_content, "html.parser").find("img", src=True)
            if img_tag:
                image_url = img_tag.get("src")

        loc = source_cfg.get("district") or city_cfg["name"]
        loc_m = re.search(
            r"(?:yer|mek[aâ]n|konum|adres)\s*[:\-]\s*([^\r\n.;|]{3,75})",
            content_plain,
            re.I,
        )
        if loc_m:
            loc = _clean(loc_m.group(1))

        p_type, p_text = detect_price_info(
            f"{title} {content_plain[:600]}",
            default_municipal_free=True,
        )
        ev = _build_event(
            source="official_api",
            business_key="official_culture",
            city_id=source_cfg["city_id"],
            city_cfg=city_cfg,
            institution=inst,
            title=title,
            body=content_plain[:800],
            start_utc=start_dt,
            end_utc=end_dt,
            source_url=link,
            location_name=loc,
            district_hint=source_cfg.get("district"),
            price_type=p_type,
            price_text=p_text,
            image_url=image_url,
            now_utc=now_utc,
        )
        if ev:
            results.append(ev)
    return results


# ---------------------------------------------------------------------------
# DALGA 2 — Ortak SSR Etkinlik Takvimi Kart Ayrıştırıcısı
# ---------------------------------------------------------------------------

_PAST_CONTAINER_RE = re.compile(
    r"(?:^|[-_\s])(past|gecmis|expired|archive|arsiv)(?:$|[-_\s])",
    re.I,
)

_CARD_NOISE_PREFIX_RE = re.compile(
    r"^(?:"
    r"\d{1,2}\s+(?:ocak|oca|şubat|subat|şub|sub|mart|mar|nisan|nis|mayıs|mayis|may|"
    r"haziran|haz|temmuz|tem|ağustos|agustos|ağu|agu|eylül|eylul|eyl|ekim|eki|"
    r"kasım|kasim|kas|aralık|aralik|ara)(?:\s+20\d{2})?\b\s*"
    r"|(?:konser|tiyatro|sergi|atölye|atolye|söyleşi|soylesi|spor|sinema|festival|diğer|diger|çocuk|cocuk|kültür|kultur)\b\s+"
    r")+",
    re.I,
)


def _is_inside_past_container(node: Tag) -> bool:
    cur: Tag | None = node
    for _ in range(5):
        if cur is None or not isinstance(cur, Tag):
            break
        cls = " ".join(cur.get("class") or [])
        el_id = str(cur.get("id") or "")
        aria = str(cur.get("aria-label") or "")
        if _PAST_CONTAINER_RE.search(cls) or _PAST_CONTAINER_RE.search(el_id):
            return True
        if any(k in _tr_lower(aria) for k in ("gerçekleşen", "geçmiş", "sona eren")):
            return True
        cur = cur.parent if isinstance(cur.parent, Tag) else None
    return False


def _extract_card_title(card: Tag, anchor: Tag, card_text: str) -> str:
    for h_tag in card.find_all(["h1", "h2", "h3", "h4", "h5"]):
        t = _clean(h_tag.get_text(" "))
        if 4 <= len(t) <= 120 and not re.fullmatch(r"[\d.\-/\s:]+", t):
            return t

    for el in card.find_all(class_=re.compile(r"title|baslik|name|heading", re.I)):
        t = _clean(el.get_text(" "))
        if 4 <= len(t) <= 120 and not re.fullmatch(r"[\d.\-/\s:]+", t):
            return t

    a_txt = _clean(anchor.get_text(" "))
    # Link metninde tarih + başlık + saat + yer birleşikse (Datça, Ereğli, Ankara BB vb.)
    candidate = a_txt if len(a_txt) >= 6 else card_text
    # "Tarih ...", "🕒 ...", "📍 ...", "Yer ..." sonrasını kes
    candidate = re.split(r"(?:🕒|📍|\bTarih\b|\bSaat\s*:|\bYer\s*:|\bDetay\b|\bİncele\b)", candidate, maxsplit=1, flags=re.I)[0]
    candidate = _CARD_NOISE_PREFIX_RE.sub("", candidate).strip(" -–—|:•")
    # Sondaki tarih/saat kalıntılarını temizle
    candidate = re.sub(
        rf"\s+\d{{1,2}}\s+(?:{_MONTH_PATTERN})(?:\s+20\d{{2}})?(?:\s+\d{{1,2}}[:.]\d{{2}}.*)?$",
        "",
        candidate,
        flags=re.I,
    ).strip(" -–—|:•")
    return candidate


def _extract_card_location(card: Tag, card_text: str, default_loc: str) -> str:
    for el in card.find_all(class_=re.compile(r"venue|location|place|mekan|yer|salon", re.I)):
        t = _clean(el.get_text(" "))
        if 3 <= len(t) <= 90:
            return t

    pin_m = re.search(r"📍\s*([^\n|•]{3,80})", card_text)
    if pin_m:
        return _clean(pin_m.group(1))

    yer_m = re.search(
        r"\b(?:yer|mek[aâ]n|salon)\s*[:\-]?\s*([A-ZÇĞİÖŞÜ0-9][^\n|•]{2,70})",
        card_text,
    )
    if yer_m:
        loc = re.split(r"\b(?:Saat|Tarih|Ücretsiz|Detay|İncele)\b", yer_m.group(1), maxsplit=1, flags=re.I)[0]
        loc = _clean(loc).strip(" -–—:")
        if len(loc) >= 3:
            return loc

    return default_loc


def _extract_card_image(card: Tag, base_url: str) -> str | None:
    img = card.find("img")
    if not img:
        return None
    for attr in ("data-src", "data-lazy-src", "src"):
        val = (img.get(attr) or "").strip()
        if val and not val.startswith("data:") and "logo" not in val.lower() and "icon" not in val.lower():
            return urllib.parse.urljoin(base_url, val)
    return None


def _parse_jsonld_from_html(
    html_text: str,
    source_cfg: dict[str, Any],
    city_cfg: dict[str, Any],
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    import sync_events as se

    nodes = se._extract_jsonld_events(html_text)
    if not nodes:
        return []
    results: list[SyncedEvent] = []
    inst = source_cfg["institution"]
    base_url = source_cfg["url"]

    for node in nodes:
        title = _clean(node.get("name"))
        if not title or is_past_tense_or_non_event(title):
            continue
        start_dt = _parse_iso_dt(node.get("startDate"))
        end_dt = _parse_iso_dt(node.get("endDate"))
        if start_dt is None:
            continue
        raw_url = node.get("url")
        ev_url = urllib.parse.urljoin(base_url, raw_url) if isinstance(raw_url, str) and raw_url else base_url
        loc_node = node.get("location")
        loc_name = ""
        if isinstance(loc_node, dict):
            loc_name = _clean(loc_node.get("name"))
        elif isinstance(loc_node, str):
            loc_name = _clean(loc_node)
        desc = _clean(node.get("description"))
        img = node.get("image")
        if isinstance(img, list) and img:
            img = img[0]
        if isinstance(img, dict):
            img = img.get("url")
        offers = node.get("offers")
        ticket_url = se._extract_offer_url(offers)
        p_type, p_text = (
            se._extract_offer_price(offers)
            if offers
            else detect_price_info(f"{title} {desc}", default_municipal_free=True)
        )
        ev = _build_event(
            source="official_ssr",
            business_key="official_culture",
            city_id=source_cfg["city_id"],
            city_cfg=city_cfg,
            institution=inst,
            title=title,
            body=desc,
            start_utc=start_dt,
            end_utc=end_dt,
            source_url=ev_url,
            location_name=loc_name or source_cfg.get("district") or city_cfg["name"],
            district_hint=source_cfg.get("district"),
            price_type=p_type,
            price_text=p_text,
            image_url=img if isinstance(img, str) else None,
            ticket_url=ticket_url,
            now_utc=now_utc,
        )
        if ev:
            results.append(ev)
    return results


def parse_ssr_calendar(
    html_text: str,
    source_cfg: dict[str, Any],
    city_cfg: dict[str, Any],
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    """
    Ortak belediye SSR etkinlik takvimi ayrıştırıcısı.
    1) JSON-LD Event varsa doğrudan yapısal veriyi alır.
    2) Tüm aday etkinlik bağlantılarını gezer, en dar kart kapsayıcısına çıkarak
       başlık + tarih/tarih aralığı + yer + kapak görselini çıkarır.
    """
    if not html_text or len(html_text) < 400:
        return []

    # 3+ MB arşiv sayfalarında (örn. Karşıyaka) güncel etkinlikler üst bölümdedir.
    bounded_html = html_text[:650_000] if len(html_text) > 650_000 else html_text

    if "ld+json" in bounded_html.lower():
        jsonld_events = _parse_jsonld_from_html(bounded_html, source_cfg, city_cfg, now_utc=now_utc)
        if jsonld_events:
            return jsonld_events

    soup = BeautifulSoup(bounded_html, "html.parser")
    # Menü / footer / script gürültüsünü temizle
    for tag in soup.find_all(["script", "style", "noscript", "nav", "footer", "header"]):
        tag.decompose()

    base_url = source_cfg["url"]
    base_norm = base_url.rstrip("/").lower()
    href_includes = [h.lower() for h in (source_cfg.get("href_include") or ["etkinlik"])]
    inst = source_cfg["institution"]
    default_loc = source_cfg.get("district") or city_cfg["name"]

    seen_urls: set[str] = set()
    results: list[SyncedEvent] = []

    for a in soup.find_all("a", href=True, limit=400):
        raw_href = (a.get("href") or "").strip()
        if not raw_href or raw_href.startswith(("#", "javascript:", "mailto:", "tel:")):
            continue
        lower_href = raw_href.lower()
        if any(lower_href.endswith(ext) for ext in (".pdf", ".xlsx", ".xls", ".doc", ".docx", ".jpg", ".png", ".zip")):
            continue

        full_url = urllib.parse.urljoin(base_url, raw_href)
        if full_url.rstrip("/").lower() == base_norm:
            continue
        if full_url in seen_urls:
            continue

        # Linkin kendi metni veya üst kartı tarih içeriyorsa href_include esnek tutulabilir;
        # aksi halde href_include zorunlu.
        href_matches = any(tok in full_url.lower() for tok in href_includes)

        # En dar tek-etkinlik kart kapsayıcısına tırman (farklı etkinlik linklerini birleştirme)
        card: Tag = a
        for _ in range(4):
            parent = card.parent
            if not isinstance(parent, Tag) or parent.name not in (
                "div",
                "article",
                "li",
                "section",
                "h1",
                "h2",
                "h3",
                "h4",
                "h5",
                "h6",
            ):
                break
            p_links = parent.find_all("a", href=True, limit=8)
            distinct_hrefs = {
                urllib.parse.urljoin(base_url, (x.get("href") or "").strip()).rstrip("/").lower()
                for x in p_links
                if (x.get("href") or "").strip()
                and not (x.get("href") or "").strip().startswith(("#", "javascript:"))
            }
            if href_matches:
                matching_hrefs = {u for u in distinct_hrefs if any(tok in u for tok in href_includes)}
                if len(matching_hrefs) > 1:
                    break
            elif len(distinct_hrefs) > 1:
                break
            p_text = _clean(parent.get_text(" "))
            if len(p_text) > 700:
                break
            card = parent

        if _is_inside_past_container(card):
            continue

        card_text = _clean(card.get_text(" "))
        if len(card_text) < 12 or len(card_text) > 900:
            continue

        if not href_matches:
            # Karşıyaka gibi kökten slug kullanan sayfalarda kart tarih + etkinlik sinyali taşımalı
            if not has_keyword(card_text, CULTURE_EVENT_KEYWORDS):
                continue

        if any(flag in _tr_lower(card_text) for flag in ("sona erdi", "gerçekleşti", "gerceklesti")):
            continue

        parsed = parse_turkish_date_range(card_text, now_utc=now_utc)
        if parsed is None:
            continue
        start_dt, end_dt = parsed

        title = _extract_card_title(card, a, card_text)
        if len(title) < 4 or "{{" in title or "}}" in title or is_past_tense_or_non_event(title, card_text):
            continue
        if _tr_lower(title) in {
            "detay",
            "detaylar",
            "detaylı bilgi",
            "incele",
            "devamı",
            "devamını oku",
            "tümü",
            "tümünü gör",
            "yaklaşan",
            "yaklaşan ve devam eden",
            "devam eden",
        }:
            continue
        # Menü veya tarih-sadece başlıkları ele
        if re.fullmatch(r"[\d.\-/\s:]+", title):
            continue

        loc = _extract_card_location(card, card_text, default_loc)
        img_url = _extract_card_image(card, base_url)
        default_free = source_cfg.get("default_price_type", "free") != "paid"
        p_type, p_text = detect_price_info(card_text, default_municipal_free=default_free)
        ticket_url = full_url if p_type == "paid" else None

        ev = _build_event(
            source="official_ssr",
            business_key="official_culture",
            city_id=source_cfg["city_id"],
            city_cfg=city_cfg,
            institution=inst,
            title=title,
            body=card_text,
            start_utc=start_dt,
            end_utc=end_dt,
            source_url=full_url,
            location_name=loc,
            district_hint=source_cfg.get("district"),
            price_type=p_type,
            price_text=p_text,
            image_url=img_url,
            ticket_url=ticket_url,
            now_utc=now_utc,
        )
        if ev:
            seen_urls.add(full_url)
            results.append(ev)

    return results


# ---------------------------------------------------------------------------
# DALGA 3 — 81 İl GSB Ortak `/duyurular` Adaptörü
# ---------------------------------------------------------------------------

def parse_gsb_duyurular(
    html_text: str,
    city_id: str,
    city_cfg: dict[str, Any],
    base_url: str,
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    """
    81 il Gençlik ve Spor İl Müdürlüğü ortak ASP.NET `/duyurular` şablonu.
    Bot-challenge kabuklarını (~7KB), dosya indirmelerini (.xlsx/.pdf), idari
    duyuruları ve geçmiş müsabaka haberlerini eler; yalnızca gelecek/devam eden
    spor/gençlik etkinliklerini `official_sports` (Spor / Doğa) olarak döndürür.
    """
    if not html_text or len(html_text) < 12000:
        return []

    soup = BeautifulSoup(html_text, "html.parser")
    inst = f"{city_cfg['name']} Gençlik ve Spor İl Müdürlüğü"
    seen_urls: set[str] = set()
    results: list[SyncedEvent] = []

    for a in soup.find_all("a", href=True):
        raw_href = (a.get("href") or "").strip()
        low_href = raw_href.lower()
        if not raw_href or not ("/duyuru/" in low_href or "/haberdetaylari/" in low_href):
            continue
        if any(low_href.endswith(ext) for ext in (".pdf", ".xlsx", ".xls", ".doc", ".docx", ".zip")):
            continue

        full_url = urllib.parse.urljoin(base_url, raw_href)
        if full_url in seen_urls:
            continue

        title = _clean(a.get_text(" "))
        parent_text = _clean(a.parent.get_text(" ")) if isinstance(a.parent, Tag) else title
        if len(title) < 6:
            continue
        if is_past_tense_or_non_event(title, parent_text):
            continue
        if not has_keyword(title, SPORTS_EVENT_KEYWORDS):
            continue

        # Yalnızca açık gelecek veya devam eden tarih taşıyan duyuruları kabul et
        parsed = parse_turkish_date_range(f"{title} {parent_text[:250]}", now_utc=now_utc)
        if parsed is None:
            continue
        start_dt, end_dt = parsed

        ev = _build_event(
            source="official_gsb",
            business_key="official_sports",
            city_id=city_id,
            city_cfg=city_cfg,
            institution=inst,
            title=title,
            body=f"Spor ve gençlik etkinliği duyurusu. {parent_text[:400]}",
            start_utc=start_dt,
            end_utc=end_dt,
            source_url=full_url,
            location_name=city_cfg["name"],
            price_type="free",
            price_text="Ücretsiz (Gençlik ve Spor)",
            now_utc=now_utc,
        )
        if ev:
            seen_urls.add(full_url)
            results.append(ev)

    return results


# ---------------------------------------------------------------------------
# Orkestrasyon & Konfigürasyon Yükleyici
# ---------------------------------------------------------------------------

def load_official_sources_config(
    config_path: pathlib.Path | None = None,
) -> dict[str, Any]:
    path = config_path or (
        pathlib.Path(__file__).resolve().parent / "config" / "official_sources_tr.json"
    )
    if not path.exists():
        return {"gsb": {"enabled": False}, "sources": []}
    return json.loads(path.read_text(encoding="utf-8"))


def _fetch_single_api_source(
    session: requests.Session,
    src_cfg: dict[str, Any],
    city_cfg: dict[str, Any],
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    adapter = src_cfg["adapter"]
    url = src_cfg["url"]

    if adapter == "izmir_openapi":
        resp = _http_get_soft(session, url)
        data = resp.json()
        return parse_izmir_openapi(data if isinstance(data, list) else [], src_cfg, city_cfg, now_utc=now_utc)

    if adapter == "izmir_acikveri":
        resp = _http_get_soft(session, url)
        data = resp.json()
        return parse_izmir_acikveri(data if isinstance(data, list) else [], src_cfg, city_cfg, now_utc=now_utc)

    if adapter == "ics_calendar":
        resp = _http_get_soft(session, url)
        resp.encoding = resp.encoding or "utf-8"
        return parse_ics_calendar(resp.text, src_cfg, city_cfg, now_utc=now_utc)

    if adapter == "konya_nextjs":
        resp = _http_get_soft(session, url)
        return parse_konya_nextjs(resp.text, src_cfg, city_cfg, now_utc=now_utc)

    if adapter == "samsun_api":
        resp = _http_get_soft(session, url)
        return parse_samsun_api(resp.json(), src_cfg, city_cfg, now_utc=now_utc)

    if adapter == "hatay_api":
        resp = _http_get_soft(session, url)
        return parse_hatay_api(resp.json(), src_cfg, city_cfg, now_utc=now_utc)

    if adapter == "sanliurfa_api":
        now = (now_utc or dt.datetime.now(UTC_TZ)).astimezone(TR_TZ)
        all_evs: list[SyncedEvent] = []
        year, month = now.year, now.month
        for _ in range(3):
            resp = _http_get_soft(session, url, params={"year": year, "month": month})
            try:
                payload = resp.json()
            except ValueError:
                payload = {}
            all_evs.extend(parse_sanliurfa_api(payload, src_cfg, city_cfg, now_utc=now_utc))
            month += 1
            if month > 12:
                month = 1
                year += 1
        return all_evs

    if adapter == "wp_json":
        resp = _http_get_soft(session, url)
        data = resp.json()
        return parse_wp_json(data if isinstance(data, list) else [], src_cfg, city_cfg, now_utc=now_utc)

    if adapter == "besiktas_api":
        all_evs: list[SyncedEvent] = []
        for page in range(1, 4):
            resp = _http_get_soft(session, url, params={"page": page, "size": 30})
            payload = resp.json()
            chunk = parse_besiktas_api(payload, src_cfg, city_cfg, now_utc=now_utc)
            all_evs.extend(chunk)
            total_pages = int((payload.get("data") or {}).get("totalPages") or 1)
            if page >= total_pages:
                break
        return all_evs

    if adapter == "kultur_istanbul_ajax":
        all_evs = []
        for page in range(1, 5):
            resp = session.post(
                url,
                data={
                    "lang": "",
                    "search_keywords": "",
                    "search_location": "",
                    "per_page": "24",
                    "orderby": "event_start_date",
                    "order": "desc",
                    "page": str(page),
                    "event_online": "",
                    "show_pagination": "true",
                    "form_data": "search_keywords=&search_categories[]=&search_event_types[]=",
                },
                timeout=(5, 10),
            )
            resp.raise_for_status()
            payload = resp.json()
            all_evs.extend(parse_kultur_istanbul_ajax(payload, src_cfg, city_cfg, now_utc=now_utc))
            max_pages = int(payload.get("max_num_pages") or 1)
            if page >= max_pages or not payload.get("found_events"):
                break
        return all_evs

    if adapter == "akm_api":
        all_evs = []
        for page in range(1, 5):
            resp = _http_get_soft(
                session,
                url,
                params={"pageSize": 24, "language": "tr", "pageIndex": page},
            )
            payload = resp.json()
            attrs = payload.get("attributes") or {}
            items = attrs.get("list") or []
            if not items:
                break
            all_evs.extend(parse_akm_api(payload, src_cfg, city_cfg, now_utc=now_utc))
            total = int(attrs.get("total") or 0)
            if page * 24 >= total:
                break
        return all_evs

    if adapter == "ibb_strapi":
        resp = _http_get_soft(session, url)
        return parse_ibb_strapi(resp.json(), src_cfg, city_cfg, now_utc=now_utc)

    if adapter == "ics_monthly":
        now = (now_utc or dt.datetime.now(UTC_TZ)).astimezone(TR_TZ)
        all_evs = []
        year, month = now.year, now.month
        for _ in range(3):
            m_url = url.format(year=year, month=month)
            try:
                resp = _http_get_soft(session, m_url, timeout=(4, 8), retries=1)
                resp.encoding = resp.encoding or "utf-8"
                all_evs.extend(parse_ics_calendar(resp.text, src_cfg, city_cfg, now_utc=now_utc))
            except Exception:
                pass
            month += 1
            if month > 12:
                month = 1
                year += 1
        return all_evs

    if adapter == "operabale_api":
        resp = _http_get_soft(session, url)
        data = resp.json()
        return parse_operabale_api(data if isinstance(data, list) else [], src_cfg, city_cfg, now_utc=now_utc)

    if adapter == "balcova_api":
        resp = _http_get_soft(session, url)
        return parse_balcova_api(resp.json(), src_cfg, city_cfg, now_utc=now_utc)

    if adapter == "selcuk_api":
        resp = _http_get_soft(session, url)
        data = resp.json()
        return parse_selcuk_api(data if isinstance(data, list) else [], src_cfg, city_cfg, now_utc=now_utc)

    if adapter == "tribe_events_api":
        resp = _http_get_soft(session, url)
        return parse_tribe_events_api(resp.json(), src_cfg, city_cfg, now_utc=now_utc)

    if adapter == "gebze_json":
        resp = _http_get_soft(session, url)
        data = resp.json()
        return parse_gebze_json(data if isinstance(data, list) else [], src_cfg, city_cfg, now_utc=now_utc)

    if adapter == "kocaeli_muze_api":
        resp = _http_get_soft(session, url)
        return parse_kocaeli_muze_api(resp.json(), src_cfg, city_cfg, now_utc=now_utc)

    if adapter == "denizli_api":
        headers = src_cfg.get("headers") if isinstance(src_cfg.get("headers"), dict) else None
        resp = _http_get_soft(session, url, headers=headers)
        return parse_denizli_api(resp.json(), src_cfg, city_cfg, now_utc=now_utc)

    if adapter == "mezitli_api":
        resp = _http_get_soft(session, url)
        data = resp.json()
        return parse_mezitli_api(data if isinstance(data, list) else [], src_cfg, city_cfg, now_utc=now_utc)

    if adapter == "balikesir_api":
        resp = _http_get_soft(session, url)
        return parse_balikesir_api(resp.json(), src_cfg, city_cfg, now_utc=now_utc)

    if adapter == "serdivan_strapi":
        resp = _http_get_soft(session, url)
        return parse_serdivan_strapi(resp.json(), src_cfg, city_cfg, now_utc=now_utc)

    if adapter == "ilkadim_api":
        resp = _http_get_soft(session, url)
        return parse_ilkadim_api(resp.json(), src_cfg, city_cfg, now_utc=now_utc)

    if adapter == "baun_api":
        resp = _http_get_soft(session, url)
        return parse_baun_api(resp.json(), src_cfg, city_cfg, now_utc=now_utc)

    if adapter == "agri_etas":
        resp = _http_get_soft(session, url, timeout=(5, 12))
        return parse_agri_etas(resp.text, src_cfg, city_cfg, now_utc=now_utc)

    return []


def parse_besiktas_api(
    payload: dict[str, Any],
    source_cfg: dict[str, Any],
    city_cfg: dict[str, Any],
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    elements = (payload.get("data") or {}).get("elements") if isinstance(payload, dict) else []
    if not isinstance(elements, list):
        return []
    results: list[SyncedEvent] = []
    inst = source_cfg["institution"]
    site_url = source_cfg.get("site_url", "https://www.besiktas.bel.tr/etkinlikler/").rstrip("/")

    for it in elements:
        if not isinstance(it, dict) or it.get("isDeleted"):
            continue
        title = _clean(it.get("name"))
        if not title or is_past_tense_or_non_event(title):
            continue
        start_dt = _parse_iso_dt(it.get("startDate"))
        end_dt = _parse_iso_dt(it.get("endDate"))
        if start_dt is None:
            continue
        raw_desc = it.get("description") or ""
        desc_plain = _clean(BeautifulSoup(raw_desc, "html.parser").get_text(" ")) if raw_desc else ""
        ext_url = _clean(it.get("externalUrl"))
        ev_url = ext_url if ext_url.startswith(("http://", "https://")) else f"{site_url}/#besiktas-{it.get('id')}"
        loc = _clean(it.get("locationTitle")) or "Beşiktaş"
        p_type, p_text = detect_price_info(
            f"{title} {desc_plain}",
            default_municipal_free=True,
        )
        ev = _build_event(
            source="official_api",
            business_key="official_culture",
            city_id=source_cfg["city_id"],
            city_cfg=city_cfg,
            institution=inst,
            title=title,
            body=desc_plain,
            start_utc=start_dt,
            end_utc=end_dt,
            source_url=ev_url,
            location_name=loc,
            district_hint="Beşiktaş",
            price_type=p_type,
            price_text=p_text,
            image_url=it.get("coverUrl"),
            now_utc=now_utc,
        )
        if ev:
            results.append(ev)
    return results


def parse_kultur_istanbul_ajax(
    payload: dict[str, Any],
    source_cfg: dict[str, Any],
    city_cfg: dict[str, Any],
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    html_chunk = payload.get("html") if isinstance(payload, dict) else ""
    if not html_chunk:
        return []
    soup = BeautifulSoup(html_chunk, "html.parser")
    cards = soup.find_all("div", class_=lambda c: c and "wpem-event-layout-wrapper" in c)
    results: list[SyncedEvent] = []
    inst = source_cfg["institution"]

    for card in cards:
        a = card.find("a", href=True)
        if not a:
            continue
        ev_url = (a.get("href") or "").strip()
        if not ev_url.startswith(("http://", "https://")):
            continue

        title_el = card.find(["h3", "h2", "h4"]) or card.find(class_=re.compile(r"heading|title", re.I))
        title = _clean(title_el.get_text(" ")) if title_el else _clean(a.get_text(" "))
        if not title or is_past_tense_or_non_event(title):
            continue

        card_text = _clean(card.get_text(" "))
        parsed = parse_turkish_date_range(card_text, now_utc=now_utc)
        if parsed is None:
            continue
        start_dt, end_dt = parsed

        loc_el = card.find(class_=re.compile(r"event-location|location", re.I))
        loc = _clean(loc_el.get_text(" ")) if loc_el else city_cfg["name"]
        if not loc or len(loc) < 2:
            loc = city_cfg["name"]

        img_url = _extract_card_image(card, "https://kultur.istanbul/")
        if not img_url:
            bg_el = card.find(style=re.compile(r"background-image\s*:\s*url", re.I))
            if bg_el:
                bg_m = re.search(r"url\(['\"]?([^'\")]+)['\"]?\)", bg_el.get("style") or "")
                if bg_m:
                    img_url = bg_m.group(1)

        is_free_badge = bool(card.find(class_=re.compile(r"event-type-ucretsiz", re.I))) or (
            "ücretsiz" in _tr_lower(card_text)
        )
        p_type, p_text = detect_price_info(
            card_text,
            is_free_flag=True if is_free_badge else None,
            default_municipal_free=True,
        )
        ev = _build_event(
            source="official_api",
            business_key="official_culture",
            city_id=source_cfg["city_id"],
            city_cfg=city_cfg,
            institution=inst,
            title=title,
            body=card_text,
            start_utc=start_dt,
            end_utc=end_dt,
            source_url=ev_url,
            location_name=loc,
            price_type=p_type,
            price_text=p_text,
            image_url=img_url,
            now_utc=now_utc,
        )
        if ev:
            results.append(ev)
    return results


def parse_akm_api(
    payload: dict[str, Any],
    source_cfg: dict[str, Any],
    city_cfg: dict[str, Any],
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    items = (payload.get("attributes") or {}).get("list") if isinstance(payload, dict) else []
    if not isinstance(items, list):
        return []
    results: list[SyncedEvent] = []
    inst = source_cfg["institution"]

    for it in items:
        if not isinstance(it, dict):
            continue
        raw_title = str(it.get("title") or "")
        title = _clean(BeautifulSoup(raw_title, "html.parser").get_text(" ")) if "<" in raw_title else _clean(raw_title)
        if not title or is_past_tense_or_non_event(title):
            continue

        slug = urllib.parse.quote(_clean(it.get("slug")), safe="-_/")
        base_url = f"https://akmistanbul.gov.tr/tr/etkinlik/{slug}" if slug else f"https://akmistanbul.gov.tr/tr/etkinlikler#{it.get('id')}"
        raw_desc = it.get("shortDescription") or it.get("description") or ""
        desc_plain = _clean(BeautifulSoup(str(raw_desc), "html.parser").get_text(" ")) if raw_desc else ""
        ticket_raw = _clean(it.get("ticketLink"))
        ticket_url = ticket_raw if ticket_raw.startswith(("http://", "https://")) else None
        is_free = it.get("isFree") if isinstance(it.get("isFree"), bool) else None
        p_type, p_text = detect_price_info(
            f"{title} {desc_plain}",
            is_free_flag=is_free,
            ticket_url=ticket_url,
            default_municipal_free=False,
        )

        img_obj = it.get("profileImageHorizontal") or it.get("profileImageVertical") or {}
        img_src = img_obj.get("src") if isinstance(img_obj, dict) else None
        img_url = (
            img_src
            if isinstance(img_src, str) and img_src.startswith(("http://", "https://"))
            else (f"https://akmistanbul.gov.tr/uploads/{img_src.lstrip('/')}" if isinstance(img_src, str) and img_src else None)
        )

        sessions = it.get("activityVariantDateCalendar") or []
        for idx, sess in enumerate(sessions[:4]):
            if not isinstance(sess, dict):
                continue
            start_dt = _parse_iso_dt(sess.get("startDate"))
            end_dt = _parse_iso_dt(sess.get("endDate"))
            if start_dt is None:
                continue
            day_tag = start_dt.astimezone(TR_TZ).strftime("%Y-%m-%d-%H%M")
            ev = _build_event(
                source="official_api",
                business_key="official_culture",
                city_id=source_cfg["city_id"],
                city_cfg=city_cfg,
                institution=inst,
                title=title,
                body=desc_plain or f"{title} — Atatürk Kültür Merkezi (AKM).",
                start_utc=start_dt,
                end_utc=end_dt,
                source_url=f"{base_url}#{day_tag}-{idx}",
                location_name="Atatürk Kültür Merkezi (AKM), Taksim",
                district_hint="Beyoğlu",
                price_type=p_type,
                price_text=p_text,
                image_url=img_url,
                ticket_url=ticket_url,
                now_utc=now_utc,
            )
            if ev:
                results.append(ev)
    return results


def parse_ibb_strapi(
    payload: dict[str, Any],
    source_cfg: dict[str, Any],
    city_cfg: dict[str, Any],
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    items = payload.get("data") if isinstance(payload, dict) else []
    if not isinstance(items, list):
        return []
    results: list[SyncedEvent] = []
    inst = source_cfg["institution"]
    now = now_utc or dt.datetime.now(UTC_TZ)

    for it in items:
        if not isinstance(it, dict):
            continue
        attrs = it.get("attributes") or {}
        title = _clean(attrs.get("title"))
        slug = _clean(attrs.get("slug"))
        if len(title) < 4 or not slug:
            continue
        raw_html = (attrs.get("excerpt") or "") + " " + (attrs.get("content") or "")
        body_plain = _clean(BeautifulSoup(raw_html, "html.parser").get_text(" "))
        if is_past_tense_or_non_event(title, body_plain):
            continue

        pub_dt = _parse_iso_dt(attrs.get("publishedAt"))
        parsed = parse_turkish_date_range(f"{title} {body_plain[:800]}", now_utc=now)
        if parsed is None:
            continue
        start_dt, end_dt = parsed
        if pub_dt and pub_dt < now - dt.timedelta(days=45):
            if not re.search(r"\b202[6-9]\b", f"{title} {body_plain[:800]}"):
                continue

        ev_url = f"https://www.ibb.istanbul/gundem/etkinlikler/{slug}"
        img_url: str | None = None
        media = (attrs.get("featuredMedia") or {}).get("data") if isinstance(attrs.get("featuredMedia"), dict) else None
        if isinstance(media, dict):
            m_url = (media.get("attributes") or {}).get("url")
            if isinstance(m_url, str) and m_url:
                img_url = m_url if m_url.startswith("http") else f"https://webapi.ibb.istanbul{m_url}"

        p_type, p_text = detect_price_info(f"{title} {body_plain[:600]}", default_municipal_free=True)
        ev = _build_event(
            source="official_api",
            business_key="official_culture",
            city_id=source_cfg["city_id"],
            city_cfg=city_cfg,
            institution=inst,
            title=title,
            body=body_plain[:800],
            start_utc=start_dt,
            end_utc=end_dt,
            source_url=ev_url,
            location_name=city_cfg["name"],
            price_type=p_type,
            price_text=p_text,
            image_url=img_url,
            now_utc=now,
        )
        if ev:
            results.append(ev)
    return results


def parse_operabale_api(
    items: list[dict[str, Any]],
    source_cfg: dict[str, Any],
    city_cfg: dict[str, Any],
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    """Devlet Opera ve Balesi ulusal temsil API'si (6 il: Ankara, İstanbul, İzmir, Antalya, Mersin, Samsun)."""
    import sync_events as se

    target_city_norm = se.normalize_tr_key(city_cfg["name"])
    results: list[SyncedEvent] = []
    inst = source_cfg["institution"]

    for it in items:
        if not isinstance(it, dict):
            continue
        mudurluk = _clean(it.get("mudurlukAdi"))
        if not mudurluk or se.normalize_tr_key(mudurluk) != target_city_norm:
            continue
        title = _clean(it.get("eserAdi"))
        if not title:
            continue
        start_dt = _parse_iso_dt(it.get("oyunTarihi"))
        if start_dt is None:
            continue
        seo = _clean(it.get("seoUrl"))
        ev_url = f"https://www.operabale.gov.tr/eser/{seo}" if seo else "https://www.operabale.gov.tr/program"
        sahne = _clean(it.get("sahneAdi")) or city_cfg["name"]
        grup = _clean(it.get("eserAnaGrupAdi"))
        konu = _clean(it.get("eserKonu"))
        body = f"{f'Kategori: {grup}. ' if grup else ''}{konu or f'{title} — {sahne}.'}"
        afisler = it.get("afisler") or []
        img = afisler[0] if isinstance(afisler, list) and afisler and isinstance(afisler[0], str) else None
        day_tag = start_dt.astimezone(TR_TZ).strftime("%Y-%m-%d-%H%M")
        ev = _build_event(
            source="official_api",
            business_key="official_culture",
            city_id=source_cfg["city_id"],
            city_cfg=city_cfg,
            institution=inst,
            title=title,
            body=body,
            start_utc=start_dt,
            end_utc=None,
            source_url=f"{ev_url}#{day_tag}",
            location_name=sahne,
            price_type="paid",
            price_text="Bilet bilgisi operabale.gov.tr'de",
            image_url=img,
            ticket_url=ev_url,
            now_utc=now_utc,
        )
        if ev:
            results.append(ev)
    return results


def parse_balcova_api(
    payload: dict[str, Any],
    source_cfg: dict[str, Any],
    city_cfg: dict[str, Any],
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    items = payload.get("data") if isinstance(payload, dict) else []
    if not isinstance(items, list):
        return []
    results: list[SyncedEvent] = []
    inst = source_cfg["institution"]
    base = "https://www.balcova.bel.tr"

    for it in items:
        if not isinstance(it, dict):
            continue
        title = _clean(it.get("title"))
        if not title or is_past_tense_or_non_event(title):
            continue
        start_dt = _parse_iso_dt(it.get("startDate"))
        end_dt = _parse_iso_dt(it.get("endDate"))
        if start_dt is None:
            continue
        # Saat bilgisi varsa uygula
        time_raw = _clean(it.get("time"))
        tm = re.match(r"^(\d{1,2})[:.](\d{2})$", time_raw)
        if tm:
            tr_s = start_dt.astimezone(TR_TZ).replace(hour=int(tm.group(1)), minute=int(tm.group(2)))
            start_dt = tr_s.astimezone(UTC_TZ)
        if end_dt and end_dt <= start_dt:
            end_dt = None

        slug = _clean(it.get("slug"))
        ev_url = f"{base}/etkinlikler/{slug}" if slug else f"{base}/etkinlikler#{it.get('_id')}"
        raw_desc = it.get("content") or it.get("description") or ""
        desc_plain = _clean(BeautifulSoup(str(raw_desc), "html.parser").get_text(" ")) if raw_desc else ""
        img = it.get("image")
        if isinstance(img, str) and img.startswith("/"):
            img = urllib.parse.urljoin(base, img)
        p_type, p_text = detect_price_info(
            f"{title} {desc_plain}",
            is_free_flag=it.get("isFree") if isinstance(it.get("isFree"), bool) else None,
            default_municipal_free=True,
        )
        ev = _build_event(
            source="official_api",
            business_key="official_culture",
            city_id=source_cfg["city_id"],
            city_cfg=city_cfg,
            institution=inst,
            title=title,
            body=desc_plain,
            start_utc=start_dt,
            end_utc=end_dt,
            source_url=ev_url,
            location_name=_clean(it.get("location")) or "Balçova",
            district_hint="Balçova",
            price_type=p_type,
            price_text=p_text,
            image_url=img if isinstance(img, str) else None,
            now_utc=now_utc,
        )
        if ev:
            results.append(ev)
    return results


def parse_selcuk_api(
    items: list[dict[str, Any]],
    source_cfg: dict[str, Any],
    city_cfg: dict[str, Any],
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    results: list[SyncedEvent] = []
    inst = source_cfg["institution"]
    base = "https://www.selcuk.bel.tr"

    for it in items:
        if not isinstance(it, dict):
            continue
        title = _clean(it.get("title"))
        if not title or is_past_tense_or_non_event(title):
            continue
        date_text = f"{it.get('eventDay') or ''} {it.get('eventMonth') or ''} {it.get('eventYear') or ''} {it.get('eventTime') or ''}"
        parsed = parse_turkish_date_range(date_text, now_utc=now_utc)
        if parsed is None:
            continue
        raw_link = (it.get("link") or "").strip()
        ev_url = urllib.parse.urljoin(base, raw_link) if raw_link else f"{base}/etkinlikler#{urllib.parse.quote(title)}"
        img = it.get("image")
        if isinstance(img, str) and img.startswith("/"):
            img = urllib.parse.urljoin(base, img)
        ev = _build_event(
            source="official_api",
            business_key="official_culture",
            city_id=source_cfg["city_id"],
            city_cfg=city_cfg,
            institution=inst,
            title=title,
            body=f"{_clean(it.get('eventType'))}: {title} — {_clean(it.get('location')) or 'Selçuk'}.",
            start_utc=parsed[0],
            end_utc=parsed[1],
            source_url=ev_url,
            location_name=_clean(it.get("location")) or "Selçuk",
            district_hint="Selçuk",
            price_type="free",
            price_text="Ücretsiz / Detay kaynak sitede",
            image_url=img if isinstance(img, str) else None,
            now_utc=now_utc,
        )
        if ev:
            results.append(ev)
    return results


def parse_tribe_events_api(
    payload: dict[str, Any],
    source_cfg: dict[str, Any],
    city_cfg: dict[str, Any],
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    """WordPress The Events Calendar (Tribe Events v1 REST API)."""
    items = payload.get("events") if isinstance(payload, dict) else []
    if not isinstance(items, list):
        return []
    results: list[SyncedEvent] = []
    inst = source_cfg["institution"]
    default_free = source_cfg.get("default_price_type", "free") != "paid"

    for it in items:
        if not isinstance(it, dict):
            continue
        title = _clean(it.get("title"))
        if not title or is_past_tense_or_non_event(title):
            continue
        start_dt = _parse_iso_dt(it.get("start_date"))
        end_dt = _parse_iso_dt(it.get("end_date"))
        if start_dt is None:
            continue
        ev_url = (it.get("url") or "").strip() or source_cfg.get("site_url", "")
        raw_desc = it.get("description") or ""
        desc_plain = _clean(BeautifulSoup(str(raw_desc), "html.parser").get_text(" ")) if raw_desc else ""
        venue = it.get("venue") if isinstance(it.get("venue"), dict) else {}
        loc = _clean(venue.get("venue") or venue.get("address")) or source_cfg.get("district") or city_cfg["name"]
        img = it.get("image")
        img_url = img.get("url") if isinstance(img, dict) else (img if isinstance(img, str) else None)
        p_type, p_text = detect_price_info(
            f"{title} {desc_plain}",
            price_value=it.get("cost"),
            default_municipal_free=default_free,
        )
        ev = _build_event(
            source="official_api",
            business_key="official_culture",
            city_id=source_cfg["city_id"],
            city_cfg=city_cfg,
            institution=inst,
            title=title,
            body=desc_plain[:800],
            start_utc=start_dt,
            end_utc=end_dt,
            source_url=ev_url,
            location_name=loc,
            district_hint=source_cfg.get("district"),
            price_type=p_type,
            price_text=p_text,
            image_url=img_url,
            ticket_url=ev_url if p_type == "paid" else None,
            now_utc=now_utc,
        )
        if ev:
            results.append(ev)
    return results


def parse_gebze_json(
    items: list[dict[str, Any]],
    source_cfg: dict[str, Any],
    city_cfg: dict[str, Any],
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    results: list[SyncedEvent] = []
    inst = source_cfg["institution"]
    base = "https://www.gebze.bel.tr/"

    for it in items:
        if not isinstance(it, dict):
            continue
        title = _clean(it.get("baslik"))
        if not title or is_past_tense_or_non_event(title):
            continue
        tarih = _clean(it.get("tarih"))
        saat = _clean(it.get("saat")) or "19:00"
        if not re.match(r"^\d{4}-\d{2}-\d{2}$", tarih):
            continue
        start_dt = _parse_iso_dt(f"{tarih}T{saat[:5]}:00")
        if start_dt is None:
            continue
        raw_url = (it.get("url") or "").strip()
        ev_url = urllib.parse.urljoin(base, raw_url) if raw_url else f"{base}etkinlik.html#gebze-{it.get('id')}"
        img = (it.get("resim") or "").strip()
        img_url = urllib.parse.urljoin(base, img) if img else None
        kat = _clean(it.get("kategori"))
        aciklama = _clean(it.get("aciklama"))
        body = f"{f'Kategori: {kat}. ' if kat else ''}{aciklama or title}"
        ev = _build_event(
            source="official_api",
            business_key="official_culture",
            city_id=source_cfg["city_id"],
            city_cfg=city_cfg,
            institution=inst,
            title=title,
            body=body,
            start_utc=start_dt,
            end_utc=None,
            source_url=ev_url,
            location_name=_clean(it.get("konum")) or "Gebze",
            district_hint="Gebze",
            price_type="free",
            price_text="Ücretsiz / Detay kaynak sitede",
            image_url=img_url,
            now_utc=now_utc,
        )
        if ev:
            results.append(ev)
    return results


def parse_kocaeli_muze_api(
    payload: dict[str, Any],
    source_cfg: dict[str, Any],
    city_cfg: dict[str, Any],
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    items = ((payload.get("model") or {}).get("list")) if isinstance(payload, dict) else []
    if not isinstance(items, list):
        return []
    results: list[SyncedEvent] = []
    inst = source_cfg["institution"]
    site_url = source_cfg.get("site_url", "https://www.kocaelimuze.com/etkinlikler/")

    for it in items:
        if not isinstance(it, dict):
            continue
        title = _clean(it.get("atolyeAdi"))
        if not title or is_past_tense_or_non_event(title):
            continue
        acilis = str(it.get("acilisTarihi") or "").strip()[:10]
        if not re.match(r"^\d{4}-\d{2}-\d{2}$", acilis):
            continue
        b_saat = _clean(it.get("baslangicSaati")) or "10:00"
        e_saat = _clean(it.get("bitisSaati"))
        start_dt = _parse_iso_dt(f"{acilis}T{b_saat[:5]}:00")
        end_dt = _parse_iso_dt(f"{acilis}T{e_saat[:5]}:00") if e_saat else None
        if start_dt is None:
            continue
        muze = _clean(it.get("muzeAdi")) or "Kocaeli Müzeleri"
        ev = _build_event(
            source="official_api",
            business_key="official_culture",
            city_id=source_cfg["city_id"],
            city_cfg=city_cfg,
            institution=inst,
            title=title,
            body=f"{muze} atölye ve etkinlik programı.",
            start_utc=start_dt,
            end_utc=end_dt,
            source_url=f"{site_url}#kmuze-{it.get('etkinlikId') or urllib.parse.quote(title)}",
            location_name=muze,
            district_hint="İzmit",
            price_type="free",
            price_text="Ücretsiz / Detay kaynak sitede",
            image_url=it.get("etkinlikGorseliUrl"),
            now_utc=now_utc,
        )
        if ev:
            results.append(ev)
    return results


def parse_denizli_api(
    payload: dict[str, Any],
    source_cfg: dict[str, Any],
    city_cfg: dict[str, Any],
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    """Denizli Büyükşehir Belediyesi web1 içerik API'si (X-Api-Key)."""
    items = payload.get("items") if isinstance(payload, dict) else []
    if not isinstance(items, list):
        return []
    results: list[SyncedEvent] = []
    inst = source_cfg["institution"]
    base = "https://www.denizli.bel.tr"

    for it in items:
        if not isinstance(it, dict):
            continue
        title = _clean(it.get("baslik") or it.get("title"))
        if not title or is_past_tense_or_non_event(title):
            continue

        ayarlar_raw = it.get("ayarlarJson")
        ayarlar: dict[str, Any] = {}
        if isinstance(ayarlar_raw, dict):
            ayarlar = ayarlar_raw
        elif isinstance(ayarlar_raw, str) and ayarlar_raw.strip().startswith("{"):
            try:
                parsed_json = json.loads(ayarlar_raw)
                if isinstance(parsed_json, dict):
                    ayarlar = parsed_json
            except Exception:
                pass

        ozet = _clean(it.get("ozet"))
        raw_body = it.get("icerikMetni") or it.get("icerik") or ""
        body_plain = _clean(BeautifulSoup(str(raw_body), "html.parser").get_text(" ")) if raw_body else ""
        full_body = f"{ozet} {body_plain}".strip() or title

        start_dt = (
            _parse_iso_dt(ayarlar.get("baslangicTarihi") or ayarlar.get("tarih") or it.get("etkinlikTarihi"))
        )
        end_dt = _parse_iso_dt(ayarlar.get("bitisTarihi"))
        if start_dt is not None:
            saat_raw = _clean(ayarlar.get("saat"))
            tm = re.match(r"^(\d{1,2})[:.](\d{2})$", saat_raw)
            if tm:
                start_dt = start_dt.astimezone(TR_TZ).replace(
                    hour=int(tm.group(1)), minute=int(tm.group(2))
                ).astimezone(UTC_TZ)
        else:
            ayarlar_text = " ".join(str(v) for v in ayarlar.values() if isinstance(v, (str, int, float)))
            parsed = parse_turkish_date_range(
                f"{title} {ayarlar_text} {full_body[:1000]}", now_utc=now_utc
            )
            if parsed is None:
                continue
            start_dt, end_dt = parsed

        slug = _clean(it.get("slug"))
        ev_url = f"{base}/etkinlikler/{slug}" if slug else f"{base}/etkinlikler#denizli-{it.get('id')}"
        loc = (
            _clean(ayarlar.get("yer") or ayarlar.get("mekan") or ayarlar.get("konum"))
            or city_cfg["name"]
        )

        img_url: str | None = None
        medyalar = it.get("medyalar")
        if isinstance(medyalar, list) and medyalar:
            first_m = medyalar[0]
            if isinstance(first_m, dict):
                cand = first_m.get("url") or first_m.get("dosyaYolu") or first_m.get("resimUrl")
                if isinstance(cand, str) and cand.strip():
                    img_url = urllib.parse.urljoin(base, cand.strip())
            elif isinstance(first_m, str) and first_m.strip():
                img_url = urllib.parse.urljoin(base, first_m.strip())
        elif isinstance(it.get("resimUrl"), str) and it["resimUrl"].strip():
            img_url = urllib.parse.urljoin(base, it["resimUrl"].strip())

        p_type, p_text = detect_price_info(f"{title} {full_body[:600]}", default_municipal_free=True)
        ev = _build_event(
            source="official_api",
            business_key="official_culture",
            city_id=source_cfg["city_id"],
            city_cfg=city_cfg,
            institution=inst,
            title=title,
            body=full_body[:800],
            start_utc=start_dt,
            end_utc=end_dt,
            source_url=ev_url,
            location_name=loc,
            price_type=p_type,
            price_text=p_text,
            image_url=img_url,
            now_utc=now_utc,
        )
        if ev:
            results.append(ev)
    return results


_MEZITLI_EVENT_KEYWORDS = (
    "etkinlik",
    "kultur",
    "kültür",
    "sanat",
    "konser",
    "tiyatro",
    "sergi",
    "festival",
    "atolye",
    "atölye",
    "gosteri",
    "gösteri",
    "turnuva",
    "senlik",
    "şenlik",
    "sinema",
    "soylesi",
    "söyleşi",
    "panel",
    "seminer",
    "spor",
)


def parse_mezitli_api(
    items: list[dict[str, Any]],
    source_cfg: dict[str, Any],
    city_cfg: dict[str, Any],
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    """Mezitli Belediyesi /api/post JSON akışı (etkinlik/kültür filtresi ile)."""
    now = now_utc or dt.datetime.now(UTC_TZ)
    results: list[SyncedEvent] = []
    inst = source_cfg["institution"]
    base = "https://www.mezitli.bel.tr"

    for it in items:
        if not isinstance(it, dict):
            continue
        if it.get("is_published") is False:
            continue
        title = _clean(it.get("title"))
        if not title or is_past_tense_or_non_event(title):
            continue

        cat_raw = it.get("category")
        if isinstance(cat_raw, dict):
            cat_str = _clean(cat_raw.get("name") or cat_raw.get("title") or cat_raw.get("slug")).lower()
        else:
            cat_str = _clean(str(cat_raw or "")).lower()

        title_l = title.lower()
        if not any(kw in cat_str or kw in title_l for kw in _MEZITLI_EVENT_KEYWORDS):
            continue

        raw_content = it.get("content") or ""
        body_plain = _clean(BeautifulSoup(str(raw_content), "html.parser").get_text(" ")) if raw_content else ""

        parsed = parse_turkish_date_range(f"{title} {body_plain[:1000]}", now_utc=now)
        if parsed is None:
            continue
        start_dt, end_dt = parsed

        created_dt = _parse_iso_dt(it.get("created_at") or it.get("updated_at"))
        if created_dt and created_dt < now - dt.timedelta(days=45):
            if not re.search(r"\b202[6-9]\b", f"{title} {body_plain[:800]}"):
                continue

        slug = _clean(it.get("slug"))
        ev_url = f"{base}/{slug.lstrip('/')}" if slug else f"{base}/#mezitli-{it.get('id')}"
        cover = it.get("cover_image")
        img_url = urllib.parse.urljoin(base, cover.strip()) if isinstance(cover, str) and cover.strip() else None

        p_type, p_text = detect_price_info(f"{title} {body_plain[:600]}", default_municipal_free=True)
        ev = _build_event(
            source="official_api",
            business_key="official_culture",
            city_id=source_cfg["city_id"],
            city_cfg=city_cfg,
            institution=inst,
            title=title,
            body=body_plain[:800] or title,
            start_utc=start_dt,
            end_utc=end_dt,
            source_url=ev_url,
            location_name="Mezitli",
            district_hint="Mezitli",
            price_type=p_type,
            price_text=p_text,
            image_url=img_url,
            now_utc=now,
        )
        if ev:
            results.append(ev)
    return results


def parse_balikesir_api(
    payload: dict[str, Any],
    source_cfg: dict[str, Any],
    city_cfg: dict[str, Any],
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    """Balıkesir Büyükşehir Belediyesi Etkinlik Portali (/api/v1/events)."""
    if isinstance(payload, dict):
        data = payload.get("data")
        if isinstance(data, dict):
            items = data.get("events") or []
        elif isinstance(data, list):
            items = data
        else:
            items = payload.get("events") or []
    elif isinstance(payload, list):
        items = payload
    else:
        items = []

    if not isinstance(items, list):
        return []

    results: list[SyncedEvent] = []
    inst = source_cfg["institution"]
    base = "https://etkinlik.balikesir.bel.tr"

    for it in items:
        if not isinstance(it, dict):
            continue
        status = _clean(it.get("status")).lower()
        if status and status not in {"active", "published", "upcoming"}:
            continue
        title = _clean(it.get("event_title") or it.get("title"))
        if not title or is_past_tense_or_non_event(title):
            continue

        start_dt = _parse_iso_dt(it.get("start_date"))
        end_dt = _parse_iso_dt(it.get("end_date"))
        raw_desc = it.get("description") or ""
        desc_plain = _clean(BeautifulSoup(str(raw_desc), "html.parser").get_text(" ")) if raw_desc else ""
        if start_dt is None:
            parsed = parse_turkish_date_range(f"{title} {desc_plain[:800]}", now_utc=now_utc)
            if parsed is None:
                continue
            start_dt, end_dt = parsed

        slug = _clean(it.get("slug"))
        ev_id = it.get("event_id") or it.get("id")
        ev_url = f"{base}/etkinlikler/{slug}" if slug else f"{base}/etkinlikler#balikesir-{ev_id}"
        district = _clean(it.get("district")) or None
        loc = (
            _clean(it.get("venue") or it.get("location") or it.get("address"))
            or district
            or city_cfg["name"]
        )
        img = it.get("cover_image") or it.get("image_url") or it.get("image")
        img_url = urllib.parse.urljoin(base, img.strip()) if isinstance(img, str) and img.strip() else None

        is_free_flag = it.get("is_free") if isinstance(it.get("is_free"), bool) else None
        p_type, p_text = detect_price_info(
            f"{title} {desc_plain[:600]}",
            is_free_flag=is_free_flag,
            default_municipal_free=True,
        )
        ev = _build_event(
            source="official_api",
            business_key="official_culture",
            city_id=source_cfg["city_id"],
            city_cfg=city_cfg,
            institution=inst,
            title=title,
            body=desc_plain[:800] or title,
            start_utc=start_dt,
            end_utc=end_dt,
            source_url=ev_url,
            location_name=loc,
            district_hint=district,
            price_type=p_type,
            price_text=p_text,
            image_url=img_url,
            now_utc=now_utc,
        )
        if ev:
            results.append(ev)
    return results


def parse_serdivan_strapi(
    payload: dict[str, Any],
    source_cfg: dict[str, Any],
    city_cfg: dict[str, Any],
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    """Serdivan Belediyesi Strapi v4/v5 etkinlik API'si."""
    items = payload.get("data") if isinstance(payload, dict) else []
    if not isinstance(items, list):
        return []
    results: list[SyncedEvent] = []
    inst = source_cfg["institution"]
    base = "https://www.serdivan.bel.tr"

    for row in items:
        if not isinstance(row, dict):
            continue
        attrs = row.get("attributes") if isinstance(row.get("attributes"), dict) else row
        title = _clean(attrs.get("adi") or attrs.get("baslik") or attrs.get("title") or attrs.get("name"))
        if not title or is_past_tense_or_non_event(title):
            continue

        raw_body = attrs.get("icerik") or attrs.get("aciklama") or attrs.get("description") or attrs.get("content") or ""
        body_plain = _clean(BeautifulSoup(str(raw_body), "html.parser").get_text(" ")) if raw_body else ""

        start_dt = _parse_iso_dt(
            attrs.get("baslangic_tarihi")
            or attrs.get("baslangicTarihi")
            or attrs.get("start_date")
            or attrs.get("startDate")
            or attrs.get("tarih")
            or attrs.get("create")
        )
        end_dt = _parse_iso_dt(
            attrs.get("bitis_tarihi")
            or attrs.get("bitisTarihi")
            or attrs.get("end_date")
            or attrs.get("endDate")
        )
        if start_dt is None:
            parsed = parse_turkish_date_range(f"{title} {body_plain[:800]}", now_utc=now_utc)
            if parsed is None:
                continue
            start_dt, end_dt = parsed

        raw_url = _clean(attrs.get("url") or attrs.get("slug"))
        if raw_url:
            ev_url = raw_url if raw_url.startswith("http") else urllib.parse.urljoin(f"{base}/etkinlik-takvimi/", raw_url)
        else:
            ev_url = f"{base}/etkinlik-takvimi#serdivan-{row.get('id') or urllib.parse.quote(title)}"

        img_url: str | None = None
        for mkey in ("gorsel", "resim", "image", "cover"):
            media = attrs.get(mkey)
            if isinstance(media, dict):
                m_data = media.get("data")
                if isinstance(m_data, dict):
                    m_url = (m_data.get("attributes") or m_data).get("url")
                else:
                    m_url = media.get("url")
                if isinstance(m_url, str) and m_url.strip():
                    img_url = urllib.parse.urljoin(base, m_url.strip())
                    break
            elif isinstance(media, str) and media.strip():
                img_url = urllib.parse.urljoin(base, media.strip())
                break

        loc = _clean(attrs.get("yer") or attrs.get("konum") or attrs.get("location") or attrs.get("mekan")) or "Serdivan"
        p_type, p_text = detect_price_info(f"{title} {body_plain[:600]}", default_municipal_free=True)
        ev = _build_event(
            source="official_api",
            business_key="official_culture",
            city_id=source_cfg["city_id"],
            city_cfg=city_cfg,
            institution=inst,
            title=title,
            body=body_plain[:800] or title,
            start_utc=start_dt,
            end_utc=end_dt,
            source_url=ev_url,
            location_name=loc,
            district_hint="Serdivan",
            price_type=p_type,
            price_text=p_text,
            image_url=img_url,
            now_utc=now_utc,
        )
        if ev:
            results.append(ev)
    return results


def parse_ilkadim_api(
    payload: dict[str, Any],
    source_cfg: dict[str, Any],
    city_cfg: dict[str, Any],
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    """İlkadım Belediyesi (Samsun) Django paginate new-event API'si."""
    items = payload.get("results") if isinstance(payload, dict) else []
    if not isinstance(items, list):
        return []
    results: list[SyncedEvent] = []
    inst = source_cfg["institution"]
    base = "https://www.ilkadim.bel.tr"

    for it in items:
        if not isinstance(it, dict):
            continue
        title = _clean(it.get("title") or it.get("name"))
        if not title or is_past_tense_or_non_event(title):
            continue

        raw_content = it.get("content") or it.get("description") or ""
        body_plain = _clean(BeautifulSoup(str(raw_content), "html.parser").get_text(" ")) if raw_content else ""

        start_dt = _parse_iso_dt(it.get("start_date") or it.get("event_date") or it.get("date"))
        end_dt = _parse_iso_dt(it.get("end_date"))
        if start_dt is None:
            parsed = parse_turkish_date_range(f"{title} {body_plain[:1000]}", now_utc=now_utc)
            if parsed is None:
                continue
            start_dt, end_dt = parsed

        slug = _clean(it.get("slug"))
        ev_url = f"{base}/etkinlikler/{slug}" if slug else f"{base}/etkinlikler#ilkadim-{it.get('id')}"
        img = it.get("image") or it.get("cover_image") or it.get("thumbnail")
        img_url = urllib.parse.urljoin(base, img.strip()) if isinstance(img, str) and img.strip() else None
        loc = _clean(it.get("location") or it.get("venue")) or "İlkadım"

        p_type, p_text = detect_price_info(f"{title} {body_plain[:600]}", default_municipal_free=True)
        ev = _build_event(
            source="official_api",
            business_key="official_culture",
            city_id=source_cfg["city_id"],
            city_cfg=city_cfg,
            institution=inst,
            title=title,
            body=body_plain[:800] or title,
            start_utc=start_dt,
            end_utc=end_dt,
            source_url=ev_url,
            location_name=loc,
            district_hint="İlkadım",
            price_type=p_type,
            price_text=p_text,
            image_url=img_url,
            now_utc=now_utc,
        )
        if ev:
            results.append(ev)
    return results


def parse_baun_api(
    payload: dict[str, Any],
    source_cfg: dict[str, Any],
    city_cfg: dict[str, Any],
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    """Balıkesir Üniversitesi (BAÜN) form-api etkinlik JSON adaptörü."""
    items = payload.get("data") if isinstance(payload, dict) else []
    if not isinstance(items, list):
        return []
    results: list[SyncedEvent] = []
    inst = source_cfg["institution"]
    site_url = source_cfg.get("site_url", "https://www.balikesir.edu.tr/tr/etkinlikler").rstrip("/")

    for it in items:
        if not isinstance(it, dict):
            continue
        title = _clean(it.get("Name") or it.get("name") or it.get("title"))
        if len(title) < 4 or is_past_tense_or_non_event(title):
            continue
        start_dt = _parse_iso_dt(it.get("StartDatetime") or it.get("start_date"))
        end_dt = _parse_iso_dt(it.get("EndDatetime") or it.get("end_date"))
        if start_dt is None:
            continue

        raw_desc = it.get("Description") or ""
        desc_plain = _clean(BeautifulSoup(str(raw_desc), "html.parser").get_text(" ")) if raw_desc else ""
        place = _clean(it.get("EventPlace") or it.get("Unit")) or city_cfg["name"]
        ev_id = it.get("ID") or it.get("id") or urllib.parse.quote(title[:40])
        ev_url = f"{site_url}#baun-{ev_id}"

        img_raw = _clean(it.get("ImagePath"))
        img_url = (
            img_raw
            if img_raw.startswith(("http://", "https://"))
            else (urllib.parse.urljoin("https://form-api.balikesir.edu.tr/", img_raw) if img_raw else None)
        )

        p_type, p_text = detect_price_info(f"{title} {desc_plain[:600]}", default_municipal_free=True)
        ev = _build_event(
            source="official_api",
            business_key="official_culture",
            city_id=source_cfg["city_id"],
            city_cfg=city_cfg,
            institution=inst,
            title=title,
            body=desc_plain[:800] or f"{title} — {place}.",
            start_utc=start_dt,
            end_utc=end_dt,
            source_url=ev_url,
            location_name=place,
            price_type=p_type,
            price_text=p_text,
            image_url=img_url,
            now_utc=now_utc,
        )
        if ev:
            results.append(ev)
    return results


def parse_agri_etas(
    html_text: str,
    source_cfg: dict[str, Any],
    city_cfg: dict[str, Any],
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    """Ağrı İbrahim Çeçen Üniversitesi ETAS gömülü FullCalendar JSON adaptörü."""
    if not html_text:
        return []
    now = now_utc or dt.datetime.now(UTC_TZ)
    inst = source_cfg["institution"]
    base_url = source_cfg.get("site_url") or source_cfg["url"]
    results: list[SyncedEvent] = []
    seen: set[str] = set()

    for m in re.finditer(r'\{"title"\s*:\s*"[^"]+?".{0,600}?"start"\s*:\s*"20\d{2}-\d{2}-\d{2}[^"]*"[^}]*\}', html_text):
        raw_obj = m.group(0)
        # İç içe extendedProps varsa kapanış süslü parantezini dengele
        if raw_obj.count("{") > raw_obj.count("}"):
            end_idx = m.end()
            close_idx = html_text.find("}", end_idx)
            if close_idx != -1 and close_idx - end_idx < 300:
                raw_obj = html_text[m.start():close_idx + 1]
        try:
            obj = json.loads(raw_obj)
        except json.JSONDecodeError:
            continue
        if not isinstance(obj, dict):
            continue

        title = _clean(obj.get("title"))
        desc = _clean(obj.get("description"))
        if len(title) < 4 or is_past_tense_or_non_event(title, desc):
            continue

        start_raw = _clean(obj.get("start"))
        end_raw = _clean(obj.get("end"))
        start_dt = _parse_iso_dt(start_raw)
        if start_dt is None:
            continue
        # Saat açıklamadaysa (ör. "Saat: 14:00") uygula
        tm = re.search(r"saat\s*[:\-]?\s*([01]?\d|2[0-3])[:.]([0-5]\d)", desc, re.I)
        if tm:
            start_dt = start_dt.astimezone(TR_TZ).replace(
                hour=int(tm.group(1)), minute=int(tm.group(2))
            ).astimezone(UTC_TZ)
        end_dt = _parse_iso_dt(end_raw)
        if end_dt and end_dt > start_dt and len(end_raw) == 10:
            end_dt = end_dt - dt.timedelta(minutes=1)

        raw_u = _clean(obj.get("url"))
        if raw_u and raw_u not in {"#", "javascript:void(0)"}:
            ev_url = urllib.parse.urljoin(base_url, raw_u)
        else:
            slug = re.sub(r"[^a-z0-9]+", "-", _tr_lower(title)).strip("-")[:45]
            ev_url = f"{base_url.split('#')[0]}#etas-{start_raw[:10]}-{slug}"
        if ev_url in seen:
            continue

        p_type, p_text = detect_price_info(f"{title} {desc}", default_municipal_free=True)
        ev = _build_event(
            source="official_api",
            business_key="official_culture",
            city_id=source_cfg["city_id"],
            city_cfg=city_cfg,
            institution=inst,
            title=title,
            body=desc[:700] or f"{title} — {inst}.",
            start_utc=start_dt,
            end_utc=end_dt,
            source_url=ev_url,
            location_name=city_cfg["name"],
            price_type=p_type,
            price_text=p_text,
            now_utc=now,
        )
        if ev:
            seen.add(ev_url)
            results.append(ev)
    return results


def parse_ssr_detail_page(
    html_text: str,
    detail_url: str,
    fallback_title: str,
    source_cfg: dict[str, Any],
    city_cfg: dict[str, Any],
    *,
    now_utc: dt.datetime | None = None,
) -> SyncedEvent | None:
    """
    Liste sayfasında tarih taşımayan üniversite/belediye portalları (KMÜ popup,
    DPÜ, Muş Alparslan, Niğde OHÜ, Kastamonu vb.) için tek detay sayfasından
    başlık, tarih aralığı ve mekân çıkarır.
    """
    if not html_text or len(html_text) < 200:
        return None
    soup = BeautifulSoup(html_text[:300000], "html.parser")
    for tag in soup.select("script, style, nav, footer, header"):
        tag.decompose()

    main = soup.find("main") or soup.find("article") or soup.body or soup
    h1 = main.find(["h1", "h2", "h3"])
    h_title = _clean(h1.get_text(" ")) if h1 else ""
    title = h_title if len(h_title) >= 5 and "{{" not in h_title else _clean(fallback_title)
    if len(title) < 4 or "{{" in title or is_past_tense_or_non_event(title):
        return None

    page_text = _clean(main.get_text(" "))
    if is_past_tense_or_non_event(title, page_text[:300]):
        return None

    parsed = parse_turkish_date_range(f"{title} {page_text[:1500]}", now_utc=now_utc)
    if parsed is None:
        return None
    start_dt, end_dt = parsed

    loc = _extract_card_location(main, page_text[:1200], city_cfg["name"])
    img_url = _extract_card_image(main, detail_url)
    default_free = source_cfg.get("default_price_type", "free") != "paid"
    p_type, p_text = detect_price_info(f"{title} {page_text[:800]}", default_municipal_free=default_free)
    return _build_event(
        source="official_ssr",
        business_key="official_culture",
        city_id=source_cfg["city_id"],
        city_cfg=city_cfg,
        institution=source_cfg["institution"],
        title=title,
        body=page_text[:700] or title,
        start_utc=start_dt,
        end_utc=end_dt,
        source_url=detail_url,
        location_name=loc,
        district_hint=source_cfg.get("district"),
        price_type=p_type,
        price_text=p_text,
        image_url=img_url,
        ticket_url=detail_url if p_type == "paid" else None,
        now_utc=now_utc,
    )


_OFFICIAL_BROWSER_UA = (
    "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 "
    "(KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36"
)


def _worker_session(base_session: requests.Session) -> requests.Session:
    s = requests.Session()
    s.headers.update(dict(base_session.headers))
    s.headers["User-Agent"] = _OFFICIAL_BROWSER_UA
    s.headers.setdefault("Accept-Language", "tr-TR,tr;q=0.9")
    return s


def fetch_official_api_events(
    session: requests.Session,
    city_id: str,
    city_cfg: dict[str, Any],
    *,
    config: dict[str, Any] | None = None,
    now_utc: dt.datetime | None = None,
    telemetry: list[dict[str, Any]] | None = None,
) -> list[SyncedEvent]:
    from concurrent.futures import ThreadPoolExecutor

    cfg = config or load_official_sources_config()
    city_sources = [
        s for s in (cfg.get("sources") or [])
        if s.get("city_id") == city_id and s.get("adapter") in API_ADAPTERS
    ]
    lock = threading.Lock()

    def _run(src_cfg: dict[str, Any]) -> list[SyncedEvent]:
        s = _worker_session(session)
        err_msg: str | None = None
        chunk: list[SyncedEvent] = []
        try:
            chunk = _fetch_single_api_source(s, src_cfg, city_cfg, now_utc=now_utc)
            return chunk
        except Exception as exc:
            err_msg = str(exc)[:300]
            return []
        finally:
            s.close()
            if telemetry is not None:
                with lock:
                    telemetry.append(
                        {
                            "source_key": f"official:{src_cfg['id']}",
                            "source_group": "official_api",
                            "display_name": src_cfg.get("institution") or src_cfg["id"],
                            "city_id": city_id,
                            "source_url": src_cfg.get("api_url") or src_cfg.get("url"),
                            "fetched": len(chunk),
                            "error": err_msg,
                            "scope": "city",
                        }
                    )

    results: list[SyncedEvent] = []
    if len(city_sources) == 1:
        results.extend(_run(city_sources[0]))
    elif len(city_sources) > 1:
        with ThreadPoolExecutor(max_workers=min(5, len(city_sources))) as pool:
            for chunk in pool.map(_run, city_sources):
                results.extend(chunk)

    # Ulusal tek geçişli önbellekli kaynaklar (81 il: TAF Yol Koşuları + TÜYAP Fuarları)
    taf_cfg = cfg.get("taf") or {}
    if taf_cfg.get("enabled", False):
        taf_url = taf_cfg.get("url", "https://kosu.taf.org.tr/")
        taf_events = fetch_official_taf_events(session, city_id, city_cfg, config=cfg, now_utc=now_utc)
        results.extend(taf_events)
        if telemetry is not None:
            telemetry.append(
                {
                    "source_key": "official:taf_kosu",
                    "source_group": "nationwide",
                    "display_name": "Türkiye Atletizm Federasyonu (TAF Yol Koşuları)",
                    "city_id": None,
                    "source_url": taf_url,
                    "fetched": len(taf_events),
                    "error": _TAF_HTML_ERRORS.get(taf_url),
                    "scope": "nationwide",
                }
            )

    tuyap_cfg = cfg.get("tuyap") or {}
    if tuyap_cfg.get("enabled", False):
        tuyap_url = tuyap_cfg.get("url", "https://tuyap.com.tr/fuar-takvimi")
        tuyap_events = fetch_official_tuyap_events(session, city_id, city_cfg, config=cfg, now_utc=now_utc)
        results.extend(tuyap_events)
        if telemetry is not None:
            telemetry.append(
                {
                    "source_key": "official:tuyap_fairs",
                    "source_group": "nationwide",
                    "display_name": "TÜYAP Fuar Takvimi (Tüm Türkiye)",
                    "city_id": None,
                    "source_url": tuyap_url,
                    "fetched": len(tuyap_events),
                    "error": _TUYAP_HTML_ERRORS.get(tuyap_url),
                    "scope": "nationwide",
                }
            )

    # Paket 2 ulusal çok-şehir kaynakları (GSB E-Genç, 6 Spor Federasyonu, Devlet Tiyatroları)
    import national_adapters as na

    results.extend(
        na.fetch_all_national_events(
            session,
            city_id,
            city_cfg,
            config=cfg,
            now_utc=now_utc,
            telemetry=telemetry,
        )
    )
    return results


def fetch_official_ssr_events(
    session: requests.Session,
    city_id: str,
    city_cfg: dict[str, Any],
    *,
    config: dict[str, Any] | None = None,
    now_utc: dt.datetime | None = None,
    telemetry: list[dict[str, Any]] | None = None,
) -> list[SyncedEvent]:
    from concurrent.futures import ThreadPoolExecutor

    cfg = config or load_official_sources_config()
    city_sources = [
        s for s in (cfg.get("sources") or [])
        if s.get("city_id") == city_id and s.get("adapter") in SSR_ADAPTERS
    ]
    if not city_sources:
        return []
    lock = threading.Lock()

    def _run(src_cfg: dict[str, Any]) -> list[SyncedEvent]:
        s = _worker_session(session)
        err_msg: str | None = None
        chunk: list[SyncedEvent] = []
        try:
            verify = bool(src_cfg.get("verify_ssl", True))
            resp = _http_get_soft(
                s,
                src_cfg["url"],
                timeout=(4, 10),
                retries=1,
                verify=verify,
            )
            # Eskişehir gibi ISO-8859-9 sayfaları için apparent_encoding fallback
            if not resp.encoding or resp.encoding.lower() == "iso-8859-1":
                resp.encoding = resp.apparent_encoding or "utf-8"
            parsed = parse_ssr_calendar(resp.text, src_cfg, city_cfg, now_utc=now_utc)
            if parsed or not src_cfg.get("detail_follow"):
                chunk = parsed
                return chunk

            # Liste kartlarında tarih yoksa en güncel N detay sayfasını takip et
            includes = [p.lower() for p in (src_cfg.get("href_include") or [])]
            limit = int(src_cfg.get("detail_limit") or 6)
            soup = BeautifulSoup(resp.text[:650000], "html.parser")
            candidates: list[tuple[str, str]] = []
            seen_d: set[str] = set()
            base_norm = src_cfg["url"].rstrip("/").lower()
            for a in soup.find_all("a", href=True, limit=400):
                raw_h = (a.get("href") or "").strip()
                if not raw_h or raw_h.startswith(("#", "javascript:", "mailto:", "tel:")):
                    continue
                full_u = urllib.parse.urljoin(src_cfg["url"], raw_h)
                low_u = full_u.lower()
                if low_u.rstrip("/") == base_norm or full_u in seen_d:
                    continue
                if includes and not any(inc in low_u for inc in includes):
                    continue
                if any(low_u.endswith(ext) for ext in (".pdf", ".jpg", ".png", ".zip", ".docx")):
                    continue
                seen_d.add(full_u)
                candidates.append((full_u, _clean(a.get_text(" "))))
                if len(candidates) >= limit:
                    break

            detail_events: list[SyncedEvent] = []
            for d_url, d_title in candidates:
                try:
                    d_resp = _http_get_soft(s, d_url, timeout=(4, 7), retries=0, verify=verify)
                    if not d_resp.encoding or d_resp.encoding.lower() == "iso-8859-1":
                        d_resp.encoding = d_resp.apparent_encoding or "utf-8"
                    ev = parse_ssr_detail_page(
                        d_resp.text, d_url, d_title, src_cfg, city_cfg, now_utc=now_utc
                    )
                    if ev:
                        detail_events.append(ev)
                except Exception:
                    continue
            chunk = detail_events
            return chunk
        except Exception as exc:
            err_msg = str(exc)[:300]
            return []
        finally:
            s.close()
            if telemetry is not None:
                with lock:
                    telemetry.append(
                        {
                            "source_key": f"official:{src_cfg['id']}",
                            "source_group": "official_ssr",
                            "display_name": src_cfg.get("institution") or src_cfg["id"],
                            "city_id": city_id,
                            "source_url": src_cfg.get("url"),
                            "fetched": len(chunk),
                            "error": err_msg,
                            "scope": "city",
                        }
                    )

    results: list[SyncedEvent] = []
    if len(city_sources) == 1:
        results.extend(_run(city_sources[0]))
    else:
        with ThreadPoolExecutor(max_workers=min(6, len(city_sources))) as pool:
            for chunk in pool.map(_run, city_sources):
                results.extend(chunk)
    return results


def fetch_official_gsb_events(
    session: requests.Session,
    city_id: str,
    city_cfg: dict[str, Any],
    *,
    config: dict[str, Any] | None = None,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    cfg = config or load_official_sources_config()
    gsb_cfg = cfg.get("gsb") or {}
    if not gsb_cfg.get("enabled", False):
        return []

    overrides = gsb_cfg.get("slug_overrides") or {}
    slug = overrides.get(city_id, city_id)
    template = gsb_cfg.get("url_template", "https://{slug}.gsb.gov.tr/duyurular")
    url = template.format(slug=slug)
    try:
        resp = _http_get_soft(session, url, timeout=(4, 8), retries=1)
        return parse_gsb_duyurular(resp.text, city_id, city_cfg, url, now_utc=now_utc)
    except Exception:
        return []


# ---------------------------------------------------------------------------
# DALGA 4 — 81 İl Türkiye Satranç Federasyonu (TSF) Adaptörü
# ---------------------------------------------------------------------------

TSF_TOURNAMENT_KEYWORDS = (
    "turnuva",
    "şampiyona",
    "sampiyona",
    "birincili",
    "şenlik",
    "senlik",
    "kupa",
    "lig",
    "açık",
    "acik",
    "open",
    "festival",
    "yarışma",
    "yarisma",
    "satranç",
    "satranc",
    "yıldırım",
    "yildirim",
    "hızlı",
    "hizli",
)

TSF_NON_TOURNAMENT_PATTERNS = (
    "antrenör",
    "antrenor",
    "hakem",
    "vize",
    "lisans yenileme",
    "eğitim semineri",
    "egitim semineri",
    "gelişim semineri",
    "gelisim semineri",
    "kurs",
    "toplantı",
    "toplanti",
    "canlı yayın",
    "canli yayin",
    "yarı yıl tatili",
    "yari yil tatili",
    "ara tatil",
    "ramazan bayramı",
    "ramazan bayrami",
    "kurban bayramı",
    "kurban bayrami",
    "sezon başlangıç",
    "sezon baslangic",
    "kayıtları dolmuştur",
    "kayitlari dolmustur",
    "ödül töreni",
    "odul toreni",
    "final sıralama",
    "final siralama",
    "dereceye giren",
    "tebrik ederiz",
)

_TSF_PAID_HINTS = (
    "katkı payı",
    "katki payi",
    "katılım ücreti",
    "katilim ucreti",
    "kayıt ücreti",
    "kayit ucreti",
    "turnuva ücreti",
    "turnuva ucreti",
)

_TSF_NATIONAL_HTML_CACHE: dict[str, str | None] = {}


def _is_tsf_non_tournament(title: str, body: str = "") -> bool:
    t_low = _tr_lower(title)
    combined = f"{t_low} {_tr_lower(body[:260])}"
    if is_past_tense_or_non_event(title, body):
        return True
    if any(p in t_low for p in TSF_NON_TOURNAMENT_PATTERNS):
        return True
    if any(p in combined for p in ("kayıtları dolmuştur", "kayitlari dolmustur", "antrenörlük kurs", "hakem kurs", "hakem seminer", "vize yenileme")):
        return True
    return False


def _extract_tsf_location(body: str, default_loc: str) -> str:
    if not body:
        return default_loc
    explicit = re.search(
        r"(?:turnuva\s+yeri|yarışma\s+yeri|yarisma\s+yeri|etkinlik\s+yeri|yer|salon)\s*[:\-]\s*([^\r\n]{4,95})",
        body,
        re.I,
    )
    if explicit:
        cand = _clean(explicit.group(1))
        cand = re.split(
            r"\s+(?:YÖNERGE|Turnuva|Yarışma|Kayıt|Başvuru|Tarih|Saat|İletişim|Tel|http)\b|(?<!\d)(?<!Prof)(?<!Dr)\.\s+",
            cand,
            maxsplit=1,
            flags=re.I,
        )[0].strip(" .,;:-")
        if cand.count("(") > cand.count(")"):
            cand = cand.rsplit("(", 1)[0].strip(" .,;:-")
        if 3 <= len(cand) <= 85:
            return cand

    venue_m = re.search(
        r"((?:(?:[A-ZÇĞİÖŞÜ0-9][A-Za-zÇĞİÖŞÜçğıöşü0-9.\-']*)\s+){1,5}"
        r"(?:Satranç\s+Salonu|Spor\s+Salonu|Spor\s+Kompleksi|Gençlik\s+Merkezi|Kültür\s+Merkezi|AVM|Alışveriş\s+Merkezi|Spor\s+Kulübü))",
        body,
    )
    if venue_m:
        cand = _clean(venue_m.group(1)).strip(" .,;:-")
        # Öncesindeki tarih / turnuva başlığı artıklarını kırp
        cand = re.sub(
            r"^.*?(?:tarihlerinde|tarihinde|turnuvası|turnuvasi|şampiyonası|sampiyonasi|doldurarak|ilimizde)\s+",
            "",
            cand,
            flags=re.I,
        ).strip(" .,;:-")
        if 4 <= len(cand) <= 85:
            return cand

    return default_loc


_MAJOR_HOST_CITIES = (
    "antalya",
    "istanbul",
    "ankara",
    "izmir",
    "bursa",
    "konya",
    "adana",
    "mersin",
    "gaziantep",
    "samsun",
    "trabzon",
    "eskisehir",
    "kayseri",
    "mugla",
    "denizli",
    "kocaeli",
    "sakarya",
    "tekirdag",
    "balikesir",
    "canakkale",
    "manisa",
    "aydin",
    "hatay",
    "diyarbakir",
    "sanliurfa",
    "malatya",
    "erzurum",
    "van",
    "sivas",
    "çanakkale",
    "eskişehir",
    "şanlıurfa",
    "muğla",
    "aydın",
    "tekirdağ",
    "balıkesir",
    "diyarbakır",
    "istanbul",
)


def _is_hosted_in_other_city(title: str, city_cfg: dict[str, Any]) -> bool:
    """Başka bir ilde yapılan ulusal turnuvanın il portalındaki duyurusunu ayırır."""
    import sync_events as se

    own_norm = se.normalize_tr_key(city_cfg["name"])
    t_low = _tr_lower(title)
    # "Antalya'da düzenlenecek", "İstanbul`da" gibi açık başka şehir bildirimi
    for m in re.finditer(r"([a-zçğıöşü]+)\s*['’`]\s*(?:da|de|ta|te)\b", t_low):
        mentioned = se.normalize_tr_key(m.group(1))
        if mentioned != own_norm and mentioned in {se.normalize_tr_key(c) for c in _MAJOR_HOST_CITIES}:
            return True
    # "Türkiye Küçükler ve Yıldızlar Satranç Şampiyonaları" il birinciliği değilse (ulusal takvim zaten Antalya'ya yazar)
    if (
        ("türkiye küçükler" in t_low or "turkiye kucukler" in t_low)
        and "il birincili" not in t_low
        and own_norm not in se.normalize_tr_key(title)
        and own_norm != "antalya"
    ):
        return True
    return False


def _detect_tsf_price(title: str, body: str) -> tuple[str, str]:
    low = _tr_lower(f"{title} {body[:700]}")
    if any(h in low for h in _TSF_PAID_HINTS):
        m_tl = re.search(r"(\d[\d.]{1,6})\s*(?:tl|₺)", low)
        if m_tl:
            return "paid", f"{m_tl.group(1)} TL (Katkı payı)"
        return "paid", "Katkı payı / Detay TSF'de"
    p_type, p_text = detect_price_info(f"{title} {body[:700]}", default_municipal_free=True)
    if p_type == "free":
        return "free", "Ücretsiz (TSF)"
    return p_type, p_text


def _parse_rfc2822_utc(raw: str | None) -> dt.datetime | None:
    if not raw:
        return None
    try:
        parsed = email.utils.parsedate_to_datetime(raw.strip())
    except (TypeError, ValueError):
        return None
    if parsed is None:
        return None
    if parsed.tzinfo is None:
        parsed = parsed.replace(tzinfo=TR_TZ)
    return parsed.astimezone(UTC_TZ)


def parse_tsf_rss(
    xml_bytes: bytes | str,
    city_id: str,
    city_cfg: dict[str, Any],
    base_url: str,
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    """
    81 il TSF Joomla RSS akışı (`https://{il}.tsf.org.tr/?format=feed&type=rss`).
    Stdlib `xml.etree.ElementTree` kullanır; yaklaşan/devam eden satranç turnuvalarını
    `official_sports` (Spor / Doğa) kategorisinde döndürür.
    """
    if not xml_bytes:
        return []
    raw_bytes = xml_bytes.encode("utf-8") if isinstance(xml_bytes, str) else xml_bytes
    try:
        root = ET.fromstring(raw_bytes)
    except ET.ParseError:
        return []

    now = now_utc or dt.datetime.now(UTC_TZ)
    inst = f"TSF {city_cfg['name']} İl Temsilciliği"
    seen_urls: set[str] = set()
    results: list[SyncedEvent] = []

    for item in root.findall(".//item"):
        title = _clean(item.findtext("title"))
        link = _clean(item.findtext("link"))
        if len(title) < 5 or not link:
            continue
        full_url = urllib.parse.urljoin(base_url, link)
        if full_url in seen_urls:
            continue

        desc_html = item.findtext("description") or ""
        desc_soup = BeautifulSoup(desc_html, "html.parser")
        body_plain = _clean(desc_soup.get_text(" "))

        if _is_tsf_non_tournament(title, body_plain):
            continue
        if _is_hosted_in_other_city(title, city_cfg):
            continue
        if not has_keyword(f"{title} {body_plain[:180]}", TSF_TOURNAMENT_KEYWORDS):
            continue

        pub_dt = _parse_rfc2822_utc(item.findtext("pubDate"))
        search_text = f"{title} {body_plain[:900]}"
        parsed = parse_turkish_date_range(search_text, now_utc=now)
        if parsed is None:
            continue
        start_dt, end_dt = parsed

        # 60 günden eski sabitlenmiş (sticky) yazılarda açık yıl yoksa atla
        if pub_dt and pub_dt < now - dt.timedelta(days=60):
            if not re.search(r"\b202[6-9]\b", search_text):
                continue

        img_url: str | None = None
        img_tag = desc_soup.find("img", src=True)
        if img_tag and isinstance(img_tag.get("src"), str):
            raw_src = img_tag["src"].strip()
            if raw_src and not raw_src.startswith("data:"):
                img_url = urllib.parse.urljoin(base_url, raw_src)

        loc = _extract_tsf_location(body_plain, city_cfg["name"])
        p_type, p_text = _detect_tsf_price(title, body_plain)

        ev = _build_event(
            source="official_tsf",
            business_key="official_sports",
            city_id=city_id,
            city_cfg=city_cfg,
            institution=inst,
            title=title,
            body=body_plain[:750] or f"{title} — Satranç turnuvası duyurusu.",
            start_utc=start_dt,
            end_utc=end_dt,
            source_url=full_url,
            location_name=loc,
            price_type=p_type,
            price_text=p_text,
            image_url=img_url,
            now_utc=now,
        )
        if ev:
            seen_urls.add(full_url)
            results.append(ev)

    return results


def parse_tsf_html_fallback(
    html_text: str,
    city_id: str,
    city_cfg: dict[str, Any],
    base_url: str,
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    """
    RSS'i kapalı olan TSF il siteleri (örn. Çanakkale, Kocaeli, Sinop) için
    Joomla blog kartlarını (`.items-leading`, `.items-row`) ayrıştıran HTML SSR yedeği.
    """
    if not html_text or len(html_text) < 2000:
        return []

    now = now_utc or dt.datetime.now(UTC_TZ)
    soup = BeautifulSoup(html_text[:650000], "html.parser")
    blocks = soup.select(
        ".items-leading > div, .items-row .item, .blog-featured .item, .com-content-category-blog__item"
    )
    if not blocks:
        return []

    inst = f"TSF {city_cfg['name']} İl Temsilciliği"
    seen_urls: set[str] = set()
    results: list[SyncedEvent] = []

    for block in blocks[:30]:
        heading = block.find(["h1", "h2", "h3"])
        if heading is None:
            continue
        title = _clean(heading.get_text(" "))
        if len(title) < 5:
            continue

        body_plain = _clean(block.get_text(" "))
        if _is_tsf_non_tournament(title, body_plain):
            continue
        if _is_hosted_in_other_city(title, city_cfg):
            continue
        if not has_keyword(f"{title} {body_plain[:180]}", TSF_TOURNAMENT_KEYWORDS):
            continue

        parsed = parse_turkish_date_range(f"{title} {body_plain[:900]}", now_utc=now)
        if parsed is None:
            continue
        start_dt, end_dt = parsed

        a_tag = heading.find("a", href=True)
        if a_tag and (a_tag.get("href") or "").strip():
            full_url = urllib.parse.urljoin(base_url, a_tag["href"].strip())
        else:
            slug_key = re.sub(r"[^a-z0-9]+", "-", _tr_lower(title)).strip("-")[:60]
            day_key = start_dt.astimezone(TR_TZ).strftime("%Y%m%d")
            full_url = f"{base_url.rstrip('/')}/#tsf-{day_key}-{slug_key}"

        if full_url in seen_urls:
            continue

        img_url: str | None = None
        img_tag = block.find("img", src=True)
        if img_tag and isinstance(img_tag.get("src"), str):
            raw_src = img_tag["src"].strip()
            if raw_src and not raw_src.startswith("data:") and "logo" not in raw_src.lower():
                img_url = urllib.parse.urljoin(base_url, raw_src)

        loc = _extract_tsf_location(body_plain, city_cfg["name"])
        p_type, p_text = _detect_tsf_price(title, body_plain)

        ev = _build_event(
            source="official_tsf",
            business_key="official_sports",
            city_id=city_id,
            city_cfg=city_cfg,
            institution=inst,
            title=title,
            body=body_plain[:750],
            start_utc=start_dt,
            end_utc=end_dt,
            source_url=full_url,
            location_name=loc,
            price_type=p_type,
            price_text=p_text,
            image_url=img_url,
            now_utc=now,
        )
        if ev:
            seen_urls.add(full_url)
            results.append(ev)

    return results


def parse_tsf_national_calendar(
    html_text: str,
    city_id: str,
    city_cfg: dict[str, Any],
    base_url: str = "https://www.tsf.org.tr/takvim",
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    """
    TSF ulusal/uluslararası takvim sayfasını (`https://www.tsf.org.tr/takvim`)
    ayrıştırır ve yalnızca `· <Şehir>` bilgisi hedef ile eşleşen turnuvaları döndürür.
    """
    if not html_text:
        return []
    import sync_events as se

    now = now_utc or dt.datetime.now(UTC_TZ)
    target_city_norm = se.normalize_tr_key(city_cfg["name"])
    soup = BeautifulSoup(html_text, "html.parser")
    results: list[SyncedEvent] = []
    seen_urls: set[str] = set()

    for row in soup.select("a.event-row"):
        href = (row.get("href") or "").strip()
        if not href:
            continue
        full_url = urllib.parse.urljoin(base_url, href)
        if full_url in seen_urls:
            continue

        row_text = _clean(row.get_text(" "))
        # Şehir adı olmayan genel takvim satırlarını (bayram/tatil/sezon başlangıcı) atla
        if "·" not in row_text:
            continue
        before_dot, after_dot = row_text.rsplit("·", 1)
        city_part = _clean(after_dot)
        if not city_part:
            continue
        city_tokens = [se.normalize_tr_key(tok) for tok in re.split(r"[/,\-()]", city_part) if tok.strip()]
        if target_city_norm not in city_tokens and se.normalize_tr_key(city_part) != target_city_norm:
            continue

        if _is_tsf_non_tournament(before_dot):
            continue

        parsed = parse_turkish_date_range(before_dot, now_utc=now)
        if parsed is None:
            continue
        start_dt, end_dt = parsed

        # Başlıktan baştaki kısa tarih rozetini ("23 OCA ") ve sondaki tarih aralığını temizle
        title = re.sub(
            rf"^\d{{1,2}}\s+(?:{_MONTH_PATTERN})\s+",
            "",
            before_dot,
            flags=re.I,
        ).strip()
        title = re.sub(
            rf"\s+\d{{1,2}}(?:\s*[-–—/]\s*\d{{1,2}})?\s*(?:{_MONTH_PATTERN})(?:\s+\d{{4}})?(?:\s*[-–—]\s*\d{{1,2}}\s*(?:{_MONTH_PATTERN})(?:\s+\d{{4}})?)?$",
            "",
            title,
            flags=re.I,
        ).strip(" -–—·")
        if len(title) < 5 or _is_tsf_non_tournament(title):
            continue

        ev = _build_event(
            source="official_tsf",
            business_key="official_sports",
            city_id=city_id,
            city_cfg=city_cfg,
            institution="Türkiye Satranç Federasyonu (TSF)",
            title=title,
            body=f"Türkiye Satranç Federasyonu ulusal/uluslararası takvim turnuvası ({city_part}).",
            start_utc=start_dt,
            end_utc=end_dt,
            source_url=full_url,
            location_name=city_part,
            price_type="free",
            price_text="Detay TSF takviminde",
            now_utc=now,
        )
        if ev:
            seen_urls.add(full_url)
            results.append(ev)

    return results


def fetch_official_tsf_events(
    session: requests.Session,
    city_id: str,
    city_cfg: dict[str, Any],
    *,
    config: dict[str, Any] | None = None,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    """81 il TSF il temsilciliği (RSS + HTML fallback) ve ulusal takvim eşleştiricisi."""
    cfg = config or load_official_sources_config()
    tsf_cfg = cfg.get("tsf") or {}
    if not tsf_cfg.get("enabled", False):
        return []

    overrides = tsf_cfg.get("slug_overrides") or {}
    slug = overrides.get(city_id, city_id)
    rss_url = tsf_cfg.get(
        "rss_template", "https://{slug}.tsf.org.tr/?format=feed&type=rss"
    ).format(slug=slug)
    html_url = tsf_cfg.get("html_template", "https://{slug}.tsf.org.tr/").format(slug=slug)
    extra_paths = (tsf_cfg.get("extra_rss_paths") or {}).get(city_id) or []

    s = _worker_session(session)
    results: list[SyncedEvent] = []
    seen_urls: set[str] = set()
    rss_succeeded = False

    try:
        rss_urls = [rss_url] + [urllib.parse.urljoin(html_url, p) for p in extra_paths]
        for r_url in rss_urls:
            try:
                resp = _http_get_soft(s, r_url, timeout=(4, 8), retries=1)
                if b"<item>" in resp.content or b"<rss" in resp.content:
                    rss_succeeded = True
                    for ev in parse_tsf_rss(resp.content, city_id, city_cfg, html_url, now_utc=now_utc):
                        if ev.source_url not in seen_urls:
                            seen_urls.add(ev.source_url)
                            results.append(ev)
            except Exception:
                continue

        if not rss_succeeded:
            try:
                resp_html = _http_get_soft(s, html_url, timeout=(4, 8), retries=1)
                resp_html.encoding = "utf-8"
                for ev in parse_tsf_html_fallback(resp_html.text, city_id, city_cfg, html_url, now_utc=now_utc):
                    if ev.source_url not in seen_urls:
                        seen_urls.add(ev.source_url)
                        results.append(ev)
            except Exception:
                pass

        # Ulusal takvim (süreç boyunca tek kez indirilir)
        nat_url = tsf_cfg.get("national_calendar_url")
        if nat_url:
            if nat_url not in _TSF_NATIONAL_HTML_CACHE:
                try:
                    nat_resp = _http_get_soft(s, nat_url, timeout=(4, 10), retries=1)
                    nat_resp.encoding = "utf-8"
                    _TSF_NATIONAL_HTML_CACHE[nat_url] = nat_resp.text
                except Exception:
                    _TSF_NATIONAL_HTML_CACHE[nat_url] = None
            nat_html = _TSF_NATIONAL_HTML_CACHE.get(nat_url)
            if nat_html:
                for ev in parse_tsf_national_calendar(nat_html, city_id, city_cfg, nat_url, now_utc=now_utc):
                    if ev.source_url not in seen_urls:
                        seen_urls.add(ev.source_url)
                        results.append(ev)
    finally:
        s.close()

    return results


# ---------------------------------------------------------------------------
# DALGA 5 — Ulusal Tek Geçişli Kaynaklar (81 İl TAF Yol Koşuları & TÜYAP Fuarları)
# ---------------------------------------------------------------------------

_TAF_HTML_CACHE: dict[str, str | None] = {}
_TUYAP_HTML_CACHE: dict[str, str | None] = {}
_TAF_HTML_ERRORS: dict[str, str | None] = {}
_TUYAP_HTML_ERRORS: dict[str, str | None] = {}

_TUYAP_REGIONAL_CITIES = (
    ("adana", "Adana"),
    ("bursa", "Bursa"),
    ("konya", "Konya"),
    ("samsun", "Samsun"),
    ("eskisehir", "Eskişehir"),
    ("diyarbakir", "Diyarbakır"),
    ("izmir", "İzmir"),
    ("ankara", "Ankara"),
    ("antalya", "Antalya"),
    ("kayseri", "Kayseri"),
    ("gaziantep", "Gaziantep"),
    ("mersin", "Mersin"),
    ("trabzon", "Trabzon"),
    ("kocaeli", "Kocaeli"),
)


def parse_taf_kosu_html(
    html_text: str,
    city_id: str,
    city_cfg: dict[str, Any],
    base_url: str = "https://kosu.taf.org.tr/",
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    """
    Türkiye Atletizm Federasyonu Yol Yarışları Platformu (`https://kosu.taf.org.tr/`)
    üzerindeki tüm 81 il maraton/yol koşusu kartlarını ayrıştırır ve `official_sports`
    (`Spor / Doğa`) olarak döndürür.
    """
    if not html_text:
        return []
    import sync_events as se

    now = now_utc or dt.datetime.now(UTC_TZ)
    target_norm = se.normalize_tr_key(city_cfg["name"])
    soup = BeautifulSoup(html_text, "html.parser")
    results: list[SyncedEvent] = []
    seen_urls: set[str] = set()

    for icon in soup.find_all("span", string=lambda t: isinstance(t, str) and "calendar_today" in t):
        card = icon
        for _ in range(5):
            parent = card.parent
            if not parent or parent.name in ("body", "html", "[document]"):
                break
            if len(parent.find_all("span", string=lambda t: isinstance(t, str) and "calendar_today" in t)) > 1:
                break
            if len(parent.get_text(" ", strip=True)) < 520:
                card = parent
            else:
                break
        a = card.find("a", href=True)
        if not a:
            continue
        raw_href = (a.get("href") or "").strip()
        if not raw_href or raw_href.startswith(("#", "javascript:")):
            continue
        ev_url = urllib.parse.urljoin(base_url, raw_href)
        if ev_url in seen_urls:
            continue

        card_text = _clean(card.get_text(" "))
        if is_past_tense_or_non_event(card_text):
            continue

        # Konum metni: "location_on TRABZON straighten" veya "location_on MUĞLA - DATÇA straighten"
        loc_m = re.search(r"location_on\s+(.+?)(?:\s+straighten|\s+Kayıt|\s+İncele|$)", card_text, re.I)
        loc_text = _clean(loc_m.group(1)) if loc_m else ""
        if not loc_text:
            continue

        loc_norm = se.normalize_tr_key(loc_text)
        if not re.search(rf"(?:^|\s){re.escape(target_norm)}(?:\s|$)", loc_norm):
            continue

        parsed_dt = parse_turkish_date_range(card_text, now_utc=now)
        if parsed_dt is None:
            continue
        start_dt, end_dt = parsed_dt

        # Başlık: baştaki "Açık " rozetini ve "calendar_today ..." sonrasını temizle
        before_cal = card_text.split("calendar_today", 1)[0]
        title = re.sub(r"^(?:Açık|Yaklaşan|Yeni|Kapalı)\s+", "", before_cal, flags=re.I).strip()
        if len(title) < 4:
            continue

        # Mesafe & fiyat
        dist_m = re.search(r"straighten\s+([^\s]+(?:\s+Saat)?)", card_text, re.I)
        dist_txt = _clean(dist_m.group(1)) if dist_m else ""

        p_type = "paid"
        p_text = "Kayıt bilgisi TAF'ta"
        if re.search(r"kayıt\s+ücreti\s+ücretsiz|ücretsiz", card_text, re.I):
            p_type = "free"
            p_text = "Ücretsiz (TAF)"
        else:
            pm = re.search(r"₺\s*([\d.]+(?:,\d+)?)", card_text)
            if pm:
                p_text = f"{pm.group(1)} TL (Kayıt)"

        img_url = _extract_card_image(card, base_url)
        body = (
            f"Türkiye Atletizm Federasyonu yol koşusu"
            f"{f' · Parkur: {dist_txt}' if dist_txt else ''}. Konum: {loc_text}."
        )
        ev = _build_event(
            source="official_api",
            business_key="official_sports",
            city_id=city_id,
            city_cfg=city_cfg,
            institution="Türkiye Atletizm Federasyonu (TAF)",
            title=title,
            body=body,
            start_utc=start_dt,
            end_utc=end_dt,
            source_url=ev_url,
            location_name=loc_text,
            price_type=p_type,
            price_text=p_text,
            image_url=img_url,
            ticket_url=ev_url if p_type == "paid" else None,
            now_utc=now,
        )
        if ev:
            seen_urls.add(ev_url)
            results.append(ev)

    return results


def fetch_official_taf_events(
    session: requests.Session,
    city_id: str,
    city_cfg: dict[str, Any],
    *,
    config: dict[str, Any] | None = None,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    cfg = config or load_official_sources_config()
    taf_cfg = cfg.get("taf") or {}
    if not taf_cfg.get("enabled", False):
        return []
    url = taf_cfg.get("url", "https://kosu.taf.org.tr/")
    if url not in _TAF_HTML_CACHE:
        s = _worker_session(session)
        try:
            resp = _http_get_soft(s, url, timeout=(5, 12), retries=1)
            resp.encoding = "utf-8"
            _TAF_HTML_CACHE[url] = resp.text
        except Exception as exc:
            _TAF_HTML_CACHE[url] = None
            _TAF_HTML_ERRORS[url] = str(exc)[:300]
        finally:
            s.close()
    html_text = _TAF_HTML_CACHE.get(url)
    if not html_text:
        return []
    return parse_taf_kosu_html(html_text, city_id, city_cfg, url, now_utc=now_utc)


def parse_tuyap_fairs_html(
    html_text: str,
    city_id: str,
    city_cfg: dict[str, Any],
    base_url: str = "https://tuyap.com.tr/fuar-takvimi",
    *,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    """
    TÜYAP Fuar Takvimi (`https://tuyap.com.tr/fuar-takvimi`) üzerindeki tüm
    Türkiye fuarlarını ayrıştırır ve mekan/şehir eşleştirmesiyle hedef ile aktarır.
    """
    if not html_text:
        return []
    import sync_events as se

    now = now_utc or dt.datetime.now(UTC_TZ)
    soup = BeautifulSoup(html_text, "html.parser")
    results: list[SyncedEvent] = []
    seen_urls: set[str] = set()

    for a in soup.find_all("a", href=re.compile(r"/fuarlar/")):
        raw_href = (a.get("href") or "").strip()
        if not raw_href:
            continue
        ev_url = urllib.parse.urljoin(base_url, raw_href)
        if ev_url in seen_urls:
            continue

        card = a
        for _ in range(4):
            parent = card.parent
            if not parent or parent.name in ("body", "html", "[document]"):
                break
            distinct_hrefs = {
                (x.get("href") or "").strip()
                for x in parent.find_all("a", href=re.compile(r"/fuarlar/"))
                if (x.get("href") or "").strip()
            }
            if len(distinct_hrefs) > 1:
                break
            if len(parent.get_text(" ", strip=True)) < 550:
                card = parent
            else:
                break
        card_text = _clean(card.get_text(" "))
        parsed_dt = parse_turkish_date_range(card_text, now_utc=now)
        if parsed_dt is None:
            continue
        start_dt, end_dt = parsed_dt

        # Şehir tespiti: bölgesel şehirler önce, aksi halde Tüyap Fuar ve Kongre Merkezi / IFM -> İstanbul
        norm_card = se.normalize_tr_key(card_text)
        detected_city_id: str | None = None
        for reg_cid, reg_name in _TUYAP_REGIONAL_CITIES:
            reg_norm = se.normalize_tr_key(reg_name)
            if re.search(rf"(?:^|\s){re.escape(reg_norm)}(?:\s|$)", norm_card):
                detected_city_id = reg_cid
                break
        if detected_city_id is None:
            if any(k in norm_card for k in ("istanbul", "ifm", "tuyap fuar ve kongre merkezi", "lutfi kirdar")):
                detected_city_id = "istanbul"

        if detected_city_id != city_id:
            continue

        # Başlık temizliği ("Fuarı İncele : ..." tekrarını kırp)
        raw_title = re.split(r"\s+Fuarı\s+İncele\s*:|\s+Web\s+Sitesi\s*:", card_text, maxsplit=1, flags=re.I)[0]
        title = re.sub(r"^Diğer\s+Organizatör\s+Fuarları\s+", "", raw_title, flags=re.I).strip()
        if len(title) < 4:
            title = _clean(a.get_text(" "))
        if len(title) < 4:
            continue

        # Mekan çıkarımı: tarih sonrası metin (başlıktaki "2027" yerine son yıl eşleşmesi)
        venue_m = re.search(r".*202[6-9]\s+(.{4,90})$", card_text)
        venue = _clean(venue_m.group(1)) if venue_m else f"TÜYAP {city_cfg['name']}"
        district_hint = None
        if city_id == "istanbul":
            if "ifm" in norm_card:
                district_hint = "Bakırköy"
            elif "tuyap fuar ve kongre merkezi" in norm_card:
                district_hint = "Büyükçekmece"

        img_url = _extract_card_image(card, base_url)
        ev = _build_event(
            source="official_api",
            business_key="official_culture",
            city_id=city_id,
            city_cfg=city_cfg,
            institution="TÜYAP Fuar ve Kongre Merkezi",
            title=title,
            body=f"Fuar & Sergi. {title} — {venue}.",
            start_utc=start_dt,
            end_utc=end_dt,
            source_url=ev_url,
            location_name=venue,
            district_hint=district_hint,
            price_type="paid",
            price_text="Davetiye / Bilet TÜYAP'ta",
            image_url=img_url,
            ticket_url=ev_url,
            now_utc=now,
        )
        if ev:
            seen_urls.add(ev_url)
            results.append(ev)

    return results


def fetch_official_tuyap_events(
    session: requests.Session,
    city_id: str,
    city_cfg: dict[str, Any],
    *,
    config: dict[str, Any] | None = None,
    now_utc: dt.datetime | None = None,
) -> list[SyncedEvent]:
    cfg = config or load_official_sources_config()
    tuyap_cfg = cfg.get("tuyap") or {}
    if not tuyap_cfg.get("enabled", False):
        return []
    url = tuyap_cfg.get("url", "https://tuyap.com.tr/fuar-takvimi")
    if url not in _TUYAP_HTML_CACHE:
        s = _worker_session(session)
        try:
            resp = _http_get_soft(s, url, timeout=(5, 12), retries=1)
            resp.encoding = "utf-8"
            _TUYAP_HTML_CACHE[url] = resp.text
        except Exception as exc:
            _TUYAP_HTML_CACHE[url] = None
            _TUYAP_HTML_ERRORS[url] = str(exc)[:300]
        finally:
            s.close()
    html_text = _TUYAP_HTML_CACHE.get(url)
    if not html_text:
        return []
    return parse_tuyap_fairs_html(html_text, city_id, city_cfg, url, now_utc=now_utc)
