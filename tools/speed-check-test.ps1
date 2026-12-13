$ErrorActionPreference = 'Stop'

$speedCheck = Join-Path $PSScriptRoot 'speed-check.ps1'
$hostProgram = (Get-Process -Id $PID).Path
$sandbox = Join-Path ([IO.Path]::GetTempPath()) ('speed-check-test-' + [guid]::NewGuid().ToString('N'))
$zomboidDir = Join-Path $sandbox 'Zomboid'
$outDir = Join-Path $sandbox 'out'
$Invariant = [Globalization.CultureInfo]::InvariantCulture

$UsualHandlers = @{ 'ProjectALife/Core/ALifeHandlers' = 280; 'ADW.Runtime.pumpTime' = 240 }

function New-WindowLine([datetime]$at, [int]$updates, [double]$workMs, [int]$modCount, $onTickHandlers, [string]$hostedMark, [switch]$Server) {
    $onTick = @($onTickHandlers.Keys | Sort-Object { -$onTickHandlers[$_] } | ForEach-Object { "!#7 $_=$($onTickHandlers[$_])ms/$updates" }) -join ' '
    $source = if ($Server) { 'LOG  : Lua          f:500' + $hostedMark + '> ' } else { 'LOG  : General      f:500' + $hostedMark + '> [LetMeDrive]     ' }
    return ('[{0}.097] {1}[LetMeDrive] on fps 28; ticks {2}, stalls>=33ms with arrivals 35 / without 142, longest tick 85 ms, freezes 0; squares arrived 5096 drained 1466 dropped 3236 (0 moved), depth 459, longest drain 7 ms; gc calls blocked 0 passed 1; shed 0; captured 80, load position 289/{3}; engine work avg {4} max 82 ms; marginal frames 12/277 (work 0-1 ms over the 33.3 ms target); render wait avg 0.0 max 3 ms; OnTick top: {5}; OnRenderTick top: #1 onJoypadRenderTick=30ms/2700; OnPlayerUpdate top: #9 PRPGE_Tick.RunPlayer=18ms/{2}; LoadGridsquare top: #20 ProjectALife/Core/ALifeHandlers=5000ms/37277.' -f
        $at.ToString('dd-MM-yy HH:mm:ss', $Invariant), $source, $updates, $modCount, $workMs.ToString('0.0', $Invariant), $onTick)
}

function Write-SessionLog {
    param([string]$Name, [datetime]$Start, [int]$Windows = 60, [int]$Updates = 280, [double]$WorkMs = 30, [int]$CommittedMiB = 30000,
          [string[]]$ModIds = @('ModA', 'ModB', 'ModC'), $Handlers = $UsualHandlers, [string]$HostedMark = '', [switch]$Server, [int]$PausedWindows = 0)
    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add('[01-01-27 00:00:00.000] LOG  : General      f:0> version=42.22.2.')
    foreach ($modId in $ModIds) { $lines.Add("[01-01-27 00:00:01.000] LOG  : Mod          f:0> loading $modId.") }
    $lines.Add("[01-01-27 00:00:02.000] LOG  : General      f:0> [Viewpoint] process memory jumped +446 MiB in 0.5 s: $CommittedMiB MiB committed, 28954 MiB of the system's commit left.")
    for ($window = 0; $window -lt $Windows; $window++) {
        $lines.Add((New-WindowLine $Start.AddSeconds(10 * $window) $Updates $WorkMs $ModIds.Count $Handlers $HostedMark -Server:$Server))
    }
    for ($paused = 0; $paused -lt $PausedWindows; $paused++) {
        $lines.Add((New-WindowLine $Start.AddSeconds(10 * ($Windows + $paused)) 4 900 $ModIds.Count $Handlers $HostedMark -Server:$Server))
    }
    $folder = Join-Path $zomboidDir ('Logs\logs_' + $Name.Substring(0, 16))
    New-Item -ItemType Directory -Path $folder -Force | Out-Null
    [IO.File]::WriteAllLines((Join-Path $folder $Name), $lines)
}

function Invoke-SpeedCheck {
    $output = @(& $hostProgram -NoLogo -NoProfile -File $speedCheck -ZomboidDir $zomboidDir -OutDir $outDir)
    if ($LASTEXITCODE -ne 0) { throw "speed-check.ps1 ended with code $LASTEXITCODE`n$($output -join "`n")" }
    $byLog = @{}
    foreach ($session in @(([IO.File]::ReadAllText((Join-Path $outDir 'sessions.json')) | ConvertFrom-Json).Sessions)) { $byLog[$session.Log] = $session }
    return $byLog
}

$failures = New-Object System.Collections.Generic.List[string]
function Assert-Equal($expected, $actual, [string]$what) {
    if ("$expected" -ne "$actual") { $failures.Add("${what}: expected '$expected', got '$actual'") }
}
function Get-FlaggedNames($session) { return (@($session.Comparison | Where-Object { $_.Flagged } | ForEach-Object { $_.Name }) -join ',') }

try {
    $day = [datetime]::ParseExact('2027-01-01 20:00:00', 'yyyy-MM-dd HH:mm:ss', $Invariant)
    Write-SessionLog -Name '2027-01-01_20-00_DebugLog.txt' -Start $day
    Write-SessionLog -Name '2027-01-02_20-00_DebugLog.txt' -Start $day.AddDays(1)
    Write-SessionLog -Name '2027-01-03_20-00_DebugLog.txt' -Start $day.AddDays(2) -PausedWindows 20
    Write-SessionLog -Name '2027-01-04_20-00_DebugLog.txt' -Start $day.AddDays(3) -WorkMs 33 -Updates 260
    Write-SessionLog -Name '2027-01-05_20-00_DebugLog.txt' -Start $day.AddDays(4) -WorkMs 36 -Updates 230 -CommittedMiB 36000 -ModIds 'ModA', 'ModC', 'HeavyNewMod' `
        -Handlers @{ 'ProjectALife/Core/ALifeHandlers' = 280; 'ADW.Runtime.pumpTime' = 240; 'HeavyNewMod.tick' = 200 }
    Write-SessionLog -Name '2027-01-06_20-00_DebugLog.txt' -Start $day.AddDays(5) -Windows 20
    Write-SessionLog -Name '2027-01-07_20-00_DebugLog.txt' -Start $day.AddDays(6) -HostedMark ' st:108,048,584' -Updates 450 -WorkMs 20
    Write-SessionLog -Name '2027-01-07_20-02_DebugLog-server.txt' -Start $day.AddDays(6) -HostedMark ' st:108,048,584' -Server -Updates 101 -WorkMs 0

    $sessions = Invoke-SpeedCheck

    Assert-Equal 8 $sessions.Count 'sessions found'
    Assert-Equal 'first of its kind' $sessions['2027-01-01_20-00_DebugLog.txt'].Result 'first single player session'
    Assert-Equal 'single player' $sessions['2027-01-01_20-00_DebugLog.txt'].Kind 'kind of a single player log'
    Assert-Equal 28 $sessions['2027-01-01_20-00_DebugLog.txt'].UpdatesPerSecond 'updates per second'
    Assert-Equal 8 $sessions['2027-01-01_20-00_DebugLog.txt'].MinutesJudged 'minutes judged after the warm-up'
    Assert-Equal 'as usual' $sessions['2027-01-02_20-00_DebugLog.txt'].Result 'an identical second session'
    Assert-Equal 28 $sessions['2027-01-03_20-00_DebugLog.txt'].UpdatesPerSecond 'paused windows are left out'
    Assert-Equal 'as usual' $sessions['2027-01-04_20-00_DebugLog.txt'].Result 'a session 10% worse'

    $slower = $sessions['2027-01-05_20-00_DebugLog.txt']
    Assert-Equal 'SLOWER' $slower.Result 'a session 20% worse'
    Assert-Equal 'UpdatesPerSecond,WorkMsPerUpdate,ScriptMsPerUpdate,MemoryPeakGB' (Get-FlaggedNames $slower) 'what is flagged in the slower session'
    Assert-Equal 4 $slower.ComparedWithSessions 'sessions that make the usual'
    Assert-Equal 'HeavyNewMod' ($slower.ModListChange.Added -join ',') 'mod added since the session before'
    Assert-Equal 'ModB' ($slower.ModListChange.Removed -join ',') 'mod removed since the session before'
    Assert-Equal 'HeavyNewMod.tick' $slower.HandlersThatCostMore[0].Name 'script that costs more than usual'
    Assert-Equal $false $slower.HandlersThatCostMore[0].SeenBefore 'the new script was not seen before'

    Assert-Equal 'too short to judge' $sessions['2027-01-06_20-00_DebugLog.txt'].Result 'a session of three minutes'
    Assert-Equal 'hosted, your game' $sessions['2027-01-07_20-00_DebugLog.txt'].Kind 'kind of a hosting game log'
    Assert-Equal 'first of its kind' $sessions['2027-01-07_20-00_DebugLog.txt'].Result 'hosted sessions are not compared with single player'
    Assert-Equal 0 @($sessions['2027-01-07_20-00_DebugLog.txt'].HandlersThatCostMore).Count 'a first session has no usual to cost more than'
    Assert-Equal 'hosted, server side' $sessions['2027-01-07_20-02_DebugLog-server.txt'].Kind 'kind of a server log'
    Assert-Equal '' $sessions['2027-01-07_20-02_DebugLog-server.txt'].WorkMsPerUpdate 'a server log has no work per update'

    $report = [IO.File]::ReadAllText((Join-Path $outDir 'Speed-check.txt'))
    if ($report -notmatch 'RESULT: SLOWER THAN USUAL') { $failures.Add('the report does not say SLOWER THAN USUAL for the latest single player session judged') }
    if ($report -notmatch 'Added:\s+HeavyNewMod') { $failures.Add('the report does not name the added mod') }

    $firstRunJson = [IO.File]::ReadAllText((Join-Path $outDir 'sessions.json'))
    $null = Invoke-SpeedCheck
    Assert-Equal $firstRunJson ([IO.File]::ReadAllText((Join-Path $outDir 'sessions.json'))) 'a second run over the same logs changes nothing'

    Write-SessionLog -Name '2027-01-06_20-00_DebugLog.txt' -Start $day.AddDays(5) -Windows 60
    $sessions = Invoke-SpeedCheck
    Assert-Equal 'as usual' $sessions['2027-01-06_20-00_DebugLog.txt'].Result 'a log that grew is read again'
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
