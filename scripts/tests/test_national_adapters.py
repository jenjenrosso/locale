import datetime as dt
import pathlib
import sys
import unittest

SCRIPTS_DIR = pathlib.Path(__file__).resolve().parents[1]
if str(SCRIPTS_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPTS_DIR))

import national_adapters as na  # noqa: E402
import sync_events as se  # noqa: E402


class NationalPaket2AdaptersTests(unittest.TestCase):
    def setUp(self) -> None:
        self.cities = se.load_all_city_configs()
        self.now = dt.datetime(2026, 12, 28, 9, 0, tzinfo=dt.timezone.utc)

    def test_badminton_tyf_tmtf_oryantiring_tdf_devtiyatro_egenc(self) -> None:
        # 1) Badminton
        bad_items = [
            {
                "n": "Okullararası Yıldızlar Grup Müsabakası",
                "y": "Gürsu Sporcu Fabrikası / Bursa, Türkiye",
                "a": "2027-01-12",
                "b": "2027-01-15",
                "u": "https://www.badminton.org.tr/yarisma-detay?competitionPk=99",
            },
            {
                "n": "Avrupa Şampiyonası",
                "y": "Paris, Fransa",
                "a": "2027-01-20",
                "b": "2027-01-22",
                "u": "https://www.badminton.org.tr/yarisma-detay?competitionPk=100",
            },
        ]
        bursa_bad = na.parse_badminton_items(bad_items, "bursa", self.cities["bursa"], now_utc=self.now)
        self.assertEqual(len(bursa_bad), 1)
        self.assertEqual(bursa_bad[0].business_key, "official_sports")

        # 2) TYF Yüzme
        tyf_html = """
        <table><tr>
          <td><span data-id="1006125" data-name="KIŞ YÜZME ŞAMPİYONASI">KIŞ YÜZME ŞAMPİYONASI</span></td>
          <td>05.02.2027 - 07.02.2027 / Giresun</td>
        </tr></table>
        """
        gir_tyf = na.parse_tyf_yuzme_html(tyf_html, "giresun", self.cities["giresun"], now_utc=self.now)
        self.assertEqual(len(gir_tyf), 1)
        self.assertIn("1006125", gir_tyf[0].source_url)

        # 3) TMTF Masa Tenisi
        tmtf_html = """
        <article class="x_calendarRow">
          <div><strong>16–17</strong><span>Oca</span></div>
          <div><h2><a href="/takvim/2-lig-3-etap-43">2. Lig 3. Etap</a></h2>
          <p>Ankara · Yenimahalle Spor Kompleksi · Turnuva</p></div>
        </article>
        <article class="x_calendarRow" data-scope="intl">
          <div><strong>20–24</strong><span>Oca</span></div>
          <div><h2><a href="/takvim/almanya-99">Almanya Kampı</a></h2><p>Almanya</p></div>
        </article>
        """
        ank_tmtf = na.parse_tmtf_html(tmtf_html, "ankara", self.cities["ankara"], now_utc=self.now)
        self.assertEqual(len(ank_tmtf), 1)
        self.assertEqual(ank_tmtf[0].title, "2. Lig 3. Etap")

        # 4) Oryantiring
        ory_html = """
        <div class="tof-news">
          <h2 class="tof-news-title">TOŞ 3. Kademe - Muğla</h2>
          <div class="plain-text">23-24 Ocak 2027 tarihlerinde Muğla ilinde yapılacaktır.</div>
        </div>
        """
        mug_ory = na.parse_oryantiring_html(ory_html, "mugla", self.cities["mugla"], now_utc=self.now)
        self.assertEqual(len(mug_ory), 1)

        # 5) TDF Dağcılık CSV (multi-city fan-out)
        tdf_csv = (
            "No,Faaliyetin Adı,Yeri,Tarih\n"
            "1,BÜYÜKLER TÜRKİYE ŞAMPİYONASI,ANKARA / ISPARTA,19-21 ŞUBAT 2027\n"
            "2,BELİRSİZ KAMP,BELİRLENECEK,10-12 MART 2027\n"
        )
        ank_tdf = na.parse_tdf_csv(tdf_csv, "ankara", self.cities["ankara"], now_utc=self.now)
        isp_tdf = na.parse_tdf_csv(tdf_csv, "isparta", self.cities["isparta"], now_utc=self.now)
        self.assertEqual(len(ank_tdf), 1)
        self.assertEqual(len(isp_tdf), 1)

        # 6) Devlet Tiyatroları ld+json
        dt_html = """
        <html><head><script type="application/ld+json">
        {"@type":"TheaterEvent","name":"KONTRABAS","startDate":"2027-01-12T20:00:00+03:00",
         "location":{"name":"ODA TİYATROSU","address":{"addressLocality":"Ankara"}},
         "offers":{"url":"https://biletinial.com/tr-tr/tiyatro/kontrabas"}}
        </script></head></html>
        """
        dt_items = na.parse_devtiyatro_play_html(dt_html, "https://www.devtiyatro.gov.tr/oyunlar/kontrabas")
        self.assertEqual(len(dt_items), 1)
        self.assertEqual(dt_items[0]["locality"], "Ankara")

        # 7) GSB E-Genç (list + detail -> free!)
        egenc_list = '<div class="card"><h4>PİYANO EĞİTİMİ 1. GRUP</h4><a href="/Faaliyet/FaaliyetDetay?faliyetId=abc123">Detay</a></div>'
        cards = na.parse_egenc_list_cards(egenc_list)
        self.assertEqual(len(cards), 1)
        egenc_detail = "<html><body><h2>PİYANO EĞİTİMİ 1. GRUP</h2><p>Başlangıç: 30.12.2026 Bitiş: 15.01.2027 Yer: Çanakkale Gençlik Merkezi</p></body></html>"
        ev_egenc = na.parse_egenc_detail_html(
            egenc_detail,
            cards[0]["title"],
            "https://e-genc.gsb.gov.tr/Faaliyet/FaaliyetDetay?faliyetId=abc123",
            "canakkale",
            self.cities["canakkale"],
            now_utc=self.now,
        )
        self.assertIsNotNone(ev_egenc)
        assert ev_egenc is not None
        self.assertEqual(ev_egenc.price_type, "free")
        self.assertEqual(ev_egenc.business_key, "official_culture")


if __name__ == "__main__":
    unittest.main()
