@echo off
setlocal
title Tahap pekerjaan pipa per metode (CWIS-06)
rem Memasang pilihan tahap pipa lateral per metode (Jacking / Open Trench) di PostgreSQL.
rem Aman dijalankan ulang. Tidak mengunggah apa pun ke GitHub.
cd /d "%~dp0"
call _koneksi.bat || goto :akhir
"%PSQL%" -w -q -X -v ON_ERROR_STOP=1 --single-transaction -A -F " : " -t -f "sql\tahap_pipa_per_metode.sql" || (
  echo Gagal. Tidak ada yang berubah di database. Baca pesan di atas.
  goto :akhir
)
echo.
echo Selesai. Di QGIS, tutup lalu buka lagi layer lateral_pipe agar pilihan tahap baru terbaca.
:akhir
echo.
pause
endlocal
