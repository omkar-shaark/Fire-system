@echo off
rem Gets packages, then analyzes, tests and builds the Flutter app.
rem Everything is also written to frontend\check.log.
setlocal
cd /d "%~dp0..\frontend"
echo Checking the Flutter app. The first run can take several minutes.
(
  call flutter --version
  echo === pub get
  call flutter pub get
  echo === analyze
  call flutter analyze
  echo === test
  call flutter test --reporter expanded
  echo === build
  call flutter build web --release --no-web-resources-cdn
  echo === finished
) > check.log 2>&1
type check.log
