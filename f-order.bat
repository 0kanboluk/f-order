@echo off
chcp 65001 >nul
setlocal enabledelayedexpansion

title F-order Baslatiliyor...

rem 1. Proje klasorunu otomatik bul (masaustunden de calisir)
set "PROJECT_DIR="
if exist "%~dp0pubspec.yaml" set "PROJECT_DIR=%~dp0"
if not defined PROJECT_DIR if exist "%USERPROFILE%\f-order\pubspec.yaml" set "PROJECT_DIR=%USERPROFILE%\f-order"
if not defined PROJECT_DIR if exist "%USERPROFILE%\Desktop\f-order\pubspec.yaml" set "PROJECT_DIR=%USERPROFILE%\Desktop\f-order"
if not defined PROJECT_DIR if exist "%USERPROFILE%\OneDrive\Desktop\f-order\pubspec.yaml" set "PROJECT_DIR=%USERPROFILE%\OneDrive\Desktop\f-order"

if not defined PROJECT_DIR (
  echo [HATA] f-order proje klasoru bulunamadi!
  echo Lutfen projeyi %USERPROFILE%\f-order konumuna indirin veya f-order.bat dosyasini proje klasorunde calistirin.
  pause
  exit /b 1
)

cd /d "%PROJECT_DIR%"
echo Proje klasoru: %CD%

rem 2. build\web yoksa ilk seferde otomatik derle (sonraki acilislarda 1 saniyede acilir)
if exist "build\web\index.html" goto check_emulator

echo.
echo [1/3] Web uygulamasi ilk kez derleniyor (yaklasik 1 dakika surer, sonraki acilislarda beklenmez)...
call flutter build web --dart-define=USE_FIREBASE_EMULATORS=true
if errorlevel 1 (
  echo [HATA] Flutter web derlemesi basarisiz oldu.
  pause
  exit /b 1
)

:check_emulator
rem 3. Firebase Emulator zaten acik degilse arka planda baslat
netstat -ano | findstr /R /C:":8080 .*LISTENING" >nul 2>&1
if not errorlevel 1 (
  echo [2/3] Firebase Emulator zaten calisiyor.
  goto check_webserver
)

echo.
echo [2/3] Firebase Emulator baslatiliyor...
start "F-order Firebase Emulator" /min cmd /k "cd /d ""%CD%"" && npx -y firebase-tools@14 emulators:start --project demo-forder-spark --only auth,firestore"
echo Emulator hazir olana kadar bekleniyor...
set /a TRIES=0

:wait_emulator
set /a TRIES+=1
timeout /t 2 /nobreak >nul
netstat -ano | findstr /R /C:":9099 .*LISTENING" >nul 2>&1
if errorlevel 1 (
  if !TRIES! LSS 45 goto wait_emulator
)
netstat -ano | findstr /R /C:":8080 .*LISTENING" >nul 2>&1
if errorlevel 1 (
  if !TRIES! LSS 45 goto wait_emulator
)

:check_webserver
rem 4. Yerel web sunucusunu baslat (port 8088)
netstat -ano | findstr /R /C:":8088 .*LISTENING" >nul 2>&1
if not errorlevel 1 (
  echo [3/3] F-order web sunucusu zaten calisiyor.
  goto open_app
)

echo [3/3] F-order web sunucusu baslatiliyor...
start "F-order Web Server" /min cmd /k "cd /d ""%CD%"" && node scripts\serve_web.mjs"
timeout /t 2 /nobreak >nul

:open_app
rem 5. Chrome'u uygulama penceresi olarak ac (.exe gorunumu)
set "CHROME_EXE="
if exist "%ProgramFiles%\Google\Chrome\Application\chrome.exe" set "CHROME_EXE=%ProgramFiles%\Google\Chrome\Application\chrome.exe"
if not defined CHROME_EXE if exist "%ProgramFiles(x86)%\Google\Chrome\Application\chrome.exe" set "CHROME_EXE=%ProgramFiles(x86)%\Google\Chrome\Application\chrome.exe"
if not defined CHROME_EXE if exist "%LocalAppData%\Google\Chrome\Application\chrome.exe" set "CHROME_EXE=%LocalAppData%\Google\Chrome\Application\chrome.exe"

if defined CHROME_EXE (
  start "" "%CHROME_EXE%" --app=http://localhost:8088 --window-size=1100,820
) else (
  start "" "http://localhost:8088"
)

echo.
echo F-order acildi! Bu pencere kapaniyor...
timeout /t 2 /nobreak >nul
exit /b 0
