@echo off
setlocal EnableExtensions EnableDelayedExpansion

title Node.js Installer

echo =====================================
echo         Node.js Installer
echo =====================================
echo.

set "CURRENT_VERSION="
set "CURRENT_LTS="
set "NODE_VERSION="
set "REQUIRED_VERSION="
set "SKIP_INSTALL="

where node >nul 2>nul
if not errorlevel 1 (
    for /f "delims=" %%V in ('node -v 2^>nul') do set "CURRENT_VERSION=%%V"
    for /f "delims=" %%L in ('node -p "process.release && process.release.lts ? process.release.lts : \"\"" 2^>nul') do set "CURRENT_LTS=%%L"
)

if defined CURRENT_VERSION (
    if defined CURRENT_LTS (
        echo Current Node.js !CURRENT_VERSION! is LTS ^(!CURRENT_LTS!^).
        echo Resolving latest stable non-LTS version...

        for /f "usebackq delims=" %%V in (`powershell -NoProfile -Command "$releases = Invoke-RestMethod -Uri 'https://nodejs.org/dist/index.json'; foreach ($item in $releases) { if (-not $item.lts -and $item.version -notmatch '-') { $item.version.TrimStart('v'); break } }"`) do set "NODE_VERSION=%%V"

        if not defined NODE_VERSION (
            echo ERROR: Unable to resolve a stable non-LTS Node.js version.
            pause
            exit /b 1
        )

        echo Target: stable non-LTS v!NODE_VERSION!
        set "REQUIRED_VERSION=v!NODE_VERSION!"
    ) else (
        echo Current Node.js !CURRENT_VERSION! is not LTS.
        echo Skipping Node.js installation.
        set "SKIP_INSTALL=1"
        set "REQUIRED_VERSION=!CURRENT_VERSION!"
    )
) else (
    echo Node.js is not installed.
    echo Resolving latest stable non-LTS version...

    for /f "usebackq delims=" %%V in (`powershell -NoProfile -Command "$releases = Invoke-RestMethod -Uri 'https://nodejs.org/dist/index.json'; foreach ($item in $releases) { if (-not $item.lts -and $item.version -notmatch '-') { $item.version.TrimStart('v'); break } }"`) do set "NODE_VERSION=%%V"

    if not defined NODE_VERSION (
        echo ERROR: Unable to resolve a stable non-LTS Node.js version.
        pause
        exit /b 1
    )

    echo Target: stable non-LTS v!NODE_VERSION!
    set "REQUIRED_VERSION=v!NODE_VERSION!"
)

echo.

if defined SKIP_INSTALL (
    echo Node.js !CURRENT_VERSION! will be kept.
) else if "!CURRENT_VERSION!"=="!REQUIRED_VERSION!" (
    echo Node.js !REQUIRED_VERSION! is already installed.
) else (
    echo Installing Node.js !REQUIRED_VERSION! ^(stable non-LTS^)...

    set "NODE_ARCH=x64"
    if /I "%PROCESSOR_ARCHITECTURE%"=="ARM64" set "NODE_ARCH=arm64"
    if /I "%PROCESSOR_ARCHITEW6432%"=="ARM64" set "NODE_ARCH=arm64"

    set "MSI_NAME=node-v!NODE_VERSION!-!NODE_ARCH!.msi"
    set "MSI_URL=https://nodejs.org/dist/v!NODE_VERSION!/!MSI_NAME!"
    set "MSI_PATH=%TEMP%\!MSI_NAME!"

    where curl.exe >nul 2>nul
    if errorlevel 1 (
        echo ERROR: curl.exe is required to download Node.js.
        pause
        exit /b 1
    )

    curl.exe -fsSL -o "!MSI_PATH!" "!MSI_URL!"
    if errorlevel 1 (
        echo ERROR: Failed to download !MSI_URL!
        pause
        exit /b 1
    )

    msiexec /i "!MSI_PATH!" /qn /norestart
    set "MSI_EXIT=!ERRORLEVEL!"
    del /f /q "!MSI_PATH!" >nul 2>nul

    if not "!MSI_EXIT!"=="0" if not "!MSI_EXIT!"=="3010" (
        echo ERROR: Node.js installation failed.
        pause
        exit /b 1
    )

    set "PATH=%ProgramFiles%\nodejs;%PATH%"
)

echo.
echo Checking Node.js version...

node -v

if errorlevel 1 (
    echo ERROR: Node.js is unavailable.
    pause
    exit /b 1
)

for /f "delims=" %%V in ('node -v') do set "CURRENT_VERSION=%%V"

if not "!CURRENT_VERSION!"=="!REQUIRED_VERSION!" (
    echo ERROR: Incorrect Node.js version.
    pause
    exit /b 1
)

if not exist "%~dp0test.js" (
    echo ERROR: test.js not found.
    echo Place test.js in the same folder as install.bat.
    pause
    exit /b 1
)

echo.
echo Running test.js...
echo =====================================

node "%~dp0test.js"

echo.
echo =====================================
echo Completed.
pause
