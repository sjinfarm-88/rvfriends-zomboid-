# RV Friends host desk
# The app and its helper load this file on the host PC only. What it does and why: docs\MAINTAINING.md, "The host desk".

$DESK_POINTER_FILE      = 'host-desk-folder.txt'
$DESK_SETTINGS_FILE     = 'desk.json'
$DESK_SKIPS_FILE        = 'skipped-at-last-game.json'
$DESK_LOG_LOOK_SEC      = 2
$DESK_SERVER_WAIT_SEC   = 120
$DESK_KEEP_LOGS_DAYS    = 30
$DESK_TOP_SOURCES       = 5
$DESK_SHOW_IDS          = 6
$DESK_FIRST_MOD_VERSION = 42000000
$DESK_COMPAT_LIFTS      = @('ViewpointVisualFixes')                                                                  # tools\check.ps1: the same as RVFCompat's VersionCaps.MOD_IDS
$DESK_UTF8              = New-Object System.Text.UTF8Encoding $false
$DESK_INVARIANT         = [Globalization.CultureInfo]::InvariantCulture
$DESK_EMPTIED_MARK      = '==== RV Friends host desk: the game emptied this log here and wrote it again from the start (it does so past 10,000 KB) ===='

function Get-DeskDir($appBase) {
    try {
        $pointer = Join-Path $appBase $DESK_POINTER_FILE
        if (-not (Test-Path -LiteralPath $pointer)) { return '' }
        foreach ($pointerLine in [IO.File]::ReadAllLines($pointer)) {
            $named = "$pointerLine".Trim().TrimEnd('\')
            if (-not $named) { continue }
            if ($named -notmatch '^[A-Za-z]:\\[^\\]' -or $named.Length -gt 200 -or -not (Test-Path -LiteralPath $named -PathType Container)) { return '' }
            return $named
        }
    } catch {}
    return ''
}
function Read-DeskSettings($deskDir) {
    $settings = @{ ReviewDir = ''; SpeedCheckFile = '' }
    try {
        $file = Join-Path $deskDir $DESK_SETTINGS_FILE
        if (-not (Test-Path -LiteralPath $file)) { return $settings }
        $read = [IO.File]::ReadAllText($file) | ConvertFrom-Json
        $reviewDir = "$($read.review_folder)".TrimEnd('\')
        if ($reviewDir -and (Test-Path -LiteralPath $reviewDir -PathType Container)) { $settings.ReviewDir = $reviewDir }
        $settings.SpeedCheckFile = "$($read.speed_check_file)"
    } catch {}
    return $settings
}
function Write-DeskFile($path, $text) {
    [IO.File]::WriteAllText(($path + '.new'), $text, $DESK_UTF8)
    Move-Item -LiteralPath ($path + '.new') -Destination $path -Force
}
function Get-DeskShort($text, $most) {
    $plain = ("$text" -replace '[\x00-\x1F\x7F]+', ' ').Trim()
    if ($env:USERPROFILE) { $plain = $plain.Replace($env:USERPROFILE, '%USERPROFILE%') }
    $plain = $plain -replace '\b7656119\d{10}\b', '<steam id>' -replace '\b\d{1,3}(?:\.\d{1,3}){3}(?::\d+)?\b', '<address>'
    if ($plain.Length -gt $most) { $plain = $plain.Substring(0, $most) + '...' }
    return $plain
}
function Get-DeskWhen($time) { return ([DateTime]$time).ToString('ddd d MMM, h:mm tt', $DESK_INVARIANT) }
function Get-DeskNumber($count) { return ([int64]$count).ToString('N0', $DESK_INVARIANT) }
function Get-DeskCount($count, $one, $many) { if ($count -eq 1) { return "1 $one" }; return "$(Get-DeskNumber $count) $many" }
function Get-DeskDuration($seconds) {
    $whole = [int64]$seconds
    if ($whole -lt 60) { return "$whole s" }
    if ($whole -lt 3600) { return "$([math]::Floor($whole / 60)) min" }
    return ('{0} h {1} min' -f [math]::Floor($whole / 3600), [math]::Floor(($whole % 3600) / 60))
}
function Get-DeskSome($names) {
    $all = @($names)
    $shown = ($all | Select-Object -First $DESK_SHOW_IDS) -join ', '
    if ($all.Count -gt $DESK_SHOW_IDS) { $shown += " and $($all.Count - $DESK_SHOW_IDS) more" }
    return $shown
}
function Get-DeskTimeText($value) { if ($value -is [DateTime]) { return $value.ToString('s') }; return "$value" }
function ConvertFrom-DeskTime($text) {
    $parsed = [DateTime]::MinValue
    if ([DateTime]::TryParseExact((Get-DeskTimeText $text), 's', $DESK_INVARIANT, [Globalization.DateTimeStyles]::None, [ref]$parsed)) { return $parsed }
    return $null
}
function New-DeskRow($glyph, $text, $sub) {
    $brush = switch ($glyph) { 'ok' { 'OkFg' } 'warn' { 'WarnFg' } 'error' { 'ErrFg' } default { 'InfoFg' } }
    return @{ Glyph = $glyph; Brush = $brush; Text = $text; Sub = $sub }
}

# ---- step 1, in the helper: a running copy of the game's logs, and a report once the game has ended
function New-DeskKeeper($deskDir, $session, $zomboidDir, $gameStartUtc) {
    $gameFolder = [IO.Path]::Combine($deskDir, 'games', $session)
    $keptDir = Join-Path $gameFolder 'logs'
    New-Item -ItemType Directory -Path $keptDir -Force | Out-Null
    return @{ DeskDir = $deskDir; GameFolder = $gameFolder; KeptDir = $keptDir; ZomboidDir = $zomboidDir; LogsDir = (Join-Path $zomboidDir 'Logs')
              StartUtc = $gameStartUtc; Files = @{}; Clock = [Diagnostics.Stopwatch]::StartNew(); LookedAt = -1000.0; ServerWaited = 0 }
}
function Step-DeskKeeper($keeper, [switch]$Now) {
    $at = $keeper.Clock.Elapsed.TotalSeconds
    if (-not $Now -and ($at - $keeper.LookedAt) -lt $DESK_LOG_LOOK_SEC) { return }
    $keeper.LookedAt = $at
    try {
        foreach ($log in @(Get-ChildItem -LiteralPath $keeper.LogsDir -File -Filter '*_DebugLog*.txt' -ErrorAction SilentlyContinue)) {
            if ($log.LastWriteTimeUtc -ge $keeper.StartUtc) { Copy-DeskLogGrowth $keeper $log.FullName }
        }
    } catch {}
}
# The game empties a log that passes 10,000 KB (ZLogger.checkSizeUnsafe, 42.22.2 and 42.23): a shorter file is a new part.
function Copy-DeskLogGrowth($keeper, $path) {
    $name = [IO.Path]::GetFileName($path)
    $kept = $keeper.Files[$name]
    if (-not $kept) { $kept = @{ Offset = [int64]0; Parts = 1; Target = (Join-Path $keeper.KeptDir $name) }; $keeper.Files[$name] = $kept }
    $source = $null; $target = $null
    try {
        $source = New-Object IO.FileStream($path, [IO.FileMode]::Open, [IO.FileAccess]::Read, ([IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete))
        $length = $source.Length
        if ($length -eq $kept.Offset) { return }
        $target = New-Object IO.FileStream($kept.Target, [IO.FileMode]::Append, [IO.FileAccess]::Write, [IO.FileShare]::Read)
        if ($length -lt $kept.Offset) {
            $mark = $DESK_UTF8.GetBytes("`r`n$DESK_EMPTIED_MARK`r`n")
            $target.Write($mark, 0, $mark.Length)
            $kept.Offset = [int64]0
            $kept.Parts++
        }
        [void]$source.Seek($kept.Offset, [IO.SeekOrigin]::Begin)
        $buffer = New-Object byte[] 1048576
        while ($kept.Offset -lt $length) {
            $got = $source.Read($buffer, 0, [int][math]::Min([int64]$buffer.Length, $length - $kept.Offset))
            if ($got -le 0) { break }
            $target.Write($buffer, 0, $got)
            $kept.Offset += $got
        }
    } catch {} finally {
        if ($target) { $target.Dispose() }
        if ($source) { $source.Dispose() }
    }
}
# A hosted server is the game's own Java (jre64\bin\java.exe); it saves and stops a few seconds after the game.
function Wait-DeskServerGone($gameDir) {
    $serverJava = [IO.Path]::Combine("$gameDir", 'jre64', 'bin', 'java.exe')
    $waited = [Diagnostics.Stopwatch]::StartNew()
    while ($waited.Elapsed.TotalSeconds -lt $DESK_SERVER_WAIT_SEC) {
        $servers = @(Get-Process -Name 'java' -ErrorAction SilentlyContinue | Where-Object { $javaPath = ''; try { $javaPath = "$($_.Path)" } catch {}; $javaPath -eq $serverJava })
        if ($servers.Count -eq 0) { return [int]$waited.Elapsed.TotalSeconds }
        Start-Sleep -Seconds 1
    }
    return -1
}
function Close-DeskKeeper($keeper, $gameDir, $stillOpen) {
    $keeper.ServerWaited = $(if ($stillOpen) { 0 } else { Wait-DeskServerGone $gameDir })
    Step-DeskKeeper $keeper -Now
    foreach ($consoleName in 'console.txt', 'coop-console.txt') {
        $console = Join-Path $keeper.ZomboidDir $consoleName
        try { if ([IO.File]::GetLastWriteTimeUtc($console) -ge $keeper.StartUtc) { Copy-Item -LiteralPath $console -Destination (Join-Path $keeper.KeptDir $consoleName) -Force } } catch {}
    }
}
function Get-DeskErrorSource($errorLine) {
    $found = [regex]::Match($errorLine, '^ERROR: *(\S+) +f:\d+(?: st:[\d,]+)?(?: at (\S+?) *>|> (.+?)> )')
    if (-not $found.Success) { return 'other' }
    if ($found.Groups[2].Success) { return $found.Groups[2].Value }
    return (Get-DeskShort $found.Groups[3].Value 80)
}
function Read-DeskLog($paths) {
    $facts = @{ Files = 0; Bytes = [int64]0; Errors = 0; Sources = @{}; Exited = $false; Saved = $false; HostLeft = $false; LastAt = ''; Said = [ordered]@{}
                Loaded = (New-Object Collections.Hashtable ([StringComparer]::Ordinal)); Skipped = (New-Object Collections.Hashtable ([StringComparer]::Ordinal)) }
    foreach ($path in @($paths)) {
        $facts.Files++
        $facts.Bytes += (Get-Item -LiteralPath $path).Length
        foreach ($line in [IO.File]::ReadLines($path)) {
            $text = $line
            if ($text.StartsWith('[', [StringComparison]::Ordinal)) {
                $close = $text.IndexOf('] ', [StringComparison]::Ordinal)
                if ($close -gt 0 -and $close -lt 30) { $facts.LastAt = $text.Substring(1, $close - 1); $text = $text.Substring($close + 2) }
            }
            if ($text.StartsWith('ERROR', [StringComparison]::Ordinal)) {
                $facts.Errors++
                $source = Get-DeskErrorSource $text
                $facts.Sources[$source] = 1 + [int]$facts.Sources[$source]
            } elseif ($text.Contains('> [RVF')) {
                $tag = [regex]::Match($text, '> \[(RVF[A-Za-z0-9]*)\] ?(.*?)\.?$')
                if ($tag.Success -and -not $facts.Said.Contains($tag.Groups[1].Value)) { $facts.Said[$tag.Groups[1].Value] = Get-DeskShort ($tag.Groups[2].Value -replace '^\s*\[RVF[A-Za-z0-9]*\]\s*', '') 140 }
            } elseif ($text.Contains('> loading ')) {
                $loaded = [regex]::Match($text, '^LOG +: Mod +f:\d+(?: st:[\d,]+)?> loading (.+?)\.?$')
                if ($loaded.Success) { $facts.Loaded[$loaded.Groups[1].Value] = $true }
            } elseif ($text.Contains('> required mod "')) {
                $skipped = [regex]::Match($text, '> required mod "(.*)" not found')
                if ($skipped.Success) { $facts.Skipped[(Get-DeskShort $skipped.Groups[1].Value 120)] = $true }
            } elseif ($text.Contains('GameThread exited')) { $facts.Exited = $true }
            elseif ($text.Contains('> Saving finish')) { $facts.Saved = $true }
            elseif ($text.Contains('Host user disconnected, stopping the server')) { $facts.HostLeft = $true }
        }
    }
    return $facts
}
function ConvertTo-DeskLogNote($facts) {
    $top = @($facts.Sources.GetEnumerator() | Sort-Object -Property @{ Expression = { $_.Value }; Descending = $true }, @{ Expression = { $_.Key }; Descending = $false } | Select-Object -First $DESK_TOP_SOURCES |
             ForEach-Object { [ordered]@{ source = "$($_.Key)"; lines = [int]$_.Value } })
    $lastAt = ''
    $parsed = [DateTime]::MinValue
    if ([DateTime]::TryParseExact($facts.LastAt, 'dd-MM-yy HH:mm:ss.fff', $DESK_INVARIANT, [Globalization.DateTimeStyles]::None, [ref]$parsed)) { $lastAt = $parsed.ToString('s') }
    return [ordered]@{ files = $facts.Files; bytes = $facts.Bytes; error_lines = $facts.Errors; most_errors = $top; last_line_at = $lastAt }
}
# Event 1000 (Application Error) is a crash; 1001 (Windows Error Reporting) also covers hangs and memory notices.
function Get-DeskWindowsRecords($sinceUtc, $gameDir) {
    $records = New-Object System.Collections.ArrayList
    $events = @()
    try { $events = @(Get-WinEvent -FilterHashtable @{ LogName = 'Application'; Id = 1000, 1001; StartTime = $sinceUtc } -MaxEvents 300 -ErrorAction Stop) } catch { return @() }
    foreach ($event in $events) {
        try {
            $at = $event.TimeCreated.ToString('s')
            if ($event.Id -eq 1000 -and $event.ProviderName -eq 'Application Error') {
                $program = "$($event.Properties[0].Value)"
                $programPath = "$($event.Properties[10].Value)"
                if ($program -ne 'ProjectZomboid64.exe' -and -not ($program -eq 'java.exe' -and $gameDir -and $programPath.StartsWith("$gameDir", [StringComparison]::OrdinalIgnoreCase))) { continue }
                [void]$records.Add([ordered]@{ at = $at; kind = 'crash'; program = $program; module = "$($event.Properties[3].Value)"; code = "$($event.Properties[6].Value)"; offset = "$($event.Properties[7].Value)" })
            } elseif ($event.Id -eq 1001 -and $event.ProviderName -eq 'Windows Error Reporting') {
                $message = "$($event.Message)"
                if ($message -notmatch 'P1: ProjectZomboid64\.exe') { continue }
                $eventName = [regex]::Match($message, 'Event Name: (\S+)').Groups[1].Value
                $kind = switch -Wildcard ($eventName) { 'APPCRASH' { 'crash' } 'BEX*' { 'crash' } 'AppHang*' { 'hang' } 'RADAR_PRE_LEAK*' { 'memory notice' } default { 'report' } }
                [void]$records.Add([ordered]@{ at = $at; kind = $kind; program = 'ProjectZomboid64.exe'; event = $eventName })
            }
        } catch {}
    }
    return @($records.ToArray() | Sort-Object { $_.at })
}
function Get-DeskJavaCrashFiles($folders, $sinceUtc) {
    $found = @()
    foreach ($folder in @($folders | Where-Object { $_ })) {
        foreach ($file in @(Get-ChildItem -LiteralPath $folder -File -Filter 'hs_err_pid*.log' -ErrorAction SilentlyContinue)) {
            if ($file.LastWriteTimeUtc -ge $sinceUtc) { $found += $file.FullName }
        }
    }
    return $found
}
# Speed-check.txt (D:\Claude Work\speed-check): "LATEST SESSION, <kind>", a line that starts with the session's time, then "  RESULT: ...".
function Read-DeskSpeedCheck($file, $gameStarted, $gameEnded) {
    $results = @()
    try {
        if (-not $file -or -not (Test-Path -LiteralPath $file) -or (Get-Item -LiteralPath $file).LastWriteTime -lt $gameStarted) { return @() }
        $section = ''; $when = ''; $ofThisGame = $false
        foreach ($line in [IO.File]::ReadLines($file)) {
            if ($line -match '^LATEST SESSION, (.+)$') { $section = $Matches[1].Trim(); $when = ''; $ofThisGame = $false; continue }
            if ($section -and -not $when -and $line.Trim()) {
                $when = Get-DeskShort $line 90
                $sessionStart = [DateTime]::MinValue
                $startText = [regex]::Match($when, '^\w{3} (\d{1,2} \w{3} \d{4}, \d{1,2}:\d{2} [AP]M)').Groups[1].Value
                if ([DateTime]::TryParseExact($startText, 'd MMM yyyy, h:mm tt', $DESK_INVARIANT, [Globalization.DateTimeStyles]::None, [ref]$sessionStart)) {
                    $ofThisGame = ($sessionStart -ge $gameStarted.AddMinutes(-2) -and $sessionStart -le $gameEnded)
                }
            }
            if ($section -and $line -match '^\s+RESULT: (.+)$') {
                if ($ofThisGame) { $results += [ordered]@{ session = $section; when = $when; result = (Get-DeskShort $Matches[1] 160) } }
                $section = ''
            }
        }
    } catch {}
    return $results
}
function Remove-DeskOldLogs($deskDir) {
    $oldest = (Get-Date).AddDays(-$DESK_KEEP_LOGS_DAYS)
    foreach ($gameFolder in @(Get-ChildItem -LiteralPath (Join-Path $deskDir 'games') -Directory -ErrorAction SilentlyContinue)) {
        $started = [DateTime]::MinValue
        if (-not [DateTime]::TryParseExact($gameFolder.Name, 'yyyyMMdd-HHmmss', $DESK_INVARIANT, [Globalization.DateTimeStyles]::None, [ref]$started)) { continue }
        $keptDir = Join-Path $gameFolder.FullName 'logs'
        if ($started -lt $oldest -and (Test-Path -LiteralPath $keptDir)) { Remove-Item -LiteralPath $keptDir -Recurse -Force -ErrorAction SilentlyContinue }
    }
}
# $game: Session, Button, Started and Ended (local times), GameSeconds, ReachedWorld, WorldAfterSeconds, WorldSeconds,
# StillOpen, GameDir, CountedFor, NotCountedFor.
function Save-DeskReport($keeper, $game) {
    $kept = @(Get-ChildItem -LiteralPath $keeper.KeptDir -File -Filter '*_DebugLog*.txt' -ErrorAction SilentlyContinue | Sort-Object Name)
    $client = Read-DeskLog @($kept | Where-Object { $_.Name -like '*_DebugLog.txt' } | ForEach-Object { $_.FullName })
    $server = Read-DeskLog @($kept | Where-Object { $_.Name -like '*_DebugLog-server.txt' } | ForEach-Object { $_.FullName })
    $windows = @(Get-DeskWindowsRecords $keeper.StartUtc $game.GameDir)
    $ending = 'sudden'
    if ($game.StillOpen) { $ending = 'still-open' }
    elseif ($client.Exited) { $ending = 'clean' }
    elseif (@($windows | Where-Object { $_.kind -eq 'crash' }).Count -gt 0) { $ending = 'crash' }
    $loaded = @(@($client.Loaded.Keys) + @($server.Loaded.Keys) | Where-Object { $_.StartsWith('RVF', [StringComparison]::Ordinal) } | Sort-Object -Unique)
    $said = [ordered]@{}
    foreach ($facts in $client, $server) { foreach ($tag in @($facts.Said.Keys)) { if (-not $said.Contains($tag)) { $said[$tag] = $facts.Said[$tag] } } }
    $report = [ordered]@{
        format = 1; session = "$($game.Session)"; button = "$($game.Button)"; started = $game.Started.ToString('s'); ended = $game.Ended.ToString('s')
        game_seconds = [int]$game.GameSeconds; reached_world = [bool]$game.ReachedWorld; world_after_seconds = [int]$game.WorldAfterSeconds; world_seconds = [int]$game.WorldSeconds
        ending = $ending; game_log = (ConvertTo-DeskLogNote $client); windows_records = $windows
        java_crash_files = @(Get-DeskJavaCrashFiles @($game.GameDir, $keeper.ZomboidDir) $keeper.StartUtc)
        hosted = ($server.Files -gt 0); server_saved = $server.Saved; server_stopped_as_host_left = $server.HostLeft; server_waited_seconds = [int]$keeper.ServerWaited
        server_log = (ConvertTo-DeskLogNote $server)
        mods_loaded = [ordered]@{ game = $client.Loaded.Count; server = $server.Loaded.Count }
        game_lacks_server_mods = @($client.Skipped.Keys | Where-Object { $server.Loaded.ContainsKey($_) } | Sort-Object)
        add_ons_loaded = $loaded
        add_ons_that_said_so = @($loaded | Where-Object { $said.Contains($_) } | ForEach-Object { [ordered]@{ name = "$_"; said = "$($said[$_])" } })
        add_ons_silent = @($loaded | Where-Object { -not $said.Contains($_) })
        host_agent_said = "$($said['RVFriends'])"
        skipped_by_game = @(@($client.Skipped.Keys) + @($server.Skipped.Keys) | Sort-Object -Unique)
        speed_check = @(Read-DeskSpeedCheck (Read-DeskSettings $keeper.DeskDir).SpeedCheckFile $game.Started $game.Ended)
        tests_counted = @($game.CountedFor); tests_not_counted = @($game.NotCountedFor)
        kept_logs = $keeper.KeptDir; log_parts = @($keeper.Files.GetEnumerator() | Sort-Object Key | ForEach-Object { [ordered]@{ file = "$($_.Key)"; parts = [int]$_.Value.Parts } })
    }
    Write-DeskFile (Join-Path $keeper.GameFolder 'report.json') (($report | ConvertTo-Json -Depth 6) + "`r`n")
    Write-DeskFile (Join-Path $keeper.GameFolder 'report.txt') ((Get-DeskReportText $report (Join-Path $keeper.GameFolder 'report.json')) -join "`r`n")
    Remove-DeskOldLogs $keeper.DeskDir
    return $report
}

# ---- step 1, on the start screen: the last game
function Get-DeskLastReportFile($deskDir) {
    foreach ($gameFolder in @(Get-ChildItem -LiteralPath (Join-Path $deskDir 'games') -Directory -ErrorAction SilentlyContinue | Sort-Object Name -Descending)) {
        $file = Join-Path $gameFolder.FullName 'report.json'
        if (Test-Path -LiteralPath $file) { return $file }
    }
    return ''
}
function Get-DeskLastReport($deskDir) {
    foreach ($gameFolder in @(Get-ChildItem -LiteralPath (Join-Path $deskDir 'games') -Directory -ErrorAction SilentlyContinue | Sort-Object Name -Descending)) {
        $file = Join-Path $gameFolder.FullName 'report.json'
        if (-not (Test-Path -LiteralPath $file)) { continue }
        try { return @{ Report = ([IO.File]::ReadAllText($file) | ConvertFrom-Json); File = $file } } catch {}
    }
    return $null
}
function Get-DeskEndingRow($report) {
    $crash = @($report.windows_records | Where-Object { $_.kind -eq 'crash' } | Select-Object -First 1)
    $javaFiles = @($report.java_crash_files)
    $lastAt = ConvertFrom-DeskTime $report.game_log.last_line_at
    $lastText = $(if ($lastAt) { ' at ' + $lastAt.ToString('h:mm:ss tt', $DESK_INVARIANT) } else { '' })
    switch ("$($report.ending)") {
        'clean' { return (New-DeskRow 'ok' 'It ended cleanly' 'The game''s log ends with its own goodbye line.') }
        'still-open' { return (New-DeskRow 'info' 'It was still open after 24 hours' 'The helper stopped watching it then.') }
        'crash' {
            $where = $(if ($crash[0].module) { "in $($crash[0].module), code $($crash[0].code)" } else { "($($crash[0].event))" })
            return (New-DeskRow 'error' 'It crashed' "Windows recorded a crash of $($crash[0].program) $where. The game's log stops$lastText.")
        }
    }
    $javaText = $(if ($javaFiles.Count -gt 0) { " Java left a crash file: $([IO.Path]::GetFileName($javaFiles[0]))." } else { ' Java left no crash file.' })
    return (New-DeskRow 'warn' 'It ended suddenly' "The game's log stops$lastText without its goodbye line, and Windows recorded no crash.$javaText")
}
function Get-DeskSourcesText($note) {
    return ((@($note.most_errors) | ForEach-Object { "$($_.source) ($(Get-DeskNumber $_.lines))" }) -join ', ')
}
function Get-DeskGameRows($report) {
    $rows = New-Object System.Collections.ArrayList
    $started = ConvertFrom-DeskTime $report.started
    $when = $(if ($started) { Get-DeskWhen $started } else { "$($report.started)" })
    $inWorld = $(if ($report.reached_world) { "In the world after $(Get-DeskDuration $report.world_after_seconds), for $(Get-DeskDuration $report.world_seconds)." } else { 'The world was never reached.' })
    [void]$rows.Add((New-DeskRow 'info' "$when, with $($report.button): $(Get-DeskDuration $report.game_seconds)" $inWorld))
    [void]$rows.Add((Get-DeskEndingRow $report))
    $lacking = @($report.game_lacks_server_mods)
    if ($lacking.Count -gt 0) { [void]$rows.Add((New-DeskRow 'warn' "Your game could not use $(Get-DeskCount $lacking.Count 'mod' 'mods') that your server loads" "$(Get-DeskSome $lacking). A server turns away anyone who lacks one of its mods at the mod check, the host too.")) }
    if ($report.hosted) {
        if ($report.server_saved) { [void]$rows.Add((New-DeskRow 'ok' 'Your server saved before it stopped' $(if ($report.server_stopped_as_host_left) { 'It stopped when your game left it, as a hosted server does.' } else { 'Its log ends with "Saving finish".' }))) }
        else { [void]$rows.Add((New-DeskRow 'warn' 'Your server stopped without saving' 'Its log has no "Saving finish". The kept log shows how it ended.')) }
    }
    $errorsText = "Errors logged: $(Get-DeskNumber $report.game_log.error_lines) by your game" + $(if ($report.hosted) { ", $(Get-DeskNumber $report.server_log.error_lines) by your server" } else { '' })
    $mostText = Get-DeskSourcesText $report.game_log
    [void]$rows.Add((New-DeskRow 'info' $errorsText $(if ($mostText) { "Most in your game: $mostText." } else { 'None in your game.' })))
    $skippedByGame = @($report.skipped_by_game)
    if ($skippedByGame.Count -gt 0) { [void]$rows.Add((New-DeskRow 'info' "The game skipped $(Get-DeskCount $skippedByGame.Count 'mod' 'mods') it could not use" "$(Get-DeskSome $skippedByGame).")) }
    $said = @($report.add_ons_that_said_so | ForEach-Object { $_.name })
    $silent = @($report.add_ons_silent)
    if ($silent.Count -gt 0) { [void]$rows.Add((New-DeskRow 'warn' "$(Get-DeskCount $silent.Count 'add-on' 'add-ons') of ours loaded but said nothing" "Silent: $(Get-DeskSome $silent). $(Get-DeskCount $said.Count 'other one' 'others') said they were working.")) }
    elseif ($said.Count -gt 0) { [void]$rows.Add((New-DeskRow 'ok' $(if ($said.Count -eq 1) { 'Our add-on said it was working' } else { "All $($said.Count) of our add-ons said they were working" }) ((@($said | ForEach-Object { $_ -replace '^RVFriends', '' }) -join ', ') + '.'))) }
    $speed = @($report.speed_check)
    if ($speed.Count -gt 0) {
        $slower = @($speed | Where-Object { $_.result -like 'SLOWER*' })
        $speedText = @($speed | ForEach-Object { $_.session.ToLowerInvariant() + ': ' + ($_.result -split ' \(')[0].ToLowerInvariant() }) -join '; '
        [void]$rows.Add((New-DeskRow $(if ($slower.Count -gt 0) { 'warn' } else { 'ok' }) 'Speed check' $speedText))
    }
    return $rows.ToArray()
}
function Get-DeskReportText($report, $reportFile) {
    $lines = New-Object System.Collections.ArrayList
    $started = ConvertFrom-DeskTime $report.started
    [void]$lines.Add("RV Friends host desk: the game started $(if ($started) { Get-DeskWhen $started } else { $report.started }) with $($report.button) (session $($report.session))")
    foreach ($row in @(Get-DeskGameRows $report)) { [void]$lines.Add("- $($row.Text). $($row.Sub)") }
    [void]$lines.Add("- Mods loaded: $($report.mods_loaded.game) by your game" + $(if ($report.hosted) { ", $($report.mods_loaded.server) by your server." } else { '.' }))
    if ($report.hosted) {
        $serverMost = Get-DeskSourcesText $report.server_log
        if ($serverMost) { [void]$lines.Add("- Most errors in your server: $serverMost.") }
    }
    foreach ($record in @($report.windows_records)) { [void]$lines.Add("- Windows recorded at $($record.at): $($record.kind), $($record.program) $($record.module) $($record.code) $($record.event)".TrimEnd()) }
    foreach ($javaFile in @($report.java_crash_files)) { [void]$lines.Add("- Java crash file: $javaFile") }
    foreach ($speedLine in @($report.speed_check)) { [void]$lines.Add("- Speed check, $($speedLine.session) ($($speedLine.when)): $($speedLine.result)") }
    if ($report.host_agent_said) { [void]$lines.Add("- $($report.host_agent_said)") }
    $counted = $(if (@($report.tests_counted).Count) { @($report.tests_counted) -join ', ' } else { 'none' })
    [void]$lines.Add("- Tests counted for: $counted" + $(if (@($report.tests_not_counted).Count) { '; not for: ' + (@($report.tests_not_counted) -join '; ') } else { '' }))
    foreach ($part in @($report.log_parts | Where-Object { $_.parts -gt 1 })) { [void]$lines.Add("- The game emptied $($part.file) $(Get-DeskCount ($part.parts - 1) 'time' 'times'); the kept copy has every part.") }
    [void]$lines.Add("Kept logs: $($report.kept_logs)")
    [void]$lines.Add("Full report: $reportFile")
    if ("$($report.ending)" -ne 'clean' -and "$($report.ending)" -ne 'still-open') { [void]$lines.Add('Please find out why this game ended the way it did.') }
    return $lines.ToArray()
}

# ---- step 2, before hosting: runs in the background (Start-DeskCheck), so the window stays free
function Get-DeskListMods($serverFile) {
    $listed = @{ Mods = @(); Items = @() }
    try {
        foreach ($line in [IO.File]::ReadAllLines($serverFile)) {
            if ($line.StartsWith('Mods=', [StringComparison]::Ordinal)) { $listed.Mods = @($line.Substring(5).Split(';') | ForEach-Object { $_.Trim() } | Where-Object { $_ }) }
            elseif ($line.StartsWith('WorkshopItems=', [StringComparison]::Ordinal)) { $listed.Items = @($line.Substring(14).Split(';') | ForEach-Object { $_.Trim() } | Where-Object { $_ }) }
        }
    } catch {}
    return $listed
}
function Save-DeskSkipped($deskDir, $skipped) {
    Write-DeskFile (Join-Path $deskDir $DESK_SKIPS_FILE) ((ConvertTo-Json @{ at = (Get-Date).ToString('s'); skipped = @($skipped) } -Depth 3) + "`r`n")
}
function Read-DeskSkipped($deskDir) {
    try { return @{ Known = $true; Ids = @(([IO.File]::ReadAllText((Join-Path $deskDir $DESK_SKIPS_FILE)) | ConvertFrom-Json).skipped | ForEach-Object { "$_" }) } }
    catch { return @{ Known = $false; Ids = @() } }
}
function Read-DeskVdf($text) {
    $root = @{}
    $parents = New-Object System.Collections.Stack
    $current = $root; $key = $null
    foreach ($token in [regex]::Matches($text, '"((?:[^"\\]|\\.)*)"|([{}])')) {
        if ($token.Groups[2].Success) {
            if ($token.Groups[2].Value -eq '{') {
                $child = @{}
                if ($null -ne $key) { $current[$key] = $child }
                $parents.Push($current); $current = $child; $key = $null
            } elseif ($parents.Count -gt 0) { $current = $parents.Pop(); $key = $null }
        } elseif ($null -eq $key) { $key = $token.Groups[1].Value }
        else { $current[$key] = $token.Groups[1].Value; $key = $null }
    }
    return $root
}
# The game's own rules, 42.23: GameVersion.parse, ChooseGameInfo.readModInfoAux and isAvailable, ZomboidFileSystem.getModVersionDirName.
function Get-DeskVersionInt($text, $missingPatch) {
    $found = [regex]::Match("$text".Trim(), '^([0-9]+)\.([0-9]+)(?:\.([0-9]+))?([A-Za-z_+-][A-Za-z0-9_+.-]*)?\z')
    if (-not $found.Success) { return -1 }
    $major = 0; $minor = 0; $patch = [int]$missingPatch
    [void][int]::TryParse($found.Groups[1].Value, [ref]$major)
    [void][int]::TryParse($found.Groups[2].Value, [ref]$minor)
    if ($found.Groups[3].Success -and -not [int]::TryParse($found.Groups[3].Value, [ref]$patch)) { $patch = 0 }
    if ($minor -gt 999 -or $patch -gt 999) { return -1 }
    return [int64]$major * 1000000 + $minor * 1000 + $patch
}
function Get-DeskFolderVersion($name) {
    $parts = "$name".Split('.')
    $major = 0; $minor = 0
    if (-not [int]::TryParse($parts[0], [Globalization.NumberStyles]::AllowLeadingSign, $DESK_INVARIANT, [ref]$major)) { $major = 0 }
    if ($parts.Count -eq 1) { return [int64]$major * 1000000 }
    if (-not [int]::TryParse($parts[1], [Globalization.NumberStyles]::AllowLeadingSign, $DESK_INVARIANT, [ref]$minor)) { $minor = 0 }
    return [int64]$major * 1000000 + [math]::Min(999, [math]::Max(0, $minor)) * 1000
}
function Get-DeskVersionFolder($modDir, $gameInt) {
    $names = [IO.Directory]::GetFileSystemEntries($modDir)
    for ($at = 0; $at -lt $names.Length; $at++) { $names[$at] = [IO.Path]::GetFileName($names[$at]) }
    [Array]::Sort($names, [StringComparer]::OrdinalIgnoreCase)
    $best = ''; $bestInt = [int64]$DESK_FIRST_MOD_VERSION
    foreach ($name in $names) {
        $at = Get-DeskFolderVersion $name
        if ($at -ge $bestInt -and $at -le $gameInt) { $best = $name; $bestInt = $at }
    }
    return $best
}
function Read-DeskModInfo($modDir, $gameInt) {
    $versionFolder = Get-DeskVersionFolder $modDir $gameInt
    $file = $(if ($versionFolder) { [IO.Path]::Combine($modDir, $versionFolder, 'mod.info') } else { '' })
    if (-not $file -or -not [IO.File]::Exists($file)) { $file = [IO.Path]::Combine($modDir, 'common', 'mod.info') }
    if (-not [IO.File]::Exists($file)) { return $null }
    $info = @{ Id = ''; Min = ''; Max = ''; MinInt = [int64]-1; MaxInt = [int64]-1; Bad = ''; Renamed = @(); Require = @(); Dir = $modDir; VersionFolder = $versionFolder; Item = '' }
    foreach ($line in [IO.File]::ReadAllLines($file)) {
        if ($line.StartsWith('renamedFromId=', [StringComparison]::Ordinal)) { $was = $line.Substring(14).Trim(); if ($was) { $info.Renamed += $was }; continue }
        if ($line.Contains('name=') -or $line.Contains('poster=') -or $line.Contains('description=')) { continue }
        if ($line.Contains('require=')) { $info.Require = @($line.Replace('require=', '').Replace('\', '').Split(',') | ForEach-Object { $_.Trim() } | Where-Object { $_ }); continue }
        if ($line.Contains('incompatible=') -or $line.Contains('loadModAfter=') -or $line.Contains('loadModBefore=')) { continue }
        if ($line.StartsWith('id=', [StringComparison]::Ordinal)) { $named = $line.Replace('id=', '').Trim(); if ($named) { $info.Id = $named }; continue }
        if ($line.Contains('author=') -or $line.Contains('modversion=') -or $line.Contains('icon=') -or $line.Contains('category=') -or $line.Contains('url=') -or $line.Contains('pack=') -or $line.Contains('tiledef=')) { continue }
        $edge = $(if ($line.StartsWith('versionMax=', [StringComparison]::Ordinal)) { 'Max' } elseif ($line.StartsWith('versionMin=', [StringComparison]::Ordinal)) { 'Min' } else { '' })
        if (-not $edge) { continue }
        $value = $line.Replace("version$edge=", '').Trim()
        if (-not $value) { continue }
        $info[$edge] = $value
        $info[$edge + 'Int'] = Get-DeskVersionInt $value $(if ($edge -eq 'Max') { 999 } else { 0 })
        if ($info[$edge + 'Int'] -lt 0 -and -not $info.Bad) { $info.Bad = "its version$edge ""$value"" is not a version the game can read" }
    }
    return $info
}
function Get-DeskModTrouble($info, $gameInt) {
    if ($info.Bad) { return $info.Bad }
    if ($info.MinInt -ge 0 -and $info.MinInt -gt $gameInt) { return "it needs game $($info.Min) or newer" }
    if ($info.MaxInt -ge 0 -and $info.MaxInt -lt $gameInt) { return "it says it stops at $($info.Max)" }
    return ''
}
function Test-DeskCompatLifts($info, $gameInt) {
    if ($DESK_COMPAT_LIFTS -cnotcontains $info.Id -or $info.Bad -or ($info.MinInt -ge 0 -and $info.MinInt -gt $gameInt)) { return $false }
    $maxMinor = [math]::Floor($info.MaxInt / 1000) % 1000
    return ($info.MaxInt -ge 0 -and [math]::Floor($info.MaxInt / 1000000) -eq 42 -and ($maxMinor -eq 21 -or $maxMinor -eq 22) -and [math]::Floor($gameInt / 1000) -eq 42023)
}
function Get-DeskModIndex($contentDir, $itemIds, $localModsDir, $gameInt) {
    $look = @{ ById = (New-Object Collections.Hashtable ([StringComparer]::Ordinal)); RenamedTo = (New-Object Collections.Hashtable ([StringComparer]::Ordinal)); GameInt = $gameInt }
    $places = @(@($itemIds) | ForEach-Object { @{ Item = "$_"; Mods = [IO.Path]::Combine($contentDir, "$_", 'mods') } }) + @(@{ Item = 'local'; Mods = $localModsDir })
    foreach ($place in $places) {
        if (-not $place.Mods -or -not [IO.Directory]::Exists($place.Mods)) { continue }
        foreach ($modDir in [IO.Directory]::GetDirectories($place.Mods)) {
            if ([IO.Path]::GetFileName($modDir) -eq 'examplemod') { continue }
            $info = $null
            try { $info = Read-DeskModInfo $modDir $gameInt } catch {}
            if (-not $info -or -not $info.Id) { continue }
            $info.Item = $place.Item
            if (-not $look.ById.ContainsKey($info.Id)) { $look.ById[$info.Id] = New-Object System.Collections.ArrayList }
            [void]$look.ById[$info.Id].Add($info)
            foreach ($was in $info.Renamed) { if (-not $look.RenamedTo.ContainsKey($was)) { $look.RenamedTo[$was] = $info.Id } }
        }
    }
    return $look
}
function Get-DeskCopies($look, $modId) {
    if ($look.ById.ContainsKey($modId)) { return @($look.ById[$modId]) }
    if ($look.RenamedTo.ContainsKey($modId)) { return @($look.ById[$look.RenamedTo[$modId]]) }
    return @()
}
function Get-DeskLackingRequires($info, $look, $seen) {
    $lacking = @()
    foreach ($required in @($info.Require)) {
        if ($seen.ContainsKey($required)) { continue }
        $seen[$required] = $true
        $usable = @(Get-DeskCopies $look $required | Where-Object { -not (Get-DeskModTrouble $_ $look.GameInt) })
        if ($usable.Count -eq 0) { $lacking += $required } else { $lacking += @(Get-DeskLackingRequires $usable[0] $look $seen) }
    }
    return $lacking
}
function Get-DeskAnchorText($info, $kind) {
    $files = New-Object Collections.Hashtable ([StringComparer]::OrdinalIgnoreCase)
    foreach ($folderName in @('common', $info.VersionFolder | Where-Object { $_ })) {
        $folder = Join-Path $info.Dir $folderName
        if (-not [IO.Directory]::Exists($folder)) { continue }
        foreach ($path in [IO.Directory]::GetFiles($folder, '*', [IO.SearchOption]::AllDirectories)) {
            $relative = $path.Substring($folder.Length + 1).Replace('\', '/').ToLowerInvariant()
            if ($kind -eq 'scripts') { if (-not ($relative.StartsWith('media/scripts/') -and $relative.EndsWith('.txt'))) { continue } }
            elseif (-not $relative.EndsWith('.lua')) { continue }
            $files[$relative] = $path
        }
    }
    return ((@($files.Keys | Sort-Object) | ForEach-Object { [IO.File]::ReadAllText($files[$_]) }) -join "`n")
}
function Get-DeskReviewInfo($reviewDir, $listName) {
    $newest = @(Get-ChildItem -LiteralPath (Join-Path $reviewDir 'reports') -Directory -Filter "$listName-*" -ErrorAction SilentlyContinue |
                ForEach-Object { Get-Item -LiteralPath (Join-Path $_.FullName 'review.md') -ErrorAction SilentlyContinue } | Where-Object { $_ } | Sort-Object LastWriteTime -Descending | Select-Object -First 1)
    if ($newest.Count -eq 0) { return $null }
    $game = ''
    foreach ($line in @([IO.File]::ReadAllLines($newest[0].FullName) | Select-Object -First 6)) { if ($line -match '\bGame (\d+\.\d+(?:\.\d+)?)') { $game = $Matches[1]; break } }
    return @{ At = $newest[0].LastWriteTime; AtUtc = $newest[0].LastWriteTimeUtc; Game = $game; File = $newest[0].FullName }
}
function Get-DeskUnixUtc($seconds) { return [DateTimeOffset]::FromUnixTimeSeconds([int64]"0$seconds").UtcDateTime }
function Get-DeskItemUpdatedUtc($state, $itemId) {
    $installed = $state.Installed[$itemId]
    if (-not $installed) { return $null }
    return (Get-DeskUnixUtc $installed['timeupdated'])
}
function Add-DeskGameRows($checks, $state) {
    $request = $state.Request
    $versionFile = Join-Path $request.ZomboidDir 'version.txt'
    $state.GameText = ''; $state.GameInt = [int64]-1; $state.StartedAt = $null; $state.JarAt = $null
    if (Test-Path -LiteralPath $versionFile) {
        $state.GameText = (("" + [IO.File]::ReadAllText($versionFile)).Trim() -split '\s+')[0]
        $state.GameInt = Get-DeskVersionInt $state.GameText 0
        $state.StartedAt = (Get-Item -LiteralPath $versionFile).LastWriteTime
    }
    $jar = $(if ($request.GameDir) { Join-Path $request.GameDir 'projectzomboid.jar' } else { '' })
    if ($jar -and (Test-Path -LiteralPath $jar)) { $state.JarAt = (Get-Item -LiteralPath $jar).LastWriteTime }
    if ($state.GameInt -lt 0) { [void]$checks.Rows.Add((New-DeskRow 'info' 'Game version not known yet' 'The game writes it down when it starts. The mod checks below wait for that.')); return }
    if ($state.JarAt -and $state.StartedAt -and $state.JarAt -gt $state.StartedAt) {
        [void]$checks.Rows.Add((New-DeskRow 'warn' 'Steam updated the game after your last start' "Updated $(Get-DeskWhen $state.JarAt). Your last start ($(Get-DeskWhen $state.StartedAt)) had $($state.GameText), and the checks below still go by it."))
        [void]$checks.Asks.Add("Steam updated the game on $(Get-DeskWhen $state.JarAt), after my last start with $($state.GameText). Which version is it now, and do our fixes and mods still fit it?")
        return
    }
    [void]$checks.Rows.Add((New-DeskRow 'ok' "Game $($state.GameText)" $(if ($state.StartedAt) { "Unchanged since your last start ($(Get-DeskWhen $state.StartedAt))." } else { '' })))
}
function Add-DeskSteamRows($checks, $state) {
    $request = $state.Request
    $steamapps = $(if ($request.GameDir) { Split-Path -Parent (Split-Path -Parent $request.GameDir) } else { '' })
    $acfFile = $(if ($steamapps) { [IO.Path]::Combine($steamapps, 'workshop', 'appworkshop_108600.acf') } else { '' })
    $state.ContentDir = $(if ($steamapps) { [IO.Path]::Combine($steamapps, 'workshop', 'content', '108600') } else { '' })
    if (-not $acfFile -or -not (Test-Path -LiteralPath $acfFile)) {
        [void]$checks.Rows.Add((New-DeskRow 'info' 'Steam''s notes on the mods were not found' "Looked for $acfFile."))
        return $false
    }
    $workshop = (Read-DeskVdf ([IO.File]::ReadAllText($acfFile)))['AppWorkshop']
    if (-not $workshop) { $workshop = @{} }
    $state.Installed = $workshop['WorkshopItemsInstalled']; if (-not $state.Installed) { $state.Installed = @{} }
    $details = $workshop['WorkshopItemDetails']; if (-not $details) { $details = @{} }
    $items = $state.Listed.Items
    $pending = @($items | Where-Object { $details[$_] -and [int64]"0$($details[$_]['latest_timeupdated'])" -gt [int64]"0$($details[$_]['timeupdated'])" })
    if ("$($workshop['NeedsUpdate'])" -eq '1' -or "$($workshop['NeedsDownload'])" -eq '1' -or $pending.Count -gt 0) {
        $what = $(if ($pending.Count -gt 0) { (Get-DeskCount $pending.Count 'mod' 'mods') + ' on your list' } else { 'mods' })
        [void]$checks.Rows.Add((New-DeskRow 'warn' "Steam still has $what to download" 'Let Steam finish (Downloads) before you host: a mod that updates after your server starts keeps friends out until you host again.'))
    } else { [void]$checks.Rows.Add((New-DeskRow 'ok' 'Steam has nothing waiting to download' 'For the mods on your server list.')) }
    $missingItems = @($items | Where-Object { -not $state.Installed[$_] -or -not [IO.Directory]::Exists((Join-Path $state.ContentDir $_)) })
    if ($missingItems.Count -gt 0) {
        [void]$checks.Rows.Add((New-DeskRow 'warn' "$(Get-DeskCount $missingItems.Count 'Workshop item on your list is' 'Workshop items on your list are') not on disk" "$(if ($missingItems.Count -eq 1) { 'Item' } else { 'Items' }) $(Get-DeskSome $missingItems). Subscribe in Steam, or take off the list what you no longer use."))
        [void]$checks.Asks.Add("These Workshop items are on $($state.ListName) but not on disk: $($missingItems -join ', ').")
    } else { [void]$checks.Rows.Add((New-DeskRow 'ok' "All $(Get-DeskNumber $items.Count) Workshop items on your list are on disk" '')) }
    return $true
}
function Add-DeskModRows($checks, $state) {
    $gameInt = $state.GameInt; $gameText = $state.GameText
    $look = Get-DeskModIndex $state.ContentDir @($state.Installed.Keys | Sort-Object) (Join-Path $state.Request.ZomboidDir 'mods') $gameInt
    $state.Look = $look
    $compatOn = ($state.Listed.Mods -ccontains 'RVFCompat')
    $missing = @(); $renamed = @(); $skipped = @(); $lifted = @(); $doubles = @()
    foreach ($modId in $state.Listed.Mods) {
        $copies = @(Get-DeskCopies $look $modId)
        if ($copies.Count -eq 0) { $missing += $modId; continue }
        if (-not $look.ById.ContainsKey($modId)) { $renamed += "$modId (now $($copies[0].Id))" }
        $usable = @($copies | Where-Object { -not (Get-DeskModTrouble $_ $gameInt) })
        $lacking = @()
        if ($usable.Count -eq 0) {
            if (-not ($compatOn -and (Test-DeskCompatLifts $copies[0] $gameInt))) { $skipped += @{ Id = $modId; Why = (Get-DeskModTrouble $copies[0] $gameInt) }; continue }
            $lacking = @(Get-DeskLackingRequires $copies[0] $look @{ $modId = $true })
            if ($lacking.Count -eq 0) { $lifted += "$modId (it says it stops at $($copies[0].Max))"; continue }
        } else {
            if ($usable.Count -lt $copies.Count) { $troubled = @($copies | Where-Object { Get-DeskModTrouble $_ $gameInt })[0]; $doubles += "$modId (the copy in item $($troubled.Item): $(Get-DeskModTrouble $troubled $gameInt))" }
            $lacking = @(Get-DeskLackingRequires $usable[0] $look @{ $modId = $true })
        }
        if ($lacking.Count -gt 0) { $skipped += @{ Id = $modId; Why = "it needs $($lacking -join ', '), which the game skips or doesn't have" } }
    }
    $checks.Skipped = @(@($skipped | ForEach-Object { $_.Id }) + $missing | Sort-Object -Unique)
    $last = Read-DeskSkipped $state.Request.DeskDir
    $newOnes = @($checks.Skipped | Where-Object { $last.Known -and $last.Ids -cnotcontains $_ })
    if ($missing.Count -gt 0) {
        [void]$checks.Rows.Add((New-DeskRow 'warn' "$(Get-DeskCount $missing.Count 'mod on your list' 'mods on your list') can't be found" "$(Get-DeskSome $missing): no mod on disk has that id. Its author may have renamed it, or its Workshop item is gone."))
        [void]$checks.Asks.Add("These mod ids are on $($state.ListName) but no mod on disk has them: $($missing -join ', '). Find their new ids.")
    }
    if ($skipped.Count -gt 0) {
        $skipText = (@($skipped | ForEach-Object { "$($_.Id): $($_.Why)$(if ($newOnes -ccontains $_.Id) { ' (new)' })" }) | Select-Object -First $DESK_SHOW_IDS) -join '; '
        $isNews = ($newOnes.Count -gt 0 -or -not $last.Known)
        $sameText = $(if ($isNews) { '' } else { ' The same as at your last game.' })
        [void]$checks.Rows.Add((New-DeskRow $(if ($isNews) { 'warn' } else { 'info' }) "The game skips $(Get-DeskCount $skipped.Count 'mod' 'mods') on your list" "$skipText.$sameText"))
        if ($isNews) { [void]$checks.Asks.Add("On game $gameText the game skips these mods of $($state.ListName): " + (@($skipped | ForEach-Object { "$($_.Id) ($($_.Why))" }) -join '; ') + '.') }
    }
    if ($doubles.Count -gt 0) {
        [void]$checks.Rows.Add((New-DeskRow 'warn' "Two copies of $(Get-DeskCount $doubles.Count 'mod are' 'mods are') on disk, and one of them doesn't fit" "$(Get-DeskSome $doubles). Unsubscribe the copy you don't use."))
        [void]$checks.Asks.Add("Two copies of these mods are on disk and one doesn't fit game $($gameText): $($doubles -join '; ').")
    }
    if ($lifted.Count -gt 0) { [void]$checks.Rows.Add((New-DeskRow 'info' "RVFCompat loads $(Get-DeskCount $lifted.Count 'mod' 'mods') all the same" "$(Get-DeskSome $lifted). Our add-on lets $(if ($lifted.Count -eq 1) { 'it' } else { 'them' }) load on $gameText.")) }
    if ($renamed.Count -gt 0) { [void]$checks.Rows.Add((New-DeskRow 'info' "$(Get-DeskCount $renamed.Count 'mod on your list was' 'mods on your list were') renamed, and the game follows" (Get-DeskSome $renamed))) }
    if ($missing.Count + $skipped.Count + $doubles.Count -eq 0) { [void]$checks.Rows.Add((New-DeskRow 'ok' 'No mod on your list is skipped by the game' "All $(Get-DeskNumber $state.Listed.Mods.Count) read the way $gameText reads them.")) }
}
function Add-DeskFriendRows($checks, $state) {
    $lists = $(if ($state.Request.ModsDir) { [IO.Path]::Combine((Split-Path -Parent "$($state.Request.ModsDir)"), 'installer') } else { '' })
    $lacking = @{}
    foreach ($kind in @{ Mods = 'playset-mods.txt'; Items = 'playset-items.txt' }.GetEnumerator()) {
        $file = $(if ($lists) { [IO.Path]::Combine($lists, $kind.Value) } else { '' })
        if (-not $file -or -not [IO.File]::Exists($file)) { return }
        $friends = @([IO.File]::ReadAllText($file) -split '[;\r\n]+' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
        $lacking[$kind.Key] = @($state.Listed[$kind.Key] | Where-Object { $friends -cnotcontains $_ })
    }
    $names = @($(if ($lacking.Mods.Count -gt 0) { $lacking.Mods } else { $lacking.Items | ForEach-Object { "Workshop item $_" } }))
    if ($names.Count -eq 0) { [void]$checks.Rows.Add((New-DeskRow 'ok' 'Your friends get every mod on your list' '')); return }
    [void]$checks.Rows.Add((New-DeskRow 'warn' "Your server has $(Get-DeskCount $names.Count 'mod' 'mods') your friends don't get" "$(Get-DeskSome $names). They are turned away until the friends' list has $(if ($names.Count -eq 1) { 'it' } else { 'them' }) too."))
    [void]$checks.Asks.Add("These are on $($state.ListName) but not on the lists friends download (installer/playset-mods.txt and playset-items.txt): mods $($lacking.Mods -join ', '); Workshop items $($lacking.Items -join ', '). Add them there, at the same places, and release an update.")
}
function Add-DeskReviewRows($checks, $state) {
    $review = Get-DeskReviewInfo $state.Request.ReviewDir $state.ListName
    $state.Review = $review
    if (-not $review) {
        [void]$checks.Rows.Add((New-DeskRow 'warn' 'No mod review of your list yet' "None was found in $($state.Request.ReviewDir)\reports."))
        [void]$checks.Asks.Add("Please run the mod review for $($state.ListName).")
        return
    }
    $changedItems = @($state.Listed.Items | Where-Object { $updated = Get-DeskItemUpdatedUtc $state $_; $updated -and $updated -gt $review.AtUtc })
    $withJava = @($changedItems | Where-Object { @([IO.Directory]::GetFiles((Join-Path $state.ContentDir $_), '*.jar', [IO.SearchOption]::AllDirectories)).Count -gt 0 })
    $versionMoved = ($review.Game -and $review.Game -ne $state.GameText)
    $jarMoved = ($state.JarAt -and $state.JarAt.ToUniversalTime() -gt $review.AtUtc)
    $state.GameMoved = ($versionMoved -or $jarMoved)
    if ($changedItems.Count -eq 0 -and -not $state.GameMoved) { [void]$checks.Rows.Add((New-DeskRow 'ok' 'The mod review is up to date' "Last run $(Get-DeskWhen $review.At); nothing on your list changed since.")); return }
    $sentences = @()
    if ($changedItems.Count -gt 0) { $sentences += "$(Get-DeskCount $changedItems.Count 'mod on your list' 'mods on your list') changed since then ($(Get-DeskNumber $withJava.Count) with Java files)." }
    if ($versionMoved) { $sentences += "It judged game $($review.Game); the game is $($state.GameText) now." }
    elseif ($jarMoved) { $sentences += 'Steam updated the game since then.' }
    [void]$checks.Rows.Add((New-DeskRow 'warn' 'The mod review is due' "Last run $(Get-DeskWhen $review.At). $($sentences -join ' ')"))
    [void]$checks.Asks.Add("Please run the mod review for $($state.ListName) again. It last ran $(Get-DeskWhen $review.At). $($sentences -join ' ')")
}
# Our own mods: the host's copies in Zomboid\mods, which the setup leaves as they are on the host PC, against the app's download.
function Get-DeskTreeHashes($root) {
    $hashes = @{}
    foreach ($path in [IO.Directory]::GetFiles($root, '*', [IO.SearchOption]::AllDirectories)) {
        $relative = $path.Substring($root.Length + 1).Replace('\', '/')
        if ($relative -match '\.(pre-[^/]*|rvfriends-created)$') { continue }
        $hashes[$relative] = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash
    }
    return $hashes
}
function Get-DeskOwnVersion($modDir) {
    $info = [IO.Path]::Combine($modDir, '42', 'mod.info')
    if (-not [IO.File]::Exists($info)) { return '?' }
    $found = [regex]::Match([IO.File]::ReadAllText($info), '(?m)^modversion=(.+?)\s*$')
    return $(if ($found.Success) { $found.Groups[1].Value } else { '?' })
}
function Add-DeskOwnModRows($checks, $state) {
    $modsDir = "$($state.Request.ModsDir)"
    if (-not $modsDir -or -not [IO.Directory]::Exists($modsDir)) { return }
    $differ = @(); $compared = 0
    foreach ($folder in @([IO.Directory]::GetDirectories($modsDir) | ForEach-Object { [IO.Directory]::GetDirectories($_, 'RVF*') } | Sort-Object)) {
        $id = [IO.Path]::GetFileName($folder)
        if ($state.Listed.Mods -cnotcontains $id) { continue }
        $copy = [IO.Path]::Combine("$($state.Request.ZomboidDir)", 'mods', $id)
        if (-not [IO.Directory]::Exists($copy)) { continue }
        $compared++
        $want = Get-DeskTreeHashes $folder; $have = Get-DeskTreeHashes $copy
        $changed = @(@($want.Keys | Where-Object { $have[$_] -ne $want[$_] }) + @($have.Keys | Where-Object { -not $want.ContainsKey($_) -and $_ -like '42/media/*' }))
        if ($changed.Count -eq 0) { continue }
        $here = Get-DeskOwnVersion $copy; $there = Get-DeskOwnVersion $folder
        $versions = $(if ($here -ne $there) { "$here here, $there in the download" } else { "both $here" })
        $differ += @{ Id = $id; Text = "$id ($versions, $(Get-DeskCount $changed.Count 'file differs' 'files differ'))"; Files = @($changed | Sort-Object | Select-Object -First 3) }
    }
    if ($compared -eq 0) { return }
    if ($differ.Count -gt 0) {
        [void]$checks.Rows.Add((New-DeskRow 'warn' "$(Get-DeskCount $differ.Count 'mod of ours on this PC differs' 'mods of ours on this PC differ') from the download" "$(Get-DeskSome @($differ | ForEach-Object { $_.Text })). The setup leaves the host's own copies as they are."))
        [void]$checks.Asks.Add("Our mods in Zomboid\mods differ from the app's download: " + (@($differ | ForEach-Object { "$($_.Text): $($_.Files -join ', ')" }) -join '; ') + '. Install the download''s copies with the game closed, keeping a backup.')
    } else { [void]$checks.Rows.Add((New-DeskRow 'ok' 'Our mods match the download' "All $(Get-DeskNumber $compared) of ours on your list are the same as in the app's copy.")) }
}
# Our fixes' hooks: the anchor rules (tools\hook-rules.json in the app, rules\known-problems.json of the mod review), checked again on a mod that changed since.
function Get-DeskHookRules($request) {
    $files = @($request.HookRules, [IO.Path]::Combine("$($request.ReviewDir)", 'rules', 'known-problems.json')) | Where-Object { $_ -and (Test-Path -LiteralPath $_) }
    return @($files | ForEach-Object { @(([IO.File]::ReadAllText($_) | ConvertFrom-Json).anchors) } | Where-Object { $_ })
}
function Add-DeskHookRows($checks, $state) {
    if (-not $state.Review) { return }
    $rules = @(Get-DeskHookRules $state.Request)
    if ($rules.Count -eq 0) { return }
    $ours = @($rules | Where-Object { $state.Listed.Mods -ccontains "$($_.fix)" })
    if ($ours.Count -eq 0) {
        $named = @($rules | ForEach-Object { "$($_.fix)" } | Sort-Object -Unique)
        [void]$checks.Rows.Add((New-DeskRow 'warn' "No hook of our fixes could be checked" "$(if ($rules.Count -eq 1) { 'The one rule names' } else { "The $(Get-DeskNumber $rules.Count) rules name" }) $(Get-DeskSome $named), which $(if ($named.Count -eq 1) { 'is' } else { 'are' }) not on your list."))
        [void]$checks.Asks.Add("The hook rules of our fixes name $($named -join ', '), and none of them is on $($state.ListName). Rename them in the rules.")
        return
    }
    $changedTargets = @{}; $checked = 0; $gone = @(); $texts = @{}
    foreach ($rule in $ours) {
        if ($state.Listed.Mods -cnotcontains "$($rule.target)" -and @($state.Listed.Mods | Where-Object { $state.Look.RenamedTo[$_] -ceq "$($rule.target)" }).Count -eq 0) { continue }
        $copies = @(Get-DeskCopies $state.Look "$($rule.target)")
        if ($copies.Count -eq 0) { continue }
        $target = @(@($copies | Where-Object { -not (Get-DeskModTrouble $_ $state.GameInt) }) + $copies)[0]
        $updated = $(if ($target.Item -ne 'local') { Get-DeskItemUpdatedUtc $state $target.Item } else { $null })
        if (-not $state.GameMoved -and -not ($updated -and $updated -gt $state.Review.AtUtc)) { continue }
        $changedTargets["$($rule.target)"] = $true
        $kind = $(if ("$($rule.in)" -eq 'scripts') { 'scripts' } else { 'lua' })
        $textKey = "$($target.Dir)|$kind"
        if (-not $texts.ContainsKey($textKey)) { $texts[$textKey] = Get-DeskAnchorText $target $kind }
        foreach ($pattern in @($rule.needs)) {
            $checked++
            $fits = $false
            try { $fits = [regex]::IsMatch($texts[$textKey], "$pattern") } catch {}
            if (-not $fits) { $gone += @{ Target = "$($rule.target)"; File = [IO.Path]::GetFileName("$($rule.file)"); Pattern = "$pattern" } }
        }
    }
    if ($gone.Count -gt 0) {
        $goneText = Get-DeskSome @($gone | ForEach-Object { "$($_.Target) (for $($_.File))" } | Sort-Object -Unique)
        [void]$checks.Rows.Add((New-DeskRow 'warn' "$(Get-DeskCount $gone.Count 'hook of our fixes no longer fits' 'hooks of our fixes no longer fit')" "$goneText. A mod they lean on changed."))
        [void]$checks.Asks.Add('A mod our fixes hook into changed, and these hooks are gone: ' + (@($gone | ForEach-Object { "$($_.File) needs /$($_.Pattern)/ in $($_.Target)" }) -join '; ') + '.')
    } elseif ($state.GameMoved) { [void]$checks.Rows.Add((New-DeskRow 'ok' "Our fixes' hooks still fit" "The game changed since the review, so all $checked hooks, in $(Get-DeskCount $changedTargets.Count 'mod' 'mods'), were checked again.")) }
    elseif ($changedTargets.Count -gt 0) { [void]$checks.Rows.Add((New-DeskRow 'ok' "Our fixes' hooks still fit" "$(Get-DeskCount $changedTargets.Count 'mod they lean on' 'mods they lean on') changed since the review; all $checked hooks are still there.")) }
    else { [void]$checks.Rows.Add((New-DeskRow 'ok' "Our fixes' hooks still fit" 'None of the mods they lean on changed since the review.')) }
}
function Set-DeskPlace($checks, $place) { foreach ($row in $checks.Rows) { if (-not $row.Place) { $row.Place = $place } } }
# $request: ZomboidDir, GameDir, ServerFile, ReviewDir, DeskDir, HookRules, ModsDir.
function Get-DeskChecks($request) {
    $checks = @{ Rows = (New-Object System.Collections.ArrayList); Asks = (New-Object System.Collections.ArrayList); Skipped = @(); CheckedAt = (Get-Date).ToString('s') }
    $state = @{ Request = $request; ListName = [IO.Path]::GetFileNameWithoutExtension("$($request.ServerFile)"); Listed = (Get-DeskListMods $request.ServerFile) }
    Add-DeskGameRows $checks $state
    Set-DeskPlace $checks 'game'
    $steamKnown = Add-DeskSteamRows $checks $state
    Set-DeskPlace $checks 'steam'
    if (-not $steamKnown -or $state.GameInt -lt 0) { return $checks }
    Add-DeskFriendRows $checks $state
    Add-DeskModRows $checks $state
    Set-DeskPlace $checks 'mods'
    try { Add-DeskOwnModRows $checks $state } catch { [void]$checks.Rows.Add((New-DeskRow 'warn' 'Our own mods could not be compared with the download' (Get-DeskShort $_.Exception.Message 200))) }
    Set-DeskPlace $checks 'ours'
    if (-not $request.ReviewDir) { return $checks }
    try { Add-DeskReviewRows $checks $state } catch { [void]$checks.Rows.Add((New-DeskRow 'warn' 'The mod review could not be looked at' (Get-DeskShort $_.Exception.Message 200))) }
    Set-DeskPlace $checks 'mods'
    try { Add-DeskHookRows $checks $state } catch { [void]$checks.Rows.Add((New-DeskRow 'warn' 'Our fixes'' hooks could not be checked' (Get-DeskShort $_.Exception.Message 200))) }
    Set-DeskPlace $checks 'ours'
    return $checks
}
function Get-DeskChecksText($checks) {
    $lines = @("RV Friends host desk, before hosting ($((Get-Date).ToString('ddd d MMM, h:mm tt', $DESK_INVARIANT))):")
    foreach ($row in @($checks.Rows)) {
        $mark = switch ($row.Glyph) { 'ok' { 'fine' } 'warn' { 'needs a look' } 'error' { 'needs a look' } default { 'note' } }
        $lines += "- ($mark) $($row.Text). $($row.Sub)".TrimEnd()
    }
    foreach ($ask in @($checks.Asks)) { $lines += "Ask: $ask" }
    return ($lines -join "`r`n")
}
function Start-DeskCheck($deskFile, $request) {
    $runner = [PowerShell]::Create()
    [void]$runner.AddScript('param($deskText, $request) $ErrorActionPreference = ''Stop''; . ([ScriptBlock]::Create($deskText)); Get-DeskChecks $request').AddArgument([IO.File]::ReadAllText($deskFile)).AddArgument($request)
    return @{ Runner = $runner; Handle = $runner.BeginInvoke() }
}
function Receive-DeskCheck($job) {
    try {
        $got = @($job.Runner.EndInvoke($job.Handle))
        if ($got.Count -gt 0 -and $got[-1].Rows) { return $got[-1] }
        $trouble = @($job.Runner.Streams.Error)
        $why = $(if ($trouble.Count -gt 0) { "$($trouble[0])" } else { 'it gave no answer' })
        return @{ Rows = @(New-DeskRow 'warn' 'The checks before hosting could not run' (Get-DeskShort $why 200)); Asks = @(); Skipped = @() }
    } catch {
        return @{ Rows = @(New-DeskRow 'warn' 'The checks before hosting could not run' (Get-DeskShort $_.Exception.Message 200)); Asks = @(); Skipped = @() }
    } finally { try { $job.Runner.Dispose() } catch {} }
}

# ---- what the preview screen shows (-Demo hostdesk): made-up data shaped like a real evening on the host PC
function Get-DeskDemo {
    $checks = @{ Skipped = @('ViewpointVisualFixes')
        Asks = @('Please run the mod review for RVFriendsSPMP again. It last ran Mon 14 Dec, 6:25 PM. 50 mods on your list changed since then (13 with Java files). It judged game 42.22.2; the game is 42.23.0 now.')
        Rows = @(
            (New-DeskRow 'ok' 'Game 42.23.0' 'Unchanged since your last start (Tue 15 Dec, 6:55 PM).'),
            (New-DeskRow 'ok' 'Steam has nothing waiting to download' 'For the mods on your server list.'),
            (New-DeskRow 'ok' 'All 472 Workshop items on your list are on disk' ''),
            (New-DeskRow 'info' 'The game skips 1 mod on your list' 'ViewpointVisualFixes: it says it stops at 42.22. The same as at your last game.'),
            (New-DeskRow 'info' 'RVFCompat loads 1 mod all the same' 'ViewpointCropVisibility (it says it stops at 42.22). Our add-on lets it load on 42.23.0.'),
            (New-DeskRow 'warn' 'The mod review is due' 'Last run Mon 14 Dec, 6:25 PM. 50 mods on your list changed since then (13 with Java files). It judged game 42.22.2; the game is 42.23.0 now.'),
            (New-DeskRow 'ok' 'Our fixes'' hooks still fit' 'The game changed since the review, so all 27 hooks, in 10 mods, were checked again.')) }
    $report = [pscustomobject]@{ session = '20261213-224002'; button = 'Host a game'; started = '2026-12-13T22:40:02'; ended = '2026-12-13T23:01:43'; game_seconds = 1301; reached_world = $true
        world_after_seconds = 142; world_seconds = 1159; ending = 'clean'; hosted = $true; server_saved = $true; server_stopped_as_host_left = $true; windows_records = @(); java_crash_files = @()
        game_log = [pscustomobject]@{ error_lines = 5; most_errors = @([pscustomobject]@{ source = 'AngelCodeFont.parseFnt'; lines = 3 }, [pscustomobject]@{ source = 'Basements.mergeRoomsOntoMetaCell'; lines = 1 }); last_line_at = '2026-12-13T23:01:41' }
        server_log = [pscustomobject]@{ error_lines = 78; most_errors = @(); last_line_at = '2026-12-13T23:01:40' }
        add_ons_loaded = @('RVFCareers', 'RVFDrivingView', 'RVFFixes', 'RVFHeldItemsFix', 'RVFRecoil', 'RVFTBFreezeFix', 'RVFTickTrims')
        add_ons_that_said_so = @('RVFCareers', 'RVFDrivingView', 'RVFFixes', 'RVFHeldItemsFix', 'RVFRecoil', 'RVFTBFreezeFix', 'RVFTickTrims' | ForEach-Object { [pscustomobject]@{ name = $_; said = 'loaded' } })
        add_ons_silent = @(); host_agent_said = ''; skipped_by_game = @('ViewpointVisualFixes'); tests_counted = @('java-gc-log', 'speed-check'); tests_not_counted = @(); log_parts = @()
        mods_loaded = [pscustomobject]@{ game = 537; server = 538 }; game_lacks_server_mods = @(); kept_logs = 'D:\Claude Work\host-desk\games\20261213-224002\logs'
        speed_check = @([pscustomobject]@{ session = 'HOSTED, YOUR GAME'; when = 'Sun 13 Dec 2026, 10:51 PM to 11:01 PM'; result = 'AS USUAL' }, [pscustomobject]@{ session = 'HOSTED, SERVER SIDE'; when = 'Sun 13 Dec 2026, 10:50 PM to 11:01 PM'; result = 'SLOWER THAN USUAL (mod scripts per update (ms) 23% worse)' }) }
    return @{ Checks = $checks; Report = $report }
}
