@echo off
setlocal EnableExtensions
pushd "%~dp0"
set "FLUTTER=C:\src\flutter-3.47.9\bin\flutter.bat"
if not exist "%FLUTTER%" (
  echo ERROR: Flutter not found. Edit the FLUTTER path in this script.
  popd
  exit /b 1
)
if not exist "android\key.properties" (
  echo ERROR: Release signing is not configured. See RELEASE_SIGNING.md.
  popd
  exit /b 1
)
set "FOX_VERSION="
for /f "tokens=2" %%V in ('findstr /b /c:"version:" pubspec.yaml') do set "FOX_VERSION=%%V"
if not defined FOX_VERSION (
  echo ERROR: Missing version in pubspec.yaml.
  popd
  exit /b 1
)
echo Building Fox Beacon public release %FOX_VERSION% ...
call "%FLUTTER%" build apk --release --dart-define=FOX_DEVELOPER_TOOLS=false
if errorlevel 1 goto :failed
set "OUT=build\app\outputs\flutter-apk"
if not exist "%OUT%\app-release.apk" goto :failed
set "FOXNAM=FoxBeacon-%FOX_VERSION%.apk"
copy /y "%OUT%\app-release.apk" "%OUT%\%FOXNAM%" >nul
if errorlevel 1 goto :failed
echo.
echo Public release APK: %CD%\%OUT%\%FOXNAM%
echo Verify the APK signature, then install and test before publishing.
popd
exit /b 0
:failed
echo ERROR: Release build failed. Do not distribute any older APK.
popd
exit /b 1
