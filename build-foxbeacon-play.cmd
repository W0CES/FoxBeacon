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
echo Building Fox Beacon Play App Bundle %FOX_VERSION% ...
call "%FLUTTER%" build appbundle --release --dart-define=FOX_DEVELOPER_TOOLS=false
if errorlevel 1 goto :failed
set "OUT=build\app\outputs\bundle\release"
if not exist "%OUT%\app-release.aab" goto :failed
set "FOXNAM=FoxBeacon-%FOX_VERSION%.aab"
copy /y "%OUT%\app-release.aab" "%OUT%\%FOXNAM%" >nul
if errorlevel 1 goto :failed
echo.
echo Play App Bundle: %CD%\%OUT%\%FOXNAM%
echo Confirm the version and signing certificate before uploading.
popd
exit /b 0
:failed
echo ERROR: App bundle build failed. Do not upload an older bundle.
popd
exit /b 1
