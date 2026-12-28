import datetime as dt
import json
import pathlib
import sys
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1]))
import official_adapters as oa  # noqa: E402
import sync_events as se  # noqa: E402


class OfficialAdaptersUnitTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.all_cities = se.load_all_city_configs()
        cls.now_utc = dt.datetime(2026, 12, 27, 12, 0, tzinfo=se.UTC_TZ)

    def test_official_config_integrity_against_81_cities(self) -> None:
        cfg = oa.load_official_sources_config()
        sources = cfg.get("sources") or []
        self.assertGreaterEqual(len(sources), 45)
        valid_adapters = oa.API_ADAPTERS | oa.SSR_ADAPTERS
        seen_ids: set[str] = set()
        for src in sources:
            self.assertNotIn(src["id"], seen_ids)
            seen_ids.add(src["id"])
            self.assertIn(src["city_id"], self.all_cities)
            self.assertIn(src["adapter"], valid_adapters)
            self.assertTrue(src["url"].startswith(("http://", "https://")))

    def test_turkish_date_range_and_cross_year_rollover(self) -> None:
        # 1) Uzun süreli sergi: 2 Nisan - 31 Aralık 2026
        r1 = oa.parse_turkish_date_range("2 Nisan - 31 Aralık 2026", now_utc=self.now_utc)
        self.assertIsNotNone(r1)
        assert r1 is not None
        self.assertEqual(r1[0].astimezone(oa.TR_TZ).date(), dt.date(2026, 4, 2))
        assert r1[1] is not None
        self.assertEqual(r1[1].astimezone(oa.TR_TZ).date(), dt.date(2026, 12, 31))
        self.assertTrue(oa.is_event_active_in_window(r1[0], r1[1], now_utc=self.now_utc))

        # 2) Yıl atlayan aralık: 29 Ara - 07 Şub
        r2 = oa.parse_turkish_date_range("29 Ara - 07 Şub", now_utc=self.now_utc)
        self.assertIsNotNone(r2)
        assert r2 is not None
        self.assertEqual(r2[0].astimezone(oa.TR_TZ).date(), dt.date(2026, 12, 29))
        assert r2[1] is not None
        self.assertEqual(r2[1].astimezone(oa.TR_TZ).date(), dt.date(2027, 2, 7))

        # 3) Türkçe kesme işaretli ek: "29 Aralık’tan itibaren"
        r3 = oa.parse_turkish_date_range(
            "Dijital Deneyim Merkezi, 29 Aralık’tan itibaren ziyarete açılıyor.",
            now_utc=self.now_utc,
        )
        self.assertIsNotNone(r3)
        assert r3 is not None
        self.assertEqual(r3[0].astimezone(oa.TR_TZ).date(), dt.date(2026, 12, 29))

        # 4) Aynı gün saat aralığı: "28 Aralık 2026 13:00 - 14:30"
        r4 = oa.parse_turkish_date_range("28 Aralık 2026 13:00 - 14:30", now_utc=self.now_utc)
        self.assertIsNotNone(r4)
        assert r4 is not None
        self.assertEqual(r4[0].astimezone(oa.TR_TZ).hour, 13)
        assert r4[1] is not None
        self.assertEqual(r4[1].astimezone(oa.TR_TZ).hour, 14)
        self.assertEqual(r4[1].astimezone(oa.TR_TZ).minute, 30)

    def test_izmir_openapi_and_acikveri_ongoing_exhibition(self) -> None:
        izmir_cfg = self.all_cities["izmir"]
        src_open = {
            "city_id": "izmir",
            "institution": "İzmir Büyükşehir Belediyesi",
            "site_url": "https://kultursanat.izmir.bel.tr/",
        }
        items = [
            {
                "Id": 6835,
                "Tur": "SERGİ",
                "Adi": "İzmir Mutfak Müzesi Tanıtım Sergisi",
                "EtkinlikBaslamaTarihi": "2026-04-02T10:00:00",
                "EtkinlikBitisTarihi": "2026-12-31T17:00:00",
                "EtkinlikMerkezi": "Kültürpark Göl Gazinosu",
                "KisaAciklama": "Tanıtım sergisi ziyarete açık.",
                "UcretsizMi": True,
                "BiletSatisLinki": None,
                "Resim": "https://kultursanat.izmir.bel.tr/test.jpg",
                "EtkinlikUrl": "mutfak-muzesi",
            }
        ]
        evs = oa.parse_izmir_openapi(items, src_open, izmir_cfg, now_utc=self.now_utc)
        self.assertEqual(len(evs), 1)
        self.assertEqual(evs[0].price_type, "free")
        self.assertEqual(evs[0].business_key, "official_culture")
        self.assertIn("Bitiş Tarihi: 31 Aralık 2026", evs[0].description)
        payload = evs[0].to_post_payload("biz-izmir")
        self.assertIn("event_end_at", payload["meta"])

        av_items = [
            {
                "id": "av-1",
                "ad": "Kültürpark 90 Yaşında Sergisi",
                "kisaAciklama": "5 Eylül-31 Aralık 2026\r\nYer: Pakistan Pavyonu",
                "aciklama": "<p>Tarihi fotoğraf sergisi.</p>",
                "gorselUrl": "https://kultursanat.izmir.bel.tr/kp90.jpg",
            }
        ]
        av_evs = oa.parse_izmir_acikveri(av_items, src_open, izmir_cfg, now_utc=self.now_utc)
        self.assertEqual(len(av_evs), 1)
        self.assertEqual(av_evs[0].location_name, "Pakistan Pavyonu")
        self.assertEqual(av_evs[0].price_type, "free")

    def test_ics_calendar_multiday_bursa(self) -> None:
        ics = "\r\n".join(
            [
                "BEGIN:VCALENDAR",
                "VERSION:2.0",
                "BEGIN:VEVENT",
                "UID:ev-1@bursa.bel.tr",
                "DTSTART:20260127T070000Z",
                "DTEND:20261230T210000Z",
                "SUMMARY:Bursa'nın Fethi'nin 700. Yılı ",
                " Etkinlik Programı",
                "LOCATION:Merinos AKKM",
                "URL:https://www.bursa.bel.tr/etkinlik/700-yil",
                "CATEGORIES:Sergi",
                "END:VEVENT",
                "END:VCALENDAR",
            ]
        )
        src = {
            "city_id": "bursa",
            "institution": "Bursa Büyükşehir Belediyesi",
            "url": "https://www.bursa.bel.tr/etkinlik/takvim.ics",
        }
        evs = oa.parse_ics_calendar(ics, src, self.all_cities["bursa"], now_utc=self.now_utc)
        self.assertEqual(len(evs), 1)
        self.assertIn("700. Yılı Etkinlik Programı", evs[0].title)
        self.assertEqual(evs[0].location_name, "Merinos AKKM")
        self.assertEqual(evs[0].expires_at, dt.datetime(2026, 12, 30, 21, 0, tzinfo=se.UTC_TZ))

    def test_konya_nextjs_and_samsun_api(self) -> None:
        konya_html = (
            '<html><body><script id="__NEXT_DATA__" type="application/json">'
            + json.dumps(
                {
                    "props": {
                        "pageProps": {
                            "events": [
                                {
                                    "id": 1209,
                                    "name": {"tr": "Konya Okulu Söyleşisi"},
                                    "shortDesc": {"tr": "<p>Ücretsiz kültür söyleşisi.</p>"},
                                    "venueName": "Mevlana Kültür Merkezi",
                                    "startedAt": "2026-12-28 20:00",
                                    "endedAt": "2026-12-28 21:30",
                                    "price": None,
                                    "posterUrl": "https://kultursanatkonya.com/p.jpg",
                                }
                            ]
                        }
                    }
                }
            )
            + "</script></body></html>"
        )
        k_evs = oa.parse_konya_nextjs(
            konya_html,
            {"city_id": "konya", "institution": "Konya Büyükşehir Belediyesi"},
            self.all_cities["konya"],
            now_utc=self.now_utc,
        )
        self.assertEqual(len(k_evs), 1)
        self.assertEqual(k_evs[0].price_type, "free")
        self.assertEqual(k_evs[0].location_name, "Mevlana Kültür Merkezi")

        samsun_payload = {
            "data": [
                {
                    "title": "Yeni Yıl Senfoni Konseri",
                    "slug": "guncel/etkinlikler/yeni-yil-senfoni",
                    "content": "<p>Ücretsiz konser.</p>",
                    "seanslar": [
                        {
                            "tesis": {"name": "Atakum Sanat Merkezi", "ilIlce": "Atakum"},
                            "seanslar": [
                                {"tarih": "2026-12-30", "baslangicSaati": "20:00", "bitisSaati": "22:00"}
                            ],
                        }
                    ],
                }
            ]
        }
        s_evs = oa.parse_samsun_api(
            samsun_payload,
            {"city_id": "samsun", "institution": "Samsun Büyükşehir Belediyesi"},
            self.all_cities["samsun"],
            now_utc=self.now_utc,
        )
        self.assertEqual(len(s_evs), 1)
        self.assertEqual(s_evs[0].district, "Atakum")

    def test_wp_json_filters_past_recaps_and_extracts_future(self) -> None:
        wp_items = [
            {
                "date": "2026-12-25T10:00:00",
                "link": "https://kultur.istanbul/etkinlik/sanat-rotasi/",
                "title": {"rendered": "Sanat Rotası"},
                "content": {"rendered": "<p>29 Aralık’ta müze gezisi ücretsiz olarak gerçekleşecek.</p>"},
                "_embedded": {
                    "wp:featuredmedia": [{"source_url": "https://kultur.istanbul/img.jpg"}]
                },
            },
            {
                "date": "2026-12-26T10:00:00",
                "link": "https://kultur.istanbul/etkinlik/eski-konser/",
                "title": {"rendered": "Kış Konseri Coşkuyla Gerçekleştirildi"},
                "content": {"rendered": "<p>29 Aralık tarihli arşiv haberi.</p>"},
            },
        ]
        evs = oa.parse_wp_json(
            wp_items,
            {"city_id": "istanbul", "institution": "Kültür İstanbul"},
            self.all_cities["istanbul"],
            now_utc=self.now_utc,
        )
        self.assertEqual(len(evs), 1)
        self.assertEqual(evs[0].title, "Sanat Rotası")
        self.assertEqual(evs[0].image_url, "https://kultur.istanbul/img.jpg")

    def test_ssr_calendar_parses_cards_and_skips_past(self) -> None:
        html_page = """
        <html><body><main>
          <div class="events-upcoming">
            <a href="/etkinlikler/kis-yuzme-maratonu">
              16 Oca 21. Uluslararası Datça Açık Deniz Kış Yüzme Maratonu 🕒 09:00 📍 Taşlık Plajı, Datça
            </a>
          </div>
          <div class="events-past" id="tbb-event-past-2026-12">
            <a href="/etkinlikler/eski-konser">
              29 Ara Eski Konser Sona Erdi 🕒 20:00 📍 Meydan
            </a>
          </div>
        </main></body></html>
        """ + (" " * 400)
        src = {
            "city_id": "mugla",
            "district": "Datça",
            "institution": "Datça Belediyesi",
            "url": "https://www.datca.bel.tr/etkinlikler",
            "href_include": ["etkinlik"],
        }
        evs = oa.parse_ssr_calendar(html_page, src, self.all_cities["mugla"], now_utc=self.now_utc)
        self.assertEqual(len(evs), 1)
        self.assertEqual(evs[0].district, "Datça")
        self.assertIn("Kış Yüzme Maratonu", evs[0].title)
        self.assertIn("Taşlık Plajı", evs[0].location_name)

    def test_gsb_duyurular_filters_bulletins_and_maps_official_sports(self) -> None:
        gsb_html = (
            "<html><body>"
            + ("<div>pad</div>" * 900)
            + '<a href="/Public/bulten.xlsx">52 HAFTALIK SPOR BÜLTENİ 29 Aralık 2026</a>'
            + '<a href="/Duyuru/306395/bulten.aspx">52 HAFTALIK SPOR BÜLTENİ 29 ARALIK 2026</a>'
            + '<a href="/Duyuru/306401/yeni-yil-kosusu.aspx">Yeni Yıl Halk Koşusu 30 Aralık 2026</a>'
            + "</body></html>"
        )
        evs = oa.parse_gsb_duyurular(
            gsb_html,
            "izmir",
            self.all_cities["izmir"],
            "https://izmir.gsb.gov.tr/duyurular",
            now_utc=self.now_utc,
        )
        self.assertEqual(len(evs), 1)
        self.assertEqual(evs[0].business_key, "official_sports")
        self.assertEqual(evs[0].price_type, "free")
        self.assertIn("Halk Koşusu", evs[0].title)

    def test_etkinlikio_free_detection(self) -> None:
        rss_xml = """<?xml version="1.0" encoding="utf-8"?>
        <rss version="2.0"><channel>
          <item>
            <title>Ücretsiz Yeni Yıl Konseri</title>
            <link>https://etkinlik.io/etkinlik/999/ucretsiz-konser</link>
            <pubDate>Tue, 29 Dec 2026 20:00:00 +0300</pubDate>
            <category>Konser</category>
            <description>Halka açık ve ücretsiz konser.</description>
          </item>
        </channel></rss>"""
        evs = se.parse_etkinlikio_rss(
            rss_xml,
            "izmir",
            self.all_cities["izmir"],
            now_utc=self.now_utc,
        )
        self.assertEqual(len(evs), 1)
        self.assertEqual(evs[0].price_type, "free")

    def test_regression_district_matching_sibling_cards_and_mart_prefix(self) -> None:
        self.assertEqual(
            se.resolve_district(self.all_cities["izmir"], "Karşıyaka İskele Galeri"),
            "Karşıyaka",
        )
        self.assertEqual(
            se.resolve_district(self.all_cities["izmir"], "Konak Metro Sanat Galerisi"),
            "Konak",
        )
        self.assertEqual(self.all_cities["izmir"]["default_district"], "Konak")
        self.assertEqual(self.all_cities["bursa"]["default_district"], "Osmangazi")

        # İki kardeş <a> kartının birbirine karışmaması ve "08 Mart" başlığının kırpılmaması
        html_page = """
        <html><body><div class="list">
          <a href="/etkinlikler/kis-yuzme">16 Oca 21. Kış Yüzme Maratonu 🕒 09:00 📍 Taşlık Plajı, Datça</a>
          <a href="/etkinlikler/badem-cicegi">04 Şub 8. Badem Çiçeği Festivali 🕒 11:00 📍 Datça Merkez</a>
          <a href="/etkinlikler/kadinlar-gunu">08 Mart Dünya Kadınlar Günü Konseri 20:00 📍 Biga Meydanı</a>
        </div></body></html>
        """ + (" " * 400)
        src = {
            "city_id": "mugla",
            "district": "Datça",
            "institution": "Datça Belediyesi",
            "url": "https://www.datca.bel.tr/etkinlikler",
            "href_include": ["etkinlik"],
        }
        evs = oa.parse_ssr_calendar(html_page, src, self.all_cities["mugla"], now_utc=self.now_utc)
        self.assertEqual(len(evs), 3)
        self.assertEqual(evs[0].location_name, "Taşlık Plajı, Datça")
        self.assertEqual(evs[1].location_name, "Datça Merkez")
        self.assertTrue(evs[2].title.startswith("Dünya Kadınlar Günü"))

    def test_istanbul_tur1_api_adapters(self) -> None:
        ist = self.all_cities["istanbul"]

        # 1) Beşiktaş API
        b_payload = {
            "data": {
                "elements": [
                    {
                        "id": 85,
                        "isDeleted": False,
                        "name": "KDYM Aralık Ayı Atölyeleri",
                        "description": "<p>Katılım ücretsizdir.</p>",
                        "locationTitle": "Ortaköy Kültür Merkezi",
                        "startDate": "2026-12-02T15:30:00.000",
                        "endDate": "2026-12-30T16:30:00.000",
                        "coverUrl": "https://r2web.besiktasplus.app/a.jpg",
                    }
                ]
            }
        }
        b_evs = oa.parse_besiktas_api(
            b_payload,
            {"city_id": "istanbul", "institution": "Beşiktaş Belediyesi"},
            ist,
            now_utc=self.now_utc,
        )
        self.assertEqual(len(b_evs), 1)
        self.assertEqual(b_evs[0].district, "Beşiktaş")
        self.assertEqual(b_evs[0].price_type, "free")

        # 2) Kültür İstanbul AJAX
        ki_payload = {
            "found_events": True,
            "html": (
                '<div class="wpem-event-layout-wrapper">'
                '<a href="https://kultur.istanbul/etkinlik/sanat-rotasi-5/">'
                '<h3 class="wpem-heading-text">Sanat Rotası</h3>'
                '<span class="wpem-event-date-time">29-12-2026 14:30</span>'
                '<span class="wpem-event-location">Rahmi M. Koç Müzesi</span>'
                '<span class="event-type-ucretsiz">Ücretsiz</span>'
                "</a></div>"
            ),
        }
        ki_evs = oa.parse_kultur_istanbul_ajax(
            ki_payload,
            {"city_id": "istanbul", "institution": "Kültür İstanbul"},
            ist,
            now_utc=self.now_utc,
        )
        self.assertEqual(len(ki_evs), 1)
        self.assertEqual(ki_evs[0].title, "Sanat Rotası")
        self.assertEqual(ki_evs[0].price_type, "free")

        # 3) AKM CMS API
        akm_payload = {
            "attributes": {
                "list": [
                    {
                        "id": "akm1",
                        "title": "Rüzgar Ağacı",
                        "slug": "ruzgar-agaci",
                        "isFree": False,
                        "ticketLink": "https://biletinial.com/tr-tr/opera-bale/ruzgar-agaci",
                        "activityVariantDateCalendar": [
                            {"startDate": "2026-12-28T20:00:00Z", "endDate": None}
                        ],
                    }
                ]
            }
        }
        akm_evs = oa.parse_akm_api(
            akm_payload,
            {"city_id": "istanbul", "institution": "Atatürk Kültür Merkezi (AKM)"},
            ist,
            now_utc=self.now_utc,
        )
        self.assertEqual(len(akm_evs), 1)
        self.assertEqual(akm_evs[0].district, "Beyoğlu")
        self.assertEqual(akm_evs[0].price_type, "paid")
        self.assertEqual(akm_evs[0].ticket_url, "https://biletinial.com/tr-tr/opera-bale/ruzgar-agaci")

        # 4) İBB Strapi
        ibb_payload = {
            "data": [
                {
                    "attributes": {
                        "title": "Bulgur Palas Fotoğraf Sergisi",
                        "slug": "bulgur-palas-sergisi",
                        "publishedAt": "2026-12-20T10:00:00Z",
                        "excerpt": "<p>20 Aralık 2026 - 15 Şubat 2027 tarihleri arasında ücretsiz ziyaret edilebilir.</p>",
                        "content": "",
                    }
                }
            ]
        }
        ibb_evs = oa.parse_ibb_strapi(
            ibb_payload,
            {"city_id": "istanbul", "institution": "İstanbul Büyükşehir Belediyesi"},
            ist,
            now_utc=self.now_utc,
        )
        self.assertEqual(len(ibb_evs), 1)
        self.assertEqual(ibb_evs[0].price_type, "free")

    def test_ankara_izmir_kocaeli_and_operabale_adapters(self) -> None:
        # 1) OperaBale ulusal API (sadece ilgili il)
        op_items = [
            {
                "eserAdi": "TEHLİKELİ OYUN - DELİ DUMRUL",
                "mudurlukAdi": "ANKARA",
                "sahneAdi": "OPERA SAHNESİ",
                "oyunTarihi": "2026-12-29T20:00:00",
                "seoUrl": "deli-dumrul-1",
                "eserAnaGrupAdi": "Opera",
                "afisler": ["https://cdn.example.com/op.webp"],
            },
            {
                "eserAdi": "İSTANBUL TEMSİLİ",
                "mudurlukAdi": "İSTANBUL",
                "sahneAdi": "SÜREYYA",
                "oyunTarihi": "2026-12-29T20:00:00",
                "seoUrl": "ist-1",
            },
        ]
        op_evs = oa.parse_operabale_api(
            op_items,
            {"city_id": "ankara", "institution": "Ankara Devlet Opera ve Balesi"},
            self.all_cities["ankara"],
            now_utc=self.now_utc,
        )
        self.assertEqual(len(op_evs), 1)
        self.assertEqual(op_evs[0].price_type, "paid")
        self.assertEqual(op_evs[0].location_name, "OPERA SAHNESİ")

        # 2) Balçova JSON API
        bv_evs = oa.parse_balcova_api(
            {
                "data": [
                    {
                        "_id": "b1",
                        "title": "Balçova Yeni Yıl Konseri",
                        "description": "Ücretsiz halk konseri.",
                        "startDate": "2026-12-30T00:00:00.000Z",
                        "endDate": "2026-12-30T00:00:00.000Z",
                        "time": "20:00",
                        "location": "Balçova Cumhuriyet Meydanı",
                        "isFree": True,
                        "slug": "yeni-yil-konseri",
                        "image": "/uploads/test.jpg",
                    }
                ]
            },
            {"city_id": "izmir", "institution": "Balçova Belediyesi"},
            self.all_cities["izmir"],
            now_utc=self.now_utc,
        )
        self.assertEqual(len(bv_evs), 1)
        self.assertEqual(bv_evs[0].district, "Balçova")
        self.assertEqual(bv_evs[0].price_type, "free")

        # 3) Selçuk JSON API
        sl_evs = oa.parse_selcuk_api(
            [
                {
                    "eventType": "Festival",
                    "location": "Pamucak",
                    "title": "Efes Selçuk Deve Güreşleri Festivali",
                    "eventDay": 17,
                    "eventMonth": "Ocak",
                    "eventYear": 2027,
                    "eventTime": "10:00",
                    "image": "/img/a.png",
                    "link": "/deve-guresleri",
                }
            ],
            {"city_id": "izmir", "institution": "Selçuk Belediyesi"},
            self.all_cities["izmir"],
            now_utc=self.now_utc,
        )
        self.assertEqual(len(sl_evs), 1)
        self.assertEqual(sl_evs[0].district, "Selçuk")

        # 4) Gebze JSON (Kocaeli)
        gb_evs = oa.parse_gebze_json(
            [
                {
                    "id": 1077,
                    "baslik": "Prenses ve Şövalye",
                    "kategori": "Çocuk Sineması",
                    "konum": "İstasyon BSM",
                    "tarih": "2026-12-29",
                    "saat": "13:00",
                    "aciklama": "",
                    "url": "etkinlik/prenses_1077.html",
                    "resim": "etkinlik/1.jpg",
                }
            ],
            {"city_id": "kocaeli", "institution": "Gebze Belediyesi"},
            self.all_cities["kocaeli"],
            now_utc=self.now_utc,
        )
        self.assertEqual(len(gb_evs), 1)
        self.assertEqual(gb_evs[0].district, "Gebze")

        # 5) Kocaeli Müzeleri API
        km_evs = oa.parse_kocaeli_muze_api(
            {
                "model": {
                    "list": [
                        {
                            "etkinlikId": 55,
                            "atolyeAdi": "Kağıt Yapım Atölyesi",
                            "acilisTarihi": "2026-12-30T00:00:00",
                            "baslangicSaati": "11:00",
                            "bitisSaati": "12:30",
                            "muzeAdi": "SEKA Kağıt Müzesi",
                            "etkinlikGorseliUrl": "https://cdn.example.com/seka.jpg",
                        }
                    ]
                }
            },
            {"city_id": "kocaeli", "institution": "Kocaeli Müzeleri"},
            self.all_cities["kocaeli"],
            now_utc=self.now_utc,
        )
        self.assertEqual(len(km_evs), 1)
        self.assertEqual(km_evs[0].location_name, "SEKA Kağıt Müzesi")

        # 6) Tribe Events REST API
        tr_evs = oa.parse_tribe_events_api(
            {
                "events": [
                    {
                        "title": "İzmir Caz Akşamı",
                        "description": "<p>Konser.</p>",
                        "start_date": "2027-01-10 20:00:00",
                        "end_date": "2027-01-10 22:00:00",
                        "url": "https://iksev.org/event/caz/",
                        "cost": "Ücretsiz",
                        "venue": {"venue": "İKSEV Salonu"},
                    }
                ]
            },
            {"city_id": "izmir", "institution": "İKSEV", "default_price_type": "paid"},
            self.all_cities["izmir"],
            now_utc=self.now_utc,
        )
        self.assertEqual(len(tr_evs), 1)
        self.assertEqual(tr_evs[0].price_type, "free")

    def test_akdeniz_ege_and_marmara_karadeniz_adapters(self) -> None:
        # 1) Denizli BB API (ayarlarJson dict + string + X-Api-Key endpoint)
        dn_evs = oa.parse_denizli_api(
            {
                "items": [
                    {
                        "id": 101,
                        "slug": "yeni-turku-konseri",
                        "baslik": "Yeni Türkü Konseri",
                        "ozet": "Ücretsiz açık hava konseri. 28 Aralık 2026 20:00",
                        "icerikMetni": "<p>Çamlık Bulvarı'nda buluşuyoruz.</p>",
                        "ayarlarJson": {"yer": "Çamlık Bulvarı", "yas": "Genel"},
                        "medyalar": [{"url": "/img/yeniturku.jpg"}],
                    }
                ],
                "toplam": 1,
            },
            {"city_id": "denizli", "institution": "Denizli Büyükşehir Belediyesi"},
            self.all_cities["denizli"],
            now_utc=self.now_utc,
        )
        self.assertEqual(len(dn_evs), 1)
        self.assertEqual(dn_evs[0].location_name, "Çamlık Bulvarı")
        self.assertEqual(dn_evs[0].price_type, "free")

        # 2) Mezitli /api/post (filters non-event posts and unpublished items)
        mz_evs = oa.parse_mezitli_api(
            [
                {
                    "id": 1,
                    "title": "Yeni Yıl Tiyatro Gösterisi",
                    "slug": "yeni-yil-tiyatro",
                    "content": "<p>29 Aralık 2026 saat 19:00'da ücretsiz tiyatro.</p>",
                    "category": "etkinlik",
                    "cover_image": "/uploads/tiyatro.jpg",
                    "is_published": True,
                    "created_at": "2026-12-25T10:00:00Z",
                },
                {
                    "id": 2,
                    "title": "Asfalt Çalışması Tamamlandı",
                    "slug": "asfalt-calismasi",
                    "content": "<p>29 Aralık 2026 tarihinde yol açıldı.</p>",
                    "category": "haber",
                    "is_published": True,
                    "created_at": "2026-12-25T10:00:00Z",
                },
                {
                    "id": 3,
                    "title": "Taslak Konser",
                    "slug": "taslak-konser",
                    "content": "<p>30 Aralık 2026</p>",
                    "category": "etkinlik",
                    "is_published": False,
                    "created_at": "2026-12-25T10:00:00Z",
                },
            ],
            {"city_id": "mersin", "institution": "Mezitli Belediyesi"},
            self.all_cities["mersin"],
            now_utc=self.now_utc,
        )
        self.assertEqual(len(mz_evs), 1)
        self.assertEqual(mz_evs[0].district, "Mezitli")

        # 3) Balıkesir BB Etkinlik API (start_date + end_date + district)
        bk_evs = oa.parse_balikesir_api(
            {
                "success": True,
                "data": {
                    "events": [
                        {
                            "event_id": 42,
                            "slug": "aralik-orkestra-takvimi",
                            "event_title": "Aralık Ayı Orkestra Takvimi",
                            "description": "Tüm vatandaşlarımıza ÜCRETSİZDİR.",
                            "district": "Altıeylül",
                            "start_date": "2026-12-28T19:00:00",
                            "end_date": "2026-12-30T21:00:00",
                            "status": "active",
                        }
                    ]
                },
            },
            {"city_id": "balikesir", "institution": "Balıkesir Büyükşehir Belediyesi"},
            self.all_cities["balikesir"],
            now_utc=self.now_utc,
        )
        self.assertEqual(len(bk_evs), 1)
        self.assertEqual(bk_evs[0].district, "Altıeylül")
        self.assertGreater(bk_evs[0].expires_at, bk_evs[0].event_start_at)
        self.assertEqual(bk_evs[0].price_type, "free")

        # 4) Serdivan Strapi API (baslangic_tarihi / bitis_tarihi)
        sd_evs = oa.parse_serdivan_strapi(
            {
                "data": [
                    {
                        "id": 7,
                        "attributes": {
                            "adi": "Kış Kitap Günleri",
                            "icerik": "<p>Serdivan Kültür Merkezi'nde imza günleri.</p>",
                            "url": "kis-kitap-gunleri",
                            "baslangic_tarihi": "2026-12-28T10:00:00Z",
                            "bitis_tarihi": "2027-01-03T18:00:00Z",
                            "yer": "Serdivan Kültür Merkezi",
                        },
                    }
                ]
            },
            {"city_id": "sakarya", "institution": "Serdivan Belediyesi"},
            self.all_cities["sakarya"],
            now_utc=self.now_utc,
        )
        self.assertEqual(len(sd_evs), 1)
        self.assertEqual(sd_evs[0].district, "Serdivan")
        self.assertGreater(sd_evs[0].expires_at, sd_evs[0].event_start_at)

        # 5) İlkadım Django paginate API (Samsun)
        il_evs = oa.parse_ilkadim_api(
            {
                "count": 1,
                "next": None,
                "results": [
                    {
                        "id": 99,
                        "title": "Çocuk Şenliği ve Kukla Gösterisi",
                        "content": "<p>30 Aralık 2026 saat 14:00'te İlkadım Kültür Merkezi'nde.</p>",
                        "slug": "cocuk-senligi",
                    }
                ],
            },
            {"city_id": "samsun", "institution": "İlkadım Belediyesi"},
            self.all_cities["samsun"],
            now_utc=self.now_utc,
        )
        self.assertEqual(len(il_evs), 1)
        self.assertEqual(il_evs[0].district, "İlkadım")

        # 6) Bursa OperaBale filter
        bu_evs = oa.parse_operabale_api(
            [
                {
                    "mudurlukAdi": "BURSA",
                    "eserAdi": "Yeni Yıl Senfoni Konseri",
                    "oyunTarihi": "2026-12-29T20:00:00",
                    "sahneAdi": "Merinos AKKM",
                    "seoUrl": "bursa-senfoni",
                    "eserAnaGrupAdi": "KONSER",
                }
            ],
            {"city_id": "bursa", "institution": "Bursa Devlet Opera ve Balesi / Senfoni"},
            self.all_cities["bursa"],
            now_utc=self.now_utc,
        )
        self.assertEqual(len(bu_evs), 1)
        self.assertEqual(bu_evs[0].location_name, "Merinos AKKM")

    def test_tsf_chess_rss_html_and_national_calendar(self) -> None:
        # 1) Config bütünlüğü
        cfg = oa.load_official_sources_config()
        tsf_cfg = cfg.get("tsf") or {}
        self.assertTrue(tsf_cfg.get("enabled"))
        self.assertEqual((tsf_cfg.get("slug_overrides") or {}).get("afyonkarahisar"), "afyon")

        # 2) Slash'lı gün aralığı ("2/3 Ocak 2027")
        slash_r = oa.parse_turkish_date_range(
            "Ankara İl Birinciliği 2/3 Ocak 2027 tarihlerinde yapılacaktır.",
            now_utc=self.now_utc,
        )
        self.assertIsNotNone(slash_r)
        assert slash_r is not None
        self.assertEqual(slash_r[0].astimezone(oa.TR_TZ).date(), dt.date(2027, 1, 2))
        assert slash_r[1] is not None
        self.assertEqual(slash_r[1].astimezone(oa.TR_TZ).date(), dt.date(2027, 1, 3))

        # 3) TSF RSS: yaklaşan ücretsiz + katkı paylı turnuva geçer; antrenör kursu ve geçmiş özet elenir
        rss_xml = """<?xml version="1.0" encoding="utf-8"?>
        <rss version="2.0"><channel>
          <item>
            <title>DENİZLİ YAŞ GRUPLARI SATRANÇ TURNUVASI</title>
            <link>https://denizli.tsf.org.tr/84-satranc/1187-yas-gruplari</link>
            <pubDate>Fri, 11 Dec 2026 21:44:36 +0300</pubDate>
            <description><![CDATA[
              <p><img src="/images/yas2027.jpg" /></p>
              <p>İlimizde 16-17 Ocak 2027 tarihlerinde Pamukkale Satranç Salonu'nda yapılacaktır.</p>
            ]]></description>
          </item>
          <item>
            <title>Özel Kulüp Hızlı Satranç Turnuvası</title>
            <link>https://denizli.tsf.org.tr/84-satranc/1188-kulup</link>
            <pubDate>Tue, 22 Dec 2026 10:00:00 +0300</pubDate>
            <description><![CDATA[
              <p>Turnuva 9/10 Ocak 2027 tarihinde yapılacaktır. Turnuva Yeri : Merkezefendi Gençlik Merkezi. Katkı payı 350 TL olarak belirlenmiştir.</p>
            ]]></description>
          </item>
          <item>
            <title>2027 Yılı Antrenörlük Kursları Ön Talep Başvuruları Başladı</title>
            <link>https://denizli.tsf.org.tr/84-satranc/1189-kurs</link>
            <pubDate>Tue, 22 Dec 2026 13:00:00 +0300</pubDate>
            <description><![CDATA[<p>Son başvuru 31 Aralık 2026.</p>]]></description>
          </item>
          <item>
            <title>Kış Satranç Turnuvası Coşkuyla Tamamlandı</title>
            <link>https://denizli.tsf.org.tr/84-satranc/1190-ozet</link>
            <pubDate>Mon, 21 Dec 2026 13:00:00 +0300</pubDate>
            <description><![CDATA[<p>30 Aralık 2026 değerlendirmesi.</p>]]></description>
          </item>
          <item>
            <title>2027 Türkiye Küçükler ve Yıldızlar Satranç Şampiyonası Antalya'da Düzenlenecek</title>
            <link>https://denizli.tsf.org.tr/84-satranc/1191-antalya</link>
            <pubDate>Mon, 21 Dec 2026 13:00:00 +0300</pubDate>
            <description><![CDATA[<p>23-30 Ocak 2027 tarihlerinde Antalya'da yapılacaktır.</p>]]></description>
          </item>
        </channel></rss>"""
        rss_evs = oa.parse_tsf_rss(
            rss_xml,
            "denizli",
            self.all_cities["denizli"],
            "https://denizli.tsf.org.tr/",
            now_utc=self.now_utc,
        )
        self.assertEqual(len(rss_evs), 2)
        self.assertEqual(rss_evs[0].source, "official_tsf")
        self.assertEqual(rss_evs[0].business_key, "official_sports")
        self.assertEqual(rss_evs[0].price_type, "free")
        self.assertEqual(rss_evs[0].location_name, "Pamukkale Satranç Salonu")
        self.assertEqual(rss_evs[0].image_url, "https://denizli.tsf.org.tr/images/yas2027.jpg")
        self.assertEqual(rss_evs[1].price_type, "paid")
        self.assertIn("350 TL", rss_evs[1].price_text)
        self.assertEqual(rss_evs[1].location_name, "Merkezefendi Gençlik Merkezi")

        # 4) HTML SSR fallback (RSS kapalı iller: Çanakkale/Kocaeli/Sinop)
        html_fallback = """
        <html><body>
          <div class="items-leading">
            <div>
              <h2>ÇANAKKALE YENİ YIL SATRANÇ TURNUVASI</h2>
              <p>Turnuva Tarihi: 9-10 Ocak 2027. Turnuva Yeri: Anafartalar Spor Salonu.</p>
            </div>
            <div>
              <h2>DÜNYA HIZLI SATRANÇ CANLI YAYIN LİNKİ</h2>
              <p>28 Aralık 2026 canlı yayın.</p>
            </div>
          </div>
        </body></html>
        """ + (" " * 2000)
        fb_evs = oa.parse_tsf_html_fallback(
            html_fallback,
            "canakkale",
            self.all_cities["canakkale"],
            "https://canakkale.tsf.org.tr/",
            now_utc=self.now_utc,
        )
        self.assertEqual(len(fb_evs), 1)
        self.assertEqual(fb_evs[0].location_name, "Anafartalar Spor Salonu")
        self.assertEqual(fb_evs[0].business_key, "official_sports")
        self.assertTrue(fb_evs[0].source_url.startswith("https://canakkale.tsf.org.tr/#tsf-20270109-"))

        # 5) Ulusal takvim şehir eşleştirme ve tatil filtresi
        takvim_html = """
        <html><body>
          <a class="event-row" href="/etkinlik/1089">23 OCA 2026 - 2027 Türkiye Küçükler Satranç Şampiyonası 23–30 Ocak 2027 · Antalya</a>
          <a class="event-row" href="/etkinlik/1087">26 ARA 2026 Dünya Hızlı Yıldırım Satranç Şampiyonası 26–30 Aralık 2026 · İstanbul</a>
          <a class="event-row" href="/etkinlik/1094">9 MAR Ramazan Bayramı 9–11 Mart 2027</a>
        </body></html>
        """
        ant_evs = oa.parse_tsf_national_calendar(
            takvim_html,
            "antalya",
            self.all_cities["antalya"],
            now_utc=self.now_utc,
        )
        self.assertEqual(len(ant_evs), 1)
        self.assertEqual(ant_evs[0].title, "2026 - 2027 Türkiye Küçükler Satranç Şampiyonası")
        self.assertEqual(ant_evs[0].source_url, "https://www.tsf.org.tr/etkinlik/1089")
        self.assertEqual(ant_evs[0].business_key, "official_sports")

    def test_baun_agri_etas_and_ssr_detail_follow(self) -> None:
        # 1) BAÜN form-api
        baun_evs = oa.parse_baun_api(
            {
                "data": [
                    {
                        "ID": 1972,
                        "Name": "W.A. Mozart Saraydan Kız Kaçırma",
                        "Description": "<p>Opera yayını tüm katılımcılara ücretsizdir.</p>",
                        "StartDatetime": "2027-02-28T17:00:00+03:00",
                        "EndDatetime": "2027-02-28T19:30:00+03:00",
                        "EventPlace": "Necatibey Kültür Salonu",
                    }
                ]
            },
            {
                "city_id": "balikesir",
                "institution": "Balıkesir Üniversitesi (BAÜN)",
                "site_url": "https://www.balikesir.edu.tr/tr/etkinlikler",
            },
            self.all_cities["balikesir"],
            now_utc=self.now_utc,
        )
        self.assertEqual(len(baun_evs), 1)
        self.assertEqual(baun_evs[0].location_name, "Necatibey Kültür Salonu")
        self.assertEqual(baun_evs[0].price_type, "free")

        # 2) Ağrı ETAS gömülü JSON
        etas_html = (
            '<html><script>var events = ['
            '{"title":"II. Espor Festivali","url":"#","description":"Saat: 14:00 - II. Espor Festivali",'
            '"extendedProps":{"tooltip":"Saat: 14:00"},"start":"2026-12-30","end":"2026-12-31"}'
            '];</script></html>'
        )
        agri_evs = oa.parse_agri_etas(
            etas_html,
            {
                "city_id": "agri",
                "institution": "Ağrı İbrahim Çeçen Üniversitesi",
                "url": "https://etas.agri.edu.tr/?dil=tr-TR",
            },
            self.all_cities["agri"],
            now_utc=self.now_utc,
        )
        self.assertEqual(len(agri_evs), 1)
        self.assertEqual(agri_evs[0].title, "II. Espor Festivali")
        self.assertEqual(agri_evs[0].event_start_at.astimezone(oa.TR_TZ).hour, 14)

        # 3) Detay takip ayrıştırıcısı (KMÜ/DPÜ/OHÜ/Muş/Kastamonu)
        detail_html = """
        <html><body><main>
          <h1>Mekke'nin Fethi ve Kudüs Gecesi</h1>
          <p>Başlangıç Tarihi: 31.12.2026 19:30 - 20:30</p>
          <p>Yer: 1071 Malazgirt Kongre ve Kültür Merkezi</p>
        </main></body></html>
        """ + (" " * 200)
        det_ev = oa.parse_ssr_detail_page(
            detail_html,
            "https://www.alparslan.edu.tr/tr/page/event/mekkenin-fethi-12",
            "Mekke'nin Fethi",
            {"city_id": "mus", "institution": "Muş Alparslan Üniversitesi"},
            self.all_cities["mus"],
            now_utc=self.now_utc,
        )
        self.assertIsNotNone(det_ev)
        assert det_ev is not None
        self.assertEqual(det_ev.city_id, "mus")
        self.assertEqual(det_ev.event_start_at.astimezone(oa.TR_TZ).date(), dt.date(2026, 12, 31))

    def test_taf_kosu_and_tuyap_fairs_adapters(self) -> None:
        # 1) TAF Yol Yarışları (ücretli 21K + ücretsiz halk koşusu -> official_sports)
        taf_html = """
        <html><body>
          <div class="card">
            <a href="/47-trabzon-yari-maratonu">İncele</a>
            <div>Açık 47. TRABZON YARI MARATONU <span>calendar_today</span> 21 Mart 2027 <span>location_on</span> TRABZON <span>straighten</span> 21k Kayıt Ücreti ₺750 /kayıt</div>
          </div>
          <div class="card">
            <a href="/47-trabzon-yari-maratonu-halk-kosusu-4k">İncele</a>
            <div>Açık 47. TRABZON YARI MARATONU HALK KOŞUSU 4k <span>calendar_today</span> 21 Mart 2027 <span>location_on</span> TRABZON <span>straighten</span> 4k Kayıt Ücreti Ücretsiz /kayıt</div>
          </div>
        </body></html>
        """
        tr_evs = oa.parse_taf_kosu_html(taf_html, "trabzon", self.all_cities["trabzon"], now_utc=self.now_utc)
        self.assertEqual(len(tr_evs), 2)
        self.assertEqual(tr_evs[0].business_key, "official_sports")
        self.assertEqual(tr_evs[0].price_type, "paid")
        self.assertIn("750 TL", tr_evs[0].price_text)
        self.assertEqual(tr_evs[1].price_type, "free")

        # 2) TÜYAP Fuarları (Adana + İstanbul Büyükçekmece + İstanbul IFM şehir yönlendirmesi)
        tuyap_html = """
        <html><body>
          <div class="fair">
            <a href="https://tuyap.com.tr/fuarlar/cukurova-kitap-fuari">ÇUKUROVA KİTAP FUARI 2027</a>
            <span>Fuarı İncele : ÇUKUROVA KİTAP FUARI 2027 09 – 17 Ocak 2027 Adana Uluslararası Fuar ve Kongre Merkezi</span>
          </div>
          <div class="fair">
            <a href="https://tuyap.com.tr/fuarlar/karavanist-fuari">KARAVANIST 2027</a>
            <span>Fuarı İncele : KARAVANIST 2027 03 – 07 Şubat 2027 Tüyap Fuar ve Kongre Merkezi</span>
          </div>
        </body></html>
        """
        adana_fairs = oa.parse_tuyap_fairs_html(tuyap_html, "adana", self.all_cities["adana"], now_utc=self.now_utc)
        ist_fairs = oa.parse_tuyap_fairs_html(tuyap_html, "istanbul", self.all_cities["istanbul"], now_utc=self.now_utc)
        self.assertEqual(len(adana_fairs), 1)
        self.assertEqual(adana_fairs[0].title, "ÇUKUROVA KİTAP FUARI 2027")
        self.assertEqual(len(ist_fairs), 1)
        self.assertEqual(ist_fairs[0].title, "KARAVANIST 2027")
        self.assertEqual(ist_fairs[0].district, "Büyükçekmece")


if __name__ == "__main__":
    unittest.main()
