# Fotoğraf Dükkanı Veritabanı

Bir fotoğraf dükkanının işlerini takip eden PostgreSQL veritabanı ve PyQt5 ile yazılmış masaüstü uygulaması.

## İçerik

- `fotograf_db_sql_kodları.sql`: Veritabanının tamamı (tablolar, trigger'lar, stored procedure'ler ve örnek veriler)
- `fotograf_dukkan_uyg.py`: Veritabanına bağlanan arayüz

## Veritabanı

Müşteriler, personel, çekim randevuları, satışlar, stok, giderler, demirbaşlar, tedarikçiler ve kargo gönderileri için tablolar var.

Trigger'lar:
- Satış satırının toplamını hesaplama
- Satışın genel toplamını güncelleme
- Satıştan sonra stoktan düşme
- Stok kritik seviyenin altına inince uyarı verme

Stored procedure'ler:
- Yeni randevu oluşturma
- Stok ekleme
- Kargo durumunu güncelleme
- Tarih aralığına göre ciro raporu

## Uygulama

Giriş ekranından sonra randevu takvimi, satış/kasa ve müşteriler sekmeleri açılıyor. Yönetici olarak giriş yapılınca giderler, demirbaşlar ve kritik stok sekmelerinin olduğu yönetici paneli de görünüyor.

## Çalıştırma

1. PostgreSQL'de `fotograf_db` adında bir veritabanı oluştur ve SQL dosyasını içe aktar:
   ```
   createdb -U postgres fotograf_db
   psql -U postgres -d fotograf_db -f fotograf_db_sql_kodları.sql
   ```
2. Gerekli kütüphaneleri kur:
   ```
   pip install psycopg2-binary PyQt5
   ```
3. PostgreSQL şifreni `DB_SIFRE` ortam değişkenine yazıp uygulamayı çalıştır:
   ```
   export DB_SIFRE=senin_sifren
   python fotograf_dukkan_uyg.py
   ```
   Windows'ta `export` yerine `set DB_SIFRE=senin_sifren` kullanılır.
