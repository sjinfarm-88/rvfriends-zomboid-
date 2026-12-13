param(
    [string]$ZomboidDir = $(if ($env:RVF_ZOMBOID_DIR) { $env:RVF_ZOMBOID_DIR } else { Join-Path $env:USERPROFILE 'Zomboid' }),
    [string]$OutDir = $PSScriptRoot
)

$ErrorActionPreference = 'Stop'

$WorseBeyondThisShareIsFlagged = 0.15
$EarlierSessionsThatMakeTheUsual = 5
$EarlierSessionsAVerdictNeeds = 3
$SecondsPerWindow = 10
$HaltLeftOutOfTheRateSeconds = 5
$SecondsOfPlayAWindowNeeds = 5
$WarmUpWindows = 12
$WindowsNeededToJudge = 30
$UpdatesInARunningWindow = 30
$HeaviestHandlersCountedPerEvent = 5
$EventsThatRunEveryUpdate = 'OnTick', 'OnRenderTick', 'OnPlayerUpdate'
$HandlerGrowthWorthNamingMs = 0.15
$MinutesAfterItsNameALogMayBegin = 3
$SessionsKept = 100
$FormatOfSessionsFile = 2
$TimeFormatThatJsonLeavesAsText = 'yyyy-MM-dd HH:mm:ss'
$Invariant = [Globalization.CultureInfo]::InvariantCulture

$LongestAWindowCanBeSeconds = $SecondsPerWindow + $HaltLeftOutOfTheRateSeconds + 1
$WarmUpMinutes = [int]($WarmUpWindows * $SecondsPerWindow / 60)
$FlaggedPercent = [int]($WorseBeyondThisShareIsFlagged * 100)

$Measures = @(
    @{ Name = 'UpdatesPerSecond';  Label = 'Game updates per second';                              HigherIsBetter = $true;  Format = '0.0' }
    @{ Name = 'WorkMsPerUpdate';   Label = 'Work per update (ms)';                                 HigherIsBetter = $false; Format = '0.0' }
    @{ Name = 'ScriptMsPerUpdate'; Label = 'Mod scripts per update (ms)';                          HigherIsBetter = $false; Format = '0.00' }
    @{ Name = 'LongestUpdateMs';   Label = "Longest update in a usual $SecondsPerWindow s (ms)";   HigherIsBetter = $false; Format = '0' }
    @{ Name = 'MemoryPeakGB';      Label = 'Most memory the game held (GB)';                       HigherIsBetter = $false; Format = '0.0' }
)

$StampPattern = '\d\d-\d\d-\d\d \d\d:\d\d:\d\d\.\d{3}'
$WindowPattern = '(?m)^\[(?<stamp>' + $StampPattern + ')\] (?<prefix>[^>\n]*)> (?:\[LetMeDrive\]\s+)?\[LetMeDrive\] (?:on|OFF) fps \d+; ticks (?<updates>\d+),[^\n]*?longest tick (?<longest>\d+) ms[^\n]*?load position \d+/(?<mods>\d+); engine work avg (?<work>[\d.]+)[^\n]*?(?<handlers>OnTick top:[^\n]*)'
$WindowOfAnyShapePattern = '\[LetMeDrive\] \w+ fps \d+; ticks \d+'
$EventPattern = '(?<event>\w+) top: (?<entries>[^;\n]*)'
$HandlerPattern = '!?#\d+ (?<name>\S+?)=(?<ms>\d+)ms/\d+'
$MemoryPattern = 'process memory jumped [^\n]*? (?<committedMiB>\d+) MiB committed'
$FreezePattern = '\[LetMeDrive\] FREEZE (?<ms>\d+) ms'
$ModLoadedPattern = '(?m)^[^\n>]*LOG  : Mod [^\n>]*> loading (?<id>[^\r\n]+?)\.?\r?$'
$FirstLinePattern = '(?m)^\[(?<stamp>' + $StampPattern + ')\]'
$LogNamePattern = '^(?<started>\d{4}-\d\d-\d\d_\d\d-\d\d)_DebugLog'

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

function Read-TextWhileTheGameMayWriteOrMoveIt([string]$path) {
    $stream = [IO.File]::Open($path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]'ReadWrite, Delete')
    try {
        $reader = New-Object IO.StreamReader($stream)
        return $reader.ReadToEnd()
    }
    finally { $stream.Dispose() }
}

function ConvertTo-TimeOfLogLine([string]$stamp) {
    $dayMonthYear, $clock = $stamp.Split(' ')
    $day, $month, $year = $dayMonthYear.Split('-')
    return [datetime]::ParseExact("20$year-$month-$day $clock", 'yyyy-MM-dd HH:mm:ss.fff', $Invariant)
}

function Get-KindOfSession([string]$fileName, [string]$firstWindowPrefix) {
    if ($fileName -like '*DebugLog-server*') { return 'hosted, server side' }
    if ($firstWindowPrefix -match ' st:') { return 'hosted, your game' }
    return 'single player'
}

function Get-LongHalts([string]$text) {
    foreach ($match in [regex]::Matches($text, $FreezePattern)) {
        $seconds = [double]$match.Groups['ms'].Value / 1000
        if ($seconds -ge $HaltLeftOutOfTheRateSeconds) { [pscustomobject]@{ Index = $match.Index; Seconds = $seconds } }
    }
}

function Get-HandlerMs([string]$handlersText) {
    $handlerMs = @{}
    foreach ($eventMatch in [regex]::Matches($handlersText, $EventPattern)) {
        if ($EventsThatRunEveryUpdate -notcontains $eventMatch.Groups['event'].Value) { continue }
        $counted = 0
        foreach ($handler in [regex]::Matches($eventMatch.Groups['entries'].Value, $HandlerPattern)) {
            if ($counted -ge $HeaviestHandlersCountedPerEvent) { break }
            $counted++
            $handlerMs[$handler.Groups['name'].Value] = [int]$handler.Groups['ms'].Value + [int]$handlerMs[$handler.Groups['name'].Value]
        }
    }
    return $handlerMs
}

function Read-Windows([string]$text, $longHalts) {
    $nextHalt = 0
    $previousAt = $null
    foreach ($match in [regex]::Matches($text, $WindowPattern)) {
        $at = ConvertTo-TimeOfLogLine $match.Groups['stamp'].Value
        $secondsHalted = 0.0
        while ($nextHalt -lt $longHalts.Count -and $longHalts[$nextHalt].Index -lt $match.Index) {
            $secondsHalted += $longHalts[$nextHalt].Seconds
            $nextHalt++
        }
        $secondsSinceTheLineBefore = if ($null -eq $previousAt) { $SecondsPerWindow } else { ($at - $previousAt).TotalSeconds }
        $previousAt = $at
        $secondsOfPlay = $secondsSinceTheLineBefore - $secondsHalted
        $updates = [int]$match.Groups['updates'].Value
        if ($updates -lt $UpdatesInARunningWindow) { continue }
        if ($secondsOfPlay -lt $SecondsOfPlayAWindowNeeds -or $secondsOfPlay -gt $LongestAWindowCanBeSeconds) { continue }
        $handlerMs = Get-HandlerMs $match.Groups['handlers'].Value
        [pscustomobject]@{
            At        = $at
            Prefix    = $match.Groups['prefix'].Value
            Seconds   = $secondsOfPlay
            Updates   = $updates
            LongestMs = [int]$match.Groups['longest'].Value
            Mods      = [int]$match.Groups['mods'].Value
            WorkMs    = [double]::Parse($match.Groups['work'].Value, $Invariant)
            ScriptMs  = ($handlerMs.Values | Measure-Object -Sum).Sum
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

function Get-MinutesMissingAtTheStart([string]$fileName, [string]$text) {
    $named = [regex]::Match($fileName, $LogNamePattern)
    $firstLine = [regex]::Match($text, $FirstLinePattern)
    if (-not $named.Success -or -not $firstLine.Success) { return 0 }
    $gameStarted = [datetime]::ParseExact($named.Groups['started'].Value, 'yyyy-MM-dd_HH-mm', $Invariant)
    $minutes = [int][math]::Round(((ConvertTo-TimeOfLogLine $firstLine.Groups['stamp'].Value) - $gameStarted).TotalMinutes)
    if ($minutes -gt $MinutesAfterItsNameALogMayBegin) { return $minutes }
    return 0
}

function Read-Session($logFile) {
    $text = Read-TextWhileTheGameMayWriteOrMoveIt $logFile.FullName
    $longHalts = @(Get-LongHalts $text)
    $running = @(Read-Windows $text $longHalts)
    $session = [ordered]@{
        Log = $logFile.Name; Bytes = $logFile.Length; Kind = $null; Start = $null; End = $null
        Judged = $false; MinutesJudged = 0; MinutesMissingAtTheStart = 0; Mods = 0; ModIds = ''
        Freezes = 0; LongHalts = 0; SecondsHalted = 0
        UpdatesPerSecond = $null; SlowestTenthUpdatesPerSecond = $null; WorkMsPerUpdate = $null
        ScriptMsPerUpdate = $null; LongestUpdateMs = $null; MemoryPeakGB = $null; Handlers = @()
        SpeedLinesNotUnderstood = $false
    }
    if (-not $running.Count) {
        $session.SpeedLinesNotUnderstood = ($text -match $WindowOfAnyShapePattern -and $text -notmatch $WindowPattern)
        return [pscustomobject]$session
    }

    $session.Kind = Get-KindOfSession $logFile.Name $running[0].Prefix
    $session.Start = $running[0].At.ToString($TimeFormatThatJsonLeavesAsText, $Invariant)
    $session.End = $running[-1].At.ToString($TimeFormatThatJsonLeavesAsText, $Invariant)
    $session.MinutesMissingAtTheStart = Get-MinutesMissingAtTheStart $logFile.Name $text
    $session.Mods = $running[-1].Mods
    $session.ModIds = (Get-ModIdsOfTheLastLoad $text $session.Mods) -join ';'
    $session.Freezes = [regex]::Matches($text, $FreezePattern).Count
    $session.LongHalts = $longHalts.Count
    $session.SecondsHalted = [int][math]::Round(($longHalts | Measure-Object -Property Seconds -Sum).Sum)
    $committed = @([regex]::Matches($text, $MemoryPattern) | ForEach-Object { [int]$_.Groups['committedMiB'].Value })
    if ($committed.Count) { $session.MemoryPeakGB = [math]::Round(($committed | Measure-Object -Maximum).Maximum / 1024, 1) }

    $settled = @($running | Select-Object -Skip $WarmUpWindows)
    if ($settled.Count -lt $WindowsNeededToJudge) { return [pscustomobject]$session }

    $updatesPerSecond = @($settled | ForEach-Object { $_.Updates / $_.Seconds })
    $session.Judged = $true
    $session.MinutesJudged = [int][math]::Round(($settled | Measure-Object -Property Seconds -Sum).Sum / 60)
    $session.UpdatesPerSecond = [math]::Round((Get-Middle $updatesPerSecond), 1)
    $session.SlowestTenthUpdatesPerSecond = [math]::Round((Get-ValueBelowWhichShareFalls $updatesPerSecond 0.1), 1)
    $session.ScriptMsPerUpdate = [math]::Round((Get-Middle @($settled | ForEach-Object { $_.ScriptMs / $_.Updates })), 2)
    $session.LongestUpdateMs = [math]::Round((Get-Middle @($settled | ForEach-Object { $_.LongestMs })), 0)
    $workMs = Get-Middle @($settled | ForEach-Object { $_.WorkMs })
    if ($workMs -gt 0) { $session.WorkMsPerUpdate = [math]::Round($workMs, 1) }
    $session.Handlers = @(Get-HandlerCosts $settled | Sort-Object @{ Expression = 'MsPerUpdate'; Descending = $true }, Name)
    return [pscustomobject]$session
}

function Find-SessionLogs([string]$zomboidDir) {
    $logsDir = Join-Path $zomboidDir 'Logs'
    if (-not (Test-Path -LiteralPath $logsDir)) { return }
    Get-ChildItem -LiteralPath $logsDir -File -Filter '*_DebugLog*.txt'
    Get-ChildItem -LiteralPath $logsDir -Directory -Filter 'logs_*' | ForEach-Object { Get-ChildItem -LiteralPath $_.FullName -File -Filter '*_DebugLog*.txt' }
}

function Read-WhatEarlierRunsKept([string]$file) {
    $nothing = [pscustomobject]@{ Sessions = @(); LogsWithoutASession = @() }
    if (-not (Test-Path -LiteralPath $file)) { return $nothing }
    $text = [IO.File]::ReadAllText($file)
    try { $kept = $text | ConvertFrom-Json }
    catch {
        Move-Item -LiteralPath $file -Destination "$file.damaged" -Force
        Write-Host "$(Split-Path -Leaf $file) could not be read and was set aside as $(Split-Path -Leaf $file).damaged. Every log is read again."
        return $nothing
    }
    if (-not $kept -or $kept.Format -ne $FormatOfSessionsFile) { return $nothing }
    return [pscustomobject]@{
        Sessions            = @($kept.Sessions | Where-Object { $_ })
        LogsWithoutASession = @($kept.LogsWithoutASession | Where-Object { $_ })
    }
}

function Update-WhatIsKept($kept, $logFiles) {
    $sessionByLog = @{}
    $otherByLog = @{}
    foreach ($session in $kept.Sessions) { $sessionByLog[$session.Log] = $session }
    foreach ($other in $kept.LogsWithoutASession) { $otherByLog[$other.Log] = $other }
    $namesOnDisk = @{}
    foreach ($logFile in $logFiles) {
        $namesOnDisk[$logFile.Name] = $true
        $known = if ($sessionByLog.ContainsKey($logFile.Name)) { $sessionByLog[$logFile.Name] } else { $otherByLog[$logFile.Name] }
        if ($known -and $known.Bytes -eq $logFile.Length) { continue }
        try { $read = Read-Session $logFile }
        catch [IO.IOException], [UnauthorizedAccessException] {
            Write-Host "Left for the next run, another program holds it or the game is moving it: $($logFile.Name)"
            continue
        }
        $sessionByLog.Remove($logFile.Name)
        $otherByLog.Remove($logFile.Name)
        if ($read.Start) { $sessionByLog[$logFile.Name] = $read }
        else { $otherByLog[$logFile.Name] = [pscustomobject]@{ Log = $read.Log; Bytes = $read.Bytes; SpeedLinesNotUnderstood = $read.SpeedLinesNotUnderstood } }
    }
    $oldestFirst = @($sessionByLog.Values | Sort-Object Start, Log)
    $tooOldToKeep = [math]::Max(0, $oldestFirst.Count - $SessionsKept)
    foreach ($session in @($oldestFirst | Select-Object -First $tooOldToKeep)) {
        $otherByLog[$session.Log] = [pscustomobject]@{ Log = $session.Log; Bytes = $session.Bytes; SpeedLinesNotUnderstood = $false }
    }
    return [pscustomobject]@{
        Sessions            = @($oldestFirst | Select-Object -Skip $tooOldToKeep)
        LogsWithoutASession = @($otherByLog.Values | Where-Object { $namesOnDisk.ContainsKey($_.Log) } | Sort-Object Log)
    }
}

function Compare-WithTheUsual($session, $earlier) {
    foreach ($measure in $Measures) {
        $value = $session.($measure.Name)
        $earlierValues = @($earlier | ForEach-Object { $_.($measure.Name) } | Where-Object { $null -ne $_ } | ForEach-Object { [double]$_ })
        $usual = Get-Middle $earlierValues
        if ($null -eq $value -or $null -eq $usual -or $usual -eq 0) { continue }
        $value = [double]$value
        $worseBy = ($value - $usual) / $usual
        $range = $earlierValues | Measure-Object -Minimum -Maximum
        $worstBefore = $range.Maximum
        $beyondTheWorstBefore = $value -gt $worstBefore
        if ($measure.HigherIsBetter) {
            $worseBy = -$worseBy
            $worstBefore = $range.Minimum
            $beyondTheWorstBefore = $value -lt $worstBefore
        }
        [pscustomobject]@{
            Name = $measure.Name; Label = $measure.Label; Format = $measure.Format
            Value = $value; Usual = [math]::Round($usual, 2); WorstBefore = [double]$worstBefore; WorseBy = [math]::Round($worseBy, 3)
            Flagged = ($earlierValues.Count -ge $EarlierSessionsAVerdictNeeds -and $worseBy -gt $WorseBeyondThisShareIsFlagged -and $beyondTheWorstBefore)
        }
    }
}

function Get-HandlersThatCostMore($session, $earlier) {
    $costsInEachEarlierSession = @(foreach ($one in $earlier) {
            $costByName = @{}
            foreach ($handler in $one.Handlers) { $costByName[$handler.Name] = [double]$handler.MsPerUpdate }
            $costByName
        })
    foreach ($handler in $session.Handlers) {
        $earlierCosts = @(foreach ($costByName in $costsInEachEarlierSession) { [double]$costByName[$handler.Name] })
        $usual = Get-Middle $earlierCosts
        $growth = [double]$handler.MsPerUpdate - $usual
        if ($growth -ge $HandlerGrowthWorthNamingMs) {
            [pscustomobject]@{ Name = $handler.Name; MsPerUpdate = [double]$handler.MsPerUpdate; Usual = [math]::Round($usual, 2); Growth = [math]::Round($growth, 2)
                               SeenBefore = [bool](@($earlierCosts | Where-Object { $_ -gt 0 }).Count) }
        }
    }
}

function Get-ModIdsNotIn([string]$joinedIds, [string]$joinedIdsToLeaveOut) {
    $leftOut = New-Object 'System.Collections.Generic.HashSet[string]'
    foreach ($id in $joinedIdsToLeaveOut.Split(';')) { [void]$leftOut.Add($id) }
    return @($joinedIds.Split(';') | Where-Object { -not $leftOut.Contains($_) })
}

function Get-ModListChange($session, $sessionBefore) {
    if (-not $sessionBefore) { return $null }
    $change = [ordered]@{ ModsBefore = $sessionBefore.Mods; Added = @(); Removed = @(); NamesKnown = $false }
    if ($session.ModIds -and $sessionBefore.ModIds) {
        $change.NamesKnown = $true
        $change.Added = @(Get-ModIdsNotIn $session.ModIds $sessionBefore.ModIds)
        $change.Removed = @(Get-ModIdsNotIn $sessionBefore.ModIds $session.ModIds)
    }
    return [pscustomobject]$change
}

function Add-Verdicts($sessionsOldestFirst) {
    foreach ($sessionsOfOneKind in ($sessionsOldestFirst | Group-Object Kind)) {
        $judgedBefore = New-Object System.Collections.Generic.List[object]
        $sessionBefore = $null
        foreach ($session in $sessionsOfOneKind.Group) {
            $earlier = @()
            $comparison = @()
            $costlier = @()
            if ($session.Judged) {
                $earlier = @($judgedBefore | Select-Object -Last $EarlierSessionsThatMakeTheUsual)
                $comparison = @(Compare-WithTheUsual $session $earlier)
            }
            if ($earlier.Count) {
                $costlier = @(Get-HandlersThatCostMore $session $earlier | Sort-Object @{ Expression = 'Growth'; Descending = $true }, Name | Select-Object -First 6)
            }
            $result = if (-not $session.Judged) { 'too short to judge' }
                      elseif ($earlier.Count -lt $EarlierSessionsAVerdictNeeds) { 'no usual yet' }
                      elseif (@($comparison | Where-Object { $_.Flagged }).Count) { 'SLOWER' }
                      else { 'as usual' }
            $session | Add-Member -Force -NotePropertyName Result -NotePropertyValue $result
            $session | Add-Member -Force -NotePropertyName ComparedWithSessions -NotePropertyValue $earlier.Count
            $session | Add-Member -Force -NotePropertyName Comparison -NotePropertyValue $comparison
            $session | Add-Member -Force -NotePropertyName HandlersThatCostMore -NotePropertyValue $costlier
            $session | Add-Member -Force -NotePropertyName ModListChange -NotePropertyValue (Get-ModListChange $session $sessionBefore)
            if ($session.Judged) { $judgedBefore.Add($session) }
            $sessionBefore = $session
        }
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

function Format-Number($value, [string]$format) {
    if ($null -eq $value) { return '-' }
    return ([double]$value).ToString($format, $Invariant)
}

function Format-SessionInFull($session) {
    "  $(Format-When $session.Start $session.End)   $($session.Kind)   $($session.MinutesJudged) minutes judged"
    if ($session.Result -eq 'no usual yet') {
        "  RESULT: no verdict yet. A usual takes $EarlierSessionsAVerdictNeeds earlier sessions of this kind, and there are $($session.ComparedWithSessions)."
    }
    elseif ($session.Result -eq 'SLOWER') {
        $flagged = @($session.Comparison | Where-Object { $_.Flagged } | ForEach-Object { "$($_.Label.ToLower()) $([math]::Round($_.WorseBy * 100))% worse" })
        "  RESULT: SLOWER THAN USUAL ($($flagged -join '; '))"
    }
    else { "  RESULT: AS USUAL (nothing is both more than $FlaggedPercent% worse than usual and worse than every earlier session)" }
    if ($session.MinutesMissingAtTheStart) {
        "  The game emptied this log part-way, as it does when the log passes about 10 MB. The log now begins"
        "  $($session.MinutesMissingAtTheStart) minutes after the game started: only the part after that was judged, and the mod names are gone."
    }
    ''
    if ($session.Comparison.Count) {
        '  {0,-38} {1,12} {2,10} {3,13}   {4}' -f '', 'this session', 'usual', 'worst before', 'change'
        foreach ($compared in $session.Comparison) {
            '  {0,-38} {1,12} {2,10} {3,13}   {4}' -f $compared.Label, (Format-Number $compared.Value $compared.Format), (Format-Number $compared.Usual $compared.Format),
                (Format-Number $compared.WorstBefore $compared.Format), (Format-Change $compared)
        }
        "  (usual = the middle value of the $($session.ComparedWithSessions) earlier $($session.Kind) session(s) before this one)"
    }
    else {
        foreach ($measure in $Measures) {
            $value = $session.($measure.Name)
            if ($null -ne $value) { '  {0,-38} {1,12}' -f $measure.Label, (Format-Number $value $measure.Format) }
        }
    }
    "  Slow moments: in the slowest tenth of the time it ran at $($session.SlowestTenthUpdatesPerSecond) updates per second or less. Freezes logged: $($session.Freezes)."
    if ($session.LongHalts) {
        "  $($session.LongHalts) of them were halts of $HaltLeftOutOfTheRateSeconds s or more ($($session.SecondsHalted) s in all). Those are left out of the rate, because the log"
        '  does not tell a real freeze of that length from a loading screen.'
    }
    Format-ModListChange $session
    if ($session.HandlersThatCostMore.Count) {
        '  Mod scripts that cost more than usual (ms per update):'
        foreach ($handler in $session.HandlersThatCostMore) {
            $was = if ($handler.SeenBefore) { "usual $(Format-Number $handler.Usual '0.00')" } else { 'not among the heaviest before' }
            '    {0,-58} {1,5}   ({2})' -f $handler.Name, (Format-Number $handler.MsPerUpdate '0.00'), $was
        }
    }
    elseif ($session.Comparison.Count) { '  Mod scripts that cost more than usual: none.' }
}

function Format-Report($sessionsOldestFirst, $logsWithoutASession) {
    $newestFirst = @(for ($index = $sessionsOldestFirst.Count - 1; $index -ge 0; $index--) { $sessionsOldestFirst[$index] })
    'SPEED CHECK' + ('written ' + (Get-Date).ToString('ddd d MMM yyyy, h:mm tt', $Invariant)).PadLeft(87)
    ''
    "Every play session is compared with your usual: the middle value of up to $EarlierSessionsThatMakeTheUsual earlier sessions of"
    "the same kind. A session is called SLOWER when a number is more than $FlaggedPercent% worse than usual and also"
    "worse than in every one of those earlier sessions. There is no verdict before $EarlierSessionsAVerdictNeeds earlier sessions exist."
    'A play session is not a lab test. A big town, a horde or an older world can do this on their'
    'own, so SLOWER means "look at what changed", and the lines under it say what did.'
    ''
    $notUnderstood = @($logsWithoutASession | Where-Object { $_.SpeedLinesNotUnderstood })
    if ($notUnderstood.Count) {
        "WARNING: $($notUnderstood.Count) log(s) hold speed lines from Let Me Drive that this tool could not read (newest: $($notUnderstood[-1].Log))."
        'The mod has changed how it writes them, so this tool needs an update before those sessions can be judged.'
        ''
    }
    if (-not $newestFirst.Count) {
        "No session with speed lines was found. Let Me Drive writes them into the game's log every $SecondsPerWindow seconds while its debug option is on."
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
        $result = if ($session.MinutesMissingAtTheStart) { "$($session.Result) *" } else { $session.Result }
        '  {0,-22} {1,-20} {2,5} {3,5} {4,10} {5,8} {6,11} {7,11} {8,10}  {9}' -f $started, $session.Kind, $session.Mods, $session.MinutesJudged,
            (Format-Number $session.UpdatesPerSecond '0.0'), (Format-Number $session.WorkMsPerUpdate '0.0'), (Format-Number $session.ScriptMsPerUpdate '0.00'),
            (Format-Number $session.LongestUpdateMs '0'), (Format-Number $session.MemoryPeakGB '0.0'), $result
    }
    ''
    "min = minutes judged: time in the world after the first $WarmUpMinutes minutes, which are left out while the map loads."
    "updates/s = updates in each $SecondsPerWindow seconds of play, by the clock. Halts of $HaltLeftOutOfTheRateSeconds s or more are not play and are left out."
    "scripts ms = the $HeaviestHandlersCountedPerEvent heaviest scripts in each of the events that run on every update"
    "($($EventsThatRunEveryUpdate -join ', ')), as Let Me Drive lists them."
    if (@($newestFirst | Where-Object { $_.MinutesMissingAtTheStart }).Count) {
        '* = the game emptied that log part-way (it does so at about 10 MB), so "started" is where the log now'
        '    begins, only the last part of the session was judged, and its mod names are missing.'
    }
}

$OutDir = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutDir)
$ZomboidDir = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($ZomboidDir)
if (-not (Test-Path -LiteralPath $OutDir)) { New-Item -ItemType Directory -Path $OutDir -Force | Out-Null }
$sessionsFile = Join-Path $OutDir 'sessions.json'
$reportFile = Join-Path $OutDir 'Speed-check.txt'
$utf8 = New-Object Text.UTF8Encoding($false)

$kept = Update-WhatIsKept (Read-WhatEarlierRunsKept $sessionsFile) @(Find-SessionLogs $ZomboidDir)
Add-Verdicts $kept.Sessions
$report = @(Format-Report $kept.Sessions $kept.LogsWithoutASession)

$toKeep = [pscustomobject]@{ Format = $FormatOfSessionsFile; Sessions = $kept.Sessions; LogsWithoutASession = $kept.LogsWithoutASession }
[IO.File]::WriteAllText("$sessionsFile.new", ($toKeep | ConvertTo-Json -Depth 6), $utf8)
Move-Item -LiteralPath "$sessionsFile.new" -Destination $sessionsFile -Force
[IO.File]::WriteAllText($reportFile, ($report -join "`r`n") + "`r`n", $utf8)
$report | Write-Output
exit 0
