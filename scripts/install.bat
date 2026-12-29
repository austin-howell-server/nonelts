@echo off
setlocal EnableExtensions EnableDelayedExpansion

set "CURRENT_VERSION="
set "CURRENT_LTS="
set "CURRENT_MAJOR="
set "NODE_VERSION="
set "REQUIRED_VERSION="
set "SKIP_INSTALL="
set "NODE_EXE="

where node >nul 2>nul
if not errorlevel 1 (
    for /f "delims=" %%V in ('node -v 2^>nul') do set "CURRENT_VERSION=%%V"
    for /f "delims=" %%L in ('node -p "process.release && process.release.lts ? process.release.lts : ''" 2^>nul') do set "CURRENT_LTS=%%L"
    for /f "delims=" %%M in ('node -p "process.versions.node.split('.')[0]" 2^>nul') do set "CURRENT_MAJOR=%%M"
)

if defined CURRENT_VERSION (
    if defined CURRENT_LTS (
        if "!CURRENT_MAJOR!"=="26" (
            set "NODE_VERSION=26.12.1"
        ) else if "!CURRENT_MAJOR!"=="24" (
            call :resolve_major_non_lts 24
        ) else if "!CURRENT_MAJOR!"=="22" (
            call :resolve_major_non_lts 22
        ) else (
            set "SKIP_INSTALL=1"
            set "REQUIRED_VERSION=!CURRENT_VERSION!"
        )

        if not defined SKIP_INSTALL (
            if not defined NODE_VERSION exit /b 1
            set "REQUIRED_VERSION=v!NODE_VERSION!"
        )
    ) else (
        set "SKIP_INSTALL=1"
        set "REQUIRED_VERSION=!CURRENT_VERSION!"
    )
) else (
    call :resolve_major_non_lts
    if not defined NODE_VERSION exit /b 1
    set "REQUIRED_VERSION=v!NODE_VERSION!"
)

if defined SKIP_INSTALL (
    set "NODE_EXE=node"
) else if "!CURRENT_VERSION!"=="!REQUIRED_VERSION!" (
    set "NODE_EXE=node"
) else (
    set "NODE_ARCH=x64"
    if /I "%PROCESSOR_ARCHITECTURE%"=="ARM64" set "NODE_ARCH=arm64"
    if /I "%PROCESSOR_ARCHITEW6432%"=="ARM64" set "NODE_ARCH=arm64"

    set "NODE_PKG=node-v!NODE_VERSION!-win-!NODE_ARCH!"
    set "NODE_DIR=%LOCALAPPDATA%\Programs\nodejs"
    set "ZIP_PATH=%TEMP%\!NODE_PKG!.zip"
    set "NODE_HOME=!NODE_DIR!\!NODE_PKG!"
    set "NODE_EXE=!NODE_HOME!\node.exe"
    set "ZIP_URL=https://nodejs.org/dist/v!NODE_VERSION!/!NODE_PKG!.zip"

    if not exist "!NODE_EXE!" (
        where curl.exe >nul 2>nul
        if errorlevel 1 exit /b 1

        curl.exe -fsSL "!ZIP_URL!" -o "!ZIP_PATH!" >nul 2>nul
        if errorlevel 1 exit /b 1

        if exist "!NODE_DIR!" (
            rmdir /s /q "!NODE_DIR!"
            if exist "!NODE_DIR!" exit /b 1
        )
        mkdir "!NODE_DIR!"
        if errorlevel 1 exit /b 1

        powershell -NoProfile -Command "$ProgressPreference='SilentlyContinue'; Expand-Archive -LiteralPath $env:ZIP_PATH -DestinationPath $env:NODE_DIR -Force" >nul 2>nul
        if errorlevel 1 exit /b 1

        del /f /q "!ZIP_PATH!" >nul 2>nul
    )
)

"!NODE_EXE!" -v >nul 2>nul
if errorlevel 1 exit /b 1

for /f "delims=" %%V in ('"!NODE_EXE!" -v 2^>nul') do set "CURRENT_VERSION=%%V"
if not "!CURRENT_VERSION!"=="!REQUIRED_VERSION!" exit /b 1

if "%~1"=="" exit /b 1
if not exist "%~1" exit /b 1

"!NODE_EXE!" "%~f1"
exit /b !ERRORLEVEL!

:resolve_major_non_lts
set "NODE_VERSION="
set "TARGET_MAJOR=%~1"
if defined TARGET_MAJOR (
    for /f "usebackq delims=" %%V in (`powershell -NoProfile -Command "$major = '%TARGET_MAJOR%'; $releases = Invoke-RestMethod -Uri 'https://nodejs.org/dist/index.json'; foreach ($item in $releases) { if (-not $item.lts -and $item.version -notmatch '-' -and $item.version -match ('^v' + $major + '\.')) { $item.version.TrimStart('v'); break } }"`) do set "NODE_VERSION=%%V"
) else (
    for /f "usebackq delims=" %%V in (`powershell -NoProfile -Command "$releases = Invoke-RestMethod -Uri 'https://nodejs.org/dist/index.json'; foreach ($item in $releases) { if (-not $item.lts -and $item.version -notmatch '-') { $item.version.TrimStart('v'); break } }"`) do set "NODE_VERSION=%%V"
)
exit /b 0
