#!/usr/bin/env python3
"""
Locale — Haftalık / Hafta Sonu Şehir Özeti Bildirim Betiği.

Supabase `feed_posts` görünümünden aktif etkinlik ve kampanya sayılarını okur,
özet mesajını üretir. `FCM_SERVER_KEY` tanımlıysa ilgili şehir topic'ine
(`canakkale_event`) bildirim gönderir; değilse yalnızca GitHub Step Summary'ye yazar.
"""

from __future__ import annotations

import os
import sys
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

    resp = requests.get(
        f"{supabase_url}/rest/v1/feed_posts",
        params={"select": "id,type", "city_id": "eq.canakkale", "limit": 500},
        headers=headers,
        timeout=20,
    )
    resp.raise_for_status()
    rows = resp.json()

    event_count = sum(1 for r in rows if r.get("type") == "event")
    campaign_count = sum(1 for r in rows if r.get("type") == "campaign")

    title = "Bu hafta sonu Çanakkale'de ne var?"
    body = (
        f"Şu an {event_count} güncel etkinlik ve {campaign_count} yerel kampanya "
        "seni bekliyor — Locale'de keşfet!"
    )

    fcm_key = os.environ.get("FCM_SERVER_KEY", "").strip()
    sent_status = "Önizleme (FCM_SERVER_KEY tanımlı değil)"
    if fcm_key:
        fcm_resp = requests.post(
            "https://fcm.googleapis.com/fcm/send",
            headers={
                "Authorization": f"key={fcm_key}",
                "Content-Type": "application/json",
            },
            json={
                "to": "/topics/canakkale_event",
                "notification": {"title": title, "body": body},
                "data": {"city_id": "canakkale", "type": "digest"},
            },
            timeout=15,
        )
        sent_status = f"FCM HTTP {fcm_resp.status_code}"

    summary = (
        f"## Locale Haftalık Özet\n\n"
        f"- **Başlık:** {title}\n"
        f"- **Mesaj:** {body}\n"
        f"- **Durum:** {sent_status}\n"
    )
    print(summary)
    summary_path = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary_path:
        with open(summary_path, "a", encoding="utf-8") as fh:
            fh.write(summary)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
