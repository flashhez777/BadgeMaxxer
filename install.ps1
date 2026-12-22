$ErrorActionPreference = "Stop"

$Owner = if (-not [string]::IsNullOrWhiteSpace($env:BADGEMAXXER_OWNER)) { $env:BADGEMAXXER_OWNER.Trim() } else { "flashhez777" }
$Repo = if (-not [string]::IsNullOrWhiteSpace($env:BADGEMAXXER_REPO)) { $env:BADGEMAXXER_REPO.Trim() } else { "BadgeMaxxer" }
$Tag = $env:BADGEMAXXER_TAG
$Dir = if (-not [string]::IsNullOrWhiteSpace($env:BADGEMAXXER_DIR)) { [IO.Path]::GetFullPath($env:BADGEMAXXER_DIR) } else { Join-Path $env:USERPROFILE "BadgeMaxxer" }
$Files = @("BadgeMaxxer.py", "requirements.txt", "lib/secret_store.py", "lib/auto_install.py", "lib/tray.py", "lib/icon.png", "Watcher/stream_watcher.py", "Watcher/watcher_voice.py", "Watcher/watcher_common.py", "Streamer/Streamer.js", "Streamer/package.json", "GameTime/GameTime.py", "GameTime/StandIns.py", "GameTime/StandInsTermux.js", "Server/server.py")
$TotalSteps = 5

function Write-Step([string]$Text) {
    Write-Host "  ..  $Text" -ForegroundColor Yellow
}
function Write-Ok([string]$Text) {
    Write-Host "  ok  $Text" -ForegroundColor Green
}
function Write-Bad([string]$Text) {
    Write-Host "  !!  $Text" -ForegroundColor Red
}
function Write-Info([string]$Text) {
    Write-Host "      $Text" -ForegroundColor DarkGray
}
function Write-Section([int]$Number, [string]$Title) {
    Write-Host ""
    Write-Host "  [$Number/$TotalSteps] $Title" -ForegroundColor Yellow
}
function Write-Header {
    Write-Host ""
    Write-Host "  --------------------------------------------" -ForegroundColor Yellow
    Write-Host "  BadgeMaxxer installer" -ForegroundColor Yellow
    Write-Host "  --------------------------------------------" -ForegroundColor Yellow
}
function Format-Mb([long]$Bytes) {
    return ($Bytes / 1MB).ToString("0.00", [Globalization.CultureInfo]::InvariantCulture)
}

function Test-PythonExecutable {
    param(
        [Parameter(Mandatory = $true)][string]$Exe,
        [string[]]$Pre = @()
    )

    $previousPreference = $ErrorActionPreference
    $hadLastExitCode = $null -ne (Get-Variable -Name LASTEXITCODE -Scope Global -ErrorAction SilentlyContinue)
    $previousLastExitCode = $global:LASTEXITCODE
    try {
        # PowerShell 5.1 can promote native stderr into a terminating error when
        # ErrorActionPreference is Stop. Merge stderr into stdout for this probe.
        $ErrorActionPreference = "Continue"
        $global:LASTEXITCODE = -1
        $probe = "import sys; sys.exit(0 if sys.version_info >= (3, 9) else 1)"
        $null = @(& $Exe @Pre -c $probe 2>&1)
        return ($LASTEXITCODE -eq 0)
    }
    catch {
        return $false
    }
    finally {
        $ErrorActionPreference = $previousPreference
        # A failed candidate must not leak its exit code into its caller.
        if ($hadLastExitCode) {
            $global:LASTEXITCODE = $previousLastExitCode
        }
        else {
            Remove-Variable -Name LASTEXITCODE -Scope Global -ErrorAction SilentlyContinue
        }
    }
}

function Find-Python {
    $candidates = @()

    foreach ($name in @("py", "python", "python3")) {
        $command = Get-Command -Name $name -CommandType Application -ErrorAction SilentlyContinue |
            Select-Object -First 1
        if ($null -eq $command) {
            continue
        }

        $exe = if ($command.Source) { [string]$command.Source } else { [string]$command.Path }
        if ([string]::IsNullOrWhiteSpace($exe)) {
            continue
        }
        # The WindowsApps aliases open the Store instead of running Python.
        if ($exe -match '(?i)[\\/]Microsoft[\\/]WindowsApps[\\/]') {
            continue
        }

        $pre = if ($name -eq "py") { @("-3") } else { @() }
        $candidates += @{ Exe = $exe; Pre = $pre }
    }

    # Winget's Python installer may finish before the new PATH reaches this
    # PowerShell process. Discover the standard per-user and machine locations.
    $installRoots = @()
    if (-not [string]::IsNullOrWhiteSpace($env:LOCALAPPDATA)) {
        $installRoots += Join-Path $env:LOCALAPPDATA "Programs\Python"
    }
    if (-not [string]::IsNullOrWhiteSpace($env:ProgramFiles)) {
        $installRoots += $env:ProgramFiles
    }
    foreach ($root in $installRoots) {
        if (-not (Test-Path -LiteralPath $root -PathType Container)) {
            continue
        }
        $directories = Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -match '^(Python3[0-9]{2}|Python3[0-9]+)$' } |
            Sort-Object -Property Name -Descending
        foreach ($directory in $directories) {
            $pythonExe = Join-Path $directory.FullName "python.exe"
            if (Test-Path -LiteralPath $pythonExe -PathType Leaf) {
                $candidates += @{ Exe = $pythonExe; Pre = @() }
            }
        }
    }

    $seen = @{}
    foreach ($candidate in $candidates) {
        $exe = [string]$candidate.Exe
        $key = $exe.ToLowerInvariant()
        if ($seen.ContainsKey($key)) {
            continue
        }
        $seen[$key] = $true
        $pre = @($candidate.Pre)
        if (Test-PythonExecutable -Exe $exe -Pre $pre) {
            return @{ Exe = $exe; Pre = $pre }
        }
    }
    return $null
}
function Refresh-ProcessPath {
    $machinePath = [Environment]::GetEnvironmentVariable("Path", "Machine")
    $userPath = [Environment]::GetEnvironmentVariable("Path", "User")
    $parts = @()
    foreach ($entry in @($machinePath, $userPath, $env:Path)) {
        foreach ($part in ([string]$entry -split ";")) {
            $value = $part.Trim()
            if ($value -and -not ($parts | Where-Object { $_.Equals($value, [StringComparison]::OrdinalIgnoreCase) })) {
                $parts += $value
            }
        }
    }
    $env:Path = $parts -join ";"

    $ffmpeg = [Environment]::GetEnvironmentVariable("FFMPEG_PATH", "User")
    if (-not [string]::IsNullOrWhiteSpace($ffmpeg)) {
        $env:FFMPEG_PATH = $ffmpeg
    }
}

function Invoke-GitHubJson([string]$Url) {
    $request = [Net.HttpWebRequest]::Create($Url)
    $request.Method = "GET"
    $request.UserAgent = "BadgeMaxxer-installer"
    $request.Accept = "application/vnd.github+json"
    $request.Timeout = 30000
    $response = $null
    $reader = $null
    try {
        $response = $request.GetResponse()
        $reader = [System.IO.StreamReader]::new($response.GetResponseStream())
        $json = $reader.ReadToEnd()
        return (ConvertFrom-Json -InputObject $json)
    }
    finally {
        if ($null -ne $reader) { $reader.Dispose() }
        if ($null -ne $response) { $response.Close() }
    }
}

function Resolve-SourceCommit {
    $sourceRef = if (-not [string]::IsNullOrWhiteSpace($Tag)) { $Tag.Trim() } else { "main" }
    $escapedRef = [Uri]::EscapeDataString($sourceRef)
    $url = "https://api.github.com/repos/$Owner/$Repo/commits/$escapedRef"
    try {
        $commitData = Invoke-GitHubJson -Url $url
    }
    catch {
        throw "Could not resolve '$sourceRef' in $Owner/$Repo ($($_.Exception.GetBaseException().Message)). Check the repository and internet connection."
    }
    $commit = [string]$commitData.sha
    if ($commit -notmatch '^[0-9a-fA-F]{40}$') {
        throw "GitHub returned an invalid source commit for '$sourceRef'."
    }
    return $commit.ToLowerInvariant()
}

function Convert-GitTreeToSizeMap($TreeData) {
    $sizes = @{}
    if ($null -eq $TreeData -or $null -eq $TreeData.tree) {
        return ,$sizes
    }
    foreach ($entry in @($TreeData.tree)) {
        if ($entry.type -eq "blob" -and $null -ne $entry.size) {
            $path = [string]$entry.path
            if (-not [string]::IsNullOrWhiteSpace($path)) {
                $sizes[$path] = [long]$entry.size
            }
        }
    }
    return ,$sizes
}

function Convert-GitTreeToBlobMap($TreeData) {
    $blobs = @{}
    if ($null -eq $TreeData -or $null -eq $TreeData.tree) {
        return ,$blobs
    }
    foreach ($entry in @($TreeData.tree)) {
        if ($entry.type -eq "blob" -and ([string]$entry.sha -match '^[0-9a-fA-F]{40}$')) {
            $path = [string]$entry.path
            if (-not [string]::IsNullOrWhiteSpace($path)) {
                $blobs[$path] = ([string]$entry.sha).ToLowerInvariant()
            }
        }
    }
    return ,$blobs
}

function Get-MissingSourceFiles($FilesToCheck, $BlobMap) {
    $missing = @()
    foreach ($file in $FilesToCheck) {
        if ($null -eq $BlobMap -or -not $BlobMap.ContainsKey([string]$file)) {
            $missing += [string]$file
        }
    }
    return $missing
}

function Get-TotalDownloadSize($FilesToCheck, $Sizes) {
    [long]$total = 0
    foreach ($file in $FilesToCheck) {
        if ($null -eq $Sizes -or -not $Sizes.ContainsKey([string]$file)) {
            return [long]0
        }
        $total += [long]$Sizes[[string]$file]
    }
    return [long]$total
}

function Get-GitBlobSha1([string]$Path) {
    $bytes = [IO.File]::ReadAllBytes($Path)
    $header = [Text.Encoding]::ASCII.GetBytes(("blob $($bytes.Length)" + [char]0))
    $stream = [System.IO.MemoryStream]::new()
    $sha1 = [Security.Cryptography.SHA1]::Create()
    try {
        $stream.Write($header, 0, $header.Length)
        $stream.Write($bytes, 0, $bytes.Length)
        $digest = $sha1.ComputeHash($stream.ToArray())
        return ([BitConverter]::ToString($digest).Replace("-", "").ToLowerInvariant())
    }
    finally {
        $sha1.Dispose()
        $stream.Dispose()
    }
}

function Install-BadgeMaxxer {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $ProgressPreference = "SilentlyContinue"

    Write-Header

    Write-Section 1 "Resolving the fork source"
    $commit = Resolve-SourceCommit
    Write-Ok "Source: $Owner/$Repo @ $($commit.Substring(0, 12))"

    Write-Section 2 "Checking Python"
    $py = Find-Python
    if (-not $py) {
        $wingetCommand = Get-Command -Name "winget" -CommandType Application -ErrorAction SilentlyContinue |
            Select-Object -First 1
        if ($null -ne $wingetCommand) {
            $wingetPath = if ($wingetCommand.Source) { [string]$wingetCommand.Source } else { [string]$wingetCommand.Path }
            Write-Step "Python 3.9 or newer not found; installing Python 3.12 with winget ..."
            $wingetExit = -1
            try {
                # Start-Process isolates winget's stderr from PowerShell's global Stop preference.
                $wingetArguments = "install --exact --id Python.Python.3.12 --silent --accept-package-agreements --accept-source-agreements --disable-interactivity"
                $wingetProcess = Start-Process -FilePath $wingetPath -ArgumentList $wingetArguments -Wait -PassThru -NoNewWindow -ErrorAction Stop
                $wingetExit = [int]$wingetProcess.ExitCode
            }
            catch {
                Write-Info "winget launch failed: $($_.Exception.GetBaseException().Message)"
            }

            Refresh-ProcessPath
            $py = Find-Python
            if (-not $py) {
                throw "Python installation could not be verified (winget exit code $wingetExit). Reopen PowerShell and retry; if Python is still missing, install Python 3.9+ from https://www.python.org/downloads/."
            }
        }
    }
    if (-not $py) {
        throw "Python 3.9 or newer is required, and winget is unavailable. Install Python from https://www.python.org/downloads/, then rerun install.ps1."
    }
    Write-Ok "Python found: $($py.Exe)"

    Write-Section 3 "Downloading and verifying fork files"
    $treeUrl = "https://api.github.com/repos/$Owner/$Repo/git/trees/$commit?recursive=1"
    try {
        $treeData = Invoke-GitHubJson -Url $treeUrl
    }
    catch {
        throw "Could not read the GitHub source tree ($($_.Exception.GetBaseException().Message))."
    }
    if ($treeData.truncated) {
        throw "GitHub returned a truncated repository tree; refusing an incomplete installation."
    }

    $sizeMap = Convert-GitTreeToSizeMap $treeData
    $blobMap = Convert-GitTreeToBlobMap $treeData
    $missingFiles = @(Get-MissingSourceFiles -FilesToCheck $Files -BlobMap $blobMap)
    if ($missingFiles.Count -gt 0) {
        throw "The selected source commit is missing required files: $($missingFiles -join ', ')."
    }
    $totalBytes = Get-TotalDownloadSize -FilesToCheck $Files -Sizes $sizeMap
    if ($totalBytes -le 0) {
        throw "GitHub did not provide complete file-size metadata for this source commit."
    }
    Write-Info "Expected download size: $(Format-Mb $totalBytes) MB"

    foreach ($folder in @("", "Watcher", "lib", "Streamer", "GameTime", "Server")) {
        $path = if ($folder) { Join-Path $Dir $folder } else { $Dir }
        New-Item -ItemType Directory -Force -Path $path | Out-Null
    }

    $completedBytes = [long]0
    $index = 0
    try {
        foreach ($file in $Files) {
            $index++
            $relative = $file.Replace("/", [IO.Path]::DirectorySeparatorChar)
            $target = Join-Path $Dir $relative
            $download = "$target.download"
            New-Item -ItemType Directory -Force -Path (Split-Path -Parent $target) | Out-Null

            $url = "https://raw.githubusercontent.com/$Owner/$Repo/$commit/$file"
            Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $download -TimeoutSec 120 -ErrorAction Stop

            $actual = Get-GitBlobSha1 -Path $download
            $expected = $blobMap[$file]
            if ($actual -ne $expected) {
                throw "Integrity check failed for $file (expected Git object $expected, received $actual)."
            }

            $fileBytes = (Get-Item -LiteralPath $download).Length
            $completedBytes += $fileBytes
            Write-Ok ("{0,2}/{1}  {2}  {3} MB" -f $index, $Files.Count, $file, (Format-Mb $fileBytes))
            Write-Info ("Downloaded {0} MB of {1} MB" -f (Format-Mb $completedBytes), (Format-Mb $totalBytes))
        }
    }
    catch {
        foreach ($file in $Files) {
            $relative = $file.Replace("/", [IO.Path]::DirectorySeparatorChar)
            Remove-Item -LiteralPath ((Join-Path $Dir $relative) + ".download") -Force -ErrorAction SilentlyContinue
        }
        throw "Could not download or verify a source file: $($_.Exception.GetBaseException().Message)"
    }

    foreach ($file in $Files) {
        $relative = $file.Replace("/", [IO.Path]::DirectorySeparatorChar)
        $target = Join-Path $Dir $relative
        Move-Item -LiteralPath "$target.download" -Destination $target -Force
    }
    Write-Ok "$($Files.Count) fork files installed to $Dir"
    Write-Info "Existing session.json and other local account data are not touched."

    Write-Section 4 "Installing Python requirements and runtime tools"
    $runtimeScript = Join-Path $Dir "lib\auto_install.py"
    if (-not (Test-Path -LiteralPath $runtimeScript -PathType Leaf)) {
        throw "The runtime installer was not downloaded: $runtimeScript"
    }
    Write-Step "Automatically installing/checking Python requirements, Node.js, npm and FFmpeg ..."
    & $py.Exe @($py.Pre) $runtimeScript --install-runtime-tools
    $runtimeExit = $LASTEXITCODE
    if ($runtimeExit -ne 0) {
        $runtimeLog = Join-Path ([IO.Path]::GetTempPath()) "BadgeMaxxer\runtime-tools\logs\runtime-install-error.log"
        throw "Automatic runtime setup failed (exit code $runtimeExit). Diagnostic log: $runtimeLog"
    }
    Refresh-ProcessPath
    Write-Ok "Python requirements, Node.js/npm and FFmpeg are ready."

    Write-Section 5 "Starting BadgeMaxxer"
    Set-Location $Dir
    Write-Ok "Launching BadgeMaxxer ..."
    & $py.Exe @($py.Pre) (Join-Path $Dir "BadgeMaxxer.py")
}

if ($env:BADGEMAXXER_TEST_MODE -ne "1") {
    try {
        Install-BadgeMaxxer
    }
    catch {
        Write-Bad $_.Exception.GetBaseException().Message
        Write-Info "No account session files were changed. Correct the reported issue and run the installer again."
    }
}
