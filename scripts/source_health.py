#!/usr/bin/env python3
"""
Locale — Veri Kaynağı Sağlık İzleme & Otomatik Uyarı Modülü.

Her günlük senkronizasyon sonrası:
  1. Hem ulusal platformların (Biletinial, Biletix, Mobilet, Passo, Enjoyvent,
     BiletimGO, Bilet.com, Etkinlik.io, TSF, GSB, TAF, TÜYAP) hem de 222 tekil
     resmî/belediye/üniversite/fuar kaynağının günlük üretimini
     `public.sync_source_health` tablosuna yazar.
  2. Yalnızca normalde veri üreten (daha önce >= 1 etkinlik vermiş) kaynakları
     değerlendirir:
       - Üst üste 2+ farklı günde 0 etkinlik -> `broken`
       - Yüksek hacimli (ortalama >= 10) bir kaynağın 1 günde 0'a çökmesi -> `warning_drop`
       - Yüksek hacimli (ortalama >= 5) kaynakta HTTP/parse hatası -> `broken`
  3. GitHub Actions ortamında (`GITHUB_TOKEN` + `GITHUB_REPOSITORY`) tek bir
     `source-health-alert` etiketli GitHub Issue'yu otomatik açar/günceller ve
     tüm kaynaklar düzeldiğinde otomatik kapatır (GitHub e-posta bildirimi dahil).
"""

from __future__ import annotations

import datetime as dt
import os
from typing import Any

import requests

UTC_TZ = dt.timezone.utc
TR_TZ = dt.timezone(dt.timedelta(hours=3))

PLATFORM_METADATA: dict[str, tuple[str, str]] = {
    "biletinial": ("Biletinial (81 İl)", "https://biletinial.com/"),
    "enjoyvent": ("Enjoyvent (81 İl)", "https://enjoyvent.com/"),
    "mobilet": ("Mobilet (81 İl)", "https://mobilet.com/"),
    "biletimgo": ("BiletimGO (81 İl)", "https://www.biletimgo.com/"),
    "biletcom": ("Bilet.com (81 İl)", "https://www.bilet.com/"),
    "passo": ("Passo (81 İl)", "https://www.passo.com.tr/"),
    "biletix": ("Biletix (81 İl)", "https://www.biletix.com/"),
    "etkinlikio": ("Etkinlik.io (81 İl)", "https://etkinlik.io/"),
    "official_gsb": ("GSB İl Müdürlükleri (81 İl)", "https://gsb.gov.tr/"),
    "official_tsf": ("TSF Satranç Turnuvaları (81 İl)", "https://www.tsf.org.tr/takvim"),
}

ALERT_LABEL = "source-health-alert"
ALERT_ISSUE_TITLE = "[Locale Sağlık Alarmı] Bozuk / Veri Vermeyen Etkinlik Kaynakları"


def evaluate_source_health(
    prev: dict[str, Any] | None,
    *,
    source_key: str,
    source_group: str,
    display_name: str,
    city_id: str | None,
    source_url: str | None,
    fetched: int,
    error: str | None,
    run_at_utc: dt.datetime | None = None,
) -> dict[str, Any]:
    """Saf durum değerlendiricisi — tek bir kaynak için yeni sağlık satırını hesaplar."""
    now = run_at_utc or dt.datetime.now(UTC_TZ)
    today_tr = now.astimezone(TR_TZ).strftime("%Y-%m-%d")

    prev_run_date = str(prev.get("last_run_date") or "")[:10] if prev else ""
    prev_nonzero_at = prev.get("last_nonzero_at") if prev else None
    prev_nonzero_count = int(prev.get("last_nonzero_count") or 0) if prev else 0
    prev_avg = float(prev.get("rolling_avg") or 0.0) if prev else 0.0
    prev_zero_days = int(prev.get("consecutive_zero_days") or 0) if prev else 0
    prev_err_days = int(prev.get("consecutive_error_days") or 0) if prev else 0
    prev_status = str(prev.get("status") or "never_active") if prev else "never_active"

    same_day = bool(prev_run_date and prev_run_date == today_tr)
    clean_err = (error or "").strip()[:300] or None

    if fetched > 0:
        new_avg = round(fetched if prev_avg <= 0 else (0.7 * prev_avg + 0.3 * fetched), 2)
        new_status = "recovered" if prev_status in ("broken", "warning_drop") else "healthy"
        return {
            "source_key": source_key,
            "source_group": source_group,
            "display_name": display_name,
            "city_id": city_id,
            "source_url": source_url,
            "last_run_at": now.isoformat(),
            "last_run_date": today_tr,
            "last_count": fetched,
            "last_error": None,
            "last_nonzero_at": now.isoformat(),
            "last_nonzero_count": fetched,
            "rolling_avg": new_avg,
            "consecutive_zero_days": 0,
            "consecutive_error_days": 0,
            "status": new_status,
            "alert_reason": None,
            "updated_at": now.isoformat(),
        }

    # fetched == 0
    was_active = prev_nonzero_count > 0 or prev_avg > 0
    if not was_active:
        return {
            "source_key": source_key,
            "source_group": source_group,
            "display_name": display_name,
            "city_id": city_id,
            "source_url": source_url,
            "last_run_at": now.isoformat(),
            "last_run_date": today_tr,
            "last_count": 0,
            "last_error": clean_err,
            "last_nonzero_at": prev_nonzero_at,
            "last_nonzero_count": 0,
            "rolling_avg": 0.0,
            "consecutive_zero_days": 0,
            "consecutive_error_days": (prev_err_days + (0 if same_day else 1)) if clean_err else 0,
            "status": "never_active",
            "alert_reason": None,
            "updated_at": now.isoformat(),
        }

    # Daha önce veri üreten kaynak bugün 0 döndü
    zero_days = max(1, prev_zero_days) if same_day else (prev_zero_days + 1)
    if clean_err:
        err_days = max(1, prev_err_days) if same_day else (prev_err_days + 1)
    else:
        err_days = 0

    status = "healthy"
    alert_reason: str | None = None

    if zero_days >= 2:
        status = "broken"
        alert_reason = (
            f"Üst üste {zero_days} gündür 0 etkinlik "
            f"(normal ort: {prev_avg:.1f}, son veri: {prev_nonzero_count})"
        )
        if clean_err:
            alert_reason += f" — Hata: {clean_err[:140]}"
    elif clean_err and prev_avg >= 5:
        status = "broken"
        alert_reason = f"Yüksek hacimli kaynakta hata (ort: {prev_avg:.1f}): {clean_err[:180]}"
    elif prev_avg >= 10:
        status = "warning_drop"
        alert_reason = (
            f"Ani hacim çöküşü: ortalama {prev_avg:.1f} -> 0 "
            "(sayfa/API yapısı değişmiş olabilir)"
        )

    return {
        "source_key": source_key,
        "source_group": source_group,
        "display_name": display_name,
        "city_id": city_id,
        "source_url": source_url,
        "last_run_at": now.isoformat(),
        "last_run_date": today_tr,
        "last_count": 0,
        "last_error": clean_err,
        "last_nonzero_at": prev_nonzero_at,
        "last_nonzero_count": prev_nonzero_count,
        "rolling_avg": prev_avg,
        "consecutive_zero_days": zero_days,
        "consecutive_error_days": err_days,
        "status": status,
        "alert_reason": alert_reason,
        "updated_at": now.isoformat(),
    }


def aggregate_run_observations(
    city_reports: list[dict[str, Any]],
    official_telemetry: list[dict[str, Any]],
    requested_sources: list[str],
) -> list[dict[str, Any]]:
    """
    Şehir raporları ve tekil resmî kaynak telemetrisini tekil sağlık gözlemlerine indirger.
    Ulusal kaynaklar yalnızca geniş kapsamlı (>= 10 şehir) çalışmalarda 0 sayım olarak
    değerlendirilir; tek şehirlik manuel testler ulusal kaynakları yanlışlıkla 0 saymaz.
    """
    observations: dict[str, dict[str, Any]] = {}
    is_broad_run = len(city_reports) >= 10

    # 1) Platform bazlı (ulusal) toplamlar
    for src in requested_sources:
        if src not in PLATFORM_METADATA:
            continue
        total_fetched = 0
        errors: list[str] = []
        for rep in city_reports:
            for st in rep.get("stats") or []:
                if st.get("source") == src:
                    total_fetched += int(st.get("fetched") or 0)
                    if st.get("error"):
                        errors.append(f"{rep['city_id']}: {st['error']}")
        if not is_broad_run and total_fetched == 0 and not errors:
            continue
        display_name, url = PLATFORM_METADATA[src]
        observations[f"platform:{src}"] = {
            "source_key": f"platform:{src}",
            "source_group": "platform",
            "display_name": display_name,
            "city_id": None,
            "source_url": url,
            "fetched": total_fetched,
            "error": "; ".join(errors[:3]) if errors else None,
        }

    # 2) Tekil resmî/belediye/üniversite/fuar + ulusal TAF/TÜYAP telemetrisi
    nationwide_acc: dict[str, dict[str, Any]] = {}
    for item in official_telemetry:
        key = item["source_key"]
        if item.get("scope") == "nationwide":
            acc = nationwide_acc.setdefault(
                key,
                {
                    "source_key": key,
                    "source_group": item.get("source_group") or "nationwide",
                    "display_name": item.get("display_name") or key,
                    "city_id": None,
                    "source_url": item.get("source_url"),
                    "fetched": 0,
                    "error": None,
                },
            )
            acc["fetched"] += int(item.get("fetched") or 0)
            if item.get("error") and not acc["error"]:
                acc["error"] = item["error"]
        else:
            observations[key] = {
                "source_key": key,
                "source_group": item.get("source_group") or "official_ssr",
                "display_name": item.get("display_name") or key,
                "city_id": item.get("city_id"),
                "source_url": item.get("source_url"),
                "fetched": int(item.get("fetched") or 0),
                "error": item.get("error"),
            }

    for key, acc in nationwide_acc.items():
        if not is_broad_run and acc["fetched"] == 0 and not acc["error"]:
            continue
        observations[key] = acc

    return list(observations.values())


class SupabaseHealthClient:
    def __init__(self, url: str, service_role_key: str) -> None:
        self.base_url = url.rstrip("/")
        self.session = requests.Session()
        self.session.headers.update(
            {
                "apikey": service_role_key,
                "Authorization": f"Bearer {service_role_key}",
                "Content-Type": "application/json",
            }
        )

    def fetch_all(self) -> dict[str, dict[str, Any]]:
        rows: dict[str, dict[str, Any]] = {}
        offset = 0
        page_size = 1000
        while True:
            resp = self.session.get(
                f"{self.base_url}/rest/v1/sync_source_health",
                params={"select": "*", "limit": page_size, "offset": offset},
                timeout=20,
            )
            resp.raise_for_status()
            chunk = resp.json()
            for r in chunk:
                if r.get("source_key"):
                    rows[r["source_key"]] = r
            if len(chunk) < page_size:
                break
            offset += page_size
        return rows

    def upsert_rows(self, rows: list[dict[str, Any]]) -> None:
        if not rows:
            return
        for i in range(0, len(rows), 100):
            batch = rows[i : i + 100]
            resp = self.session.post(
                f"{self.base_url}/rest/v1/sync_source_health",
                headers={"Prefer": "resolution=merge-duplicates,return=minimal"},
                json=batch,
                timeout=25,
            )
            resp.raise_for_status()


def format_alert_issue_body(
    active_alerts: list[dict[str, Any]],
    recovered_rows: list[dict[str, Any]],
    *,
    run_url: str | None = None,
    generated_at: dt.datetime | None = None,
) -> str:
    now_tr = (generated_at or dt.datetime.now(UTC_TZ)).astimezone(TR_TZ)
    broken = [r for r in active_alerts if r.get("status") == "broken"]
    warnings = [r for r in active_alerts if r.get("status") == "warning_drop"]

    lines = [
        f"## Locale Veri Kaynağı Sağlık Raporu — {now_tr.strftime('%d.%m.%Y %H:%M')} TR",
        "",
        f"- **🔴 Bozuk / 2+ gündür veri yok:** `{len(broken)}` kaynak",
        f"- **🟡 Ani hacim çöküşü (yapı değişikliği şüphesi):** `{len(warnings)}` kaynak",
    ]
    if recovered_rows:
        lines.append(f"- **✅ Bu çalışmada düzelen:** `{len(recovered_rows)}` kaynak")
    if run_url:
        lines.append(f"- **Son çalışma:** {run_url}")
    lines.append("")

    if broken:
        lines.extend(
            [
                "### 🔴 Bozuk Kaynaklar (Üst üste 2+ gün 0 veri veya hata)",
                "| Kaynak | Şehir | 0-Gün | Ort. | Sebep |",
                "|---|---|---:|---:|---|",
            ]
        )
        for r in sorted(broken, key=lambda x: (-int(x.get("consecutive_zero_days") or 0), -float(x.get("rolling_avg") or 0))):
            name = r.get("display_name") or r.get("source_key")
            url = r.get("source_url")
            label = f"[{name}]({url})" if url else name
            city = r.get("city_id") or "81 İl"
            zdays = r.get("consecutive_zero_days") or 0
            avg = float(r.get("rolling_avg") or 0)
            reason = (r.get("alert_reason") or "").replace("|", "/")
            lines.append(f"| {label} | `{city}` | {zdays} | {avg:.1f} | {reason} |")
        lines.append("")

    if warnings:
        lines.extend(
            [
                "### 🟡 Ani Çöküş / Sayfa Yapısı Değişikliği Şüphesi",
                "| Kaynak | Şehir | Ort. | Sebep |",
                "|---|---|---:|---|",
            ]
        )
        for r in sorted(warnings, key=lambda x: -float(x.get("rolling_avg") or 0)):
            name = r.get("display_name") or r.get("source_key")
            url = r.get("source_url")
            label = f"[{name}]({url})" if url else name
            city = r.get("city_id") or "81 İl"
            avg = float(r.get("rolling_avg") or 0)
            reason = (r.get("alert_reason") or "").replace("|", "/")
            lines.append(f"| {label} | `{city}` | {avg:.1f} | {reason} |")
        lines.append("")

    if recovered_rows:
        lines.append("### ✅ Düzelen Kaynaklar")
        for r in recovered_rows:
            lines.append(
                f"- **{r.get('display_name') or r.get('source_key')}** (`{r.get('city_id') or '81 İl'}`): "
                f"`{r.get('last_count')}` etkinlik çekildi"
            )
        lines.append("")

    lines.append(
        "_Bu issue `sync-events.yml` tarafından otomatik yönetilir; tüm kaynaklar tekrar veri verdiğinde otomatik kapanır._"
    )
    return "\n".join(lines) + "\n"


def sync_github_health_issue(
    all_rows: list[dict[str, Any]],
    newly_alerted: list[dict[str, Any]],
    recovered_rows: list[dict[str, Any]],
    *,
    repo: str | None = None,
    token: str | None = None,
    run_url: str | None = None,
) -> str | None:
    """
    GitHub API ile tekil `source-health-alert` issue'sunu açar, günceller veya kapatır.
    Dönüş: issue HTML URL'si veya None.
    """
    gh_repo = (repo or os.environ.get("GITHUB_REPOSITORY") or "").strip()
    gh_token = (token or os.environ.get("GITHUB_TOKEN") or "").strip()
    if not gh_repo or not gh_token:
        return None

    active_alerts = [r for r in all_rows if r.get("status") in ("broken", "warning_drop")]
    api_base = f"https://api.github.com/repos/{gh_repo}"
    headers = {
        "Authorization": f"Bearer {gh_token}",
        "Accept": "application/vnd.github+json",
        "X-GitHub-Api-Version": "2022-11-28",
    }
    sess = requests.Session()
    sess.headers.update(headers)

    # Açık alarm issue'su var mı?
    r_list = sess.get(
        f"{api_base}/issues",
        params={"state": "open", "labels": ALERT_LABEL, "per_page": 5},
        timeout=20,
    )
    r_list.raise_for_status()
    open_issues = [it for it in r_list.json() if "pull_request" not in it]
    existing = open_issues[0] if open_issues else None

    if not active_alerts:
        if existing:
            num = existing["number"]
            rec_names = ", ".join(r.get("display_name") or r["source_key"] for r in recovered_rows[:10])
            comment = (
                f"✅ Tüm izlenen veri kaynakları yeniden sağlıklı çalışıyor"
                f"{f' (düzelenler: {rec_names})' if rec_names else ''}. Alarm otomatik kapatıldı."
            )
            sess.post(f"{api_base}/issues/{num}/comments", json={"body": comment}, timeout=20)
            sess.patch(f"{api_base}/issues/{num}", json={"state": "closed"}, timeout=20)
            return existing.get("html_url")
        return None

    # Etiketi yoksa oluştur (422 zaten varsa sorun değil)
    sess.post(
        f"{api_base}/labels",
        json={"name": ALERT_LABEL, "color": "d93f0b", "description": "Veri kaynağı sağlık alarmı"},
        timeout=15,
    )

    body = format_alert_issue_body(active_alerts, recovered_rows, run_url=run_url)
    if existing:
        num = existing["number"]
        sess.patch(
            f"{api_base}/issues/{num}",
            json={"title": ALERT_ISSUE_TITLE, "body": body},
            timeout=20,
        ).raise_for_status()
        if newly_alerted:
            new_lines = "\n".join(
                f"- **{r.get('display_name') or r['source_key']}** (`{r.get('city_id') or '81 İl'}`): {r.get('alert_reason')}"
                for r in newly_alerted
            )
            sess.post(
                f"{api_base}/issues/{num}/comments",
                json={"body": f"⚠️ Yeni bozulan / uyarı veren kaynak(lar) tespit edildi:\n{new_lines}"},
                timeout=20,
            )
        return existing.get("html_url")

    created = sess.post(
        f"{api_base}/issues",
        json={"title": ALERT_ISSUE_TITLE, "body": body, "labels": [ALERT_LABEL]},
        timeout=20,
    )
    created.raise_for_status()
    return created.json().get("html_url")


def run_health_check_and_alert(
    supabase_url: str,
    service_role_key: str,
    city_reports: list[dict[str, Any]],
    official_telemetry: list[dict[str, Any]],
    requested_sources: list[str],
    *,
    dry_run: bool = False,
) -> dict[str, Any]:
    """Ana orkestratör: gözlemleri hesaplar, Supabase'e kaydeder ve GitHub Issue'yu senkronize eder."""
    observations = aggregate_run_observations(city_reports, official_telemetry, requested_sources)
    if dry_run or not supabase_url or not service_role_key or not observations:
        return {"evaluated": len(observations), "broken": 0, "warnings": 0, "recovered": 0, "issue_url": None}

    client = SupabaseHealthClient(supabase_url, service_role_key)
    prev_map = client.fetch_all()
    now_utc = dt.datetime.now(UTC_TZ)

    updated_rows: list[dict[str, Any]] = []
    newly_alerted: list[dict[str, Any]] = []
    recovered_rows: list[dict[str, Any]] = []

    for obs in observations:
        prev = prev_map.get(obs["source_key"])
        prev_status = str(prev.get("status") or "never_active") if prev else "never_active"
        new_row = evaluate_source_health(
            prev,
            source_key=obs["source_key"],
            source_group=obs["source_group"],
            display_name=obs["display_name"],
            city_id=obs["city_id"],
            source_url=obs["source_url"],
            fetched=obs["fetched"],
            error=obs["error"],
            run_at_utc=now_utc,
        )
        updated_rows.append(new_row)
        prev_map[obs["source_key"]] = new_row

        if new_row["status"] in ("broken", "warning_drop") and prev_status not in ("broken", "warning_drop"):
            newly_alerted.append(new_row)
        elif new_row["status"] == "recovered":
            recovered_rows.append(new_row)

    client.upsert_rows(updated_rows)

    all_rows = list(prev_map.values())
    run_id = os.environ.get("GITHUB_RUN_ID", "").strip()
    gh_repo = os.environ.get("GITHUB_REPOSITORY", "").strip()
    run_url = f"https://github.com/{gh_repo}/actions/runs/{run_id}" if (run_id and gh_repo) else None

    issue_url = sync_github_health_issue(
        all_rows,
        newly_alerted,
        recovered_rows,
        run_url=run_url,
    )
    broken_cnt = sum(1 for r in all_rows if r.get("status") == "broken")
    warn_cnt = sum(1 for r in all_rows if r.get("status") == "warning_drop")
    return {
        "evaluated": len(updated_rows),
        "broken": broken_cnt,
        "warnings": warn_cnt,
        "recovered": len(recovered_rows),
        "issue_url": issue_url,
    }
