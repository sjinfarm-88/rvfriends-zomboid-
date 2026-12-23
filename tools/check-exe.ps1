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
        Start-Marked $got
        $first = Wait-AppWindow $exMark 'RV Friends - Welcome*' 90
        Save-Screen 'exe-1-first-start'
        Check ($first.Seen -and -not $first.Minimized) ('a file straight from the browser opens on Welcome: ' + (Tell-Window $first))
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
        while ((Get-Date) -lt $until -and ("" + (Read-All $exLog)) -notlike '*setup: ended with code*') { Start-Sleep -Seconds 1 }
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
