<#
.SYNOPSIS
    Builds Coiny Android APK, Windows Release, and Web Production packages against
    a deployed HTTPS backend URL using compile-time --dart-define variables.

.EXAMPLE
    .\scripts\build_releases.ps1 `
        -ApiBaseUrl "https://coiny-backend.onrender.com" `
        -GoogleWebClientId "your-web-id.apps.googleusercontent.com" `
        -GoogleWindowsClientId "your-windows-id.apps.googleusercontent.com"
#>
param(
    [Parameter(Mandatory = $true)]
    [string]$ApiBaseUrl,

    [string]$GoogleWebClientId = "",
    [string]$GoogleWindowsClientId = "",
    [int]$TimeoutSeconds = 35,
    [ValidateSet("all", "android", "windows", "web")]
    [string]$Target = "all"
)

$ErrorActionPreference = "Stop"

$trimmedUrl = $ApiBaseUrl.Trim().TrimEnd("/")
if (-not $trimmedUrl.StartsWith("https://")) {
    throw "Production release builds require an HTTPS backend URL (got '$trimmedUrl')."
}
$uri = [System.Uri]$trimmedUrl
if ($uri.Host -in @("localhost", "127.0.0.1", "::1")) {
    throw "Production release builds cannot point to localhost ($($uri.Host))."
}

$commonDefines = @(
    "--dart-define=COINY_API_BASE_URL=$trimmedUrl",
    "--dart-define=COINY_API_TIMEOUT_SECONDS=$TimeoutSeconds"
)

if ($Target -in @("all", "android")) {
    Write-Host "`n=== Building Android Release APK ===" -ForegroundColor Cyan
    $args = @("build", "apk", "--release") + $commonDefines
    if ($GoogleWebClientId.Trim()) {
        $args += "--dart-define=COINY_GOOGLE_WEB_CLIENT_ID=$($GoogleWebClientId.Trim())"
    }
    & flutter @args
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

if ($Target -in @("all", "windows")) {
    Write-Host "`n=== Building Windows Release Application ===" -ForegroundColor Cyan
    $args = @("build", "windows", "--release") + $commonDefines
    if ($GoogleWindowsClientId.Trim()) {
        $args += "--dart-define=COINY_GOOGLE_WINDOWS_CLIENT_ID=$($GoogleWindowsClientId.Trim())"
    }
    & flutter @args
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

if ($Target -in @("all", "web")) {
    Write-Host "`n=== Building Web Production Release ===" -ForegroundColor Cyan
    $args = @("build", "web", "--release") + $commonDefines
    if ($GoogleWebClientId.Trim()) {
        $args += "--dart-define=COINY_GOOGLE_WEB_CLIENT_ID=$($GoogleWebClientId.Trim())"
    }
    & flutter @args
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

Write-Host "`nRelease build(s) completed cleanly for $trimmedUrl." -ForegroundColor Green
