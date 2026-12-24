# RV Friends: fetches only the files of the setup that changed. See docs\MAINTAINING.md, "What an update downloads".
# Exit codes: 0 the new setup stands ready in <Base>\download\new, 1 take the whole download instead, 2 the connection broke.
param([Parameter(Mandatory = $true)][string]$Base, [Parameter(Mandatory = $true)][string]$Version, [int]$WaitForList = 90)

$ErrorActionPreference = 'Stop'
$NO_ANSWER_MS = 30000
$TRIES = 3
$FIRST_LINE = 'RV Friends files 1'
$source = $(if ($env:RVF_FILES) { $env:RVF_FILES } else { 'https://github.com/sjinfarm-88/rvfriends-zomboid-/releases/download' })
$setup = Join-Path $Base 'app'
$new = Join-Path $Base 'download\new'
$kept = Join-Path $Base 'packs'
$note = Join-Path $Base 'get-changes.txt'
$utf8 = New-Object Text.UTF8Encoding $false
$sha256 = New-Object Security.Cryptography.SHA256CryptoServiceProvider
try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem

function Tell($state, $done, $total, $words) { try { [IO.File]::WriteAllText($note, "$state|$done|$total|$words", $utf8) } catch {} }
function Stop-With($code, $why) { Tell $(if ($code -eq 2) { 'broke' } else { 'whole' }) 0 0 $why; exit $code }
function Get-Sha($path) {
    $file = [IO.File]::OpenRead($path)
    try { return [BitConverter]::ToString($sha256.ComputeHash($file)).Replace('-', '').ToLower() } finally { $file.Dispose() }
}
function Save-Url($url, $to, $before, $total, $words) {
    $request = [Net.WebRequest]::Create($url)
    $request.Timeout = $NO_ANSWER_MS
    if ($request -is [Net.HttpWebRequest]) { $request.ReadWriteTimeout = $NO_ANSWER_MS; $request.UserAgent = 'RVFriendsApp' }
    $answer = $request.GetResponse()
    try {
        $from = $answer.GetResponseStream(); $file = [IO.File]::Create($to)
        try {
            $buffer = New-Object byte[] 262144; $got = [long]0; $told = [DateTime]::UtcNow
            while (($count = $from.Read($buffer, 0, $buffer.Length)) -gt 0) {
                $file.Write($buffer, 0, $count); $got += $count
                if ($total -and ([DateTime]::UtcNow - $told).TotalMilliseconds -gt 300) { Tell 'get' ($before + $got) $total $words; $told = [DateTime]::UtcNow }
            }
        } finally { $file.Dispose(); $from.Dispose() }
    } finally { $answer.Close() }
}
function Test-NotThere($problem) {
    while ($problem) {
        if ($problem -is [IO.FileNotFoundException] -or $problem -is [IO.DirectoryNotFoundException]) { return $true }
        if ($problem -is [Net.WebException] -and $problem.Response -is [Net.HttpWebResponse]) { return ([int]$problem.Response.StatusCode -eq 404) }
        $problem = $problem.InnerException
    }
    return $false
}
function Get-Pack($pack, $before, $total, $words) {
    $file = Join-Path $kept $pack.Sha
    for ($try = 1; ; $try++) {
        if ((Test-Path -LiteralPath $file) -and (Get-Item -LiteralPath $file).Length -eq $pack.Size -and (Get-Sha $file) -eq $pack.Sha) { return $file }
        if ($try -gt $TRIES) { Stop-With 1 "$($pack.Name) did not arrive the way it was made" }
        try { Save-Url "$source/$($pack.Name)" $file $before $total $words }
        catch {
            if (Test-NotThere $_.Exception) { Stop-With 1 "$($pack.Name) is not there" }
            if ($try -eq $TRIES) { Stop-With 2 $_.Exception.Message }
            Start-Sleep -Seconds (2 * $try)
        }
    }
}

try { $only = [IO.File]::Open((Join-Path $Base 'get-changes.lock'), 'OpenOrCreate', 'ReadWrite', 'None') }
catch { Stop-With 2 'An earlier download is still running.' }
try {
    if ($env:RVF_BRANCH -and -not $env:RVF_FILES) { Stop-With 1 'only the main branch has a list of its files' }
    if ($Version -notmatch '^\d{4}\.\d{1,2}\.\d{1,2}\.\d+$') { Stop-With 1 "'$Version' is no version" }
    if (Test-Path -LiteralPath (Join-Path $Base 'download')) { Remove-Item -LiteralPath (Join-Path $Base 'download') -Recurse -Force }
    foreach ($folder in $new, $kept) { [void][IO.Directory]::CreateDirectory($folder) }

    Tell 'look' 0 0 'Seeing what changed'
    $list = Join-Path $Base 'download\list.txt'
    $address = "$source/files-$($Version -replace '\.\d+$', '')/$Version.txt"
    $giveUp = [DateTime]::UtcNow.AddSeconds($WaitForList)
    for ($try = 1; ; $try++) {
        try { Save-Url $address $list 0 0 ''; break }
        catch {
            $notThere = Test-NotThere $_.Exception
            if ($notThere -and [DateTime]::UtcNow -ge $giveUp) { Stop-With 1 "there is no list of the files of $Version" }
            if (-not $notThere -and $try -ge $TRIES) { Stop-With 2 $_.Exception.Message }
            Start-Sleep -Seconds $(if ($notThere) { 5 } else { 2 * $try })
        }
    }
    $lines = [IO.File]::ReadAllLines($list, $utf8)
    if ($lines[0] -cne $FIRST_LINE -or $lines[1] -cne "version`t$Version") { Stop-With 1 'the list of files is one this updater cannot read' }
    $whole = [long]::MaxValue; $packs = @{}; $files = New-Object Collections.ArrayList
    foreach ($line in $lines) {
        $part = $line.Split("`t")
        switch ($part[0]) {
            'whole' { $whole = [long]$part[1] }
            'pack' { $packs[$part[1]] = @{ Name = $part[1]; Size = [long]$part[2]; Sha = $part[3] } }
            'file' {
                if ($part[4] -match '(^|/)\.\.?(/|$)|^/|[:\\]' -or -not $packs.ContainsKey($part[3])) { Stop-With 1 "the list of files has a line that makes no sense: $line" }
                [void]$files.Add(@{ Sha = $part[1]; Size = [long]$part[2]; Pack = $part[3]; Path = $part[4].Replace('/', '\') })
            }
        }
    }

    $sizes = New-Object 'Collections.Generic.HashSet[long]'
    foreach ($file in $files) { [void]$sizes.Add($file.Size) }
    $here = @{}
    foreach ($path in [IO.Directory]::GetFiles($setup, '*', 'AllDirectories')) {
        if ($sizes.Contains((New-Object IO.FileInfo $path).Length)) { $here[(Get-Sha $path)] = $path }
    }
    $needed = @{}
    foreach ($file in $files) { if (-not $here.ContainsKey($file.Sha)) { $needed[$file.Pack] = $packs[$file.Pack] } }
    $total = [long]0
    foreach ($pack in $needed.Values) { $total += $pack.Size }
    if ($total -ge $whole) { Stop-With 1 "the changes ($([math]::Round($total / 1MB, 1)) MB) are no smaller than the whole download" }

    $megabytes = '{0:0.0} MB' -f ($total / 1MB)
    $words = "Getting $megabytes that changed"
    $before = [long]0; $zips = @{}
    Tell 'get' 0 $total $words
    try {
        foreach ($pack in $needed.Values) {
            $zip = [IO.Compression.ZipFile]::OpenRead((Get-Pack $pack $before $total $words))
            $zips[$pack.Name] = $zip
            $before += $pack.Size
            Tell 'get' $before $total $words
        }
        Tell 'build' 0 0 'Putting the new setup together'
        foreach ($file in $files) {
            $to = Join-Path $new $file.Path
            [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($to))
            if ($here.ContainsKey($file.Sha)) { [IO.File]::Copy($here[$file.Sha], $to, $true) }
            else { [IO.Compression.ZipFileExtensions]::ExtractToFile($zips[$file.Pack].GetEntry($file.Sha), $to, $true) }
            if ((Get-Sha $to) -ne $file.Sha) { Stop-With 1 "$($file.Path) came out different" }
        }
    } finally { foreach ($zip in $zips.Values) { $zip.Dispose() } }
    Remove-Item -LiteralPath $kept, $list -Recurse -Force -ErrorAction SilentlyContinue
    Tell 'done' $total $total $megabytes
    exit 0
} catch { Stop-With 1 "$($_.Exception.Message) (line $($_.InvocationInfo.ScriptLineNumber))" }
