@echo off
setlocal
title Buat pipa persil otomatis CWIS-06 (lokal, tanpa GitHub)
rem Pipa persil diambil dari CAD (sql\persil_dari_cad.sql). House inlet yang
rem tidak punya pipa persil di CAD dibuatkan otomatis:
rem   tegak lurus ke pipa lateral OPEN TRENCH terdekat (maks 15 m).
rem   Tidak ke pipa collecting dan tidak ke pipa jacking.
rem Batas jarak bisa diubah di baris terakhir sql\buat_pipa_persil.sql.
rem TIDAK mengunggah ke GitHub. Lihat hasilnya dengan lihat_lokal.bat.
cd /d "%~dp0"
call _koneksi.bat || goto :akhir
echo [1/2] Membuat pipa persil di database %DB_NAME% ...
rem Urutan: pipa persil dari CAD dulu, lalu sisa house inlet dibuat otomatis (tegak lurus).
set "CADF="
if exist "sql\persil_dari_cad.sql" set CADF=-f "sql\persil_dari_cad.sql"
if not defined CADF echo   sql\persil_dari_cad.sql tidak ada: semua pipa persil dibuat otomatis.
"%PSQL%" -w -q -X -v ON_ERROR_STOP=1 --single-transaction -A -F " : " -t %CADF% -f "sql\buat_pipa_persil.sql" || (
  echo Gagal. Tidak ada yang berubah. Baca pesan di atas.
  goto :akhir
)
echo [2/2] Mengekspor layer pipa persil ke data\ ...
if not defined QGIS_DIR for /d %%D in ("C:\Program Files\QGIS*") do set "QGIS_DIR=%%~fD"
if not exist "%QGIS_DIR%\bin\o4w_env.bat" ( echo QGIS tidak ditemukan. Isi QGIS_DIR di config_lokal.bat. & goto :akhir )
call "%QGIS_DIR%\bin\o4w_env.bat" >nul 2>&1
if exist data\persil_pipe.tmp.geojson del data\persil_pipe.tmp.geojson
ogr2ogr -f GeoJSON -s_srs EPSG:%SRC_SRID% -t_srs EPSG:4326 -lco COORDINATE_PRECISION=7 data\persil_pipe.tmp.geojson "%PGCONN%" -sql "SELECT * FROM sewer.persil_pipe" && move /y data\persil_pipe.tmp.geojson data\persil_pipe.geojson >nul
echo.
echo Selesai. Jalankan lihat_lokal.bat, nyalakan layer "Pipa persil". Belum ada yang diunggah.
:akhir
echo.
pause
endlocal
