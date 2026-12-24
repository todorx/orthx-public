<#
.SYNOPSIS
    Builds the signed release artifacts for Православен календар.

.DESCRIPTION
    Runs the checks first and refuses to build if any fail, because an
    artifact built from a broken tree is worse than no artifact: it looks
    shippable. Produces an app bundle (for Google Play) and optionally an APK
    (for sideloading and manual testing).

    Signing comes from android/key.properties. Without it Gradle silently
    falls back to the debug key, which Play rejects, so this script checks for
    the file rather than letting that happen quietly.

.PARAMETER Apk
    Also build a release APK alongside the bundle.

.PARAMETER SkipChecks
    Skip analyze and tests. For when you already ran them.

.EXAMPLE
    ./tool/build_release.ps1
    ./tool/build_release.ps1 -Apk
#>
[CmdletBinding()]
param(
    [switch]$Apk,
    [switch]$SkipChecks
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
Set-Location $repo

function Step($text) { Write-Host "`n=== $text ===" -ForegroundColor Cyan }

# --- signing ---------------------------------------------------------------
$keyProps = Join-Path $repo 'android/key.properties'
if (-not (Test-Path $keyProps)) {
    Write-Host @"
android/key.properties is missing, so Gradle would sign this build with the
debug key and Google Play would reject the upload.

Create it with tool/generate_keystore.ps1, or write it by hand if you already
have a keystore:

    storeFile=C:/absolute/path/to/upload-keystore.jks
    storePassword=...
    keyPassword=...
    keyAlias=upload

key.properties and the .jks must both stay out of git.
"@ -ForegroundColor Red
    exit 1
}

# Gradle reads storeFile as a path; a stale one fails late and confusingly.
$storeLine = (Get-Content $keyProps | Where-Object { $_ -match '^\s*storeFile\s*=' })
if ($storeLine) {
    $storePath = ($storeLine -split '=', 2)[1].Trim()
    if (-not (Test-Path $storePath)) {
        Write-Host "storeFile in key.properties points at a file that does not exist:`n  $storePath" -ForegroundColor Red
        exit 1
    }
    Write-Host "Signing with: $storePath" -ForegroundColor Green
}

# --- checks ----------------------------------------------------------------
if (-not $SkipChecks) {
    Step 'flutter analyze'
    flutter analyze
    if ($LASTEXITCODE -ne 0) { Write-Host 'analyze failed - not building.' -ForegroundColor Red; exit 1 }

    Step 'flutter test'
    flutter test
    if ($LASTEXITCODE -ne 0) { Write-Host 'tests failed - not building.' -ForegroundColor Red; exit 1 }
}

# --- build -----------------------------------------------------------------
Step 'flutter clean'
flutter clean | Out-Null

Step 'flutter pub get'
flutter pub get | Out-Null

Step 'building app bundle'
flutter build appbundle --release
if ($LASTEXITCODE -ne 0) { exit 1 }

if ($Apk) {
    Step 'building apk'
    flutter build apk --release
    if ($LASTEXITCODE -ne 0) { exit 1 }
}

# --- report ----------------------------------------------------------------
Step 'artifacts'
@(
    'build/app/outputs/bundle/release/app-release.aab',
    'build/app/outputs/flutter-apk/app-release.apk'
) | ForEach-Object {
    if (Test-Path $_) {
        '{0,8:N1} MB  {1}' -f ((Get-Item $_).Length / 1MB), $_ | Write-Host
    }
}

Write-Host "`nDone. Upload the .aab to Google Play." -ForegroundColor Green
