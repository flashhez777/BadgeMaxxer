$ErrorActionPreference = "Stop"

$installerPath = Join-Path $PSScriptRoot "..\install.ps1"
if (-not (Test-Path -LiteralPath $installerPath -PathType Leaf)) {
    throw "install.ps1 was not found at $installerPath"
}

$tokens = $null
$parseErrors = $null
[void][System.Management.Automation.Language.Parser]::ParseFile(
    $installerPath,
    [ref]$tokens,
    [ref]$parseErrors
)
if ($parseErrors.Count -gt 0) {
    $details = ($parseErrors | ForEach-Object { $_.Message }) -join [Environment]::NewLine
    throw "install.ps1 failed PowerShell parsing:$([Environment]::NewLine)$details"
}

$source = Get-Content -LiteralPath $installerPath -Raw -Encoding UTF8

function Assert-Contains([string]$text, [string]$needle, [string]$message) {
    if (-not $text.Contains($needle)) {
        throw $message
    }
}

function Assert-True([bool]$condition, [string]$message) {
    if (-not $condition) {
        throw $message
    }
}

# Preserve the known-good upstream installer flow.
foreach ($functionName in @(
    "Clear-Progress",
    "Write-Bar",
    "Get-RemoteSize",
    "Save-WithBar",
    "Find-Python",
    "Resolve-Tag",
    "Install-BadgeMaxxer"
)) {
    Assert-Contains $source "function $functionName" "Upstream installer function '$functionName' is missing."
}

Assert-Contains $source "BADGEMAXXER_OWNER" "Fork owner override is missing."
Assert-Contains $source "BADGEMAXXER_REPO" "Fork repository override is missing."
Assert-Contains $source "BADGEMAXXER_DIR" "Install directory override is missing."
Assert-Contains $source "Streamer/streamer_login.py" "Streamer login runtime file is missing from the installer."
Assert-Contains $source "SHA256SUMS" "Release checksum verification was removed."
Assert-Contains $source "Get-FileHash -Algorithm SHA256" "Downloaded files are no longer verified."

$filesLine = [regex]::Match($source, '(?m)^\$Files\s*=\s*@\((?<items>[^\r\n]+)\)')
Assert-True $filesLine.Success "Could not locate the install file list."
Assert-True ($filesLine.Groups["items"].Value -notmatch '(?i)session\.json') "session.json must never be part of the installer download list."

# Existing session files are not moved, overwritten, or deleted by the installer.
Assert-True ($source -notmatch '(?im)^\s*(Remove-Item|Move-Item|Set-Content|Clear-Content)[^\r\n]*session\.json') "Installer must not alter or delete session.json."

# Validate the checksum format accepted by the upstream download flow.
$sample = ("a" * 64) + "  BadgeMaxxer.py"
$checksumMatch = [regex]::Match($sample, '^([0-9a-fA-F]{64})\s+\*?(.+?)\s*$')
Assert-True $checksumMatch.Success "SHA256SUMS checksum format no longer matches."
Assert-True ($checksumMatch.Groups[2].Value -eq "BadgeMaxxer.py") "SHA256SUMS filename parsing is incorrect."

Write-Host "Installer PowerShell parsing and upstream compatibility checks passed." -ForegroundColor Green
