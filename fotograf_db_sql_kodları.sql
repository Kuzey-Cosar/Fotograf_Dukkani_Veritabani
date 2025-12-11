\restrict G4GJgwF7QWCNvp2hQmtlZagrFR4AsKcjhxreMaMrCAoLOjcbixTklqqXCmAlxgT


SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

CREATE FUNCTION public.fn_genel_toplam_guncelle() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    UPDATE satislar
    SET toplam_tutar = (
        SELECT SUM(satir_toplami) 
        FROM satis_detaylari 
        WHERE satis_id = NEW.satis_id
    )
    WHERE satis_id = NEW.satis_id;
    
    RETURN NEW;
END;
$$;


ALTER FUNCTION public.fn_genel_toplam_guncelle() OWNER TO postgres;
CREATE FUNCTION public.fn_kritik_stok_kontrol() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF NEW.stok_miktari <= NEW.kritik_stok_seviyesi THEN
        RAISE NOTICE 'DİKKAT! % malzemesi kritik seviyenin altına düştü. Kalan: %', NEW.malzeme_adi, NEW.stok_miktari;
    END IF;
    RETURN NEW;
END;
$$;


ALTER FUNCTION public.fn_kritik_stok_kontrol() OWNER TO postgres;

CREATE FUNCTION public.fn_satir_toplam_hesapla() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    NEW.satir_toplami := NEW.miktar * NEW.birim_fiyat;
    RETURN NEW;
END;
$$;


ALTER FUNCTION public.fn_satir_toplam_hesapla() OWNER TO postgres;

CREATE FUNCTION public.fn_stok_dus() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF NEW.urun_id IS NOT NULL THEN
        UPDATE stoktaki_urunler
        SET stok_miktari = stok_miktari - NEW.miktar
        WHERE urun_id = NEW.urun_id;
    END IF;
    
    RETURN NEW;
END;
$$;


ALTER FUNCTION public.fn_stok_dus() OWNER TO postgres;


CREATE PROCEDURE public.sp_ciro_raporu(IN p_baslangic date, IN p_bitis date, INOUT toplam_kazanc numeric)
    LANGUAGE plpgsql
    AS $$
BEGIN
    SELECT COALESCE(SUM(toplam_tutar), 0)
    INTO toplam_kazanc
    FROM satislar
    WHERE satis_tarihi BETWEEN p_baslangic AND p_bitis;
END;
$$;


ALTER PROCEDURE public.sp_ciro_raporu(IN p_baslangic date, IN p_bitis date, INOUT toplam_kazanc numeric) OWNER TO postgres;

CREATE PROCEDURE public.sp_kargo_durum_guncelle(IN p_takip_no character varying, IN p_yeni_durum character varying)
    LANGUAGE plpgsql
    AS $$
BEGIN
    UPDATE kargo_gonderileri
    SET durum = p_yeni_durum
    WHERE takip_numarasi = p_takip_no;
END;
$$;


ALTER PROCEDURE public.sp_kargo_durum_guncelle(IN p_takip_no character varying, IN p_yeni_durum character varying) OWNER TO postgres;

CREATE PROCEDURE public.sp_stok_ekle(IN p_urun_id integer, IN p_miktar integer)
    LANGUAGE plpgsql
    AS $$
BEGIN
    UPDATE stoktaki_urunler
    SET stok_miktari = stok_miktari + p_miktar
    WHERE urun_id = p_urun_id;
    
    RAISE NOTICE 'Stok başarıyla güncellendi.';
END;
$$;


ALTER PROCEDURE public.sp_stok_ekle(IN p_urun_id integer, IN p_miktar integer) OWNER TO postgres;

CREATE PROCEDURE public.sp_yeni_randevu(IN p_musteri_id integer, IN p_paket_id integer, IN p_personel_id integer, IN p_tarih timestamp without time zone, IN p_mekan text)
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM cekim_randevulari 
        WHERE personel_id = p_personel_id 
        AND randevu_tarihi = p_tarih
        AND durum = 'Bekliyor'
    ) THEN
        RAISE EXCEPTION 'Hata: Seçilen personelin bu saatte başka bir çekimi var!';
    ELSE
        INSERT INTO cekim_randevulari (musteri_id, paket_id, personel_id, randevu_tarihi, mekan_adresi)
        VALUES (p_musteri_id, p_paket_id, p_personel_id, p_tarih, p_mekan);
    END IF;
END;
$$;


ALTER PROCEDURE public.sp_yeni_randevu(IN p_musteri_id integer, IN p_paket_id integer, IN p_personel_id integer, IN p_tarih timestamp without time zone, IN p_mekan text) OWNER TO postgres;

SET default_tablespace = '';

SET default_table_access_method = heap;
CREATE TABLE public.calisanlar (
    calisan_id integer NOT NULL,
    ad character varying(50) NOT NULL,
    soyad character varying(50) NOT NULL,
    telefon character varying(20),
    email character varying(100),
    ise_giris_tarihi date DEFAULT CURRENT_DATE,
    aktif_mi boolean DEFAULT true
);


ALTER TABLE public.calisanlar OWNER TO postgres;
CREATE SEQUENCE public.calisanlar_calisan_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.calisanlar_calisan_id_seq OWNER TO postgres;

ALTER SEQUENCE public.calisanlar_calisan_id_seq OWNED BY public.calisanlar.calisan_id;

CREATE TABLE public.cekim_randevulari (
    randevu_id integer NOT NULL,
    musteri_id integer,
    paket_id integer,
    personel_id integer,
    randevu_tarihi timestamp without time zone NOT NULL,
    cekim_turu character varying(20),
    mekan_adresi text,
    durum character varying(20) DEFAULT 'Bekliyor'::character varying
);


ALTER TABLE public.cekim_randevulari OWNER TO postgres;

CREATE SEQUENCE public.cekim_randevulari_randevu_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.cekim_randevulari_randevu_id_seq OWNER TO postgres;

ALTER SEQUENCE public.cekim_randevulari_randevu_id_seq OWNED BY public.cekim_randevulari.randevu_id;

CREATE TABLE public.demirbaslar (
    demirbas_id integer NOT NULL,
    tedarikci_id integer,
    demirbas_adi character varying(100) NOT NULL,
    tur character varying(50),
    alim_tarihi date DEFAULT CURRENT_DATE,
    garanti_bitis date,
    durum character varying(20) DEFAULT 'Aktif'::character varying
);


ALTER TABLE public.demirbaslar OWNER TO postgres;

CREATE SEQUENCE public.demirbaslar_demirbas_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.demirbaslar_demirbas_id_seq OWNER TO postgres;

ALTER SEQUENCE public.demirbaslar_demirbas_id_seq OWNED BY public.demirbaslar.demirbas_id;

CREATE TABLE public.giderler (
    gider_id integer NOT NULL,
    gider_turu character varying(50) NOT NULL,
    tutar numeric(10,2) NOT NULL,
    tarih date DEFAULT CURRENT_DATE,
    aciklama text,
    calisan_id integer,
    demirbas_id integer
);


ALTER TABLE public.giderler OWNER TO postgres;

CREATE SEQUENCE public.giderler_gider_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.giderler_gider_id_seq OWNER TO postgres;

ALTER SEQUENCE public.giderler_gider_id_seq OWNED BY public.giderler.gider_id;

CREATE TABLE public.hizmet_kategorileri (
    kategori_id integer NOT NULL,
    kategori_adi character varying(50) NOT NULL,
    aciklama text
);


ALTER TABLE public.hizmet_kategorileri OWNER TO postgres;

CREATE SEQUENCE public.hizmet_kategorileri_kategori_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.hizmet_kategorileri_kategori_id_seq OWNER TO postgres;

ALTER SEQUENCE public.hizmet_kategorileri_kategori_id_seq OWNED BY public.hizmet_kategorileri.kategori_id;

CREATE TABLE public.sunulan_hizmetler (
    paket_id integer CONSTRAINT hizmet_paketleri_paket_id_not_null NOT NULL,
    kategori_id integer,
    hizmet_adi character varying(100) CONSTRAINT hizmet_paketleri_hizmet_adi_not_null NOT NULL,
    taban_fiyat numeric(10,2) CONSTRAINT hizmet_paketleri_taban_fiyat_not_null NOT NULL,
    dahil_olanlar text,
    hizmet_turu character varying(50)
);


ALTER TABLE public.sunulan_hizmetler OWNER TO postgres;

CREATE SEQUENCE public.hizmet_paketleri_paket_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.hizmet_paketleri_paket_id_seq OWNER TO postgres;

ALTER SEQUENCE public.hizmet_paketleri_paket_id_seq OWNED BY public.sunulan_hizmetler.paket_id;

CREATE TABLE public.iller (
    plaka_kodu integer NOT NULL,
    il_adi character varying(50) NOT NULL
);


ALTER TABLE public.iller OWNER TO postgres;

CREATE TABLE public.kargo_firmalari (
    kargo_id integer NOT NULL,
    firma_adi character varying(100) NOT NULL,
    telefon character varying(20),
    web_sitesi character varying(100)
);


ALTER TABLE public.kargo_firmalari OWNER TO postgres;

CREATE SEQUENCE public.kargo_firmalari_kargo_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.kargo_firmalari_kargo_id_seq OWNER TO postgres;

ALTER SEQUENCE public.kargo_firmalari_kargo_id_seq OWNED BY public.kargo_firmalari.kargo_id;

CREATE TABLE public.kargo_gonderileri (
    gonderi_id integer NOT NULL,
    satis_id integer,
    musteri_id integer,
    kargo_firma_id integer,
    takip_numarasi character varying(50),
    gonderim_tarihi date DEFAULT CURRENT_DATE,
    durum character varying(50) DEFAULT 'Hazırlanıyor'::character varying
);


ALTER TABLE public.kargo_gonderileri OWNER TO postgres;

CREATE SEQUENCE public.kargo_gonderileri_gonderi_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.kargo_gonderileri_gonderi_id_seq OWNER TO postgres;

ALTER SEQUENCE public.kargo_gonderileri_gonderi_id_seq OWNED BY public.kargo_gonderileri.gonderi_id;

CREATE TABLE public.musteriler (
    musteri_id integer NOT NULL,
    il_kodu integer,
    ad character varying(50) NOT NULL,
    soyad character varying(50) NOT NULL,
    telefon character varying(20) NOT NULL,
    email character varying(100),
    acik_adres text,
    kayit_tarihi timestamp without time zone DEFAULT CURRENT_TIMESTAMP
);


ALTER TABLE public.musteriler OWNER TO postgres;

CREATE SEQUENCE public.musteriler_musteri_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.musteriler_musteri_id_seq OWNER TO postgres;

ALTER SEQUENCE public.musteriler_musteri_id_seq OWNED BY public.musteriler.musteri_id;

CREATE TABLE public.personeller (
    uzmanlik_id integer,
    prim_orani numeric(5,2) DEFAULT 0
)
INHERITS (public.calisanlar);


ALTER TABLE public.personeller OWNER TO postgres;

CREATE TABLE public.sarf_malzemeleri (
    malzeme_id integer NOT NULL,
    tedarikci_id integer,
    malzeme_adi character varying(100) NOT NULL,
    tur character varying(50),
    stok_miktari integer DEFAULT 0,
    kritik_stok_seviyesi integer DEFAULT 50
);


ALTER TABLE public.sarf_malzemeleri OWNER TO postgres;

CREATE SEQUENCE public.sarf_malzemeleri_malzeme_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.sarf_malzemeleri_malzeme_id_seq OWNER TO postgres;

ALTER SEQUENCE public.sarf_malzemeleri_malzeme_id_seq OWNED BY public.sarf_malzemeleri.malzeme_id;

CREATE TABLE public.satis_detaylari (
    detay_id integer NOT NULL,
    satis_id integer,
    urun_id integer,
    paket_id integer,
    miktar integer DEFAULT 1,
    birim_fiyat numeric(10,2),
    satir_toplami numeric(10,2)
);


ALTER TABLE public.satis_detaylari OWNER TO postgres;

CREATE SEQUENCE public.satis_detaylari_detay_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.satis_detaylari_detay_id_seq OWNER TO postgres;

ALTER SEQUENCE public.satis_detaylari_detay_id_seq OWNED BY public.satis_detaylari.detay_id;

CREATE TABLE public.satislar (
    satis_id integer NOT NULL,
    personel_id integer,
    musteri_id integer,
    satis_tarihi timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    toplam_tutar numeric(10,2) DEFAULT 0,
    odeme_yontemi character varying(50)
);


ALTER TABLE public.satislar OWNER TO postgres;

CREATE SEQUENCE public.satislar_satis_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.satislar_satis_id_seq OWNER TO postgres;

ALTER SEQUENCE public.satislar_satis_id_seq OWNED BY public.satislar.satis_id;
CREATE TABLE public.stoktaki_urunler (
    urun_id integer NOT NULL,
    kategori_id integer,
    tedarikci_id integer,
    urun_adi character varying(100) NOT NULL,
    barkod_no character varying(50),
    stok_miktari integer DEFAULT 0,
    alis_fiyati numeric(10,2),
    satis_fiyati numeric(10,2),
    kritik_stok_seviyesi integer DEFAULT 10
);


ALTER TABLE public.stoktaki_urunler OWNER TO postgres;

CREATE SEQUENCE public.stoktaki_urunler_urun_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.stoktaki_urunler_urun_id_seq OWNER TO postgres;

ALTER SEQUENCE public.stoktaki_urunler_urun_id_seq OWNED BY public.stoktaki_urunler.urun_id;

CREATE TABLE public.tedarikciler (
    tedarikci_id integer NOT NULL,
    sirket_adi character varying(100) NOT NULL,
    yetkili_kisi character varying(100),
    telefon character varying(20),
    adres text
);


ALTER TABLE public.tedarikciler OWNER TO postgres;

CREATE SEQUENCE public.tedarikciler_tedarikci_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.tedarikciler_tedarikci_id_seq OWNER TO postgres;

ALTER SEQUENCE public.tedarikciler_tedarikci_id_seq OWNED BY public.tedarikciler.tedarikci_id;

CREATE TABLE public.urun_kategorileri (
    kategori_id integer NOT NULL,
    kategori_adi character varying(50) NOT NULL,
    aciklama text
);


ALTER TABLE public.urun_kategorileri OWNER TO postgres;


CREATE SEQUENCE public.urun_kategorileri_kategori_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.urun_kategorileri_kategori_id_seq OWNER TO postgres;

ALTER SEQUENCE public.urun_kategorileri_kategori_id_seq OWNED BY public.urun_kategorileri.kategori_id;

CREATE TABLE public.uzmanlik_alanlari (
    uzmanlik_id integer NOT NULL,
    alan_adi character varying(50) NOT NULL
);


ALTER TABLE public.uzmanlik_alanlari OWNER TO postgres;
CREATE SEQUENCE public.uzmanlik_alanlari_uzmanlik_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.uzmanlik_alanlari_uzmanlik_id_seq OWNER TO postgres;

ALTER SEQUENCE public.uzmanlik_alanlari_uzmanlik_id_seq OWNED BY public.uzmanlik_alanlari.uzmanlik_id;
CREATE TABLE public.yoneticiler (
    kullanici_adi character varying(50),
    sifre character varying(50) NOT NULL
)
INHERITS (public.calisanlar);


ALTER TABLE public.yoneticiler OWNER TO postgres;

ALTER TABLE ONLY public.calisanlar ALTER COLUMN calisan_id SET DEFAULT nextval('public.calisanlar_calisan_id_seq'::regclass);

ALTER TABLE ONLY public.cekim_randevulari ALTER COLUMN randevu_id SET DEFAULT nextval('public.cekim_randevulari_randevu_id_seq'::regclass);

ALTER TABLE ONLY public.demirbaslar ALTER COLUMN demirbas_id SET DEFAULT nextval('public.demirbaslar_demirbas_id_seq'::regclass);

ALTER TABLE ONLY public.giderler ALTER COLUMN gider_id SET DEFAULT nextval('public.giderler_gider_id_seq'::regclass);

ALTER TABLE ONLY public.hizmet_kategorileri ALTER COLUMN kategori_id SET DEFAULT nextval('public.hizmet_kategorileri_kategori_id_seq'::regclass);

ALTER TABLE ONLY public.kargo_firmalari ALTER COLUMN kargo_id SET DEFAULT nextval('public.kargo_firmalari_kargo_id_seq'::regclass);

ALTER TABLE ONLY public.kargo_gonderileri ALTER COLUMN gonderi_id SET DEFAULT nextval('public.kargo_gonderileri_gonderi_id_seq'::regclass);

ALTER TABLE ONLY public.musteriler ALTER COLUMN musteri_id SET DEFAULT nextval('public.musteriler_musteri_id_seq'::regclass);

ALTER TABLE ONLY public.personeller ALTER COLUMN calisan_id SET DEFAULT nextval('public.calisanlar_calisan_id_seq'::regclass);

ALTER TABLE ONLY public.personeller ALTER COLUMN aktif_mi SET DEFAULT true;

ALTER TABLE ONLY public.sarf_malzemeleri ALTER COLUMN malzeme_id SET DEFAULT nextval('public.sarf_malzemeleri_malzeme_id_seq'::regclass);

ALTER TABLE ONLY public.satis_detaylari ALTER COLUMN detay_id SET DEFAULT nextval('public.satis_detaylari_detay_id_seq'::regclass);

ALTER TABLE ONLY public.satislar ALTER COLUMN satis_id SET DEFAULT nextval('public.satislar_satis_id_seq'::regclass);

ALTER TABLE ONLY public.stoktaki_urunler ALTER COLUMN urun_id SET DEFAULT nextval('public.stoktaki_urunler_urun_id_seq'::regclass);

ALTER TABLE ONLY public.sunulan_hizmetler ALTER COLUMN paket_id SET DEFAULT nextval('public.hizmet_paketleri_paket_id_seq'::regclass);

ALTER TABLE ONLY public.tedarikciler ALTER COLUMN tedarikci_id SET DEFAULT nextval('public.tedarikciler_tedarikci_id_seq'::regclass);

ALTER TABLE ONLY public.urun_kategorileri ALTER COLUMN kategori_id SET DEFAULT nextval('public.urun_kategorileri_kategori_id_seq'::regclass);

ALTER TABLE ONLY public.uzmanlik_alanlari ALTER COLUMN uzmanlik_id SET DEFAULT nextval('public.uzmanlik_alanlari_uzmanlik_id_seq'::regclass);

ALTER TABLE ONLY public.yoneticiler ALTER COLUMN calisan_id SET DEFAULT nextval('public.calisanlar_calisan_id_seq'::regclass);

ALTER TABLE ONLY public.yoneticiler ALTER COLUMN ise_giris_tarihi SET DEFAULT CURRENT_DATE;

ALTER TABLE ONLY public.yoneticiler ALTER COLUMN aktif_mi SET DEFAULT true;

INSERT INTO public.calisanlar VALUES
	(4, 'Emre', 'Çalışkan', '01563165235', 'emre@foto.com', '2025-12-11', true);

INSERT INTO public.cekim_randevulari VALUES
	(2, 1, 1, 2, '2025-12-10 14:00:00', NULL, 'Sapanca Gölü', 'Bekliyor');

INSERT INTO public.demirbaslar VALUES
	(1, 1, 'Epson L1800 Yazıcı', 'Yazıcı', '2025-12-11', NULL, 'Aktif'),
	(2, 1, 'Canon EOS R6 Mark II', 'Kamera', '2025-12-11', NULL, 'Aktif'),
	(3, 1, 'Godox Işık Seti', 'Işık', '2025-12-11', NULL, 'Tamirde'),
	(4, 1, 'Yönetici Bilgisayarı', 'Bilgisayar', '2025-12-11', NULL, 'Aktif');

INSERT INTO public.giderler VALUES
	(1, 'Kira', 15000.00, '2025-12-11', '2025 Ocak Ayı Dükkan Kirası', NULL, NULL),
	(2, 'Fatura', 1250.50, '2025-12-11', 'Elektrik Faturası', NULL, NULL),
	(5, 'Bakım', 500.00, '2025-12-11', 'Godox Işık Tamiri', NULL, 3),
	(4, 'Maaş', 25000.00, '2025-12-11', 'Savaş Personel Maaşı', 2, NULL),
	(3, 'Maaş', 185000.00, '2025-12-11', 'Kuzey Yönetici Maaşı', 1, NULL),
	(6, 'Maaş', 25000.00, '2025-12-11', 'Can Personel Maaşı', 3, NULL);

INSERT INTO public.hizmet_kategorileri VALUES
	(3, 'Stüdyo Çekimi', 'Düğün, sünnet veya özel günler için stüdyoda fotoğraf çekimi. Özellikleri: poz sayısına göre fiyat değişir, arkafon ve rütuş atılır.'),
	(2, 'Sünnet Çekimi', 'Özellikleri: Kamera , Fotoğraf, Konvoy istenilenler seçilir.'),
	(1, 'Düğün Çekimi', 'Özellikleri: Kamera , Fotoğraf, Konvoy istenilenler seçilir.'),
	(4, 'Baskı & Kişiye Özel Ürün', 'Biometrik , Vesikalık , Amatör fotğraflar, Çerçeveler, Piller, Kupa baskıları, Kanvas tablo, Anahtarlık.');

INSERT INTO public.iller VALUES
	(1, 'Adana'),
	(2, 'Adıyaman'),
	(3, 'Afyonkarahisar'),
	(4, 'Ağrı'),
	(5, 'Amasya'),
	(6, 'Ankara'),
	(7, 'Antalya'),
	(8, 'Artvin'),
	(9, 'Aydın'),
	(10, 'Balıkesir'),
	(11, 'Bilecik'),
	(12, 'Bingöl'),
	(13, 'Bitlis'),
	(14, 'Bolu'),
	(15, 'Burdur'),
	(16, 'Bursa'),
	(17, 'Çanakkale'),
	(18, 'Çankırı'),
	(19, 'Çorum'),
	(20, 'Denizli'),
	(21, 'Diyarbakır'),
	(22, 'Edirne'),
	(23, 'Elazığ'),
	(24, 'Erzincan'),
	(25, 'Erzurum'),
	(26, 'Eskişehir'),
	(27, 'Gaziantep'),
	(28, 'Giresun'),
	(29, 'Gümüşhane'),
	(30, 'Hakkari'),
	(31, 'Hatay'),
	(32, 'Isparta'),
	(33, 'Mersin'),
	(34, 'İstanbul'),
	(35, 'İzmir'),
	(36, 'Kars'),
	(37, 'Kastamonu'),
	(38, 'Kayseri'),
	(39, 'Kırklareli'),
	(40, 'Kırşehir'),
	(41, 'Kocaeli'),
	(42, 'Konya'),
	(43, 'Kütahya'),
	(44, 'Malatya'),
	(45, 'Manisa'),
	(46, 'Kahramanmaraş'),
	(47, 'Mardin'),
	(48, 'Muğla'),
	(49, 'Muş'),
	(50, 'Nevşehir'),
	(51, 'Niğde'),
	(52, 'Ordu'),
	(53, 'Rize'),
	(54, 'Sakarya'),
	(55, 'Samsun'),
	(56, 'Siirt'),
	(57, 'Sinop'),
	(58, 'Sivas'),
	(59, 'Tekirdağ'),
	(60, 'Tokat'),
	(61, 'Trabzon'),
	(62, 'Tunceli'),
	(63, 'Şanlıurfa'),
	(64, 'Uşak'),
	(65, 'Van'),
	(66, 'Yozgat'),
	(67, 'Zonguldak'),
	(68, 'Aksaray'),
	(69, 'Bayburt'),
	(70, 'Karaman'),
	(71, 'Kırıkkale'),
	(72, 'Batman'),
	(73, 'Şırnak'),
	(74, 'Bartın'),
	(75, 'Ardahan'),
	(76, 'Iğdır'),
	(77, 'Yalova'),
	(78, 'Karabük'),
	(79, 'Kilis'),
	(80, 'Osmaniye'),
	(81, 'Düzce');

INSERT INTO public.kargo_firmalari VALUES
	(1, 'Yurtiçi Kargo', '05631546215', 'Yurtiçikargo.com');

INSERT INTO public.kargo_gonderileri VALUES
	(1, 2, 1, 1, '563156', '2025-12-11', 'Gönderi yolda');

INSERT INTO public.musteriler VALUES
	(5, 5, 'Atakan', 'Çevik', '01653458658', NULL, 'Merzifon, Tekke', '2025-12-10 15:12:31.339611'),
	(4, 5, 'Doğu', 'Coşar', '01456852352', NULL, 'Merzifon, Harmanlar', '2025-12-10 15:00:58.290889'),
	(1, 54, 'Ceren ', 'Güver', '06525648966', 'ceren@müsteri.com', 'Serdivan', '2025-12-10 15:00:42.520318');

INSERT INTO public.personeller VALUES
	(2, 'Savaş ', 'Coşar', '05628662165', 'savas@foto.com', '2020-08-19', true, 1, 8.00),
	(3, 'Can ', 'Köse', '05465361586', 'can@foto.com', '2022-01-01', true, 2, 5.00);

INSERT INTO public.sarf_malzemeleri VALUES
	(1, 4, 'Epson 10x15 Glossy Kağıt (500 Yaprak)', 'Kağıt', 20, 3),
	(2, 4, 'Epson A4 Mat Kağıt (100 Yaprak)', 'Kağıt', 10, 2),
	(3, 4, 'Plotter Rulo Kağıt (60cm)', 'Kağıt', 5, 1),
	(4, 4, 'Sublimasyon Mürekkep Seti (Kupa İçin)', 'Mürekkep', 4, 1),
	(5, 4, 'Canon Plotter Mürekkebi (Siyah)', 'Mürekkep', 3, 1),
	(6, 5, 'Kanvas Bezi Rulosu', 'Bez', 5, 1);

INSERT INTO public.satis_detaylari VALUES
	(4, 2, 2, NULL, 5, 80.00, 400.00),
	(5, 2, 3, NULL, 5, 150.00, 750.00),
	(6, 2, 9, NULL, 5, 140.00, 700.00),
	(7, 2, 9, NULL, 5, 140.00, 700.00),
	(8, 3, 8, NULL, 1, 220.00, 220.00);

INSERT INTO public.satislar VALUES
	(2, 2, 1, '2025-12-10 14:58:14.673298', 2550.00, 'Nakit'),
	(3, 1, 4, '2025-12-10 15:12:31.258572', 220.00, 'Kart');

INSERT INTO public.stoktaki_urunler VALUES
	(4, 1, 1, 'A4 Sertifika Çerçevesi', NULL, 40, 50.00, 120.00, 10),
	(5, 1, 1, 'Büyük Boy Kanvas Çerçevesi (50x70)', NULL, 10, 200.00, 500.00, 10),
	(6, 2, 3, 'Düğün Albümü (Panoramik Boş)', NULL, 15, 400.00, 1000.00, 10),
	(7, 2, 3, '100lü Cep Albümü (Desenli)', NULL, 30, 75.00, 200.00, 10),
	(10, 3, 2, 'Duracell AAA İnce Pil (4lü)', NULL, 150, 55.00, 130.00, 10),
	(11, 3, 2, 'Varta 2032 Para Pil', NULL, 50, 20.00, 50.00, 10),
	(12, 4, 2, 'Sandisk 64GB SD Kart', NULL, 25, 150.00, 350.00, 10),
	(13, 4, 2, 'Kingston 32GB USB Bellek', NULL, 40, 100.00, 250.00, 10),
	(2, 1, 1, '10x15 Ahşap Çerçeve (Klasik)', NULL, 95, 35.00, 80.00, 10),
	(3, 1, 1, '13x18 Metal Çerçeve (Gümüş)', NULL, 45, 60.00, 150.00, 10),
	(9, 3, 2, 'Duracell AA Kalem Pil (4lü)', NULL, 190, 60.00, 140.00, 10),
	(8, 2, 3, 'Bebek Albümü (Pembe/Mavi)', NULL, 19, 80.00, 220.00, 10),
	(14, 5, 5, 'Sihirli Kupa Bardak (Boş)', NULL, 40, 40.00, 250.00, 10),
	(15, 5, 5, 'Beyaz Porselen Kupa', NULL, 100, 30.00, 150.00, 10),
	(16, 5, 5, 'Anahtarlık (Fotoğrafsız)', NULL, 200, 5.00, 50.00, 10);

INSERT INTO public.sunulan_hizmetler VALUES
	(2, 1, 'Düğün Hikayesi (Video Klip)', 5000.00, NULL, 'Video'),
	(4, 1, 'Tüm Gün Düğün Hikayesi (Kuaförden Çıkışa)', 8000.00, NULL, 'Video'),
	(5, 1, 'Drone Çekimi (Ekstra)', 1500.00, NULL, 'Video'),
	(6, 2, 'Sünnet Stüdyo Çekimi (10 Poz)', 1500.00, NULL, 'Fotoğraf'),
	(12, 3, 'Hamile/Bebek Konsept Çekim', 1200.00, NULL, 'Fotoğraf'),
	(13, 4, '10x15 Amatör Baskı (Adet)', 10.00, NULL, 'Baskı'),
	(14, 4, '13x18 Baskı (Adet)', 20.00, NULL, 'Baskı'),
	(15, 4, 'A4 Boyutunda Baskı', 50.00, NULL, 'Baskı'),
	(16, 4, 'Kupa Bardak Baskısı (+Kupa Dahil)', 150.00, NULL, 'Baskı'),
	(17, 4, 'Kanvas Tablo Baskısı (50x70)', 400.00, NULL, 'Baskı'),
	(18, 4, 'Anahtarlık Baskısı', 50.00, NULL, 'Baskı'),
	(9, 4, '4lü Biyometrik Fotoğraf', 150.00, NULL, 'Fotoğraf'),
	(10, 4, '8li Vesikalık Fotoğraf', 200.00, NULL, 'Fotoğraf'),
	(19, 2, 'Sünnet Dron Çekimi (Ekstra)', 1500.00, NULL, 'Video'),
	(11, 3, 'Stüdyo Aile Çekimi (1 Saat)(Poz Başı Fiyat)', 400.00, NULL, 'Fotoğraf'),
	(1, 1, 'Düğün Dış Çekim (Fotoğraf - 2 Saat)(Albüm Hediye)', 8000.00, NULL, 'Fotoğraf'),
	(20, 1, 'Düğün Fotoğraf Çekimi(Düğün Boyunca)', 5000.00, NULL, 'Fotoğraf'),
	(3, 1, 'Düğün Konvoy Çekimi (Video)', 2000.00, NULL, 'Video'),
	(7, 2, 'Sünnet Konvoy Takibi', 1500.00, NULL, 'Video'),
	(8, 2, 'Sünnet Kınası Çekimi', 2500.00, NULL, 'Video');

INSERT INTO public.tedarikciler VALUES
	(1, 'Saray Çerçeve A.Ş.', NULL, '0212 555 10 20', NULL),
	(2, 'TeknoDepo (Pil/Kart)', NULL, '0216 444 30 40', NULL),
	(3, 'Albüm Dünyası', NULL, '0312 222 55 66', NULL),
	(4, 'Epson/Canon Yetkili Bayi', NULL, '0850 999 88 77', NULL),
	(5, 'Promosyon Toptancısı', NULL, '0532 111 22 33', NULL);

INSERT INTO public.urun_kategorileri VALUES
	(1, 'Çerçeveler', NULL),
	(2, 'Albümler', NULL),
	(3, 'Piller ve Bataryalar', NULL),
	(4, 'Hafıza Kartları & USB', NULL),
	(5, 'Hediyelik (Kupa/Anahtarlık)', NULL);chema: public; Owner: postgres
--

INSERT INTO public.uzmanlik_alanlari VALUES
	(1, 'Fotoğrafçı'),
	(2, 'Kameraman');

INSERT INTO public.yoneticiler VALUES
	(1, 'Kuzey', 'Coşar', '05001112233', 'kuzey@gmail.com', '2020-08-19', true, 'admin', '12345');

SELECT pg_catalog.setval('public.calisanlar_calisan_id_seq', 4, true);

SELECT pg_catalog.setval('public.cekim_randevulari_randevu_id_seq', 2, true);

SELECT pg_catalog.setval('public.demirbaslar_demirbas_id_seq', 4, true);

SELECT pg_catalog.setval('public.giderler_gider_id_seq', 5, true);

SELECT pg_catalog.setval('public.hizmet_kategorileri_kategori_id_seq', 1, true);

SELECT pg_catalog.setval('public.hizmet_paketleri_paket_id_seq', 18, true);

SELECT pg_catalog.setval('public.kargo_firmalari_kargo_id_seq', 3, true);

SELECT pg_catalog.setval('public.kargo_gonderileri_gonderi_id_seq', 1, false);

SELECT pg_catalog.setval('public.musteriler_musteri_id_seq', 5, true);

SELECT pg_catalog.setval('public.sarf_malzemeleri_malzeme_id_seq', 6, true);

SELECT pg_catalog.setval('public.satis_detaylari_detay_id_seq', 8, true);

SELECT pg_catalog.setval('public.satislar_satis_id_seq', 3, true);

SELECT pg_catalog.setval('public.stoktaki_urunler_urun_id_seq', 16, true);

SELECT pg_catalog.setval('public.tedarikciler_tedarikci_id_seq', 1, true);

SELECT pg_catalog.setval('public.urun_kategorileri_kategori_id_seq', 6, true);

SELECT pg_catalog.setval('public.uzmanlik_alanlari_uzmanlik_id_seq', 2, true);

ALTER TABLE ONLY public.calisanlar
    ADD CONSTRAINT calisanlar_pkey PRIMARY KEY (calisan_id);

ALTER TABLE ONLY public.cekim_randevulari
    ADD CONSTRAINT cekim_randevulari_pkey PRIMARY KEY (randevu_id);

ALTER TABLE ONLY public.demirbaslar
    ADD CONSTRAINT demirbaslar_pkey PRIMARY KEY (demirbas_id);

ALTER TABLE ONLY public.giderler
    ADD CONSTRAINT giderler_pkey PRIMARY KEY (gider_id);

ALTER TABLE ONLY public.hizmet_kategorileri
    ADD CONSTRAINT hizmet_kategorileri_pkey PRIMARY KEY (kategori_id);

ALTER TABLE ONLY public.sunulan_hizmetler
    ADD CONSTRAINT hizmet_paketleri_pkey PRIMARY KEY (paket_id);

ALTER TABLE ONLY public.iller
    ADD CONSTRAINT iller_pkey PRIMARY KEY (plaka_kodu);

ALTER TABLE ONLY public.kargo_firmalari
    ADD CONSTRAINT kargo_firmalari_pkey PRIMARY KEY (kargo_id);

ALTER TABLE ONLY public.kargo_gonderileri
    ADD CONSTRAINT kargo_gonderileri_pkey PRIMARY KEY (gonderi_id);

ALTER TABLE ONLY public.musteriler
    ADD CONSTRAINT musteriler_pkey PRIMARY KEY (musteri_id);

ALTER TABLE ONLY public.personeller
    ADD CONSTRAINT personeller_pkey PRIMARY KEY (calisan_id);

ALTER TABLE ONLY public.sarf_malzemeleri
    ADD CONSTRAINT sarf_malzemeleri_pkey PRIMARY KEY (malzeme_id);

ALTER TABLE ONLY public.satis_detaylari
    ADD CONSTRAINT satis_detaylari_pkey PRIMARY KEY (detay_id);

ALTER TABLE ONLY public.satislar
    ADD CONSTRAINT satislar_pkey PRIMARY KEY (satis_id);

ALTER TABLE ONLY public.stoktaki_urunler
    ADD CONSTRAINT stoktaki_urunler_barkod_no_key UNIQUE (barkod_no);

ALTER TABLE ONLY public.stoktaki_urunler
    ADD CONSTRAINT stoktaki_urunler_pkey PRIMARY KEY (urun_id);

ALTER TABLE ONLY public.tedarikciler
    ADD CONSTRAINT tedarikciler_pkey PRIMARY KEY (tedarikci_id);

ALTER TABLE ONLY public.urun_kategorileri
    ADD CONSTRAINT urun_kategorileri_pkey PRIMARY KEY (kategori_id);

ALTER TABLE ONLY public.uzmanlik_alanlari
    ADD CONSTRAINT uzmanlik_alanlari_pkey PRIMARY KEY (uzmanlik_id);

ALTER TABLE ONLY public.yoneticiler
    ADD CONSTRAINT yoneticiler_kullanici_adi_key UNIQUE (kullanici_adi);

ALTER TABLE ONLY public.yoneticiler
    ADD CONSTRAINT yoneticiler_pkey PRIMARY KEY (calisan_id);


CREATE TRIGGER trg_genel_toplam AFTER INSERT OR DELETE OR UPDATE ON public.satis_detaylari FOR EACH ROW EXECUTE FUNCTION public.fn_genel_toplam_guncelle();

CREATE TRIGGER trg_kritik_seviye AFTER UPDATE ON public.sarf_malzemeleri FOR EACH ROW EXECUTE FUNCTION public.fn_kritik_stok_kontrol();

CREATE TRIGGER trg_satir_toplam BEFORE INSERT OR UPDATE ON public.satis_detaylari FOR EACH ROW EXECUTE FUNCTION public.fn_satir_toplam_hesapla();

CREATE TRIGGER trg_stok_dus AFTER INSERT ON public.satis_detaylari FOR EACH ROW EXECUTE FUNCTION public.fn_stok_dus();

ALTER TABLE ONLY public.cekim_randevulari
    ADD CONSTRAINT cekim_randevulari_musteri_id_fkey FOREIGN KEY (musteri_id) REFERENCES public.musteriler(musteri_id);

ALTER TABLE ONLY public.cekim_randevulari
    ADD CONSTRAINT cekim_randevulari_paket_id_fkey FOREIGN KEY (paket_id) REFERENCES public.sunulan_hizmetler(paket_id);

ALTER TABLE ONLY public.demirbaslar
    ADD CONSTRAINT demirbaslar_tedarikci_id_fkey FOREIGN KEY (tedarikci_id) REFERENCES public.tedarikciler(tedarikci_id);

ALTER TABLE ONLY public.giderler
    ADD CONSTRAINT giderler_demirbas_id_fkey FOREIGN KEY (demirbas_id) REFERENCES public.demirbaslar(demirbas_id);

ALTER TABLE ONLY public.sunulan_hizmetler
    ADD CONSTRAINT hizmet_paketleri_kategori_id_fkey FOREIGN KEY (kategori_id) REFERENCES public.hizmet_kategorileri(kategori_id);

ALTER TABLE ONLY public.kargo_gonderileri
    ADD CONSTRAINT kargo_gonderileri_kargo_firma_id_fkey FOREIGN KEY (kargo_firma_id) REFERENCES public.kargo_firmalari(kargo_id);

ALTER TABLE ONLY public.kargo_gonderileri
    ADD CONSTRAINT kargo_gonderileri_musteri_id_fkey FOREIGN KEY (musteri_id) REFERENCES public.musteriler(musteri_id);

ALTER TABLE ONLY public.kargo_gonderileri
    ADD CONSTRAINT kargo_gonderileri_satis_id_fkey FOREIGN KEY (satis_id) REFERENCES public.satislar(satis_id);

ALTER TABLE ONLY public.musteriler
    ADD CONSTRAINT musteriler_il_kodu_fkey FOREIGN KEY (il_kodu) REFERENCES public.iller(plaka_kodu);

ALTER TABLE ONLY public.personeller
    ADD CONSTRAINT personeller_uzmanlik_id_fkey FOREIGN KEY (uzmanlik_id) REFERENCES public.uzmanlik_alanlari(uzmanlik_id);

ALTER TABLE ONLY public.sarf_malzemeleri
    ADD CONSTRAINT sarf_malzemeleri_tedarikci_id_fkey FOREIGN KEY (tedarikci_id) REFERENCES public.tedarikciler(tedarikci_id);

ALTER TABLE ONLY public.satis_detaylari
    ADD CONSTRAINT satis_detaylari_paket_id_fkey FOREIGN KEY (paket_id) REFERENCES public.sunulan_hizmetler(paket_id);

ALTER TABLE ONLY public.satis_detaylari
    ADD CONSTRAINT satis_detaylari_satis_id_fkey FOREIGN KEY (satis_id) REFERENCES public.satislar(satis_id);

ALTER TABLE ONLY public.satis_detaylari
    ADD CONSTRAINT satis_detaylari_urun_id_fkey FOREIGN KEY (urun_id) REFERENCES public.stoktaki_urunler(urun_id);

ALTER TABLE ONLY public.satislar
    ADD CONSTRAINT satislar_musteri_id_fkey FOREIGN KEY (musteri_id) REFERENCES public.musteriler(musteri_id);

ALTER TABLE ONLY public.stoktaki_urunler
    ADD CONSTRAINT stoktaki_urunler_kategori_id_fkey FOREIGN KEY (kategori_id) REFERENCES public.urun_kategorileri(kategori_id);

ALTER TABLE ONLY public.stoktaki_urunler
    ADD CONSTRAINT stoktaki_urunler_tedarikci_id_fkey FOREIGN KEY (tedarikci_id) REFERENCES public.tedarikciler(tedarikci_id);
    
\unrestrict G4GJgwF7QWCNvp2hQmtlZagrFR4AsKcjhxreMaMrCAoLOjcbixTklqqXCmAlxgT

