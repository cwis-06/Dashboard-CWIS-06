@echo off
setlocal
title Lihat WebGIS CWIS-06 secara lokal
rem Membuka dashboard dari folder ini di http://localhost:8000 tanpa menyentuh GitHub.
rem Tutup jendela ini untuk menghentikan. Browser selalu memuat file terbaru (tanpa cache).
cd /d "%~dp0"
if exist "%~dp0config_lokal.bat" call "%~dp0config_lokal.bat"
where python >nul 2>&1 && goto :jalan
if not defined QGIS_DIR for /d %%D in ("C:\Program Files\QGIS*") do set "QGIS_DIR=%%~fD"
if not exist "%QGIS_DIR%\bin\o4w_env.bat" goto :tanpa_python
call "%QGIS_DIR%\bin\o4w_env.bat" >nul 2>&1
cd /d "%~dp0"
where python >nul 2>&1 && goto :jalan
:tanpa_python
echo Python tidak ditemukan (QGIS juga tidak). Isi QGIS_DIR di config_lokal.bat.
pause
exit /b 1
:jalan
echo Membuka http://localhost:8000 ... (tutup jendela ini untuk berhenti)
start "" "http://localhost:8000/?lokal=%RANDOM%"
python "%~dp0lihat_lokal.py" 8000
endlocal
