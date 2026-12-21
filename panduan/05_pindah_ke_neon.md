# Memindahkan database ke Neon (PostgreSQL cloud gratis)

Tujuan: database `db_cwis06` yang sekarang ada di laptop dipindah ke Neon, supaya QGIS bisa mengedit dari mana saja dan file `.bat` tetap bisa mengekspor data dashboard.

Catatan penting:
- Pindah ke Neon **tidak** membuat web langsung berubah saat Save Edits. Web masih berupa file GeoJSON di GitHub Pages, jadi ekspor dan push tetap diperlukan (manual, atau otomatis dengan pemantau).
- Password Neon **jangan** ditulis di file yang ikut ke GitHub. Simpan hanya di `config_lokal.bat` dan `pgpass.conf` (keduanya tidak ikut ke GitHub).
- Database lokal jangan dihapus dulu. Simpan sebagai cadangan, tapi setelah pindah **edit di Neon saja**, supaya datanya tidak bercabang.

## 1. Buat proyek di Neon

1. Buka https://neon.com, daftar atau masuk (bisa dengan akun Google).
2. Klik **New Project**:
   - Project name: `cwis06`
   - Postgres version: samakan dengan PostgreSQL di laptop (lihat nama folder di `C:\Program Files\PostgreSQL\`, misalnya `16`)
   - Region: **AWS Asia Pacific (Singapore)**, paling dekat dengan Indonesia
3. Setelah jadi, klik **Connect**. Matikan pilihan **Connection pooling** (alamat tanpa `-pooler`). Catat:
   - Host: `ep-xxxx-xxxx.ap-southeast-1.aws.neon.tech`
   - Database: `neondb`
   - Role (user): `neondb_owner`
   - Password: tampil di jendela yang sama

## 2. Aktifkan PostGIS di Neon

Di Neon, buka **SQL Editor**, jalankan:

```sql
CREATE EXTENSION IF NOT EXISTS postgis;
```

## 3. Ekspor database dari laptop

Buka **Command Prompt** (cmd), lalu jalankan (ganti `16` dengan versi PostgreSQL di laptop):

```bat
cd /d "%USERPROFILE%\Downloads\CWIS06_RAHASIA"
"C:\Program Files\PostgreSQL\16\bin\pg_dump.exe" -h localhost -U postgres -d db_cwis06 -n sewer -n staging -Fc --no-owner --no-acl -f cwis06.dump
```

Masukkan password PostgreSQL lokal. Hasilnya file `cwis06.dump` di folder `CWIS06_RAHASIA` (bukan folder Dashboard, karena berisi seluruh data).

## 4. Masukkan ke Neon

Masih di cmd yang sama (ganti host dengan host Neon Anda):

```bat
set PGSSLMODE=require
"C:\Program Files\PostgreSQL\16\bin\pg_restore.exe" -h ep-xxxx-xxxx.ap-southeast-1.aws.neon.tech -U neondb_owner -d neondb --no-owner --no-acl cwis06.dump
```

Masukkan password Neon. Peringatan kecil tentang `schema "public" already exists` boleh diabaikan.

Periksa di Neon **SQL Editor**:

```sql
SELECT (SELECT count(*) FROM sewer.lateral_pipe) AS pipa,
       (SELECT count(*) FROM sewer.manhole)      AS manhole;
```

Angkanya harus sama dengan database lokal (saat panduan ini dibuat: 447 pipa, 450 manhole).

## 5. Sambungkan QGIS ke Neon

1. Panel **Browser**, klik kanan **PostgreSQL** > **New Connection**:
   - Name: `Neon CWIS06`
   - Host: host Neon, Port: `5432`, Database: `neondb`
   - SSL mode: **require**
   - Authentication > Basic: user `neondb_owner` dan password Neon (centang Store bila ini laptop pribadi)
2. Klik **Test Connection**, lalu OK.
3. Simpan proyek QGIS sebagai salinan baru dulu (Project > Save As), lalu untuk setiap layer database: klik kanan layer > **Change Data Source** > pilih tabel yang sama di koneksi `Neon CWIS06`. Gaya, label, dan form isian tetap terbawa.

## 6. Arahkan file .bat ke Neon

Buka `config_lokal.bat` di folder Dashboard (buat dari `config_lokal.contoh.bat` bila belum ada), tambahkan:

```bat
set "DB_HOST=ep-xxxx-xxxx.ap-southeast-1.aws.neon.tech"
set "DB_PORT=5432"
set "DB_NAME=neondb"
set "DB_USER=neondb_owner"
set "PGSSLMODE=require"
```

Kalau file `%APPDATA%\postgresql\pgpass.conf` ada, tambahkan satu baris supaya password tidak ditanya terus:

```
ep-xxxx-xxxx.ap-southeast-1.aws.neon.tech:5432:neondb:neondb_owner:PASSWORD_NEON
```

Kalau file itu tidak ada, `.bat` akan menanyakan password setiap kali dijalankan (tidak disimpan).

Uji dengan menjalankan `cek_database.bat`, lalu `update_dashboard.bat` seperti biasa.

## Batas versi gratis Neon

- Penyimpanan 1 GB per proyek. Data CWIS-06 jauh di bawah itu.
- Komputasi 100 CU-jam per bulan per proyek, cukup untuk pemakaian harian satu tim kecil.
- Database tidur sendiri setelah 5 menit tidak dipakai; akses pertama setelah tidur sedikit lebih lambat (kurang dari satu detik).
- Bila penyimpanan penuh, perubahan data ditolak sampai ada ruang kosong. Tidak ada tagihan otomatis.
- Riwayat pemulihan di versi gratis pendek, jadi tetap simpan cadangan rutin dengan langkah 3 (pg_dump) ke folder rahasia, misalnya seminggu sekali.
