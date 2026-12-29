# Run locally in PowerShell from the repository. No keys or passwords are committed.
param([string]$KeyStore = (Join-Path $HOME '.gitars-release/gitars-release.p12'),
      [string]$LicensedSongApiUrl = $env:LICENSED_SONG_API_URL)
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
    throw 'Flutter SDK is not in PATH. Install/configure Flutter and Android SDK, then run flutter doctor.'
}

$keytool = Get-Command keytool -ErrorAction SilentlyContinue
$keytoolExe = if ($keytool) { $keytool.Source } else { $null }
if (-not $keytoolExe -and $env:JAVA_HOME) {
    $candidate = Join-Path $env:JAVA_HOME 'bin/keytool.exe'
    if (Test-Path $candidate) { $keytoolExe = $candidate }
}
if (-not $keytoolExe -and $env:ProgramFiles) {
    $candidate = Join-Path $env:ProgramFiles 'Android/Android Studio/jbr/bin/keytool.exe'
    if (Test-Path $candidate) { $keytoolExe = $candidate }
}
if (-not $keytoolExe) { throw 'keytool not found. Configure Java 17+ or Android Studio JBR.' }

$KeyStore = [IO.Path]::GetFullPath($KeyStore)
$alias = 'guitar-release'
if (-not (Test-Path -LiteralPath $KeyStore)) {
    New-Item -ItemType Directory -Path (Split-Path -Parent $KeyStore) -Force | Out-Null
    Write-Host 'Creating your permanent release key. Enter a private password when keytool asks.'
    & $keytoolExe -genkeypair -v -keystore $KeyStore -storetype PKCS12 -alias $alias -keyalg RSA -keysize 2048 -validity 10000 -dname 'CN=Iskra'
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $KeyStore)) { throw 'Key creation failed.' }
    Write-Host "Back up your key securely: $KeyStore"
}
$secure = Read-Host 'Enter your release key password' -AsSecureString
$ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
try {
    $env:GITARS_KEYSTORE = $KeyStore
    $env:GITARS_KEY_ALIAS = $alias
    $env:GITARS_SIGNING_PASSWORD = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr)
    if ([string]::IsNullOrEmpty($env:GITARS_SIGNING_PASSWORD)) { throw 'Password cannot be empty.' }

    & flutter pub get
    if ($LASTEXITCODE -ne 0) { throw 'Dependency resolution failed.' }
    $buildArgs = @('build', 'apk', '--release')
    if ($LicensedSongApiUrl) { $buildArgs += "--dart-define=LICENSED_SONG_API_URL=$LicensedSongApiUrl" }
    & flutter @buildArgs
    if ($LASTEXITCODE -ne 0) { throw 'Android release build failed.' }

    $apk = Join-Path $PSScriptRoot 'build/app/outputs/flutter-apk/app-release.apk'
    if (-not (Test-Path -LiteralPath $apk)) { throw 'Release APK was not created.' }
    Write-Host "Release APK: $apk"
    Get-FileHash -LiteralPath $apk -Algorithm SHA256 | Format-List
} finally {
    [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr)
    $secure.Dispose()
    Remove-Item Env:GITARS_KEYSTORE, Env:GITARS_KEY_ALIAS, Env:GITARS_SIGNING_PASSWORD -ErrorAction SilentlyContinue
}
