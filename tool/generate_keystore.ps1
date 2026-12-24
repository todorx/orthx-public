<#
.SYNOPSIS
    Creates the Android upload keystore and the matching key.properties.

.DESCRIPTION
    Run this once. The keystore it makes is the identity Google Play ties the
    app to: if it is lost, you cannot ship an update under the same listing
    without Google's intervention. Back it up somewhere outside this
    repository before your first upload.

    If you already have a keystore, do not run this -- point key.properties at
    the one you have instead. Pass -ExistingKeystore to have this script write
    key.properties for it without creating anything new.

.PARAMETER OutFile
    Where to write the new keystore. Default: %USERPROFILE%\keys\pravoslaven-upload.jks
    Deliberately outside the repo so it cannot be committed by accident.

.PARAMETER ExistingKeystore
    Path to a keystore you already have. Skips creation, writes key.properties.

.PARAMETER Alias
    Key alias. Default: upload

.EXAMPLE
    ./tool/generate_keystore.ps1
    ./tool/generate_keystore.ps1 -ExistingKeystore "C:\Users\Todor T\Documents\my-upload.jks"
#>
[CmdletBinding()]
param(
    [string]$OutFile = (Join-Path $env:USERPROFILE 'keys\pravoslaven-upload.jks'),
    [string]$ExistingKeystore,
    [string]$Alias = 'upload',
    [int]$ValidityDays = 10000
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$keyProps = Join-Path $repo 'android/key.properties'

# keytool ships with the JDK; Flutter needs one anyway, so find it there.
$keytool = (Get-Command keytool -ErrorAction SilentlyContinue).Source
if (-not $keytool) {
    $jdk = (Get-ChildItem 'C:\Program Files\Eclipse Adoptium' -Directory -ErrorAction SilentlyContinue |
            Sort-Object Name -Descending | Select-Object -First 1)
    if ($jdk) { $keytool = Join-Path $jdk.FullName 'bin\keytool.exe' }
}
if (-not $keytool -or -not (Test-Path $keytool)) {
    Write-Host 'keytool not found. Install a JDK or put keytool on PATH.' -ForegroundColor Red
    exit 1
}

if ($ExistingKeystore) {
    if (-not (Test-Path $ExistingKeystore)) {
        Write-Host "No keystore at: $ExistingKeystore" -ForegroundColor Red; exit 1
    }
    $store = (Resolve-Path $ExistingKeystore).Path
    Write-Host "Using the keystore you already have: $store" -ForegroundColor Green
    Write-Host 'Aliases in it:' -ForegroundColor Cyan
    & $keytool -list -v -keystore $store 2>&1 | Select-String 'Alias name:'
} else {
    if (Test-Path $OutFile) {
        Write-Host "A keystore already exists at $OutFile - refusing to overwrite it." -ForegroundColor Red
        Write-Host 'Overwriting would orphan every build already signed with it.' -ForegroundColor Red
        exit 1
    }
    New-Item -ItemType Directory -Force (Split-Path -Parent $OutFile) | Out-Null

    Write-Host "Creating a new upload keystore at $OutFile" -ForegroundColor Cyan
    Write-Host 'keytool will now ask for a password and for your details.' -ForegroundColor Cyan
    Write-Host 'Use the SAME value for the store and key password - key.properties assumes that.' -ForegroundColor Yellow

    & $keytool -genkeypair -v `
        -keystore $OutFile `
        -keyalg RSA -keysize 2048 -validity $ValidityDays `
        -alias $Alias
    if ($LASTEXITCODE -ne 0) { Write-Host 'keytool failed.' -ForegroundColor Red; exit 1 }
    $store = (Resolve-Path $OutFile).Path
}

# Gradle wants forward slashes even on Windows.
$storeForGradle = $store -replace '\\', '/'

if (Test-Path $keyProps) {
    Write-Host "`nandroid/key.properties already exists. Not touching it." -ForegroundColor Yellow
    Write-Host 'If you want it to point at this keystore, set:' -ForegroundColor Yellow
    Write-Host "    storeFile=$storeForGradle"
} else {
@"
storeFile=$storeForGradle
storePassword=CHANGE_ME
keyPassword=CHANGE_ME
keyAlias=$Alias
"@ | Set-Content -Path $keyProps -Encoding UTF8
    Write-Host "`nWrote android/key.properties - now put your real password in it." -ForegroundColor Green
}

Write-Host @"

Two things before you upload anything:

  1. Back up $store somewhere off this machine. Lose it and you cannot ship an
     update to the same Play listing.
  2. Never commit the .jks or key.properties. Both are in .gitignore; check
     with 'git status' before your first push.

Then build with: ./tool/build_release.ps1
"@ -ForegroundColor Cyan
