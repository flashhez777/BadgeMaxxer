$ErrorActionPreference = "Stop"
$previousTestMode = $env:BADGEMAXXER_TEST_MODE
$env:BADGEMAXXER_TEST_MODE = "1"
. (Join-Path $PSScriptRoot "..\install.ps1")

function Assert-Equal($actual, $expected, [string]$message) {
    if ($actual -ne $expected) { throw "$message (expected '$expected', got '$actual')" }
}
function Assert-True([bool]$condition, [string]$message) {
    if (-not $condition) { throw $message }
}

$root = Join-Path ([IO.Path]::GetTempPath()) ("badgemaxxer-installer-test-" + [Guid]::NewGuid().ToString("N"))
try {
    New-Item -ItemType Directory -Force -Path $root | Out-Null

    $hello = Join-Path $root "hello.txt"
    [IO.File]::WriteAllBytes($hello, [Text.Encoding]::UTF8.GetBytes("hello"))
    Assert-Equal (Get-GitBlobSha1 $hello) "b6fc4c620b67d95f953a5c1c1230aaab5db5a1b0" "Git blob hash is incorrect"

    $parsed = Parse-Sha256Line (("a" * 64) + "  BadgeMaxxer.py")
    Assert-Equal $parsed.Hash ("a" * 64) "SHA256SUMS hash parsing failed"
    Assert-Equal $parsed.File "BadgeMaxxer.py" "SHA256SUMS path parsing failed"
    Assert-True ($null -eq (Parse-Sha256Line "not a checksum")) "Invalid checksum line was accepted"

    $existingDir = Join-Path $root "existing"
    $sourceDir = Join-Path $root "source"
    New-Item -ItemType Directory -Force -Path $existingDir, $sourceDir | Out-Null
    $existingSession = Join-Path $existingDir "session.json"
    $sourceSession = Join-Path $sourceDir "session.json"
    Set-Content -LiteralPath $existingSession -Value '{"token":"dpapi1:existing-discord","github_token":"dpapi1:existing-github"}' -Encoding UTF8
    Set-Content -LiteralPath $sourceSession -Value '{"token":"dpapi1:other-discord","github_token":"dpapi1:other-github"}' -Encoding UTF8

    $kept = Preserve-SessionState -InstallDirectory $existingDir -CandidatePaths @($sourceSession)
    Assert-Equal $kept ([IO.Path]::GetFullPath($existingSession)) "Existing session path was not returned"
    $keptState = Get-Content -LiteralPath $existingSession -Raw | ConvertFrom-Json
    Assert-Equal $keptState.token "dpapi1:existing-discord" "Existing Discord token was overwritten"
    Assert-Equal $keptState.github_token "dpapi1:existing-github" "Existing GitHub authorization was overwritten"

    $migratedDir = Join-Path $root "migrated"
    New-Item -ItemType Directory -Force -Path $migratedDir | Out-Null
    $migrated = Preserve-SessionState -InstallDirectory $migratedDir -CandidatePaths @($sourceSession)
    Assert-Equal $migrated ([IO.Path]::GetFullPath((Join-Path $migratedDir "session.json"))) "Existing session was not migrated"
    $migratedState = Get-Content -LiteralPath $migrated -Raw | ConvertFrom-Json
    Assert-Equal $migratedState.token "dpapi1:other-discord" "Migrated Discord token changed"
    Assert-Equal $migratedState.github_token "dpapi1:other-github" "Migrated GitHub authorization changed"

    $githubOnly = Join-Path $root "github-only.json"
    Set-Content -LiteralPath $githubOnly -Value '{"github_user":"saved-user","github_token":"dpapi1:saved-github"}' -Encoding UTF8
    Assert-True (Test-SessionStateFile $githubOnly) "GitHub-only saved session was not recognized"
    $githubOnlyDir = Join-Path $root "github-only-migrated"
    New-Item -ItemType Directory -Force -Path $githubOnlyDir | Out-Null
    $githubOnlyCopy = Preserve-SessionState -InstallDirectory $githubOnlyDir -CandidatePaths @($githubOnly)
    Assert-True (Test-SessionStateFile $githubOnlyCopy) "GitHub-only authorization was not migrated"

    # Running the installer from a checkout updates that checkout, not a second hidden install.
    $localCheckout = Join-Path $root "local-checkout"
    New-Item -ItemType Directory -Force -Path $localCheckout | Out-Null
    Set-Content -LiteralPath (Join-Path $localCheckout "BadgeMaxxer.py") -Value "# checkout marker"
    $previousLocation = Get-Location
    $previousDir = $env:BADGEMAXXER_DIR
    $env:BADGEMAXXER_DIR = $null
    try {
        Push-Location $localCheckout
        Assert-Equal (Resolve-InstallDirectory) ([IO.Path]::GetFullPath($localCheckout)) "Local checkout directory was not selected"
    } finally {
        Pop-Location
        $env:BADGEMAXXER_DIR = $previousDir
    }

    $badDir = Join-Path $root "bad"
    $badSource = Join-Path $root "broken-session.json"
    New-Item -ItemType Directory -Force -Path $badDir | Out-Null
    Set-Content -LiteralPath $badSource -Value '{"token":' -Encoding UTF8
    $notCopied = Preserve-SessionState -InstallDirectory $badDir -CandidatePaths @($badSource)
    Assert-True ($null -eq $notCopied) "Malformed session was copied"
    Assert-True (Test-Path -LiteralPath $badSource) "Malformed source was deleted"

    $previousDir = $env:BADGEMAXXER_DIR
    $env:BADGEMAXXER_DIR = Join-Path $root "custom-install"
    try {
        Assert-Equal (Resolve-InstallDirectory) ([IO.Path]::GetFullPath($env:BADGEMAXXER_DIR)) "Custom install directory was ignored"
    } finally {
        $env:BADGEMAXXER_DIR = $previousDir
    }

    Write-Host "All installer state and integrity tests passed." -ForegroundColor Green
} finally {
    Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue
    $env:BADGEMAXXER_TEST_MODE = $previousTestMode
}
