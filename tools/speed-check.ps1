param(
    [string]$ZomboidDir = $(if ($env:RVF_ZOMBOID_DIR) { $env:RVF_ZOMBOID_DIR } else { Join-Path $env:USERPROFILE 'Zomboid' }),
    [string]$OutDir = $PSScriptRoot
)

$ErrorActionPreference = 'Stop'

$WorseBeyondThisShareIsFlagged = 0.15
$EarlierSessionsThatMakeTheUsual = 5
$SecondsPerWindow = 10
$WarmUpWindows = 12
$WindowsNeededToJudge = 30
$UpdatesInARunningWindow = 30
$HeaviestHandlersCountedPerEvent = 5
$EventsThatRunEveryUpdate = 'OnTick', 'OnRenderTick', 'OnPlayerUpdate'
$TimeFormatThatJsonLeavesAsText = 'yyyy-MM-dd HH:mm:ss'
$HandlerGrowthWorthNamingMs = 0.15
$SessionsKept = 200
$Invariant = [Globalization.CultureInfo]::InvariantCulture

$Measures = @(
    @{ Name = 'UpdatesPerSecond';  Label = 'Game updates per second';              HigherIsBetter = $true;  Format = '0.0' }
    @{ Name = 'WorkMsPerUpdate';   Label = 'Work per update (ms)';                 HigherIsBetter = $false; Format = '0.0' }
    @{ Name = 'ScriptMsPerUpdate'; Label = 'Mod scripts per update (ms)';          HigherIsBetter = $false; Format = '0.00' }
    @{ Name = 'LongestUpdateMs';   Label = 'Longest update in a usual 10 s (ms)';  HigherIsBetter = $false; Format = '0' }
    @{ Name = 'MemoryPeakGB';      Label = 'Most memory the game held (GB)';       HigherIsBetter = $false; Format = '0.0' }
)

$WindowPattern = '(?m)^\[(?<stamp>\d\d-\d\d-\d\d \d\d:\d\d:\d\d)\.\d+\] (?<prefix>[^>\n]*)> (?:\[LetMeDrive\]\s+)?\[LetMeDrive\] on fps \d+; ticks (?<updates>\d+),[^\n]*?longest tick (?<longest>\d+) ms[^\n]*?load position \d+/(?<mods>\d+); engine work avg (?<work>[\d.]+)[^\n]*?(?<handlers>OnTick top:[^\n]*)'
$EventPattern = '(?<event>\w+) top: (?<entries>[^;\n]*)'
$HandlerPattern = '!?#\d+ (?<name>\S+?)=(?<ms>\d+)ms/\d+'
$MemoryPattern = 'process memory jumped [^\n]*? (?<committedMiB>\d+) MiB committed'
$FreezePattern = '\[LetMeDrive\] FREEZE \d+ ms'
$ModLoadedPattern = '(?m)^[^\n>]*LOG  : Mod [^\n>]*> loading (?<id>[^\r\n]+?)\.?\r?$'

function Get-Middle($values) {
    $sorted = @($values | Sort-Object)
    if (-not $sorted.Count) { return $null }
    $half = [int][math]::Floor($sorted.Count / 2)
    if ($sorted.Count % 2) { return [double]$sorted[$half] }
    return ([double]$sorted[$half - 1] + [double]$sorted[$half]) / 2
}

function Get-ValueBelowWhichShareFalls($values, [double]$share) {
    $sorted = @($values | Sort-Object)
    if (-not $sorted.Count) { return $null }
    $position = ($sorted.Count - 1) * $share
    $lower = [int][math]::Floor($position)
    $upper = [math]::Min($lower + 1, $sorted.Count - 1)
    return [double]$sorted[$lower] + ([double]$sorted[$upper] - [double]$sorted[$lower]) * ($position - $lower)
}

function Read-TextWhileTheGameMayBeWriting([string]$path) {
    $stream = [IO.File]::Open($path, 'Open', 'Read', 'ReadWrite')
    try {
        $reader = New-Object IO.StreamReader($stream)
        return $reader.ReadToEnd()
    }
    finally { $stream.Dispose() }
}

function Get-KindOfSession([string]$fileName, [string]$firstWindowPrefix) {
    if ($fileName -like '*DebugLog-server*') { return 'hosted, server side' }
    if ($firstWindowPrefix -match ' st:') { return 'hosted, your game' }
    return 'single player'
}

function Read-Windows([string]$text) {
    foreach ($match in [regex]::Matches($text, $WindowPattern)) {
        $updates = [int]$match.Groups['updates'].Value
        if ($updates -lt $UpdatesInARunningWindow) { continue }
        $scriptMs = 0
        $handlerMs = @{}
        foreach ($eventMatch in [regex]::Matches($match.Groups['handlers'].Value, $EventPattern)) {
            if ($EventsThatRunEveryUpdate -notcontains $eventMatch.Groups['event'].Value) { continue }
            $counted = 0
            foreach ($handler in [regex]::Matches($eventMatch.Groups['entries'].Value, $HandlerPattern)) {
                if ($counted -ge $HeaviestHandlersCountedPerEvent) { break }
                $counted++
                $ms = [int]$handler.Groups['ms'].Value
                $scriptMs += $ms
                $handlerMs[$handler.Groups['name'].Value] = $ms + [int]$handlerMs[$handler.Groups['name'].Value]
            }
        }
        [pscustomobject]@{
            At        = [datetime]::ParseExact($match.Groups['stamp'].Value, 'dd-MM-yy HH:mm:ss', $Invariant)
            Prefix    = $match.Groups['prefix'].Value
            Updates   = $updates
            LongestMs = [int]$match.Groups['longest'].Value
            Mods      = [int]$match.Groups['mods'].Value
            WorkMs    = [double]::Parse($match.Groups['work'].Value, $Invariant)
            ScriptMs  = $scriptMs
            HandlerMs = $handlerMs
        }
    }
}

function Get-ModIdsOfTheLastLoad([string]$text, [int]$modCount) {
    $loaded = @([regex]::Matches($text, $ModLoadedPattern) | ForEach-Object { $_.Groups['id'].Value })
    if ($modCount -lt 1 -or $loaded.Count -lt $modCount) { return @() }
    return @($loaded[($loaded.Count - $modCount)..($loaded.Count - 1)])
}

function Get-HandlerCosts($windows) {
    $totalMs = @{}
    $totalUpdates = 0
    foreach ($window in $windows) {
        $totalUpdates += $window.Updates
        foreach ($name in $window.HandlerMs.Keys) { $totalMs[$name] = $window.HandlerMs[$name] + [double]$totalMs[$name] }
    }
    foreach ($name in $totalMs.Keys) {
        $msPerUpdate = [math]::Round($totalMs[$name] / $totalUpdates, 3)
        if ($msPerUpdate -ge 0.02) { [pscustomobject]@{ Name = $name; MsPerUpdate = $msPerUpdate } }
    }
}

function Read-Session($logFile) {
    $text = Read-TextWhileTheGameMayBeWriting $logFile.FullName
    $running = @(Read-Windows $text)
    $session = [ordered]@{
        Log = $logFile.Name; Bytes = $logFile.Length; Kind = $null; Start = $null; End = $null
        Judged = $false; MinutesJudged = 0; Mods = 0; ModIds = @(); Freezes = 0
        UpdatesPerSecond = $null; SlowestTenthUpdatesPerSecond = $null; WorkMsPerUpdate = $null
        ScriptMsPerUpdate = $null; LongestUpdateMs = $null; MemoryPeakGB = $null; Handlers = @()
    }
    if (-not $running.Count) { return [pscustomobject]$session }

    $session.Kind = Get-KindOfSession $logFile.Name $running[0].Prefix
    $session.Start = $running[0].At.ToString($TimeFormatThatJsonLeavesAsText, $Invariant)
    $session.End = $running[-1].At.ToString($TimeFormatThatJsonLeavesAsText, $Invariant)
    $session.Mods = $running[-1].Mods
    $session.ModIds = @(Get-ModIdsOfTheLastLoad $text $session.Mods)
    $session.Freezes = [regex]::Matches($text, $FreezePattern).Count
    $committed = @([regex]::Matches($text, $MemoryPattern) | ForEach-Object { [int]$_.Groups['committedMiB'].Value })
    if ($committed.Count) { $session.MemoryPeakGB = [math]::Round(($committed | Measure-Object -Maximum).Maximum / 1024, 1) }

    $settled = @($running | Select-Object -Skip $WarmUpWindows)
    if ($settled.Count -lt $WindowsNeededToJudge) { return [pscustomobject]$session }

    $updatesPerSecond = @($settled | ForEach-Object { $_.Updates / $SecondsPerWindow })
    $session.Judged = $true
    $session.MinutesJudged = [int][math]::Round($settled.Count * $SecondsPerWindow / 60)
    $session.UpdatesPerSecond = [math]::Round((Get-Middle $updatesPerSecond), 1)
    $session.SlowestTenthUpdatesPerSecond = [math]::Round((Get-ValueBelowWhichShareFalls $updatesPerSecond 0.1), 1)
    $session.ScriptMsPerUpdate = [math]::Round((Get-Middle @($settled | ForEach-Object { $_.ScriptMs / $_.Updates })), 2)
    $session.LongestUpdateMs = [math]::Round((Get-Middle @($settled | ForEach-Object { $_.LongestMs })), 0)
    $workMs = Get-Middle @($settled | ForEach-Object { $_.WorkMs })
    if ($workMs -gt 0) { $session.WorkMsPerUpdate = [math]::Round($workMs, 1) }
    $session.Handlers = @(Get-HandlerCosts $settled | Sort-Object MsPerUpdate -Descending)
    return [pscustomobject]$session
}

function Find-SessionLogs([string]$zomboidDir) {
    $logsDir = Join-Path $zomboidDir 'Logs'
    if (-not (Test-Path -LiteralPath $logsDir)) { return }
    Get-ChildItem -LiteralPath $logsDir -File -Filter '*_DebugLog*.txt'
    Get-ChildItem -LiteralPath $logsDir -Directory -Filter 'logs_*' | ForEach-Object { Get-ChildItem -LiteralPath $_.FullName -File -Filter '*_DebugLog*.txt' }
}

function Read-SessionsKept([string]$file) {
    if (-not (Test-Path -LiteralPath $file)) { return @() }
    return @(([IO.File]::ReadAllText($file) | ConvertFrom-Json).Sessions)
}

function Update-Sessions($kept, $logFiles) {
    $byLog = [ordered]@{}
    foreach ($session in $kept) { $byLog[$session.Log] = $session }
    foreach ($logFile in $logFiles) {
        $known = $byLog[$logFile.Name]
        if ($known -and $known.Bytes -eq $logFile.Length) { continue }
        try { $byLog[$logFile.Name] = Read-Session $logFile }
        catch [IO.IOException] { Write-Output "Left for the next run, the game is moving it: $($logFile.Name)" }
    }
    return @($byLog.Values | Where-Object { $_.Start } | Sort-Object Start, Log | Select-Object -Last $SessionsKept)
}

function Get-EarlierSessionsOfTheSameKind($session, $sessions) {
    return @($sessions | Where-Object { $_.Judged -and $_.Kind -eq $session.Kind -and $_.Start -lt $session.Start } | Select-Object -Last $EarlierSessionsThatMakeTheUsual)
}

function Compare-WithTheUsual($session, $earlier) {
    foreach ($measure in $Measures) {
        $value = $session.($measure.Name)
        $usual = Get-Middle @($earlier | ForEach-Object { $_.($measure.Name) } | Where-Object { $null -ne $_ })
        if ($null -eq $value -or $null -eq $usual -or $usual -eq 0) { continue }
        $worseBy = ($value - $usual) / $usual
        if ($measure.HigherIsBetter) { $worseBy = -$worseBy }
        [pscustomobject]@{
            Name = $measure.Name; Label = $measure.Label; Format = $measure.Format
            Value = [double]$value; Usual = [math]::Round($usual, 2); WorseBy = [math]::Round($worseBy, 3)
            Flagged = ($worseBy -gt $WorseBeyondThisShareIsFlagged)
        }
    }
}

function Get-HandlersThatCostMore($session, $earlier) {
    foreach ($handler in $session.Handlers) {
        $earlierCosts = @(foreach ($one in $earlier) {
                $same = @($one.Handlers | Where-Object { $_.Name -eq $handler.Name })
                if ($same.Count) { [double]$same[0].MsPerUpdate } else { 0.0 }
            })
        $usual = Get-Middle $earlierCosts
        $growth = [double]$handler.MsPerUpdate - $usual
        if ($growth -ge $HandlerGrowthWorthNamingMs) {
            [pscustomobject]@{ Name = $handler.Name; MsPerUpdate = [double]$handler.MsPerUpdate; Usual = [math]::Round($usual, 2); Growth = [math]::Round($growth, 2)
                               SeenBefore = [bool](@($earlierCosts | Where-Object { $_ -gt 0 }).Count) }
        }
    }
}

function Get-ModListChange($session, $sessions) {
    $before = @($sessions | Where-Object { $_.Kind -eq $session.Kind -and $_.Start -lt $session.Start } | Select-Object -Last 1)
    if (-not $before.Count) { return $null }
    $change = [ordered]@{ ModsBefore = $before[0].Mods; Added = @(); Removed = @(); NamesKnown = $false }
    if ($session.ModIds.Count -and $before[0].ModIds.Count) {
        $change.NamesKnown = $true
        $change.Added = @($session.ModIds | Where-Object { $before[0].ModIds -notcontains $_ })
        $change.Removed = @($before[0].ModIds | Where-Object { $session.ModIds -notcontains $_ })
    }
    return [pscustomobject]$change
}

function Add-Verdicts($sessions) {
    foreach ($session in $sessions) {
        $earlier = @()
        $comparison = @()
        $costlier = @()
        if ($session.Judged) {
            $earlier = @(Get-EarlierSessionsOfTheSameKind $session $sessions)
            $comparison = @(Compare-WithTheUsual $session $earlier)
        }
        if ($earlier.Count) {
            $costlier = @(Get-HandlersThatCostMore $session $earlier | Sort-Object Growth -Descending | Select-Object -First 6)
        }
        $flagged = @($comparison | Where-Object { $_.Flagged })
        $result = if (-not $session.Judged) { 'too short to judge' }
                  elseif (-not $earlier.Count) { 'first of its kind' }
                  elseif ($flagged.Count) { 'SLOWER' }
                  else { 'as usual' }
        $session | Add-Member -Force -NotePropertyName Result -NotePropertyValue $result
        $session | Add-Member -Force -NotePropertyName ComparedWithSessions -NotePropertyValue $earlier.Count
        $session | Add-Member -Force -NotePropertyName Comparison -NotePropertyValue $comparison
        $session | Add-Member -Force -NotePropertyName HandlersThatCostMore -NotePropertyValue $costlier
        $session | Add-Member -Force -NotePropertyName ModListChange -NotePropertyValue (Get-ModListChange $session $sessions)
    }
}

function Format-When([string]$start, [string]$end) {
    $from = [datetime]::ParseExact($start, $TimeFormatThatJsonLeavesAsText, $Invariant)
    $to = [datetime]::ParseExact($end, $TimeFormatThatJsonLeavesAsText, $Invariant)
    return ('{0} to {1}' -f $from.ToString('ddd d MMM yyyy, h:mm tt', $Invariant), $to.ToString('h:mm tt', $Invariant))
}

function Format-Change($compared) {
    $percent = [math]::Abs([math]::Round($compared.WorseBy * 100))
    if ($percent -eq 0) { return 'same' }
    if ($compared.Flagged) { return "$percent% WORSE" }
    if ($compared.WorseBy -gt 0) { return "$percent% worse" }
    return "$percent% better"
}

function Format-Names($names) {
    $shown = @($names | Select-Object -First 12)
    $text = $shown -join ', '
    if ($names.Count -gt $shown.Count) { $text += " and $($names.Count - $shown.Count) more" }
    return $text
}

function Format-ModListChange($session) {
    $change = $session.ModListChange
    if (-not $change) { return "  Mods: $($session.Mods)." }
    if ($change.NamesKnown) {
        if (-not $change.Added.Count -and -not $change.Removed.Count) { return "  Mods: $($session.Mods), the same list as the session before." }
        $lines = @("  Mods: $($session.Mods) (the session before had $($change.ModsBefore)).")
        if ($change.Added.Count) { $lines += "    Added:   $(Format-Names $change.Added)" }
        if ($change.Removed.Count) { $lines += "    Removed: $(Format-Names $change.Removed)" }
        return $lines
    }
    $difference = $session.Mods - $change.ModsBefore
    if ($difference -eq 0) { return "  Mods: $($session.Mods), the same number as the session before (one of the two logs does not list their names)." }
    $word = if ($difference -gt 0) { 'more' } else { 'fewer' }
    return "  Mods: $($session.Mods), $([math]::Abs($difference)) $word than the session before (one of the two logs does not list their names)."
}

function Format-SessionInFull($session) {
    "  $(Format-When $session.Start $session.End)   $($session.Kind)   $($session.MinutesJudged) minutes judged"
    if ($session.Result -eq 'first of its kind') {
        '  RESULT: nothing to compare with yet. This session becomes the usual for the next one.'
    }
    elseif ($session.Result -eq 'SLOWER') {
        $flagged = @($session.Comparison | Where-Object { $_.Flagged } | ForEach-Object { "$($_.Label.ToLower()) $([math]::Round($_.WorseBy * 100))% worse" })
        "  RESULT: SLOWER THAN USUAL ($($flagged -join '; '))"
    }
    else { '  RESULT: AS USUAL (nothing more than 15% worse)' }
    ''
    if ($session.Comparison.Count) {
        '  {0,-38} {1,12} {2,10}   {3}' -f '', 'this session', 'usual', 'change'
        foreach ($compared in $session.Comparison) {
            '  {0,-38} {1,12} {2,10}   {3}' -f $compared.Label, ([double]$compared.Value).ToString($compared.Format, $Invariant), ([double]$compared.Usual).ToString($compared.Format, $Invariant), (Format-Change $compared)
        }
        "  (usual = the middle value of the $($session.ComparedWithSessions) earlier $($session.Kind) session(s))"
    }
    else {
        foreach ($measure in $Measures) {
            $value = $session.($measure.Name)
            if ($null -ne $value) { '  {0,-38} {1,12}' -f $measure.Label, ([double]$value).ToString($measure.Format, $Invariant) }
        }
    }
    "  Slow moments: in the slowest tenth of the time it ran at $($session.SlowestTenthUpdatesPerSecond) updates per second or less. Freezes logged: $($session.Freezes)."
    Format-ModListChange $session
    if ($session.HandlersThatCostMore.Count) {
        '  Mod scripts that cost more than usual (ms per update):'
        foreach ($handler in $session.HandlersThatCostMore) {
            $was = if ($handler.SeenBefore) { "usual $(([double]$handler.Usual).ToString('0.00', $Invariant))" } else { 'not among the heaviest before' }
            '    {0,-58} {1,5}   ({2})' -f $handler.Name, ([double]$handler.MsPerUpdate).ToString('0.00', $Invariant), $was
        }
    }
    elseif ($session.Comparison.Count) { '  Mod scripts that cost more than usual: none.' }
}

function Format-Number($value, [string]$format) {
    if ($null -eq $value) { return '-' }
    return ([double]$value).ToString($format, $Invariant)
}

function Format-Report($sessions) {
    $newestFirst = @($sessions | Sort-Object Start, Log -Descending)
    'SPEED CHECK' + ('written ' + (Get-Date).ToString('ddd d MMM yyyy, h:mm tt', $Invariant)).PadLeft(87)
    ''
    'Every play session is compared with your usual: the middle value of up to 5 earlier sessions of'
    'the same kind. A number more than 15% worse than usual is marked WORSE and the session SLOWER.'
    'A play session is not a lab test. A big town, a horde or an older world can do this on their'
    'own, so SLOWER means "look at what changed", and the lines under it say what did.'
    ''
    if (-not $newestFirst.Count) {
        'No session with speed lines was found. Let Me Drive writes them into the game''s log every 10 seconds.'
        return
    }
    foreach ($kind in @($newestFirst | ForEach-Object { $_.Kind } | Select-Object -Unique)) {
        $latest = @($newestFirst | Where-Object { $_.Kind -eq $kind -and $_.Judged } | Select-Object -First 1)
        if (-not $latest.Count) { continue }
        "LATEST SESSION, $($kind.ToUpper())"
        Format-SessionInFull $latest[0]
        ''
    }
    'ALL SESSIONS, NEWEST FIRST'
    '  {0,-22} {1,-20} {2,5} {3,5} {4,10} {5,8} {6,11} {7,11} {8,10}  {9}' -f 'started', 'kind', 'mods', 'min', 'updates/s', 'work ms', 'scripts ms', 'longest ms', 'memory GB', 'result'
    foreach ($session in $newestFirst) {
        $started = [datetime]::ParseExact($session.Start, $TimeFormatThatJsonLeavesAsText, $Invariant).ToString('ddd d MMM, h:mm tt', $Invariant)
        '  {0,-22} {1,-20} {2,5} {3,5} {4,10} {5,8} {6,11} {7,11} {8,10}  {9}' -f $started, $session.Kind, $session.Mods, $session.MinutesJudged,
            (Format-Number $session.UpdatesPerSecond '0.0'), (Format-Number $session.WorkMsPerUpdate '0.0'), (Format-Number $session.ScriptMsPerUpdate '0.00'),
            (Format-Number $session.LongestUpdateMs '0'), (Format-Number $session.MemoryPeakGB '0.0'), $session.Result
    }
    ''
    'Judged = minutes in the world after the first 2, which are left out while the map loads.'
    'Mod scripts = the 5 heaviest scripts in each of the three events that run on every update'
    '(OnTick, OnRenderTick, OnPlayerUpdate), as Let Me Drive lists them.'
}

if (-not (Test-Path -LiteralPath $OutDir)) { New-Item -ItemType Directory -Path $OutDir -Force | Out-Null }
$sessionsFile = Join-Path $OutDir 'sessions.json'
$reportFile = Join-Path $OutDir 'Speed-check.txt'
$utf8 = New-Object Text.UTF8Encoding($false)

$sessions = @(Update-Sessions (Read-SessionsKept $sessionsFile) @(Find-SessionLogs $ZomboidDir))
Add-Verdicts $sessions
$report = @(Format-Report $sessions)

[IO.File]::WriteAllText($sessionsFile, (([pscustomobject]@{ Sessions = $sessions }) | ConvertTo-Json -Depth 6), $utf8)
[IO.File]::WriteAllText($reportFile, ($report -join "`r`n") + "`r`n", $utf8)
$report | Write-Output
exit 0
