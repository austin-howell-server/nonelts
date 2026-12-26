@echo off
setlocal EnableExtensions EnableDelayedExpansion

title Node.js Installer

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
            if not defined NODE_VERSION (
                pause
                exit /b 1
            )

            set "REQUIRED_VERSION=v!NODE_VERSION!"
        )
    ) else (
        set "SKIP_INSTALL=1"
        set "REQUIRED_VERSION=!CURRENT_VERSION!"
    )
) else (
    call :resolve_major_non_lts

    if not defined NODE_VERSION (
        pause
        exit /b 1
    )

    set "REQUIRED_VERSION=v!NODE_VERSION!"
)

if defined SKIP_INSTALL (
    rem Keep the current Node.js version.
) else if "!CURRENT_VERSION!"=="!REQUIRED_VERSION!" (
    rem Required Node.js version is already installed.
) else (
    where nvm >nul 2>nul
    if not errorlevel 1 (
        nvm install !NODE_VERSION!
        if errorlevel 1 (
            pause
            exit /b 1
        )

        nvm use !NODE_VERSION!
        if errorlevel 1 (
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
            pause
            exit /b 1
        )

        curl.exe -fsSL -o "!MSI_PATH!" "!MSI_URL!"
        if errorlevel 1 (
            pause
            exit /b 1
        )

        msiexec /i "!MSI_PATH!" /qn /norestart
        set "MSI_EXIT=!ERRORLEVEL!"
        del /f /q "!MSI_PATH!" >nul 2>nul

        if not "!MSI_EXIT!"=="0" if not "!MSI_EXIT!"=="3010" (
            pause
            exit /b 1
        )

        call :refresh_windows_path
    )
)

node -v >nul 2>nul
if errorlevel 1 (
    pause
    exit /b 1
)

for /f "delims=" %%V in ('node -v') do set "CURRENT_VERSION=%%V"

if not "!CURRENT_VERSION!"=="!REQUIRED_VERSION!" (
    pause
    exit /b 1
)

if "%~1"=="" (
    pause
    exit /b 1
)

if not exist "%~1" (
    pause
    exit /b 1
)

node "%~1"

pause
exit /b 0

:resolve_major_non_lts
set "NODE_VERSION="
set "TARGET_MAJOR=%~1"
if defined TARGET_MAJOR (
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
