@echo off
rem Sets up Android if needed, then analyzes, tests and builds the desktop and
rem mobile versions. Give the server's address to build for it:
rem   check-frontend.cmd https://fire.saark.in
rem Everything is also written to frontend\check.log.
setlocal
cd /d "%~dp0..\frontend"
set "SERVER="
if not "%~1"=="" set "SERVER=--dart-define=API_BASE_URL=%~1"
echo Checking the app. The first run can take 10 minutes or more. Please wait.
(
  call flutter --version
  if not exist android\app (
    echo === create android
    call flutter create --platforms=android --org in.saark --project-name saark_fire .
  )
  echo === prepare android
  powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0prepare-android.ps1"
  echo === pub get
  call flutter pub get
  echo === analyze
  call flutter analyze
  echo === test
  call flutter test --reporter expanded
  echo === build desktop
  call flutter build web --release --no-web-resources-cdn %SERVER%
  echo === build android
  call flutter build apk --release %SERVER%
  echo === finished
) > check.log 2>&1
type check.log
pause
