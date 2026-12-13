import sys
import os
import psycopg2
from PyQt5.QtWidgets import (QApplication, QMainWindow, QWidget, QVBoxLayout, QHBoxLayout, 
                             QPushButton, QLabel, QLineEdit, QTableWidget, QTableWidgetItem, 
                             QHeaderView, QMessageBox, QComboBox, QListWidget, QTabWidget, 
                             QGroupBox, QDialog, QFormLayout, QDateEdit, QTimeEdit, QDateTimeEdit)
from PyQt5.QtCore import Qt, QDate, QTime
from PyQt5.QtGui import QFont, QIcon

DB_CONFIG = {
    "dbname": "fotograf_db",
    "user": "postgres",
    "password": os.environ.get("DB_SIFRE", ""),
    "host": "localhost",
    "port": "5432"
}

class GirisDialog(QDialog):
    def __init__(self):
        super().__init__()
        self.setWindowTitle("Kullanıcı Girişi")
        self.setGeometry(400, 300, 300, 150)
        self.yonetici_mi = False
        self.kullanici_id = None
        self.initUI()

    def initUI(self):
        layout = QFormLayout()
        self.inp_user = QLineEdit()
        self.inp_pass = QLineEdit()
        self.inp_pass.setEchoMode(QLineEdit.Password)
        
        layout.addRow("Kullanıcı Adı:", self.inp_user)
        layout.addRow("Şifre:", self.inp_pass)
        
        btn_giris = QPushButton("Giriş Yap")
        btn_giris.clicked.connect(self.kontrol_et)
        layout.addRow(btn_giris)
        self.setLayout(layout)

    def kontrol_et(self):
        user = self.inp_user.text()
        pwd = self.inp_pass.text()
        
        try:
            conn = psycopg2.connect(**DB_CONFIG)
            cur = conn.cursor()
            cur.execute("SELECT calisan_id FROM yoneticiler WHERE kullanici_adi=%s AND sifre=%s", (user, pwd))
            res = cur.fetchone()
            
            if res:
                self.yonetici_mi = True
                self.kullanici_id = res[0]
                self.accept()
            else:
                if user == "personel" and pwd == "1234":
                    self.yonetici_mi = False
                    self.accept()
                else:
                    QMessageBox.warning(self, "Hata", "Hatalı kullanıcı adı veya şifre!")
            conn.close()
        except Exception as e:
            QMessageBox.critical(self, "Bağlantı Hatası", str(e))

class RandevuEkrani(QWidget):
    def __init__(self):
        super().__init__()
        self.initUI()
        self.baglanti_kur()

    def baglanti_kur(self):
        try:
            self.conn = psycopg2.connect(**DB_CONFIG)
            self.cursor = self.conn.cursor()
            self.verileri_yukle()
            self.randevulari_listele()
        except Exception as e:
            print(f"Randevu Bağlantı Hatası: {e}")

    def initUI(self):
        layout = QHBoxLayout()

        grp_form = QGroupBox("Yeni Randevu Oluştur")
        form = QFormLayout()

        self.combo_musteri = QComboBox()
        self.combo_hizmet = QComboBox()
        self.combo_personel = QComboBox()
        
        self.date_edit = QDateTimeEdit(QDate.currentDate())
        self.date_edit.setDisplayFormat("yyyy-MM-dd HH:mm")
        self.date_edit.setCalendarPopup(True)

        self.inp_mekan = QLineEdit()
        self.inp_mekan.setPlaceholderText("Örn: Sapanca Gölü / Stüdyo")

        form.addRow("Müşteri Seç:", self.combo_musteri)
        form.addRow("Hizmet Türü:", self.combo_hizmet)
        form.addRow("Çekecek Personel:", self.combo_personel)
        form.addRow("Tarih ve Saat:", self.date_edit)
        form.addRow("Çekim Yeri:", self.inp_mekan)

        btn_kaydet = QPushButton("Randevuyu Kaydet")
        btn_kaydet.setStyleSheet("background-color: #2196F3; color: white; font-weight: bold;")
        btn_kaydet.clicked.connect(self.randevu_kaydet)
        form.addRow(btn_kaydet)
        
        grp_form.setLayout(form)
        layout.addWidget(grp_form, 1)

        grp_liste = QGroupBox("Bekleyen Randevular")
        layout_liste = QVBoxLayout()
        self.table_randevu = QTableWidget()
        self.table_randevu.setColumnCount(5)
        self.table_randevu.setHorizontalHeaderLabels(["Tarih", "Müşteri", "Hizmet", "Personel", "Mekan"])
        self.table_randevu.horizontalHeader().setSectionResizeMode(QHeaderView.Stretch)
        
        btn_yenile = QPushButton("Listeyi Yenile")
        btn_yenile.clicked.connect(self.randevulari_listele)
        
        layout_liste.addWidget(self.table_randevu)
        layout_liste.addWidget(btn_yenile)
        grp_liste.setLayout(layout_liste)
        layout.addWidget(grp_liste, 2)

        self.setLayout(layout)

    def verileri_yukle(self):
        self.combo_musteri.clear()
        self.cursor.execute("SELECT musteri_id, ad, soyad FROM musteriler")
        for m in self.cursor.fetchall():
            self.combo_musteri.addItem(f"{m[1]} {m[2]}", m[0])

        self.combo_hizmet.clear()
        self.cursor.execute("SELECT paket_id, hizmet_adi, hizmet_turu FROM sunulan_hizmetler")
        for h in self.cursor.fetchall():
            self.combo_hizmet.addItem(f"{h[1]} ({h[2]})", h[0])

        self.cursor.execute("""
            SELECT p.calisan_id, p.ad, p.soyad, u.alan_adi 
            FROM personeller p 
            JOIN uzmanlik_alanlari u ON p.uzmanlik_id = u.uzmanlik_id
        """)
        for p in self.cursor.fetchall():
            self.combo_personel.addItem(f"{p[1]} {p[2]} - {p[3]}", p[0])

    def randevu_kaydet(self):
        try:
            m_id = self.combo_musteri.currentData()
            h_id = self.combo_hizmet.currentData()
            p_id = self.combo_personel.currentData()
            tarih = self.date_edit.dateTime().toString("yyyy-MM-dd HH:mm:00")
            mekan = self.inp_mekan.text()

            self.cursor.execute("CALL sp_yeni_randevu(%s, %s, %s, %s, %s)", 
                                (m_id, h_id, p_id, tarih, mekan))
            self.conn.commit()
            QMessageBox.information(self, "Başarılı", "Randevu başarıyla oluşturuldu!")
            self.randevulari_listele()
        except Exception as e:
            self.conn.rollback()
            QMessageBox.warning(self, "Randevu Hatası", f"Hata oluştu:\n{e}")

    def randevulari_listele(self):
        sql = """
            SELECT r.randevu_tarihi, m.ad || ' ' || m.soyad, h.hizmet_adi, c.ad || ' ' || c.soyad, r.mekan_adresi
            FROM cekim_randevulari r
            JOIN musteriler m ON r.musteri_id = m.musteri_id
            JOIN sunulan_hizmetler h ON r.paket_id = h.paket_id
            JOIN calisanlar c ON r.personel_id = c.calisan_id
            ORDER BY r.randevu_tarihi DESC
        """
        self.cursor.execute(sql)
        data = self.cursor.fetchall()
        self.table_randevu.setRowCount(0)
        for r_idx, row in enumerate(data):
            self.table_randevu.insertRow(r_idx)
            for c_idx, val in enumerate(row):
                self.table_randevu.setItem(r_idx, c_idx, QTableWidgetItem(str(val)))


class YoneticiPaneli(QWidget):
    def __init__(self):
        super().__init__()
        self.conn = psycopg2.connect(**DB_CONFIG)
        self.cursor = self.conn.cursor()
        self.initUI()
        self.verileri_getir()

    def initUI(self):
        layout = QVBoxLayout()
        
        grp_finans = QGroupBox("💰 Finansal Durum")
        layout_finans = QHBoxLayout()
        self.lbl_gelir = QLabel("Toplam Gelir: 0 TL")
        self.lbl_gelir.setStyleSheet("color: green; font-size: 16px; font-weight: bold;")
        self.lbl_gider = QLabel("Toplam Gider: 0 TL")
        self.lbl_gider.setStyleSheet("color: red; font-size: 16px; font-weight: bold;")
        self.lbl_kar = QLabel("NET KÂR: 0 TL")
        self.lbl_kar.setStyleSheet("color: blue; font-size: 18px; font-weight: bold;")
        
        layout_finans.addWidget(self.lbl_gelir)
        layout_finans.addWidget(self.lbl_gider)
        layout_finans.addWidget(self.lbl_kar)
        grp_finans.setLayout(layout_finans)
        layout.addWidget(grp_finans)

        tabs = QTabWidget()
        
        self.tab_gider = QWidget(); l_gider = QVBoxLayout()
        self.tbl_gider = QTableWidget(); self.tbl_gider.setColumnCount(4)
        self.tbl_gider.setHorizontalHeaderLabels(["Tür", "Açıklama", "Tutar", "Tarih"])
        self.tbl_gider.horizontalHeader().setSectionResizeMode(QHeaderView.Stretch)
        l_gider.addWidget(self.tbl_gider); self.tab_gider.setLayout(l_gider)
        
        self.tab_demirbas = QWidget(); l_demirbas = QVBoxLayout()
        self.tbl_demirbas = QTableWidget(); self.tbl_demirbas.setColumnCount(4)
        self.tbl_demirbas.setHorizontalHeaderLabels(["Cihaz Adı", "Türü", "Durum", "Alım Tarihi"])
        self.tbl_demirbas.horizontalHeader().setSectionResizeMode(QHeaderView.Stretch)
        l_demirbas.addWidget(self.tbl_demirbas); self.tab_demirbas.setLayout(l_demirbas)

        self.tab_stok = QWidget(); l_stok = QVBoxLayout()
        self.tbl_stok = QTableWidget(); self.tbl_stok.setColumnCount(3)
        self.tbl_stok.setHorizontalHeaderLabels(["Ürün", "Kalan", "Kritik Seviye"])
        self.tbl_stok.setStyleSheet("color: red;")
        self.tbl_stok.horizontalHeader().setSectionResizeMode(QHeaderView.Stretch)
        l_stok.addWidget(self.tbl_stok); self.tab_stok.setLayout(l_stok)

        tabs.addTab(self.tab_gider, "💸 Giderler")
        tabs.addTab(self.tab_demirbas, "📷 Demirbaşlar")
        tabs.addTab(self.tab_stok, "⚠️ Kritik Stok")
        layout.addWidget(tabs)

        btn_yenile = QPushButton("Verileri Güncelle")
        btn_yenile.clicked.connect(self.verileri_getir)
        layout.addWidget(btn_yenile)

        self.setLayout(layout)

    def verileri_getir(self):
        try:
            self.cursor.execute("SELECT SUM(toplam_tutar) FROM satislar")
            gelir = self.cursor.fetchone()[0] or 0
            
            self.cursor.execute("SELECT SUM(tutar) FROM giderler")
            gider = self.cursor.fetchone()[0] or 0
            
            kar = gelir - gider
            self.lbl_gelir.setText(f"Toplam Gelir: {gelir:,.2f} TL")
            self.lbl_gider.setText(f"Toplam Gider: {gider:,.2f} TL")
            self.lbl_kar.setText(f"NET KÂR: {kar:,.2f} TL")
            self.cursor.execute("SELECT gider_turu, aciklama, tutar, tarih FROM giderler ORDER BY tarih DESC")
            data_gider = self.cursor.fetchall()
            self.tbl_gider.setRowCount(0)
            for r, row in enumerate(data_gider):
                self.tbl_gider.insertRow(r)
                for c, val in enumerate(row):
                    self.tbl_gider.setItem(r, c, QTableWidgetItem(str(val)))

            self.cursor.execute("SELECT demirbas_adi, tur, durum, alim_tarihi FROM demirbaslar")
            data_demirbas = self.cursor.fetchall()
            self.tbl_demirbas.setRowCount(0)
            for r, row in enumerate(data_demirbas):
                self.tbl_demirbas.insertRow(r)
                for c, val in enumerate(row):
                    self.tbl_demirbas.setItem(r, c, QTableWidgetItem(str(val)))

            self.cursor.execute("SELECT urun_adi, stok_miktari, kritik_stok_seviyesi FROM stoktaki_urunler WHERE stok_miktari <= kritik_stok_seviyesi")
            data_stok = self.cursor.fetchall()
            self.tbl_stok.setRowCount(0)
            for r, row in enumerate(data_stok):
                self.tbl_stok.insertRow(r)
                for c, val in enumerate(row):
                    self.tbl_stok.setItem(r, c, QTableWidgetItem(str(val)))

        except Exception as e:
            print(f"Veri çekme hatası: {e}")

class SatisEkrani(QWidget):
    def __init__(self):
        super().__init__()
        self.sepet = [] 
        self.initUI()
        self.baglanti_kur()

    def baglanti_kur(self):
        try:
            self.conn = psycopg2.connect(**DB_CONFIG)
            self.cursor = self.conn.cursor()
            self.verileri_yukle()
        except Exception:
            pass

    def initUI(self):
        layout = QVBoxLayout()
        grp = QGroupBox("Kasa İşlemleri")
        l_form = QVBoxLayout()
        
        self.combo_personel = QComboBox()
        self.combo_urun = QComboBox()
        self.inp_adet = QLineEdit("1")
        
        l_form.addWidget(QLabel("İşlemi Yapan Personel/Yönetici:"))
        l_form.addWidget(self.combo_personel)
        l_form.addWidget(QLabel("Ürün/Hizmet:"))
        l_form.addWidget(self.combo_urun)
        l_form.addWidget(QLabel("Adet:"))
        l_form.addWidget(self.inp_adet)
        
        btn_ekle = QPushButton("Sepete Ekle")
        btn_ekle.setStyleSheet("background-color: orange; color: white;")
        btn_ekle.clicked.connect(self.sepete_ekle)
        l_form.addWidget(btn_ekle)
        grp.setLayout(l_form)
        layout.addWidget(grp)

        self.liste_sepet = QListWidget()
        layout.addWidget(self.liste_sepet)

        self.lbl_toplam = QLabel("Toplam: 0.00 TL")
        self.lbl_toplam.setFont(QFont("Arial", 14))
        layout.addWidget(self.lbl_toplam, alignment=Qt.AlignRight)

        btn_bitir = QPushButton("SATIŞI TAMAMLA")
        btn_bitir.setStyleSheet("background-color: green; color: white; height: 40px;")
        btn_bitir.clicked.connect(self.satisi_tamamla)
        layout.addWidget(btn_bitir)
        self.setLayout(layout)

    def verileri_yukle(self):
        self.combo_personel.clear()
        self.cursor.execute("SELECT calisan_id, ad, soyad FROM calisanlar WHERE aktif_mi = true")
        for p in self.cursor.fetchall():
            self.combo_personel.addItem(f"{p[1]} {p[2]}", p[0])

        self.combo_urun.clear()
        self.cursor.execute("SELECT urun_id, urun_adi, satis_fiyati FROM stoktaki_urunler WHERE stok_miktari > 0")
        for u in self.cursor.fetchall():
            self.combo_urun.addItem(f"[ÜRÜN] {u[1]} ({u[2]} TL)", {'tur': 'urun', 'id': u[0], 'fiyat': u[2]})
        
        self.cursor.execute("SELECT paket_id, hizmet_adi, taban_fiyat FROM sunulan_hizmetler")
        for h in self.cursor.fetchall():
            self.combo_urun.addItem(f"[HİZMET] {h[1]} ({h[2]} TL)", {'tur': 'hizmet', 'id': h[0], 'fiyat': h[2]})

    def sepete_ekle(self):
        idx = self.combo_urun.currentIndex()
        if idx < 0: return
        data = self.combo_urun.itemData(idx)
        adet = int(self.inp_adet.text())
        tutar = float(data['fiyat']) * adet
        
        self.sepet.append({'tur': data['tur'], 'id': data['id'], 'miktar': adet, 'fiyat': data['fiyat'], 'tutar': tutar})
        self.liste_sepet.addItem(f"{self.combo_urun.currentText()} x {adet} = {tutar} TL")
        self.lbl_toplam.setText(f"Toplam: {sum(x['tutar'] for x in self.sepet)} TL")

    def satisi_tamamla(self):
        if not self.sepet: return
        try:
            pid = self.combo_personel.currentData()
            self.cursor.execute("INSERT INTO satislar (personel_id, satis_tarihi) VALUES (%s, NOW()) RETURNING satis_id", (pid,))
            sid = self.cursor.fetchone()[0]
            
            for item in self.sepet:
                uid = item['id'] if item['tur'] == 'urun' else None
                hid = item['id'] if item['tur'] == 'hizmet' else None
                
                self.cursor.execute("INSERT INTO satis_detaylari (satis_id, urun_id, paket_id, miktar, birim_fiyat) VALUES (%s, %s, %s, %s, %s)", 
                                    (sid, uid, hid, item['miktar'], item['fiyat']))
            
            self.conn.commit()
            QMessageBox.information(self, "Başarılı", "Satış tamamlandı!")
            self.sepet = []
            self.liste_sepet.clear()
            self.verileri_yukle()
        except Exception as e:
            self.conn.rollback()
            QMessageBox.warning(self, "Hata", str(e))

class MusteriEkrani(QWidget):
    def __init__(self):
        super().__init__()
        self.initUI()
        self.baglanti_kur()
    
    def baglanti_kur(self):
        self.conn = psycopg2.connect(**DB_CONFIG)
        self.cursor = self.conn.cursor()
        self.listele()

    def initUI(self):
        layout = QVBoxLayout()
        self.inp_ara = QLineEdit(); self.inp_ara.setPlaceholderText("Müşteri Ara...")
        self.inp_ara.textChanged.connect(self.ara)
        layout.addWidget(self.inp_ara)
        
        self.tbl = QTableWidget(); self.tbl.setColumnCount(3); self.tbl.setHorizontalHeaderLabels(["ID", "Ad Soyad", "Telefon"])
        self.tbl.horizontalHeader().setSectionResizeMode(QHeaderView.Stretch)
        layout.addWidget(self.tbl)
        
        form = QHBoxLayout()
        self.ad = QLineEdit(); self.ad.setPlaceholderText("Ad")
        self.soyad = QLineEdit(); self.soyad.setPlaceholderText("Soyad")
        self.tel = QLineEdit(); self.tel.setPlaceholderText("Tel")
        btn = QPushButton("Ekle"); btn.clicked.connect(self.ekle)
        form.addWidget(self.ad); form.addWidget(self.soyad); form.addWidget(self.tel); form.addWidget(btn)
        layout.addLayout(form)
        self.setLayout(layout)

    def listele(self, sql="SELECT musteri_id, ad, soyad, telefon FROM musteriler", params=None):
        self.cursor.execute(sql, params)
        data = self.cursor.fetchall()
        self.tbl.setRowCount(0)
        for r, row in enumerate(data):
            self.tbl.insertRow(r)
            self.tbl.setItem(r, 0, QTableWidgetItem(str(row[0])))
            self.tbl.setItem(r, 1, QTableWidgetItem(f"{row[1]} {row[2]}"))
            self.tbl.setItem(r, 2, QTableWidgetItem(str(row[3])))

    def ara(self):
        txt = self.inp_ara.text()
        self.listele("SELECT musteri_id, ad, soyad, telefon FROM musteriler WHERE ad ILIKE %s OR soyad ILIKE %s", (f'%{txt}%', f'%{txt}%'))

    def ekle(self):
        try:
            self.cursor.execute("INSERT INTO musteriler (ad, soyad, telefon, il_kodu) VALUES (%s, %s, %s, 54)", (self.ad.text(), self.soyad.text(), self.tel.text()))
            self.conn.commit()
            self.listele()
            self.ad.clear(); self.soyad.clear(); self.tel.clear()
        except Exception as e:
            QMessageBox.warning(self, "Hata", str(e))

class AnaPencere(QMainWindow):
    def __init__(self, yonetici_mi):
        super().__init__()
        self.setWindowTitle("Fotoğraf Stüdyosu v2.0 (PRO)")
        self.setGeometry(100, 100, 1100, 750)
        
        tabs = QTabWidget()
        tabs.addTab(RandevuEkrani(), "📅 Randevu Takvimi")
        tabs.addTab(SatisEkrani(), "💰 Satış / Kasa")
        tabs.addTab(MusteriEkrani(), "👥 Müşteriler")
        
        if yonetici_mi:
            tabs.addTab(YoneticiPaneli(), "🔒 YÖNETİCİ PANELİ")
        
        self.setCentralWidget(tabs)

if __name__ == '__main__':
    app = QApplication(sys.argv)
    
    login = GirisDialog()
    if login.exec_() == QDialog.Accepted:
        window = AnaPencere(login.yonetici_mi)
        window.show()
        sys.exit(app.exec_())