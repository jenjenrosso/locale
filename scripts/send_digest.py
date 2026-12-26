#!/usr/bin/env python3
"""
Locale — Haftalık / Hafta Sonu 81 İl Etkinlik & Topluluk Duyurusu Özeti Bildirim Betiği.

Supabase `cities` tablosundan tüm aktif illeri, `feed_posts` görünümünden ise
aktif `event` ve `announcement` sayılarını okur. `FCM_SERVER_KEY` tanımlıysa
içeriği olan her ilin `{city_id}_event` topic'ine bildirim gönderir; değilse
özet tabloyu GitHub Step Summary'ye yazar.
"""

from __future__ import annotations

import os
import sys
from collections import defaultdict

import requests


def main() -> int:
    supabase_url = os.environ.get("SUPABASE_URL", "").strip().rstrip("/")
    service_key = os.environ.get("SUPABASE_SERVICE_ROLE_KEY", "").strip()
    if not supabase_url or not service_key:
        print("SUPABASE_URL ve SUPABASE_SERVICE_ROLE_KEY gerekli.", file=sys.stderr)
        return 1

    headers = {
        "apikey": service_key,
        "Authorization": f"Bearer {service_key}",
    }

    cities_resp = requests.get(
        f"{supabase_url}/rest/v1/cities",
        params={
            "select": "id,name",
            "is_active": "eq.true",
            "order": "sort_order.asc,name.asc",
            "limit": 200,
        },
        headers=headers,
        timeout=20,
    )
    cities_resp.raise_for_status()
    cities = cities_resp.json()

    # Aktif etkinlik ve topluluk duyurularını sayfalayarak çek.
    counts: dict[str, dict[str, int]] = defaultdict(lambda: {"event": 0, "announcement": 0})
    offset = 0
    page_size = 1000
    while True:
        posts_resp = requests.get(
            f"{supabase_url}/rest/v1/feed_posts",
            params={
                "select": "city_id,type",
                "type": "in.(event,announcement)",
                "limit": page_size,
                "offset": offset,
            },
            headers=headers,
            timeout=20,
        )
        posts_resp.raise_for_status()
        rows = posts_resp.json()
        for r in rows:
            cid = r.get("city_id")
            ptype = r.get("type")
            if cid and ptype in ("event", "announcement"):
                counts[cid][ptype] += 1
        if len(rows) < page_size:
            break
        offset += page_size

    fcm_key = os.environ.get("FCM_SERVER_KEY", "").strip()
    total_events = sum(v["event"] for v in counts.values())
    total_announcements = sum(v["announcement"] for v in counts.values())
    active_with_content = [
        c for c in cities
        if (counts[c["id"]]["event"] + counts[c["id"]]["announcement"]) > 0
    ]

    lines = [
        f"## Locale Haftalık 81 İl Özeti ({len(cities)} aktif il)",
        "",
        f"- **İçerik bulunan il:** `{len(active_with_content)}/{len(cities)}`",
        f"- **Toplam aktif etkinlik:** `{total_events}`",
        f"- **Toplam topluluk duyurusu:** `{total_announcements}`",
        f"- **FCM durumu:** {'Aktif' if fcm_key else 'Önizleme (FCM_SERVER_KEY tanımlı değil)'}",
        "",
        "| Şehir | Etkinlik | Duyuru | Bildirim |",
        "|---|---:|---:|---|",
    ]

    for c in active_with_content:
        cid = c["id"]
        cname = c["name"]
        ev_n = counts[cid]["event"]
        ann_n = counts[cid]["announcement"]
        title = f"Bu hafta sonu {cname} gündeminde ne var?"
        if ev_n > 0 and ann_n > 0:
            body = f"{ev_n} güncel etkinlik ve {ann_n} topluluk duyurusu seni bekliyor — Locale'de keşfet!"
        elif ev_n > 0:
            body = f"{cname} genelinde {ev_n} güncel etkinlik seni bekliyor — Locale'de keşfet!"
        else:
            body = f"Topluluklardan {ann_n} güncel duyuru paylaşıldı — Locale'de göz at!"

        status = "Önizleme"
        if fcm_key:
            try:
                fcm_resp = requests.post(
                    "https://fcm.googleapis.com/fcm/send",
                    headers={
                        "Authorization": f"key={fcm_key}",
                        "Content-Type": "application/json",
                    },
                    json={
                        "to": f"/topics/{cid}_event",
                        "notification": {"title": title, "body": body},
                        "data": {"city_id": cid, "type": "digest"},
                    },
                    timeout=15,
                )
                status = f"HTTP {fcm_resp.status_code}"
            except Exception as exc:  # noqa: BLE001
                status = f"Hata: {exc}"[:60]
        lines.append(f"| `{cid}` ({cname}) | {ev_n} | {ann_n} | {status} |")

    summary = "\n".join(lines) + "\n"
    print(summary)
    summary_path = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary_path:
        with open(summary_path, "a", encoding="utf-8") as fh:
            fh.write(summary)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
