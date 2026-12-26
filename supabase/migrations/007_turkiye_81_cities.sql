-- ============================================================================
-- Locale — Türkiye Geneli 81 İl Master Verisi & Eczane Koordinat Önbelleği
-- Migration: 007_turkiye_81_cities.sql
-- ============================================================================

-- 1. public.cities tablosuna koordinat, plaka, bbox ve ulusal kaynak alanları
alter table public.cities add column if not exists plate_code int;
alter table public.cities add column if not exists center_lat double precision;
alter table public.cities add column if not exists center_lng double precision;
alter table public.cities add column if not exists bbox_south double precision;
alter table public.cities add column if not exists bbox_west double precision;
alter table public.cities add column if not exists bbox_north double precision;
alter table public.cities add column if not exists bbox_east double precision;
alter table public.cities add column if not exists enjoyvent_slug text;
alter table public.cities add column if not exists etkinlikio_city_id int;

-- 2. Kalıcı Eczane Koordinat Önbelleği (81 ilde Nominatim çağrısını tek sefere indirir)
create table if not exists public.pharmacy_geocode_cache (
  city_id text not null references public.cities(id) on delete cascade,
  norm_name text not null,
  district text not null default '',
  lat double precision not null check (lat between 35.5 and 42.5),
  lng double precision not null check (lng between 25.4 and 45.2),
  source text not null default 'nominatim',
  updated_at timestamptz not null default now(),
  primary key (city_id, norm_name, district)
);

alter table public.pharmacy_geocode_cache enable row level security;

drop policy if exists "pharmacy_geocode_cache_admin_all" on public.pharmacy_geocode_cache;
create policy "pharmacy_geocode_cache_admin_all" on public.pharmacy_geocode_cache
  for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- 3. Harita viewport sorguları için hızlandırılmış indeks
create index if not exists idx_city_pois_city_cat_lat_lng
  on public.city_pois (city_id, category, lat, lng);

-- 4. 81 İl Master Verisi (Tamamı aktif)
insert into public.cities (
  id, name, plate_code, districts, is_active, sort_order,
  center_lat, center_lng, bbox_south, bbox_west, bbox_north, bbox_east,
  enjoyvent_slug, etkinlikio_city_id
) values
  ('canakkale', 'Çanakkale', 17, array['Merkez', 'Ayvacık', 'Bayramiç', 'Biga', 'Bozcaada', 'Çan', 'Eceabat', 'Ezine', 'Gelibolu', 'Gökçeada', 'Lapseki', 'Kepez', 'Yenice']::text[], true, 1, 40.1553, 26.4142, 39.5053, 25.6017, 40.8053, 27.2267, 'canakkale', 22),
  ('istanbul', 'İstanbul', 34, array['Adalar', 'Arnavutköy', 'Ataşehir', 'Avcılar', 'Bağcılar', 'Bahçelievler', 'Bakırköy', 'Başakşehir', 'Bayrampaşa', 'Beşiktaş', 'Beykoz', 'Beylikdüzü', 'Beyoğlu', 'Büyükçekmece', 'Çatalca', 'Çekmeköy', 'Esenler', 'Esenyurt', 'Eyüpsultan', 'Fatih', 'Gaziosmanpaşa', 'Güngören', 'Kadıköy', 'Kağıthane', 'Kartal', 'Küçükçekmece', 'Maltepe', 'Pendik', 'Sancaktepe', 'Sarıyer', 'Silivri', 'Sultanbeyli', 'Sultangazi', 'Şile', 'Şişli', 'Tuzla', 'Ümraniye', 'Üsküdar', 'Zeytinburnu']::text[], true, 2, 41.0082, 28.9784, 40.4582, 28.2909, 41.5582, 29.6659, 'istanbul', 40),
  ('ankara', 'Ankara', 6, array['Akyurt', 'Altındağ', 'Ayaş', 'Bala', 'Beypazarı', 'Çamlıdere', 'Çankaya', 'Çubuk', 'Elmadağ', 'Etimesgut', 'Evren', 'Gölbaşı', 'Güdül', 'Haymana', 'Kahramankazan', 'Kalecik', 'Keçiören', 'Kızılcahamam', 'Mamak', 'Nallıhan', 'Polatlı', 'Pursaklar', 'Sincan', 'Şereflikoçhisar', 'Yenimahalle']::text[], true, 3, 39.9334, 32.8597, 39.0834, 31.7972, 40.7834, 33.9222, 'ankara', 7),
  ('izmir', 'İzmir', 35, array['Aliağa', 'Balçova', 'Bayındır', 'Bayraklı', 'Bergama', 'Beydağ', 'Bornova', 'Buca', 'Çeşme', 'Çiğli', 'Dikili', 'Foça', 'Gaziemir', 'Güzelbahçe', 'Karabağlar', 'Karaburun', 'Karşıyaka', 'Kemalpaşa', 'Kınık', 'Kiraz', 'Konak', 'Menderes', 'Menemen', 'Narlıdere', 'Ödemiş', 'Seferihisar', 'Selçuk', 'Tire', 'Torbalı', 'Urla']::text[], true, 4, 38.4237, 27.1428, 37.7237, 26.2678, 39.1237, 28.0178, 'izmir', 41),
  ('bursa', 'Bursa', 16, array['Büyükorhan', 'Gemlik', 'Gürsu', 'Harmancık', 'İnegöl', 'İznik', 'Karacabey', 'Keles', 'Kestel', 'Mudanya', 'Mustafakemalpaşa', 'Nilüfer', 'Orhaneli', 'Orhangazi', 'Osmangazi', 'Yenişehir', 'Yıldırım']::text[], true, 5, 40.1885, 29.061, 39.5385, 28.2485, 40.8385, 29.8735, 'bursa', 21),
  ('antalya', 'Antalya', 7, array['Akseki', 'Aksu', 'Alanya', 'Demre', 'Döşemealtı', 'Elmalı', 'Finike', 'Gazipaşa', 'Gündoğmuş', 'İbradı', 'Kaş', 'Kemer', 'Kepez', 'Konyaaltı', 'Korkuteli', 'Kumluca', 'Manavgat', 'Muratpaşa', 'Serik']::text[], true, 6, 36.8969, 30.7133, 35.9969, 29.5883, 37.7969, 31.8383, 'antalya', 8),
  ('eskisehir', 'Eskişehir', 26, array['Alpu', 'Beylikova', 'Çifteler', 'Günyüzü', 'Han', 'İnönü', 'Mahmudiye', 'Mihalgazi', 'Mihalıççık', 'Odunpazarı', 'Sarıcakaya', 'Seyitgazi', 'Sivrihisar', 'Tepebaşı']::text[], true, 7, 39.7767, 30.5206, 39.1267, 29.7081, 40.4267, 31.3331, 'eskisehir', 32),
  ('adana', 'Adana', 1, array['Aladağ', 'Ceyhan', 'Çukurova', 'Feke', 'İmamoğlu', 'Karaisalı', 'Karataş', 'Kozan', 'Pozantı', 'Saimbeyli', 'Sarıçam', 'Seyhan', 'Tufanbeyli', 'Yumurtalık', 'Yüreğir']::text[], true, 8, 37.0, 35.3213, 36.35, 34.5088, 37.65, 36.1338, 'adana', 1),
  ('konya', 'Konya', 42, array['Ahırlı', 'Akören', 'Akşehir', 'Altınekin', 'Beyşehir', 'Bozkır', 'Cihanbeyli', 'Çeltik', 'Çumra', 'Derbent', 'Derebucak', 'Doğanhisar', 'Emirgazi', 'Ereğli', 'Güneysınır', 'Hadim', 'Halkapınar', 'Hüyük', 'Ilgın', 'Kadınhanı', 'Karapınar', 'Karatay', 'Kulu', 'Meram', 'Sarayönü', 'Selçuklu', 'Seydişehir', 'Taşkent', 'Tuzlukçu', 'Yalıhüyük', 'Yunak']::text[], true, 9, 37.8746, 32.4932, 36.8746, 31.2432, 38.8746, 33.7432, 'konya', 53),
  ('gaziantep', 'Gaziantep', 27, array['Araban', 'İslahiye', 'Karkamış', 'Nizip', 'Nurdağı', 'Oğuzeli', 'Şahinbey', 'Şehitkamil', 'Yavuzeli']::text[], true, 10, 37.0662, 37.3833, 36.5662, 36.7583, 37.5662, 38.0083, 'gaziantep', 33),
  ('mersin', 'Mersin', 33, array['Akdeniz', 'Anamur', 'Aydıncık', 'Bozyazı', 'Çamlıyayla', 'Erdemli', 'Gülnar', 'Mezitli', 'Mut', 'Silifke', 'Tarsus', 'Toroslar', 'Yenişehir']::text[], true, 11, 36.8121, 34.6415, 36.0121, 33.6415, 37.6121, 35.6415, 'mersin', 58),
  ('kocaeli', 'Kocaeli', 41, array['Başiskele', 'Çayırova', 'Darıca', 'Derince', 'Dilovası', 'Gebze', 'Gölcük', 'İzmit', 'Kandıra', 'Karamürsel', 'Kartepe', 'Körfez']::text[], true, 12, 40.7654, 29.9408, 40.3154, 29.3783, 41.2154, 30.5033, 'kocaeli', 52),
  ('balikesir', 'Balıkesir', 10, array['Altıeylül', 'Ayvalık', 'Balya', 'Bandırma', 'Bigadiç', 'Burhaniye', 'Dursunbey', 'Edremit', 'Erdek', 'Gömeç', 'Gönen', 'Havran', 'İvrindi', 'Karesi', 'Kepsut', 'Manyas', 'Marmara', 'Savaştepe', 'Sındırgı', 'Susurluk']::text[], true, 13, 39.6484, 27.8826, 38.8984, 26.9451, 40.3984, 28.8201, 'balikesir', 12),
  ('mugla', 'Muğla', 48, array['Bodrum', 'Dalaman', 'Datça', 'Fethiye', 'Kavaklıdere', 'Köyceğiz', 'Marmaris', 'Menteşe', 'Milas', 'Ortaca', 'Seydikemer', 'Ula', 'Yatağan']::text[], true, 14, 37.2153, 28.3636, 36.4153, 27.3636, 38.0153, 29.3636, 'mugla', 59),
  ('aydin', 'Aydın', 9, array['Bozdoğan', 'Buharkent', 'Çine', 'Didim', 'Efeler', 'Germencik', 'İncirliova', 'Karacasu', 'Karpuzlu', 'Koçarlı', 'Köşk', 'Kuşadası', 'Kuyucak', 'Nazilli', 'Söke', 'Sultanhisar', 'Yenipazar']::text[], true, 15, 37.856, 27.8416, 37.256, 27.0916, 38.456, 28.5916, 'aydin', 11),
  ('tekirdag', 'Tekirdağ', 59, array['Çerkezköy', 'Çorlu', 'Ergene', 'Hayrabolu', 'Kapaklı', 'Malkara', 'Marmaraereğlisi', 'Muratlı', 'Saray', 'Süleymanpaşa', 'Şarköy']::text[], true, 16, 40.9833, 27.5167, 40.4333, 26.8292, 41.5333, 28.2042, 'tekirdag', 73),
  ('edirne', 'Edirne', 22, array['Merkez', 'Enez', 'Havsa', 'İpsala', 'Keşan', 'Lalapaşa', 'Meriç', 'Süloğlu', 'Uzunköprü']::text[], true, 17, 41.6771, 26.5557, 41.0771, 25.8057, 42.2771, 27.3057, 'edirne', 28),
  ('samsun', 'Samsun', 55, array['19 Mayıs', 'Alaçam', 'Asarcık', 'Atakum', 'Ayvacık', 'Bafra', 'Canik', 'Çarşamba', 'Havza', 'İlkadım', 'Kavak', 'Ladik', 'Salıpazarı', 'Tekkeköy', 'Terme', 'Vezirköprü', 'Yakakent']::text[], true, 18, 41.2867, 36.33, 40.6367, 35.5175, 41.9367, 37.1425, 'samsun', 67),
  ('trabzon', 'Trabzon', 61, array['Akçaabat', 'Araklı', 'Arsin', 'Beşikdüzü', 'Çarşıbaşı', 'Çaykara', 'Dernekpazarı', 'Düzköy', 'Hayrat', 'Köprübaşı', 'Maçka', 'Of', 'Ortahisar', 'Sürmene', 'Şalpazarı', 'Tonya', 'Vakfıkebir', 'Yomra']::text[], true, 19, 41.0015, 39.7178, 40.5015, 39.0928, 41.5015, 40.3428, 'trabzon', 75),
  ('kayseri', 'Kayseri', 38, array['Akkışla', 'Bünyan', 'Develi', 'Felahiye', 'Hacılar', 'İncesu', 'Kocasinan', 'Melikgazi', 'Özvatan', 'Pınarbaşı', 'Sarıoğlan', 'Sarız', 'Talas', 'Tomarza', 'Yahyalı', 'Yeşilhisar']::text[], true, 20, 38.7312, 35.4787, 37.9812, 34.5412, 39.4812, 36.4162, 'kayseri', 47),
  ('adiyaman', 'Adıyaman', 2, array['Merkez', 'Besni', 'Çelikhan', 'Gerger', 'Gölbaşı', 'Kahta', 'Samsat', 'Sincik', 'Tut']::text[], true, 102, 37.7648, 38.2786, 37.2648, 37.6536, 38.2648, 38.9036, 'adiyaman', 2),
  ('afyonkarahisar', 'Afyonkarahisar', 3, array['Merkez', 'Başmakçı', 'Bayat', 'Bolvadin', 'Çay', 'Çobanlar', 'Dazkırı', 'Dinar', 'Emirdağ', 'Evciler', 'Hocalar', 'İhsaniye', 'İscehisar', 'Kızılören', 'Sandıklı', 'Sinanpaşa', 'Sultandağı', 'Şuhut']::text[], true, 103, 38.7507, 30.5567, 38.0507, 29.6817, 39.4507, 31.4317, 'afyonkarahisar', 3),
  ('agri', 'Ağrı', 4, array['Merkez', 'Diyadin', 'Doğubayazıt', 'Eleşkirt', 'Hamur', 'Patnos', 'Taşlıçay', 'Tutak']::text[], true, 104, 39.7191, 43.0503, 39.0691, 42.2378, 40.3691, 43.8628, 'agri', 4),
  ('amasya', 'Amasya', 5, array['Merkez', 'Göynücek', 'Gümüşhacıköy', 'Hamamözü', 'Merzifon', 'Suluova', 'Taşova']::text[], true, 105, 40.6499, 35.8353, 40.1999, 35.2728, 41.0999, 36.3978, 'amasya', 6),
  ('artvin', 'Artvin', 8, array['Merkez', 'Ardanuç', 'Arhavi', 'Borçka', 'Hopa', 'Kemalpaşa', 'Murgul', 'Şavşat', 'Yusufeli']::text[], true, 108, 41.1828, 41.8183, 40.6828, 41.1933, 41.6828, 42.4433, 'artvin', 10),
  ('bilecik', 'Bilecik', 11, array['Merkez', 'Bozüyük', 'Gölpazarı', 'İnhisar', 'Osmaneli', 'Pazaryeri', 'Söğüt', 'Yenipazar']::text[], true, 111, 40.1451, 29.9799, 39.7451, 29.4799, 40.5451, 30.4799, 'bilecik', 16),
  ('bingol', 'Bingöl', 12, array['Merkez', 'Adaklı', 'Genç', 'Karlıova', 'Kiğı', 'Solhan', 'Yayladere', 'Yedisu']::text[], true, 112, 38.8855, 40.4966, 38.3855, 39.8716, 39.3855, 41.1216, 'bingol', 17),
  ('bitlis', 'Bitlis', 13, array['Merkez', 'Adilcevaz', 'Ahlat', 'Güroymak', 'Hizan', 'Mutki', 'Tatvan']::text[], true, 113, 38.4006, 42.1095, 37.8506, 41.422, 38.9506, 42.797, 'bitlis', 18),
  ('bolu', 'Bolu', 14, array['Merkez', 'Dörtdivan', 'Gerede', 'Göynük', 'Kıbrıscık', 'Mengen', 'Mudurnu', 'Seben', 'Yeniçağa']::text[], true, 114, 40.735, 31.6061, 40.185, 30.9186, 41.285, 32.2936, 'bolu', 19),
  ('burdur', 'Burdur', 15, array['Merkez', 'Ağlasun', 'Altınyayla', 'Bucak', 'Çavdır', 'Çeltikçi', 'Gölhisar', 'Karamanlı', 'Kemer', 'Tefenni', 'Yeşilova']::text[], true, 115, 37.7203, 30.2908, 37.1703, 29.6033, 38.2703, 30.9783, 'burdur', 20),
  ('cankiri', 'Çankırı', 18, array['Merkez', 'Atkaracalar', 'Bayramören', 'Çerkeş', 'Eldivan', 'Ilgaz', 'Kızılırmak', 'Korgun', 'Kurşunlu', 'Orta', 'Şabanözü', 'Yapraklı']::text[], true, 118, 40.6013, 33.6134, 40.0513, 32.9259, 41.1513, 34.3009, 'cankiri', 23),
  ('corum', 'Çorum', 19, array['Merkez', 'Alaca', 'Bayat', 'Boğazkale', 'Dodurga', 'İskilip', 'Kargı', 'Laçin', 'Mecitözü', 'Oğuzlar', 'Ortaköy', 'Osmancık', 'Sungurlu', 'Uğurludağ']::text[], true, 119, 40.5506, 34.9556, 39.9006, 34.1431, 41.2006, 35.7681, 'corum', 24),
  ('denizli', 'Denizli', 20, array['Acıpayam', 'Babadağ', 'Baklan', 'Bekilli', 'Beyağaç', 'Bozkurt', 'Buldan', 'Çal', 'Çameli', 'Çardak', 'Çivril', 'Güney', 'Honaz', 'Kale', 'Merkezefendi', 'Pamukkale', 'Sarayköy', 'Serinhisar', 'Tavas']::text[], true, 120, 37.7765, 29.0864, 37.1265, 28.2739, 38.4265, 29.8989, 'denizli', 25),
  ('diyarbakir', 'Diyarbakır', 21, array['Bağlar', 'Bismil', 'Çermik', 'Çınar', 'Çüngüş', 'Dicle', 'Eğil', 'Ergani', 'Hani', 'Hazro', 'Kayapınar', 'Kocaköy', 'Kulp', 'Lice', 'Silvan', 'Sur', 'Yenişehir']::text[], true, 121, 37.9144, 40.2306, 37.2144, 39.3556, 38.6144, 41.1056, 'diyarbakir', 26),
  ('elazig', 'Elazığ', 23, array['Merkez', 'Ağın', 'Alacakaya', 'Arıcak', 'Baskil', 'Karakoçan', 'Keban', 'Kovancılar', 'Maden', 'Palu', 'Sivrice']::text[], true, 123, 38.681, 39.2264, 38.081, 38.4764, 39.281, 39.9764, 'elazig', 29),
  ('erzincan', 'Erzincan', 24, array['Merkez', 'Çayırlı', 'İliç', 'Kemah', 'Kemaliye', 'Otlukbeli', 'Refahiye', 'Tercan', 'Üzümlü']::text[], true, 124, 39.75, 39.5, 39.1, 38.6875, 40.4, 40.3125, 'erzincan', 30),
  ('erzurum', 'Erzurum', 25, array['Aşkale', 'Aziziye', 'Çat', 'Hınıs', 'Horasan', 'İspir', 'Karaçoban', 'Karayazı', 'Köprüköy', 'Narman', 'Oltu', 'Olur', 'Palandöken', 'Pasinler', 'Pazaryolu', 'Şenkaya', 'Tekman', 'Tortum', 'Uzundere', 'Yakutiye']::text[], true, 125, 39.9055, 41.2658, 39.1055, 40.2658, 40.7055, 42.2658, 'erzurum', 31),
  ('giresun', 'Giresun', 28, array['Merkez', 'Alucra', 'Bulancak', 'Çamoluk', 'Çanakçı', 'Dereli', 'Doğankent', 'Espiye', 'Eynesil', 'Görele', 'Güce', 'Keşap', 'Piraziz', 'Şebinkarahisar', 'Tirebolu', 'Yağlıdere']::text[], true, 128, 40.9128, 38.3895, 40.3628, 37.702, 41.4628, 39.077, 'giresun', 34),
  ('gumushane', 'Gümüşhane', 29, array['Merkez', 'Kelkit', 'Köse', 'Kürtün', 'Şiran', 'Torul']::text[], true, 129, 40.4603, 39.4814, 39.9603, 38.8564, 40.9603, 40.1064, 'gumushane', 35),
  ('hakkari', 'Hakkari', 30, array['Merkez', 'Çukurca', 'Derecik', 'Şemdinli', 'Yüksekova']::text[], true, 130, 37.5744, 43.7408, 37.0244, 43.0533, 38.1244, 44.4283, 'hakkari', 36),
  ('hatay', 'Hatay', 31, array['Altınözü', 'Antakya', 'Arsuz', 'Belen', 'Defne', 'Dörtyol', 'Erzin', 'Hassa', 'İskenderun', 'Kırıkhan', 'Kumlu', 'Payas', 'Reyhanlı', 'Samandağ', 'Yayladağı']::text[], true, 131, 36.2023, 36.1613, 35.6523, 35.4738, 36.7523, 36.8488, 'hatay', 37),
  ('isparta', 'Isparta', 32, array['Merkez', 'Aksu', 'Atabey', 'Eğirdir', 'Gelendost', 'Gönen', 'Keçiborlu', 'Senirkent', 'Sütçüler', 'Şarkikaraağaç', 'Uluborlu', 'Yalvaç', 'Yenişarbademli']::text[], true, 132, 37.7648, 30.5566, 37.2148, 29.8691, 38.3148, 31.2441, 'isparta', 39),
  ('kars', 'Kars', 36, array['Merkez', 'Akyaka', 'Arpaçay', 'Digor', 'Kağızman', 'Sarıkamış', 'Selim', 'Susuz']::text[], true, 136, 40.6013, 43.0975, 40.0013, 42.3475, 41.2013, 43.8475, 'kars', 45),
  ('kastamonu', 'Kastamonu', 37, array['Merkez', 'Abana', 'Ağlı', 'Araç', 'Azdavay', 'Bozkurt', 'Cide', 'Çatalzeytin', 'Daday', 'Devrekani', 'Doğanyurt', 'Hanönü', 'İhsangazi', 'İnebolu', 'Küre', 'Pınarbaşı', 'Seydiler', 'Şenpazar', 'Taşköprü', 'Tosya']::text[], true, 137, 41.3887, 33.7827, 40.7387, 32.9702, 42.0387, 34.5952, 'kastamonu', 46),
  ('kirklareli', 'Kırklareli', 39, array['Merkez', 'Babaeski', 'Demirköy', 'Kofçaz', 'Lüleburgaz', 'Pehlivanköy', 'Pınarhisar', 'Vize']::text[], true, 139, 41.7333, 27.2167, 41.2333, 26.5917, 42.2333, 27.8417, 'kirklareli', 49),
  ('kirsehir', 'Kırşehir', 40, array['Merkez', 'Akçakent', 'Akpınar', 'Boztepe', 'Çiçekdağı', 'Kaman', 'Mucur']::text[], true, 140, 39.1425, 34.1709, 38.6425, 33.5459, 39.6425, 34.7959, 'kirsehir', 50),
  ('kutahya', 'Kütahya', 43, array['Merkez', 'Altıntaş', 'Aslanapa', 'Çavdarhisar', 'Domaniç', 'Dumlupınar', 'Emet', 'Gediz', 'Hisarcık', 'Pazarlar', 'Simav', 'Şaphane', 'Tavşanlı']::text[], true, 143, 39.4167, 29.9833, 38.7667, 29.1708, 40.0667, 30.7958, 'kutahya', 54),
  ('malatya', 'Malatya', 44, array['Akçadağ', 'Arapgir', 'Arguvan', 'Battalgazi', 'Darende', 'Doğanşehir', 'Doğanyol', 'Hekimhan', 'Kale', 'Kuluncak', 'Pütürge', 'Yazıhan', 'Yeşilyurt']::text[], true, 144, 38.3552, 38.3095, 37.7052, 37.497, 39.0052, 39.122, 'malatya', 55),
  ('manisa', 'Manisa', 45, array['Ahmetli', 'Akhisar', 'Alaşehir', 'Demirci', 'Gölmarmara', 'Gördes', 'Kırkağaç', 'Köprübaşı', 'Kula', 'Salihli', 'Sarıgöl', 'Saruhanlı', 'Selendi', 'Soma', 'Şehzadeler', 'Turgutlu', 'Yunusemre']::text[], true, 145, 38.6191, 27.4289, 37.9191, 26.5539, 39.3191, 28.3039, 'manisa', 56),
  ('kahramanmaras', 'Kahramanmaraş', 46, array['Afşin', 'Andırın', 'Çağlayancerit', 'Dulkadiroğlu', 'Ekinözü', 'Elbistan', 'Göksun', 'Nurhak', 'Onikişubat', 'Pazarcık', 'Türkoğlu']::text[], true, 146, 37.5858, 36.9371, 36.8858, 36.0621, 38.2858, 37.8121, 'kahramanmaras', 42),
  ('mardin', 'Mardin', 47, array['Artuklu', 'Dargeçit', 'Derik', 'Kızıltepe', 'Mazıdağı', 'Midyat', 'Nusaybin', 'Ömerli', 'Savur', 'Yeşilli']::text[], true, 147, 37.3212, 40.7245, 36.7212, 39.9745, 37.9212, 41.4745, 'mardin', 57),
  ('mus', 'Muş', 49, array['Merkez', 'Bulanık', 'Hasköy', 'Korkut', 'Malazgirt', 'Varto']::text[], true, 149, 38.7432, 41.5064, 38.1932, 40.8189, 39.2932, 42.1939, 'mus', 60),
  ('nevsehir', 'Nevşehir', 50, array['Merkez', 'Acıgöl', 'Avanos', 'Derinkuyu', 'Gülşehir', 'Hacıbektaş', 'Kozaklı', 'Ürgüp']::text[], true, 150, 38.6244, 34.7239, 38.1744, 34.1614, 39.0744, 35.2864, 'nevsehir', 61),
  ('nigde', 'Niğde', 51, array['Merkez', 'Altunhisar', 'Bor', 'Çamardı', 'Çiftlik', 'Ulukışla']::text[], true, 151, 37.9667, 34.6833, 37.4667, 34.0583, 38.4667, 35.3083, 'nigde', 62),
  ('ordu', 'Ordu', 52, array['Akkuş', 'Altınordu', 'Aybastı', 'Çamaş', 'Çatalpınar', 'Çaybaşı', 'Fatsa', 'Gölköy', 'Gülyalı', 'Gürgentepe', 'İkizce', 'Kabadüz', 'Kabataş', 'Korgan', 'Kumru', 'Mesudiye', 'Perşembe', 'Ulubey', 'Ünye']::text[], true, 152, 40.9839, 37.8764, 40.4339, 37.1889, 41.5339, 38.5639, 'ordu', 63),
  ('rize', 'Rize', 53, array['Merkez', 'Ardeşen', 'Çamlıhemşin', 'Çayeli', 'Derepazarı', 'Fındıklı', 'Güneysu', 'Hemşin', 'İkizdere', 'İyidere', 'Kalkandere', 'Pazar']::text[], true, 153, 41.0201, 40.5234, 40.5701, 39.9609, 41.4701, 41.0859, 'rize', 65),
  ('sakarya', 'Sakarya', 54, array['Adapazarı', 'Akyazı', 'Arifiye', 'Erenler', 'Ferizli', 'Geyve', 'Hendek', 'Karapürçek', 'Karasu', 'Kaynarca', 'Kocaali', 'Pamukova', 'Sapanca', 'Serdivan', 'Söğütlü', 'Taraklı']::text[], true, 154, 40.7569, 30.3781, 40.3069, 29.8156, 41.2069, 30.9406, 'sakarya', 66),
  ('siirt', 'Siirt', 56, array['Merkez', 'Baykan', 'Eruh', 'Kurtalan', 'Pervari', 'Şirvan', 'Tillo']::text[], true, 156, 37.9333, 41.95, 37.4333, 41.325, 38.4333, 42.575, 'siirt', 68),
  ('sinop', 'Sinop', 57, array['Merkez', 'Ayancık', 'Boyabat', 'Dikmen', 'Durağan', 'Erfelek', 'Gerze', 'Saraydüzü', 'Türkeli']::text[], true, 157, 42.0231, 35.1531, 41.4731, 34.4656, 42.5731, 35.8406, 'sinop', 69),
  ('sivas', 'Sivas', 58, array['Merkez', 'Akıncılar', 'Altınyayla', 'Divriği', 'Doğanşar', 'Gemerek', 'Gölova', 'Gürün', 'Hafik', 'İmranlı', 'Kangal', 'Koyulhisar', 'Suşehri', 'Şarkışla', 'Ulaş', 'Yıldızeli', 'Zara']::text[], true, 158, 39.7477, 37.0179, 38.8477, 35.8929, 40.6477, 38.1429, 'sivas', 70),
  ('tokat', 'Tokat', 60, array['Merkez', 'Almus', 'Artova', 'Başçiftlik', 'Erbaa', 'Niksar', 'Pazar', 'Reşadiye', 'Sulusaray', 'Turhal', 'Yeşilyurt', 'Zile']::text[], true, 160, 40.3167, 36.55, 39.7167, 35.8, 40.9167, 37.3, 'tokat', 74),
  ('tunceli', 'Tunceli', 62, array['Merkez', 'Çemişgezek', 'Hozat', 'Mazgirt', 'Nazımiye', 'Ovacık', 'Pertek', 'Pülümür']::text[], true, 162, 39.1079, 39.5401, 38.6079, 38.9151, 39.6079, 40.1651, 'tunceli', 76),
  ('sanliurfa', 'Şanlıurfa', 63, array['Akçakale', 'Birecik', 'Bozova', 'Ceylanpınar', 'Eyyübiye', 'Halfeti', 'Haliliye', 'Harran', 'Hilvan', 'Karaköprü', 'Siverek', 'Suruç', 'Viranşehir']::text[], true, 163, 37.1591, 38.7969, 36.4091, 37.8594, 37.9091, 39.7344, 'sanliurfa', 71),
  ('usak', 'Uşak', 64, array['Merkez', 'Banaz', 'Eşme', 'Karahallı', 'Sivaslı', 'Ulubey']::text[], true, 164, 38.6823, 29.4082, 38.2323, 28.8457, 39.1323, 29.9707, 'usak', 77),
  ('van', 'Van', 65, array['Bahçesaray', 'Başkale', 'Çaldıran', 'Çatak', 'Edremit', 'Erciş', 'Gevaş', 'Gürpınar', 'İpekyolu', 'Muradiye', 'Özalp', 'Saray', 'Tuşba']::text[], true, 165, 38.4891, 43.4089, 37.6891, 42.4089, 39.2891, 44.4089, 'van', 78),
  ('yozgat', 'Yozgat', 66, array['Merkez', 'Akdağmadeni', 'Aydıncık', 'Boğazlıyan', 'Çandır', 'Çayıralan', 'Çekerek', 'Kadışehri', 'Saraykent', 'Sarıkaya', 'Sorgun', 'Şefaatli', 'Yenifakılı', 'Yerköy']::text[], true, 166, 39.8181, 34.8147, 39.1681, 34.0022, 40.4681, 35.6272, 'yozgat', 80),
  ('zonguldak', 'Zonguldak', 67, array['Merkez', 'Alaplı', 'Çaycuma', 'Devrek', 'Ereğli', 'Gökçebey', 'Kilimli', 'Kozlu']::text[], true, 167, 41.4564, 31.7987, 41.0564, 31.2987, 41.8564, 32.2987, 'zonguldak', 81),
  ('aksaray', 'Aksaray', 68, array['Merkez', 'Ağaçören', 'Eskil', 'Gülağaç', 'Güzelyurt', 'Ortaköy', 'Sarıyahşi', 'Sultanhanı']::text[], true, 168, 38.3687, 34.037, 37.8187, 33.3495, 38.9187, 34.7245, 'aksaray', 5),
  ('bayburt', 'Bayburt', 69, array['Merkez', 'Aydıntepe', 'Demirözü']::text[], true, 169, 40.2552, 40.2249, 39.8552, 39.7249, 40.6552, 40.7249, 'bayburt', 15),
  ('karaman', 'Karaman', 70, array['Merkez', 'Ayrancı', 'Başyayla', 'Ermenek', 'Kazımkarabekir', 'Sarıveliler']::text[], true, 170, 37.1759, 33.2287, 36.6259, 32.5412, 37.7259, 33.9162, 'karaman', 44),
  ('kirikkale', 'Kırıkkale', 71, array['Merkez', 'Bahşılı', 'Balışeyh', 'Çelebi', 'Delice', 'Karakeçili', 'Keskin', 'Sulakyurt', 'Yahşihan']::text[], true, 171, 39.8468, 33.5153, 39.3968, 32.9528, 40.2968, 34.0778, 'kirikkale', 48),
  ('batman', 'Batman', 72, array['Merkez', 'Beşiri', 'Gercüş', 'Hasankeyf', 'Kozluk', 'Sason']::text[], true, 172, 37.8812, 41.1351, 37.4312, 40.5726, 38.3312, 41.6976, 'batman', 14),
  ('sirnak', 'Şırnak', 73, array['Merkez', 'Beytüşşebap', 'Cizre', 'Güçlükonak', 'İdil', 'Silopi', 'Uludere']::text[], true, 173, 37.5164, 42.4611, 36.9664, 41.7736, 38.0664, 43.1486, 'sirnak', 72),
  ('bartin', 'Bartın', 74, array['Merkez', 'Amasra', 'Kurucaşile', 'Ulus']::text[], true, 174, 41.6344, 32.3375, 41.2844, 31.9, 41.9844, 32.775, 'bartin', 13),
  ('ardahan', 'Ardahan', 75, array['Merkez', 'Çıldır', 'Damal', 'Göle', 'Hanak', 'Posof']::text[], true, 175, 41.1105, 42.7022, 40.6605, 42.1397, 41.5605, 43.2647, 'ardahan', 9),
  ('igdir', 'Iğdır', 76, array['Merkez', 'Aralık', 'Karakoyunlu', 'Tuzluca']::text[], true, 176, 39.9167, 44.0333, 39.4667, 43.4708, 40.3667, 44.5958, 'igdir', 38),
  ('yalova', 'Yalova', 77, array['Merkez', 'Altınova', 'Armutlu', 'Çınarcık', 'Çiftlikköy', 'Termal']::text[], true, 177, 40.65, 29.2667, 40.35, 28.8917, 40.95, 29.6417, 'yalova', 79),
  ('karabuk', 'Karabük', 78, array['Merkez', 'Eflani', 'Eskipazar', 'Ovacık', 'Safranbolu', 'Yenice']::text[], true, 178, 41.2061, 32.6204, 40.8061, 32.1204, 41.6061, 33.1204, 'karabuk', 43),
  ('kilis', 'Kilis', 79, array['Merkez', 'Elbeyli', 'Musabeyli', 'Polateli']::text[], true, 179, 36.7184, 37.1212, 36.4184, 36.7462, 37.0184, 37.4962, 'kilis', 51),
  ('osmaniye', 'Osmaniye', 80, array['Merkez', 'Bahçe', 'Düziçi', 'Hasanbeyli', 'Kadirli', 'Sumbas', 'Toprakkale']::text[], true, 180, 37.0742, 36.2478, 36.6742, 35.7478, 37.4742, 36.7478, 'osmaniye', 64),
  ('duzce', 'Düzce', 81, array['Merkez', 'Akçakoca', 'Cumayeri', 'Çilimli', 'Gölyaka', 'Gümüşova', 'Kaynaşlı', 'Yığılca']::text[], true, 181, 40.8438, 31.1565, 40.4938, 30.719, 41.1938, 31.594, 'duzce', 27)
on conflict (id) do update set
  name = excluded.name,
  plate_code = excluded.plate_code,
  districts = excluded.districts,
  is_active = excluded.is_active,
  sort_order = excluded.sort_order,
  center_lat = excluded.center_lat,
  center_lng = excluded.center_lng,
  bbox_south = excluded.bbox_south,
  bbox_west = excluded.bbox_west,
  bbox_north = excluded.bbox_north,
  bbox_east = excluded.bbox_east,
  enjoyvent_slug = excluded.enjoyvent_slug,
  etkinlikio_city_id = excluded.etkinlikio_city_id;
