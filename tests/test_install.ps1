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

function Assert-Equal($actual, $expected, [string]$message) {
    if ($actual -ne $expected) {
        throw "$message (expected '$expected', got '$actual')"
    }
}

# The release contains the core application and requirements file. No bot runtime is shipped.
# The retired fork-only streamer login helper is not distributed.
Assert-True ($source -notmatch '(?i)Streamer/streamer_login\.py') "The installer must not distribute the retired user-account streamer login helper."
Assert-Contains $source "requirements.txt" "The root requirements file is missing from the release list."
Assert-Contains $source "function Convert-GitTreeToSizeMap" "GitHub tree size parsing is missing."
Assert-Contains $source "function Get-TotalDownloadSize" "Complete download-size calculation is missing."
Assert-Contains $source "function Get-RemoteSizes" "GitHub release tree size lookup is missing."
Assert-Contains $source "function Get-MissingReleaseFiles" "Release checksum preflight validation is missing."
Assert-Contains $source "BADGEMAXXER_TEST_MODE" "Installer test-mode guard is missing."

# Load functions and installer constants without executing the network installer.
$previousTestMode = $env:BADGEMAXXER_TEST_MODE
try {
    $env:BADGEMAXXER_TEST_MODE = "1"
    . $installerPath
}
finally {
    if ($null -eq $previousTestMode) {
        Remove-Item Env:\BADGEMAXXER_TEST_MODE -ErrorAction SilentlyContinue
    } else {
        $env:BADGEMAXXER_TEST_MODE = $previousTestMode
    }
}

Assert-Equal $Files.Count 15 "The release installer file list must include the core application and requirements, without a Discord bot runtime."
Assert-True ($source -notmatch '(?i)Bot/(launch\.py|bot\.mjs|package\.json|README\.md)') "The Windows installer must not ship a Discord bot runtime."

# Tree metadata includes exact byte sizes for blobs and ignores folders.
$sampleTree = ConvertFrom-Json '{"tree":[{"path":"BadgeMaxxer.py","type":"blob","size":1024},{"path":"Streamer/Streamer.js","type":"blob","size":2048},{"path":"Streamer","type":"tree"}]}'
$sizes = Convert-GitTreeToSizeMap $sampleTree
Assert-Equal $sizes["BadgeMaxxer.py"] 1024 "Git tree parser returned the wrong Python file size."
Assert-Equal $sizes["Streamer/Streamer.js"] 2048 "Git tree parser returned the wrong JavaScript file size."
Assert-True (-not $sizes.ContainsKey("Streamer")) "Git tree parser must not treat a directory as a downloadable file."

$total = Get-TotalDownloadSize -Files @("BadgeMaxxer.py", "Streamer/Streamer.js") -Sizes $sizes
Assert-Equal $total 3072 "Download-size aggregation is incorrect."
$incompleteTotal = Get-TotalDownloadSize -Files @("BadgeMaxxer.py", "missing.py") -Sizes $sizes
Assert-Equal $incompleteTotal 0 "An incomplete size map must not be reported as a complete package size."

# A missing release checksum must be caught before the download loop.
$expected = @{ "BadgeMaxxer.py" = ("a" * 64) }
$missing = @(Get-MissingReleaseFiles -Files @("BadgeMaxxer.py", "Streamer/Streamer.js") -Expected $expected)
Assert-Equal $missing.Count 1 "Checksum preflight did not report the missing release file."
Assert-Equal $missing[0] "Streamer/Streamer.js" "Checksum preflight reported the wrong missing file."

# Preserve the known session.json data-safety contract.
Assert-True ($source -notmatch '(?im)^\s*(Remove-Item|Move-Item|Set-Content|Clear-Content)[^\r\n]*session\.json') "Installer must not alter or delete session.json."

Write-Host "Installer PowerShell parser, release manifest, download-size, and session-safety tests passed." -ForegroundColor Green
