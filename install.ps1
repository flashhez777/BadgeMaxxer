$ErrorActionPreference = "Stop"

$Owner = if (-not [string]::IsNullOrWhiteSpace($env:BADGEMAXXER_OWNER)) { $env:BADGEMAXXER_OWNER.Trim() } else { "flashhez777" }
$Repo = if (-not [string]::IsNullOrWhiteSpace($env:BADGEMAXXER_REPO)) { $env:BADGEMAXXER_REPO.Trim() } else { "BadgeMaxxer" }
$Tag = $env:BADGEMAXXER_TAG
$Dir = if (-not [string]::IsNullOrWhiteSpace($env:BADGEMAXXER_DIR)) { [IO.Path]::GetFullPath($env:BADGEMAXXER_DIR) } else { Join-Path $env:USERPROFILE "BadgeMaxxer" }
$Files = @("BadgeMaxxer.py", "requirements.txt", "lib/secret_store.py", "lib/auto_install.py", "lib/tray.py", "lib/icon.png", "Watcher/stream_watcher.py", "Watcher/watcher_voice.py", "Watcher/watcher_common.py", "Streamer/Streamer.js", "Streamer/package.json", "GameTime/GameTime.py", "GameTime/StandIns.py", "GameTime/StandInsTermux.js", "Server/server.py")
$TotalSteps = 5

$script:Pending = $false
$script:BarTop = 0

function Clear-Progress {
    if ($script:Pending) {
        try {
            $width = [Math]::Max(10, $Host.UI.RawUI.WindowSize.Width - 1)
            [Console]::SetCursorPosition(0, $script:BarTop)
            Write-Host (" " * $width) -NoNewline
            [Console]::SetCursorPosition(0, $script:BarTop + 1)
            Write-Host (" " * $width) -NoNewline
            [Console]::SetCursorPosition(0, $script:BarTop)
        }
        catch {
            # Console resizing and redirected output must never stop installation.
        }
        $script:Pending = $false
    }
}
function Write-Step([string]$Text) {
    Clear-Progress
    Write-Host "  .." -NoNewline -ForegroundColor DarkGray
    Write-Host "  $Text" -ForegroundColor Yellow
}
function Write-Ok([string]$Text) {
    Clear-Progress
    Write-Host "  ok" -NoNewline -ForegroundColor Green
    Write-Host "  $Text" -ForegroundColor Green
}
function Write-Bad([string]$Text) {
    Clear-Progress
    Write-Host "  !!" -NoNewline -ForegroundColor Red
    Write-Host "  $Text" -ForegroundColor Red
}
function Write-Info([string]$Text) {
    Clear-Progress
    Write-Host "      $Text" -ForegroundColor DarkGray
}
function Write-Rule {
    Write-Host "  --------------------------------------------" -ForegroundColor Yellow
}
function Write-Header {
    Write-Host ""
    Write-Rule
    Write-Host "  BadgeMaxxer installer" -ForegroundColor Yellow
    Write-Rule
}
function Write-Section([int]$Number, [string]$Title) {
    Clear-Progress
    Write-Host ""
    Write-Host "  [$Number/$TotalSteps] " -NoNewline -ForegroundColor Yellow
    Write-Host $Title -ForegroundColor White
}
function Write-FileOk([int]$Index, [int]$Count, [string]$Name, [string]$Hash) {
    Clear-Progress
    Write-Host "  ok" -NoNewline -ForegroundColor Green
    Write-Host ("  {0,2}/{1}  " -f $Index, $Count) -NoNewline -ForegroundColor DarkGray
    Write-Host ("{0,-28} " -f $Name) -NoNewline
    Write-Host "git $Hash..." -ForegroundColor DarkGray
}

$script:Utf = $true
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch { $script:Utf = $false }
if ($script:Utf) {
    $script:Frames = @(0x280B, 0x2819, 0x2839, 0x2838, 0x283C, 0x2834, 0x2826, 0x2827, 0x2807, 0x280F) | ForEach-Object { [string][char]$_ }
    $script:Fill = [string][char]0x2588
    $script:Empty = [string][char]0x2591
}
else {
    $script:Frames = @("|", "/", "-", "\")
    $script:Fill = "#"
    $script:Empty = "-"
}
$script:Frame = 0

function Test-Interactive {
    try { return ($Host.Name -eq "ConsoleHost" -and -not [Console]::IsOutputRedirected) }
    catch { return $false }
}
function Set-Cursor([bool]$Visible) {
    try { [Console]::CursorVisible = $Visible } catch { }
}
function Format-Size([long]$Bytes) {
    if ($Bytes -lt 1MB) { return ([Math]::Round($Bytes / 1KB)).ToString("0", [Globalization.CultureInfo]::InvariantCulture) + " KB" }
    return ($Bytes / 1MB).ToString("0.0", [Globalization.CultureInfo]::InvariantCulture) + " MB"
}
function Format-Mb([long]$Bytes) {
    return ($Bytes / 1MB).ToString("0.00", [Globalization.CultureInfo]::InvariantCulture)
}

function Write-Bar([long]$Done, [long]$Total, [string]$Name, [int]$Index, [int]$Count) {
    try {
        $width = 80
        try { $width = [Math]::Max(20, $Host.UI.RawUI.WindowSize.Width) } catch { }
        if ($script:Frames.Count -eq 0) { return }
        $spin = $script:Frames[$script:Frame % $script:Frames.Count]
        $script:Frame++
        if ($Index -gt $Count) { $Index = $Count }
        if ([string]::IsNullOrWhiteSpace($Name)) { $Name = "files" }
        $countText = "$Index/$Count"
        $room = $width - 4 - 9 - 5 - $countText.Length - 1
        if ($room -lt 1) { $Name = "" }
        elseif ($Name.Length -gt $room) { $Name = $Name.Substring(0, $room) }
        $line1 = "Fetching $Name.... $countText"

        if ($Total -gt 0) {
            $safeDone = [Math]::Min([Math]::Max(0, $Done), $Total)
            $pct = [int][Math]::Floor($safeDone * 100.0 / $Total)
            $right = "  " + ("{0,3}%" -f $pct) + "  " + (Format-Size $safeDone) + " / " + (Format-Size $Total)
        }
        else {
            $pct = [Math]::Min(100, [int][Math]::Floor(($Index - 1) * 100.0 / [Math]::Max(1, $Count)))
            $right = "  " + ("{0,3}%" -f $pct) + "  " + (Format-Size $Done)
        }

        $barW = [Math]::Max(10, $width - 4 - $right.Length - 2)
        $filled = [Math]::Min($barW, [Math]::Max(0, [int][Math]::Floor($pct * $barW / 100.0)))
        $barA = $script:Fill * $filled
        $barC = $script:Empty * ($barW - $filled)
        $pad = " " * [Math]::Max(0, $width - 1 - (4 + $line1.Length))

        if ($script:Pending) { [Console]::SetCursorPosition(0, $script:BarTop) }
        Write-Host "  $spin " -NoNewline -ForegroundColor Yellow
        Write-Host ($line1 + $pad) -NoNewline
        if ($script:Pending) { [Console]::SetCursorPosition(0, $script:BarTop + 1) }
        else { Write-Host "" }
        Write-Host "    " -NoNewline
        Write-Host $barA -NoNewline -ForegroundColor Yellow
        Write-Host $barC -NoNewline -ForegroundColor DarkGray
        $rowPad = " " * [Math]::Max(0, $width - 1 - (4 + $barW + $right.Length))
        Write-Host ($right + $rowPad) -NoNewline -ForegroundColor DarkGray
        $script:BarTop = [Console]::CursorTop - 1
        $script:Pending = $true
    }
    catch {
        # Progress rendering is cosmetic and must not interrupt a download.
        $script:Pending = $false
    }
}

function Get-RemoteSize([string]$Url) {
    foreach ($method in @("HEAD", "GET")) {
        $request = $null
        $response = $null
        try {
            $request = [Net.HttpWebRequest]::Create($Url)
            $request.Method = $method
            $request.UserAgent = "BadgeMaxxer-installer"
            $request.Timeout = 15000
            $response = $request.GetResponse()
            $length = [long]$response.ContentLength
            if ($length -gt 0) { return $length }
        }
        catch {
            # Content-Length is optional; the Git tree remains authoritative.
        }
        finally {
            if ($null -ne $response) { $response.Close() }
            if ($null -ne $request -and $method -eq "GET") { $request.Abort() }
        }
    }
    return [long]0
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
    $fileStream = $null
    $sha1 = $null
    try {
        $fileStream = [IO.File]::Open($Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read)
        $header = [Text.Encoding]::ASCII.GetBytes(("blob " + $fileStream.Length + [char]0))
        $sha1 = [Security.Cryptography.SHA1]::Create()
        [void]$sha1.TransformBlock($header, 0, $header.Length, $header, 0)
        $buffer = New-Object byte[] 65536
        while (($read = $fileStream.Read($buffer, 0, $buffer.Length)) -gt 0) {
            [void]$sha1.TransformBlock($buffer, 0, $read, $buffer, 0)
        }
        [void]$sha1.TransformFinalBlock([byte[]]@(), 0, 0)
        return ([BitConverter]::ToString($sha1.Hash).Replace("-", "").ToLowerInvariant())
    }
    finally {
        if ($null -ne $fileStream) { $fileStream.Dispose() }
        if ($null -ne $sha1) { $sha1.Dispose() }
    }
}

function Save-SourceFile {
    param(
        [Parameter(Mandatory = $true)][string]$Url,
        [Parameter(Mandatory = $true)][string]$Path,
        [switch]$ShowProgress,
        [long]$DoneBefore = 0,
        [long]$Total = 0,
        [string]$Name = "file",
        [int]$Index = 1,
        [int]$Count = 1
    )

    $request = $null
    $response = $null
    $inputStream = $null
    $outputStream = $null
    [long]$written = 0
    try {
        $request = [Net.WebRequest]::Create($Url)
        if ($request -is [Net.HttpWebRequest]) {
            $request.Method = "GET"
            $request.UserAgent = "BadgeMaxxer-installer"
            $request.Timeout = 60000
            $request.ReadWriteTimeout = 120000
            $request.KeepAlive = $false
            $request.AutomaticDecompression = [Net.DecompressionMethods]::GZip -bor [Net.DecompressionMethods]::Deflate
        }

        if ($ShowProgress) { Write-Bar $DoneBefore $Total $Name $Index $Count }
        $response = $request.GetResponse()
        $inputStream = $response.GetResponseStream()
        if ($null -eq $inputStream) { throw "The source server returned an empty response stream." }

        $parent = Split-Path -Parent $Path
        if ($parent -and -not (Test-Path -LiteralPath $parent -PathType Container)) {
            New-Item -ItemType Directory -Force -Path $parent | Out-Null
        }
        $outputStream = [IO.File]::Open($Path, [IO.FileMode]::Create, [IO.FileAccess]::Write, [IO.FileShare]::None)

        $buffer = New-Object byte[] 65536
        $watch = [Diagnostics.Stopwatch]::StartNew()
        while (($read = $inputStream.Read($buffer, 0, $buffer.Length)) -gt 0) {
            $outputStream.Write($buffer, 0, $read)
            $written += $read
            if ($ShowProgress -and $watch.ElapsedMilliseconds -ge 100) {
                Write-Bar ($DoneBefore + $written) $Total $Name $Index $Count
                $watch.Restart()
            }
        }
        if ($ShowProgress) { Write-Bar ($DoneBefore + $written) $Total $Name $Index $Count }
        return [long]$written
    }
    finally {
        if ($null -ne $outputStream) { $outputStream.Dispose() }
        if ($null -ne $inputStream) { $inputStream.Dispose() }
        if ($null -ne $response) { $response.Close() }
        if ($null -ne $request -and $request -is [Net.HttpWebRequest]) { $request.Abort() }
    }
}

function Save-WithBar {
    param(
        [string]$Url,
        [string]$Path,
        [long]$DoneBefore,
        [long]$Total,
        [string]$Name,
        [int]$Index,
        [int]$Count
    )
    return Save-SourceFile -Url $Url -Path $Path -ShowProgress -DoneBefore $DoneBefore -Total $Total -Name $Name -Index $Index -Count $Count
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
    $treeUrl = "https://api.github.com/repos/$Owner/$Repo/git/trees/$commit" + "?recursive=1"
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

    # The Git tree supplies expected sizes and immutable blob hashes. When a
    # size is absent, continue using the blob hash and report transferred MB.
    $totalBytes = Get-TotalDownloadSize -FilesToCheck $Files -Sizes $sizeMap
    if ($totalBytes -gt 0) {
        Write-Info "Expected download size: $(Format-Mb $totalBytes) MB"
    }
    else {
        $totalBytes = [long]0
        Write-Info "Download size unavailable; showing transferred MB."
    }

    try {
        New-Item -ItemType Directory -Force -Path $Dir | Out-Null
        foreach ($file in $Files) {
            $relative = $file.Replace("/", [IO.Path]::DirectorySeparatorChar)
            $parent = Split-Path -Parent (Join-Path $Dir $relative)
            if ($parent) { New-Item -ItemType Directory -Force -Path $parent | Out-Null }
        }
    }
    catch {
        throw "Could not prepare the installation folder '$Dir': $($_.Exception.GetBaseException().Message)"
    }

    $interactive = Test-Interactive
    [long]$doneBytes = 0
    $index = 0
    if ($interactive) { Set-Cursor $false }

    try {
        foreach ($file in $Files) {
            $index++
            $relative = $file.Replace("/", [IO.Path]::DirectorySeparatorChar)
            $target = Join-Path $Dir $relative
            $temp = "$target.download"
            $url = "https://raw.githubusercontent.com/$Owner/$Repo/$commit/$file"
            $expectedBlob = [string]$blobMap[$file]
            $expectedSize = [long]0
            if ($sizeMap.ContainsKey($file)) {
                $expectedSize = [long]$sizeMap[$file]
            }

            $downloaded = $false
            $lastFailure = "download did not complete"
            for ($attempt = 1; $attempt -le 3; $attempt++) {
                try {
                    Remove-Item -LiteralPath $temp -Force -ErrorAction SilentlyContinue
                    if ($interactive) {
                        $received = Save-WithBar -Url $url -Path $temp -DoneBefore $doneBytes -Total $totalBytes -Name $file -Index $index -Count $Files.Count
                    }
                    else {
                        $received = Save-SourceFile -Url $url -Path $temp
                    }

                    if (-not (Test-Path -LiteralPath $temp -PathType Leaf)) {
                        throw "The download did not create its staging file."
                    }

                    $actualSize = [long](Get-Item -LiteralPath $temp).Length
                    if ($received -ne $actualSize) {
                        throw "The streamed byte count did not match the saved file size."
                    }
                    if ($expectedSize -gt 0 -and $actualSize -ne $expectedSize) {
                        throw "download size mismatch (expected $expectedSize bytes, received $actualSize bytes)"
                    }

                    $actualBlob = Get-GitBlobSha1 -Path $temp
                    if ($actualBlob -ne $expectedBlob) {
                        throw "Git blob mismatch (expected $expectedBlob, received $actualBlob)"
                    }

                    $downloaded = $true
                    break
                }
                catch {
                    $lastFailure = $_.Exception.GetBaseException().Message
                    Remove-Item -LiteralPath $temp -Force -ErrorAction SilentlyContinue
                    if ($attempt -lt 3) {
                        if ($interactive) { Clear-Progress }
                        Write-Info "$file failed on attempt $attempt/3: $lastFailure. Retrying ..."
                        Start-Sleep -Seconds $attempt
                    }
                }
            }

            if (-not $downloaded) {
                throw "Could not install $file after 3 attempts: $lastFailure"
            }

            $fileBytes = [long](Get-Item -LiteralPath $temp).Length
            $doneBytes += $fileBytes
            Write-FileOk $index $Files.Count $file $expectedBlob.Substring(0, 16)
            if ($interactive) {
                Write-Bar $doneBytes $totalBytes "" ([Math]::Min($index + 1, $Files.Count)) $Files.Count
            }
            else {
                Write-Info ("Downloaded {0} MB" -f (Format-Mb $doneBytes))
            }
        }
    }
    catch {
        foreach ($file in $Files) {
            $relative = $file.Replace("/", [IO.Path]::DirectorySeparatorChar)
            Remove-Item -LiteralPath ((Join-Path $Dir $relative) + ".download") -Force -ErrorAction SilentlyContinue
        }
        throw "Step 3 failed: $($_.Exception.GetBaseException().Message)"
    }
    finally {
        if ($interactive) { Set-Cursor $true }
        Clear-Progress
    }

    try {
        foreach ($file in $Files) {
            $relative = $file.Replace("/", [IO.Path]::DirectorySeparatorChar)
            $target = Join-Path $Dir $relative
            $temp = "$target.download"
            if (-not (Test-Path -LiteralPath $temp -PathType Leaf)) {
                throw "Verified staging file disappeared: $file"
            }
            Move-Item -LiteralPath $temp -Destination $target -Force -ErrorAction Stop
        }
    }
    catch {
        throw "All files were downloaded and verified, but could not be placed in '$Dir': $($_.Exception.GetBaseException().Message)"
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
