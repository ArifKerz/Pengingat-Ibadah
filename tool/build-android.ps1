param(
    [ValidateSet('debug', 'release')]
    [string]$Mode = 'debug',
    [string]$FlutterSdk = ''
)
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($FlutterSdk)) {
    $localConfig = Join-Path $projectRoot 'android/local.properties'
    if (Test-Path -LiteralPath $localConfig) {
        $sdkLine = Get-Content -LiteralPath $localConfig | Where-Object { $_ -match '^flutter\.sdk=' } | Select-Object -First 1
        if ($sdkLine) { $FlutterSdk = ($sdkLine -replace '^flutter\.sdk=', '').Replace('\\', '\') }
    }
}
if ([string]::IsNullOrWhiteSpace($FlutterSdk)) { throw 'Isi parameter -FlutterSdk dengan lokasi Flutter SDK.' }
$flutterCommand = Join-Path $FlutterSdk 'bin/flutter.bat'
if (-not (Test-Path -LiteralPath $flutterCommand)) { throw 'Flutter SDK tidak ditemukan.' }
$buildTemp = Join-Path $projectRoot '.build-tmp'
New-Item -ItemType Directory -Path $buildTemp -Force | Out-Null
$previousOptions = $env:JAVA_TOOL_OPTIONS
$env:JAVA_TOOL_OPTIONS = ($previousOptions + ' -Djdk.net.unixdomain.tmpdir="' + $buildTemp + '"').Trim()
Push-Location -LiteralPath $projectRoot
try {
    & $flutterCommand pub get
    if ($LASTEXITCODE -ne 0) { throw 'Pengambilan dependency gagal.' }
    & $flutterCommand build apk "--$Mode"
    if ($LASTEXITCODE -ne 0) { throw 'Build APK gagal. Lihat pesan Gradle di atas.' }
} finally {
    Pop-Location
    $env:JAVA_TOOL_OPTIONS = $previousOptions
}
