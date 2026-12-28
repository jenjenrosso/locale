import datetime as dt
import pathlib
import sys
import unittest

SCRIPTS_DIR = pathlib.Path(__file__).resolve().parents[1]
if str(SCRIPTS_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPTS_DIR))

import source_health as sh  # noqa: E402
import sync_events as se  # noqa: E402


class SourceHealthAndCrossRunDedupeTests(unittest.TestCase):
    def test_never_active_source_does_not_alert(self) -> None:
        day1 = dt.datetime(2026, 12, 28, 6, 0, tzinfo=dt.timezone.utc)
        row = sh.evaluate_source_health(
            None,
            source_key="official:small_town_ssr",
            source_group="official_ssr",
            display_name="Küçük İlçe Belediyesi",
            city_id="bartin",
            source_url="https://example.bel.tr/etkinlikler",
            fetched=0,
            error=None,
            run_at_utc=day1,
        )
        self.assertEqual(row["status"], "never_active")
        self.assertEqual(row["consecutive_zero_days"], 0)
        self.assertIsNone(row["alert_reason"])

    def test_two_consecutive_days_zero_triggers_broken_and_recovers(self) -> None:
        d1 = dt.datetime(2026, 12, 28, 6, 0, tzinfo=dt.timezone.utc)
        d2 = dt.datetime(2026, 12, 29, 6, 0, tzinfo=dt.timezone.utc)
        d2_retry = dt.datetime(2026, 12, 29, 12, 0, tzinfo=dt.timezone.utc)
        d3 = dt.datetime(2026, 12, 30, 6, 0, tzinfo=dt.timezone.utc)
        d4 = dt.datetime(2026, 12, 31, 6, 0, tzinfo=dt.timezone.utc)

        # Gün 1: aktif kaynak 4 etkinlik üretti
        r1 = sh.evaluate_source_health(
            None,
            source_key="official:bursa_ics",
            source_group="official_api",
            display_name="Bursa BB ICS",
            city_id="bursa",
            source_url="https://www.bursa.bel.tr/etkinlik/takvim.ics",
            fetched=4,
            error=None,
            run_at_utc=d1,
        )
        self.assertEqual(r1["status"], "healthy")
        self.assertEqual(r1["rolling_avg"], 4.0)

        # Gün 2: ilk kez 0 -> düşük hacimli olduğu için henüz alarm yok
        r2 = sh.evaluate_source_health(
            r1,
            source_key="official:bursa_ics",
            source_group="official_api",
            display_name="Bursa BB ICS",
            city_id="bursa",
            source_url="https://www.bursa.bel.tr/etkinlik/takvim.ics",
            fetched=0,
            error=None,
            run_at_utc=d2,
        )
        self.assertEqual(r2["status"], "healthy")
        self.assertEqual(r2["consecutive_zero_days"], 1)

        # Gün 2 aynı gün tekrar deneme: 0-gün sayacı artmamalı!
        r2b = sh.evaluate_source_health(
            r2,
            source_key="official:bursa_ics",
            source_group="official_api",
            display_name="Bursa BB ICS",
            city_id="bursa",
            source_url="https://www.bursa.bel.tr/etkinlik/takvim.ics",
            fetched=0,
            error=None,
            run_at_utc=d2_retry,
        )
        self.assertEqual(r2b["consecutive_zero_days"], 1)
        self.assertEqual(r2b["status"], "healthy")

        # Gün 3: üst üste 2. gün 0 -> broken!
        r3 = sh.evaluate_source_health(
            r2b,
            source_key="official:bursa_ics",
            source_group="official_api",
            display_name="Bursa BB ICS",
            city_id="bursa",
            source_url="https://www.bursa.bel.tr/etkinlik/takvim.ics",
            fetched=0,
            error=None,
            run_at_utc=d3,
        )
        self.assertEqual(r3["status"], "broken")
        self.assertEqual(r3["consecutive_zero_days"], 2)
        self.assertIn("Üst üste 2 gündür", r3["alert_reason"])

        # Gün 4: tekrar 6 etkinlik geldi -> recovered!
        r4 = sh.evaluate_source_health(
            r3,
            source_key="official:bursa_ics",
            source_group="official_api",
            display_name="Bursa BB ICS",
            city_id="bursa",
            source_url="https://www.bursa.bel.tr/etkinlik/takvim.ics",
            fetched=6,
            error=None,
            run_at_utc=d4,
        )
        self.assertEqual(r4["status"], "recovered")
        self.assertEqual(r4["consecutive_zero_days"], 0)

    def test_high_volume_sudden_drop_warns_on_day_one(self) -> None:
        d1 = dt.datetime(2026, 12, 28, 6, 0, tzinfo=dt.timezone.utc)
        d2 = dt.datetime(2026, 12, 29, 6, 0, tzinfo=dt.timezone.utc)

        r1 = sh.evaluate_source_health(
            None,
            source_key="platform:biletinial",
            source_group="platform",
            display_name="Biletinial (81 İl)",
            city_id=None,
            source_url="https://biletinial.com/",
            fetched=850,
            error=None,
            run_at_utc=d1,
        )
        r2 = sh.evaluate_source_health(
            r1,
            source_key="platform:biletinial",
            source_group="platform",
            display_name="Biletinial (81 İl)",
            city_id=None,
            source_url="https://biletinial.com/",
            fetched=0,
            error=None,
            run_at_utc=d2,
        )
        self.assertEqual(r2["status"], "warning_drop")
        self.assertIn("Ani hacim çöküşü", r2["alert_reason"])

        body = sh.format_alert_issue_body([r2], [])
        self.assertIn("Biletinial (81 İl)", body)
        self.assertIn("Ani Çöküş", body)

    def test_single_city_run_does_not_zero_out_nationwide_platforms(self) -> None:
        city_reports = [
            {"city_id": "bartin", "stats": [{"source": "biletix", "fetched": 0, "error": None}]}
        ]
        obs = sh.aggregate_run_observations(city_reports, [], ["biletix"])
        self.assertEqual(obs, [])

    def test_cross_platform_dedupe_prefers_poster_and_price_and_matches_ascii_turkish(self) -> None:
        start = dt.datetime(2026, 12, 28, 16, 0, tzinfo=dt.timezone.utc)
        exp = start + dt.timedelta(hours=4)

        ev_etkinlikio = se.SyncedEvent(
            source="etkinlikio",
            business_key="tickets",
            city_id="bartin",
            district="Merkez",
            title="Victor Hugo'dan Bir Idam Mahkumu",
            description="Tiyatro",
            event_start_at=start,
            expires_at=exp,
            source_url="https://etkinlik.io/etkinlik/123/bir-idam-mahkumu",
            source_label="Etkinlik.io",
            location_name="Bartın Kültür Merkezi",
            location_maps_url=None,
            price_type="paid",
            price_text="Bilet bilgisi kaynak sitede",
            image_url=None,
        )
        ev_biletinial = se.SyncedEvent(
            source="biletinial",
            business_key="tickets",
            city_id="bartin",
            district="Merkez",
            title="Victor Hugo'dan Bir İdam Mahkumu",
            description="Tiyatro",
            event_start_at=start,
            expires_at=exp,
            source_url="https://biletinial.com/tr-tr/tiyatro/biridam-mahkumunun-son-gunu",
            source_label="Biletinial",
            location_name="Bartın Kültür Merkezi",
            location_maps_url=None,
            price_type="paid",
            price_text="500 TL'den başlayan",
            image_url="https://cdn.example.com/poster.jpg",
        )

        # Parmak izleri ASCII I vs Türkçe İ farkına rağmen birebir eşleşmeli
        self.assertEqual(
            se._event_fingerprint(ev_etkinlikio.title, start),
            se._event_fingerprint(ev_biletinial.title, start),
        )
        deduped = se.deduplicate_events([ev_etkinlikio, ev_biletinial])
        self.assertEqual(len(deduped), 1)
        self.assertEqual(deduped[0].source, "biletinial")
        self.assertEqual(deduped[0].image_url, "https://cdn.example.com/poster.jpg")


if __name__ == "__main__":
    unittest.main()
