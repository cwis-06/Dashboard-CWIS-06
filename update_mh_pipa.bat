@echo off
setlocal
title Update manhole dan pipa lateral CWIS-06 (lokal, tanpa GitHub)
rem =====================================================================
rem Memasukkan pembaruan dari "1. CWIS 06 INPUT UNTUK IE PIPA.xlsx" ke PostgreSQL,
rem lalu mengekspor layer ke folder data\ supaya bisa dilihat dengan lihat_lokal.bat.
rem TIDAK mengunggah ke GitHub. Bila hasilnya sudah oke, jalankan update_dashboard.bat.
rem
rem Cadangan otomatis di database: sewer.bak_manhole_20261214, bak_lateral_pipe_20261214,
rem bak_collecting_pipe_20261214, bak_persil_pipe_20261214.
rem Untuk membatalkan, minta Claude membuatkan skrip pengembalian dari cadangan itu.
rem =====================================================================
cd /d "%~dp0"
call _koneksi.bat || goto :akhir
set "SQL="%PSQL%" -w -q -X -v ON_ERROR_STOP=1"

echo [1/3] Memasukkan pembaruan ke database %DB_NAME% ...
for %%F in (sql\update_mh_pipa_2026-12-14.sql sql\perbaiki_arah_pipa.sql) do (
  echo   %%F
  %SQL% --single-transaction -f "%%F" || (
    echo Gagal di %%F. Isi file ini tidak ada yang berubah di database. Baca pesan di atas.
    goto :akhir
  )
)
%SQL% -c "CALL sewer.refresh_all();" || echo   Peringatan: refresh_all gagal.

echo [2/3] Memeriksa kualitas data ...
%SQL% -A -t -F " | " -c "SELECT level, check_name, n, coalesce(contoh,'') FROM sewer.qa_report() WHERE n > 0 ORDER BY CASE level WHEN 'ERROR' THEN 0 WHEN 'PERINGATAN' THEN 1 ELSE 2 END, check_name"

echo [3/3] Mengekspor layer ke data\ (lokal saja) ...
if not defined QGIS_DIR for /d %%D in ("C:\Program Files\QGIS*") do set "QGIS_DIR=%%~fD"
if not exist "%QGIS_DIR%\bin\o4w_env.bat" ( echo QGIS tidak ditemukan. Isi QGIS_DIR di config_lokal.bat. & goto :akhir )
call "%QGIS_DIR%\bin\o4w_env.bat" >nul 2>&1
for %%L in (v_lateral_pipe:v_lateral_pipe v_manhole:v_manhole collecting_pipe:collecting_pipe persil_pipe:persil_pipe bore_log:bore_log test_pit:test_pit) do (
  for /f "tokens=1-2 delims=:" %%a in ("%%L") do call :ekspor %%a %%b
)
echo.
echo Selesai. Jalankan lihat_lokal.bat untuk melihat hasilnya di browser.
echo Belum ada yang diunggah ke GitHub.
goto :akhir

:ekspor
echo   %1
set "TMPF=data\%2.tmp.geojson"
if exist "%TMPF%" del "%TMPF%"
ogr2ogr -f GeoJSON -s_srs EPSG:%SRC_SRID% -t_srs EPSG:4326 -lco COORDINATE_PRECISION=7 "%TMPF%" "%PGCONN%" -sql "SELECT * FROM sewer.%1" && if exist "%TMPF%" (
  move /y "%TMPF%" "data\%2.geojson" >nul
  exit /b 0
)
if exist "%TMPF%" del "%TMPF%"
echo   Dilewati: %1
exit /b 0

:akhir
echo.
pause
endlocal
