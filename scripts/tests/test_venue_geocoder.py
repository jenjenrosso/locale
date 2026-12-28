import datetime as dt
import pathlib
import sys
import unittest

SCRIPTS_DIR = pathlib.Path(__file__).resolve().parents[1]
if str(SCRIPTS_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPTS_DIR))

import sync_events as se  # noqa: E402
import venue_geocoder as vg  # noqa: E402


class VenueGeocoderUnitTests(unittest.TestCase):
    def setUp(self) -> None:
        self.cities = se.load_all_city_configs()

    def test_osm_poi_matching_and_generic_filtering(self) -> None:
        bartin = self.cities["bartin"]
        self.assertTrue(vg.is_generic_venue(vg.normalize_venue_key("Merkez, Bartın"), bartin))
        self.assertTrue(vg.is_generic_venue(vg.normalize_venue_key("Bartın"), bartin))
        self.assertFalse(vg.is_generic_venue(vg.normalize_venue_key("Bartın Kültür Merkezi"), bartin))

        pois = [
            {
                "norm": "bartin kultur merkezi",
                "tokens": {"bartin", "kultur", "merkezi"},
                "category": "culture",
                "lat": 41.6358,
                "lng": 32.3375,
            },
            {
                "norm": "bartin kultur duragi",
                "tokens": {"bartin", "kultur", "duragi"},
                "category": "bus_stop",
                "lat": 41.6000,
                "lng": 32.3000,
            },
        ]
        # Alt salon eki olsa bile ana kültür merkeziyle eşleşmeli
        hit = vg.match_venue_in_osm_pois(vg.normalize_venue_key("Bartın Kültür Merkezi Küçük Salon"), pois)
        self.assertEqual(hit, (41.6358, 32.3375))

    def test_enrich_events_sets_meta_lat_lng_and_maps_url(self) -> None:
        geocoder = vg.VenueGeocoder(enable_nominatim=False)
        geocoder._cache_loaded_cities.add("izmir")
        geocoder._cache["izmir"] = {
            "ahmed adnan saygun sanat merkezi": (38.3972, 27.0819),
        }

        start = dt.datetime(2027, 1, 8, 17, 0, tzinfo=dt.timezone.utc)
        ev = se.SyncedEvent(
            source="official_ssr",
            business_key="official_culture",
            city_id="izmir",
            district="Konak",
            title="08 Ocak 2027 Konseri",
            description="İzDSO",
            event_start_at=start,
            expires_at=start + dt.timedelta(hours=3),
            source_url="https://izdso.ktb.gov.tr/TR-1/konser.html",
            source_label="İzDSO",
            price_type="paid",
            price_text="215 TL",
            location_name="Ahmed Adnan Saygun Sanat Merkezi Büyük Salon",
            location_maps_url="https://maps.google.com/?q=Ahmed+Adnan+Saygun",
        )
        enriched = geocoder.enrich_events([ev], "izmir", self.cities["izmir"])
        self.assertEqual(enriched, 1)
        self.assertEqual(ev.lat, 38.3972)
        self.assertEqual(ev.lng, 27.0819)
        self.assertIn("38.397200,27.081900", ev.location_maps_url)
        payload = ev.to_post_payload("biz-1")
        self.assertEqual(payload["meta"]["lat"], 38.3972)
        self.assertEqual(payload["meta"]["lng"], 27.0819)


if __name__ == "__main__":
    unittest.main()
