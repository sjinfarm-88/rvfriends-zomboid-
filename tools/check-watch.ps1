Add-Type -Namespace RVFTest -Name Spot -MemberDefinition @'
[DllImport("user32.dll")] static extern IntPtr WindowFromPoint(System.Drawing.Point at);
[DllImport("user32.dll")] static extern IntPtr GetAncestor(IntPtr window, uint which);
[DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr window, out System.Drawing.Rectangle edges);
public static long[] Edges(long window) { System.Drawing.Rectangle r; GetWindowRect(new IntPtr(window), out r); return new long[] { r.X, r.Y, r.Width, r.Height }; }
public static long WindowAt(int x, int y) { return GetAncestor(WindowFromPoint(new System.Drawing.Point(x, y)), 2).ToInt64(); }
'@ -ReferencedAssemblies System.Drawing

$wwDir = Join-Path $hsDir 'workshop'; $wwItems = Join-Path $wwDir 'items.json'; $wwPort = Join-Path $wwDir 'port.txt'; $wwLog = Join-Path $wwDir 'asked.txt'
$wwServerLog = Join-Path $hsHome ('Zomboid\Logs\' + (Get-Date).ToString('yyyy-MM-dd_HH-mm') + '_DebugLog-server.txt')
$wwNews = Join-Path $hsBase 'host-news.json'; $wwGameWindow = Join-Path $hsGame 'stand-in-window.txt'; $wwServerStop = Join-Path $hsGame 'stand-in-server-stop.txt'
$wwJava = Join-Path $hsGame 'StandInServer.java'; $wwSetupRan = Join-Path $hsBase 'stand-in-setup-ran.txt'
$wwKeep = @{}
foreach ($n in 'RVF_WORKSHOP', 'RVF_WATCH_SECONDS', 'RVF_WATCH_LOOK_SECONDS', 'RVF_SAVE_AND_RESTART') { $wwKeep[$n] = [Environment]::GetEnvironmentVariable($n) }
$wwKnown = @{}
function Set-Mod($id, $title, $content, $minutesAgo) {
    $wwKnown[$id] = @{ title = $title; hcontent_file = "$content"; time_updated = [DateTimeOffset]::UtcNow.AddMinutes(-$minutesAgo).ToUnixTimeSeconds() }
    Put-File "$wwItems.new" ($wwKnown | ConvertTo-Json)
    Move-Item -LiteralPath "$wwItems.new" -Destination $wwItems -Force
}
function Get-Questions { return @((Read-All $wwLog) -split "`n" | Where-Object { $_ }).Count }
function Wait-Questions($more, $seconds) {
    $until = (Get-Date).AddSeconds($seconds); $goal = (Get-Questions) + $more
    while ((Get-Date) -lt $until -and (Get-Questions) -lt $goal) { Start-Sleep -Milliseconds 300 }
    return ((Get-Questions) -ge $goal)
}
function Start-StandInServer {
    Remove-Item -LiteralPath $wwServerStop -Force -ErrorAction SilentlyContinue
    Start-Process -FilePath (Join-Path $hsJre 'bin\java.exe') -ArgumentList "`"$wwJava`" `"$wwServerStop`" -coop -servername RVFriendsSPMP" -WindowStyle Hidden
}
function Wait-ServerGone { $until = (Get-Date).AddSeconds(30); while ((Get-Date) -lt $until -and @(Get-WatchServers).Count -gt 0) { Start-Sleep -Milliseconds 300 }; return (@(Get-WatchServers).Count -eq 0) }
function Get-WatchServers { return @(Get-CimInstance Win32_Process -Filter "Name = 'java.exe'" | Where-Object { $_.CommandLine -like '*StandInServer.java*' }) }
function Get-Watchers { return @(Get-MarkedApps $hsMark | Where-Object { $_.CommandLine -like '*-HostWatch*' }) }
function Wait-Sign($seconds) {
    $until = (Get-Date).AddSeconds($seconds)
    do { $sign = @(Get-ScreenWindows | Where-Object { $_.Title -eq 'RV Friends sign' }); if ($sign.Count -gt 0) { return $sign[0] }; Start-Sleep -Milliseconds 200 } while ((Get-Date) -lt $until)
    return $null
}
function Test-Unsaid($handle, $like) { return @(Get-PageParts $handle | Where-Object { $_.Current.Name -like $like }).Count -eq 0 }

function Press-Soon($handle, $name) {
    $until = (Get-Date).AddSeconds(10)
    do { if (Press-Button $handle $name) { return $true }; Start-Sleep -Milliseconds 300 } while ((Get-Date) -lt $until)
    return $false
}

$cantJoin = "New friends can't join until you host again"
try {
    New-Item -ItemType Directory -Path $wwDir, (Split-Path $wwServerLog) -Force | Out-Null
    Put-File $wwJava 'class StandInServer { public static void main(String[] a) throws Exception { java.io.File stop = new java.io.File(a[0]); while (!stop.exists()) Thread.sleep(200); } }'
    Put-File $hsIni "PVP=false`r`nWorkshopItems=101;102;103`r`n"
    Put-File $wwServerLog ((Get-Date).AddMinutes(-3).ToString('[dd-MM-yy HH:mm:ss.fff]') + " LOG  : General      f:812 st:9,001> Saving finish`r`n")
    Put-File $wwGameWindow "$wwServerLog`r`nsaves"
    Put-File (Join-Path $hsBase 'app\installer\RVFriendsAllInOne.ps1') "param([Parameter(ValueFromRemainingArguments = `$true)]`$rest)`r`nSet-Content -LiteralPath '$wwSetupRan' -Value 'ran'`r`nexit 0`r`n"
    Put-File (Join-Path $hsBase 'app\version.txt') $ver
    foreach ($id in '101', '102', '103') { Set-Mod $id "Mod $id" "${id}1" 5000 }
    $wwServer = Start-Process -FilePath (Get-Command python.exe).Source -ArgumentList "`"$(Join-Path $PSScriptRoot 'stand_in_workshop.py')`" `"$wwItems`" `"$wwPort`" `"$wwLog`"" -WindowStyle Hidden -PassThru
    $env:RVF_WORKSHOP = "http://127.0.0.1:$(Read-Port $wwPort)/"; $env:RVF_WATCH_SECONDS = '4'; $env:RVF_WATCH_LOOK_SECONDS = '1'
    if (@(Get-StandIns | Where-Object { $_.ProcessName -eq 'steam' }).Count -eq 0) { Start-StandInSteam 'login-now'; [void](Wait-File $steamLogin 30) }

    $win = Start-HostExe
    if (-not $win.Seen) { throw 'the app did not open' }
    Check (Press-Button $win.Handle 'Play or host') 'mod updates: Play or host is pressed'
    [void](Wait-File $gameNote 60)
    Start-Sleep -Seconds 5
    Check (@(Get-Watchers).Count -eq 1 -and -not (Test-Path -LiteralPath $wwLog)) 'one watcher runs beside the game, and asks nothing before the server starts'
    Set-Mod '101' 'Mod 101' '1012' 0
    Start-Sleep -Seconds 2
    Start-StandInServer
    Check ((Wait-Questions 1 40) -and -not (Test-Path -LiteralPath $wwNews)) 'the server starts: from then on the watcher asks now and then, and a mod that updated just before the server started is no news'
    $gameWindow = @(Get-ScreenWindows | Where-Object { $_.Title -eq 'Stand-in game' })[0]
    (New-Object -ComObject WScript.Shell).AppActivate($gameWindow.ProcId) | Out-Null
    Start-Sleep -Milliseconds 700
    $frontBefore = @(Get-ScreenWindows | Where-Object { $_.Front })[0]

    Set-Mod '103' 'Clip Space' '1031' 0
    $sign = Wait-Sign 30
    Check ($null -ne $sign) 'a mod gets a new time on the Workshop: the sign shows over the game'
    if ($sign) {
        Start-Sleep -Milliseconds 1200
        $edges = [RVFTest.Spot]::Edges($sign.Handle); $gameEdges = [RVFTest.Spot]::Edges($gameWindow.Handle)
        Save-Screen 'exe-watch-1-sign'
        $frontNow = @(Get-ScreenWindows | Where-Object { $_.Front })[0]
        Check ($frontBefore.Handle -eq $frontNow.Handle) "the window in front stays in front ('$($frontNow.Title)')"
        $under = [RVFTest.Spot]::WindowAt([int](($edges[0] + $edges[2]) / 2), [int](($edges[1] + $edges[3]) / 2))
        Check ($under -ne $sign.Handle -and $under -ne 0) 'a click on the sign goes to what is under it'
        Check ($edges[0] -gt $gameEdges[0] -and $edges[1] -gt $gameEdges[1] -and $edges[0] -lt $gameEdges[0] + 200) "the sign is in the upper left of the game's window (sign: $($edges -join ','); game: $($gameEdges -join ','))"
    }
    Check (Wait-Said $win.Handle $cantJoin 15) "the app's window turns to its Hosting page by itself and says that new friends can't join"
    Check ((Wait-Said $win.Handle 'Clip Space at * can keep playing.' 5) -and (Wait-Said $win.Handle 'Your world was saved at *' 5)) 'with the mod, the time and the last save'
    Show-Uia 'the card about updated mods' (Test-Uia $win.Handle)
    $until = (Get-Date).AddSeconds(30); while ((Get-Date) -lt $until -and (Wait-Sign 0)) { Start-Sleep -Milliseconds 500 }
    Check ($null -eq (Wait-Sign 0)) 'the sign went away by itself'
    Check ((Press-Soon $win.Handle 'Not now') -and (Test-Unsaid $win.Handle $cantJoin)) 'Not now takes the card away'
    Check ((Wait-Questions 2 30) -and (Test-Unsaid $win.Handle $cantJoin) -and $null -eq (Wait-Sign 1)) 'and it stays away, with no second sign for the same mod'
    $wwUsers = $wwServerLog.Replace('_DebugLog-server.txt', '_user.txt')
    function Add-FailedTry {
        $now = Get-Date; $stamp = { param($time) $time.ToString('[dd-MM-yy HH:mm:ss.fff]') }
        [IO.File]::AppendAllText($wwUsers, "$(& $stamp $now.AddSeconds(-1)) 76561190000000003 `"Sam`" attempting to join.`r`n$(& $stamp $now.AddSeconds(-1)) 76561190000000003 `"Sam`" allowed to join.`r`n$(& $stamp $now) Connection disconnect index=1 guid=1 id=76561190000000003.`r`n")
    }
    (New-Object -ComObject WScript.Shell).AppActivate($gameWindow.ProcId) | Out-Null
    Add-FailedTry
    Check ((Wait-Said $win.Handle 'Sam couldn''t join, last at *' 30) -and $null -eq (Wait-Sign 2)) 'a friend is stopped at the mods: the Hosting page says so, and one try is no reason for a sign'
    Check (Wait-Said $win.Handle 'Stopped at the mods. Most likely Clip Space: updated at *' 5) 'with the mod that was updated since the start as the likely reason'
    Add-FailedTry
    $sign = Wait-Sign 20; if ($sign) { Start-Sleep -Milliseconds 900; Save-Screen 'exe-guests-1-sign' }
    Check ($null -ne $sign -and (Read-All $hsAppLog) -like '*a friend can''t get in, 2 tries*') 'the second try fails too: the sign shows over the game'
    Check (Wait-Said $win.Handle 'Sam couldn''t join, 2 tries, last at *' 20) 'and the page counts both'
    Check ((Press-Soon $win.Handle 'Show the tries') -and (Wait-Said $win.Handle '*stopped at the mods, after 1 s*' 5)) 'Show the tries lists them'
    Show-Uia 'the page with a friend who can''t get in' (Test-Uia $win.Handle); Save-Screen 'exe-guests-2-page'
    $until = (Get-Date).AddSeconds(30); while ((Get-Date) -lt $until -and (Wait-Sign 0)) { Start-Sleep -Milliseconds 500 }
    (New-Object -ComObject WScript.Shell).AppActivate($gameWindow.ProcId) | Out-Null
    Add-FailedTry
    Check ((Wait-Said $win.Handle 'Sam couldn''t join, 3 tries*' 20) -and $null -eq (Wait-Sign 4)) 'a third try only shows on the page: one sign for each friend and evening'
    Check (-not ((Read-All $hsAppLog) -like '*Sam*' -or (Read-All $hsAppLog) -like '*7656119*')) 'the app''s own notes hold no friend''s name or Steam number'
    Set-Mod '103' 'Clip Space' '1032' 0
    Check (Wait-Said $win.Handle 'A mod updated since you started' 30) 'the same mod updates once more: the card is back'
    (New-Object -ComObject WScript.Shell).AppActivate($win.ProcId) | Out-Null
    Set-Mod '101' 'Guns of Marz' '1013' 0
    Check ((Wait-Said $win.Handle '2 mods updated since you started' 30) -and (Wait-Said $win.Handle 'Clip Space at * Guns of Marz at *' 5)) 'one more mod: the card is back, with both'
    Start-Sleep -Seconds 1
    Check ($null -eq (Wait-Sign 2)) 'no sign lies over the card while the app is in front'
    Save-Screen 'exe-watch-2-card'
    Check ((Wait-Said $win.Handle 'When it suits you, quit the game and press Host now here.*' 5) -and (Test-Unsaid $win.Handle 'Save and restart')) 'the card says what to do, and has no Save and restart yet'

    Remove-Item -LiteralPath $gameNote -Force
    Get-StandIns | Where-Object { $_.ProcessName -eq 'ProjectZomboid64' } | Stop-Process -Force
    $pressed = $false; $until = (Get-Date).AddSeconds(30); while ((Get-Date) -lt $until -and -not $pressed) { $pressed = Press-Button $win.Handle 'Host now'; Start-Sleep -Milliseconds 300 }
    $saving = Wait-AppWindow $hsMark 'RV Friends - Your server is still saving*' 20
    Start-Sleep -Seconds 4
    Check ($pressed -and $saving.Seen -and @(Get-WatchServers).Count -eq 1 -and -not (Test-Path -LiteralPath $wwSetupRan) -and -not (Test-Path -LiteralPath $gameNote)) ('the game is gone, its server still saves: Host now waits for it, and changes nothing yet: ' + (Tell-Window $saving))
    Put-File $wwServerStop 'stop'
    Check ((Wait-File $wwSetupRan 30) -and (Wait-File $gameNote 60)) 'the server ends: the new versions come first, and then the game starts'
    Close-Case

    $env:RVF_SAVE_AND_RESTART = '1'
    Remove-Item -LiteralPath $wwSetupRan, $wwNews -Force -ErrorAction SilentlyContinue
    if (@(Get-StandIns | Where-Object { $_.ProcessName -eq 'steam' }).Count -eq 0) { Start-StandInSteam 'login-now'; [void](Wait-File $steamLogin 30) }
    $win = Start-HostExe
    Check (Press-Soon $win.Handle 'Play or host') 'with Save and restart switched on, Play or host is pressed'
    [void](Wait-File $gameNote 60)
    Start-StandInServer
    [void](Wait-Questions 1 40); Start-Sleep -Seconds 2
    Set-Mod '103' 'Clip Space' '1034' 0
    Check (Wait-Said $win.Handle $cantJoin 40) 'a mod updates, and the card shows'
    Remove-Item -LiteralPath $gameNote -Force
    Check (Press-Soon $win.Handle 'Save and restart') 'Save and restart is pressed'
    Check (Wait-ServerGone) 'the game was asked to close as its window''s cross does, and its server saved and ended'
    Check ((Wait-File $wwSetupRan 30) -and (Wait-File $gameNote 90)) 'then the setup gets the new versions, and the game opens again'
    $after = Wait-AppWindow $hsMark $starting 30
    Check ($after.Seen -and -not (Test-Path -LiteralPath $wwNews) -and @(Get-Watchers).Count -eq 1) ('nothing is left of the old news, and one watcher runs beside the new game: ' + (Tell-Window $after))

    Put-File $wwGameWindow "$wwServerLog`r`ndeaf"
    Leave-Goodbye
    Stop-StandIn 'ProjectZomboid64' $hsGame
    $until = (Get-Date).AddSeconds(20); while ((Get-Date) -lt $until -and @(Get-Watchers).Count -gt 0) { Start-Sleep -Milliseconds 300 }
    Check (@(Get-Watchers).Count -eq 0) 'the watcher ends with its game'
    Remove-Item -LiteralPath $gameNote -Force
    Put-File $wwServerLog ((Get-Date).AddMinutes(-9).ToString('[dd-MM-yy HH:mm:ss.fff]') + " LOG  : General      f:812 st:9,001> Saving finish`r`n")
    $home1 = Wait-AppWindow $hsMark 'RV Friends - Ready to play*' 30
    Check (Press-Button $home1.Handle 'Play or host') 'once more Play or host, now with a game that does not close when it is asked to'
    [void](Wait-File $gameNote 60)
    Start-StandInServer
    [void](Wait-Questions 1 40); Start-Sleep -Seconds 2
    Set-Mod '103' 'Clip Space' '1033' 0
    Check ((Wait-Said $home1.Handle $cantJoin 40) -and (Press-Soon $home1.Handle 'Save and restart')) 'a mod updates, and Save and restart is pressed'
    $slow = Wait-AppWindow $hsMark 'RV Friends - Please quit the game yourself*' 120
    Check ($slow.Seen -and @(Get-StandIns | Where-Object { $_.ProcessName -eq 'ProjectZomboid64' }).Count -eq 1) ('the app ends nothing by force, it asks to quit by hand: ' + (Tell-Window $slow))
    Remove-Item -LiteralPath $gameNote -Force
    Stop-StandIn 'ProjectZomboid64' $hsGame
    $unsaved = Wait-AppWindow $hsMark "RV Friends - Your server's last save wasn't seen*" 60
    Check ($unsaved.Seen -and -not (Test-Path -LiteralPath $gameNote)) ('the server ended without a word about saving: the app says so and starts nothing yet: ' + (Tell-Window $unsaved))
    Check ((Press-Soon $unsaved.Handle 'Host now') -and (Wait-File $gameNote 60)) 'Host now starts the game then'
    Close-Case

    $env:RVF_WATCH_SECONDS = '900'; $env:RVF_WORKSHOP = ''
    Put-File $hsIni ("WorkshopItems=" + (((Read-All (Join-Path $root 'installer\playset-items.txt')) -split '[;\r\n]+' | Where-Object { $_ -match '^\d+$' }) -join ';') + "`r`n")
    function Measure-Watcher($seconds) {
        $proc = Get-Process -Id @(Get-Watchers)[0].ProcessId; $cpu = $proc.TotalProcessorTime.TotalMilliseconds
        Start-Sleep -Seconds $seconds
        $proc.Refresh()
        return @{ Cpu = $proc.TotalProcessorTime.TotalMilliseconds - $cpu; Own = [math]::Round($proc.PrivateMemorySize64 / 1MB); Whole = [math]::Round($proc.WorkingSet64 / 1MB); All = $proc.TotalProcessorTime.TotalMilliseconds }
    }
    foreach ($between in 900, 6) {
        $env:RVF_WATCH_SECONDS = "$between"
        Start-Process -FilePath (Join-Path $hsGame 'ProjectZomboid64.exe') -WorkingDirectory $hsGame
        [void](Wait-File $gameNote 30)
        Start-Process -FilePath $exeAtHome -ArgumentList '-HostWatch' -WorkingDirectory $hsBase
        Start-Sleep -Seconds 12
        Start-StandInServer
        Start-Sleep -Seconds 8
        $cost = Measure-Watcher 60
        if ($between -eq 900) { $lookCost = $cost.Cpu / 60; Note ("what the watcher costs: 60 looks at the server in 60 s took $([math]::Round($cost.Cpu)) ms of one processor core ($([math]::Round($lookCost, 1)) ms a look, one a minute in a real game); memory $($cost.Own) MB of its own, $($cost.Whole) MB in all; $([math]::Round($cost.All)) ms since its start") }
        else { Note ("  with a question to the real Workshop every $between s: $([math]::Round($cost.Cpu)) ms in 60 s, so about $([math]::Round(($cost.Cpu - 60 * $lookCost) / (60 / $between))) ms a question (one in 15 minutes in a real game); memory $($cost.Own) MB of its own, $($cost.Whole) MB in all") }
        Close-Case
        Put-File $wwServerStop 'stop'; [void](Wait-ServerGone)
    }
} catch { Bad "the check of mod updates while hosting stopped: $($_.Exception.Message) (line $($_.InvocationInfo.ScriptLineNumber))" }
finally {
    Close-Case
    Put-File $wwServerStop 'stop'
    if ($wwServer) { Stop-Process -Id $wwServer.Id -Force -ErrorAction SilentlyContinue }
    foreach ($n in $wwKeep.Keys) { [Environment]::SetEnvironmentVariable($n, $wwKeep[$n]) }
    [void](Wait-ServerGone)
    Remove-Item -LiteralPath $wwGameWindow, $wwServerStop -Force -ErrorAction SilentlyContinue
}
