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
        all_cities = se.load_all_city_configs()
        cls.city_cfg = all_cities["izmir"]
        cls.now_utc = dt.datetime(2026, 12, 15, 6, 0, tzinfo=se.UTC_TZ)

    def test_turkish_date_parsing_and_timezone(self) -> None:
        parsed = se.parse_turkish_date_time("18 Aralık 2026 Cuma Saat: 20:30")
        self.assertIsNotNone(parsed)
        assert parsed is not None
        self.assertEqual(parsed, dt.datetime(2026, 12, 18, 17, 30, tzinfo=se.UTC_TZ))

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
                "name": "Ahmet Adnan Saygun Sanat Merkezi",
                "district": "Konak",
                "latitude": 38.4041,
                "longitude": 27.0819,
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
            "izmir",
            self.city_cfg,
            now_utc=self.now_utc,
        )
        self.assertEqual(len(parsed), 2)
        self.assertEqual(parsed[0].district, "Konak")
        self.assertIsNone(parsed[0].image_url)  # .avif filtrelendi
        self.assertEqual(parsed[0].price_type, "paid")
        self.assertEqual(parsed[0].price_text, "Bilet bilgisi kaynak sitede")
        self.assertNotEqual(parsed[0].source_url, parsed[1].source_url)
        self.assertEqual(parsed[0].ticket_url, "https://enjoyvent.com/etkinlik/donusum-kafka")
        payload = parsed[0].to_post_payload("biz-1")
        self.assertEqual(
            payload["meta"]["ticket_url"],
            "https://enjoyvent.com/etkinlik/donusum-kafka",
        )
        self.assertIn("Kaynak: Enjoyvent", parsed[0].description)

    def test_etkinlikio_rss_and_dedupe_priority(self) -> None:
        rss_xml = """<?xml version="1.0" encoding="utf-8"?>
        <rss version="2.0"><channel>
          <item>
            <title>Evgeny Grinko Konseri</title>
            <link>https://etkinlik.io/etkinlik/316325/evgeny-grinko</link>
            <pubDate>Sun, 20 Dec 2026 20:30:00 +0300</pubDate>
            <category>Konser</category>
            <description>İzmir konser gecesi.</description>
            <enclosure url="https://cdn.example.com/grinko.jpg" type="image/jpeg" />
          </item>
        </channel></rss>"""

        rss_events = se.parse_etkinlikio_rss(
            rss_xml,
            "izmir",
            self.city_cfg,
            now_utc=self.now_utc,
        )
        self.assertEqual(len(rss_events), 1)
        self.assertEqual(rss_events[0].image_url, "https://cdn.example.com/grinko.jpg")
        self.assertEqual(
            rss_events[0].ticket_url,
            "https://etkinlik.io/etkinlik/316325/evgeny-grinko",
        )
        self.assertEqual(
            se._extract_offer_url([{"price": "500", "url": "https://bilet.example.com/al"}]),
            "https://bilet.example.com/al",
        )

        enjoyvent_dup = dataclasses.replace(
            rss_events[0],
            source="enjoyvent",
            source_url="https://enjoyvent.com/etkinlik/evgeny-grinko#2026-12-20",
            source_label="Enjoyvent",
        )
        deduped = se.deduplicate_events([rss_events[0], enjoyvent_dup])
        self.assertEqual(len(deduped), 1)
        self.assertEqual(deduped[0].source, "enjoyvent")

    def test_load_all_81_city_configs_uniform_standard(self) -> None:
        all_cities = se.load_all_city_configs()
        self.assertEqual(len(all_cities), 81)
        self.assertIn("istanbul", all_cities)
        self.assertIn("izmir", all_cities)
        self.assertIn("canakkale", all_cities)
        self.assertIn("tickets", all_cities["istanbul"]["ghost_businesses"])
        self.assertIn("tickets", all_cities["canakkale"]["ghost_businesses"])
        self.assertIsNotNone(all_cities["istanbul"]["etkinlikio_city_id"])
        self.assertEqual(all_cities["istanbul"]["enjoyvent_city_slug"], "istanbul")

    def test_major_events_catalog_loader(self) -> None:
        all_cities = se.load_all_city_configs()
        # 2027-03-01 tarihinde 90 günlük pencerede Gelibolu Maratonu (30 Mayıs 2027) yakalanmalı.
        probe_now = dt.datetime(2027, 3, 15, 6, 0, tzinfo=se.UTC_TZ)
        canakkale_events = se.fetch_major_events(
            "canakkale",
            all_cities["canakkale"],
            now_utc=probe_now,
        )
        self.assertTrue(
            any("Gelibolu Maratonu" in ev.title for ev in canakkale_events)
        )
        self.assertEqual(canakkale_events[0].source, "major_events")
        self.assertIsNotNone(canakkale_events[0].ticket_url)

    def test_sync_city_pois_81_provinces_and_geocode_cache(self) -> None:
        import sync_city_pois as scp  # noqa: E402

        cities = scp.load_cities_tr()
        self.assertEqual(len(cities), 81)
        self.assertTrue(scp.valid_turkiye_coord(38.4237, 27.1428))
        self.assertFalse(scp.valid_turkiye_coord(0.0, 0.0))
        self.assertTrue(scp.valid_city_bbox_coord(40.1553, 26.4142, cities["canakkale"]))
        self.assertFalse(scp.valid_city_bbox_coord(37.0, 35.3, cities["canakkale"]))

        # Cache hit olduğunda Nominatim bütçesi tüketilmeden doğru koordinat ve Ata düzeltmesi dönmeli.
        fake_items = [
            {
                "name": "EEATA ECZANESİ",
                "district": "MERKEZ",
                "address": "Kemalpaşa Mah.",
                "phone": "02862170000",
                "lat": None,
                "lng": None,
            }
        ]
        orig_fetch = scp.fetch_eczaneadresi_duty_pharmacies
        try:
            scp.fetch_eczaneadresi_duty_pharmacies = lambda _s, _c: fake_items
            cache = {("canakkale", "ata", "merkez"): (40.1512, 26.4055)}
            budget = [5]
            pois, stats = scp.fetch_duty_pharmacies_for_city(
                None,  # type: ignore[arg-type]
                cities["canakkale"],
                geocode_cache=cache,
                nominatim_budget=budget,
            )
        finally:
            scp.fetch_eczaneadresi_duty_pharmacies = orig_fetch

        self.assertEqual(len(pois), 1)
        self.assertEqual(pois[0]["name"], "Ata Eczanesi")
        self.assertAlmostEqual(pois[0]["lat"], 40.1512, places=4)
        self.assertEqual(stats["cache_hits"], 1)
        self.assertEqual(budget[0], 5)

    def test_biletix_and_mobilet_parsers(self) -> None:
        all_cities = se.load_all_city_configs()
        now = dt.datetime(2026, 12, 28, 0, 0, tzinfo=se.UTC_TZ)

        # 1) Biletix: çoklu seans birleştirme, SPORT -> official_sports, AVIF eleme, test eleme
        biletix_docs = [
            {
                "id": "5YGA1",
                "name": ["Boğaz'da Yoga"],
                "city": ["İstanbul"],
                "venue": ["Sait Halim Paşa Yalısı"],
                "category": "SPORT",
                "start": "2027-01-06T06:00:00Z",
                "end": "2027-01-06T08:00:00Z",
                "image_url": "yaligrupimage.png",
            },
            {
                "id": "5YGA2",
                "name": ["Boğaz'da Yoga"],
                "city": ["İstanbul"],
                "venue": ["Sait Halim Paşa Yalısı"],
                "category": "SPORT",
                "start": "2027-01-13T06:00:00Z",
                "image_url": "yaligrupimage.png",
            },
            {
                "id": "5AVF1",
                "name": ["Mozaik Lamba Atölyesi"],
                "city": ["İstanbul"],
                "venue": ["Legends Of Istanbul"],
                "category": "OTHER",
                "start": "2027-01-03T07:00:00Z",
                "image_url": "mozaik.avif",
            },
            {
                "id": "5TST1",
                "name": ["TEST WEBBOX DENEME"],
                "city": ["İstanbul"],
                "venue": ["Test Mekan"],
                "category": "MUSIC",
                "start": "2027-01-05T18:00:00Z",
            },
        ]
        bx_evs = se.parse_biletix_docs(biletix_docs, "istanbul", all_cities["istanbul"], now_utc=now)
        self.assertEqual(len(bx_evs), 2)
        yoga = next(e for e in bx_evs if "Yoga" in e.title)
        self.assertEqual(yoga.business_key, "official_sports")
        self.assertEqual(yoga.ticket_url, "https://www.biletix.com/etkinlik/5YGA1/TURKIYE/tr")
        self.assertEqual(yoga.image_url, "https://www.biletix.com/static/images/live/event/eventimages/yaligrupimage.png")
        self.assertIn("2 seans", yoga.description)
        mozaik = next(e for e in bx_evs if "Mozaik" in e.title)
        self.assertEqual(mozaik.business_key, "tickets")
        self.assertIsNone(mozaik.image_url)  # .avif elenmeli

        # 2) Mobilet: devam eden sergi + parent-event URL + SOLDOUT eleme
        mobilet_hits = [
            {
                "eventId": 57110,
                "eventName": "Sandland Antalya (Aralık)",
                "eventTag": "ONSALE",
                "isParent": False,
                "eventStartDateTimestamp": int(dt.datetime(2026, 12, 1, 6, 0, tzinfo=se.UTC_TZ).timestamp()),
                "eventEndDateTimestamp": int(dt.datetime(2027, 1, 15, 18, 0, tzinfo=se.UTC_TZ).timestamp()),
                "eventHorizontalImage": {"url": "https://cdn.mobilet.com/cms-assets/uploads/sandland.jpeg"},
                "eventLocation": {"locationName": "Sandland Antalya", "city": {"cityName": "Antalya"}},
                "eventType": {"eventTypeName": "Sergi"},
                "eventDates": [{"eventStartDate": "2026-12-29T06:00:00.000Z"}],
            },
            {
                "eventId": 57999,
                "eventName": "Tükenen Konser",
                "eventTag": "SOLDOUT",
                "isParent": True,
                "eventLocation": {"locationName": "Antalya Arena", "city": {"cityName": "Antalya"}},
                "eventType": {"eventTypeName": "Müzik"},
                "eventDates": [{"eventStartDate": "2027-01-10T18:00:00.000Z"}],
            },
        ]
        mb_evs = se.parse_mobilet_hits(mobilet_hits, "antalya", all_cities["antalya"], now_utc=now)
        self.assertEqual(len(mb_evs), 1)
        self.assertEqual(mb_evs[0].source, "mobilet")
        self.assertEqual(mb_evs[0].ticket_url, "https://mobilet.com/tr/event/57110/")
        self.assertEqual(mb_evs[0].image_url, "https://cdn.mobilet.com/cms-assets/uploads/sandland.jpeg")

    def test_passo_biletinial_biletimgo_biletcom_parsers(self) -> None:
        all_cities = se.load_all_city_configs()
        now = dt.datetime(2026, 12, 28, 0, 0, tzinfo=se.UTC_TZ)

        # 1) Passo: promo/cancelled elenir, çoklu seans birleşir, image_url=None (Referer 403 koruması)
        passo_evs = se.parse_passo_events(
            [
                {
                    "id": 14769342,
                    "name": 'Yalın "Bir Büyülü Gece" | Ankara',
                    "date": "2027-02-13T21:00:00",
                    "endDate": "2027-02-13T23:30:00",
                    "venueName": "Ankara Arena Spor Salonu",
                    "seoUrl": "yalin-ankara",
                    "eventType": 0,
                    "isEntertainment": True,
                    "cancelled": False,
                },
                {
                    "id": 1442613,
                    "name": "Yeni Yıl Hediyen Passo'dan!",
                    "date": "0001-01-01T00:00:00",
                    "eventType": 2,
                    "cancelled": False,
                },
            ],
            "ankara",
            all_cities["ankara"],
            now_utc=now,
        )
        self.assertEqual(len(passo_evs), 1)
        self.assertEqual(passo_evs[0].source, "passo")
        self.assertEqual(passo_evs[0].ticket_url, "https://www.passo.com.tr/tr/etkinlik/yalin-ankara/14769342")
        self.assertIsNone(passo_evs[0].image_url)

        # 2) Biletinial: fiyat + merlincdn görsel + mekan + tarih
        biletinial_html = """
        <ul class="hpv2-events__grid">
          <li class="hpv2-event-card">
            <a class="hpv2-event-card__visual" href="/tr-tr/tiyatro/kirli-sepeti" title="Kirli Sepeti">
              <img src="https://b6s54eznn8xq.merlincdn.net/Uploads/Films/kirli.jpg" />
            </a>
            <div class="hpv2-event-card__body">
              <h3><a href="/tr-tr/tiyatro/kirli-sepeti">Kirli Sepeti</a></h3>
              <address><span>Çanakkale İÇDAŞ Kongre Merkezi</span></address>
              <div>19 Şubat 2027 · Başlangıç Fiyatı ₺850</div>
            </div>
          </li>
        </ul>
        """
        bn_evs = se.parse_biletinial_html(
            biletinial_html, "canakkale", all_cities["canakkale"], "tiyatro", "Tiyatro", now_utc=now
        )
        self.assertEqual(len(bn_evs), 1)
        self.assertEqual(bn_evs[0].price_text, "850 TL'den başlayan")
        self.assertEqual(bn_evs[0].ticket_url, "https://biletinial.com/tr-tr/tiyatro/kirli-sepeti")
        self.assertEqual(bn_evs[0].image_url, "https://b6s54eznn8xq.merlincdn.net/Uploads/Films/kirli.jpg")

        # 3) BiletimGO: li.sehiretkli ayrıştırma
        biletimgo_html = """
        <ul>
          <li class="sehiretkli" data-etkinlikadi="Büyük Yılbaşı Partisi">
            <div class="date">
              <a href="../../etkinlik/buyuk-yilbasi-partisi-35994">
                <span class="day">31</span><span class="month">Aralık</span><span class="year">2026</span>
              </a>
            </div>
            <a href="../../etkinlik/buyuk-yilbasi-partisi-35994">
              <img src="../../images/yilbasi.jpeg" />
            </a>
            <div class="info">
              <p>Büyük Yılbaşı Partisi <span>Container Hall Çanakkale</span></p>
              <a class="get-ticket" href="../../etkinlik/buyuk-yilbasi-partisi-35994">İncele</a>
            </div>
          </li>
        </ul>
        """
        bg_evs = se.parse_biletimgo_html(
            biletimgo_html,
            "canakkale",
            all_cities["canakkale"],
            "https://www.biletimgo.com/sehir-etkinlikleri/canakkale",
            now_utc=now,
        )
        self.assertEqual(len(bg_evs), 1)
        self.assertEqual(bg_evs[0].location_name, "Container Hall Çanakkale")
        self.assertEqual(bg_evs[0].ticket_url, "https://www.biletimgo.com/etkinlik/buyuk-yilbasi-partisi-35994")
        self.assertEqual(bg_evs[0].image_url, "https://www.biletimgo.com/images/yilbasi.jpeg")

        # 4) Bilet.com: ld+json şehir filtreleme
        bc_evs = se.parse_biletcom_cached_records(
            [
                {
                    "url": "https://www.bilet.com/etkinlik/museum-of-illusions",
                    "title": "Museum of Illusions",
                    "description": "Müze deneyimi.",
                    "start_date": "2026-12-28T05:00:00.000Z",
                    "end_date": "2026-12-28T17:00:00.000Z",
                    "venue": "Museum of Illusions - İstanbul İstiklal",
                    "city": "İstanbul",
                    "image_url": "https://static.bilet.com/images/museum.webp",
                    "price_type": "paid",
                    "price_text": "390 TL'den başlayan",
                }
            ],
            "istanbul",
            all_cities["istanbul"],
            now_utc=now,
        )
        self.assertEqual(len(bc_evs), 1)
        self.assertEqual(bc_evs[0].price_text, "390 TL'den başlayan")
        self.assertEqual(bc_evs[0].district, "Beyoğlu")


import dataclasses  # noqa: E402

if __name__ == "__main__":
    unittest.main()
