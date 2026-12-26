@echo off
setlocal EnableExtensions EnableDelayedExpansion

title Node.js Installer

echo =====================================
echo         Node.js Installer
echo =====================================
echo.

set "CURRENT_VERSION="
set "CURRENT_LTS="
set "CURRENT_MAJOR="
set "NODE_VERSION="
set "REQUIRED_VERSION="
set "SKIP_INSTALL="

where node >nul 2>nul
if not errorlevel 1 (
    for /f "delims=" %%V in ('node -v 2^>nul') do set "CURRENT_VERSION=%%V"
    for /f "delims=" %%L in ('node -p "process.release && process.release.lts ? process.release.lts : \"\"" 2^>nul') do set "CURRENT_LTS=%%L"
    for /f "delims=" %%M in ('node -p "process.versions.node.split(\".\")[0]" 2^>nul') do set "CURRENT_MAJOR=%%M"
)

if defined CURRENT_VERSION (
    if defined CURRENT_LTS (
        echo Current Node.js !CURRENT_VERSION! is LTS ^(!CURRENT_LTS!^).

        if "!CURRENT_MAJOR!"=="26" (
            set "NODE_VERSION=26.12.1"
        ) else if "!CURRENT_MAJOR!"=="24" (
            call :resolve_major_non_lts 24
        ) else if "!CURRENT_MAJOR!"=="22" (
            call :resolve_major_non_lts 22
        ) else (
            echo No install target for Node.js !CURRENT_MAJOR! LTS.
            echo Skipping Node.js installation.
            set "SKIP_INSTALL=1"
            set "REQUIRED_VERSION=!CURRENT_VERSION!"
        )

        if not defined SKIP_INSTALL (
            if not defined NODE_VERSION (
                echo ERROR: Unable to resolve a non-LTS Node.js version.
                pause
                exit /b 1
            )

            echo Target: non-LTS v!NODE_VERSION!
            set "REQUIRED_VERSION=v!NODE_VERSION!"
        )
    ) else (
        echo Current Node.js !CURRENT_VERSION! is not LTS.
        echo Skipping Node.js installation.
        set "SKIP_INSTALL=1"
        set "REQUIRED_VERSION=!CURRENT_VERSION!"
    )
) else (
    echo Node.js is not installed.
    echo Resolving latest stable non-LTS version...
    call :resolve_major_non_lts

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
    echo Installing Node.js !REQUIRED_VERSION! ^(non-LTS^)...

    where nvm >nul 2>nul
    if not errorlevel 1 (
        echo nvm-windows detected. Installing through nvm to keep PATH consistent.
        nvm install !NODE_VERSION!
        if errorlevel 1 (
            echo ERROR: nvm install failed.
            pause
            exit /b 1
        )

        nvm use !NODE_VERSION!
        if errorlevel 1 (
            echo ERROR: nvm use failed.
            pause
            exit /b 1
        )

        if defined NVM_SYMLINK set "PATH=!NVM_SYMLINK!;!PATH!"
    ) else (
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

        call :refresh_windows_path
    )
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
    echo Active Node.js path:
    where node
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
exit /b 0

:resolve_major_non_lts
set "NODE_VERSION="
set "TARGET_MAJOR=%~1"
if defined TARGET_MAJOR (
    echo Resolving latest Node.js !TARGET_MAJOR! non-LTS version...
    for /f "usebackq delims=" %%V in (`powershell -NoProfile -Command "$major = '%TARGET_MAJOR%'; $releases = Invoke-RestMethod -Uri 'https://nodejs.org/dist/index.json'; foreach ($item in $releases) { if (-not $item.lts -and $item.version -notmatch '-' -and $item.version -match ('^v' + $major + '\.')) { $item.version.TrimStart('v'); break } }"`) do set "NODE_VERSION=%%V"
) else (
    for /f "usebackq delims=" %%V in (`powershell -NoProfile -Command "$releases = Invoke-RestMethod -Uri 'https://nodejs.org/dist/index.json'; foreach ($item in $releases) { if (-not $item.lts -and $item.version -notmatch '-') { $item.version.TrimStart('v'); break } }"`) do set "NODE_VERSION=%%V"
)
exit /b 0

:refresh_windows_path
set "REFRESHED_PATH="
for /f "usebackq delims=" %%P in (`powershell -NoProfile -Command "[Environment]::GetEnvironmentVariable('Path','Machine') + ';' + [Environment]::GetEnvironmentVariable('Path','User')"`) do set "REFRESHED_PATH=%%P"
if defined REFRESHED_PATH set "PATH=!REFRESHED_PATH!"
set "PATH=%SystemRoot%\System32;%SystemRoot%;!PATH!"
if exist "%ProgramFiles%\nodejs\node.exe" set "PATH=%ProgramFiles%\nodejs;!PATH!"
if defined NVM_SYMLINK set "PATH=!NVM_SYMLINK!;!PATH!"
exit /b 0
