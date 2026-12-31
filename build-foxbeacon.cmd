@echo off
setlocal EnableExtensions
pushd "%~dp0"
set "FLUTTER=C:\src\flutter-3.47.9\bin\flutter.bat"
if not exist "%FLUTTER%" (
  echo ERROR: Flutter was not found at "%FLUTTER%".
  popd
  exit /b 1
)
set "FOX_VERSION="
for /f "tokens=2" %%V in ('findstr /b /c:"version:" pubspec.yaml') do set "FOX_VERSION=%%V"
if not defined FOX_VERSION (
  echo ERROR: Could not read the Fox Beacon version from pubspec.yaml.
  popd
  exit /b 1
)
echo Building Fox Beacon in-house test %FOX_VERSION% ...
call "%FLUTTER%" build apk --debug --dart-define=FOX_DEVELOPER_TOOLS=true
if errorlevel 1 (
  echo ERROR: Build failed. No versioned APK was created.
  popd
  exit /b 1
)
set "OUT=build\app\outputs\flutter-apk"
if not exist "%OUT%\app-debug.apk" (
  echo ERROR: Flutter completed but app-debug.apk was not found.
  popd
  exit /b 1
)
set "FOXNAM=FoxBeacon-inhouse-%FOX_VERSION%.apk"
copy /y "%OUT%\app-debug.apk" "%OUT%\%FOXNAM%" >nul
if errorlevel 1 (
  echo ERROR: Could not copy the APK to the versioned filename.
  popd
  exit /b 1
)
echo.
echo Versioned APK: %CD%\%OUT%\%FOXNAM%
popd
exit /b 0
