# Puts the setup of -Version together in <Base>\download\new from <Base>\app plus only the contents that app lacks.
# Exit 0: ready and checked. 1: take the whole zip. 2: the connection broke, try again. Lists: tools/changed_files.py.
param([string]$Base, [string]$Version, [int]$WaitForList = 90, [string]$Models, [string]$Into, [string]$StopFile)

$ErrorActionPreference = 'Stop'

$StandingStillMs = 30000
$FailuresInARowThatEndIt = 4
$SecondsBetweenLooksForTheList = 3
$MostSetupBytes = 4GB
$GapCheaperThanARequest = 64KB
$MostRequests = 30
$ShareOfTheWholeWorthIt = 0.9
$TriesForDamagedContents = 2
$TriesToOpenAFile = 10
$MsBetweenTries = 200
$MinutesToWaitForAnotherRun = 20

$FirstLine = 'rvfriends-files 1'
$VersionPattern = '^[0-9]+(\.[0-9]+)+\z'
$WholePattern = '^whole (?<bytes>[0-9]{1,12})\z'
$PackPattern = '^pack (?<pack>(files|models)-[0-9.]+/[0-9A-Za-z][0-9A-Za-z.-]*)\z'
$FromPattern = '^from (?<from>https://github\.com/[0-9A-Za-z][0-9A-Za-z-]*/[0-9A-Za-z._-]+/releases/download)\z'
$FilePattern = '^file (?<sha>[0-9a-f]{64}) (?<size>[0-9]{1,10}) (?<pack>[0-9]{1,5}) (?<offset>[0-9]{1,12}) (?<stored>[0-9]{1,10}) (?<path>.+)\z'
$NameWindowsRefuses = '(?i)[\x00-\x1f<>:"\\|?*]|(^|/)(/|\z)|[. ](/|\z)|(^|/)(con|prn|aux|nul|conin\$|conout\$|com[0-9\xb9\xb2\xb3]|lpt[0-9\xb9\xb2\xb3])[ .]*([./]|\z)'

$Utf8 = New-Object Text.UTF8Encoding($false, $true)
$Sha256 = New-Object Security.Cryptography.SHA256CryptoServiceProvider
$Buffer = New-Object byte[] 128KB
$Clock = [Diagnostics.Stopwatch]::StartNew()
$Seen = @{ State = ''; Words = ''; Done = 0L; All = 0L; WrittenAt = 0L }
$Arrived = 0L
$Lock = $null

function Use-Patiently([scriptblock]$openIt) {
    for ($try = 1; ; $try++) {
        try { return (& $openIt) }
        catch { if ($try -ge $TriesToOpenAFile) { throw }; Start-Sleep -Milliseconds $MsBetweenTries }
    }
}

function Open-ToRead([string]$path) {
    return [IO.File]::Open($path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]'ReadWrite, Delete')
}

function Write-Seen {
    $line = $Utf8.GetBytes(('{0}|{1}|{2}|{3}' -f $Seen.State, $Seen.Done, $Seen.All, ($Seen.Words -replace '[|\s]+', ' ')) + "`r`n")
    $file = [IO.File]::Open($SeenFile, [IO.FileMode]::OpenOrCreate, [IO.FileAccess]::Write, [IO.FileShare]'ReadWrite, Delete')
    try { $file.Write($line, 0, $line.Length); $file.SetLength($line.Length) } finally { $file.Dispose() }
    $Seen.WrittenAt = $Clock.ElapsedMilliseconds
}

function Show-State([string]$state, [string]$words) {
    $Seen.State = $state
    $Seen.Words = $words
    try { Use-Patiently { Write-Seen } } catch {}
}

function Show-Progress {
    if ($StopFile -and $Clock.ElapsedMilliseconds - $Seen.WrittenAt -ge 250 -and [IO.File]::Exists($StopFile)) { Stop-With 2 'stopped' 'Stopped for now' }
    if ($Clock.ElapsedMilliseconds - $Seen.WrittenAt -ge 250) { try { Write-Seen } catch {} }
}

function Remove-Folder([string]$path) {
    Use-Patiently { if ([IO.Directory]::Exists($path)) { [IO.Directory]::Delete($path, $true) } }
}

function Stop-With([int]$code, [string]$state, [string]$words) {
    if ($code -and $Lock -and -not $Models) { try { Remove-Folder $New } catch {} }
    Show-State $state $words
    exit $code
}

function Stop-ForWhole([string]$why) { Stop-With 1 'whole' $why }

function Test-SomethingArrived { return [bool](([IO.DirectoryInfo]$Parts).GetFiles() | Where-Object { $_.Length } | Select-Object -First 1) }

function Suspend-OrStop([int]$failures) {
    if ($failures -ge $FailuresInARowThatEndIt) {
        if (Test-SomethingArrived) { Stop-With 2 'broke' 'The connection broke before everything had arrived.' }
        Stop-ForWhole 'Nothing came from the place with the updates'
    }
    Start-Sleep -Seconds ([math]::Pow(2, $failures - 1))
}

function Format-Size([long]$bytes) {
    $invariant = [Globalization.CultureInfo]::InvariantCulture
    if ($bytes -ge 1MB) { return ($bytes / 1MB).ToString('0.0', $invariant) + ' MB' }
    return [math]::Ceiling($bytes / 1KB).ToString('0', $invariant) + ' KB'
}

function Open-Web([string]$asset, [long]$from = -1, [long]$end = -1) {
    $request = [Net.HttpWebRequest][Net.WebRequest]::Create("$Source/$asset")
    $request.UserAgent = 'RVFriends'
    $request.Timeout = $StandingStillMs
    $request.ReadWriteTimeout = $StandingStillMs
    if ($from -ge 0) { $request.AddRange($from, $end - 1) }
    $response = $null
    try { $response = $request.GetResponse() }
    catch {
        $status = 0
        for ($problem = $_.Exception; $problem; $problem = $problem.InnerException) {
            if ($problem -is [Net.WebException] -and $problem.Response) { $status = [int]$problem.Response.StatusCode; $problem.Response.Close() }
        }
        $refused = ($status -ge 400 -and $status -lt 500 -and $status -notin 408, 429)
        return @{ Request = $request; Response = $null; Status = $status; Refused = $refused }
    }
    return @{ Request = $request; Response = $response; Status = [int]$response.StatusCode; Refused = $false }
}

function Close-Web($web) {
    try { $web.Request.Abort() } catch {}
    try { $web.Response.Close() } catch {}
}

function Read-ListBytes($web) {
    $bytes = New-Object IO.MemoryStream
    try {
        $web.Response.GetResponseStream().CopyTo($bytes)
        if ($bytes.Length -lt $web.Response.ContentLength) { return $null }
        return , $bytes.ToArray()
    }
    catch { return $null }
    finally { Close-Web $web }
}

function Get-ListBytes {
    $asset = 'files-{0}/{1}.txt' -f ($Version -replace '\.[0-9]+\z', ''), $Version
    $failures = 0
    while ($true) {
        $web = Open-Web $asset
        if ($web.Response) {
            $bytes = Read-ListBytes $web
            if ($null -ne $bytes) { return , $bytes }
        }
        elseif ($web.Status -eq 404) {
            $failures = 0
            $msLeft = 1000 * $WaitForList - $Clock.ElapsedMilliseconds
            if ($msLeft -le 0) { Stop-ForWhole 'There is no list of what changed in this version' }
            Start-Sleep -Milliseconds ([math]::Min(1000 * $SecondsBetweenLooksForTheList, $msLeft))
            continue
        }
        elseif ($web.Refused) { Stop-ForWhole "The list of what changed was refused ($($web.Status))" }
        $failures++
        Suspend-OrStop $failures
    }
}

function Get-Sha([IO.Stream]$stream) { return [BitConverter]::ToString($Sha256.ComputeHash($stream)).Replace('-', '').ToLowerInvariant() }

function Open-Lock {
    $giveUp = [DateTime]::UtcNow.AddMinutes($MinutesToWaitForAnotherRun)
    while ($true) {
        try { return [IO.File]::Open((Join-Path $Base 'get-changes.lock'), [IO.FileMode]::OpenOrCreate, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None) }
        catch [IO.IOException] {
            if ([DateTime]::UtcNow -ge $giveUp) { Stop-With 2 'broke' 'Another download of the setup is still running.' }
            Start-Sleep -Milliseconds $MsBetweenTries
        }
    }
}

function Get-ShaOfFile([string]$path) {
    try {
        $stream = Use-Patiently { Open-ToRead $path }
        try { return (Get-Sha $stream) } finally { $stream.Dispose() }
    }
    catch { return '' }
}

function Read-List([byte[]]$bytes) {
    $text = $Utf8.GetString($bytes)
    if (-not $text.StartsWith("$FirstLine`n", [StringComparison]::Ordinal)) { Stop-ForWhole 'The list of what changed is of a kind this setup cannot read' }
    $bodyLength = [math]::Max(0, $text.LastIndexOf("`nend ", [StringComparison]::Ordinal) + 1)
    $body = $text.Substring(0, $bodyLength)
    $sha = Get-Sha (New-Object IO.MemoryStream(, $Utf8.GetBytes($body)))
    if ($text.Substring($bodyLength) -cne "end $sha`n") { Stop-ForWhole 'The list of what changed arrived damaged' }

    $list = @{ Whole = 0L; From = ''; Files = New-Object Collections.Generic.List[object]; Contents = @{} }
    $packs = New-Object Collections.Generic.List[string]
    $paths = New-Object 'Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
    $unpacked = 0L
    foreach ($line in $body.TrimEnd("`n").Split("`n")) {
        if ($line -cmatch $FilePattern) {
            $path = $Matches.path
            $unpacked += [long]$Matches.size
            if ($path -match $NameWindowsRefuses -or -not $paths.Add($path) -or [int]$Matches.pack -ge $packs.Count) { throw "a file it names is not possible: $path" }
            $list.Files.Add([pscustomobject]@{ Path = $path; Sha = $Matches.sha })
            $list.Contents[$Matches.sha] = [pscustomobject]@{
                Sha = $Matches.sha; Size = [long]$Matches.size; Pack = $packs[[int]$Matches.pack]
                Offset = [long]$Matches.offset; Stored = [long]$Matches.stored; Part = [IO.Path]::Combine($Parts, $Matches.sha)
            }
        }
        elseif ($line -cmatch $PackPattern) { $packs.Add($Matches.pack) }
        elseif ($line -cmatch $WholePattern) { $list.Whole = [long]$Matches.bytes }
        elseif ($Models -and $line -cmatch $FromPattern) { $list.From = $Matches.from }
        elseif ($line -cne $FirstLine -and $line -cne "version $Version") { throw "a line it holds is not understood: $line" }
    }
    if (-not $Models -and -not $body.Contains("`nversion $Version`n")) { Stop-ForWhole 'The list of what changed is of another version' }
    if (-not $list.Files.Count -or $unpacked -gt $MostSetupBytes) { throw 'its size is not possible' }
    return $list
}

function Find-InApp($contents) {
    $sizes = New-Object 'Collections.Generic.HashSet[long]'
    foreach ($content in $contents.Values) { [void]$sizes.Add($content.Size) }
    $found = @{}
    foreach ($file in ([IO.DirectoryInfo]$App).GetFiles('*', [IO.SearchOption]::AllDirectories)) {
        if ($sizes.Contains($file.Length)) { $found[(Get-ShaOfFile $file.FullName)] = $file.FullName }
    }
    return $found
}

function Get-PiecesToGet($contents) {
    foreach ($content in $contents) {
        $part = [IO.FileInfo]$content.Part
        $have = $(if ($part.Exists) { $part.Length } else { 0L })
        if ($have -gt $content.Stored) { Use-Patiently { $part.Delete() }; $have = 0L }
        if ($have -lt $content.Stored) {
            [pscustomobject]@{ Pack = $content.Pack; From = $content.Offset + $have; End = $content.Offset + $content.Stored; Part = $content.Part }
        }
    }
}

function Join-Pieces($sortedPieces, [long]$gap) {
    $run = $null
    foreach ($piece in $sortedPieces) {
        if ($run -and $piece.Pack -ceq $run.Pack -and $piece.From -ge $run.End -and $piece.From - $run.End -le $gap) {
            $run.Pieces.Add($piece)
            $run.End = $piece.End
            continue
        }
        if ($run) { $run }
        $run = [pscustomobject]@{ Pack = $piece.Pack; From = $piece.From; End = $piece.End; Pieces = New-Object Collections.Generic.List[object] }
        $run.Pieces.Add($piece)
    }
    if ($run) { $run }
}

function Get-Runs($contents) {
    $pieces = @(Get-PiecesToGet $contents | Sort-Object Pack, From)
    for ($gap = $GapCheaperThanARequest; ; $gap *= 2) {
        $runs = @(Join-Pieces $pieces $gap)
        if ($runs.Count -le $MostRequests -or $gap -gt $MostSetupBytes) { return $runs }
    }
}

function Copy-FromWeb([IO.Stream]$stream, [long]$count, $part) {
    while ($count -gt 0) {
        try { $read = $stream.Read($Buffer, 0, [int][math]::Min($count, $Buffer.Length)) } catch { return $false }
        if ($read -le 0) { return $false }
        if ($part) { $part.Write($Buffer, 0, $read); $script:Arrived += $read }
        $Seen.Done += $read
        $count -= $read
        Show-Progress
    }
    return $true
}

function Receive-Run($run) {
    $web = Open-Web $run.Pack $run.From $run.End
    if ($web.Refused) { Stop-ForWhole "A piece of the update is missing ($($web.Status))" }
    if (-not $web.Response) { return $false }
    try {
        $at = 0L
        if ($web.Status -eq 206) {
            $at = $run.From
            if ("$($web.Response.Headers['Content-Range'])" -notlike "bytes $at-*") { Stop-ForWhole 'Another piece of the update came than the one asked for' }
        }
        $promised = $web.Response.ContentLength
        if ($promised -ge 0 -and $at + $promised -lt $run.End) { Stop-ForWhole 'A piece of the update is cut short' }
        $stream = $web.Response.GetResponseStream()
        foreach ($piece in $run.Pieces) {
            if (-not (Copy-FromWeb $stream ($piece.From - $at) $null)) { return $false }
            $part = Use-Patiently { [IO.File]::Open($piece.Part, [IO.FileMode]::Append, [IO.FileAccess]::Write, [IO.FileShare]::Read) }
            try { if (-not (Copy-FromWeb $stream ($piece.End - $piece.From) $part)) { return $false } } finally { $part.Dispose() }
            $at = $piece.End
        }
        return $true
    }
    finally { Close-Web $web }
}

function Get-Contents($contents, [long]$whole) {
    $failures = 0
    $Seen.All = -1L
    while ($true) {
        $runs = @(Get-Runs $contents)
        $left = 0L
        foreach ($run in $runs) { $left += $run.End - $run.From }
        if ($Seen.All -lt 0) {
            if ($left -and -not $Models -and $left -ge $ShareOfTheWholeWorthIt * $whole) { $Seen.All = 0L; Stop-ForWhole 'Nearly everything changed' }
            $Seen.All = $left
            foreach ($content in $contents) { if ([IO.File]::Exists($content.Part)) { $Seen.All += ([IO.FileInfo]$content.Part).Length } }
        }
        $Seen.Done = $Seen.All - $left
        if (-not $left) { return }
        Show-State 'get' $(if ($Models) { "Getting $(Format-Size $Seen.All) of models" } else { "Getting $(Format-Size $Seen.All) that changed" })
        $arrivedBefore = $Arrived
        foreach ($run in $runs) {
            if (Receive-Run $run) { continue }
            if ($Arrived -gt $arrivedBefore) { $failures = 0 }
            $failures++
            Suspend-OrStop $failures
            break
        }
    }
}

function Get-PathInNew($file) { return [IO.Path]::Combine($New, $file.Path.Replace('/', [IO.Path]::DirectorySeparatorChar)) }

function Write-File([string]$target, $content, [string]$fromApp) {
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($target))
    $to = Use-Patiently { [IO.File]::Open($target, [IO.FileMode]::Create, [IO.FileAccess]::Write, [IO.FileShare]'Read, Delete') }
    $from = $null
    try {
        if (-not $content.Size) { return }
        $from = Use-Patiently { Open-ToRead $(if ($fromApp) { $fromApp } else { $content.Part }) }
        if (-not $fromApp -and $content.Stored -lt $content.Size) { $from = New-Object IO.Compression.DeflateStream($from, [IO.Compression.CompressionMode]::Decompress) }
        $room = $content.Size
        while ($room -gt 0) {
            try { $read = $from.Read($Buffer, 0, [int][math]::Min($room, $Buffer.Length)) }
            catch [IO.InvalidDataException] { return }
            if ($read -le 0) { return }
            $to.Write($Buffer, 0, $read)
            $room -= $read
        }
    }
    finally {
        if ($from) { $from.Dispose() }
        $to.Dispose()
    }
}

function Get-TimeOf([string]$sha) { return [DateTime]::new(2020, 1, 1, 0, 0, 0, [DateTimeKind]::Utc).AddSeconds(2 * [Convert]::ToInt32($sha.Substring(0, 6), 16)) }

function Set-TimeOf([string]$path, [string]$sha) { Use-Patiently { [IO.File]::SetLastWriteTimeUtc($path, (Get-TimeOf $sha)) } }

function Switch-File([string]$fresh, [string]$path) {
    if ([IO.File]::Exists($path)) {
        [IO.File]::SetAttributes($path, [IO.FileAttributes]::Normal)
        [IO.File]::Delete($path)
    }
    [IO.File]::Move($fresh, $path)
}

function Add-File($file, $content, [string]$fromApp) {
    $path = Get-PathInNew $file
    if (-not $Models) {
        Write-File $path $content $fromApp
        return (Get-ShaOfFile $path) -ceq $file.Sha
    }
    $fresh = "$path.rvf-new"
    try {
        Write-File $fresh $content $fromApp
        if ((Get-ShaOfFile $fresh) -cne $file.Sha) { return $false }
        Set-TimeOf $fresh $file.Sha
        Use-Patiently { Switch-File $fresh $path }
        return $true
    }
    finally { [IO.File]::Delete($fresh) }
}

function Build-New($list, $files, $inApp) {
    for ($try = 1; ; $try++) {
        $toGet = @{}
        foreach ($file in $files) { if (-not $inApp.ContainsKey($file.Sha)) { $toGet[$file.Sha] = $list.Contents[$file.Sha] } }
        Get-Contents @($toGet.Values) $list.Whole
        Show-State 'build' 'Putting the new setup together'
        $files = @(foreach ($file in $files) { if (-not (Add-File $file $list.Contents[$file.Sha] $inApp[$file.Sha])) { $file } })
        if (-not $files.Count) { break }
        if ($try -ge $TriesForDamagedContents) { Stop-ForWhole "A piece of the update arrived damaged: $($files[0].Path)" }
        foreach ($file in $files) {
            $inApp.Remove($file.Sha)
            Use-Patiently { [IO.File]::Delete($list.Contents[$file.Sha].Part) }
        }
    }
}

function Assert-NoFileTooMany($list) {
    if (([IO.DirectoryInfo]$New).GetFiles('*', [IO.SearchOption]::AllDirectories).Count -ne $list.Files.Count) { throw 'the new setup holds a file too many' }
}

function Complete-Models {
    $list = Read-List ([IO.File]::ReadAllBytes($Models))
    if ($env:RVF_FILES) { $script:Source = $env:RVF_FILES.TrimEnd('/') }
    elseif ($list.From) { $script:Source = $list.From }
    else { throw 'its list does not say where they are' }
    $missing = @(foreach ($file in $list.Files) {
        $there = [IO.FileInfo](Get-PathInNew $file)
        if ($there.Exists -and $there.Length -eq $list.Contents[$file.Sha].Size) {
            if ($there.LastWriteTimeUtc -eq (Get-TimeOf $file.Sha)) { continue }
            if ((Get-ShaOfFile $there.FullName) -ceq $file.Sha) { Set-TimeOf $there.FullName $file.Sha; continue }
        }
        $file
    })
    if ($missing.Count) { Build-New $list $missing @{} }
    Remove-Folder $Download
    return $missing.Count
}

try {
    $Base = [IO.Path]::GetFullPath($Base)
    $App = [IO.Path]::Combine($Base, 'app')
    $Download = [IO.Path]::Combine($Base, $(if ($Models) { 'models' } else { 'download' }))
    $New = $(if ($Models) { [IO.Path]::GetFullPath($Into) } else { [IO.Path]::Combine($Download, 'new') })
    $Parts = [IO.Path]::Combine($Download, 'parts')
    $SeenFile = [IO.Path]::Combine($Base, $(if ($Models) { 'get-models.txt' } else { 'get-changes.txt' }))
    $Source = 'https://github.com/sjinfarm-88/rvfriends-zomboid-/releases/download'
    try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}
    if ($Models) {
        Show-State 'look' 'Looking for models that are missing'
        $Lock = Open-Lock
        Use-Patiently { [void][IO.Directory]::CreateDirectory($Parts) }
        $added = Complete-Models
        Stop-With 0 'done' "$added files, $(Format-Size $Seen.All)"
    }
    if ($env:RVF_FILES) { $Source = $env:RVF_FILES.TrimEnd('/') }
    elseif ($env:RVF_BRANCH) { Stop-ForWhole 'This PC follows a trial version, which comes as a whole' }
    if ($Version -cnotmatch $VersionPattern) { Stop-ForWhole "This is not a version: $Version" }
    if (-not [IO.Directory]::Exists($App)) { Stop-ForWhole 'There is no setup on this PC yet' }
    $VersionFile = [IO.Path]::Combine($App, 'version.txt')
    if ([IO.File]::Exists($VersionFile)) {
        $here = [IO.File]::ReadAllText($VersionFile).Trim()
        if (($here -as [version]) -gt ($Version -as [version])) { Stop-ForWhole "This PC already has $here, which is newer than $Version" }
    }

    Show-State 'look' 'Looking for what changed'
    $Lock = Open-Lock
    Use-Patiently { [void][IO.Directory]::CreateDirectory($Parts) }
    Remove-Folder $New
    Use-Patiently { [void][IO.Directory]::CreateDirectory($New) }

    $list = Read-List (Get-ListBytes)
    Build-New $list $list.Files.ToArray() (Find-InApp $list.Contents)
    Assert-NoFileTooMany $list
    Stop-With 0 'done' "$(Format-Size $Seen.All) of changes"
}
catch { Stop-ForWhole "$(if ($Models) { 'Getting the models' } else { 'Getting only what changed' }) did not work: $($_.Exception.GetBaseException().Message)" }
