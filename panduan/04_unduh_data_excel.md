# Unduh data per layer (Excel, KMZ, GeoPackage)

Menu **Unduh data (Excel, KMZ, GPKG)** di panel kiri dashboard mengunduh setiap layer dalam tiga format:

| Tombol | Format | Untuk | Koordinat |
|---|---|---|---|
| XLSX | Excel | tabel, rekap, laporan | kolom UTM 49S dan WGS84 |
| KMZ | Google Earth | dibuka di HP/Google Earth, atribut di popup | WGS84 |
| GPKG | GeoPackage | QGIS / ArcGIS | UTM 49S (EPSG:32749) |

Isi kolom (sama untuk ketiga format):

- semua atribut layer;
- titik: koordinat **X, Y (UTM 49S)** dan **Lon, Lat (WGS84)**;
- garis: **panjang garis (m)**, jumlah titik, koordinat awal dan akhir;
- poligon: luas, keliling, dan koordinat titik tengah.

File dibuat langsung di browser. Untuk GPKG, browser memuat pustaka sql.js dari cdnjs sekali saat tombol pertama kali ditekan (perlu internet).

## Kode akses

Tombol unduh baru muncul setelah pengguna memasukkan **kode akses**. Kodenya **sama dengan kode unggah foto** (`KODE_AKSES` di `foto/Code.gs`) dan diperiksa oleh Google Apps Script, jadi kode tidak pernah tersimpan di repo atau di halaman web. Setelah kode benar, tombol tetap terbuka sampai tab browser ditutup.

Catatan: ini membatasi tombol di dashboard. File `data/*.geojson` di GitHub tetap publik.

## Memasang (sekali, oleh pemilik Apps Script)

Pemeriksaan kode ditambahkan ke `foto/Code.gs` (fungsi `doGet`). Setelah file itu berubah:

1. Buka proyek Apps Script foto (script.google.com) dengan akun yang memasangnya.
2. Salin seluruh isi `foto/Code.gs` yang baru ke editor, **kecuali baris `KODE_AKSES`**: biarkan kode yang sudah ada. Simpan.
3. **Deploy > Manage deployments >** ikon pensil pada deployment yang ada **> Version: New version > Deploy**.
   Jangan membuat deployment baru, supaya alamat `FOTO_URL` di `js/app.js` tidak berubah.
4. Buka dashboard, menu **Unduh data (Excel, KMZ, GPKG)**, masukkan kode akses, lalu tekan **Buka unduhan**.

Bila muncul pesan "Server Apps Script belum diperbarui", langkah 3 belum dilakukan.
