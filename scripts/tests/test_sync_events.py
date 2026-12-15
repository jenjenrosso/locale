import datetime as dt
import json
import pathlib
import sys
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1]))
import sync_events as se  # noqa: E402


class SyncEventsUnitTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cfg_path = pathlib.Path(__file__).resolve().parents[1] / "config" / "sources.json"
        cls.city_cfg = json.loads(cfg_path.read_text(encoding="utf-8"))["cities"]["canakkale"]
        cls.now_utc = dt.datetime(2026, 12, 15, 6, 0, tzinfo=se.UTC_TZ)

    def test_turkish_date_parsing_and_timezone(self) -> None:
        parsed = se.parse_turkish_date_time("18 Aralık 2026 Cuma Saat: 20:30")
        self.assertIsNotNone(parsed)
        assert parsed is not None
        self.assertEqual(parsed, dt.datetime(2026, 12, 18, 17, 30, tzinfo=se.UTC_TZ))

    def test_kepez_venue_overrides_merkez_district(self) -> None:
        district = se.resolve_district(
            self.city_cfg,
            "Turhan Mildon Kültür ve Sanat Merkezi",
            "Merkez",
        )
        self.assertEqual(district, "Kepez")

    def test_enjoyvent_multisession_price_and_avif_filter(self) -> None:
        item = {
            "id": 901,
            "slug": "donusum-kafka",
            "title": "Dönüşüm - Franz Kafka Tiyatro Oyunu",
            "url": "https://enjoyvent.com/etkinlik/donusum-kafka",
            "image_url": "https://cdn.example.com/poster.avif",
            "categories": [{"slug": "tiyatro", "title": "Tiyatro"}],
            "price": {"known": False},
            "venue": {
                "name": "Turhan Mildon Kültür ve Sanat Merkezi",
                "district": "Merkez",
                "latitude": 40.1058,
                "longitude": 26.4059,
            },
            "sessions": [
                {
                    "starts_at": "2026-12-20T20:00:00+03:00",
                    "local_date": "2026-12-20",
                },
                {
                    "starts_at": "2026-12-21T20:00:00+03:00",
                    "local_date": "2026-12-21",
                },
                {
                    # 90 günden ileri tarih reddedilmeli
                    "starts_at": "2027-05-01T20:00:00+03:00",
                    "local_date": "2027-05-01",
                },
            ],
        }
        parsed = se.parse_enjoyvent_event(
            item,
            {"description": "<p>Unutulmaz tiyatro gösterimi.</p>"},
            "canakkale",
            self.city_cfg,
            now_utc=self.now_utc,
        )
        self.assertEqual(len(parsed), 2)
        self.assertEqual(parsed[0].district, "Kepez")
        self.assertIsNone(parsed[0].image_url)  # .avif filtrelendi
        self.assertEqual(parsed[0].price_type, "paid")
        self.assertEqual(parsed[0].price_text, "Bilet bilgisi kaynak sitede")
        self.assertNotEqual(parsed[0].source_url, parsed[1].source_url)
        self.assertIn("Kaynak: Enjoyvent", parsed[0].description)

    def test_etkinlikio_rss_and_dedupe_priority(self) -> None:
        rss_xml = """<?xml version="1.0" encoding="utf-8"?>
        <rss version="2.0"><channel>
          <item>
            <title>Evgeny Grinko Konseri</title>
            <link>https://etkinlik.io/etkinlik/316325/evgeny-grinko</link>
            <pubDate>Sun, 20 Dec 2026 20:30:00 +0300</pubDate>
            <category>Konser</category>
            <description>Çanakkale konser gecesi.</description>
            <enclosure url="https://cdn.example.com/grinko.jpg" type="image/jpeg" />
          </item>
        </channel></rss>"""

        rss_events = se.parse_etkinlikio_rss(
            rss_xml,
            "canakkale",
            self.city_cfg,
            now_utc=self.now_utc,
        )
        self.assertEqual(len(rss_events), 1)
        self.assertEqual(rss_events[0].image_url, "https://cdn.example.com/grinko.jpg")

        enjoyvent_dup = dataclasses.replace(
            rss_events[0],
            source="enjoyvent",
            source_url="https://enjoyvent.com/etkinlik/evgeny-grinko#2026-12-20",
            source_label="Enjoyvent",
        )
        deduped = se.deduplicate_events([rss_events[0], enjoyvent_dup])
        self.assertEqual(len(deduped), 1)
        self.assertEqual(deduped[0].source, "enjoyvent")

    def test_belediye_program_html_parser(self) -> None:
        html_doc = """<html><head>
          <meta property="og:image" content="https://www.canakkale.bel.tr/img/aralik.jpg"/>
        </head><body><div class="icerik">
          <h3>Yeni Yıl Oda Müziği Konseri</h3>
          <p>Tarih: 22 Aralık 2026</p>
          <p>Saat: 20:00</p>
          <p>Yer: Çanakkale Belediyesi Kültür Merkezi Salonu</p>
          <p>Katılım ücretsizdir.</p>
        </div></body></html>"""
        events = se.parse_belediye_program_html(
            html_doc,
            "https://www.canakkale.bel.tr/tr/haber/12176-aralik",
            "canakkale",
            self.city_cfg,
            now_utc=self.now_utc,
        )
        self.assertEqual(len(events), 1)
        self.assertEqual(events[0].price_type, "free")
        self.assertEqual(events[0].district, "Merkez")
        self.assertIn("#", events[0].source_url)


import dataclasses  # noqa: E402

if __name__ == "__main__":
    unittest.main()
