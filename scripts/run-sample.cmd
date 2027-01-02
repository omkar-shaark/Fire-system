@echo off
rem Opens the app in Chrome with sample data, without a server. Sign in with demo / demo1234.
setlocal
cd /d "%~dp0..\frontend"
echo Starting SAARK Fire. The first start can take a few minutes.
call flutter pub get
if errorlevel 1 goto failed
call flutter run -d chrome --release -t lib/dev/main_sample.dart
if errorlevel 1 goto failed
goto end
:failed
echo.
echo It did not start. Copy the text above and send it to Claude.
:end
pause
