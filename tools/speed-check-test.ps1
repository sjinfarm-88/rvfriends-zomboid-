$ErrorActionPreference = 'Stop'

$speedCheck = Join-Path $PSScriptRoot 'speed-check.ps1'
$hostProgram = (Get-Process -Id $PID).Path
$sandbox = Join-Path ([IO.Path]::GetTempPath()) ('speed-check-test-' + [guid]::NewGuid().ToString('N'))
$Invariant = [Globalization.CultureInfo]::InvariantCulture
$SessionsTheToolKeeps = 100

$UsualHandlers = @{ 'ProjectALife/Core/ALifeHandlers' = 280; 'ADW.Runtime.pumpTime' = 240 }

function Get-Stamp([datetime]$at) { return $at.ToString('dd-MM-yy HH:mm:ss', $Invariant) + '.097' }

function New-WindowLine([datetime]$at, [int]$updates, [double]$workMs, [int]$modCount, $onTickHandlers, [string]$hostedMark, [switch]$Server, [switch]$SmoothingOff) {
    $onTick = @($onTickHandlers.Keys | Sort-Object { -$onTickHandlers[$_] } | ForEach-Object { "!#7 $_=$($onTickHandlers[$_])ms/$updates" }) -join ' '
    $source = if ($Server) { 'LOG  : Lua          f:500' + $hostedMark + '> ' } else { 'LOG  : General      f:500' + $hostedMark + '> [LetMeDrive]     ' }
    $smoothing = if ($SmoothingOff) { 'OFF' } else { 'on' }
    return ('[{0}] {1}[LetMeDrive] {6} fps 28; ticks {2}, stalls>=33ms with arrivals 35 / without 142, longest tick 85 ms, freezes 0; squares arrived 5096 drained 1466 dropped 3236 (0 moved), depth 459, longest drain 7 ms; gc calls blocked 0 passed 1; shed 0; captured 80, load position 289/{3}; engine work avg {4} max 82 ms; marginal frames 12/277 (work 0-1 ms over the 33.3 ms target); render wait avg 0.0 max 3 ms; OnTick top: {5}; OnRenderTick top: #1 onJoypadRenderTick=30ms/2700; OnPlayerUpdate top: #9 PRPGE_Tick.RunPlayer=18ms/{2}; LoadGridsquare top: #20 ProjectALife/Core/ALifeHandlers=5000ms/37277.' -f
        (Get-Stamp $at), $source, $updates, $modCount, $workMs.ToString('0.0', $Invariant), $onTick, $smoothing)
}

function Write-SessionLog {
    param([string]$Name, [datetime]$Start, [int]$Windows = 60, [int]$Updates = 280, [double]$WorkMs = 30, [int]$CommittedMiB = 30000,
          [string[]]$ModIds = @('ModA', 'ModB', 'ModC'), [string[]]$ModIdsOfAnEarlierLoad = @(), $Handlers = $UsualHandlers, [string]$HostedMark = '',
          [int]$PausedWindows = 0, [int]$WindowsAtHalfSpeed = 0, [int]$WindowsAfterAHaltOf8Seconds = 0, [int]$SecondsBetweenLines = 10,
          [switch]$Server, [switch]$SmoothingOff, [switch]$EmptiedPartWay, [switch]$DirectlyInLogs, [string]$Zomboid = $zomboidDir)
    $lines = New-Object System.Collections.Generic.List[string]
    if (-not $EmptiedPartWay) {
        $opened = Get-Stamp $Start.AddSeconds(-30)
        $lines.Add("[$opened] LOG  : General      f:0> version=42.22.2.")
        foreach ($modId in ($ModIdsOfAnEarlierLoad + $ModIds)) { $lines.Add("[$opened] LOG  : Mod          f:0> loading $modId.") }
        $lines.Add("[$opened] LOG  : General      f:0> [Viewpoint] process memory jumped +446 MiB in 0.5 s: $CommittedMiB MiB committed, 28954 MiB of the system's commit left.")
    }
    $at = $Start
    $updatesInEachWindow = @($Updates) * $Windows + @([int]($Updates / 2)) * $WindowsAtHalfSpeed + @(4) * $PausedWindows
    foreach ($updatesInThisWindow in $updatesInEachWindow) {
        $lines.Add((New-WindowLine $at $updatesInThisWindow $WorkMs $ModIds.Count $Handlers $HostedMark -Server:$Server -SmoothingOff:$SmoothingOff))
        $at = $at.AddSeconds($SecondsBetweenLines)
    }
    for ($halted = 0; $halted -lt $WindowsAfterAHaltOf8Seconds; $halted++) {
        $at = $at.AddSeconds(6)
        $lines.Add("[$(Get-Stamp $at)] LOG  : General      f:500> [LetMeDrive]     [LetMeDrive] FREEZE 8000 ms; work 3 ms, drain 0 ms, arrivals 0, queue 0, paused false, smoothing on, on foot -- looks like the game thread waiting")
        $lines.Add((New-WindowLine $at ([int]($Updates * 0.8)) $WorkMs $ModIds.Count $Handlers $HostedMark -Server:$Server))
        $at = $at.AddSeconds(10)
    }
    $folder = Join-Path $Zomboid 'Logs'
    if (-not $DirectlyInLogs) { $folder = Join-Path $folder ('logs_' + $Name.Substring(0, 16)) }
    New-Item -ItemType Directory -Path $folder -Force | Out-Null
    $file = Join-Path $folder $Name
    [IO.File]::WriteAllLines($file, $lines)
    return $file
}

function Invoke-SpeedCheck([string]$Zomboid = $zomboidDir, [string]$Out = $outDir) {
    $script:outputOfTheLastRun = @(& $hostProgram -NoLogo -NoProfile -File $speedCheck -ZomboidDir $Zomboid -OutDir $Out) -join "`n"
    if ($LASTEXITCODE -ne 0) { throw "speed-check.ps1 ended with code $LASTEXITCODE`n$script:outputOfTheLastRun" }
    $script:keptByTheLastRun = [IO.File]::ReadAllText((Join-Path $Out 'sessions.json')) | ConvertFrom-Json
    $byLog = @{}
    foreach ($session in @($script:keptByTheLastRun.Sessions)) { $byLog[$session.Log] = $session }
    return $byLog
}

function Invoke-WhileNoOtherProgramCanOpen([string]$file, [scriptblock]$action) {
    $held = [IO.File]::Open($file, [IO.FileMode]::Open, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None)
    try { & $action } finally { $held.Dispose() }
}

$failures = New-Object System.Collections.Generic.List[string]
function Assert-Equal($expected, $actual, [string]$what) {
    if ("$expected" -ne "$actual") { $failures.Add("${what}: expected '$expected', got '$actual'") }
}
function Assert-True($condition, [string]$what) { if (-not $condition) { $failures.Add($what) } }
function Get-FlaggedNames($session) { return (@($session.Comparison | Where-Object { $_.Flagged } | ForEach-Object { $_.Name }) -join ',') }

try {
    $zomboidDir = Join-Path $sandbox 'Zomboid'
    $outDir = Join-Path $sandbox 'out'
    $day = [datetime]::ParseExact('2027-01-01 20:00:00', 'yyyy-MM-dd HH:mm:ss', $Invariant)

    $null = Write-SessionLog -Name '2027-01-01_20-00_DebugLog.txt' -Start $day
    $null = Write-SessionLog -Name '2027-01-02_20-00_DebugLog.txt' -Start $day.AddDays(1) -WindowsAtHalfSpeed 20
    $null = Write-SessionLog -Name '2027-01-03_20-00_DebugLog.txt' -Start $day.AddDays(2) -PausedWindows 20
    $shortSession = @{ Name = '2027-01-04_12-00_DebugLog.txt'; Start = $day.AddDays(3).AddHours(-8) }
    $null = Write-SessionLog @shortSession -Windows 20
    $null = Write-SessionLog -Name '2027-01-04_20-00_DebugLog.txt' -Start $day.AddDays(3) -WorkMs 33 -Updates 260
    $null = Write-SessionLog -Name '2027-01-05_20-00_DebugLog.txt' -Start $day.AddDays(4) -WorkMs 36 -Updates 230 -CommittedMiB 36000 `
        -ModIdsOfAnEarlierLoad 'ModA', 'ModB', 'ModC' -ModIds 'ModA', 'ModC', 'HeavyNewMod' `
        -Handlers @{ 'ProjectALife/Core/ALifeHandlers' = 280; 'ADW.Runtime.pumpTime' = 240; 'HeavyNewMod.tick' = 200 }
    $null = Write-SessionLog -Name '2027-01-06_20-00_DebugLog.txt' -Start $day.AddDays(5) -Windows 30 -WindowsAfterAHaltOf8Seconds 30
    $null = Write-SessionLog -Name '2027-01-07_20-00_DebugLog.txt' -Start $day.AddDays(6) -SecondsBetweenLines 12 -SmoothingOff
    $null = Write-SessionLog -Name '2027-01-08_18-00_DebugLog.txt' -Start $day.AddDays(7) -EmptiedPartWay

    $hosted = @{ HostedMark = ' st:108,048,584'; WorkMs = 20 }
    $null = Write-SessionLog @hosted -Name '2027-01-11_20-00_DebugLog.txt' -Start $day.AddDays(10) -Updates 450
    $null = Write-SessionLog -HostedMark $hosted.HostedMark -Name '2027-01-11_20-02_DebugLog-server.txt' -Start $day.AddDays(10) -Server -Updates 101 -WorkMs 0
    $null = Write-SessionLog @hosted -Name '2027-01-12_20-00_DebugLog.txt' -Start $day.AddDays(11) -Updates 500
    $null = Write-SessionLog @hosted -Name '2027-01-13_20-00_DebugLog.txt' -Start $day.AddDays(12) -Updates 440
    $null = Write-SessionLog @hosted -Name '2027-01-14_20-00_DebugLog.txt' -Start $day.AddDays(13) -Updates 370
    $null = Write-SessionLog @hosted -Name '2027-01-15_20-00_DebugLog.txt' -Start $day.AddDays(14) -Updates 375 -DirectlyInLogs

    $logWithoutSpeedLines = Write-SessionLog -Name '2027-01-16_09-00_DebugLog.txt' -Start $day.AddDays(15) -Windows 0
    $logsDir = Join-Path $zomboidDir 'Logs'
    [IO.File]::WriteAllText((Join-Path $logsDir '2027-01-16_10-00_DebugLog.txt'), "[16-01-27 10:00:10.097] LOG  : General      f:500> [LetMeDrive] on fps 28; ticks 280 and then a line this tool has never seen`r`n")

    $sessions = Invoke-SpeedCheck

    Assert-Equal 15 $sessions.Count 'sessions found'
    Assert-Equal 2 @($keptByTheLastRun.LogsWithoutASession).Count 'logs without speed lines that are remembered'
    Assert-Equal 'no usual yet' $sessions['2027-01-01_20-00_DebugLog.txt'].Result 'first single player session'
    Assert-Equal 'single player' $sessions['2027-01-01_20-00_DebugLog.txt'].Kind 'kind of a single player log'
    Assert-Equal 28 $sessions['2027-01-01_20-00_DebugLog.txt'].UpdatesPerSecond 'updates per second'
    Assert-Equal 8 $sessions['2027-01-01_20-00_DebugLog.txt'].MinutesJudged 'minutes judged after the warm-up'
    Assert-Equal 'ModA;ModB;ModC' $sessions['2027-01-01_20-00_DebugLog.txt'].ModIds 'mod names are kept as one line of text'
    Assert-Equal 'no usual yet' $sessions['2027-01-02_20-00_DebugLog.txt'].Result 'one earlier session is not a usual'
    Assert-Equal 28 $sessions['2027-01-02_20-00_DebugLog.txt'].UpdatesPerSecond 'the middle value ignores a slow quarter'
    Assert-Equal 14 $sessions['2027-01-02_20-00_DebugLog.txt'].SlowestTenthUpdatesPerSecond 'the slowest tenth shows a slow quarter'
    Assert-Equal 28 $sessions['2027-01-03_20-00_DebugLog.txt'].UpdatesPerSecond 'paused windows are left out'
    Assert-Equal 'too short to judge' $sessions[$shortSession.Name].Result 'a session of three minutes'
    Assert-Equal 'as usual' $sessions['2027-01-04_20-00_DebugLog.txt'].Result 'a session 10% worse'
    Assert-Equal 3 $sessions['2027-01-04_20-00_DebugLog.txt'].ComparedWithSessions 'a session too short to judge is no part of the usual'

    $slower = $sessions['2027-01-05_20-00_DebugLog.txt']
    Assert-Equal 'SLOWER' $slower.Result 'a session 20% worse'
    Assert-Equal 'UpdatesPerSecond,WorkMsPerUpdate,ScriptMsPerUpdate,MemoryPeakGB' (Get-FlaggedNames $slower) 'what is flagged in the slower session'
    Assert-Equal 4 $slower.ComparedWithSessions 'sessions that make the usual'
    Assert-Equal 'HeavyNewMod' ($slower.ModListChange.Added -join ',') 'mod added since the session before'
    Assert-Equal 'ModB' ($slower.ModListChange.Removed -join ',') 'mod removed since the session before'
    Assert-Equal 'HeavyNewMod.tick' $slower.HandlersThatCostMore[0].Name 'script that costs more than usual'
    Assert-Equal $false $slower.HandlersThatCostMore[0].SeenBefore 'the new script was not seen before'

    $halted = $sessions['2027-01-06_20-00_DebugLog.txt']
    Assert-Equal 28 $halted.UpdatesPerSecond 'updates per second around halts of 8 seconds'
    Assert-Equal 28 $halted.SlowestTenthUpdatesPerSecond 'a halt of 5 s or more is taken out of the time played'
    Assert-Equal 30 $halted.Freezes 'freezes counted'
    Assert-Equal 30 $halted.LongHalts 'halts of 5 s or more counted'
    Assert-Equal 240 $halted.SecondsHalted 'seconds halted'
    Assert-Equal 7 $halted.MinutesJudged 'minutes judged leave the halts out'

    $everyTwelveSeconds = $sessions['2027-01-07_20-00_DebugLog.txt']
    Assert-Equal 23.3 $everyTwelveSeconds.UpdatesPerSecond 'updates are divided by the seconds on the clock, and a line that says OFF is read'

    $emptied = $sessions['2027-01-08_18-00_DebugLog.txt']
    Assert-Equal 120 $emptied.MinutesMissingAtTheStart 'a log that begins two hours after the time in its name'
    Assert-Equal '' $emptied.ModIds 'an emptied log has no mod names'
    Assert-Equal 0 $sessions['2027-01-01_20-00_DebugLog.txt'].MinutesMissingAtTheStart 'a whole log misses nothing'

    Assert-Equal 'hosted, your game' $sessions['2027-01-11_20-00_DebugLog.txt'].Kind 'kind of a hosting game log'
    Assert-Equal 'no usual yet' $sessions['2027-01-11_20-00_DebugLog.txt'].Result 'hosted sessions are not compared with single player'
    Assert-Equal 0 @($sessions['2027-01-11_20-00_DebugLog.txt'].HandlersThatCostMore).Count 'a first session has no usual to cost more than'
    Assert-Equal 'hosted, server side' $sessions['2027-01-11_20-02_DebugLog-server.txt'].Kind 'kind of a server log'
    Assert-Equal '' $sessions['2027-01-11_20-02_DebugLog-server.txt'].WorkMsPerUpdate 'a server log has no work per update'
    Assert-Equal 'SLOWER' $sessions['2027-01-14_20-00_DebugLog.txt'].Result 'worse than usual by 18% and worse than every earlier session'
    $withinWhatWasSeen = $sessions['2027-01-15_20-00_DebugLog.txt']
    Assert-Equal 'as usual' $withinWhatWasSeen.Result 'worse than usual by 16% but no worse than the worst earlier session; its log lies in Logs itself'
    Assert-True ($withinWhatWasSeen.Comparison[0].WorseBy -gt 0.15) 'that session is more than 15% worse than usual'

    $report = [IO.File]::ReadAllText((Join-Path $outDir 'Speed-check.txt'))
    Assert-True ($report -match 'LATEST SESSION, HOSTED, YOUR GAME\r?\n[^\n]*\n  RESULT: AS USUAL') 'the report gives the latest hosted session its result'
    Assert-True ($report -match 'RESULT: no verdict yet\. A usual takes 3 earlier sessions of this kind, and there are 0\.') 'the report says why a first server session has no verdict'
    Assert-True ($report -match 'as usual \*') 'the report marks the session whose log was emptied'
    Assert-True ($report -match 'WARNING: 1 log\(s\) hold speed lines from Let Me Drive that this tool could not read \(newest: 2027-01-16_10-00_DebugLog\.txt\)') 'the report warns about speed lines it could not read'
    Assert-True (-not (Test-Path -LiteralPath (Join-Path $outDir 'sessions.json.new'))) 'no half-written file is left behind'

    $firstRunJson = [IO.File]::ReadAllText((Join-Path $outDir 'sessions.json'))
    Invoke-WhileNoOtherProgramCanOpen $logWithoutSpeedLines { $null = Invoke-SpeedCheck }
    Assert-Equal $firstRunJson ([IO.File]::ReadAllText((Join-Path $outDir 'sessions.json'))) 'a second run over the same logs changes nothing'
    Assert-True ($outputOfTheLastRun -notmatch 'Left for the next run') 'a log without speed lines is not opened a second time'

    $grownLog = Write-SessionLog @shortSession -Windows 60
    Invoke-WhileNoOtherProgramCanOpen $grownLog { $sessions = Invoke-SpeedCheck }
    Assert-True ($outputOfTheLastRun -match 'Left for the next run[^\n]*2027-01-04_12-00_DebugLog\.txt') 'a log another program holds is named and left for the next run'
    Assert-Equal 15 $sessions.Count 'the other sessions are kept while one log cannot be opened'
    Assert-Equal 'too short to judge' $sessions[$shortSession.Name].Result 'the session of a log that cannot be opened stays as it was'
    $sessions = Invoke-SpeedCheck
    Assert-Equal 'as usual' $sessions[$shortSession.Name].Result 'a log that grew is read again'
    Assert-Equal 5 $sessions['2027-01-05_20-00_DebugLog.txt'].ComparedWithSessions 'the usual is made of at most 5 earlier sessions'

    $sessionsFile = Join-Path $outDir 'sessions.json'
    [IO.File]::WriteAllText($sessionsFile, [IO.File]::ReadAllText($sessionsFile).Substring(0, 300))
    $sessions = Invoke-SpeedCheck
    Assert-Equal 15 $sessions.Count 'sessions found again after sessions.json was cut short'
    Assert-True (Test-Path -LiteralPath "$sessionsFile.damaged") 'a sessions.json that cannot be read is set aside'
    Assert-True ($outputOfTheLastRun -match 'sessions\.json could not be read and was set aside') 'the run says that it set the damaged file aside'
    Assert-True ([IO.File]::ReadAllText((Join-Path $outDir 'Speed-check.txt')) -notmatch 'could not be read') 'the note about the damaged file stays out of the report'

    $manyDir = Join-Path $sandbox 'ZomboidWithManySessions'
    $manyOut = Join-Path $sandbox 'outOfManySessions'
    $manyModIds = @(1..600 | ForEach-Object { "AModWithAnOrdinaryLongName_$_" })
    $sessionsWritten = $SessionsTheToolKeeps + 4
    foreach ($number in 1..$sessionsWritten) {
        $start = $day.AddDays(20).AddHours(2 * $number)
        $null = Write-SessionLog -Zomboid $manyDir -Name ($start.ToString('yyyy-MM-dd_HH-mm', $Invariant) + '_DebugLog.txt') -Start $start -Windows 45 -ModIds $manyModIds
    }
    $many = Invoke-SpeedCheck -Zomboid $manyDir -Out $manyOut
    Assert-Equal $SessionsTheToolKeeps $many.Count 'sessions kept when more than the most were played'
    Assert-Equal 4 @($keptByTheLastRun.LogsWithoutASession).Count 'logs of sessions too old to keep are remembered as read'
    $manyJson = [IO.File]::ReadAllText((Join-Path $manyOut 'sessions.json'))
    $many = Invoke-SpeedCheck -Zomboid $manyDir -Out $manyOut
    Assert-Equal $manyJson.Length ([IO.File]::ReadAllText((Join-Path $manyOut 'sessions.json'))).Length 'a full sessions.json is read back and written the same'
    Assert-True ($manyJson.Length -gt 2097152) "this test's full sessions.json is larger than 2 MB, where older JSON readers stop (it has $($manyJson.Length) characters)"
}
finally {
    Remove-Item -LiteralPath $sandbox -Recurse -Force -ErrorAction SilentlyContinue
}

if ($failures.Count) {
    $failures | ForEach-Object { Write-Output "FAILED  $_" }
    exit 1
}
Write-Output 'The speed check judged every sample session correctly.'
exit 0
