# The checks only the C# app (app\) needs. tools\check.ps1 runs this file for -ExeParts and -ExeStart, with its own helpers.

function Get-Inner($type) { return $script:exeCode.GetType("RVFriends.Work.$type", $true) }
function Invoke-Inner($type, $name, $with) {
    $flags = [Reflection.BindingFlags]'Static, Public, NonPublic'
    $method = @((Get-Inner $type).GetMethods($flags) | Where-Object { $_.Name -eq $name })[0]
    $needs = $method.GetParameters(); $all = New-Object object[] $needs.Count
    for ($i = 0; $i -lt $needs.Count; $i++) { $all[$i] = $(if ($i -lt @($with).Count) { , @($with)[$i] } else { $needs[$i].DefaultValue }) }
    for ($i = 0; $i -lt $all.Count; $i++) { if ($all[$i] -is [string]) { $all[$i] = [string]$all[$i].ToString() } }
    return , $method.Invoke($null, $all)
}
function Read-Field($thing, $name) { return $thing.GetType().GetField($name).GetValue($thing) }

if ($ExeParts) {
    $partsDir = Join-Path ([IO.Path]::GetTempPath()) ('rvf parts ' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
    $partsHome = Join-Path $partsDir 'Jane Doe'
    $partsKeep = @{}
    foreach ($n in 'RVF_BASE', 'USERPROFILE') { $partsKeep[$n] = [Environment]::GetEnvironmentVariable($n) }
    try {
        New-Item -ItemType Directory -Path $partsHome, (Join-Path $partsDir 'base') -Force | Out-Null
        $env:RVF_BASE = Join-Path $partsDir 'base'; $env:USERPROFILE = $partsHome
        $script:exeCode = [Reflection.Assembly]::LoadFile($Exe)

        foreach ($pair in @(@('203.0.113.7', '203.0.113.7:16261'), @('203.0.113.7:16262', '203.0.113.7:16262'), @('0.0.0.1', '0.0.0.1:16261'), @('255.255.255.255:65535', '255.255.255.255:65535'))) {
            $code = Invoke-Inner 'Invite' 'Make' $pair[0]
            $back = Invoke-Inner 'Invite' 'Address' $code
            Check ($code -match '^RVF(-[0-9A-Z]{4}){2,3}$' -and $back -eq $pair[1]) "the invite code for $($pair[0]) is $code and gives the address back ($back)"
            Check ((Invoke-Inner 'Invite' 'Address' (" " + $code.ToLower().Replace('-', ' '))) -eq $pair[1]) '  also when it is typed in small letters with spaces'
        }
        $letters = '0123456789ABCDEFGHJKMNPQRSTVWXYZ'; $code = Invoke-Inner 'Invite' 'Make' '203.0.113.7'; $missed = 0
        foreach ($at in 4, 5, 6, 7, 9, 10, 11, 12) { foreach ($letter in $letters.ToCharArray()) {
            if ($letter -ne $code[$at] -and (Invoke-Inner 'Invite' 'Address' ($code.Remove($at, 1).Insert($at, $letter)))) { $missed++ }
        } }
        Check ($missed -eq 0) "a code with any one letter wrong is refused ($missed of 248 got through)"
        $refused = @('', 'hello', '1.2.3', '1.2.3.999', '1.2.3.4:0', '1.2.3.4:99999', '1.2.3.4:5:6' | Where-Object { $null -ne (Invoke-Inner 'Invite' 'Make' $_) })
        Check ($refused.Count -eq 0) "something that is no address gets no code$(if ($refused) { ' (but these did: ' + ($refused -join ', ') + ')' })"

        $order = @(@('2026.12.23.10', '2026.12.23.9', $true), @('2026.12.23.1', '2026.12.23.1', $false), @('2026.12.22.9', '2026.12.23.1', $false), @('2027.1.1.1', '2026.12.31.9', $true), @('1.0.0', '', $true))
        Check (@($order | Where-Object { (Invoke-Inner 'Versions' 'IsNewer' @($_[0], $_[1])) -ne $_[2] }).Count -eq 0) 'versions are compared part by part, as numbers'
        $served = Join-Path $partsDir 'served'; $portFile = Join-Path $partsDir 'port.txt'; $gotFile = Join-Path $partsDir 'got.zip'
        New-Item -ItemType Directory -Path $served -Force | Out-Null
        [IO.File]::WriteAllBytes((Join-Path $served 'setup.zip'), (New-Object byte[] 3000000))
        foreach ($cutAfter in 0, 1000000) {
            Remove-Item -LiteralPath $portFile, $gotFile -Force -ErrorAction SilentlyContinue
            $server = Start-Process -FilePath (Get-Command python.exe).Source -ArgumentList "`"$(Join-Path $PSScriptRoot 'test_changed_files.py')`" --serve `"$served`" `"$portFile`" $cutAfter" -WindowStyle Hidden -PassThru
            try {
                $said = ''; $address = "http://127.0.0.1:$(Read-Port $portFile)/setup.zip"
                try { (Invoke-Inner 'Web' 'Download' @($address, $gotFile, 20)).GetAwaiter().GetResult() } catch { $said = $_.Exception.GetBaseException().Message }
            } finally { Stop-Process -Id $server.Id -Force -ErrorAction SilentlyContinue }
            if ($cutAfter) { Check ($said -ne '') "a file of a known size that ends early is refused: $said" }
            else { Check ($said -eq '' -and (Get-Item -LiteralPath $gotFile).Length -eq 3000000) "a file of a known size arrives whole$(if ($said) { ': ' + $said })" }
        }

        $changesText = Read-All (Join-Path $root 'CHANGES.txt')
        $changes = Invoke-Inner 'Versions' 'ReadChanges' $changesText
        $heads = [regex]::Matches($changesText, '(?m)^\d{4}\.\d+\.\d+\.\d+').Count
        Check ($changes.Count -eq $heads -and (Read-Field $changes[0] 'Version') -eq $ver -and (Read-Field $changes[0] 'Title')) "What's new reads all $heads entries of CHANGES.txt, the newest first"
        $needed = [regex]::Matches($changesText, '(?m)^\s*-\s+You need this update to join').Count
        Check (@($changes | Where-Object { Read-Field $_ 'NeededToJoin' }).Count -eq $needed -and $needed -gt 0) "each of the $needed updates that are needed to join gets its tag"

        $mods = Invoke-Inner 'ModList' 'Read' @($root, $changes)
        $modFolders = @(Get-ChildItem -LiteralPath (Join-Path $root 'mods') -Directory | ForEach-Object { Get-ChildItem -LiteralPath $_.FullName -Directory })
        Check ($mods.Count -eq $modFolders.Count -and @($mods | Where-Object { -not (Read-Field $_ 'Name') -or -not (Read-Field $_ 'Version') -or -not (Read-Field $_ 'Section') -or -not (Read-Field $_ 'What') }).Count -eq 0) "the mods page lists all $($modFolders.Count) mods of ours with name, version, section and what they do"

        $console = Join-Path $partsHome 'Zomboid\console.txt'
        Put-File $console "LOG  : Mod          f:0> loading OldOne.`r`nLOG  : General      f:812> the game before`r`n"
        $logType = Get-Inner 'GameLog'
        $log = [Activator]::CreateInstance($logType)
        function Read-Stage { $logType.GetMethod('Read').Invoke($log, @()); return "$($logType.GetProperty('ModsLoaded').GetValue($log, $null)) $($logType.GetProperty('InTheWorld').GetValue($log, $null))" }
        Check ((Read-Stage) -eq '0 False') 'the log of the game before does not count as this game'
        Put-File $console "LOG  : General      f:0> start`r`nLOG  : Mod          f:0> loading RVFBody.`r`nLOG  : Mod          f:0> loading RVFUI.`r`n"
        Check ((Read-Stage) -eq '2 False') 'mods are counted while the game loads them'
        [IO.File]::AppendAllText($console, "LOG  : Mod          f:0> loading RVFMarz.`r`nLOG  : General      f:1> half a li")
        Check ((Read-Stage) -eq '3 False') 'a line that is still being written waits'
        [IO.File]::AppendAllText($console, "ne`r`n")
        Check ((Read-Stage) -eq '3 True') 'the first frame above 0 means standing in the world'

        function New-Shown($id, $content, $utc) { $item = [Activator]::CreateInstance((Get-Inner 'WorkshopItem')); foreach ($pair in @{ Id = $id; Title = "Mod $id"; Content = $content; UpdatedUtc = $utc }.GetEnumerator()) { $item.GetType().GetField($pair.Key).SetValue($item, $pair.Value) }; return $item }
        $serverStart = [DateTime]::new(2026, 12, 13, 20, 54, 0, [DateTimeKind]::Utc); $news = [Activator]::CreateInstance((Get-Inner 'HostNews'))
        function Get-Fresh($started, $items) {
            $list = [Array]::CreateInstance((Get-Inner 'WorkshopItem'), @($items).Count); for ($i = 0; $i -lt $list.Length; $i++) { $list.SetValue(@($items)[$i], $i) }
            $fresh = (Get-Inner 'HostNews').GetMethod('Learn').Invoke($news, @($started, $list))
            return (@($fresh | ForEach-Object { Read-Field $_ 'Title' }) -join ',') + ' of ' + (@((Read-Field $news 'Mods') | ForEach-Object { Read-Field $_ 'Title' }) -join ',')
        }
        $early = $serverStart.AddMinutes(-2); $late = $serverStart.AddMinutes(5)
        Check ((Get-Fresh $serverStart @((New-Shown '1' 'a' $early), (New-Shown '2' 'a' $serverStart))) -eq ' of ') 'mod updates: what updated before the server started is no news'
        Check ((Get-Fresh $serverStart @((New-Shown '1' 'a' $early), (New-Shown '2' 'a' $late), (New-Shown '3' 'a' $late.AddMinutes(-1)))) -eq 'Mod 2,Mod 3 of Mod 3,Mod 2') '  what updated since is, also when the first answer comes late, and the earliest stands first'
        Check ((Get-Fresh $serverStart @((New-Shown '2' 'a' $late))) -eq ' of Mod 3,Mod 2') '  it is news once, and stays when an answer leaves a mod out'
        Check ((Get-Fresh $serverStart @((New-Shown '3' 'a' $late.AddMinutes(9)))) -eq 'Mod 3 of Mod 2,Mod 3') '  a mod that updates once more is news again, and stands there once'
        foreach ($cut in '', 'null', '"busy"', '[]', '<html>busy</html>', '{"response":{}}', '{"response":{"publishedfiledetails":[{"publishedfil') {
            $said = $null; try { [void](Invoke-Inner 'Workshop' 'Read' $cut) } catch { $said = $_.Exception; while ($said.InnerException -and $said -isnot [IO.InvalidDataException]) { $said = $said.InnerException } }
            Check ($said -is [IO.InvalidDataException]) "  '$cut' in place of the Workshop's list counts as no answer"
        }
        $read = Invoke-Inner 'Workshop' 'Read' '{"response":{"result":1,"resultcount":2,"publishedfiledetails":[{"publishedfileid":"3849401991","result":1,"hcontent_file":"5512345678901234567","title":"Clip Space","time_updated":1797195507},{"publishedfileid":"7","result":9}]}}'
        Check ($read.Count -eq 1 -and (Read-Field $read[0] 'Content') -eq '5512345678901234567' -and (Read-Field $read[0] 'UpdatedUtc').ToString('s') -eq '2026-12-13T20:58:27') "the Workshop's answer is read; an item that was taken down is left out"
        Put-File (Join-Path $partsHome 'Zomboid\Server\Two words.ini') "Mods=A;B`r`nWorkshopItems=11;22; 33;;11`r`nMap=Muldraugh, KY`r`n"
        Check (((Invoke-Inner 'HostedServer' 'WorkshopItems' 'Two words') -join ',') -eq '11,22,33') "a server's Workshop items are read from its own settings file"
        Put-File (Join-Path $partsHome 'Zomboid\Logs\2026-12-28_15-55_DebugLog-server.txt') "[28-12-26 16:00:02.000] LOG  : General f:1> Saving finish`r`n[28-12-26 16:15:02.000] LOG  : General f:2> Saving finish`r`n[28-12-26 16:15:02.001] LOG  : General f:2> Saving took 308.9 ms`r`n[28-12-26 16:20:00.000] LOG  : Chat f:3> Bob> Saving finish`r`n"
        Check ((Invoke-Inner 'HostedServer' 'LastSave' @()).ToString('s') -eq '2026-12-28T16:15:02') "the server's last save is read from its log, and a chat line with the same words is none"
        . (Join-Path $PSScriptRoot 'check-ending.ps1')
        . (Join-Path $PSScriptRoot 'check-guests.ps1')
        . (Join-Path $PSScriptRoot 'check-graphics.ps1')
        . (Join-Path $PSScriptRoot 'check-world-parts.ps1')
        $steamapps = Join-Path $partsDir 'Library\steamapps'
        foreach ($id in '1', '2', '3', '5') { New-Item -ItemType Directory -Path (Join-Path $steamapps "workshop\content\108600\$id") -Force | Out-Null }
        $notes = "`"AppWorkshop`"`n{`n`t`"appid`"`t`t`"108600`"`n`t`"WorkshopItemsInstalled`"`n`t{`n" + (@(@('1', 'zz', 50), @('1', 'aa', 100), @('2', 'bb', 100), @('3', 'cc', 100), @('4', 'dd', 100)) | ForEach-Object { "`t`t`"$($_[0])`"`n`t`t{`n`t`t`t`"size`"`t`t`"5`"`n`t`t`t`"timeupdated`"`t`t`"$($_[2])`"`n`t`t`t`"manifest`"`t`t`"$([int][char]$_[1][0])`"`n`t`t}`n" }) + "`t}`n`t`"WorkshopItemDetails`"`n`t{`n`t`t`"5`"`n`t`t{`n`t`t`t`"manifest`"`t`t`"101`"`n`t`t}`n`t}`n}`n"
        $wanted = Invoke-Inner 'Workshop' 'Read' ('{"response":{"publishedfiledetails":[' + (@(@('1', 97, 200), @('2', 777, 200), @('3', 99, 100), @('4', 100, 100), @('5', 101, 100)) | ForEach-Object { "{`"publishedfileid`":`"$($_[0])`",`"result`":1,`"hcontent_file`":`"$($_[1])`",`"title`":`"Mod $($_[0])`",`"file_size`":2097152,`"time_updated`":$($_[2])}" }) + ']}}' -replace '\} \{', '},{')
        $join = Invoke-Inner 'JoinCheck' 'Compare' @($wanted, (Invoke-Inner 'JoinCheck' 'Installed' $notes), (Join-Path $steamapps 'workshop\content\108600'))
        $told = @(Read-Field $join 'Wrong' | ForEach-Object { "$(Read-Field $_ 'Title') $(if (Read-Field $_ 'IsMissing') { 'missing' } else { 'old' })" }) -join ', '
        Check ((Read-Field $join 'Total') -eq 5 -and $told -eq 'Mod 2 old, Mod 4 missing, Mod 5 missing') "the join check: a changed Workshop page is no old version, new files are; an item whose folder is gone, or that Steam never had, is missing ($told)"
        $realIds = [Collections.Generic.List[string]]@((Read-All (Join-Path $root 'installer\playset-items.txt')) -split '[;\r\n]+' | Where-Object { $_ -match '^\d+$' })
        try {
            $clock = [Diagnostics.Stopwatch]::StartNew()
            $real = (Invoke-Inner 'Workshop' 'Ask' (, $realIds)).GetAwaiter().GetResult()
            Note "the real Workshop, all $($realIds.Count) items: $($real.Count) answered in $($clock.ElapsedMilliseconds) ms, $(@($real | Where-Object { (Read-Field $_ 'Content') -match '^\d{5,}$' }).Count) of them with a number for their files"
        } catch { Note "the real Workshop could not be asked from here: $($_.Exception.GetBaseException().Message)" }
        try {
            $valve = Join-Path $partsDir 'steamcmd'; $small = '3619862853'
            Invoke-WebRequest -Uri 'https://steamcdn-a.akamaihd.net/client/installer/steamcmd.zip' -OutFile "$valve.zip" -UseBasicParsing
            Expand-Archive -LiteralPath "$valve.zip" -DestinationPath $valve
            $getting = Start-Process -FilePath (Join-Path $valve 'steamcmd.exe') -ArgumentList "+login anonymous +workshop_download_item 108600 $small +quit" -WindowStyle Hidden -PassThru
            if (-not $getting.WaitForExit(240000)) { $getting.Kill(); throw 'steamcmd took over four minutes' }
            $written = Join-Path $valve 'steamapps\workshop\appworkshop_108600.acf'
            if (-not (Test-Path -LiteralPath $written)) { throw "steamcmd ended with code $($getting.ExitCode) and got nothing" }
            $here = (Invoke-Inner 'JoinCheck' 'Installed' (Read-All $written))[$small]; $there = @($real | Where-Object { (Read-Field $_ 'Id') -eq $small })[0]
            Check ((Read-Field $here 'Content') -eq (Read-Field $there 'Content')) "Steam's own notes on a real download name the same files as the Workshop does ($(Read-Field $here 'Content') and $(Read-Field $there 'Content'))"
        } catch { Note "a real Workshop download could not be compared from here: $($_.Exception.GetBaseException().Message)" }

        $secret = "C:\Users\Jane Doe\Zomboid\mods`r`njoining 203.0.113.7:16261 as Jane`r`nserver password=hunter2 ok`r`nPassword: hunter3`r`nsteam 76561190000000001 joined`r`nversion=42.23.0 b00a14`r`n$env:USERNAME on $env:COMPUTERNAME`r`n"
        Put-File $console $secret
        Put-File (Join-Path $env:RVF_BASE 'app-log.txt') $secret
        Put-File (Join-Path $partsHome 'Zomboid\Logs\2026-12-23_01-00_DebugLog.txt') $secret
        $zipPath = Invoke-Inner 'Report' 'Make' @("Game won't start", 'I pressed Play', $partsDir)
        $zipSaid = @{}
        $za = [IO.Compression.ZipFile]::OpenRead($zipPath)
        try { foreach ($e in $za.Entries) { $zr = New-Object IO.StreamReader($e.Open()); $zipSaid[$e.FullName] = $zr.ReadToEnd(); $zr.Dispose() } } finally { $za.Dispose() }
        Note "the report holds: $(($zipSaid.Keys | Sort-Object) -join ', ')"
        ($zipSaid['this-pc.txt'] -split "`r`n") | ForEach-Object { Write-Host "        | $_" }
        Check (@('what-happened.txt', 'this-pc.txt', 'console.txt', 'app-log.txt', '2026-12-23_01-00_DebugLog.txt' | Where-Object { -not $zipSaid[$_] }).Count -eq 0) 'the report has the note, this PC, the game''s logs and the app''s own log'
        $leaks = @(foreach ($name in $zipSaid.Keys) { foreach ($private in 'Jane Doe', '203.0.113', 'hunter2', 'hunter3', '76561190000000001', $env:USERNAME, $env:COMPUTERNAME) { if ($zipSaid[$name] -match [regex]::Escape($private)) { "$private in $name" } } })
        Check ($leaks.Count -eq 0) "no user name, address, password, PC name or Steam account is in it$(if ($leaks) { ' (found: ' + ($leaks -join ', ') + ')' })"
        Check ($zipSaid['console.txt'] -like '*version=42.23.0 b00a14*') 'the game''s version in the log is still there'
    } catch { Bad "the check of the app's parts stopped: $($_.Exception.GetBaseException().Message) (line $($_.InvocationInfo.ScriptLineNumber))" }
    finally {
        foreach ($n in $partsKeep.Keys) { [Environment]::SetEnvironmentVariable($n, $partsKeep[$n]) }
        Remove-Item -LiteralPath $partsDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}

if ($ExeStart) {
    if ($env:GITHUB_ACTIONS -ne 'true') { Bad '-ExeStart makes the real desktop and Start menu shortcuts, so it is only for GitHub''s test PC.'; return }
    $exBase = Join-Path $env:LOCALAPPDATA ('RVFriends test ' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
    $exMark = Split-Path $exBase -Leaf
    $exFrom = Join-Path ([IO.Path]::GetTempPath()) ("$exMark download")
    $exFeed = Join-Path ([IO.Path]::GetTempPath()) ("$exMark feed")
    $exHome = Join-Path $exBase 'RVFriends.exe'
    $exLog = Join-Path $exBase 'app-log.txt'
    $links = @{ 'desktop' = [Environment]::GetFolderPath('Desktop'); 'Start menu' = [Environment]::GetFolderPath('Programs') }
    $exKeep = @{}
    foreach ($n in 'RVF_BASE', 'RVF_BRANCH', 'RVF_APP_FEED') { $exKeep[$n] = [Environment]::GetEnvironmentVariable($n) }
    function Test-Marked($path) { return [bool](Get-Item -LiteralPath $path -Stream 'Zone.Identifier' -ErrorAction SilentlyContinue) }
    function Put-Feed($version, $file, $sha256) {
        Copy-Item -LiteralPath $file -Destination (Join-Path $exFeed 'RVFriends.exe') -Force
        Put-File (Join-Path $exFeed 'app.json') ('{"version":"' + $version + '","sha256":"' + $(if ($sha256) { $sha256 } else { Hash256 $file }) + '"}')
    }
    # Windows asks about a marked file only when it is opened like a double-click; nobody is here to answer, so this start goes round that.
    function Start-Marked($path) { $how = New-Object Diagnostics.ProcessStartInfo $path; $how.UseShellExecute = $false; [Diagnostics.Process]::Start($how).Dispose() }
    function Get-HomeVersion { return ([Diagnostics.FileVersionInfo]::GetVersionInfo($exHome).ProductVersion -split '\+')[0] }
    try {
        New-Item -ItemType Directory -Path $exFrom, $exFeed -Force | Out-Null
        $env:RVF_BASE = $exBase; $env:RVF_BRANCH = $env:GITHUB_SHA; $env:RVF_APP_FEED = ([Uri]$exFeed).AbsoluteUri
        $exVersion = ([Diagnostics.FileVersionInfo]::GetVersionInfo($Exe).ProductVersion -split '\+')[0]
        $newerExe = Join-Path (Split-Path $Exe -Parent) 'newer\RVFriends.exe'

        $got = Join-Path $exFrom 'RVFriends.exe'
        Copy-Item -LiteralPath $Exe -Destination $got
        Set-Content -LiteralPath $got -Stream 'Zone.Identifier' -Value "[ZoneTransfer]`r`nZoneId=3"
        Put-Feed $exVersion $Exe

        $python = Get-Command python.exe -ErrorAction SilentlyContinue
        if (-not $python) { Bad 'the start on a bad line needs Python to make the bad line. It was skipped.' }
        else {
            $env:RVF_BASE = "$exBase bad line"
            $onBadLine = Use-BadLine $python.Source 'raw.githubusercontent.com 2' { Start-Marked $got; Wait-AppWindow $exMark 'RV Friends - Welcome*' 90 }
            Check $onBadLine.Seen ('a first start on a line that refuses twice still opens on Welcome: ' + (Tell-Window $onBadLine))
            Check ([regex]::Matches("" + (Read-All (Join-Path $env:RVF_BASE 'app-log.txt')), 'no version came from GitHub \(try \d\): .*503').Count -eq 2) 'and its log says why the first two tries failed'
            if (-not $onBadLine.Seen) { Note "its log: $(Read-All (Join-Path $env:RVF_BASE 'app-log.txt'))" }
            Stop-MarkedApps $exMark
            $onSilentLine = Use-BadLine $python.Source 'raw.githubusercontent.com 1 1 hold' { Start-Marked $got; Wait-AppWindow $exMark 'RV Friends - Welcome*' 60 }
            Check $onSilentLine.Seen ('a first start whose first question gets no answer asks again and opens on Welcome: ' + (Tell-Window $onSilentLine))
            if (-not $onSilentLine.Seen) { Note "its log: $(Read-All (Join-Path $env:RVF_BASE 'app-log.txt'))" }
            Stop-MarkedApps $exMark
            Test-StillDownload $python.Source $exMark (Join-Path $env:RVF_BASE 'app-log.txt') { Start-Marked $got }
            Stop-MarkedApps $exMark
            Remove-Item -LiteralPath $env:RVF_BASE -Recurse -Force -ErrorAction SilentlyContinue
            $env:RVF_BASE = $exBase
        }

        Start-Marked $got
        $first = Wait-AppWindow $exMark 'RV Friends - Welcome*' 90
        Save-Screen 'exe-1-first-start'
        Check ($first.Seen -and -not $first.Minimized) ('a file straight from the browser opens on Welcome: ' + (Tell-Window $first))
        if (-not $first.Seen) { Note "its log: $(Read-All $exLog)" }
        $running = @(Get-MarkedApps $exMark)
        Check ($running.Count -eq 1 -and "$($running[0].ExecutablePath)" -like "*$exMark\RVFriends.exe") 'it put a copy of itself in its own folder, and that copy is the one that runs'
        Check ((Test-Marked $got) -and -not (Test-Marked $exHome) -and (Hash256 $exHome) -eq (Hash256 $Exe)) 'the copy is the same file without the browser''s "from the internet" mark, which is what Windows'' warning goes by'
        foreach ($where in $links.Keys) {
            $lnk = Join-Path $links[$where] 'RV Friends Zomboid.lnk'
            Check ((Test-Path -LiteralPath $lnk) -and [RVFTest.Win32]::Long((New-Object -ComObject WScript.Shell).CreateShortcut($lnk).TargetPath) -eq [RVFTest.Win32]::Long($exHome)) "the $where shortcut opens that copy"
        }
        if ($first.Seen) { Show-Uia 'the real Welcome screen' (Test-Uia $first.Handle) }

        Start-Marked $got
        Start-Sleep -Seconds 5
        Check (@(Get-MarkedApps $exMark).Count -eq 1) 'opening it again brings the open window up: still one copy runs'

        Check (Press-Button $first.Handle 'Install') 'the Install button can be pressed by its name, without the mouse'
        $worked = $null
        foreach ($i in 1..40) { Start-Sleep -Milliseconds 100; $worked = @(Get-ScreenWindows | Where-Object { $_.ProcId -eq $first.ProcId -and $_.Title -like 'RV Friends*' })[0]; if ($worked -and $worked.Title -notlike '*Welcome*') { break } }
        $process = Get-Process -Id $first.ProcId
        [void]$process.CloseMainWindow()
        Start-Sleep -Milliseconds 700
        $unseen = @(Get-ScreenWindows | Where-Object { $_.ProcId -eq $first.ProcId -and $_.Title -like 'RV Friends*' })
        Check (-not $process.HasExited -and $unseen.Count -eq 0) "closing the window during the setup hides it and the setup carries on (it said: $($worked.Title))"
        $until = (Get-Date).AddSeconds(150)
        while ((Get-Date) -lt $until -and ("" + (Read-All $exLog)) -notlike '*setup: ended with code*') { Start-Sleep -Seconds 1; $until = Extend-WhileDownloading $until 150 }
        Check (("" + (Read-All $exLog)) -like '*setup: ended with code 3*') 'the setup ran to its end without a window (code 3: no game on this PC)'
        Start-Process -FilePath $exHome
        $back = Wait-AppWindow $exMark "RV Friends - We couldn't find Project Zomboid*" 60
        Check ($back.Seen -and $back.ProcId -eq $first.ProcId) ('opening it again shows what the setup is waiting for: ' + (Tell-Window $back))
        Save-Screen 'exe-2-after-closing'
        Stop-MarkedApps $exMark

        foreach ($bad in @(@{ What = 'a download that is not the promised file'; File = $newerExe; Sha = ('0' * 64) }, @{ What = 'a newer app that does not start'; File = (Join-Path $env:SystemRoot 'System32\find.exe'); Sha = '' })) {
            Put-Feed '98.0.0' $bad.File $bad.Sha
            Start-Process -FilePath $exHome
            $still = Wait-AppWindow $exMark 'RV Friends - Welcome*' 90
            Check ($still.Seen -and (Hash256 $exHome) -eq (Hash256 $Exe) -and -not (Test-Path -LiteralPath (Join-Path $exBase 'RVFriends.next.exe'))) "$($bad.What): the app stays as it is and opens all the same"
            Stop-MarkedApps $exMark
        }

        Put-Feed '99.0.0' $newerExe
        Start-Process -FilePath $exHome
        $until = (Get-Date).AddSeconds(90)
        while ((Get-Date) -lt $until -and (Get-HomeVersion) -ne '99.0.0') { Start-Sleep -Milliseconds 500 }
        $updated = Wait-AppWindow $exMark 'RV Friends - Welcome*' 90
        Check ($updated.Seen -and (Get-HomeVersion) -eq '99.0.0') ("a newer app took the old one's place and opened by itself: " + (Tell-Window $updated))
        $running = @(Get-MarkedApps $exMark)
        Check ($running.Count -eq 1 -and -not (Test-Marked $exHome)) "one copy runs after the update ($($running.Count)), and it carries no mark either, so Windows does not warn again"
        Check (@(Get-ChildItem -LiteralPath $exBase -Filter 'RVFriends.*.exe').Count -eq 0) 'the old copy is cleared away'
        Stop-MarkedApps $exMark

        Start-Process -FilePath $exHome -ArgumentList '-Undo'
        $undo = Wait-AppWindow $exMark 'RV Friends - Undo the setup*' 60
        Check $undo.Seen ('-Undo opens the Undo question: ' + (Tell-Window $undo))
        Stop-MarkedApps $exMark
        Note ("the app's own notes:`r`n" + (Read-All $exLog))
    } catch { Bad "the start test of the app stopped: $($_.Exception.Message) (line $($_.InvocationInfo.ScriptLineNumber))" }
    finally {
        Stop-MarkedApps $exMark
        foreach ($where in $links.Keys) {
            $lnk = Join-Path $links[$where] 'RV Friends Zomboid.lnk'
            if ((Test-Path -LiteralPath $lnk) -and (New-Object -ComObject WScript.Shell).CreateShortcut($lnk).TargetPath -like "*$exMark*") { Remove-Item -LiteralPath $lnk -Force }
        }
        foreach ($n in $exKeep.Keys) { [Environment]::SetEnvironmentVariable($n, $exKeep[$n]) }
        Remove-Item -LiteralPath $exBase, $exFrom, $exFeed -Recurse -Force -ErrorAction SilentlyContinue
        if ($StartShots -and $EchoScreens -and (Test-Path -LiteralPath $StartShots)) { Write-Pictures $StartShots }
    }
}

# Runs inside -HostStart of tools\check.ps1, with its stand-in game, Steam, tests folder and helper functions.
if ($ExeHost) {
    $exeAtHome = Join-Path $hsBase 'RVFriends.exe'
    New-Item -ItemType Directory -Path (Split-Path $hsJarNew -Parent) -Force | Out-Null
    Copy-Item -LiteralPath $Exe -Destination $exeAtHome
    Copy-Item -LiteralPath $appFile, (Join-Path $root 'gui\RVFriendsHost.ps1') -Destination (Split-Path $hsJarNew -Parent)
    $env:RVF_APP_FEED = ([Uri](Join-Path $hsDir 'no feed')).AbsoluteUri
    $starting = 'RV Friends - Starting the game*'
    $hsAppLog = Join-Path $hsBase 'app-log.txt'
    $hsConsole = Join-Path $hsHome 'Zomboid\console.txt'

    function Get-Runners { return @(Get-CimInstance Win32_Process -Filter "Name = 'powershell.exe'" | Where-Object { $_.CommandLine -like "*$hsMark*-TestRunner*" }) }
    function Start-HostExe {
        Start-Process -FilePath $exeAtHome -WorkingDirectory $hsBase
        $found = Wait-AppWindow $hsMark $offline 90
        if (-not $found.Seen) { Bad ('the app should open on "Couldn''t check for updates": ' + (Tell-Window $found)) }
        return $found
    }
    # The whole page, also the part that has to be scrolled to.
    function Get-PageParts($handle) {
        $top = [System.Windows.Automation.AutomationElement]::FromHandle([IntPtr]$handle)
        return @($top.FindAll([System.Windows.Automation.TreeScope]::Descendants, [System.Windows.Automation.Condition]::TrueCondition))
    }
    function Wait-Said($handle, $like, $seconds) {
        $until = (Get-Date).AddSeconds($seconds)
        do {
            try { if (@(Get-PageParts $handle | Where-Object { $_.Current.Name -like $like }).Count -gt 0) { return $true } } catch {}
            Start-Sleep -Milliseconds 500
        } while ((Get-Date) -lt $until)
        return $false
    }
    function Get-SwitchState($handle, $name) {
        $box = @(Get-PageParts $handle | Where-Object { $_.Current.Name -eq $name -and $_.Current.ControlType.ProgrammaticName -eq 'ControlType.CheckBox' })
        if ($box.Count -ne 1) { return $null }
        return $box[0].GetCurrentPattern([System.Windows.Automation.TogglePattern]::Pattern)
    }
    function Leave-Goodbye { [IO.File]::AppendAllText($hsConsole, "LOG  : General      f:2> GameThread exited..`r`n") }
    function Close-Case { Reset-HostCase; [void](Wait-NoRunner 60) }

    Put-File $hsIni "PVP=false`r`n"
    Remove-Item -LiteralPath (Join-Path $hsTests 'quiet.json') -Force
    Start-StandInSteam 'login-now'
    if (-not (Wait-File $steamLogin 30)) { Bad 'the stand-in Steam did not get as far as "someone is logged in"' }

    $win = Start-HostExe
    if ($win.Seen) {
        Show-Uia 'the app on the host PC' (Test-Uia $win.Handle); Save-Screen 'exe-host-1-home'
        Check (Press-Button $win.Handle 'Play or host') 'on the host PC, Play or host is pressed'
        $after = Wait-AppWindow $hsMark $starting 60
        Check $after.Seen ('Steam shows someone logged in, so the app starts the game and stays open: ' + (Tell-Window $after))
        Check-GameStart 'Play or host' $WANT_READER ''
        Check ((Test-Path -LiteralPath $hsJarHome) -and (Hash256 $hsJarHome) -eq $OUR_JARS['gui\RVFriendsHostAgent.jar']) 'the host add-on in the game is ours, from the app''s own folder'
        Check ((Take-LinkNote 3) -eq '' -and @(Get-StandIns | Where-Object { $_.ProcessName -eq 'steam' }).Count -eq 1) 'the start was not handed to Steam''s link, and Steam was not started a second time'
        if ($after.Seen) { Show-Uia 'the app while the game starts for hosting' (Test-Uia $after.Handle); Save-Screen 'exe-host-2-starting'; Check-ReaderNote $after.Handle 'with the reader in the game' $true }
        Check (@(Get-CimInstance Win32_Process -Filter "Name = 'powershell.exe'" | Where-Object { $_.CommandLine -like "*$hsMark*" -and $_.CommandLine -notlike '*-TestRunner*' }).Count -eq 0) 'the old app''s window never opened, and no PowerShell is left behind'
    }
    Stop-MarkedApps $hsMark
    Check (@(Get-StandIns | Where-Object { $_.ProcessName -eq 'ProjectZomboid64' }).Count -ge 1) 'the app is closed and the game goes on'

    $noteWas = Read-All $gameNote
    $win = Start-HostExe
    if ($win.Seen) {
        Check (Press-Button $win.Handle 'Play or host') 'with the game open, Play or host is pressed'
        $open = Wait-AppWindow $hsMark 'RV Friends - Project Zomboid is already open*' 30
        Check ($open.Seen -and @(Get-StandIns | Where-Object { $_.ProcessName -eq 'ProjectZomboid64' }).Count -eq 1 -and (Read-All $gameNote) -ceq $noteWas) ('the app says that the game is open and starts no second one: ' + (Tell-Window $open))
    }
    Close-Case

    $deskDir = Join-Path $hsDir 'Host Desk'; $logsDir = Join-Path $hsHome 'Zomboid\Logs'
    New-Item -ItemType Directory -Path $deskDir, $logsDir -Force | Out-Null
    Put-File (Join-Path $hsBase 'host-desk-folder.txt') ($deskDir + "`r`n")
    $win = Start-HostExe
    if ($win.Seen) {
        Check (Press-Button $win.Handle 'Checks and last game') 'Checks and last game is pressed'
        $page = Wait-AppWindow $hsMark 'RV Friends - Host a game*' 30
        Check ($page.Seen -and (Wait-Said $page.Handle 'Nothing checked yet' 60)) ('the Hosting page opens and its checks come back: ' + (Tell-Window $page))
        Check (Wait-Said $page.Handle 'Not checked this time' 5) 'what the checks could not look at (the stand-in game has no version yet) is not called fine'
        Check ((Wait-Said $page.Handle 'Your last game' 10) -and (Wait-Said $page.Handle 'The next game you start here gets a report*' 10)) 'there is no report of a last game yet, and the page says how to get one'
        Show-Uia 'the Hosting page' (Test-Uia $page.Handle); Save-Screen 'exe-host-3-page'
        Check (Press-Button $page.Handle 'Host now') 'Host now is pressed'
        $after = Wait-AppWindow $hsMark $starting 60
        Check ($after.Seen -and (Wait-Said $after.Handle 'This game gets a report' 60)) ('the game starts, and the app says that it gets a report: ' + (Tell-Window $after))
        [void](Wait-File $gameNote 30)
        $session = Get-LastSessionId
        $stamp = (Get-Date).ToString('yyyy-MM-dd_HH-mm')
        Put-File (Join-Path $logsDir "${stamp}_DebugLog.txt") "[17-12-26 21:10:01.000] LOG  : Mod          f:0> loading RVFFixes.`r`n[17-12-26 21:10:02.000] LOG  : General      f:0> [RVFFixes] 1.5.0 loaded.`r`n[17-12-26 21:31:00.000] LOG  : General      f:1500> GameThread exited.`r`n"
        Put-File (Join-Path $logsDir "${stamp}_DebugLog-server.txt") "[17-12-26 21:31:01.000] LOG  : General      f:0 st:9,000> Host user disconnected, stopping the server`r`n[17-12-26 21:31:02.000] LOG  : General      f:0 st:9,001> Saving finish`r`n"
        [IO.File]::WriteAllText($hsConsole, "LOG  : General      f:0> a game with the host desk`r`nLOG  : General      f:1> the world runs`r`n")
        Check (Wait-Said $after.Handle 'You''re in. Have fun!' 30) 'the app follows the game into the world'
        Leave-Goodbye
        Stop-StandIn 'ProjectZomboid64' $hsGame
        Check (Wait-NoRunner 90) 'the game is quit; the helper writes the report and ends'
        $report = Read-Json (Join-Path $deskDir "games\$session\report.json")
        Check ($report -and $report.ending -ceq 'clean' -and $report.button -ceq 'Host now' -and $report.hosted -eq $true -and $report.server_saved -eq $true) "the report says Host now, a clean ending and a saved server (ending: $($report.ending), button: $($report.button))"
        $back = Wait-AppWindow $hsMark $offline.Replace("Couldn't check for updates", 'Ready to play') 30
        Check $back.Seen ('the app is back on Home by itself: ' + (Tell-Window $back))
        Check ((Press-Button $back.Handle 'Checks and last game') -and (Wait-Said $back.Handle 'It ended cleanly' 30) -and (Wait-Said $back.Handle 'Your server saved before it stopped' 5)) 'and the Hosting page tells how that game went'
        Save-Screen 'exe-host-4-last-game'
        $later = Join-Path $deskDir ('games\' + (Get-Date).AddMinutes(1).ToString('yyyyMMdd-HHmmss'))
        Put-File (Join-Path $later 'report.json') ((Read-All (Join-Path $deskDir "games\$session\report.json")) -replace '"server_saved":\s*true', '"server_saved": false')
        Check (Wait-Said $back.Handle 'Your server stopped without saving' 30) 'a report that arrives while the page is open shows by itself'
    }
    Close-Case
    Remove-Item -LiteralPath (Join-Path $hsBase 'host-desk-folder.txt') -Force

    Put-Test 'quiet' 'Quiet log' @{ game_java_options = @('-Xlog:safepoint:file=gclogs/quiet-%p.log'); folders = @('{game}\gclogs') }
    Put-Test 'changes' 'Changes the game' @{ game_java_options = @('-Drvf.test=one two'); server_java_options = @('-Drvf.server=yes') }
    $win = Start-HostExe
    if ($win.Seen) {
        Check (Press-Button $win.Handle 'Play or host') 'with two new tests, Play or host is pressed'
        $ask = Wait-AppWindow $hsMark 'RV Friends - Start the 2 new tests with the game*' 40
        Check ($ask.Seen -and -not (Test-Path -LiteralPath $gameNote)) ('the app asks about them before it starts anything: ' + (Tell-Window $ask))
        if ($ask.Seen) {
            Show-Uia 'the question about new tests' (Test-Uia $ask.Handle); Save-Screen 'exe-host-5-new-tests'
            Check (@(Get-PageParts $ask.Handle | Where-Object { $_.Current.Name -like 'It also changes how the game runs*' }).Count -eq 1) 'one of the two is said to change how the game runs'
            Check (Press-Button $ask.Handle 'Yes, start them too') 'Yes, start them too is pressed'
            $after = Wait-AppWindow $hsMark $starting 90
            Check-TestsStart 'Play or host with tests' @('-Drvf.test=one two', '-Xlog:safepoint:file=gclogs/quiet-%p.log') '"-Drvf.server=yes"'
            Check ($after.Seen -and (Wait-Said $after.Handle 'Recording: Quiet log' 60) -and (Wait-Said $after.Handle 'Recording: Changes the game' 5)) 'the app names both'
            Stop-StandIn 'ProjectZomboid64' $hsGame
            Check ((Wait-NoRunner 90) -and (Read-TestNote 'quiet').state -ceq 'stopped') 'the game closes right after its start, so the tests are switched off'
        }
    }
    Close-Case
    $win = Start-HostExe
    if ($win.Seen) {
        Check ((Press-Button $win.Handle 'Checks and last game') -and (Wait-Said $win.Handle 'Switched off: the game closed right after*' 40)) 'the Hosting page says that they were switched off'
        $quiet = Get-SwitchState $win.Handle 'Quiet log'
        if (-not $quiet) { Bad 'the Hosting page should have a switch for Quiet log' }
        else {
            Check ("$($quiet.Current.ToggleState)" -eq 'Off') 'its switch is off'
            $answers = Join-Path $hsBase 'tests-answers.json'
            (Get-SwitchState $win.Handle 'Ask me before a new test runs').Toggle()
            $until = (Get-Date).AddSeconds(30)
            while ((Get-Date) -lt $until -and (Read-Json $answers).ask -ne $false) { Start-Sleep -Milliseconds 500 }
            Check ((Read-Json $answers).ask -eq $false) 'Ask me before a new test runs is switched off with the keyboard''s way, and that is kept'
        }
        Save-Screen 'exe-host-6-tests'
    }
    Close-Case
    Get-ChildItem -LiteralPath $hsTests -Filter '*.json' -File | Remove-Item -Force

    Invoke-Soon { Rename-Item -LiteralPath (Join-Path $hsJre 'bin\instrument.dll') -NewName 'instrument.dll.off' }
    Stop-StandIn 'steam' $hsSteam
    Start-StandInSteam 'never-login'
    $win = Start-HostExe
    if ($win.Seen) {
        Check (Press-Button $win.Handle 'Play or host') 'with Steam open but nobody logged in, Play or host is pressed'
        $wait = Wait-AppWindow $hsMark 'RV Friends - Waiting for Steam*' 30
        Check $wait.Seen ('the app waits for Steam: ' + (Tell-Window $wait))
        $ask = Wait-AppWindow $hsMark 'RV Friends - Is Steam ready*' 60
        Check ($ask.Seen -and -not (Test-Path -LiteralPath $gameNote)) ('then it asks, and has not started the game: ' + (Tell-Window $ask))
        if ($ask.Seen) {
            Save-Screen 'exe-host-7-is-steam-ready'
            Check (Press-Button $ask.Handle 'Start the game') 'Start the game is pressed there'
            $after = Wait-AppWindow $hsMark $starting 60
            Check-GameStart 'on the word of the person at the PC, with a Java that can''t load add-ons' '' ''
            Check ($after.Seen -and (Wait-Said $after.Handle $READER_OFF_TEXT 60)) 'the app says what to do if the server stops at "Downloaded X of Y"'
        }
    }
    Close-Case
    Invoke-Soon { Rename-Item -LiteralPath (Join-Path $hsJre 'bin\instrument.dll.off') -NewName 'instrument.dll' }

    $oldSteam = @(Get-StandIns | Where-Object { $_.ProcessName -eq 'steam' } | ForEach-Object { $_.Id })
    Stop-StandIn 'steam' $hsSteam
    Remove-Item -LiteralPath $steamNote, $steamLogin, (Join-Path $hsSteam 'login-now.txt'), (Join-Path $hsSteam 'never-login.txt') -Force -ErrorAction SilentlyContinue
    if (-not (Test-Path $activeKey)) { New-Item -Path $activeKey -Force | Out-Null }
    Set-ItemProperty -Path $activeKey -Name 'pid' -Value $(if ($oldSteam.Count -gt 0) { [int]$oldSteam[0] } else { 4 }) -Type DWord
    Set-ItemProperty -Path $activeKey -Name 'ActiveUser' -Value 9999 -Type DWord
    $win = Start-HostExe
    if ($win.Seen) {
        Check (Press-Button $win.Handle 'Play or host') 'with Steam closed (by force, its old notes still there), Play or host is pressed'
        $wait = Wait-AppWindow $hsMark 'RV Friends - Opening Steam first*' 30
        Check $wait.Seen ('the app opens Steam first: ' + (Tell-Window $wait))
        Start-Sleep -Seconds 4
        Check (-not (Test-Path -LiteralPath $gameNote) -or (Test-Path -LiteralPath $steamLogin)) 'what the closed Steam left behind does not count as a login'
        $after = Wait-AppWindow $hsMark $starting 90
        Check-GameStart 'Steam closed at first' $WANT_READER ''
        Check ((Test-Path -LiteralPath $gameNote) -and (Test-Path -LiteralPath $steamLogin) -and (Get-Item -LiteralPath $gameNote).LastWriteTimeUtc -gt (Get-Item -LiteralPath $steamLogin).LastWriteTimeUtc) 'the game was started by itself, after Steam showed the login and not before'
    }
    Close-Case

    Stop-StandIn 'steam' $hsSteam
    Set-ItemProperty -Path $steamKey -Name 'SteamPath' -Value (Join-Path $hsDir 'No Steam Here')
    $win = Start-HostExe
    if ($win.Seen) {
        Check (Press-Button $win.Handle 'Play or host') 'with Steam closed and its program not to be found, Play or host is pressed'
        $trouble = Wait-AppWindow $hsMark 'RV Friends - Open Steam first*' 30
        Check ($trouble.Seen -and -not (Test-Path -LiteralPath $gameNote)) ('the app asks to open Steam, and starts nothing: ' + (Tell-Window $trouble))
    }
    Close-Case
    Set-ItemProperty -Path $steamKey -Name 'SteamPath' -Value $hsSteam

    Remove-Item -LiteralPath (Join-Path $hsGame 'zbNative.dll') -Force
    $win = Start-HostExe
    if ($win.Seen) {
        Check (Press-Button $win.Handle 'Play or host') 'with a ZombieBuddy file missing, Play or host is pressed'
        $trouble = Wait-AppWindow $hsMark "RV Friends - The mod loader isn't in the game folder*" 30
        Check ($trouble.Seen -and -not (Test-Path -LiteralPath $gameNote) -and @(Get-StandIns).Count -eq 0) ('the app explains it and starts neither the game nor Steam: ' + (Tell-Window $trouble))
    }
    Close-Case
    Put-File (Join-Path $hsGame 'zbNative.dll') 'stand-in for zbNative.dll'
    . (Join-Path $PSScriptRoot 'check-watch.ps1')
    . (Join-Path $PSScriptRoot 'check-world.ps1')
    . (Join-Path $PSScriptRoot 'check-join.ps1')
    . (Join-Path $PSScriptRoot 'check-card.ps1')
    . (Join-Path $PSScriptRoot 'check-graphics-page.ps1')
    Note ("the app's own notes:`r`n" + (Read-All $hsAppLog))
}
