# WebGIS Monitoring Konstruksi Pipa Sewerage CWIS-06

Peta web untuk memantau pekerjaan pipa lateral, manhole, test pit, bore log, house inlet, dan foto kegiatan lapangan Paket CWIS-06 (Genuk B, Semarang: Banjardowo dan Genuksari). Dipakai bersama oleh engineer, tim komersial pengadaan, dan QSHE.

- **Dashboard:** https://cwis-06.github.io/Dashboard-CWIS-06/
- **Repo:** https://github.com/cwis-06/Dashboard-CWIS-06
- **Biaya lisensi:** Rp 0. Semua komponen gratis atau open source (QGIS, PostgreSQL/PostGIS, Leaflet, GitHub Pages, Google Apps Script).

README ini ditulis supaya sistem yang sama bisa **dibuat ulang di proyek lain oleh orang yang belum pernah memakainya**. Ikuti urutan bagiannya.

| Bagian | Untuk siapa |
|---|---|
| [1. Cara kerja sistem](#1-cara-kerja-sistem) | Semua orang, baca dulu |
| [2. Isi repo: apa yang ada di GitHub](#2-isi-repo-apa-yang-ada-di-github) | Pengelola |
| [3. Replikasi ke proyek lain, langkah demi langkah](#3-replikasi-ke-proyek-lain-langkah-demi-langkah) | Pengelola yang membangun sistem baru |
| [4. Alur kerja harian](#4-alur-kerja-harian) | Engineer / admin data |
| [5. Daftar skrip](#5-daftar-skrip) | Engineer / admin data |
| [6. Menggunakan dashboard](#6-menggunakan-dashboard) | Semua pengguna |
| [7. Referensi teknis](#7-referensi-teknis) | Saat butuh detail |

Panduan per fitur ada di folder [`panduan/`](panduan/README.md): sinkron test pit dari Google Sheet, salinan foto ke SharePoint, dan watermark foto kamera.

---

## 1. Cara kerja sistem

```
                 (edit data)                      (otomatis, 1 klik)                (publik)
 Engineer  ──>  QGIS + PostgreSQL/PostGIS  ──>  update_dashboard.bat  ──>  GitHub  ──>  GitHub Pages
                 database proyek                 periksa data, ekspor        repo        peta web
                                                 GeoJSON, git push
 Google Sheet test pit ───────────────────────────┘ (diambil saat update)

 Petugas lapangan ── tombol "Foto" di peta ──> Google Apps Script ──> Google Drive + Google Sheet
                                               (foto/Code.gs)          (foto dibaca langsung oleh peta)
```

Hal penting yang perlu dipahami:

1. **Database adalah sumber kebenaran.** Semua data diedit di QGIS (tabel di schema `sewer`), bukan di file GeoJSON.
2. **Peta web tidak membaca database.** Peta hanya membaca file `data/*.geojson` yang diekspor oleh `update_dashboard.bat`. Jadi setelah mengedit, data baru tampil di web setelah skrip itu dijalankan.
3. **Foto tidak lewat repo.** Foto langsung masuk ke Google Drive dan langsung tampil di peta, tanpa menjalankan skrip.
4. **Tidak ada password di repo.** Koneksi database, ID Sheet/Drive, dan kode akses foto disimpan di komputer atau di akun Google masing-masing.

---

## 2. Isi repo: apa yang ada di GitHub

GitHub hanya berisi **file untuk web** dan **bahan untuk belajar/replikasi**. Data mentah dan skrip sekali pakai tetap di laptop.

| Ikut ke GitHub | Fungsi |
|---|---|
| `index.html`, `css/`, `js/`, `img/` | Tampilan dan logika peta web |
| `data/*.geojson`, `data/meta.json`, `data/progress_history.csv` | Data hasil ekspor (ditulis skrip, jangan diedit tangan) |
| `tiles/ortho/` | Tile ortofoto (peta dasar foto udara) |
| `README.md`, `panduan/` | Dokumentasi dan panduan replikasi |
| `*.bat`, `_koneksi.bat`, `config_lokal.contoh.bat` | Skrip untuk mengelola data (Windows) |
| `otomasi_qgis_monitor.sql`, `sql/` | Struktur database dan otomasi (view, pemeriksaan data, test pit, bore log, pipa persil) |
| `sinkron/` | Pengambil data test pit dari Google Sheet |
| `foto/*.gs` | Kode backend foto (disalin ke Google Apps Script, tidak berjalan di GitHub) |

| **Tidak** ikut ke GitHub (lihat `.gitignore`) | Alasan |
|---|---|
| `config_lokal.bat`, `diagnosa_hasil.txt` | Pengaturan dan hasil cek milik tiap komputer |
| `*.tif`, `*.dwg`, `*.dxf`, `*.xlsx`, `*.pdf`, `*.zip` | Data mentah besar; yang dipakai web sudah diubah menjadi tile/GeoJSON |
| `*.mpp`, `sql/isi_plan_date_msp.sql` | Jadwal MS Project, rahasia proyek |
| `sql/update_mh_pipa_*.sql`, `sql/persil_dari_cad.sql`, `update_mh_pipa.bat` | Impor data sekali pakai khusus proyek ini (datanya sudah ada di database) |
| `sql/arsip/`, `data/progres_pu.json` | Riwayat SQL lama dan file yang tidak dipakai web |
| `Claude outputs/`, `cadangan*/` | Folder kerja dan cadangan di laptop |

File yang tercantum di `.gitignore` tetapi terlanjur ada di GitHub otomatis **dikeluarkan dari GitHub** saat `update_dashboard.bat` berjalan. File di laptop tidak terhapus. Catatan: file itu masih tersimpan di riwayat commit lama GitHub.

---

## 3. Replikasi ke proyek lain, langkah demi langkah

Perkiraan waktu: 1-2 hari kerja untuk satu orang yang terbiasa QGIS. Kerjakan berurutan; setiap tahap punya hasil yang bisa dicek.

### Tahap 1. Siapkan aplikasi (per komputer)

| Aplikasi | Kegunaan | Catatan |
|---|---|---|
| Git for Windows | Sinkron dengan GitHub | git-scm.com |
| QGIS (3.x) | Mengedit data, dan menyediakan `ogr2ogr` untuk ekspor | Pasang di `C:\Program Files\QGIS ...` atau isi `QGIS_DIR` di `config_lokal.bat` |
| PostgreSQL + PostGIS | Database proyek | Di server kantor atau di satu laptop. Komputer lain cukup memasang *Command Line Tools* (`psql`) |
| Akun GitHub dan akun Google tim | Hosting peta dan foto | Pakai akun milik tim/perusahaan, bukan akun pribadi |

✅ **Hasil:** `git --version` dan `psql --version` jalan di Command Prompt, QGIS bisa dibuka.

### Tahap 2. Buat repo dan aktifkan GitHub Pages

1. Di GitHub buat organisasi/akun proyek, lalu repo baru (misalnya `Dashboard-NAMAPROYEK`).
2. Salin isi repo ini ke repo baru (Use this template / fork / download ZIP lalu push).
3. **Settings > Pages > Source: Deploy from a branch > `main` / root > Save.**
4. Tambahkan anggota tim lewat **Settings > Collaborators** (hak tulis).
5. Ganti judul, lokasi, dan logo di `index.html` dan `img/`.

✅ **Hasil:** alamat `https://NAMA.github.io/NAMA-REPO/` terbuka (peta masih berisi data contoh).

### Tahap 3. Siapkan database

1. Buat database (misalnya `db_namaproyek`) dan aktifkan PostGIS: `CREATE EXTENSION postgis;`
2. Bangun struktur dari `sql/skema_db_aktual.sql` (schema `sewer` dan `staging`, tanpa data). Ini struktur database yang berlaku, ditulis otomatis setiap update.
3. Sistem koordinat data: **UTM zona 49S (EPSG:32749)**. Jika proyek di zona lain, ganti `SRC_SRID` di `_koneksi.bat` dan SRID di struktur tabel.
4. Isi data awal lewat QGIS (impor dari CAD/KML/Excel ke tabel di schema `sewer`):

| Tabel | Isi | Kolom kunci |
|---|---|---|
| `manhole` | Titik manhole | `manhole_id`, `mh_type`, `zone`, elevasi, `stage_code` |
| `lateral_pipe` | Garis pipa, **digambar dari manhole hulu ke hilir** | `from_mh`, `to_mh`, `method` (`Jacking`/`Open Trench`), `pipe_type` (`Primary`/`Secondary`/`Tertiary`) |
| `collecting_pipe`, `persil_pipe` | Pipa collecting dan pipa persil | Garis; sambungan diisi otomatis oleh trigger |
| `house_inlet`, `inspection_chamber` | Titik HI/SR/HIP dan IC | `hi_code`, koordinat |
| `test_pit`, `bore_log` | Titik test pit dan soil boring | `tp_no` / `bh_no`, `mh_ref`, `status` |
| `zone_area`, `rw_boundary` | Batas zona dan RW | Poligon |

Aturan data yang dijaga database (trigger): `pipe_id` otomatis `from_mh>to_mh`; ujung pipa ikut pindah bila manhole digeser; manhole yang masih dipakai pipa tidak bisa dihapus; `stage_code` harus terdaftar di `ref_stage`; pipa open trench tidak pernah berkelas Primary.

✅ **Hasil:** semua layer tampil benar di QGIS.

### Tahap 4. Hubungkan komputer ke database dan repo

#### Langkah 1: Ambil repo ke komputer Anda

Buka Command Prompt, lalu jalankan:

```bat
cd C:\Users\NAMA_ANDA
git clone https://github.com/cwis-06/Dashboard-CWIS-06.git
```

Saat pertama kali push, jendela login GitHub akan muncul. Login satu kali, dan Windows akan mengingatnya. Jika diminta password, gunakan **Personal Access Token** (GitHub > Settings > Developer settings > Personal access tokens), bukan password akun.

Atur nama dan email Git sekali saja, karena dipakai untuk setiap commit:

```bat
git config --global user.name "Nama Anda"
git config --global user.email "email@anda.com"
```

#### Langkah 2: Sambungkan ke database

Database yang dipakai adalah PostgreSQL/PostGIS dengan database `db_cwis06`, schema `sewer`.

1. Minta pengelola database untuk alamat server (host), port, nama user, dan password.
2. **Jangan mengubah isi `update_dashboard.bat`.** Salin `config_lokal.contoh.bat` menjadi `config_lokal.bat` di folder yang sama, lalu ubah barisnya (hapus `rem ` di depan baris yang dipakai):

   ```bat
   set DB_HOST=192.168.1.10     rem alamat server bila database ada di komputer lain
   set DB_USER=editor_cwis06    rem nama user Anda
   ```

   `config_lokal.bat` dibaca lewat `_koneksi.bat` (pengaturan koneksi bersama untuk `update_dashboard.bat`, `setup_otomasi.bat`, dan `cek_database.bat`), dan **tidak ikut terunggah** ke GitHub. Jadi pengaturan tiap orang tidak saling menimpa. Bila tidak ada `config_lokal.bat`, dipakai nilai bawaan (`localhost`, `5432`, `db_cwis06`, `postgres`).
3. Di QGIS, tambahkan koneksi PostGIS: **Layer > Add Layer > Add PostGIS Layers > New**, isi host, port, database, user, dan password yang sama.

Jika database ada di komputer lain, komputer itu harus bisa diakses dari jaringan Anda (satu jaringan atau lewat VPN), dan PostgreSQL harus mengizinkan koneksi dari komputer Anda (`listen_addresses` dan `pg_hba.conf`). Hubungi pengelola database untuk ini.

#### Langkah 3: Password database

Skrip tidak menyimpan password di dalam file. Ada dua cara:

- **Otomatis (disarankan):** buat file `%APPDATA%\postgresql\pgpass.conf` berisi satu baris:
  ```
  localhost:5432:db_cwis06:postgres:PASSWORD_ANDA
  ```
  Sesuaikan host dan user. Skrip akan membacanya sendiri.
- **Manual:** jika file itu tidak ada, skrip akan menanyakan password setiap dijalankan (input tersembunyi).

✅ **Hasil:** `cek_database.bat` berjalan tanpa error dan menulis `diagnosa_hasil.txt`.

### Tahap 5. Pasang otomasi database (sekali per database)

Jalankan **`setup_otomasi.bat`** satu kali (oleh pengelola database). Skrip memasang dalam satu transaksi:

- `otomasi_qgis_monitor.sql`: view `v_manhole` / `v_lateral_pipe`, pemeriksaan kualitas data `qa_report()`, riwayat progres `progress_snapshot`;
- `sql/test_pit.sql`, `sql/bore_log.sql`: tabel test pit dan bore log;
- `sql/sinkron_test_pit.sql`: fungsi sinkron test pit dari Google Sheet.

Versi SQL lama (`sql/arsip/`) hanya disimpan di laptop pengelola sebagai riwayat dan **tidak dijalankan**.

✅ **Hasil:** `SELECT * FROM sewer.qa_report() WHERE n > 0;` di QGIS DB Manager berjalan.

### Tahap 6. Lihat hasil di laptop, lalu terbitkan

1. Jalankan **`lihat_lokal.bat`**: peta terbuka di `http://localhost:8000` dari folder laptop. Belum ada yang terkirim ke internet.
2. Kalau sudah benar, jalankan **`update_dashboard.bat`**: periksa data, ekspor GeoJSON, lalu push ke GitHub.
3. Tunggu 1-2 menit, buka alamat GitHub Pages, tekan **Ctrl+F5**.

✅ **Hasil:** data proyek baru tampil di web.

### Tahap 7 (opsional). Peta dasar ortofoto

Ubah TIFF foto udara menjadi tile `tiles/ortho/{z}/{x}/{y}.jpg` lewat QGIS (detail: [7.3](#73-ortofoto-peta-dasar-dari-tiff)).

### Tahap 8 (opsional). Foto kegiatan lapangan

Pasang `foto/Code.gs` di Google Apps Script, lalu isi `FOTO_URL` di `js/app.js` (detail: [7.6](#76-foto-dokumentasi-lapangan)). Setelah ini petugas bisa mengunggah foto dari HP tanpa menyentuh repo.

### Tahap 9 (opsional). Test pit dari Google Sheet

Isi `TP_SHEET_ID` dan `TP_SHEET_GID` di `config_lokal.bat`. Setiap `update_dashboard.bat` berjalan, status test pit diambil dari Sheet. Panduan: [`panduan/01_sinkron_test_pit.md`](panduan/01_sinkron_test_pit.md).

---

## 4. Alur kerja harian

| Siapa | Kapan | Langkah |
|---|---|---|
| Petugas lapangan | Setiap kegiatan | Buka peta di HP > tombol **Foto** > isi ID manhole/pipa dan keterangan > **Unggah**. Langsung tampil, tidak perlu skrip. |
| Admin test pit | Saat ada test pit baru | Isi tab TEST PIT di Google Sheet. Terbawa saat update berikutnya. |
| Engineer / admin data | Saat ada perubahan data | 1. Edit di QGIS, klik **Save Edits**.<br>2. (Disarankan) `lihat_lokal.bat` untuk mengecek.<br>3. `update_dashboard.bat`.<br>4. Buka web, Ctrl+F5. |
| Pengelola database | Saat struktur/otomasi berubah | `setup_otomasi.bat` |

Yang dilakukan `update_dashboard.bat` secara berurutan:

1. sinkron dengan GitHub (`git pull`);
2. ambil test pit dari Google Sheet (dilewati bila `TP_SHEET_ID` kosong);
3. hitung ulang kolom otomatis (`refresh_all`);
4. **periksa kualitas data** (`qa_report`): temuan ERROR menghentikan unggahan;
5. simpan riwayat progres hari ini dan struktur database ke `sql/skema_db_aktual.sql`;
6. ekspor semua layer ke `data/`;
7. commit lalu push (dicoba ulang sampai 3 kali bila bentrok dengan komputer lain).

Aturan agar tidak bentrok:

- Semua orang mengedit **database yang sama**. Kalau tiap orang punya salinan sendiri, data di GitHub saling menimpa.
- Jangan menjalankan `update_dashboard.bat` bersamaan dengan orang lain.
- Bila skrip berhenti dengan tulisan konflik, jangan lanjutkan; hubungi pengelola repo.

---

## 5. Daftar skrip

| Skrip | Fungsi | Mengubah database? | Kirim ke GitHub? |
|---|---|---|---|
| `lihat_lokal.bat` | Membuka peta dari folder laptop di `http://localhost:8000` | Tidak | Tidak |
| `update_dashboard.bat` | Periksa data, ekspor, dan terbitkan ke web | Hanya kolom otomatis dan riwayat | **Ya** |
| `setup_otomasi.bat` | Memasang view, pemeriksaan data, test pit, bore log | Ya (struktur) | Tidak |
| `cek_database.bat` | Membaca struktur database ke `diagnosa_hasil.txt` | Tidak | Tidak |
| `buat_pipa_persil.bat` | Membuat pipa persil: dari CAD bila ada (`sql/persil_dari_cad.sql`), sisanya tegak lurus ke pipa open trench terdekat (maks. 15 m) | Ya (`persil_pipe`) | Tidak |
| `_koneksi.bat` | Pengaturan koneksi bersama, dipanggil skrip lain | - | - |
| `config_lokal.contoh.bat` | Contoh pengaturan per komputer; salin menjadi `config_lokal.bat` | - | - |

Semua skrip yang mengubah database berjalan dalam **satu transaksi**: bila ada yang gagal, tidak ada yang berubah.

---

## 6. Menggunakan dashboard

Buka alamat dashboard di browser (komputer atau HP). Tidak perlu login atau instalasi.

### Fitur utama

| Fitur | Cara pakai |
|---|---|
| Cari | Ketik ID manhole atau pipa (misalnya `MHJ_06_0752`), nama jalan, atau material di kotak pencarian. Tekan `/` untuk langsung ke kotak cari. |
| Tampilan peta | Tombol **Metode** mewarnai pipa berdasarkan metode (Jacking atau Open Trench). Tombol **Progres** mewarnai berdasarkan persen progres. |
| Layer peta | Nyalakan atau matikan pipa lateral, manhole, pipa collecting, pipa persil, inspection chamber, house inlet, zona, dan batas RW. |
| Peta dasar | Pilih OpenStreetMap, citra satelit Esri, **Ortofoto CWIS-06**, atau tanpa peta dasar. |
| Filter | Saring berdasarkan zona, kelas pipa (Primary, Secondary, Tertiary), dan status (belum mulai, berjalan, selesai). Tombol **Reset** mengembalikan semuanya. |
| Progres per zona | Klik satu zona untuk memfilter dan memperbesar peta ke zona itu. |
| Popup | Klik pipa atau manhole untuk melihat lokasi, elevasi, kedalaman, dan status progres. |
| Ukur jarak dan luas | Klik tombol penggaris di kanan atas peta, pilih **Jarak** atau **Luas**, lalu klik titik demi titik. Hasil tampil di panel. **Urungkan**, **Hapus**, atau **Tutup** (Esc) untuk mengatur ukuran. |
| Kegiatan lapangan | Tanda bulat kecil di dekat manhole atau pipa berarti ada kegiatan di sana (angka = jumlah foto, kuning berdenyut = kegiatan pada tanggal yang dipilih). Klik pipa atau manhole itu untuk melihat dokumentasi fotonya di bagian bawah popup. Bar tanggal di atas peta membatasi tampilan pada **7 hari ke belakang** dari tanggal yang dipilih. Tombol **Terbaru** menampilkan daftar kegiatan. Petugas mengunggah lewat tombol **Foto** (lihat bagian 7.6). |
| Panduan | Tombol **Panduan** di header membuka tutorial langkah demi langkah. Tutorial juga muncul otomatis saat pertama kali dashboard dibuka. |
| GPS | Tombol lokasi di kanan atas peta menampilkan posisi Anda (butuh izin lokasi dari browser). |
| Tema | Tombol **Tema** mengganti mode terang atau gelap. |

### Tips

- **House inlet** (SR, HI, HIP) awalnya tidak ditampilkan. Centang di panel **Layer peta**, lalu perbesar peta sampai zoom 18 supaya titiknya muncul.
- Pipa yang lebih tebal menandakan kelas pipa yang lebih besar.
- Lingkaran putus-putus pada manhole menandakan manhole dari paket sebelah (referensi).
- Di HP, panel kontrol ada di bagian bawah. Tarik gagangnya ke atas untuk membuka panel, dan pakai tombol **Legenda** untuk melihat keterangan warna.
- Jika data tampak lama setelah ada pembaruan, muat ulang dengan **Ctrl+F5** (di HP: tutup tab lalu buka lagi).

### Catatan privasi

Halaman GitHub Pages bersifat publik, termasuk titik House Inlet. Pertimbangkan hal ini sebelum membagikan alamatnya.

---

## 7. Referensi teknis

### 7.1 Pemeriksaan kualitas data

Setiap kali dijalankan, `update_dashboard.bat` menampilkan daftar temuan dari `sewer.qa_report()`:

| Level | Contoh pemeriksaan | Akibat |
|---|---|---|
| ERROR | Manhole hulu/hilir pipa tidak ada, `stage_code` tidak terdaftar di `ref_stage`, objek tanpa geometri | Unggahan **dihentikan**. Perbaiki di QGIS, Save Edits, lalu jalankan lagi. |
| PERINGATAN | Tanggal aktual di masa depan, sudah ada tahap tetapi `actual_date` kosong, pipa collecting belum tersambung, ID IC sementara (`TMP`) | Unggahan tetap jalan. |
| INFO | Pipa atau manhole tanpa `plan_date` | Unggahan tetap jalan. Isi `plan_date` agar kurva S rencana bisa dibuat. |

Daftar lengkapnya bisa dilihat kapan saja di DB Manager QGIS: `SELECT * FROM sewer.qa_report() WHERE n > 0;`

Dalam keadaan darurat, ERROR bisa diturunkan menjadi peringatan dengan `set QA_WAJIB=0` di `config_lokal.bat`. Kembalikan setelah datanya diperbaiki.


### 7.1a Riwayat progres

Tabel `sewer.progress_snapshot` menyimpan satu baris per zona per hari (zona `SEMUA` = total paket): jumlah dan panjang pipa, panjang terpasang setara, persen progres pipa, serta jumlah dan rata-rata progres manhole. Bila skrip dijalankan beberapa kali di hari yang sama, baris hari itu ditimpa. Riwayat diekspor ke `data/progress_history.csv` dan bisa dibuka di Excel. Isinya akan dipakai untuk grafik tren dan kurva S di dashboard.

Label **Updated** di dashboard diambil dari `data/meta.json`, yang ditulis skrip hanya bila data berubah, berisi waktu ekspor dan nama operator (`git config user.name`).

### 7.2 Mengubah progres lewat tabel manhole

Progres manhole bisa diubah langsung di layer `manhole` di QGIS, tanpa upload staging.

| Kolom di `manhole` | Fungsi |
|---|---|
| `stage_code` | Tahap pekerjaan. Hanya kode sah yang diterima (lihat tabel di bawah). |
| `progress_pct` | Persen progres 0-100. |
| `plan_date`, `actual_date` | Tanggal rencana dan tanggal aktual. |

Kode tahap yang sah untuk manhole dan pipa:

| `stage_code` | Label |
|---|---|
| `belum_mulai` | Belum Mulai |
| `galian_shaft` | Galian Shaft |
| `jacking` | Jacking |
| `pemasangan_manhole` | Pemasangan Manhole |
| `pekerjaan_selesai` | Pekerjaan Selesai |

Aturan progres yang tampil di dashboard:

- Jika `progress_pct` diisi (bukan 0 dan bukan kosong), angka itulah yang tampil.
- Jika `progress_pct` kosong atau 0, progres mengikuti bobot standar tahap (`cum_weight` di tabel `ref_stage`).
- Mengganti `stage_code` tidak otomatis mengubah `progress_pct` yang sudah diisi manual. Kosongkan atau perbarui angkanya juga.
- Mengisi `stage_code` dengan kode yang tidak terdaftar akan ditolak saat Save Edits, dengan pesan "Tahap ... tidak sah".

Agar mudah dipakai di QGIS, atur form layer `manhole` (Properties > Attributes Form): `stage_code` dengan widget **Value Relation** ke layer `ref_stage` (Key `stage_code`, Value `stage_label`, filter `"asset_type" = 'manhole' AND "method" = 'ALL'`), `progress_pct` dengan widget **Range** 0-100, dan tanggal dengan widget **Date/Time**.

Catatan untuk pipa: `pipe_id` terisi otomatis dengan pola `from_mh>to_mh` saat data baru dibuat. Saat mengubah `pipe_id` secara manual, pastikan tetap cocok dengan pasangan manholenya.

### 7.3 Ortofoto (peta dasar dari TIFF)

TIFF tidak bisa ditampilkan langsung oleh browser, dan GitHub menolak file di atas 100 MB. Jadi TIFF diubah dulu menjadi tile gambar kecil.

1. Di QGIS: **Processing Toolbox > Raster tools > Generate XYZ tiles (Directory)**.
2. Isi: extent dari layer TIFF, zoom minimum 12 dan maksimum 20, format **JPG**, dan folder keluaran `tiles\ortho` di dalam folder repo.
3. Struktur hasilnya harus `tiles/ortho/{z}/{x}/{y}.jpg`. Dashboard meminta tepat format dan jalur ini.
4. Push tile secara manual, jangan lewat `update_dashboard.bat`, karena jumlahnya ribuan file:
   ```bat
   cd C:\Users\NAMA_ANDA\Dashboard-CWIS-06
   git add tiles/ortho/12 tiles/ortho/13 tiles/ortho/14 tiles/ortho/15
   git commit -m "Tile ortho zoom 12-15"
   git push
   ```
   Ulangi untuk zoom 16-17 dan 18-20.
5. Di dashboard, pilih **Peta dasar > Ortofoto CWIS-06**. Ortofoto tampil sendiri (tanpa OpenStreetMap), jadi area di luar cakupan TIFF kosong dan tile baru muncul mulai zoom 12.

File `.tif` dan `.tiff` diabaikan oleh git (lihat `.gitignore`) supaya TIFF asli tidak ikut terunggah. Jika ukuran folder tile melebihi sekitar 500 MB, kurangi zoom maksimum.

### 7.4 Pemecahan masalah


| Gejala | Penyebab dan solusi |
|---|---|
| Dashboard tidak berubah setelah update | Pastikan sudah **Save Edits** di QGIS, lalu cek pesan "Tidak ada perubahan data baru". Muat ulang dengan Ctrl+F5 dan tunggu 1-2 menit. |
| Peta kosong, panel menunjukkan "-" dan 0% | Ada error JavaScript atau file data tidak termuat. Buka F12 > Console dan lihat pesan merahnya. Pastikan `data/v_lateral_pipe.geojson` dan `data/v_manhole.geojson` ada. |
| Layer baru tidak muncul | Layer opsional hanya muncul bila file GeoJSON-nya ada di `data/`. Cek pesan "Dilewati" saat skrip berjalan. |
| `Folder ini bukan repo Git` | `update_dashboard.bat` harus berada di folder hasil `git clone`, satu folder dengan `index.html`. |
| `QGIS tidak ditemukan` | QGIS dicari di `C:\Program Files\QGIS ...`. Jika di lokasi lain, isi `QGIS_DIR` di `config_lokal.bat`. |
| `psql tidak ditemukan` | Skrip berhenti, karena psql dibutuhkan untuk penghitungan ulang dan pemeriksaan data. Pasang PostgreSQL Command Line Tools, atau isi `PSQL` di `config_lokal.bat`. |
| Langkah [3/7] berhenti | Otomasi database belum terpasang atau versinya lama. Jalankan `setup_otomasi.bat`. |
| `Ada ... jenis temuan ERROR` | Baca daftar temuan di atasnya (kolom terakhir berisi contoh ID), perbaiki di QGIS, Save Edits, lalu jalankan lagi. |
| `sedang berjalan di jendela lain` | Ada jendela update lain yang masih terbuka. Bila tidak ada, hapus file kunci yang disebutkan; kunci yang lebih dari 30 menit dihapus otomatis. |
| `Push ditolak 3 kali` atau `fetch first` | Ada commit baru dari orang lain. Jalankan `git pull --rebase --autostash`, lalu `git push`. |
| `file exceeds GitHub's file size limit of 100 MB` | Ada file besar (biasanya TIFF) ikut ter-commit. Pastikan `.gitignore` berisi `*.tif` dan `*.tiff`, lalu batalkan commit dengan `git reset --soft HEAD~1`. |
| `Authentication failed` atau `403` | Login GitHub kedaluwarsa atau tidak punya hak tulis. Login ulang, atau gunakan Personal Access Token. |
| Ortofoto tidak muncul (404 di tab Network) | Format dan jalur tile harus `tiles/ortho/{z}/{x}/{y}.jpg`. Cek ekstensi (`.jpg`, bukan `.png`) dan zoom 12-20 di folder `tiles/ortho`. |
| Save Edits di QGIS ditolak: "Tahap ... tidak sah" | `stage_code` tidak ada di tabel `ref_stage`. Pilih dari dropdown atau gunakan salah satu kode di tabel 7.2. |

### 7.5 Pengaturan yang bisa disesuaikan

| Pengaturan | Lokasi |
|---|---|
| Alamat Apps Script untuk foto | `FOTO_URL` di awal `js/app.js` |
| Zoom mulai tampil house inlet | `HI_MINZ` di awal `js/app.js` (default 18) |
| Daftar manhole paket sebelah | Daftar `REF` di `js/app.js`, atau kolom `is_reference` di database |
| Koneksi database, lokasi QGIS/psql, `QA_WAJIB` | `config_lokal.bat` (salin dari `config_lokal.contoh.bat`) |
| SRID sumber | `SRC_SRID` di `_koneksi.bat` (UTM 49S; ubah hanya untuk proyek di zona UTM lain) |
| Warna, huruf, tata letak | `css/style.css` |
| Jalur dan zoom tile ortofoto | Baris `ortho` di `js/app.js` |

### 7.6 Foto dokumentasi lapangan

Petugas lapangan bisa mengunggah foto langsung dari HP. Foto disimpan di Google Drive, lokasinya dicatat di Google Sheet, dan dashboard menampilkannya sebagai ikon kamera di peta. Tidak perlu menyentuh repo setiap ada foto baru.

```
HP petugas (dashboard, tombol "Foto")
   -> Google Apps Script (foto/Code.gs)
        -> menyimpan foto ke folder Google Drive
        -> mencatat lokasi dan keterangan di Google Sheet
   <- dashboard membaca daftar foto dari Apps Script dan menampilkannya di peta
```

#### Pemasangan (sekali, oleh pengelola)

1. **Buat folder Google Drive** untuk foto, misalnya `Foto Dokumentasi CWIS-06`. Klik kanan foldernya > **Bagikan** > Akses umum > **Siapa saja yang memiliki link**, peran **Pelihat**. Lalu salin **ID folder**, yaitu bagian akhir alamat setelah `/folders/`.
2. **Buat Google Sheet baru**, misalnya `Data Foto CWIS-06`. Buka **Extensions > Apps Script** dari dalam Sheet itu. Jika Anda terlanjur membuat proyek Apps Script dari tempat lain (script.google.com atau Drive), isi `SHEET_ID` pada langkah 4.
3. Hapus isi editor, lalu tempel seluruh isi `foto/Code.gs` dari repo ini. Di repo, `FOLDER_ID`, `SHEET_ID`, dan `KODE_AKSES` sengaja dikosongkan; isi hanya di editor Apps Script.
4. Di bagian atas script, isi pengaturan berikut:
   - `FOLDER_ID`: ID folder dari langkah 1.
   - `SHEET_ID`: ID Google Sheet (bagian alamat di antara `/d/` dan `/edit`). Kosongkan hanya jika script dibuat lewat menu Extensions di dalam Sheet.
   - `KODE_AKSES`: kode rahasia yang diketik petugas. Pilih kode yang tidak mudah ditebak. Untuk beberapa tim, pakai daftar kode (lihat "Kode akses per tim" di bawah).
5. Pilih fungsi `setup` di menu atas editor, klik **Run**, lalu setujui izin akses yang diminta (Drive dan Sheets). Sheet bernama `Dokumentasi Lapangan` akan terisi judul kolom.
6. Klik **Deploy > New deployment**, pilih jenis **Web app**, lalu isi:
   - Execute as: **Me**
   - Who has access: **Anyone**
7. Klik **Deploy** dan salin **Web app URL** (berakhiran `/exec`).
8. Di `js/app.js`, isi baris di bagian atas file:
   ```js
   const FOTO_URL='https://script.google.com/macros/s/XXXX/exec';
   ```
9. Kirim perubahan ke GitHub (`git add -A`, `git commit`, `git push`), lalu muat ulang dashboard dengan Ctrl+F5. Tombol **Foto** dan layer **Foto dokumentasi** akan muncul.

Jika `FOTO_URL` dikosongkan, fitur foto tidak tampil sama sekali.

#### Cara petugas memakai

1. Buka dashboard di HP, atau langsung lewat tautan `https://cwis-06.github.io/Dashboard-CWIS-06/#unggah` (tautan ini bisa disimpan sebagai bookmark atau dijadikan QR code).
2. Ketuk tombol **Foto** di kanan atas peta. Izinkan akses lokasi dan kamera bila diminta.
3. Isi **nama petugas** dan **kode akses**. Keduanya diingat di HP itu untuk lain kali.
4. Isi **ID manhole atau pipa** (opsional, ada saran otomatis), **tanggal kegiatan** (otomatis hari ini, boleh sampai 60 hari ke belakang), dan **keterangan kegiatan**, misalnya "Pekerjaan grouting".
5. Ketuk **Ambil foto** (atau **Pilih dari galeri**), lalu tunggu status lokasi menunjukkan GPS didapat.
6. Ketuk **Unggah**. Peta otomatis memperbesar ke lokasi foto yang baru.

Soal lokasi:

- **Ambil foto langsung di lokasi** dan pilih "Lokasi saya sekarang (GPS)". Ini cara paling akurat.
- Untuk **foto dari galeri**, GPS yang terbaca adalah posisi petugas saat mengunggah, bukan posisi saat memotret. Isi ID manhole atau pipa, lalu pilih "Titik manhole/pipa di atas" supaya foto ditempatkan di titik itu.
- Foto otomatis diperkecil di HP sebelum dikirim (sisi terpanjang 1600 px), jadi hemat kuota dan cepat.

#### Struktur folder rekap di Drive

Setiap foto otomatis disimpan di folder `Rekap Foto` (di dalam folder induk Anda) dengan susunan bulan, pekan, dan hari. Folder dibuat sendiri bila belum ada:

```
Rekap Foto/
  2026-11 November/
    Pekan 2026-11-14 s.d. 2026-11-20/        (pekan berjalan Sabtu sampai Jumat)
      2026-11-17 Selasa/
        20261117_145700_MHJ_06_0753_Fiqri.jpg
```

- Folder ditentukan oleh **tanggal kegiatan** yang dipilih petugas, bukan jam unggah.
- Pekan yang melintasi dua bulan (misalnya Sabtu 28 Nov sampai Jumat 4 Des) muncul di kedua folder bulan sesuai tanggal fotonya.
- Zona waktu memakai WIB (`ZONA_WAKTU` di `Code.gs`).
- Foto lama yang diunggah sebelum fitur ini bisa dirapikan dengan menjalankan fungsi `susunUlang` sekali dari editor Apps Script.

Di Google Sheet, tiap baris foto juga mencatat kolom `tanggal`, `pekan`, `bulan`, dan `link_foto`. Tab **Rekap** (dibuat oleh `setup`) menghitung otomatis jumlah foto per hari, per pekan, dan per bulan.

#### Tampilan kegiatan di dashboard

- **Bar tanggal** di atas peta: pilih tanggal akhir lewat kalender, tanda panah, atau tombol **Hari ini**. Peta hanya menampilkan kegiatan **7 hari ke belakang** dari tanggal itu.
- **Tanda kegiatan**: bulat kecil yang bergeser sedikit dari titik manhole atau pipa. Angka menunjukkan jumlah foto. Warna kuning berdenyut berarti ada kegiatan pada tanggal yang dipilih, dan tanda polos berarti kegiatan di hari-hari sebelumnya dalam rentang itu.
- **Popup pipa atau manhole**: bagian **Dokumentasi kegiatan** di bagian bawah memuat keterangan, waktu, petugas, dan gambar kecil. Ketuk satu baris untuk membuka foto ukuran besar dengan keterangan lengkap, dan gunakan tombol Sebelumnya dan Berikutnya untuk berpindah foto.
- **Pengaitan foto**: foto dikaitkan ke manhole atau pipa lewat ID yang diisi petugas. Bila ID kosong atau salah, dipakai manhole terdekat dalam radius 25 m. Foto yang jauh dari manhole manapun tampil sebagai tanda di titik GPS-nya.
- Layer **Tanda kegiatan lapangan** di panel Layer peta bisa dimatikan.

#### Kegiatan terbaru

Tombol **Terbaru** di kanan atas peta membuka daftar kegiatan pada rentang 7 hari yang sedang dipilih, dikelompokkan per hari. Setiap baris menampilkan **keterangan kegiatan** lebih dulu, lalu ID, jam, dan petugas, dengan gambar kecil di sisi kanan. Mengetuk teksnya memperbesar peta ke lokasi kegiatan dan membuka popupnya. Mengetuk gambar kecilnya membuka foto ukuran besar. Jendela ini juga muncul otomatis sekali per sesi saat dashboard dibuka (kecuali saat panduan pertama kali tampil). Untuk mematikannya, ubah `FOTO_AUTO` di awal `js/app.js` menjadi `false`.

#### Kode akses per tim

`KODE_AKSES` bisa berupa daftar, sehingga tiap tim punya kode sendiri:

```js
const KODE_AKSES = { 'kode-tim-a': 'Tim Genuk', 'kode-tim-b': 'Kontraktor', 'kode-tim-c': 'Konsultan' };
```

Nama tim dicatat di kolom `tim` pada Sheet dan tampil di daftar foto terbaru. Jika ada lebih dari satu tim, muncul pilihan untuk menampilkan foto dari tim tertentu saja. Kode yang diketik petugas tidak pernah disimpan atau ditampilkan, hanya nama timnya. Cabut akses suatu tim dengan menghapus kodenya dari daftar, lalu deploy versi baru.

#### Di mana keterangan tersimpan

Keterangan yang diisi petugas tersimpan di dua tempat: kolom `keterangan` pada Google Sheet (bersama petugas, ID, koordinat, tanggal, dan waktu), dan deskripsi file di Google Drive (klik kanan file > Detail). Keterangan juga tampil di popup pipa atau manhole, di penampil foto, dan di daftar kegiatan terbaru.

#### Mengelola foto

- **Menyembunyikan foto** dari peta: di Google Sheet `Foto`, ubah kolom `tampil` dari TRUE menjadi FALSE. File di Drive tetap ada. Perubahan tampil dalam sekitar 1 menit.
- **Mengubah kode akses**: ubah `KODE_AKSES` di Apps Script, lalu **Deploy > Manage deployments > Edit (ikon pensil) > Version: New version > Deploy**. Alamat web app tetap sama.
- **Setiap perubahan isi script** perlu langkah "New version" di atas supaya berlaku, dan jalankan `setup` sekali lagi setelah menempel `Code.gs` baru (menambah kolom `tanggal`, `pekan`, `bulan`, `link_foto` dan tab Rekap).
- Foto dan Sheet ada di akun Google pembuat script, jadi gunakan akun milik tim yang akan terus dipakai, bukan akun pribadi yang bisa berhenti dipakai.

#### Hal yang perlu diperhatikan

- **Foto bersifat publik.** Agar bisa tampil di dashboard, file di Drive dibagikan sebagai "siapa saja yang memiliki tautan", dan dashboard sendiri publik. Hindari memotret wajah orang atau plat nomor. Nama petugas dan keterangan juga ikut tampil di popup.
- **Kode akses melindungi unggahan**, bukan tampilan. Orang yang tidak punya kode tidak bisa menambah foto, tetapi siapa pun yang membuka dashboard bisa melihat foto yang sudah ada.
- Kode akses tidak disimpan di repo, tetapi tersimpan di `Code.gs` pada akun Apps Script Anda. Jangan menempelkannya ke `app.js`.
- Jika akun Google Anda berada di Google Workspace organisasi, administrator mungkin membatasi pembagian file atau akses "Anyone". Bila foto tidak tampil di dashboard, periksa pengaturan itu.
- Penyimpanan Drive dihitung dari akun pembuat. Satu foto setelah diperkecil biasanya 300-600 KB.
- Pengunggahan butuh **https** dan sinyal. Bila gagal di tengah jalan, foto yang sudah terkirim tidak diulang, dan sisanya tetap ada di formulir untuk dicoba lagi.

#### Pemecahan masalah foto

| Gejala | Penyebab dan solusi |
|---|---|
| Tombol Foto tidak muncul | `FOTO_URL` di `app.js` masih kosong, atau perubahan belum ter-push. |
| `Cannot read properties of null (reading 'getSheetByName')` saat menjalankan `setup` | Script tidak terhubung ke Google Sheet. Isi `SHEET_ID` lalu jalankan `setup` lagi. |
| "Kode akses salah" | Kode di formulir berbeda dengan `KODE_AKSES` di Apps Script. Periksa spasi di awal atau akhir. |
| "Gagal mengunggah" tanpa pesan jelas | Sinyal lemah, atau deployment Web app bukan "Anyone". Cek pengaturan deploy dan coba buka alamat `/exec` di browser. Hasilnya harus berupa teks JSON (misalnya `[]`). |
| Foto terunggah tapi ikon tidak muncul | Tunggu 1 menit lalu muat ulang. Cek kolom `tampil` di Sheet dan pastikan layer "Foto dokumentasi" tercentang. |
| `Access denied: DriveApp` saat mengunggah | Google menolak pembagian file otomatis. Versi script terbaru tetap berhasil menyimpan. Bagikan **folder** Drive sebagai "Siapa saja yang memiliki link - Pelihat" supaya semua foto di dalamnya terbaca dashboard. |
| Ikon muncul tapi gambar kosong di popup | File di Drive belum dibagikan sebagai "siapa saja dengan tautan" (sering karena pembatasan Workspace). |
| GPS tidak tersedia | Aktifkan GPS dan izin lokasi untuk browser, atau pakai titik manhole atau pipa. |

### 7.7 Struktur folder

```
Dashboard-CWIS-06/
  index.html                 kerangka halaman
  css/style.css              tampilan (warna, huruf, mode gelap)
  js/app.js                  logika peta, filter, popup, panah arah aliran
  data/*.geojson             hasil ekspor database (jangan diedit tangan)
  data/meta.json             waktu ekspor terakhir dan operator
  data/progress_history.csv  riwayat progres harian per zona
  img/                       logo dan favicon
  tiles/ortho/               tile ortofoto (z/x/y.jpg)
  foto/Code.gs, Antrian.gs   backend foto (disalin ke Google Apps Script)
  sinkron/                   pengambil tab TEST PIT dari Google Sheet
  panduan/                   panduan per fitur untuk replikasi
  otomasi_qgis_monitor.sql   view pipa, pemeriksaan data, riwayat progres
  sql/skema_db_aktual.sql    struktur database yang berlaku (ditulis skrip)
  sql/test_pit.sql           tabel dan titik test pit
  sql/bore_log.sql           tabel dan titik bore log
  sql/sinkron_test_pit.sql   fungsi sinkron test pit
  sql/buat_pipa_persil.sql   fungsi pipa persil otomatis (tegak lurus ke open trench)
  sql/diagnosa.sql           query baca-saja untuk cek_database.bat
  *.bat                      skrip pengelolaan (lihat bagian 5)
  .gitignore                 daftar file yang tidak ikut ke GitHub
```

### 7.8 Data yang dibaca peta

Wajib ada: `v_lateral_pipe.geojson` dan `v_manhole.geojson`.
Opsional (layer muncul otomatis bila filenya ada): `house_inlet`, `inspection_chamber`, `collecting_pipe`, `persil_pipe`, `zona`, `batas_rw`, `test_pit`, `bore_log`. Semua `.geojson` dalam EPSG:4326.

### 7.9 Catatan privasi dan keamanan

- Halaman GitHub Pages bersifat **publik**, termasuk titik house inlet dan foto. Pertimbangkan sebelum membagikan alamatnya.
- Jangan menaruh password, ID Sheet/Drive, atau kode akses di file yang ikut ke GitHub. Tempatnya di `config_lokal.bat`, `pgpass.conf`, atau editor Apps Script.
- Jadwal MS Project dan data turunannya tidak diunggah.

### 7.10 Catatan pembuatan

Skrip dan kode program dalam repo ini disusun dengan bantuan kecerdasan artifisial (AI), lalu diuji dan disesuaikan oleh tim proyek.
