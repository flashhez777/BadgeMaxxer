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

# The installer must install the fork's actual source tree, not the upstream release.
Assert-Contains $source "flashhez777" "The Windows installer must default to this fork."
Assert-Contains $source "function Resolve-SourceCommit" "Immutable source commit resolution is missing."
Assert-Contains $source "function Test-PythonExecutable" "Robust Python executable probing is missing."
Assert-Contains $source "Start-Process -FilePath $wingetPath" "Python setup must isolate winget from PowerShell native stderr handling."
Assert-Contains $source "WindowsApps" "The Python Store execution alias must be skipped."
Assert-Contains $source "function Convert-GitTreeToBlobMap" "Git tree blob verification metadata is missing."
Assert-Contains $source "function Get-GitBlobSha1" "Git object integrity verification is missing."
Assert-Contains $source "function Test-Interactive" "Original installer interactive detection is missing."
Assert-Contains $source "function Write-Bar" "Original installer download progress implementation is missing."
Assert-Contains $source "function Save-WithBar" "Original installer streaming download implementation is missing."
Assert-Contains $source "function Save-SourceFile" "Reliable streamed download implementation is missing."
Assert-Contains $source "--install-runtime-tools" "The Windows installer must automatically install Node.js/npm and FFmpeg."
Assert-Contains $source "runtime-install-error.log" "Runtime setup failures must point to a diagnostic log."
Assert-Contains $source "BADGEMAXXER_TEST_MODE" "Installer test-mode guard is missing."
Assert-True ($source -notmatch '(?i)\bdavey\b') "The retired Watcher dependency must not be installed by the fork installer."
Assert-True ($source -notmatch '(?i)Streamer/streamer_login\.py') "The installer must not distribute the retired streamer login helper."

# Load functions and installer constants without executing network or installation code.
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

Assert-Equal $Owner "flashhez777" "The installer owner must default to the fork."
Assert-Equal $Repo "BadgeMaxxer" "The installer repository must default to the fork."
Assert-Equal $Files.Count 15 "The installer manifest must include all 15 current fork runtime files."
Assert-True ($source -notmatch '(?i)Bot/(launch\.py|bot\.mjs|package\.json|README\.md)') "The Windows installer must not ship a Discord bot runtime."

# Python checks must tolerate normal stderr and detect a failed or unavailable executable.
$fakePythonOk = Join-Path ([IO.Path]::GetTempPath()) ("badgemaxxer-python-ok-" + [Guid]::NewGuid().ToString("N") + ".cmd")
$fakePythonFail = Join-Path ([IO.Path]::GetTempPath()) ("badgemaxxer-python-fail-" + [Guid]::NewGuid().ToString("N") + ".cmd")
try {
    [IO.File]::WriteAllText($fakePythonOk, "@echo off" + [Environment]::NewLine + "exit /b 0" + [Environment]::NewLine, [Text.Encoding]::ASCII)
    [IO.File]::WriteAllText($fakePythonFail, "@echo off" + [Environment]::NewLine + "echo simulated python error 1>&2" + [Environment]::NewLine + "exit /b 1" + [Environment]::NewLine, [Text.Encoding]::ASCII)
    $global:LASTEXITCODE = 37
    Assert-True (Test-PythonExecutable -Exe $fakePythonOk -Pre @()) "Python probe must accept a working executable."
    Assert-Equal $global:LASTEXITCODE 37 "Successful Python probing must preserve the caller's exit code."
    Assert-True (-not (Test-PythonExecutable -Exe $fakePythonFail -Pre @())) "Python probe must reject a failing executable without terminating the installer."
    Assert-Equal $global:LASTEXITCODE 37 "Failed Python probing must preserve the caller's exit code."
}
finally {
    Remove-Item -LiteralPath $fakePythonOk, $fakePythonFail -Force -ErrorAction SilentlyContinue
}

# Step 3 download path: stream a local fixture into the staging file and verify its Git blob.
$sourceFixture = Join-Path ([IO.Path]::GetTempPath()) ("badgemaxxer-source-fixture-" + [Guid]::NewGuid().ToString("N") + ".bin")
$downloadFixture = Join-Path ([IO.Path]::GetTempPath()) ("badgemaxxer-download-fixture-" + [Guid]::NewGuid().ToString("N") + ".bin")
try {
    [IO.File]::WriteAllBytes($sourceFixture, [byte[]](0, 1, 2, 3, 10, 13, 255, 65, 66, 67))
    $sourceUri = ([Uri]$sourceFixture).AbsoluteUri
    $downloadedBytes = Save-SourceFile -Url $sourceUri -Path $downloadFixture
    Assert-Equal $downloadedBytes 10 "Streamed download returned the wrong byte count."
    Assert-Equal (Get-GitBlobSha1 -Path $downloadFixture) (Get-GitBlobSha1 -Path $sourceFixture) "Streamed download changed source bytes."
}
finally {
    Remove-Item -LiteralPath $sourceFixture, $downloadFixture -Force -ErrorAction SilentlyContinue
}

# Git tree metadata includes immutable blob IDs and exact byte sizes, but ignores folders.
$sampleTree = ConvertFrom-Json '{"tree":[{"path":"BadgeMaxxer.py","type":"blob","size":1024,"sha":"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"},{"path":"lib/auto_install.py","type":"blob","size":2048,"sha":"bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"},{"path":"lib","type":"tree"}]}'
$sizes = Convert-GitTreeToSizeMap $sampleTree
$blobs = Convert-GitTreeToBlobMap $sampleTree
Assert-Equal $sizes["BadgeMaxxer.py"] 1024 "Git tree parser returned the wrong Python file size."
Assert-Equal $sizes["lib/auto_install.py"] 2048 "Git tree parser returned the wrong helper file size."
Assert-Equal $blobs["BadgeMaxxer.py"] ("a" * 40) "Git tree parser returned the wrong Git blob ID."
Assert-True (-not $sizes.ContainsKey("lib")) "Git tree parser must not treat a directory as a downloadable file."
Assert-True (-not $blobs.ContainsKey("lib")) "Git blob map must not treat a directory as a downloadable file."

$total = Get-TotalDownloadSize -Files @("BadgeMaxxer.py", "lib/auto_install.py") -Sizes $sizes
Assert-Equal $total 3072 "Download-size aggregation is incorrect."
$incompleteTotal = Get-TotalDownloadSize -Files @("BadgeMaxxer.py", "missing.py") -Sizes $sizes
Assert-Equal $incompleteTotal 0 "An incomplete size map must not be reported as a complete package size."

$missing = @(Get-MissingSourceFiles -Files @("BadgeMaxxer.py", "missing.py") -BlobMap $blobs)
Assert-Equal $missing.Count 1 "Source preflight did not report the missing file."
Assert-Equal $missing[0] "missing.py" "Source preflight reported the wrong missing file."

# Verify the exact Git blob hashing algorithm against a known object ID.
$tempFile = Join-Path ([IO.Path]::GetTempPath()) ("badgemaxxer-git-hash-" + [Guid]::NewGuid().ToString("N"))
try {
    [IO.File]::WriteAllBytes($tempFile, [byte[]](104, 101, 108, 108, 111, 10))
    Assert-Equal (Get-GitBlobSha1 -Path $tempFile) "ce013625030ba8dba906f756967f9e9ca394464a" "Git blob SHA-1 verification is incorrect."
}
finally {
    Remove-Item -LiteralPath $tempFile -Force -ErrorAction SilentlyContinue
}

# Preserve the known session.json data-safety contract.
Assert-True ($source -notmatch '(?im)^\s*(Remove-Item|Move-Item|Set-Content|Clear-Content)[^\r\n]*session\.json') "Installer must not alter or delete session.json."

Write-Host "Installer PowerShell parser, fork source integrity, Python detection, automatic runtime setup, and session-safety tests passed." -ForegroundColor Green
$global:LASTEXITCODE = 0
