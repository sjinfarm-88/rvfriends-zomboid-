# RV Friends app
# Line 1 is read by pattern: Update.ps1 and this app take a downloaded app file only when it begins so.
# Plain ASCII: Windows PowerShell 5.1 misreads other characters in a file without a BOM.
param([switch]$Background, [switch]$Undo, [switch]$Continue, [string]$Demo = '', [string]$Shot = '', [string]$Theme = '', [string]$AutoTest = '', [string]$TestRunner = '', [string]$HostTask = '')

$ErrorActionPreference = 'Stop'
$REPO    = 'sjinfarm-88/rvfriends-zomboid-'
$BRANCH  = $(if ($env:RVF_BRANCH) { $env:RVF_BRANCH } else { 'main' })     # RVF_BRANCH and RVF_BASE: test runs only
$RAW_URL     = "https://raw.githubusercontent.com/$REPO/$BRANCH"
$ZIP_URL     = "https://codeload.github.com/$REPO/zip/" + $(if ($BRANCH -match '^[0-9a-f]{40}$') { $BRANCH } else { "refs/heads/$BRANCH" })
$PAGE_URL    = "https://github.com/$REPO"
$MODS_GB = 12                      # GB of Workshop items on disk (measured 2026-12-12)
# The hosted server is a child java.exe; only java.exe reads JDK_JAVA_OPTIONS. deny-new: approved Java mods only.
$HOST_JAVA_OPTIONS = '-agentlib:zbNative=policy=deny-new'
$HOST_SERVER_FILE  = 'Zomboid\Server\RVFriendsSPMP.ini'
$HOST_FOOT      = 'On this PC, Play and Host a game both start the game ready for hosting: a server you host loads the mods'' Java parts too (ZombieBuddy). To host, choose Host on the game''s main menu, as usual. A game started from Steam itself is not ready for hosting.'
$HOST_OPEN_FOOT = 'Project Zomboid is open. If you started it here, with Play or Host a game, it is ready for hosting. If it was started from Steam, quit the game first and start it here before you host: otherwise your server runs without the mods'' Java parts.'
$HOST_STEAM_ASK_SEC      = 45
$HOST_STEAM_ASK_OPEN_SEC = 15
# Host agent: Windows keeps 4120 bytes of a server's unread error output; once full the server stops for good
# (2026-12-12: Host screen stuck on "Downloaded X of Y"). The agent reads it. See docs\MAINTAINING.md.
$HOST_AGENT_FILE    = 'RVFriendsHostAgent.jar'
$HOST_AGENT_SHA256  = 'ceb92de7d36a65b6efbfaaf858952d088b4912d3dacc654027c9c32621c09558'      # tools\check.ps1 reads this line and compares it with the jar in gui\
$HOST_AGENT_TRY_SEC = 20
# Tests that start with the game (host PC only). tests-folder.txt in this app's folder names their folder;
# without it nothing of this shows. Rules and file format: docs\MAINTAINING.md.
$TESTS_POINTER_FILE   = 'tests-folder.txt'
$TESTS_ANSWERS_FILE   = 'tests-answers.json'
$TESTS_PLAN_FOLDER    = 'tests-run'
$TESTS_MOST           = 12
$TESTS_FILE_BYTES     = 20000
$TESTS_UNTIL_DAYS     = 31
$TESTS_EARLY_EXIT_SEC = 30
$TESTS_STEP_MINUTES   = 10
$TESTS_RUNNER_HOURS   = 24
$TESTS_WAIT_FOR_GAME_FULLY_EXITED_SEC = 60
$TESTS_SAME_PROCESS_START_SLACK_SEC   = 5
$DESK_FILE_NAME = 'RVFriendsHost.ps1'
# Refused in a test: options that load other code, read more options from a file, run a program, or make
# Java print and end. The same list is in docs\MAINTAINING.md ("What a test may hand to Java").
$TESTS_JAVA_REFUSED  = '-javaagent', '-agentlib', '-agentpath', '-Xrun', '-Xdebug', '-Xbootclasspath', '-Xshare:dump', '-Xinternalversion', '-XshowSettings', '-Xdiag', '-Xlog:help',
    '-XX:Flags', '-XX:VMOptionsFile', '-XX:OnError', '-XX:OnOutOfMemoryError', '-XX:+PrintFlagsInitial', '-Djava.class.path', '-Djava.library.path',
    '-XX:SharedArchiveFile', '-XX:AOTCache', '-XX:AOTConfiguration', '-XX:AOTMode', '-XX:CompileCommandFile', '-XX:CompilerDirectivesFile', '-Djava.system.class.loader', '-Dsun.boot.library.path'
# The only --name=value options the game's own Java knows; java.exe's others would keep it from starting.
$TESTS_JAVA_DASHDASH = 'add-reads', 'add-exports', 'add-opens', 'add-modules', 'enable-native-access', 'illegal-native-access', 'limit-modules', 'sun-misc-unsafe-memory-access', 'finalization'
# Options that only record. Any other option makes a test one that "changes how the game runs".
$TESTS_JAVA_WATCHING = '-Xlog', '-verbose:', '-XX:StartFlightRecording', '-XX:FlightRecorderOptions', '-XX:NativeMemoryTracking', '-XX:+HeapDumpOnOutOfMemoryError', '-XX:HeapDumpPath', '-XX:ErrorFile',
    '-XX:+UnlockDiagnosticVMOptions', '-XX:+PrintFlagsFinal', '-XX:+PrintCommandLineFlags'
$base    = $(if ($env:RVF_BASE) { $env:RVF_BASE } else { Join-Path $env:LOCALAPPDATA 'RVFriends' })
$app     = Join-Path $base 'app'
$selfHome = Join-Path $base 'RVFriendsApp.ps1'      # the copy the shortcuts start
$icoHome  = Join-Path $base 'rvfriends.ico'
$psExe   = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$utf8NoBom = New-Object System.Text.UTF8Encoding $false
$isPreview = [bool]($Demo -or ($Shot -and -not $AutoTest))
try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}
if (-not (Test-Path -LiteralPath $base)) { New-Item -ItemType Directory -Path $base -Force | Out-Null }

# ---- small helpers (no window needed)
function Write-AppLog($m) {
    try { [IO.File]::AppendAllText((Join-Path $base 'app-log.txt'), ((Get-Date).ToString('s') + '  ' + $m + "`r`n"), $utf8NoBom) } catch {}
}
function Read-Text($path) { if (Test-Path -LiteralPath $path) { return ([IO.File]::ReadAllText($path)).Trim() }; return '' }
function Read-Shared($path) {
    try {
        $file = New-Object IO.FileStream($path, [IO.FileMode]::Open, [IO.FileAccess]::Read, ([IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete))
        try { return (New-Object IO.StreamReader $file).ReadToEnd() } finally { $file.Dispose() }
    } catch { return '' }
}
function Get-LocalVersion { return (Read-Text (Join-Path $app 'version.txt')) }
function Get-InstalledVersion { return (Read-Text (Join-Path $base 'installed.txt')) }
function Test-Version($v) { return [bool]($v -and $v.Length -le 40 -and $v -match '^[0-9A-Za-z][0-9A-Za-z.\-]*$') }
function Compare-Version($one, $two) {
    # 1: first is newer, -1: older, 0: same. A part that isn't a number makes the first count as newer.
    $x = @($one -split '\.'); $y = @($two -split '\.')
    for ($i = 0; $i -lt [math]::Max($x.Count, $y.Count); $i++) {
        $m = 0; $n = 0
        if ($i -lt $x.Count -and -not [int]::TryParse($x[$i], [ref]$m)) { return 1 }
        if ($i -lt $y.Count -and -not [int]::TryParse($y[$i], [ref]$n)) { return 1 }
        if ($m -gt $n) { return 1 }; if ($m -lt $n) { return -1 }
    }
    return 0
}
# CHANGES.txt: a line starting with a version (2026.12.12.2 Title) begins an entry; "- text" lines follow.
function Read-Changes($text, $newerThan) {
    $entries = New-Object System.Collections.ArrayList
    $cur = $null
    foreach ($rawLine in ("$text" -split "\r?\n")) {
        $line = $rawLine.TrimEnd()
        if (-not $line.Trim()) { continue }
        $m = [regex]::Match($line, '^(\d{4}\.\d{1,2}\.\d{1,2}\.\d+)\s*[-:]?\s*(.*)$')
        if ($m.Success) {
            $cur = @{ Version = $m.Groups[1].Value; Title = $m.Groups[2].Value.Trim(); Items = (New-Object System.Collections.ArrayList) }
            [void]$entries.Add($cur)
        } elseif ($cur) {
            $t = $line.Trim()
            if ($t -match '^[-*]\s+(.*)$') { [void]$cur.Items.Add($Matches[1].Trim()) }
            elseif ($cur.Items.Count -gt 0) { $cur.Items[$cur.Items.Count - 1] = $cur.Items[$cur.Items.Count - 1] + ' ' + $t }
            elseif ($cur.Title) { $cur.Title = $cur.Title + ' ' + $t }
            else { $cur.Title = $t }
        }
    }
    $out = @()
    foreach ($e in $entries) { if (-not $newerThan -or (Compare-Version $e.Version $newerThan) -gt 0) { $out += $e } }
    return @($out | Select-Object -First 6)
}
function Get-SteamPath {
    foreach ($key in 'HKCU:\Software\Valve\Steam', 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam', 'HKLM:\SOFTWARE\Valve\Steam') {
        try {
            $reg = Get-ItemProperty -Path $key -ErrorAction Stop
            foreach ($n in 'SteamPath', 'InstallPath') { if ($reg.$n -and (Test-Path -LiteralPath $reg.$n)) { return [IO.Path]::GetFullPath(($reg.$n -replace '/', '\')) } }
        } catch {}
    }
    return $null
}
function Get-GameFolder($steam) {
    $libs = @()
    if ($steam) {
        $libs += $steam
        $vdf = Join-Path $steam 'steamapps\libraryfolders.vdf'
        if (Test-Path -LiteralPath $vdf) {
            foreach ($m in [regex]::Matches((Get-Content -LiteralPath $vdf -Raw -Encoding UTF8), '"path"\s+"([^"]+)"')) { $libs += ($m.Groups[1].Value -replace '\\\\', '\') }
        }
    }
    foreach ($l in $libs) {
        $g = "$l".TrimEnd('\') + '\steamapps\common\ProjectZomboid'
        if (Test-GameDir $g) { return $g }
    }
    return $null
}
function Test-GameDir($folder) { return ("$folder" -and (Test-Path -LiteralPath ("$folder".TrimEnd('\') + '\ProjectZomboid64.exe'))) }
function Test-GameRunning { return [bool](Get-Process -Name 'ProjectZomboid64', 'ProjectZomboid32' -ErrorAction SilentlyContinue) }
# The host PC is the one with the server's settings file (the setup helper uses the same test).
function Test-HostPc {
    try { return [bool](Test-Path -LiteralPath (Join-Path $env:USERPROFILE $HOST_SERVER_FILE)) } catch { return $false }
}
function Test-AtHome {
    try { return ([IO.Path]::GetFullPath($PSCommandPath) -eq [IO.Path]::GetFullPath($selfHome)) } catch { return ($PSCommandPath -eq $selfHome) }
}
function Set-OwnShortcut($extra) {
    $lnk = Join-Path $base 'RV Friends Zomboid.lnk'
    Set-Shortcut $lnk $extra 'Update the RV Friends mod setup, then start Project Zomboid'
    return $lnk
}
# Started through a shortcut, the app shows its own icon and name on the taskbar; started directly, PowerShell's.
function Start-Self($extra) {
    try {
        Start-Process -FilePath (Set-OwnShortcut $extra)
        return
    } catch { Write-AppLog ("start through the shortcut didn't work: " + $_.Exception.Message) }
    $a = '-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + $selfHome + '"'
    if ($extra) { $a += ' ' + $extra }
    Start-Process -FilePath $psExe -ArgumentList $a -WindowStyle Hidden -WorkingDirectory $base
}
function Set-Shortcut($lnk, $arguments, $description) {
    $ws = New-Object -ComObject WScript.Shell
    $link = $ws.CreateShortcut($lnk)
    $asItWas = "$($link.TargetPath)|$($link.Arguments)|$($link.WorkingDirectory)|$($link.WindowStyle)|$($link.Description)|$($link.IconLocation)"
    $link.TargetPath = $psExe
    $link.Arguments = '-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + $selfHome + '"' + $(if ($arguments) { ' ' + $arguments } else { '' })
    $link.WorkingDirectory = $base
    # 7 = minimised: then Windows never hands PowerShell's console to Windows Terminal (it takes over only starts
    # that are neither hidden nor minimised); -WindowStyle Hidden takes it off the taskbar a moment later.
    $link.WindowStyle = 7
    $link.Description = $description
    if (Test-Path -LiteralPath $icoHome) { $link.IconLocation = "$icoHome,0" }
    $asItIs = "$($link.TargetPath)|$($link.Arguments)|$($link.WorkingDirectory)|$($link.WindowStyle)|$($link.Description)|$($link.IconLocation)"
    if ($asItIs -ne $asItWas -or -not (Test-Path -LiteralPath $lnk)) { $link.Save() }
}
function Get-StartupLink { return (Join-Path ([Environment]::GetFolderPath('Startup', 'DoNotVerify')) 'RV Friends update check.lnk') }

# ---- tests that start with the game (host PC only)
function Get-PlainText($text, $most) {
    $plain = ("$text" -replace '[\x00-\x1F\x7F]+', ' ').Trim()
    if ($plain.Length -gt $most) { $plain = $plain.Substring(0, $most) + '...' }
    return $plain
}
# Newer PowerShell versions hand a time from a JSON file back as a date; this gives back the text.
function Get-TimeText($value) { if ($value -is [DateTime]) { return $value.ToString('s') }; return "$value" }
function Get-Sha256Text([byte[]]$bytes) {
    $hasher = [Security.Cryptography.SHA256]::Create()
    try { return ([BitConverter]::ToString($hasher.ComputeHash($bytes)) -replace '-', '').ToLowerInvariant() } finally { $hasher.Dispose() }
}
function Write-JsonFile($path, $table) {
    $folder = Split-Path -Parent $path
    if (-not (Test-Path -LiteralPath $folder)) { New-Item -ItemType Directory -Path $folder -Force | Out-Null }
    [IO.File]::WriteAllText(($path + '.new'), (($table | ConvertTo-Json -Depth 8) + "`r`n"), $utf8NoBom)
    Move-Item -LiteralPath ($path + '.new') -Destination $path -Force
}
# The ...Trouble functions and the try-outs answer '' when all is well, otherwise the reason as text.
function Get-TestPathTrouble($path) {
    $full = "$path"
    if ($full.Length -lt 4 -or $full.Length -gt 240) { return 'a path must be 4 to 240 characters long' }
    if ($full -notmatch '^[A-Za-z]:\\[^\\]') { return 'a path must be a full one that starts with its drive letter: ' + (Get-PlainText $full 120) }
    if ($full.Substring(2) -match '[\x00-\x1F\x7F"<>|*?:]') { return 'a path has a character that Windows does not allow in the name of a file: ' + (Get-PlainText $full 120) }
    if ($full -match '\\\.{1,2}(\\|$)') { return 'a path must not go through . or ..: ' + (Get-PlainText $full 120) }
    return ''
}
# No % in the tests folder's name: every step's line goes through cmd.exe.
function Get-TestsDir {
    try {
        $pointer = Join-Path $base $TESTS_POINTER_FILE
        if (-not (Test-Path -LiteralPath $pointer)) { return '' }
        $named = ''
        foreach ($pointerLine in [IO.File]::ReadAllLines($pointer)) { if ("$pointerLine".Trim()) { $named = "$pointerLine".Trim().TrimEnd('\'); break } }
        if (-not $named -or (Get-TestPathTrouble $named) -or $named.Contains('%')) { return '' }
        if (-not (Test-Path -LiteralPath $named -PathType Container)) { return '' }
        return $named
    } catch { return '' }
}
# The game's starter splits its start line as Windows does and turns each word into the ANSI code page: so no
# double quote, no backslash at the end, no letter outside that code page.
function Get-JavaOptionTrouble($javaOption) {
    $option = "$javaOption"
    $shown = Get-PlainText $option 120
    if (-not $option.Trim()) { return 'an option for Java is empty' }
    if ($option.Length -gt 400) { return "an option for Java is longer than 400 characters: $shown" }
    if ($option -match '[\x00-\x1F\x7F"]') { return "an option for Java holds a double quote or a control character: $shown" }
    if ($option.EndsWith('\')) { return "an option for Java ends in a backslash: $shown" }
    $pcLetters = [Text.Encoding]::Default
    if ($pcLetters.GetString($pcLetters.GetBytes($option)) -cne $option) { return "an option for Java has letters that the game's starter can't pass on to Java: $shown" }
    foreach ($refused in $TESTS_JAVA_REFUSED) {
        if ($option.StartsWith($refused, [StringComparison]::Ordinal)) { return "a test may not add the option $refused to Java: $shown" }
    }
    if ($option -cmatch '^--([a-z\-]+)=.') {
        if ($TESTS_JAVA_DASHDASH -cnotcontains $Matches[1]) { return "the game's Java does not know the option --$($Matches[1]) (java.exe may, but the game starts Java in another way): $shown" }
        return ''
    }
    if ($option -cmatch '^-XX:[+\-]?[A-Za-z]' -or $option -cmatch '^-X[a-z]' -or $option -cmatch '^-D[A-Za-z0-9_.\-]+=' -or $option -cmatch '^-verbose:[a-z]+$') { return '' }
    return "an option for Java must look like -X..., -XX:..., -Dname=value, --name=value or -verbose:...: $shown"
}
function Test-JavaOptionWatches($javaOption) {
    foreach ($watching in $TESTS_JAVA_WATCHING) { if ("$javaOption".StartsWith($watching, [StringComparison]::Ordinal)) { return $true } }
    return $false
}
# {pid} stays as it is here: the game's process number is known only once the game runs.
function Expand-TestText($text, $places) {
    $expanded = "$text"
    foreach ($placeName in @($places.Keys)) { $expanded = $expanded.Replace('{' + $placeName + '}', "$($places[$placeName])") }
    return $expanded
}
function Read-TestFile($path, $places) {
    $one = @{ Id = [IO.Path]::GetFileNameWithoutExtension($path); File = [IO.Path]::GetFileName($path); Sha = ''; Trouble = ''; Title = ''; What = ''; From = ''; UntilText = ''
              Sessions = 0; AuthorOn = $true; Ended = $false; GameOptions = @(); ServerOptions = @(); Folders = @(); Steps = @(); ChangesGame = $false; ChangesServer = $false }
    try {
        $bytes = [IO.File]::ReadAllBytes($path)
        $one.Sha = Get-Sha256Text $bytes
        if ($one.Id -cnotmatch '^[a-z0-9][a-z0-9\-]{2,39}$') { throw 'the name of the file must be 3 to 40 characters: a-z, 0-9 and hyphens' }
        if ($bytes.Length -gt $TESTS_FILE_BYTES) { throw "the file is larger than $TESTS_FILE_BYTES bytes" }
        $fileText = $utf8NoBom.GetString($bytes)
        if ($fileText.Length -gt 0 -and $fileText[0] -eq [char]0xFEFF) { $fileText = $fileText.Substring(1) }
        $json = $null
        try { $json = $fileText | ConvertFrom-Json } catch { throw 'it is not valid JSON' }
        if ($json -isnot [System.Management.Automation.PSCustomObject]) { throw 'it is not a JSON object' }
        $have = @{}
        foreach ($field in $json.PSObject.Properties) {
            if (('format', 'title', 'what', 'from', 'until', 'sessions', 'on', 'game_java_options', 'server_java_options', 'folders', 'steps') -cnotcontains $field.Name) { throw ('it has a field this app does not know: ' + (Get-PlainText $field.Name 40)) }
            $have[$field.Name] = $field.Value
        }
        if ($have['format'] -is [string] -or "$($have['format'])" -cne '1') { throw 'format must be 1' }
        foreach ($need in @(@('title', 60), @('what', 300), @('from', 60))) {
            $words = $have[$need[0]]
            if ($words -isnot [string] -or -not $words.Trim()) { throw "$($need[0]) is missing" }
            if ($words.Length -gt $need[1]) { throw "$($need[0]) is longer than $($need[1]) characters" }
            if ($words -match '[\x00-\x1F\x7F]') { throw "$($need[0]) holds a line break or another control character" }
        }
        $one.Title = $have['title'].Trim(); $one.What = $have['what'].Trim(); $one.From = $have['from'].Trim()
        $untilText = $have['until']; $untilDay = [DateTime]::MinValue
        if ($untilText -is [DateTime]) { $untilText = $untilText.ToString('yyyy-MM-dd') }
        if ($untilText -isnot [string] -or $untilText -notmatch '^\d{4}-\d{2}-\d{2}$' -or
            -not [DateTime]::TryParseExact($untilText, 'yyyy-MM-dd', [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::None, [ref]$untilDay)) { throw 'until must be a day, written like 2026-12-31' }
        $today = (Get-Date).Date
        if ($untilDay -gt $today.AddDays($TESTS_UNTIL_DAYS)) { throw "until is more than $TESTS_UNTIL_DAYS days ahead" }
        $one.UntilText = $untilText; $one.Ended = ($untilDay -lt $today)
        if ($have.ContainsKey('sessions')) {
            $count = $have['sessions']
            if (($count -isnot [int] -and $count -isnot [long]) -or $count -lt 1 -or $count -gt 50) { throw 'sessions must be a whole number from 1 to 50' }
            $one.Sessions = [int]$count
        }
        if ($have.ContainsKey('on')) {
            if ($have['on'] -isnot [bool]) { throw 'on must be true or false' }
            $one.AuthorOn = [bool]$have['on']
        }
        foreach ($kind in 'game_java_options', 'server_java_options') {
            $taken = @()
            if ($have.ContainsKey($kind)) {
                if ($have[$kind] -isnot [array]) { throw "$kind must be a list" }
                if (@($have[$kind]).Count -gt 8) { throw "$kind holds more than 8 options" }
                foreach ($rawOption in @($have[$kind])) {
                    if ($rawOption -isnot [string]) { throw "$kind must hold texts only" }
                    $option = Expand-TestText $rawOption $places
                    if ($option -match '\{[a-z_]+\}') { throw "${kind}: a placeholder this app does not know in " + (Get-PlainText $rawOption 120) }
                    $optionTrouble = Get-JavaOptionTrouble $option
                    if ($optionTrouble) { throw "${kind}: $optionTrouble" }
                    $taken += $option
                }
            }
            if ($kind -eq 'game_java_options') { $one.GameOptions = $taken } else { $one.ServerOptions = $taken }
        }
        if ($have.ContainsKey('folders')) {
            if ($have['folders'] -isnot [array]) { throw 'folders must be a list' }
            if (@($have['folders']).Count -gt 4) { throw 'folders holds more than 4' }
            foreach ($rawFolder in @($have['folders'])) {
                if ($rawFolder -isnot [string]) { throw 'folders must hold texts only' }
                $folder = (Expand-TestText $rawFolder $places).TrimEnd('\')
                $folderTrouble = Get-TestPathTrouble $folder
                if ($folderTrouble) { throw "folders: $folderTrouble" }
                $one.Folders += $folder
            }
        }
        if ($have.ContainsKey('steps')) {
            if ($have['steps'] -isnot [array]) { throw 'steps must be a list' }
            if (@($have['steps']).Count -gt 6) { throw 'steps holds more than 6' }
            $number = 0
            foreach ($rawStep in @($have['steps'])) {
                $number++
                if ($rawStep -isnot [System.Management.Automation.PSCustomObject]) { throw "step $number is not a JSON object" }
                $stepHas = @{}
                foreach ($field in $rawStep.PSObject.Properties) {
                    if (('when', 'after_minutes', 'run', 'args', 'timeout_minutes', 'runs_until_exit') -cnotcontains $field.Name) { throw ("step $number has a field this app does not know: " + (Get-PlainText $field.Name 40)) }
                    $stepHas[$field.Name] = $field.Value
                }
                $when = $stepHas['when']
                if ($when -isnot [string] -or (('start', 'in-world', 'exit') -cnotcontains $when)) { throw "step ${number}: when must be start, in-world or exit" }
                $minutes = @{ after_minutes = 0; timeout_minutes = $TESTS_STEP_MINUTES }
                foreach ($minutesName in 'after_minutes', 'timeout_minutes') {
                    if (-not $stepHas.ContainsKey($minutesName)) { continue }
                    $given = $stepHas[$minutesName]
                    if ($given -isnot [int] -and $given -isnot [long] -and $given -isnot [decimal] -and $given -isnot [double]) { throw "step ${number}: $minutesName must be a number" }
                    if ($given -lt 0 -or $given -gt 600 -or ($minutesName -eq 'timeout_minutes' -and $given -le 0)) { throw "step ${number}: $minutesName must be " + $(if ($minutesName -eq 'timeout_minutes') { 'more than 0 and at most 600' } else { 'from 0 to 600' }) }
                    $minutes[$minutesName] = [double]$given
                }
                $untilExit = $false
                if ($stepHas.ContainsKey('runs_until_exit')) {
                    if ($stepHas['runs_until_exit'] -isnot [bool]) { throw "step ${number}: runs_until_exit must be true or false" }
                    $untilExit = [bool]$stepHas['runs_until_exit']
                }
                if ($untilExit -and $when -eq 'exit') { throw "step ${number}: a step that runs when the game has ended can't run until the game ends" }
                if ($stepHas['run'] -isnot [string] -or -not $stepHas['run'].Trim()) { throw "step ${number}: run is missing" }
                $program = Expand-TestText $stepHas['run'].Trim() $places
                $programTrouble = Get-TestPathTrouble $program
                if ($programTrouble) { throw "step ${number}: $programTrouble" }
                if ($program.Contains('%')) { throw "step ${number}: the path of the program holds a percent sign" }
                if (('.ps1', '.bat', '.cmd', '.exe') -notcontains [IO.Path]::GetExtension($program).ToLowerInvariant()) { throw "step ${number}: run must name a .ps1, .bat, .cmd or .exe file" }
                if (-not (Test-Path -LiteralPath $program -PathType Leaf)) { throw ("step ${number}: the program to run is not there: " + (Get-PlainText $program 200)) }
                $words = @()
                if ($stepHas.ContainsKey('args')) {
                    if ($stepHas['args'] -isnot [array]) { throw "step ${number}: args must be a list" }
                    if (@($stepHas['args']).Count -gt 10) { throw "step ${number}: args holds more than 10" }
                    foreach ($rawWord in @($stepHas['args'])) {
                        if ($rawWord -isnot [string]) { throw "step ${number}: args must hold texts only" }
                        $word = Expand-TestText $rawWord $places
                        if ($word.Length -gt 400 -or $word -match '[\x00-\x1F\x7F"%]' -or $word.EndsWith('\')) { throw "step ${number}: an argument is longer than 400 characters, holds a double quote, a percent sign or a control character, or ends in a backslash" }
                        $words += $word
                    }
                }
                $one.Steps += @{ Number = $number; When = $when; AfterSec = [int][math]::Round($minutes.after_minutes * 60); LimitSec = [int][math]::Max(1, [math]::Round($minutes.timeout_minutes * 60))
                                 HasLimit = $stepHas.ContainsKey('timeout_minutes'); UntilExit = $untilExit; Run = $program; Words = $words }
            }
        }
        if (($one.GameOptions.Count + $one.ServerOptions.Count + $one.Steps.Count) -eq 0) { throw 'it has no options for Java and no steps, so there is nothing to start' }
        $one.ChangesGame = (@($one.GameOptions | Where-Object { -not (Test-JavaOptionWatches $_) }).Count -gt 0)
        $one.ChangesServer = (@($one.ServerOptions | Where-Object { -not (Test-JavaOptionWatches $_) }).Count -gt 0)
    } catch { $one.Trouble = Get-PlainText "$($_.Exception.Message)" 400 }
    return $one
}
function Read-TestStatus($testsDir, $id) {
    $status = [ordered]@{ id = "$id"; title = ''; file_sha256 = ''; state = ''; why = ''; state_since = ''; sessions_counted = 0; sessions_wanted = 0; stopped_sha256 = ''; stopped_at = ''; last_session = $null }
    try {
        $statusFile = Join-Path (Join-Path $testsDir 'status') ("$id" + '.json')
        if (Test-Path -LiteralPath $statusFile) {
            $was = [IO.File]::ReadAllText($statusFile) | ConvertFrom-Json
            foreach ($name in @($status.Keys)) {
                if ($name -eq 'id') { continue }
                $field = $was.PSObject.Properties[$name]
                if ($field -and $null -ne $field.Value) { $status[$name] = $field.Value }
            }
            $status['sessions_counted'] = [int]$status['sessions_counted']
            $status['stopped_at'] = Get-TimeText $status['stopped_at']
            $status['state_since'] = Get-TimeText $status['state_since']
        }
    } catch {}
    return $status
}
# Read again before every write: the app and the -TestRunner helper both write this file.
function Save-TestStatus($testsDir, $id, $changes) {
    $status = Read-TestStatus $testsDir $id
    $stateWas = "$($status['state'])|$($status['why'])"
    foreach ($name in @($changes.Keys)) { $status["$name"] = $changes[$name] }
    if ("$($status['state'])|$($status['why'])" -ne $stateWas -or -not $status['state_since']) { $status['state_since'] = (Get-Date).ToString('s') }
    Write-JsonFile (Join-Path (Join-Path $testsDir 'status') ("$id" + '.json')) $status
}
function Load-TestAnswers {
    $answers = [ordered]@{ ask = $true; tests = @{} }
    try {
        $answersFile = Join-Path $base $TESTS_ANSWERS_FILE
        if (Test-Path -LiteralPath $answersFile) {
            $was = [IO.File]::ReadAllText($answersFile) | ConvertFrom-Json
            if ($was.PSObject.Properties['ask'] -and $was.ask -is [bool]) { $answers.ask = $was.ask }
            if ($was.PSObject.Properties['tests'] -and $was.tests) {
                foreach ($entry in $was.tests.PSObject.Properties) {
                    if ($entry.Value -and $entry.Value.PSObject.Properties['sha256']) { $answers.tests[$entry.Name] = @{ sha256 = "$($entry.Value.sha256)"; yes = [bool]$entry.Value.yes; at = (Get-TimeText $entry.Value.at) } }
                }
            }
        }
    } catch {}
    return $answers
}
function Save-TestAnswers($answers) { try { Write-JsonFile (Join-Path $base $TESTS_ANSWERS_FILE) $answers } catch {} }
function Set-TestAnswer($id, $sha, $yes) {
    $answers = Load-TestAnswers
    $answers.tests["$id"] = @{ sha256 = "$sha"; yes = [bool]$yes; at = (Get-Date).ToString('s') }
    Save-TestAnswers $answers
}
# $record: each test's state also goes to status\<id>.json, where whoever wrote the test reads it.
function Get-Tests($gameDir, $sessionName, $record) {
    $testsDir = Get-TestsDir
    if (-not $testsDir) { return @() }
    $gameShown = $(if ("$gameDir") { "$gameDir".TrimEnd('\') } else { 'C:\ProjectZomboid' })
    $places = @{ game = $gameShown; zomboid = (Join-Path $env:USERPROFILE 'Zomboid'); tests = $testsDir; session = "$sessionName"; logs = (Join-Path (Join-Path $testsDir 'logs') "$sessionName") }
    $answers = Load-TestAnswers
    $found = @()
    $files = @(Get-ChildItem -LiteralPath $testsDir -Filter '*.json' -File -ErrorAction SilentlyContinue | Where-Object { $_.Extension -eq '.json' } | Sort-Object Name | Select-Object -First $TESTS_MOST)
    foreach ($file in $files) {
        $one = Read-TestFile $file.FullName $places
        $status = Read-TestStatus $testsDir $one.Id
        $hasCountForThisFile = ("$($status['file_sha256'])" -eq $one.Sha)
        $one.Counted = $(if ($hasCountForThisFile) { [int]$status['sessions_counted'] } else { 0 })
        $answer = $answers.tests[$one.Id]
        $said = ($answer -and $answer.sha256 -eq $one.Sha)
        $one.State = ''; $one.Why = ''
        if ($one.Trouble) { $one.State = 'refused'; $one.Why = $one.Trouble }
        elseif ($one.Ended) { $one.State = 'ended'; $one.Why = "its last day was $($one.UntilText)" }
        elseif (-not $one.AuthorOn) { $one.State = 'author-off' }
        elseif ($one.Sessions -gt 0 -and $one.Counted -ge $one.Sessions) { $one.State = 'done' }
        elseif ("$($status['stopped_sha256'])" -eq $one.Sha -and -not ($said -and $answer.yes -and [string]::CompareOrdinal("$($answer.at)", "$($status['stopped_at'])") -gt 0)) { $one.State = 'stopped'; $one.Why = "$($status['why'])" }
        elseif ($said) { $one.State = $(if ($answer.yes) { 'on' } else { 'off' }) }
        elseif ($answers.ask -or $one.ChangesGame -or $one.ChangesServer) { $one.State = 'new' }
        else { $one.State = 'on' }
        if (-not $one.Title) { $one.Title = $one.File }
        if ($record) {
            $want = @{ title = $one.Title; file_sha256 = $one.Sha; state = $one.State; why = $one.Why; sessions_wanted = $one.Sessions }
            if (-not $hasCountForThisFile) { $want.sessions_counted = 0 }
            $differs = $false
            foreach ($name in @($want.Keys)) { if ("$($status[$name])" -cne "$($want[$name])") { $differs = $true } }
            if ($differs) { try { Save-TestStatus $testsDir $one.Id $want } catch {} }
        }
        $found += $one
    }
    return $found
}
# Like the game's starter (its code, 42.22.2): ProjectZomboid64.site.json wins, and of the "windows" entries
# the highest version not above this Windows is added. Agent options are left out: a try-out loads no mods.
function Get-GameJavaOptions($gameDir) {
    $settingsFile = Join-Path $gameDir 'ProjectZomboid64.site.json'
    if (-not (Test-Path -LiteralPath $settingsFile)) { $settingsFile = Join-Path $gameDir 'ProjectZomboid64.json' }
    $settings = [IO.File]::ReadAllText($settingsFile) | ConvertFrom-Json
    $own = @()
    foreach ($ownOption in @($settings.vmArgs)) { if ("$ownOption") { $own += "$ownOption" } }
    $forWindows = $settings.PSObject.Properties['windows']
    if ($forWindows -and $forWindows.Value) {
        $os = [Environment]::OSVersion.Version
        $osNow = New-Object Version($os.Major, $os.Minor, [math]::Max(0, $os.Build))
        $best = $null; $bestOptions = @()
        foreach ($entry in $forWindows.Value.PSObject.Properties) {
            $entryVersion = $null
            if (-not [Version]::TryParse("$($entry.Name)", [ref]$entryVersion)) { continue }
            $entryVersion = New-Object Version($entryVersion.Major, $entryVersion.Minor, [math]::Max(0, $entryVersion.Build))
            if ($entryVersion -gt $osNow -or ($best -and $entryVersion -le $best)) { continue }
            $best = $entryVersion; $bestOptions = @()
            if ($entry.Value -and $entry.Value.PSObject.Properties['vmArgs']) { foreach ($ownOption in @($entry.Value.vmArgs)) { if ("$ownOption") { $bestOptions += "$ownOption" } } }
        }
        $own += $bestOptions
    }
    return @($own | Where-Object { $_ -notmatch '^-(javaagent|agentlib|agentpath)' })
}
# The try-out runs without this PC's _JAVA_OPTIONS. The game's starter clears that variable (its code, 42.22.2);
# whether the game's Java reads it all the same is open: the stand-in's Java in tools\check.ps1 did.
function Test-JavaStart($javaExe, $inFolder, $javaOptions, $serverOptions) {
    $startInfo = New-Object Diagnostics.ProcessStartInfo
    $startInfo.FileName = $javaExe
    $tryLine = ''
    foreach ($javaOption in @($javaOptions)) { if ("$javaOption") { $tryLine += '"' + $javaOption + '" ' } }
    $startInfo.Arguments = $tryLine + '-version'
    $startInfo.WorkingDirectory = $inFolder
    $startInfo.UseShellExecute = $false
    $startInfo.CreateNoWindow = $true
    $startInfo.RedirectStandardOutput = $true
    $startInfo.RedirectStandardError = $true
    foreach ($notForJava in 'PSExecutionPolicyPreference', '_JAVA_OPTIONS', 'JDK_JAVA_OPTIONS') {
        if ($startInfo.EnvironmentVariables.ContainsKey($notForJava)) { $startInfo.EnvironmentVariables.Remove($notForJava) }
    }
    if ("$serverOptions") { $startInfo.EnvironmentVariables['JDK_JAVA_OPTIONS'] = "$serverOptions" }
    $tryProc = [Diagnostics.Process]::Start($startInfo)
    try {
        $outTask = $tryProc.StandardOutput.ReadToEndAsync(); $errTask = $tryProc.StandardError.ReadToEndAsync()
        if (-not $tryProc.WaitForExit($HOST_AGENT_TRY_SEC * 1000)) {
            try { $tryProc.Kill() } catch {}
            return "the game's Java did not answer within $HOST_AGENT_TRY_SEC seconds"
        }
        $said = ''
        try { if ($errTask.Wait(3000) -and $outTask.Wait(3000)) { $said = ("" + $errTask.Result + ' ' + $outTask.Result) } } catch {}
        if ($tryProc.ExitCode -ne 0) { return "the game's Java would not start with it (code $($tryProc.ExitCode)): " + (Get-PlainText $said 300) }
        if ($said -notmatch 'version "\d') { return "the game's Java ended before it got going with it: " + (Get-PlainText $said 300) }
        return ''
    } finally { try { $tryProc.Dispose() } catch {} }
}
# java.exe cuts JDK_JAVA_OPTIONS at spaces and takes what stands between two double quotes as one piece.
function Get-ServerOptionsText($javaOptions) {
    $quoted = @()
    foreach ($javaOption in @($javaOptions)) { if ("$javaOption") { $quoted += ('"' + $javaOption + '"') } }
    return ($quoted -join ' ')
}
# One test in $set: it is to blame. Several: each is tried alone; if each works alone, all are left out.
# A Java that gave no answer is not asked again (each try waits $HOST_AGENT_TRY_SEC seconds).
function Remove-TestsJavaTrouble($javaExe, $gameDir, $fixed, $set, $forServer, $trouble) {
    if ($set.Count -eq 1 -or $trouble -like '*did not answer within*') { foreach ($one in $set) { $one.Left = $trouble }; return }
    $failed = 0
    foreach ($one in $set) {
        $alone = $(if ($forServer) { Test-JavaStart $javaExe $gameDir $null (Get-ServerOptionsText $one.ServerOptions) } else { Test-JavaStart $javaExe $gameDir (@($fixed) + @($one.GameOptions)) $null })
        if ($alone) { $one.Left = $alone; $failed++ }
        if ($alone -like '*did not answer within*') { foreach ($other in $set) { if (-not $other.Left) { $other.Left = $alone } }; return }
    }
    if ($failed -eq 0) { foreach ($one in $set) { $one.Left = "its options for Java work alone, but not together with those of the other tests: $trouble" } }
}
# After a try-out without an answer, only tests stay whose exact set of options Java has started with.
function Stop-TestsJavaTries($withJava, $gameGood, $serverGood) {
    if (@($withJava | Where-Object { $_.Left -like '*did not answer within*' }).Count -eq 0) { return $false }
    do {
        $more = $false
        $gameNames = (@($withJava | Where-Object { -not $_.Left -and $_.GameOptions.Count -gt 0 } | ForEach-Object { $_.Id }) -join '|')
        $serverNames = (@($withJava | Where-Object { -not $_.Left -and $_.ServerOptions.Count -gt 0 } | ForEach-Object { $_.Id }) -join '|')
        foreach ($one in $withJava) {
            if ($one.Left) { continue }
            if (($one.GameOptions.Count -gt 0 -and $gameNames -cne $gameGood) -or ($one.ServerOptions.Count -gt 0 -and $serverNames -cne $serverGood)) {
                $one.Left = "the game's Java gave no answer when another test's options were tried out, so this test's options were not tried any more"
                $more = $true
            }
        }
    } while ($more)
    return $true
}
# Server options are tried without the ones the game gives its server (fixed in the game's code, not visible).
function Resolve-TestsJava($gameDir, $readerOption, $tests) {
    $withJava = @($tests | Where-Object { -not $_.Left -and ($_.GameOptions.Count + $_.ServerOptions.Count) -gt 0 })
    if ($withJava.Count -eq 0) { return }
    $javaExe = Join-Path $gameDir 'jre64\bin\java.exe'
    if (-not (Test-Path -LiteralPath $javaExe)) {
        foreach ($one in $withJava) { $one.Left = "the game's own Java was not found, so its options for Java could not be tried out ($javaExe)" }
        return
    }
    $fixed = @(); $fixedTrouble = ''; $fixedTried = $false
    if (@($withJava | Where-Object { $_.GameOptions.Count -gt 0 }).Count -gt 0) {
        try { $fixed = @(Get-GameJavaOptions $gameDir) } catch { $fixed = @(); $fixedTrouble = "the game's settings file could not be read: $($_.Exception.Message)" }
        if ($readerOption) { $fixed += $readerOption }
    }
    $gameGood = $null; $serverGood = $null
    foreach ($round in 1..20) {
        if ($fixedTrouble) {
            # The game's own options can't be tried here: recording-only options go without them, the rest is left out.
            foreach ($one in $withJava) {
                if (-not $one.Left -and $one.ChangesGame) { $one.Left = "the game's own options for Java could not be tried out on this PC, and this test changes how the game's Java runs: " + (Get-PlainText $fixedTrouble 200) }
            }
            $fixed = @(); if ($readerOption) { $fixed += $readerOption }
            $fixedTrouble = ''; $fixedTried = $true
        }
        $gameSet = @($withJava | Where-Object { -not $_.Left -and $_.GameOptions.Count -gt 0 })
        $gameNames = (@($gameSet | ForEach-Object { $_.Id }) -join '|')
        if ($gameSet.Count -gt 0 -and $gameNames -cne $gameGood) {
            $tryOptions = @($fixed)
            foreach ($one in $gameSet) { $tryOptions += @($one.GameOptions) }
            $trouble = Test-JavaStart $javaExe $gameDir $tryOptions $null
            if (-not $trouble) { $gameGood = $gameNames; continue }
            if (-not $fixedTried -and $trouble -notlike '*did not answer within*') {
                # Is it the tests, or would the game's own options fail here without them too?
                $fixedTried = $true
                $fixedTrouble = Test-JavaStart $javaExe $gameDir $fixed $null
                if ($fixedTrouble -like '*did not answer within*') { $trouble = $fixedTrouble; $fixedTrouble = '' }
                elseif ($fixedTrouble) { continue }
            }
            Remove-TestsJavaTrouble $javaExe $gameDir $fixed $gameSet $false $trouble
            if (Stop-TestsJavaTries $withJava $gameGood $serverGood) { return }
            continue
        }
        $serverSet = @($withJava | Where-Object { -not $_.Left -and $_.ServerOptions.Count -gt 0 })
        $serverNames = (@($serverSet | ForEach-Object { $_.Id }) -join '|')
        if ($serverSet.Count -gt 0 -and $serverNames -cne $serverGood) {
            $tryOptions = @()
            foreach ($one in $serverSet) { $tryOptions += @($one.ServerOptions) }
            $trouble = Test-JavaStart $javaExe $gameDir $null (Get-ServerOptionsText $tryOptions)
            if (-not $trouble) { $serverGood = $serverNames; continue }
            Remove-TestsJavaTrouble $javaExe $gameDir $fixed $serverSet $true $trouble
            if (Stop-TestsJavaTries $withJava $gameGood $serverGood) { return }
            continue
        }
        return
    }
    foreach ($one in $withJava) { if (-not $one.Left) { $one.Left = 'its options for Java could not be tried out to the end' } }
}
function New-TestsStart($gameDir, $readerOption) {
    $testsDir = Get-TestsDir
    if (-not $testsDir) { return $null }
    $sessionName = (Get-Date).ToString('yyyyMMdd-HHmmss')
    $onNow = @(Get-Tests $gameDir $sessionName $true | Where-Object { $_.State -eq 'on' })
    if ($onNow.Count -eq 0) { return $null }
    $logsDir = Join-Path (Join-Path $testsDir 'logs') $sessionName
    New-Item -ItemType Directory -Path $logsDir -Force | Out-Null
    foreach ($one in $onNow) {
        $one.Left = ''
        foreach ($folder in $one.Folders) {
            try { if (-not (Test-Path -LiteralPath $folder)) { New-Item -ItemType Directory -Path $folder -Force | Out-Null } }
            catch { $one.Left = "a folder it asks for could not be made ($folder): $($_.Exception.Message)" }
        }
    }
    Resolve-TestsJava $gameDir $readerOption $onNow
    $start = @{ Session = $sessionName; TestsDir = $testsDir; LogsDir = $logsDir; GameDir = "$gameDir"; Running = @(); LeftOut = @(); GameOptions = @(); ServerOptions = @() }
    foreach ($one in $onNow) {
        if ($one.Left) { $start.LeftOut += $one; continue }
        $start.Running += $one
        $start.GameOptions += @($one.GameOptions)
        $start.ServerOptions += @($one.ServerOptions)
    }
    return $start
}
function New-DeskOnlyStart($gameDir, $deskDir) {
    $sessionName = (Get-Date).ToString('yyyyMMdd-HHmmss')
    return @{ Session = $sessionName; TestsDir = ''; LogsDir = [IO.Path]::Combine($deskDir, 'games', $sessionName); GameDir = "$gameDir"; Running = @(); LeftOut = @(); GameOptions = @(); ServerOptions = @() }
}
# Runs through cmd.exe /s /c: output into the step's log, no keyboard (a pause or a question returns at once).
# Safe between quotes: Read-TestFile refuses ", % and a trailing backslash in paths and arguments.
function Get-TestStepLine($step, $stepLog) {
    $kind = [IO.Path]::GetExtension($step.Run).ToLowerInvariant()
    if ($kind -eq '.ps1') { $line = '"' + $psExe + '" -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' + $step.Run + '"' }
    elseif ($kind -eq '.exe') { $line = '"' + $step.Run + '"' }
    else { $line = 'call "' + $step.Run + '"' }
    foreach ($word in @($step.Words)) { $line += ' "' + $word + '"' }
    return ($line + ' > "' + $stepLog + '" 2>&1 < nul')
}
# The helper is this same file with -TestRunner in its own process, so closing the window doesn't end it.
function Start-TestsRunner($start, $gameRun, $button) {
    $startedText = $gameRun.StartTime.ToString('s')
    foreach ($one in @($start.LeftOut)) {
        try {
            Save-TestStatus $start.TestsDir $one.Id @{ last_session = [ordered]@{ session = $start.Session; started = $startedText; button = "$button"; left_out = "$($one.Left)"; counted = $false; why_not_counted = 'it was left out of this start' } }
        } catch {}
    }
    if (@($start.Running).Count -eq 0 -and -not $start.DeskDir) { return 0 }
    $planTests = New-Object System.Collections.ArrayList
    foreach ($one in @($start.Running)) {
        $planSteps = New-Object System.Collections.ArrayList
        foreach ($step in @($one.Steps)) {
            $stepLog = Join-Path $start.LogsDir ("{0}-step{1}.log" -f $one.Id, $step.Number)
            [void]$planSteps.Add([ordered]@{ step = $step.Number; when = $step.When; after_seconds = $step.AfterSec; limit_seconds = $step.LimitSec; has_limit = [bool]$step.HasLimit; runs_until_exit = [bool]$step.UntilExit
                                             folder = (Split-Path -Parent $step.Run); log = $stepLog; line = (Get-TestStepLine $step $stepLog).Replace('{pid}', "$($gameRun.Id)") })
        }
        [void]$planTests.Add([ordered]@{ id = $one.Id; title = $one.Title; sha256 = $one.Sha; sessions_wanted = $one.Sessions; carried_game_options = ($one.GameOptions.Count -gt 0)
                                         game_java_options = @($one.GameOptions); server_java_options = @($one.ServerOptions); steps = @($planSteps.ToArray()) })
    }
    $plan = [ordered]@{ format = 1; session = $start.Session; button = "$button"; game_pid = [int]$gameRun.Id; game_started = $startedText; game_started_utc = $gameRun.StartTime.ToUniversalTime().ToString('s'); game_dir = $start.GameDir
                        zomboid_dir = (Join-Path $env:USERPROFILE 'Zomboid'); tests_dir = $start.TestsDir; logs_dir = $start.LogsDir; desk_dir = "$($start.DeskDir)"; tests = @($planTests.ToArray()) }
    $planDir = Join-Path $base $TESTS_PLAN_FOLDER
    if (-not (Test-Path -LiteralPath $planDir)) { New-Item -ItemType Directory -Path $planDir -Force | Out-Null }
    Get-ChildItem -LiteralPath $planDir -Filter '*.json' -File -ErrorAction SilentlyContinue | Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-30) } | Remove-Item -Force -ErrorAction SilentlyContinue
    $planFile = Join-Path $planDir ($start.Session + '.json')
    Write-JsonFile $planFile $plan
    $runInfo = New-Object Diagnostics.ProcessStartInfo
    $runInfo.FileName = $psExe
    $runInfo.Arguments = '-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + $PSCommandPath + '" -TestRunner "' + $planFile + '"'
    $runInfo.WorkingDirectory = $base
    $runInfo.UseShellExecute = $false
    $runInfo.CreateNoWindow = $true
    $runner = [Diagnostics.Process]::Start($runInfo)
    $runnerId = $runner.Id
    try { $runner.Dispose() } catch {}
    return $runnerId
}

# ---- the helper that runs a session's steps (-TestRunner)
function Write-RunnerLog($line) {
    try { [IO.File]::AppendAllText($script:RunnerLogFile, ((Get-Date).ToString('s') + '  ' + $line + "`r`n"), $utf8NoBom) } catch {}
}
# console.txt: every line carries its frame number ("LOG  : General      f:0> ..."). It stays 0 through start,
# menu and loading, and counts once the world runs (42.22.2). The game restarts the file mid-session.
function Read-ConsoleTail($tail) {
    if (-not (Test-Path -LiteralPath $tail.Path)) { return $false }
    $stream = $null
    try {
        $stream = New-Object IO.FileStream($tail.Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, ([IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete))
        $length = $stream.Length
        # A file left by the game before is ignored until it changes; then only what is new in it counts.
        if (-not $tail.Looked) {
            $tail.Looked = $true
            $old = $false
            try { $old = ([IO.File]::GetLastWriteTimeUtc($tail.Path) -lt $tail.GameStart) } catch {}
            if (-not $old) { $tail.Offset = 0 }
            else {
                $head = New-Object byte[] ([int][math]::Min(256, $length))
                if ($head.Length -gt 0) { [void]$stream.Read($head, 0, $head.Length) }
                $tail.OldLength = $length; $tail.OldHead = [Convert]::ToBase64String($head)
                return $false
            }
        }
        if ($tail.Offset -lt 0) {
            if ($length -lt $tail.OldLength) { $tail.Offset = 0 }
            else {
                $head = New-Object byte[] ([int][math]::Min(256, $tail.OldLength))
                [void]$stream.Seek(0, 'Begin')
                if ($head.Length -gt 0) { [void]$stream.Read($head, 0, $head.Length) }
                if ([Convert]::ToBase64String($head) -ne $tail.OldHead) { $tail.Offset = 0 }
                elseif ($length -eq $tail.OldLength) { return $false }
                else { $tail.Offset = $tail.OldLength }
            }
        }
        if ($length -lt $tail.Offset) { $tail.Offset = 0 }
        if ($length -eq $tail.Offset) { return $false }
        $want = [int][math]::Min($length - $tail.Offset, 4MB)
        $buffer = New-Object byte[] $want
        [void]$stream.Seek($tail.Offset, 'Begin')
        $got = $stream.Read($buffer, 0, $want)
        if ($got -le 0) { return $false }
        # Whole lines only: a line that is still being written is read at the next look.
        $end = [Array]::LastIndexOf($buffer, [byte]10, $got - 1)
        if ($end -lt 0) { if ($got -ge 4MB) { $tail.Offset += $got }; return $false }
        $tail.Offset += ($end + 1)
        foreach ($frameLine in [regex]::Matches([Text.Encoding]::UTF8.GetString($buffer, 0, $end + 1), '(?m)^[A-Z]+ *: *\S+ +f:(\d+)')) {
            if ($frameLine.Groups[1].Value.TrimStart('0')) { return $true }
        }
        return $false
    } catch { return $false } finally { if ($stream) { $stream.Dispose() } }
}
function Start-TestStep($step, $plan) {
    try {
        $stepInfo = New-Object Diagnostics.ProcessStartInfo
        $stepInfo.FileName = Join-Path $env:SystemRoot 'System32\cmd.exe'
        $stepInfo.Arguments = '/d /v:off /s /c "' + $step.Line + '"'
        $stepInfo.WorkingDirectory = $step.Folder
        $stepInfo.UseShellExecute = $false
        $stepInfo.CreateNoWindow = $true
        $told = @{ RVF_GAME_PID = "$($plan.game_pid)"; RVF_GAME_DIR = "$($plan.game_dir)"; RVF_ZOMBOID_DIR = "$($plan.zomboid_dir)"; RVF_TESTS_DIR = "$($plan.tests_dir)"; RVF_TEST_ID = "$($step.Test)"
                   RVF_SESSION = "$($plan.session)"; RVF_LOGS_DIR = "$($plan.logs_dir)" }
        foreach ($name in @($told.Keys)) { $stepInfo.EnvironmentVariables[$name] = $told[$name] }
        if ($stepInfo.EnvironmentVariables.ContainsKey('PSExecutionPolicyPreference')) { $stepInfo.EnvironmentVariables.Remove('PSExecutionPolicyPreference') }
        $step.Proc = [Diagnostics.Process]::Start($stepInfo)
        $step.StartedAt = Get-Date
        $step.State = 'running'
        Write-RunnerLog "$($step.Test) step $($step.Number) ($($step.When)): started"
    } catch {
        $step.State = 'over'; $step.Result = 'could not start'; $step.Good = $false
        Write-RunnerLog "$($step.Test) step $($step.Number) ($($step.When)): could not be started: $($_.Exception.Message)"
    }
}
# taskkill /T ends the step together with everything it started.
function Stop-TestStep($step) {
    try {
        $killInfo = New-Object Diagnostics.ProcessStartInfo
        $killInfo.FileName = Join-Path $env:SystemRoot 'System32\taskkill.exe'
        $killInfo.Arguments = "/PID $($step.Proc.Id) /T /F"
        $killInfo.UseShellExecute = $false
        $killInfo.CreateNoWindow = $true
        $killer = [Diagnostics.Process]::Start($killInfo)
        [void]$killer.WaitForExit(15000)
        try { $killer.Dispose() } catch {}
    } catch {}
    try { if (-not $step.Proc.HasExited) { $step.Proc.Kill() } } catch {}
    try { [void]$step.Proc.WaitForExit(5000) } catch {}
}
function Watch-TestStep($step) {
    $ran = Get-WholeSecondsBetween $step.StartedAt (Get-Date)
    if ($step.Proc.HasExited) {
        $step.ExitCode = $step.Proc.ExitCode; $step.Seconds = $ran; $step.State = 'over'
        $step.Good = ($step.ExitCode -eq 0); $step.Result = $(if ($step.Good) { 'ok' } else { 'failed' })
        Write-RunnerLog "$($step.Test) step $($step.Number): ended after $ran s with code $($step.ExitCode)"
    } elseif ((-not $step.UntilExit -or $step.HasLimit) -and $ran -ge $step.LimitSec) {
        Stop-TestStep $step
        $step.Seconds = $ran; $step.State = 'over'; $step.Good = [bool]$step.UntilExit; $step.Result = 'ended at its time limit'
        Write-RunnerLog "$($step.Test) step $($step.Number): still running after $ran s, which is its time limit, so it was ended"
    }
}
function Get-WholeSecondsBetween($from, $to) {
    try {
        $seconds = ($to.ToUniversalTime() - $from.ToUniversalTime()).TotalSeconds
        if ($seconds -le 0) { return 0 }
        if ($seconds -ge [int]::MaxValue) { return [int]::MaxValue }
        return [int][math]::Round($seconds)
    } catch { return 0 }
}
# For a game that already has its exit code .NET refuses the handle, and PowerShell reads that as $null, not as an error (docs\MAINTAINING.md).
function Hold-ProcessHandle($process) { [void]$process.Handle }
function Get-ProcessStartedAt($processId, $startedAtUtc) {
    try {
        $process = [Diagnostics.Process]::GetProcessById([int]$processId)
        Hold-ProcessHandle $process
        $startsApartSeconds = [math]::Abs(($process.StartTime.ToUniversalTime() - $startedAtUtc).TotalSeconds)
        if ($startsApartSeconds -gt $TESTS_SAME_PROCESS_START_SLACK_SEC) { return $null }
        return $process
    } catch { return $null }
}
# HasExited turns true when the exit code is set; only WaitForExit waits for the real end (docs\MAINTAINING.md).
function Wait-GameFullyExited($game) {
    $waited = [Diagnostics.Stopwatch]::StartNew()
    $waitError = $null
    try { $hasFullyExited = [bool]$game.WaitForExit($TESTS_WAIT_FOR_GAME_FULLY_EXITED_SEC * 1000) } catch { $hasFullyExited = $false; $waitError = $_.Exception }
    $waitedSeconds = [int][math]::Round($waited.Elapsed.TotalSeconds)
    if ($hasFullyExited) { Write-RunnerLog "the game closed down completely $waitedSeconds s after it was seen to end" }
    elseif ($waitError) { Write-RunnerLog "whether the game has closed down completely could not be seen ($(Get-PlainText "$($waitError.Message)" 200)): the steps for its end run now" }
    else { Write-RunnerLog "the game has not closed down completely $waitedSeconds s after it was seen to end: the steps for its end run now" }
}
function Get-StepNotes($steps, $testId) {
    $notes = New-Object System.Collections.ArrayList
    foreach ($step in @($steps | Where-Object { $_.Test -eq $testId })) {
        $result = $(if ($step.State -eq 'running') { 'was running' } else { $step.Result })
        [void]$notes.Add([ordered]@{ step = $step.Number; when = $step.When; result = $result; exit_code = $step.ExitCode; seconds = $step.Seconds; log = $step.Log })
    }
    return $notes.ToArray()
}
function Save-NotesOfStoppedHelper($plan, $steps, $testsWithNote, $trouble) {
    foreach ($planTest in @($plan.tests)) {
        if (-not $planTest -or $testsWithNote.ContainsKey("$($planTest.id)")) { continue }
        try {
            Save-TestStatus "$($plan.tests_dir)" "$($planTest.id)" @{ last_session = [ordered]@{ session = "$($plan.session)"; started = (Get-TimeText $plan.game_started); button = "$($plan.button)"; game_pid = $plan.game_pid
                steps = @(Get-StepNotes $steps "$($planTest.id)"); counted = $false; why_not_counted = "the helper that runs the steps stopped with an error: $trouble" } }
        } catch {}
    }
}
# -TestRunner helper: runs at below-normal priority, and so does everything it starts.
function Invoke-TestRunner($planFile) {
    $plan = [IO.File]::ReadAllText($planFile) | ConvertFrom-Json
    $testsDir = "$($plan.tests_dir)"; $logsDir = "$($plan.logs_dir)"
    if (-not (Test-Path -LiteralPath $logsDir)) { New-Item -ItemType Directory -Path $logsDir -Force | Out-Null }
    $script:RunnerLogFile = Join-Path $logsDir 'runner.log'
    try { [Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal' } catch {}
    $gameStart = Get-Date
    try { $gameStart = [DateTime]::ParseExact((Get-TimeText $plan.game_started), 's', [Globalization.CultureInfo]::InvariantCulture) } catch {}
    $gameStartUtc = $gameStart.ToUniversalTime()
    try { $gameStartUtc = [DateTime]::SpecifyKind([DateTime]::ParseExact((Get-TimeText $plan.game_started_utc), 's', [Globalization.CultureInfo]::InvariantCulture), 'Utc') } catch {}
    $steps = New-Object System.Collections.ArrayList
    $testsWithNote = @{}
    try {
        foreach ($planTest in @($plan.tests)) {
            if (-not $planTest) { continue }
            foreach ($planStep in @($planTest.steps)) {
                if (-not $planStep) { continue }
                [void]$steps.Add(@{ Test = "$($planTest.id)"; Number = [int]$planStep.step; When = "$($planStep.when)"; AfterSec = [double]$planStep.after_seconds; LimitSec = [double]$planStep.limit_seconds
                                    HasLimit = [bool]$planStep.has_limit; UntilExit = [bool]$planStep.runs_until_exit; Folder = "$($planStep.folder)"; Log = "$($planStep.log)"; Line = "$($planStep.line)"
                                    State = 'waiting'; Proc = $null; StartedAt = $null; Result = 'not reached'; Good = $false; ExitCode = $null; Seconds = 0; PlanOrder = $steps.Count })
            }
        }
        Write-RunnerLog "session $($plan.session): the game (process $($plan.game_pid)) was started with $($plan.button) at $(Get-TimeText $plan.game_started); tests: $((@($plan.tests | ForEach-Object { $_.id }) -join ', ')); $($steps.Count) step(s)"
        $game = Get-ProcessStartedAt $plan.game_pid $gameStartUtc
        if (-not $game) { Write-RunnerLog 'the game had ended already when this helper looked for it' }
        $tail = @{ Path = (Join-Path "$($plan.zomboid_dir)" 'console.txt'); GameStart = $gameStartUtc; Looked = $false; Offset = -1; OldLength = 0; OldHead = '' }
        $keeper = $null
        if ("$($plan.desk_dir)" -and $deskLoaded) {
            try { $keeper = New-DeskKeeper "$($plan.desk_dir)" "$($plan.session)" "$($plan.zomboid_dir)" $gameStartUtc }
            catch { Write-RunnerLog "host desk: the game's logs can't be kept this time: $($_.Exception.Message)" }
        }
        $worldAt = $null; $gameEnd = $null; $tooLong = $false
        $helperRuns = [Diagnostics.Stopwatch]::StartNew()
        while ($true) {
            $now = Get-Date
            $gone = $true
            if ($game) { try { $gone = $game.HasExited } catch { $gone = $true } }
            if ($gone) { $gameEnd = $now; break }
            if ($helperRuns.Elapsed.TotalHours -ge $TESTS_RUNNER_HOURS) { $tooLong = $true; $gameEnd = $now; break }
            if (-not $worldAt -and (Read-ConsoleTail $tail)) {
                $worldAt = $now
                Write-RunnerLog "the player is in the world ($(Get-WholeSecondsBetween $gameStartUtc $now) s after the game started)"
            }
            if ($keeper) { Step-DeskKeeper $keeper }
            foreach ($step in $steps) {
                if ($step.State -eq 'waiting') {
                    if ($step.When -eq 'start' -and ($now.ToUniversalTime() - $gameStartUtc).TotalSeconds -ge $step.AfterSec) { Start-TestStep $step $plan }
                    elseif ($step.When -eq 'in-world' -and $worldAt -and ($now.ToUniversalTime() - $worldAt.ToUniversalTime()).TotalSeconds -ge $step.AfterSec) { Start-TestStep $step $plan }
                } elseif ($step.State -eq 'running') { Watch-TestStep $step }
            }
            Start-Sleep -Milliseconds 1000
        }
        $sinceGameEnd = [Diagnostics.Stopwatch]::StartNew()
        $gameSeconds = Get-WholeSecondsBetween $gameStartUtc $gameEnd
        $early = (-not $tooLong -and $gameSeconds -lt $TESTS_EARLY_EXIT_SEC)
        Write-RunnerLog $(if ($tooLong) { "the game is still open after $TESTS_RUNNER_HOURS hours: this helper ends its steps and stops" } else { "the game has ended, $gameSeconds s after it started" })
        # A game that closed this soon may have been kept from starting by a Java option: those tests go off first.
        $stoppedIds = @()
        if ($early) {
            foreach ($planTest in @($plan.tests)) {
                if (-not $planTest -or -not [bool]$planTest.carried_game_options) { continue }
                $stoppedIds += "$($planTest.id)"
                try {
                    Save-TestStatus $testsDir "$($planTest.id)" @{ state = 'stopped'; stopped_sha256 = "$($planTest.sha256)"; stopped_at = (Get-Date).ToString('s')
                        why = "the game closed $gameSeconds seconds after a start that carried this test's options for Java, so the test was switched off. It runs again when its file changes, or when it is switched on again in the app (Choose tests)." }
                } catch {}
                Write-RunnerLog "$($planTest.id): switched off, because the game closed $gameSeconds s after a start that carried its options for Java"
            }
        }
        foreach ($step in $steps) {
            if ($step.State -eq 'running') {
                Watch-TestStep $step
                if ($step.State -eq 'running') {
                    Stop-TestStep $step
                    $step.Seconds = Get-WholeSecondsBetween $step.StartedAt (Get-Date); $step.State = 'over'
                    $step.Result = 'ended with the game'; $step.Good = [bool]$step.UntilExit
                    Write-RunnerLog "$($step.Test) step $($step.Number): was running when the game ended, and was ended with it after $($step.Seconds) s"
                }
            }
        }
        if ($keeper) {
            try {
                Close-DeskKeeper $keeper "$($plan.game_dir)" $tooLong
                Write-RunnerLog ('host desk: the last of the game''s logs is kept' + $(if ($keeper.ServerWaited -lt 0) { "; your server was still running $DESK_SERVER_WAIT_SEC s after the game" } elseif ($keeper.ServerWaited -gt 0) { ", after your server stopped $($keeper.ServerWaited) s after the game" } else { '' }))
            } catch { Write-RunnerLog "host desk: the last of the game's logs could not be kept: $($_.Exception.Message)" }
        }
        if (-not $tooLong) {
            $exitSteps = @($steps | Where-Object { $_.State -eq 'waiting' -and $_.When -eq 'exit' } | Sort-Object { $_.AfterSec }, { $_.PlanOrder })
            if ($game -and $exitSteps.Count -gt 0) { Wait-GameFullyExited $game }
            foreach ($step in $exitSteps) {
                $secondsUntilDue = $step.AfterSec - $sinceGameEnd.Elapsed.TotalSeconds
                if ($secondsUntilDue -gt 0) { Start-Sleep -Milliseconds ([int]($secondsUntilDue * 1000)) }
                Start-TestStep $step $plan
                while ($step.State -eq 'running') { Start-Sleep -Milliseconds 500; Watch-TestStep $step }
            }
        }
        $countedFor = @(); $notFor = @()
        foreach ($planTest in @($plan.tests)) {
            if (-not $planTest) { continue }
            $id = "$($planTest.id)"
            try {
                $own = @($steps | Where-Object { $_.Test -eq $id })
                $bad = @($own | Where-Object { -not $_.Good })
                $whyNot = ''
                if ($tooLong) { $whyNot = "the game was still open after $TESTS_RUNNER_HOURS hours" }
                elseif ($early) { $whyNot = "the game closed $gameSeconds seconds after it started" }
                elseif (-not $worldAt) { $whyNot = 'the game never got as far as the world' }
                elseif ($bad.Count -gt 0) { $whyNot = "step $($bad[0].Number): $($bad[0].Result)" }
                $counts = (-not $whyNot)
                $session = [ordered]@{ session = "$($plan.session)"; started = (Get-TimeText $plan.game_started); ended = $gameEnd.ToString('s'); button = "$($plan.button)"; game_pid = [int]$plan.game_pid; game_seconds = $gameSeconds
                                       reached_world = [bool]$worldAt; world_seconds = $(if ($worldAt) { Get-WholeSecondsBetween $worldAt $gameEnd } else { 0 })
                                       game_java_options = $(if (@($planTest.game_java_options | Where-Object { $_ }).Count -gt 0) { 'used' } else { 'none' })
                                       server_java_options = $(if (@($planTest.server_java_options | Where-Object { $_ }).Count -gt 0) { 'used' } else { 'none' })
                                       steps = @(Get-StepNotes $steps $id); counted = $counts; why_not_counted = $whyNot }
                $status = Read-TestStatus $testsDir $id
                $total = $(if ("$($status['file_sha256'])" -eq "$($planTest.sha256)") { [int]$status['sessions_counted'] } else { 0 })
                if ($counts) { $total++ }
                $changes = @{ title = "$($planTest.title)"; file_sha256 = "$($planTest.sha256)"; sessions_counted = $total; sessions_wanted = [int]$planTest.sessions_wanted; last_session = $session }
                if ($stoppedIds -notcontains $id -and [int]$planTest.sessions_wanted -gt 0 -and $total -ge [int]$planTest.sessions_wanted) { $changes.state = 'done'; $changes.why = '' }
                Save-TestStatus $testsDir $id $changes
                $testsWithNote[$id] = $true
                if ($counts) { $countedFor += $id } else { $notFor += "$id ($whyNot)" }
            } catch { Write-RunnerLog "${id}: its note could not be written: $($_.Exception.Message)" }
        }
        $summary = "session $($plan.session) is over: the game ran $gameSeconds s, " + $(if ($worldAt) { "the world was reached after $(Get-WholeSecondsBetween $gameStartUtc $worldAt) s" } else { 'the world was not reached' }) +
            '; it counts for: ' + $(if ($countedFor.Count) { $countedFor -join ', ' } else { 'none' }) + '; not for: ' + $(if ($notFor.Count) { $notFor -join ', ' } else { 'none' })
        Write-RunnerLog $summary
        Write-AppLog "tests: $summary"
        if ($keeper) {
            try {
                $deskGame = @{ Session = "$($plan.session)"; Button = "$($plan.button)"; Started = $gameStart; Ended = $gameEnd; GameSeconds = $gameSeconds; ReachedWorld = [bool]$worldAt; StillOpen = $tooLong
                               WorldAfterSeconds = $(if ($worldAt) { Get-WholeSecondsBetween $gameStartUtc $worldAt } else { 0 }); WorldSeconds = $(if ($worldAt) { Get-WholeSecondsBetween $worldAt $gameEnd } else { 0 })
                               GameDir = "$($plan.game_dir)"; CountedFor = $countedFor; NotCountedFor = $notFor }
                $deskReport = Save-DeskReport $keeper $deskGame
                Write-RunnerLog "host desk: the game report is written (the game's ending: $($deskReport.ending)): $(Join-Path $keeper.GameFolder 'report.json')"
            } catch { Write-RunnerLog "host desk: the game report could not be written: $($_.Exception.Message) (line $($_.InvocationInfo.ScriptLineNumber))" }
        }
    } catch {
        $trouble = (Get-PlainText "$($_.Exception.Message)" 300) + " (line $($_.InvocationInfo.ScriptLineNumber))"
        Write-RunnerLog "this helper stopped with an error, so the session is not counted: $trouble"
        Save-NotesOfStoppedHelper $plan $steps $testsWithNote $trouble
        throw
    } finally {
        # Whatever went wrong above: nothing this helper started is left running.
        foreach ($step in $steps) { if ($step.State -eq 'running' -and $step.Proc) { Stop-TestStep $step } }
    }
}

# PowerShell's own PSExecutionPolicyPreference is taken out: whatever the program starts would inherit it.
# Answers process number and start time: together they name one process for good, a number alone is reused.
function Start-Program($exePath, $inFolder, $extraVars, $startLine) {
    $startInfo = New-Object Diagnostics.ProcessStartInfo
    $startInfo.FileName = $exePath
    if ($startLine) { $startInfo.Arguments = $startLine }
    $startInfo.WorkingDirectory = $inFolder
    $startInfo.UseShellExecute = $false
    if ($startInfo.EnvironmentVariables.ContainsKey('PSExecutionPolicyPreference')) { $startInfo.EnvironmentVariables.Remove('PSExecutionPolicyPreference') }
    if ($extraVars) { foreach ($extraName in @($extraVars.Keys)) { $startInfo.EnvironmentVariables[$extraName] = "$($extraVars[$extraName])" } }
    $started = [Diagnostics.Process]::Start($startInfo)
    $run = @{ Id = 0; StartTime = (Get-Date) }
    try { $run.Id = [int]$started.Id; $run.StartTime = $started.StartTime } catch {}
    try { $started.Dispose() } catch {}
    return $run
}
function Test-HostAgentFile($path) {
    try { return [bool]((Test-Path -LiteralPath $path) -and ((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ieq $HOST_AGENT_SHA256)) } catch { return $false }
}
# A Java handed an add-on it can't load doesn't start, and the game with it: so the option is tried out first.
function Test-HostAgentStart($javaExe, $inFolder, $readerOption) {
    $startInfo = New-Object Diagnostics.ProcessStartInfo
    $startInfo.FileName = $javaExe
    $startInfo.Arguments = '"' + $readerOption + '" -version'
    $startInfo.WorkingDirectory = $inFolder
    $startInfo.UseShellExecute = $false
    $startInfo.CreateNoWindow = $true
    $startInfo.RedirectStandardOutput = $true
    $startInfo.RedirectStandardError = $true
    foreach ($notForJava in 'PSExecutionPolicyPreference', '_JAVA_OPTIONS', 'JDK_JAVA_OPTIONS') {
        if ($startInfo.EnvironmentVariables.ContainsKey($notForJava)) { $startInfo.EnvironmentVariables.Remove($notForJava) }
    }
    $tryProc = [Diagnostics.Process]::Start($startInfo)
    try {
        # Both outputs are read while it runs: a program whose output nobody reads can stop on a full pipe.
        $outTask = $tryProc.StandardOutput.ReadToEndAsync(); $errTask = $tryProc.StandardError.ReadToEndAsync()
        if (-not $tryProc.WaitForExit($HOST_AGENT_TRY_SEC * 1000)) {
            try { $tryProc.Kill() } catch {}
            return "the game's Java did not answer within $HOST_AGENT_TRY_SEC seconds"
        }
        $said = ''
        try { if ($errTask.Wait(3000) -and $outTask.Wait(3000)) { $said = (("" + $errTask.Result + ' ' + $outTask.Result) -replace '\s+', ' ').Trim() } } catch {}
        if ($tryProc.ExitCode -ne 0) {
            if ($said.Length -gt 400) { $said = $said.Substring(0, 400) + '...' }
            return "the game's Java would not start with it (code $($tryProc.ExitCode)): $said"
        }
        return ''
    } finally { try { $tryProc.Dispose() } catch {} }
}
# The jar is used only when it is ours byte for byte, and from this app's own folder, not app\: a running
# game keeps the file open, and an update must still be able to replace app\.
function Get-HostAgentOption($gameDir) {
    try {
        $jarHome = Join-Path $base $HOST_AGENT_FILE
        if (-not (Test-HostAgentFile $jarHome)) {
            $jarNew = Join-Path $app ('gui\' + $HOST_AGENT_FILE)
            if (-not (Test-HostAgentFile $jarNew)) { throw "its file ($HOST_AGENT_FILE) is missing from this app's folder, or is not the one this version of the app expects" }
            Copy-Item -LiteralPath $jarNew -Destination $jarHome -Force
            if (-not (Test-HostAgentFile $jarHome)) { throw "its file ($HOST_AGENT_FILE) could not be copied into this app's folder" }
        }
        $javaExe = Join-Path $gameDir 'jre64\bin\java.exe'
        if (-not (Test-Path -LiteralPath $javaExe)) { throw "the game's own Java was not found ($javaExe)" }
        $readerOption = '-javaagent:' + $jarHome
        # The same ANSI rule as for a test's options: a folder name that doesn't survive gives Java a missing file.
        $pcLetters = [Text.Encoding]::Default
        if ($readerOption.Contains('"') -or $pcLetters.GetString($pcLetters.GetBytes($readerOption)) -cne $readerOption) { throw "the name of this app's folder has letters that the game's starter can't pass on to Java ($jarHome)" }
        $startTrouble = Test-HostAgentStart $javaExe $gameDir $readerOption
        if ($startTrouble) { throw $startTrouble }
        return @{ Option = $readerOption; Why = '' }
    } catch { return @{ Option = ''; Why = "$($_.Exception.Message)" } }
}
# ProjectZomboid64.exe gives what stands before a lone "--" on its start line to Java, after the options from
# ProjectZomboid64.json (the starter's code, 42.22.2; the game's wiki says the same under "Startup parameters").
function Start-GameForHosting($gameDir, $button, $deskDir, $skipped) {
    $result = @{ ReaderWhy = ''; TestsStart = $null; Problem = ''; Details = @() }
    $reader = Get-HostAgentOption $gameDir
    $readerOption = $reader.Option
    $result.ReaderWhy = $reader.Why
    $testsStart = $null
    try { $testsStart = New-TestsStart $gameDir $readerOption }
    catch {
        $testsStart = $null
        Write-AppLog ("tests: left out of this start, because they could not be made ready: " + $_.Exception.Message)
        $result.Details += "${button}: the tests were left out of this start: " + $_.Exception.Message
    }
    if ($deskDir) {
        if (-not $testsStart) { $testsStart = New-DeskOnlyStart $gameDir $deskDir }
        $testsStart.DeskDir = $deskDir
        if ($null -ne $skipped) { try { Save-DeskSkipped $deskDir $skipped } catch { Write-AppLog "desk: the mods skipped at this start could not be noted: $($_.Exception.Message)" } }
    }
    $javaWords = @()
    if ($readerOption) { $javaWords += ('"' + $readerOption + '"') }
    if ($testsStart) { foreach ($testOption in @($testsStart.GameOptions)) { $javaWords += ('"' + $testOption + '"') } }
    $startLine = $(if ($javaWords.Count -gt 0) { ($javaWords -join ' ') + ' --' } else { '' })
    $serverOptions = $HOST_JAVA_OPTIONS
    if ($testsStart -and @($testsStart.ServerOptions).Count -gt 0) { $serverOptions += ' ' + (Get-ServerOptionsText $testsStart.ServerOptions) }
    $gameRun = $null
    try { $gameRun = Start-Program (Join-Path $gameDir 'ProjectZomboid64.exe') $gameDir @{ 'JDK_JAVA_OPTIONS' = $serverOptions } $startLine }
    catch {
        $result.Problem = "$($_.Exception.Message)"
        $result.Details += "${button}: couldn't start the game: " + $result.Problem
        return $result
    }
    Write-AppLog "host: started the game for hosting from $gameDir"
    if ($readerOption) { Write-AppLog "host: the game got the reader for its server's error messages (its start line: $startLine)" }
    else {
        Write-AppLog "host: the game was started WITHOUT the reader for its server's error messages: $($reader.Why)"
        $result.Details += "${button}: the reader for the server's error messages was left out: " + $reader.Why
    }
    if ($testsStart) { $result.Details += @(Start-HostTests $testsStart $gameRun $button) }
    $result.TestsStart = $testsStart
    return $result
}
# Answers the lines for the details.
function Start-HostTests($testsStart, $gameRun, $button) {
    $testsStart.HelperTrouble = ''
    $helperId = 0
    try { $helperId = Start-TestsRunner $testsStart $gameRun $button }
    catch {
        $testsStart.HelperTrouble = "$($_.Exception.Message)"
        "${button}: the helper that runs the tests beside the game could not be started: " + $testsStart.HelperTrouble
    }
    $withGame = (@($testsStart.Running | ForEach-Object { $_.Id }) -join ', ')
    Write-AppLog ("tests: session $($testsStart.Session), started with the game: " + $(if ($withGame) { $withGame } else { 'none' }) + $(if ($testsStart.DeskDir) { ', and the host desk' } else { '' }) +
        $(if ($testsStart.HelperTrouble) { '; their helper could NOT be started: ' + $testsStart.HelperTrouble } elseif ($helperId) { "; their helper is process $helperId" } else { '' }))
    foreach ($one in @($testsStart.LeftOut)) {
        Write-AppLog "tests: $($one.Id) was left out of this start: $($one.Left)"
        "${button}: the test ""$($one.Title)"" was left out of this start: $($one.Left)"
    }
}
function New-DeskRequest($gameDir, $deskDir, $settings) {
    return @{ ZomboidDir = (Join-Path $env:USERPROFILE 'Zomboid'); GameDir = "$gameDir"; ServerFile = (Join-Path $env:USERPROFILE $HOST_SERVER_FILE); ReviewDir = $settings.ReviewDir; DeskDir = $deskDir
              HookRules = (Join-Path $app 'tools\hook-rules.json'); ModsDir = (Join-Path $app 'mods') }
}

# ---- one hosting job without a window (-HostTask): RVFriends.exe writes the request and reads the answer
function ConvertTo-TaskRows($rows) { return , @($rows | ForEach-Object { [ordered]@{ place = "$($_.Place)"; glyph = "$($_.Glyph)"; text = "$($_.Text)"; more = "$($_.Sub)" } }) }
function Get-TaskDeskDir { if ($deskLoaded) { return (Get-DeskDir $base) }; return '' }
function Get-TaskLook($request) {
    $answer = [ordered]@{ has_desk = $false; has_tests = [bool](Get-TestsDir); asks_first = [bool](Load-TestAnswers).ask; last_game = $null; tests = @() }
    $answer.tests = @(Get-Tests $request.game_dir '00000000-000000' ([bool]$request.game_dir) | ForEach-Object {
        [ordered]@{ id = $_.Id; sha256 = $_.Sha; title = $_.Title; what = $_.What; from = $_.From; state = $_.State; until = $_.UntilText
                    sessions_to_go = $(if ($_.Sessions -gt 0) { [int]$_.Sessions - [int]$_.Counted } else { 0 }); changes_the_game = [bool]($_.ChangesGame -or $_.ChangesServer) } })
    $deskDir = Get-TaskDeskDir
    if (-not $deskDir) { return $answer }
    $answer.has_desk = $true
    $answer.desk_folder = $deskDir
    $last = Get-DeskLastReport $deskDir
    if ($last) {
        $report = $last.Report
        $answer.last_game = [ordered]@{ started = (Get-DeskTimeText $report.started); game_seconds = [int]$report.game_seconds; world_after_seconds = [int]$report.world_after_seconds; world_seconds = [int]$report.world_seconds
            kept_logs = "$($report.kept_logs)"; file = $last.File; rows = (ConvertTo-TaskRows (Get-DeskGameRows $report)); copy_text = ((Get-DeskReportText $report $last.File) -join "`r`n") }
    }
    return $answer
}
function Get-TaskChecks($request) {
    $deskDir = Get-TaskDeskDir
    if (-not $deskDir) { throw 'the host desk is not set up on this PC' }
    $checks = Get-DeskChecks (New-DeskRequest $request.game_dir $deskDir (Read-DeskSettings $deskDir))
    return [ordered]@{ at = $checks.CheckedAt; rows = (ConvertTo-TaskRows $checks.Rows); skipped = @($checks.Skipped); copy_text = (Get-DeskChecksText $checks) }
}
function Start-TaskGame($request) {
    if (Test-GameRunning) { return [ordered]@{ problem = 'Project Zomboid is already open.' } }
    $started = Start-GameForHosting $request.game_dir "$($request.button)" (Get-TaskDeskDir) $(if ($request.checked) { @($request.skipped) } else { $null })
    foreach ($line in @($started.Details)) { Write-AppLog "host: $line" }
    $tests = $started.TestsStart
    return [ordered]@{ problem = $started.Problem; reader_trouble = $started.ReaderWhy; gets_report = [bool]($tests -and $tests.DeskDir); helper_trouble = $(if ($tests) { "$($tests.HelperTrouble)" } else { '' })
        running = @($(if ($tests) { $tests.Running | ForEach-Object { $_.Title } })); left_out = @($(if ($tests) { $tests.LeftOut | ForEach-Object { $_.Title } })) }
}
function Invoke-HostTask($requestFile) {
    $request = [IO.File]::ReadAllText($requestFile) | ConvertFrom-Json
    try {
        $answer = switch ("$($request.task)") {
            'look' { Get-TaskLook $request }
            'checks' { Get-TaskChecks $request }
            'start' { Start-TaskGame $request }
            'answer' {
                foreach ($one in @($request.tests)) {
                    Set-TestAnswer $one.id $one.sha256 ([bool]$request.yes)
                    Write-AppLog ("tests: $($one.id) was switched " + $(if ($request.yes) { 'on' } else { 'off' }) + ' in the app')
                }
                @{ done = $true }
            }
            'ask-first' { $answers = Load-TestAnswers; $answers.ask = [bool]$request.ask; Save-TestAnswers $answers; @{ done = $true } }
            default { throw "this version of the app does not know the job '$($request.task)'" }
        }
    } catch {
        Write-AppLog "host: the job '$($request.task)' failed: $($_.Exception.Message) (line $($_.InvocationInfo.ScriptLineNumber))"
        $answer = @{ trouble = "$($_.Exception.Message)" }
    }
    Write-JsonFile $request.answer $answer
}

# ---- the host desk (host PC only): its own file beside this one, so that a change to it can't break a friend's app.
# The copy here comes from the same download as the app file that runs, so the two always fit (docs\MAINTAINING.md).
function Update-DeskFile {
    try {
        $deskNew = Join-Path $app "gui\$DESK_FILE_NAME"
        $deskHome = Join-Path $base $DESK_FILE_NAME
        if (-not (Test-Path -LiteralPath $deskNew) -or -not (Test-Path -LiteralPath $selfHome)) { return $false }
        if ((Get-FileHash -LiteralPath (Join-Path $app 'gui\RVFriendsApp.ps1')).Hash -ne (Get-FileHash -LiteralPath $selfHome).Hash) { return $false }
        if ((Test-Path -LiteralPath $deskHome) -and (Get-FileHash -LiteralPath $deskHome).Hash -eq (Get-FileHash -LiteralPath $deskNew).Hash) { return $false }
        $parseTokens = $null; $parseErrors = $null
        [void][Management.Automation.Language.Parser]::ParseFile($deskNew, [ref]$parseTokens, [ref]$parseErrors)
        if ($parseErrors -or "$(Get-Content -LiteralPath $deskNew -TotalCount 1)" -notlike '# RV Friends host desk*') { Write-AppLog 'desk: the desk file in the download is not a working copy, so the one on this PC stays'; return $false }
        Copy-Item -LiteralPath $deskNew -Destination ($deskHome + '.new') -Force
        Move-Item -LiteralPath ($deskHome + '.new') -Destination $deskHome -Force
        Write-AppLog 'desk: took the desk file of this version'
        return $true
    } catch { Write-AppLog "desk: the desk file could not be updated: $($_.Exception.Message)"; return $false }
}
$deskFile = Join-Path $PSScriptRoot $DESK_FILE_NAME
$deskLoaded = $false
if (-not $Background -and ($isPreview -or (Test-HostPc))) {
    if (-not $isPreview -and -not $TestRunner -and -not $HostTask -and (Test-AtHome)) { [void](Update-DeskFile) }
    try { if (Test-Path -LiteralPath $deskFile) { . $deskFile; $deskLoaded = $true } }
    catch { Write-AppLog "desk: its file could not be loaded: $($_.Exception.Message)" }
}

# ---- quiet check at Windows start (optional)
if ($Background) {
    try {
        Start-Sleep -Seconds 40      # let the PC finish starting and get online
        $installed = Get-InstalledVersion
        if (-not $installed) { exit 0 }
        $wc = New-Object Net.WebClient
        $wc.Encoding = [Text.Encoding]::UTF8
        $remote = ($wc.DownloadString("$RAW_URL/version.txt?t=" + [DateTime]::UtcNow.Ticks)).Trim()
        if (-not (Test-Version $remote) -or $remote -eq (Get-LocalVersion)) { exit 0 }
        $what = ''
        try {
            $ch = @(Read-Changes ($wc.DownloadString("$RAW_URL/CHANGES.txt?t=" + [DateTime]::UtcNow.Ticks)) (Get-LocalVersion))
            if ($ch.Count -gt 0 -and $ch[0].Title) { $what = $ch[0].Title + '. ' }
        } catch {}
        Add-Type -AssemblyName System.Windows.Forms
        Add-Type -AssemblyName System.Drawing
        $ni = New-Object System.Windows.Forms.NotifyIcon
        try { $ni.Icon = New-Object System.Drawing.Icon($icoHome) } catch { $ni.Icon = [System.Drawing.SystemIcons]::Information }
        $ni.Text = 'RV Friends: an update is ready'
        $ni.Visible = $true
        $open = { $ni.Visible = $false; Start-Self ''; [System.Windows.Forms.Application]::ExitThread() }
        $ni.add_BalloonTipClicked($open)
        $ni.add_Click($open)
        $quit = New-Object System.Windows.Forms.Timer
        $quit.Interval = 15 * 60 * 1000
        $quit.add_Tick({ $ni.Visible = $false; [System.Windows.Forms.Application]::ExitThread() })
        $quit.Start()
        $ni.ShowBalloonTip(20000, 'RV Friends: an update is ready', ($what + 'Click here to update before you play.'), [System.Windows.Forms.ToolTipIcon]::Info)
        [System.Windows.Forms.Application]::Run()
        $ni.Dispose()
    } catch { Write-AppLog ("background check: " + $_.Exception.Message) }
    exit 0
}

if ($TestRunner) {
    try { Invoke-TestRunner $TestRunner }
    catch { Write-AppLog ("tests: the helper for a session's tests stopped: " + $_.Exception.Message + " (line " + $_.InvocationInfo.ScriptLineNumber + ")") }
    exit 0
}

if ($HostTask) { Invoke-HostTask $HostTask; exit 0 }

# ---- the window
if ([Threading.Thread]::CurrentThread.GetApartmentState() -ne 'STA') {
    $a = '-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "' + $PSCommandPath + '"'
    foreach ($k in $PSBoundParameters.Keys) { $v = $PSBoundParameters[$k]; if ($v -is [switch]) { if ($v) { $a += " -$k" } } else { $a += " -$k `"$v`"" } }
    Start-Process -FilePath $psExe -ArgumentList $a -WindowStyle Hidden
    exit 0
}
Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase
Add-Type -AssemblyName System.Xaml
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.IO.Compression.FileSystem

function Show-Fatal($err) {
    $msg = if ($err -is [System.Management.Automation.ErrorRecord]) { $err.Exception.Message + "`n(line " + $err.InvocationInfo.ScriptLineNumber + ")" } else { "$err" }
    Write-AppLog ("FATAL " + $msg)
    if ($Shot -or $AutoTest) { [Console]::Error.WriteLine("FATAL " + $msg); exit 1 }
    if ($S) { $S.Asking = $true }
    [void][System.Windows.MessageBox]::Show("RV Friends ran into a problem and has to close.`n`n$msg`n`nPlease send Trevor a picture of this message.", 'RV Friends', 'OK', 'Error')
}

$mutex = $null; $wakeEvent = $null; $undoEvent = $null
if (-not $isPreview -and -not $AutoTest) {
    if ($Continue -and (Test-AtHome)) { try { $null = Set-OwnShortcut '' } catch {} }
    $mutex = New-Object Threading.Mutex($false, 'Local\RVFriendsApp')
    $got = $false
    try { $got = $mutex.WaitOne($(if ($Continue) { 8000 } else { 0 })) } catch [Threading.AbandonedMutexException] { $got = $true }
    # AppActivate neither restores a minimised window nor is sure to pick this app's: the events tell the open copy.
    if (-not $got) {
        try {
            if ($Undo) { [void]([Threading.EventWaitHandle]::OpenExisting('Local\RVFriendsAppUndo')).Set() }
            [void]([Threading.EventWaitHandle]::OpenExisting('Local\RVFriendsAppWake')).Set()
        } catch {}
        try { [void](New-Object -ComObject WScript.Shell).AppActivate('RV Friends') } catch {}
        exit 0
    }
    try {
        $wakeEvent = New-Object Threading.EventWaitHandle($false, [Threading.EventResetMode]::AutoReset, 'Local\RVFriendsAppWake')
        $undoEvent = New-Object Threading.EventWaitHandle($false, [Threading.EventResetMode]::AutoReset, 'Local\RVFriendsAppUndo')
    } catch {}
}

# Every text/background pair is at least 4.5:1. With a Windows contrast theme all colours come from the theme.
$palettes = @{
    light = @{ Bg = '#F4F6F4'; Card = '#FFFFFF'; Text = '#18201C'; Muted = '#4B5650'; Border = '#C9D1CC'; Accent = '#1E6B43'; AccentHover = '#17553A'; AccentText = '#FFFFFF'
               Link = '#14539A'; Focus = '#0B57D0'; OkBg = '#DDF1E4'; OkFg = '#17603A'; InfoBg = '#DCE9F8'; InfoFg = '#154E91'; WarnBg = '#FFF0C7'; WarnFg = '#6B4A00'
               ErrBg = '#FBDDDA'; ErrFg = '#A1241B'; Track = '#DCE2DE' }
    dark  = @{ Bg = '#141816'; Card = '#1D2320'; Text = '#F0F3F1'; Muted = '#B4BEB8'; Border = '#3A443F'; Accent = '#57C98F'; AccentHover = '#74D8A4'; AccentText = '#07170F'
               Link = '#8AB8F5'; Focus = '#FFFFFF'; OkBg = '#173524'; OkFg = '#7ADBA6'; InfoBg = '#162C47'; InfoFg = '#9CC5F7'; WarnBg = '#3A2F0C'; WarnFg = '#F6D277'
               ErrBg = '#47191A'; ErrFg = '#FF9D94'; Track = '#2D3531' }
}
function Get-Palette {
    $name = $Theme
    if (-not $name) {
        if ([System.Windows.SystemParameters]::HighContrast) { $name = 'contrast' }
        else {
            $v = $null
            try { $v = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' -ErrorAction Stop).AppsUseLightTheme } catch {}
            $name = if ($v -eq 0) { 'dark' } else { 'light' }
        }
    }
    if ($name -eq 'contrast') {
        $sc = [System.Windows.SystemColors]
        $w = $sc::WindowColor.ToString(); $t = $sc::WindowTextColor.ToString(); $h = $sc::HighlightColor.ToString(); $ht = $sc::HighlightTextColor.ToString()
        return @{ Bg = $w; Card = $w; Text = $t; Muted = $t; Border = $t; Accent = $h; AccentHover = $h; AccentText = $ht; Link = $sc::HotTrackColor.ToString(); Focus = $t
                  OkBg = $w; OkFg = $t; InfoBg = $w; InfoFg = $t; WarnBg = $w; WarnFg = $t; ErrBg = $w; ErrFg = $t; Track = $w }
    }
    if ($palettes.ContainsKey($name)) { return $palettes[$name] }
    return $palettes.light
}

$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="RV Friends" Width="840" Height="760" MinWidth="520" MinHeight="460"
        WindowStartupLocation="CenterScreen" Background="@Bg@" Foreground="@Text@"
        FontFamily="Segoe UI" FontSize="15" UseLayoutRounding="True" SnapsToDevicePixels="True">
  <Window.Resources>
    <Style x:Key="FocusRing">
      <Setter Property="Control.Template">
        <Setter.Value>
          <ControlTemplate>
            <Rectangle Margin="-4" RadiusX="10" RadiusY="10" Stroke="@Focus@" StrokeThickness="2.5"/>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="Primary" TargetType="Button">
      <Setter Property="Foreground" Value="@AccentText@"/>
      <Setter Property="Background" Value="@Accent@"/>
      <Setter Property="BorderBrush" Value="@Accent@"/>
      <Setter Property="FontSize" Value="17"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Padding" Value="28,11"/>
      <Setter Property="MinWidth" Value="150"/>
      <Setter Property="MinHeight" Value="48"/>
      <Setter Property="Margin" Value="0,0,12,10"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="FocusVisualStyle" Value="{StaticResource FocusRing}"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="bd" CornerRadius="7" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="2">
              <ContentPresenter RecognizesAccessKey="True" HorizontalAlignment="Center" VerticalAlignment="Center" Margin="{TemplateBinding Padding}"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="bd" Property="Background" Value="@AccentHover@"/><Setter TargetName="bd" Property="BorderBrush" Value="@AccentHover@"/></Trigger>
              <Trigger Property="IsPressed" Value="True"><Setter TargetName="bd" Property="Opacity" Value="0.85"/></Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter TargetName="bd" Property="Opacity" Value="0.5"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="Secondary" TargetType="Button" BasedOn="{StaticResource Primary}">
      <Setter Property="Foreground" Value="@Text@"/>
      <Setter Property="Background" Value="@Card@"/>
      <Setter Property="BorderBrush" Value="@Muted@"/>
      <Setter Property="FontWeight" Value="Normal"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="bd" CornerRadius="7" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1.5">
              <ContentPresenter RecognizesAccessKey="True" HorizontalAlignment="Center" VerticalAlignment="Center" Margin="{TemplateBinding Padding}"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="bd" Property="Background" Value="@Track@"/></Trigger>
              <Trigger Property="IsPressed" Value="True"><Setter TargetName="bd" Property="Opacity" Value="0.85"/></Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter TargetName="bd" Property="Opacity" Value="0.5"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="Small" TargetType="Button" BasedOn="{StaticResource Secondary}">
      <Setter Property="FontSize" Value="15"/>
      <Setter Property="Padding" Value="16,6"/>
      <Setter Property="MinWidth" Value="0"/>
      <Setter Property="MinHeight" Value="38"/>
      <Setter Property="Margin" Value="0,0,10,0"/>
    </Style>
    <Style x:Key="Link" TargetType="Button">
      <Setter Property="Foreground" Value="@Link@"/>
      <Setter Property="Background" Value="Transparent"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Padding" Value="4,6"/>
      <Setter Property="MinHeight" Value="32"/>
      <Setter Property="HorizontalAlignment" Value="Left"/>
      <Setter Property="FocusVisualStyle" Value="{StaticResource FocusRing}"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border Background="Transparent" Padding="{TemplateBinding Padding}">
              <ContentPresenter RecognizesAccessKey="True" VerticalAlignment="Center">
                <ContentPresenter.Resources>
                  <Style TargetType="TextBlock"><Setter Property="TextDecorations" Value="Underline"/></Style>
                  <Style TargetType="AccessText"><Setter Property="TextDecorations" Value="Underline"/></Style>
                </ContentPresenter.Resources>
              </ContentPresenter>
            </Border>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style TargetType="CheckBox">
      <Setter Property="Foreground" Value="@Text@"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="FocusVisualStyle" Value="{StaticResource FocusRing}"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="CheckBox">
            <Grid Background="Transparent">
              <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
              <Border x:Name="box" Width="24" Height="24" CornerRadius="5" BorderThickness="2" BorderBrush="@Muted@" Background="@Card@" VerticalAlignment="Top">
                <TextBlock x:Name="tick" Text="&#xE73E;" FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" FontSize="15" FontWeight="Bold" Foreground="@AccentText@" HorizontalAlignment="Center" VerticalAlignment="Center" Visibility="Collapsed"/>
              </Border>
              <ContentPresenter Grid.Column="1" Margin="12,1,0,0" RecognizesAccessKey="True"/>
            </Grid>
            <ControlTemplate.Triggers>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="tick" Property="Visibility" Value="Visible"/>
                <Setter TargetName="box" Property="Background" Value="@Accent@"/>
                <Setter TargetName="box" Property="BorderBrush" Value="@Accent@"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="Card" TargetType="Border">
      <Setter Property="Background" Value="@Card@"/>
      <Setter Property="BorderBrush" Value="@Border@"/>
      <Setter Property="BorderThickness" Value="1"/>
      <Setter Property="CornerRadius" Value="10"/>
      <Setter Property="Padding" Value="20,16,20,14"/>
      <Setter Property="Margin" Value="0,0,0,16"/>
    </Style>
    <Style x:Key="CardTitle" TargetType="TextBlock">
      <Setter Property="FontSize" Value="16"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Margin" Value="0,0,0,10"/>
    </Style>
  </Window.Resources>
  <Grid x:Name="Root" Background="@Bg@">
    <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
    <Border Grid.Row="0" Background="@Card@" BorderBrush="@Border@" BorderThickness="0,0,0,1" Padding="24,12">
      <DockPanel>
        <TextBlock x:Name="VersionText" DockPanel.Dock="Right" VerticalAlignment="Center" Foreground="@Muted@" FontSize="13"/>
        <Image x:Name="Logo" Width="40" Height="40" Margin="0,0,14,0"/>
        <StackPanel VerticalAlignment="Center">
          <TextBlock Text="RV Friends" FontSize="20" FontWeight="SemiBold"/>
          <TextBlock Text="Project Zomboid server setup" Foreground="@Muted@" FontSize="13"/>
        </StackPanel>
      </DockPanel>
    </Border>
    <ScrollViewer x:Name="Scroller" Grid.Row="1" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled" Focusable="False">
      <StackPanel x:Name="Page" MaxWidth="700" Margin="32,26,32,20">
        <Grid Margin="0,0,0,20">
          <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
          <Grid Width="56" Height="56" Margin="0,2,18,0" VerticalAlignment="Top">
            <Ellipse x:Name="IconBack" Fill="@InfoBg@"/>
            <TextBlock x:Name="IconGlyph" FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" FontSize="26" HorizontalAlignment="Center" VerticalAlignment="Center" Foreground="@InfoFg@"/>
          </Grid>
          <StackPanel Grid.Column="1" VerticalAlignment="Center">
            <TextBlock x:Name="Headline" FontSize="26" FontWeight="SemiBold" TextWrapping="Wrap" Focusable="True" FocusVisualStyle="{x:Null}"/>
            <TextBlock x:Name="BodyText" TextWrapping="Wrap" Foreground="@Muted@" FontSize="16" Margin="0,6,0,0"/>
            <ProgressBar x:Name="BusyBar" Height="6" Width="240" HorizontalAlignment="Left" Margin="0,16,0,0" Visibility="Collapsed" Foreground="@Accent@" Background="@Track@" BorderThickness="0"/>
          </StackPanel>
        </Grid>

        <Border x:Name="CardChanges" Style="{StaticResource Card}">
          <StackPanel>
            <TextBlock Text="What's new" Style="{StaticResource CardTitle}"/>
            <StackPanel x:Name="ChangesList"/>
          </StackPanel>
        </Border>

        <Border x:Name="CardChecks" Style="{StaticResource Card}">
          <StackPanel>
            <TextBlock Text="Before you start" Style="{StaticResource CardTitle}"/>
            <StackPanel x:Name="ChecksList"/>
          </StackPanel>
        </Border>

        <Border x:Name="CardWhat" Style="{StaticResource Card}">
          <StackPanel>
            <TextBlock Text="What happens when you press Install" Style="{StaticResource CardTitle}"/>
            <StackPanel x:Name="WhatList"/>
          </StackPanel>
        </Border>

        <Border x:Name="CardSteps" Style="{StaticResource Card}">
          <StackPanel>
            <StackPanel x:Name="StepsList"/>
            <ProgressBar x:Name="Bar" Height="12" Margin="0,10,0,0" Minimum="0" Maximum="100" Foreground="@Accent@" Background="@Track@" BorderBrush="@Border@" BorderThickness="1"/>
            <TextBlock x:Name="BarText" FontWeight="SemiBold" Margin="0,10,0,0" TextWrapping="Wrap"/>
            <TextBlock x:Name="BarHint" Foreground="@Muted@" FontSize="14" Margin="0,3,0,2" TextWrapping="Wrap"/>
          </StackPanel>
        </Border>

        <Border x:Name="CardNotes" Style="{StaticResource Card}">
          <StackPanel>
            <TextBlock x:Name="NotesTitle" Text="Good to know" Style="{StaticResource CardTitle}"/>
            <StackPanel x:Name="NotesList"/>
          </StackPanel>
        </Border>

        <Border x:Name="CardDesk" Style="{StaticResource Card}">
          <StackPanel>
            <TextBlock Text="Before you host" Style="{StaticResource CardTitle}"/>
            <StackPanel x:Name="DeskList"/>
            <Button x:Name="DeskCopyBtn" Style="{StaticResource Link}" Content="_Copy this for Claude" Margin="-4,0,0,0"/>
          </StackPanel>
        </Border>

        <Border x:Name="CardGameReport" Style="{StaticResource Card}">
          <StackPanel>
            <TextBlock Text="Your last game" Style="{StaticResource CardTitle}"/>
            <StackPanel x:Name="GameReportList"/>
            <Button x:Name="GameReportCopyBtn" Style="{StaticResource Link}" Content="Copy the _report for Claude" Margin="-4,0,0,0"/>
          </StackPanel>
        </Border>

        <Border x:Name="CardTests" Style="{StaticResource Card}">
          <StackPanel>
            <TextBlock Text="Tests that start with the game" Style="{StaticResource CardTitle}"/>
            <StackPanel x:Name="TestsList"/>
            <TextBlock Text="They start only with a game that you start here, with Play or Host a game, and they stop by themselves when you quit the game." Foreground="@Muted@" FontSize="14" TextWrapping="Wrap" Margin="0,2,0,4"/>
            <Button x:Name="TestsBtn" Style="{StaticResource Link}" Content="Choose _tests..." Margin="-4,0,0,0"/>
          </StackPanel>
        </Border>

        <Border x:Name="CardJoin" Style="{StaticResource Card}">
          <StackPanel>
            <StackPanel x:Name="JoinList"/>
            <Button x:Name="FullGuideBtn" Style="{StaticResource Link}" Content="Open the full guide" Margin="-4,0,0,0"/>
          </StackPanel>
        </Border>

        <Border x:Name="CardSettings" Style="{StaticResource Card}">
          <StackPanel>
            <!-- A tick box whose label is more than plain text needs AutomationProperties.Name (screen readers) -->
            <CheckBox x:Name="StartupBox" Margin="0,2,0,0" AutomationProperties.Name="Tell me when an update is ready"
                      AutomationProperties.HelpText="Checks once each time Windows starts and shows a small notification if Trevor changed something. Nothing keeps running afterwards.">
              <StackPanel>
                <AccessText Text="_Tell me when an update is ready" TextWrapping="Wrap"/>
                <TextBlock Text="Checks once each time Windows starts and shows a small notification if Trevor changed something. Nothing keeps running afterwards." Foreground="@Muted@" FontSize="14" TextWrapping="Wrap" Margin="0,2,0,0"/>
              </StackPanel>
            </CheckBox>
            <Border Height="1" Background="@Border@" Margin="0,16,0,14"/>
            <TextBlock Text="Text size" FontWeight="SemiBold"/>
            <StackPanel Orientation="Horizontal" Margin="0,8,0,0">
              <Button x:Name="ZoomOutBtn" Style="{StaticResource Small}" Content="S_maller"/>
              <Button x:Name="ZoomInBtn" Style="{StaticResource Small}" Content="_Larger"/>
              <TextBlock x:Name="ZoomText" VerticalAlignment="Center" Foreground="@Muted@" Margin="4,0,0,0"/>
            </StackPanel>
            <Border Height="1" Background="@Border@" Margin="0,16,0,14"/>
            <TextBlock Text="Game folder" FontWeight="SemiBold"/>
            <TextBlock x:Name="GameDirText" Foreground="@Muted@" FontSize="14" TextWrapping="Wrap" Margin="0,4,0,8"/>
            <StackPanel Orientation="Horizontal">
              <Button x:Name="GameDirBtn" Style="{StaticResource Small}" Content="_Change..."/>
            </StackPanel>
            <Border Height="1" Background="@Border@" Margin="0,16,0,14"/>
            <TextBlock Text="Undo the setup" FontWeight="SemiBold"/>
            <TextBlock Text="Puts back every file the setup changed, from the backups it made. Your Steam Workshop subscriptions stay." Foreground="@Muted@" FontSize="14" TextWrapping="Wrap" Margin="0,4,0,8"/>
            <StackPanel Orientation="Horizontal">
              <Button x:Name="UndoBtn" Style="{StaticResource Small}" Content="_Undo the setup..."/>
            </StackPanel>
            <Border Height="1" Background="@Border@" Margin="0,16,0,8"/>
            <Button x:Name="WhatChangesBtn" Style="{StaticResource Link}" Content="What exactly does the setup change on my PC?" Margin="-4,0,0,0"/>
            <Button x:Name="SourceBtn" Style="{StaticResource Link}" Content="See how this app works (GitHub page)" Margin="-4,0,0,0"/>
          </StackPanel>
        </Border>

        <Border x:Name="CardTestsPick" Style="{StaticResource Card}">
          <StackPanel>
            <StackPanel x:Name="TestsPickList"/>
            <Border Height="1" Background="@Border@" Margin="0,2,0,14"/>
            <CheckBox x:Name="TestsAskBox" Margin="0,2,0,0" AutomationProperties.Name="Ask me before a new test runs for the first time"
                      AutomationProperties.HelpText="Without this, a new test that only records starts with the game without a question. A test that changes how the game runs always asks first.">
              <StackPanel>
                <AccessText Text="_Ask me before a new test runs for the first time" TextWrapping="Wrap"/>
                <TextBlock Text="Without this, a new test that only records starts with the game without a question. A test that changes how the game runs always asks first." Foreground="@Muted@" FontSize="14" TextWrapping="Wrap" Margin="0,2,0,0"/>
              </StackPanel>
            </CheckBox>
          </StackPanel>
        </Border>

        <Border x:Name="InlineSlot">
          <StackPanel x:Name="Actions">
            <CheckBox x:Name="ApproveBox" IsChecked="True" Margin="2,0,0,16" AutomationProperties.Name="Approve the server's mods for me (recommended)"
                      AutomationProperties.HelpText="Otherwise the game asks you about each of about 60 mods, one pop-up at a time, the first time you start it.">
              <StackPanel>
                <AccessText Text="_Approve the server's mods for me (recommended)" TextWrapping="Wrap"/>
                <TextBlock Text="Otherwise the game asks you about each of about 60 mods, one pop-up at a time, the first time you start it." Foreground="@Muted@" FontSize="14" TextWrapping="Wrap" Margin="0,2,0,0"/>
              </StackPanel>
            </CheckBox>
            <WrapPanel x:Name="Buttons">
              <Button x:Name="PrimaryBtn" Style="{StaticResource Primary}" IsDefault="True"/>
              <Button x:Name="SecondaryBtn" Style="{StaticResource Secondary}"/>
            </WrapPanel>
          </StackPanel>
        </Border>
        <TextBlock x:Name="FootNote" Foreground="@Muted@" FontSize="14" TextWrapping="Wrap" Margin="0,4,0,6"/>
        <Button x:Name="DetailsBtn" Style="{StaticResource Link}" Content="Show _details" Margin="-4,0,0,0"/>
        <TextBox x:Name="DetailsBox" IsReadOnly="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto" MaxHeight="230" MinHeight="90"
                 AutomationProperties.Name="Details of what the setup did"
                 FontFamily="Consolas" FontSize="12.5" Padding="8" Margin="0,4,0,0" Visibility="Collapsed"
                 Background="@Card@" Foreground="@Text@" BorderBrush="@Border@" FocusVisualStyle="{StaticResource FocusRing}"/>
      </StackPanel>
    </ScrollViewer>
    <Border x:Name="PinnedBar" Grid.Row="2" Background="@Bg@" BorderBrush="@Border@" BorderThickness="0,1,0,0" Padding="32,14,32,4" Visibility="Collapsed">
      <Border x:Name="PinnedSlot" MaxWidth="700"/>
    </Border>
    <Border Grid.Row="3" Background="@Card@" BorderBrush="@Border@" BorderThickness="0,1,0,0" Padding="20,6">
      <DockPanel LastChildFill="False">
        <Button x:Name="GuideBtn" Style="{StaticResource Link}" Content="_How to join the server" Margin="0,0,18,0"/>
        <Button x:Name="SettingsBtn" Style="{StaticResource Link}" Content="_Settings"/>
        <Button x:Name="RecheckBtn" DockPanel.Dock="Right" Style="{StaticResource Link}" Content="Ch_eck for updates"/>
      </DockPanel>
    </Border>
  </Grid>
</Window>
'@

try {
    $P = Get-Palette
    foreach ($k in $P.Keys) { $xaml = $xaml.Replace("@$k@", $P[$k]) }
    $window = [Windows.Markup.XamlReader]::Parse($xaml)
} catch { Show-Fatal $_; exit 1 }

$C = @{}
foreach ($n in 'Root', 'VersionText', 'Logo', 'Scroller', 'Page', 'IconBack', 'IconGlyph', 'Headline', 'BodyText', 'BusyBar', 'CardChanges', 'ChangesList', 'CardChecks', 'ChecksList',
    'CardWhat', 'WhatList', 'CardSteps', 'StepsList', 'Bar', 'BarText', 'BarHint', 'CardNotes', 'NotesTitle', 'NotesList', 'CardDesk', 'DeskList', 'DeskCopyBtn', 'CardGameReport', 'GameReportList', 'GameReportCopyBtn', 'CardTests', 'TestsList', 'TestsBtn', 'CardJoin', 'JoinList', 'FullGuideBtn', 'CardSettings',
    'CardTestsPick', 'TestsPickList', 'TestsAskBox',
    'StartupBox', 'ZoomOutBtn', 'ZoomInBtn', 'ZoomText', 'GameDirText', 'GameDirBtn', 'UndoBtn', 'WhatChangesBtn', 'SourceBtn', 'InlineSlot', 'Actions', 'PinnedBar', 'PinnedSlot', 'ApproveBox', 'Buttons', 'PrimaryBtn',
    'SecondaryBtn', 'FootNote', 'DetailsBtn', 'DetailsBox', 'GuideBtn', 'SettingsBtn', 'RecheckBtn') {
    $C[$n] = $window.FindName($n)
    if (-not $C[$n]) { Show-Fatal "Window part '$n' is missing."; exit 1 }
}
$conv = New-Object System.Windows.Media.BrushConverter
$B = @{}
foreach ($k in $P.Keys) { $B[$k] = $conv.ConvertFromString($P[$k]); if ($B[$k].CanFreeze) { $B[$k].Freeze() } }
$iconFont = New-Object System.Windows.Media.FontFamily('Segoe Fluent Icons, Segoe MDL2 Assets')
$GLYPHS = @{ ok = 0xE73E; warn = 0xE7BA; info = 0xE946; update = 0xE896; play = 0xE768; busy = 0xE895; error = 0xE711; now = 0xE72A; todo = 0xEA3A; dot = 0xE915; settings = 0xE713; help = 0xE897 }
function Get-Glyph($name) { return [string][char]$GLYPHS[$name] }

# $S state, $C controls, $B brushes, $P palette. PowerShell ignores case and a function sees its caller's
# variables: a local $s would hide $S, and a local $zip a script-wide $ZIP.
$S = @{
    Demo = $isPreview; DemoName = ''; ChecksSig = ''; TestPhase = 0; View = $null; MainView = $null; Jobs = (New-Object System.Collections.ArrayList)
    Local = ''; Remote = ''; Changes = @(); UndoAfterDownload = $false
    Proc = $null; Log = (Join-Path $base 'setup-log.txt'); StopFile = (Join-Path $base 'stop-waiting.flag'); LogPos = 0; Lines = (New-Object System.Collections.ArrayList)
    Mode = ''; Step = ''; Steps = @{}; StepOrder = @(); Notes = (New-Object System.Collections.ArrayList); Fail = ''; Need = ''; ProgDone = -1; ProgTotal = 0; SaidPart = 0
    Facts = @{}; WorkStart = $null; Tick = 0; Asking = $false; CheckAtShow = $false; Settings = @{ zoom = 1.0; gameDir = ''; desktopLink = $false }; WinScale = 1.0; Closing = $false; LastGame = $null
    IsHost = $false; HostFrom = $null; HostVia = 'Host a game'; SteamAskAt = $null; SteamOkCount = 0; HostReaderWhy = ''
    Tests = @(); TestsAsked = @(); TestsStart = $null
    DeskDir = ''; DeskSettings = @{}; DeskJob = $null; DeskChecks = $null; DeskReport = $null; DeskDemo = $null
}
function Save-Settings {
    try { [IO.File]::WriteAllText((Join-Path $base 'settings.json'), ($S.Settings | ConvertTo-Json), $utf8NoBom) } catch {}
}
function Load-Settings {
    try {
        $f = Join-Path $base 'settings.json'
        if (Test-Path -LiteralPath $f) {
            $j = [IO.File]::ReadAllText($f) | ConvertFrom-Json
            if ($j.zoom) { $S.Settings.zoom = [math]::Min(1.6, [math]::Max(0.85, [double]$j.zoom)) }
            if ($j.gameDir) { $S.Settings.gameDir = [string]$j.gameDir }
            if ($j.desktopLink) { $S.Settings.desktopLink = $true }
        }
    } catch {}
    # Windows' own "make text bigger" setting (Settings > Accessibility > Text size): 100 to 225.
    try { $ts = (Get-ItemProperty 'HKCU:\Software\Microsoft\Accessibility' -ErrorAction Stop).TextScaleFactor; if ($ts -ge 100 -and $ts -le 225) { $S.WinScale = $ts / 100.0 } } catch {}
}
function Set-Zoom {
    $z = [double]$S.Settings.zoom * [double]$S.WinScale
    $C.Root.LayoutTransform = New-Object System.Windows.Media.ScaleTransform($z, $z)
    $C.ZoomText.Text = ('{0}%' -f [int]([math]::Round($S.Settings.zoom * 100)))
    $wa = [System.Windows.SystemParameters]::WorkArea
    $window.Width = [math]::Min($wa.Width, 840 * $z)
    $window.Height = [math]::Min($wa.Height, 760 * $z)
    if ($window.IsLoaded -and "$($window.WindowState)" -eq 'Normal') {
        if ($window.Left + $window.Width -gt $wa.Right) { $window.Left = [math]::Max($wa.Left, $wa.Right - $window.Width) }
        if ($window.Top + $window.Height -gt $wa.Bottom) { $window.Top = [math]::Max($wa.Top, $wa.Bottom - $window.Height) }
    }
}
function Set-TaskProgress($state, $value) {
    try {
        if (-not $window.TaskbarItemInfo) { return }
        $window.TaskbarItemInfo.ProgressState = $state
        if ($state -in 'Normal', 'Paused', 'Error') { $window.TaskbarItemInfo.ProgressValue = [math]::Max(0.0, [math]::Min(1.0, [double]$value)) }
    } catch {}
}

# ---- building blocks for the screens
function New-Text($text, $size, $brush, $weight) {
    $t = New-Object System.Windows.Controls.TextBlock
    $t.Text = "$text"; $t.TextWrapping = 'Wrap'
    if ($size) { $t.FontSize = $size }
    if ($brush) { $t.Foreground = $B[$brush] }
    if ($weight) { $t.FontWeight = $weight }
    return $t
}
function New-Row($glyph, $brush, $text, $sub, $weight) {
    $d = New-Object System.Windows.Controls.DockPanel
    $d.Margin = '0,0,0,8'
    $g = New-Object System.Windows.Controls.TextBlock
    $g.FontFamily = $iconFont; $g.FontSize = 17; $g.Width = 32; $g.Margin = '0,3,0,0'; $g.VerticalAlignment = 'Top'
    $g.Text = (Get-Glyph $glyph); $g.Foreground = $B[$brush]
    [System.Windows.Automation.AutomationProperties]::SetName($g, ' ')
    [System.Windows.Controls.DockPanel]::SetDock($g, 'Left')
    [void]$d.Children.Add($g)
    $sp = New-Object System.Windows.Controls.StackPanel
    $main = New-Text $text $null $null $weight
    [void]$sp.Children.Add($main)
    $subT = New-Text $sub 14 'Muted' $null
    if (-not $sub) { $subT.Visibility = 'Collapsed' }
    [void]$sp.Children.Add($subT)
    [void]$d.Children.Add($sp)
    return @{ Panel = $d; Glyph = $g; Main = $main; Sub = $subT }
}
function Add-Row($list, $glyph, $brush, $text, $sub, $weight) { $r = New-Row $glyph $brush $text $sub $weight; [void]$list.Children.Add($r.Panel); return $r }
function Set-Show($el, $on) { $el.Visibility = $(if ($on) { 'Visible' } else { 'Collapsed' }) }
function Say-Aloud($el) {
    # Tells screen readers that the text changed. Needs .NET 4.7.1; on older versions it is skipped.
    try {
        [System.Windows.Automation.AutomationProperties]::SetLiveSetting($el, 'Polite')
        $peer = [System.Windows.Automation.Peers.UIElementAutomationPeer]::CreatePeerForElement($el)
        if ($peer) { $peer.RaiseAutomationEvent([System.Windows.Automation.Peers.AutomationEvents]::LiveRegionChanged) }
    } catch {}
}

$ICONS = @{
    ok = @('ok', 'OkBg', 'OkFg'); info = @('info', 'InfoBg', 'InfoFg'); update = @('update', 'InfoBg', 'InfoFg'); busy = @('busy', 'InfoBg', 'InfoFg')
    warn = @('warn', 'WarnBg', 'WarnFg'); error = @('error', 'ErrBg', 'ErrFg'); play = @('play', 'OkBg', 'OkFg'); settings = @('settings', 'InfoBg', 'InfoFg'); help = @('help', 'InfoBg', 'InfoFg')
}
# $v: Icon, Title, Body, Cards, Primary/PrimaryDo, Secondary/SecondaryDo (function names), Foot, Details,
# Approve, Busy, Task (Paused or Error), Overlay (Back returns to $S.MainView), WaitFor... (the timer's cues).
function Show-View($v) {
    $S.View = $v
    if (-not $v.Overlay) { $S.MainView = $v }
    $ic = $ICONS[$v.Icon]; if (-not $ic) { $ic = $ICONS.info }
    $C.IconGlyph.Text = (Get-Glyph $ic[0]); $C.IconBack.Fill = $B[$ic[1]]; $C.IconGlyph.Foreground = $B[$ic[2]]
    $C.Headline.Text = $v.Title
    $C.BodyText.Text = "$($v.Body)"
    Set-Show $C.BodyText ([bool]$v.Body)
    $C.BusyBar.IsIndeterminate = [bool]$v.Busy
    Set-Show $C.BusyBar ([bool]$v.Busy)
    $headSays = "$($v.Title)"
    if ($headSays -notmatch '[.?!]$') { $headSays += '.' }
    [System.Windows.Automation.AutomationProperties]::SetName($C.Headline, ("$headSays $($v.Body)").Trim())
    $cards = @($v.Cards)
    if (-not $v.Overlay) {
        if ($v.Task) { Set-TaskProgress $v.Task 1 } elseif ($cards -notcontains 'Steps') { Set-TaskProgress 'None' 0 }
    }
    foreach ($n in 'Changes', 'Checks', 'What', 'Steps', 'Notes', 'Desk', 'GameReport', 'Tests', 'Join', 'Settings', 'TestsPick') { Set-Show $C["Card$n"] ($cards -contains $n) }
    Set-Show $C.ApproveBox ([bool]$v.Approve)
    if ($v.Primary) { $C.PrimaryBtn.Content = $v.Primary; $C.PrimaryBtn.IsEnabled = $true }
    Set-Show $C.PrimaryBtn ([bool]$v.Primary)
    if ($v.Secondary) { $C.SecondaryBtn.Content = $v.Secondary; $C.SecondaryBtn.IsEnabled = $true }
    Set-Show $C.SecondaryBtn ([bool]$v.Secondary)
    $C.FootNote.Text = "$($v.Foot)"
    Set-Show $C.FootNote ([bool]$v.Foot)
    Set-Show $C.DetailsBtn ([bool]$v.Details)
    if (-not $v.Details) { Set-Show $C.DetailsBox $false; $C.DetailsBtn.Content = 'Show _details' }
    $C.Scroller.ScrollToTop()
    $S.LastGame = $null
    $window.Title = "RV Friends - $($v.Title)" + $(if ($Demo) { '   (preview: F6 shows the next screen, nothing is changed)' } else { '' })
    # Focus goes to the headline so a screen reader reads the new screen; Enter still presses the main button.
    Place-Actions
    try { [void]$C.Headline.Focus() } catch {}
    Say-Aloud $C.Headline
}
# Buttons stand under the content when it fits, otherwise in a bar that stays above the footer.
function Place-Actions {
    if (-not $window.IsLoaded) { return }
    $window.UpdateLayout()
    $inline = ($C.InlineSlot.Child -ne $null)
    $actH = $C.Actions.ActualHeight
    $pageH = $C.Page.ActualHeight + $C.Page.Margin.Top + $C.Page.Margin.Bottom
    $avail = $C.Scroller.ActualHeight
    if ($inline) { $pageH -= $actH } else { $avail += $C.PinnedBar.ActualHeight }
    $pin = (($pageH + $actH) -gt ($avail + 1)) -and ($actH -gt 0)
    if ($pin -and $inline) { $C.InlineSlot.Child = $null; $C.PinnedSlot.Child = $C.Actions; Set-Show $C.PinnedBar $true }
    elseif (-not $pin -and -not $inline) { $C.PinnedSlot.Child = $null; $C.InlineSlot.Child = $C.Actions; Set-Show $C.PinnedBar $false }
}
function Set-VersionText {
    $v = $S.Local
    $C.VersionText.Text = $(if ($v) { "Version $v" } else { '' })
}
function Fill-Notes($title) {
    $C.NotesList.Children.Clear()
    $C.NotesTitle.Text = $title
    foreach ($n in $S.Notes) { [void](Add-Row $C.NotesList 'info' 'InfoFg' $n $null $null) }
}
function Fill-Changes {
    $C.ChangesList.Children.Clear()
    if ($S.Remote) {
        $which = New-Text $(if ($S.Local) { "New: version $($S.Remote). You have version $($S.Local)." } else { "New: version $($S.Remote)." }) 14 'Muted' $null
        $which.Margin = '0,0,0,10'
        [void]$C.ChangesList.Children.Add($which)
    }
    if (@($S.Changes).Count -eq 0) {
        [void](Add-Row $C.ChangesList 'dot' 'Muted' "Trevor updated the server's mod list or fixes." $null $null)
        return
    }
    $first = $true
    foreach ($e in $S.Changes) {
        $head = New-Text $(if ($e.Title) { $e.Title } else { "Version $($e.Version)" }) 15 $null 'SemiBold'
        $head.Margin = $(if ($first) { '0,0,0,6' } else { '0,10,0,6' })
        [void]$C.ChangesList.Children.Add($head)
        foreach ($i in $e.Items) { [void](Add-Row $C.ChangesList 'dot' 'Muted' $i $null $null) }
        $first = $false
    }
}
function Fill-What {
    $C.WhatList.Children.Clear()
    [void](Add-Row $C.WhatList 'update' 'InfoFg' "Steam downloads the server's mods" "About $MODS_GB GB the first time. This is the long part: anywhere from 15 minutes to a couple of hours, depending on your internet." $null)
    [void](Add-Row $C.WhatList 'settings' 'InfoFg' 'The mod loader and our fixes are added to your game' 'Every file it changes is backed up first. You can undo everything from Settings.' $null)
    [void](Add-Row $C.WhatList 'ok' 'InfoFg' 'The game settings the group uses are switched on' 'Your saves and your Steam settings are never touched.' $null)
}
function Fill-Checks {
    $steam = Get-SteamPath
    if ($S.Demo) { $steam = 'C:\Program Files (x86)\Steam' }
    $rows = @()
    if ($steam) { $rows += ,@('ok', 'Steam is installed', '') }
    else { $rows += ,@('warn', "Steam wasn't found on this PC", 'Install Steam and log in first. You can still press Install: we will look harder for it.') }
    $game = $null
    if (Test-GameDir $S.Settings.gameDir) { $game = $S.Settings.gameDir }
    if (-not $game) { $game = Get-GameFolder $steam }
    if ($S.Demo) { $game = 'C:\Program Files (x86)\Steam\steamapps\common\ProjectZomboid' }
    if ($game) {
        $rows += ,@('ok', 'Project Zomboid is installed', '')
        $free = $null
        try { $free = [math]::Floor((New-Object IO.DriveInfo([IO.Path]::GetPathRoot($game))).AvailableFreeSpace / 1GB) } catch {}
        if ($S.Demo) { $free = 212 }
        if ($free -ne $null) {
            $drive = [IO.Path]::GetPathRoot($game).TrimEnd('\')
            if ($free -ge ($MODS_GB + 8)) { $rows += ,@('ok', "Enough free space ($free GB free on drive $drive)", '') }
            else { $rows += ,@('warn', "Low on space: $free GB free on drive $drive", "The mods need about $MODS_GB GB. Free up some space first if you can.") }
        }
    } else { $rows += ,@('warn', "Project Zomboid wasn't found yet", 'Install it in Steam first. If it is installed, just press Install and show us where it is when asked.') }
    $running = $(if ($S.Demo) { $false } else { Test-GameRunning })
    if ($running) { $rows += ,@('warn', 'Project Zomboid is open', 'Close the game before you press Install.') }
    else { $rows += ,@('ok', 'The game is closed', '') }
    $rows += ,@('info', 'Keep Steam open and logged in', 'While this runs, Steam shows you as playing Project Zomboid. That is normal.')
    $sig = (($rows | ForEach-Object { $_ -join '|' }) -join '~')
    if ($sig -eq $S.ChecksSig -and $C.ChecksList.Children.Count -gt 0) { return }
    $S.ChecksSig = $sig
    $C.ChecksList.Children.Clear()
    $look = @{ ok = 'OkFg'; warn = 'WarnFg'; info = 'InfoFg' }
    foreach ($r in $rows) { [void](Add-Row $C.ChecksList $r[0] $look[$r[0]] $r[1] $r[2] $null) }
}
function Fill-Join {
    $C.JoinList.Children.Clear()
    $n = 1
    foreach ($t in @(
        @('Press Play in this app (or in Steam).', 'The first start takes a few minutes while about 500 mods load.'),
        @('On the main menu, choose Join.', $null),
        @('The first time: fill in the server box, then Save and Join.', 'IP: the address Trevor sent you. Port: 16261. Server password: leave empty. Username: any name you like. Password: make one up and remember it, you need the same one every time.'),
        @('After that: Join > Favorites > RV Friends SP Multiplayer > Join.', $null),
        @('If a small ZombieBuddy window asks about a mod, choose Yes and tick remember.', 'That happens when a mod was updated after your last setup.')
    )) {
        $r = Add-Row $C.JoinList 'dot' 'Muted' ("$n. " + $t[0]) $t[1] $null
        $r.Glyph.Visibility = 'Collapsed'
        $n++
    }
}

# ---- the progress list
$STEP_NAMES = [ordered]@{
    get      = 'Get the latest setup from Trevor'
    find     = 'Find Steam and Project Zomboid'
    mods     = "Download the server's mods (Steam)"
    loader   = 'Add the mod loader to the game'
    fixes    = 'Apply our fixes'
    approve  = "Approve the server's mods"
    settings = 'Set the game settings'
}
function Reset-Steps($withGet) {
    $C.StepsList.Children.Clear()
    $S.Steps = @{}; $S.StepOrder = @(); $S.Step = ''
    foreach ($k in $STEP_NAMES.Keys) {
        if ($k -eq 'get' -and -not $withGet) { continue }
        $r = Add-Row $C.StepsList 'todo' 'Muted' $STEP_NAMES[$k] $null $null
        $r.State = 'todo'; $r.Name = $STEP_NAMES[$k]
        $S.Steps[$k] = $r; $S.StepOrder += $k
        Set-StepState $k 'todo'
    }
}
function Set-StepState($key, $state, $sub) {
    $r = $S.Steps[$key]; if (-not $r) { return }
    $r.State = $state
    $look = switch ($state) { 'now' { @('now', 'Accent', 'in progress') } 'done' { @('ok', 'OkFg', 'done') } 'error' { @('error', 'ErrFg', 'stopped here') } 'later' { @('warn', 'WarnFg', 'not finished yet') } default { @('todo', 'Muted', 'waiting') } }
    $r.Glyph.Text = (Get-Glyph $look[0]); $r.Glyph.Foreground = $B[$look[1]]
    $r.Main.FontWeight = $(if ($state -eq 'now') { 'SemiBold' } else { 'Normal' })
    $r.Main.Foreground = $(if ($state -eq 'todo') { $B.Muted } else { $B.Text })
    if ($sub -ne $null) { $r.Sub.Text = $sub; Set-Show $r.Sub ([bool]$sub) }
    [System.Windows.Automation.AutomationProperties]::SetName($r.Main, ($r.Name + ': ' + $look[2]))
}
function Enter-Step($key) {
    if (-not $S.Steps.ContainsKey($key) -or $S.Step -eq $key) { return }
    $seen = $false
    foreach ($k in $S.StepOrder) {
        if ($k -eq $key) { $seen = $true; continue }
        if (-not $seen -and $S.Steps[$k].State -in 'todo', 'now') { Set-StepState $k 'done' '' }
    }
    $S.Step = $key
    Set-StepState $key 'now'
    if ($key -eq 'mods') { Set-Bar -1 0 'Asking Steam which mods you still need...' 'If Steam was closed, it is being started first. Log in if it asks.' }
    else { Set-Bar -1 0 ($STEP_NAMES[$key] + '...') '' }
    Say-Aloud $C.BarText
}
# $done below 0 = working, no number yet
function Set-Bar($done, $total, $text, $hint) {
    if ($done -lt 0 -or $total -le 0) { $C.Bar.IsIndeterminate = $true; Set-TaskProgress 'Indeterminate' 0 }
    else { $C.Bar.IsIndeterminate = $false; $C.Bar.Maximum = $total; $C.Bar.Value = $done; Set-TaskProgress 'Normal' ($done / $total) }
    $C.BarText.Text = $text
    $C.BarHint.Text = "$hint"
    Set-Show $C.BarHint ([bool]$hint)
    [System.Windows.Automation.AutomationProperties]::SetName($C.Bar, $text)
}
function Add-Detail($line) {
    [void]$S.Lines.Add($line)
    if ($C.DetailsBox.Visibility -eq 'Visible') { $C.DetailsBox.AppendText($line + "`r`n"); $C.DetailsBox.ScrollToEnd() }
}
function Get-DetailsText {
    $os = ''
    try { $os = [Environment]::OSVersion.Version.ToString() } catch {}
    $head = @("RV Friends app", "Version on this PC: $($S.Local)   newest: $($S.Remote)", "Windows $os, PowerShell $($PSVersionTable.PSVersion)", ("Time: " + (Get-Date).ToString('yyyy-MM-dd HH:mm')), '----')
    return (($head + @($S.Lines)) -join "`r`n")
}

# ---- screens
function Show-Checking {
    Show-View @{ Icon = 'busy'; Title = 'Checking for updates...'; Body = "Looking at Trevor's page for anything new. This takes a few seconds."; Cards = @(); Busy = $true; Checking = $true }
}
function Show-Welcome {
    Fill-Checks; Fill-What
    $ans = Read-Text (Join-Path $base 'approve-java.txt')
    $C.ApproveBox.IsChecked = ($ans -notmatch '^(?i)n')
    Show-View @{ Icon = 'info'; Title = 'Welcome! Let''s get you set up'
        Body = "This gets Project Zomboid ready for Trevor's RV Friends server. You press one button, then it does the rest by itself."
        Cards = @('Checks', 'What'); Approve = $true; Primary = '_Install'; PrimaryDo = 'Do-Install'
        Foot = 'You can keep using your PC while it works. If you close this window, it carries on where it left off next time.' }
}
function Show-UpdateReady {
    Fill-Changes
    Show-View @{ Icon = 'update'; Title = 'An update is ready'
        Body = 'Trevor changed the server setup. Update before you play, so your game matches the server.'
        Cards = @('Changes'); Primary = '_Update now'; PrimaryDo = 'Do-Update'; Secondary = 'Play _without updating'; SecondaryDo = 'Do-Play'
        Foot = "Updating usually takes a minute or two. If you skip it, you may not be able to join until you update." }
}
function Show-Working($title, $body) {
    Show-View @{ Icon = 'busy'; Title = $title; Body = $body; Cards = @('Steps'); Details = $true }
}
function Show-Ready {
    if (-not $S.Demo) { $S.Local = Get-LocalVersion; $S.IsHost = Test-HostPc }
    Set-VersionText
    $cards = @()
    if ($S.Notes.Count -gt 0) { Fill-Notes 'Good to know'; $cards += 'Notes' }
    $body = 'Everything is set up and up to date.'
    if ($S.Facts.items) { $body = "All $($S.Facts.items) mods are downloaded and up to date, and the fixes are in place." }
    $v = @{ Icon = 'ok'; Title = 'You''re ready to play'; Body = $body
        Cards = $cards; Primary = '_Play'; PrimaryDo = 'Do-Play'; Secondary = 'How to _join'; SecondaryDo = 'Show-Guide'; Details = $true
        Foot = 'Open RV Friends before you play each time. It picks up Trevor''s changes and repairs anything a mod update undid.' }
    if ($S.IsHost) {
        $v.Secondary = 'H_ost a game'; $v.SecondaryDo = 'Do-Host'; $v.Foot = $HOST_FOOT
        $v.Cards = @($cards) + @(Get-DeskCards)
        Load-Tests
        if (Test-TestsCard) { Fill-Tests; $v.Cards = @($v.Cards) + 'Tests' }
    }
    Show-View $v
    Update-PlayButton
}
function Show-Playing {
    Show-View @{ Icon = 'play'; Title = 'Starting Project Zomboid...'
        Body = 'Steam is opening the game. The first start takes a few minutes while about 500 mods load. Then: Join > Favorites > RV Friends SP Multiplayer.'
        Cards = @(); Primary = '_Close this window'; PrimaryDo = 'Do-Close'; Secondary = 'How to _join'; SecondaryDo = 'Show-Guide' }
}
function Show-Partial {
    Fill-Notes 'What we know'
    if ($S.Need -eq 'steam') {
        Show-View @{ Icon = 'warn'; Title = 'Steam isn''t ready yet'
            Body = 'The mods come through Steam, and the setup couldn''t reach it. Open Steam and log in. When you can see your Library there, press Keep going.'
            Cards = $(if ($S.Notes.Count -gt 0) { @('Notes') } else { @() }); Primary = '_Keep going'; PrimaryDo = 'Start-Setup'; Secondary = '_Close'; SecondaryDo = 'Do-Close'; Details = $true; Task = 'Paused'
            Foot = 'Steam has to stay open while the mods download. This picks up where it left off.' }
        return
    }
    if ($S.Need -eq 'models') {
        Show-View @{ Icon = 'warn'; Title = 'Not finished yet: some 3D models are missing'
            Body = 'Some of our own 3D models haven''t arrived, so those things can be invisible in the game. Press Keep going to get the rest. What came is kept.'
            Cards = $(if ($S.Notes.Count -gt 0) { @('Notes') } else { @() }); Primary = '_Keep going'; PrimaryDo = 'Start-Setup'; Secondary = '_Play anyway'; SecondaryDo = 'Do-Play'; Details = $true; Task = 'Paused' }
        return
    }
    $n = ''
    if ($S.ProgTotal -gt 0 -and $S.ProgDone -ge 0) { $n = "$($S.ProgDone) of $($S.ProgTotal) mods are downloaded so far. " }
    Show-View @{ Icon = 'warn'; Title = 'Not finished yet: Steam is still downloading'
        Body = ($n + "Leave Steam open so it can finish (you can watch it in Steam under Downloads), then press Keep going. It only does what's left.")
        Cards = $(if ($S.Notes.Count -gt 0) { @('Notes') } else { @() }); Primary = '_Keep going'; PrimaryDo = 'Start-Setup'; Secondary = '_Close'; SecondaryDo = 'Do-Close'; Details = $true; Task = 'Paused'
        Foot = 'If Steam looks stuck, start the game once from Steam. It downloads missing mods too. Then quit the game and come back here.' }
}
function Show-NeedGame {
    Show-View @{ Icon = 'warn'; Title = 'We couldn''t find Project Zomboid'
        Body = 'If it isn''t installed yet, install it in Steam and press Try again. If it is installed, show us the folder: in Steam, right-click Project Zomboid, then Manage, then Browse local files. That folder is the one to pick.'
        Cards = @(); Primary = '_Choose the game folder...'; PrimaryDo = 'Do-PickGame'; Secondary = '_Try again'; SecondaryDo = 'Start-Setup'; Details = $true; Task = 'Paused' }
}
function Show-GameOpen {
    Show-View @{ Icon = 'warn'; Title = 'Close Project Zomboid first'
        Body = 'The setup can''t change the game while it is running. Quit the game completely. This carries on by itself as soon as the game is closed.'
        Cards = @(); Primary = '_Try again'; PrimaryDo = 'Start-Setup'; WaitForGameClose = $true; Task = 'Paused' }
}
function Show-Offline {
    if (Get-InstalledVersion) {
        $v = @{ Icon = 'warn'; Title = 'Couldn''t check for updates'
            Body = 'There is no connection to Trevor''s page right now. You can still play with the setup you already have.'
            Cards = @(); Primary = '_Play'; PrimaryDo = 'Do-Play'; Secondary = '_Try again'; SecondaryDo = 'Start-Check'
            Foot = 'If Trevor changed the server since your last update, you may not be able to join until you are back online.' }
        if (-not $S.Demo) { $S.IsHost = Test-HostPc }
        if ($S.IsHost) {
            $v.Secondary = 'H_ost a game'; $v.SecondaryDo = 'Do-Host'; $v.Foot = $HOST_FOOT + ' To look for updates again, press Check for updates below.'
            $v.Cards = @(Get-DeskCards)
            Load-Tests
            if (Test-TestsCard) { Fill-Tests; $v.Cards = @($v.Cards) + 'Tests' }
        }
        Show-View $v
        Update-PlayButton
    } else {
        Show-View @{ Icon = 'warn'; Title = 'No internet connection'
            Body = 'The setup has to be downloaded from Trevor''s page first, and we can''t reach it. Check your internet connection, then try again.'
            Cards = @(); Primary = '_Try again'; PrimaryDo = 'Start-Check' }
    }
}
function Show-Problem($title, $body, $retry) {
    Fill-Notes 'What we know'
    Show-View @{ Icon = 'error'; Title = $title; Body = $body
        Cards = $(if ($S.Notes.Count -gt 0) { @('Notes') } else { @() }); Primary = '_Try again'; PrimaryDo = $retry; Secondary = '_Copy details for Trevor'; SecondaryDo = 'Do-CopyDetails'; Details = $true; Task = 'Error'
        Foot = 'The steps that finished stay done, so trying again is safe. Still stuck? Press Copy details and paste them in a message to Trevor.' }
}
function Show-UndoDone {
    $cards = @()
    if ($S.Notes.Count -gt 0) { Fill-Notes 'Good to know'; $cards += 'Notes' }
    Show-View @{ Icon = 'ok'; Title = 'Everything was put back'
        Body = 'The files the setup changed are back to how they were. Your Steam Workshop subscriptions were left alone; you can drop them in Steam under Workshop > Subscribed items.'
        Cards = $cards; Primary = '_Close'; PrimaryDo = 'Do-Close'; Secondary = 'Set up a_gain'; SecondaryDo = 'Show-Welcome'; Details = $true }
}
function Show-Guide {
    Fill-Join
    Show-View @{ Icon = 'help'; Title = 'How to join the server'; Body = 'You only type the address once. After that the server is in your favorites.'
        Cards = @('Join'); Primary = '_Back'; PrimaryDo = 'Do-Back'; Overlay = $true }
}
function Show-Settings {
    $C.StartupBox.IsChecked = (Test-Path -LiteralPath (Get-StartupLink))
    $g = Get-GameDirNow
    if ($S.Demo) { $g = 'C:\Program Files (x86)\Steam\steamapps\common\ProjectZomboid' }
    $C.GameDirText.Text = $(if ($g) { $g } else { 'Not found yet. It is looked for when the setup runs.' })
    $busy = [bool]$S.Proc
    $C.UndoBtn.IsEnabled = (-not $busy); $C.GameDirBtn.IsEnabled = (-not $busy)
    Show-View @{ Icon = 'settings'; Title = 'Settings'; Body = ''; Cards = @('Settings'); Primary = '_Back'; PrimaryDo = 'Do-Back'; Overlay = $true }
}
function Do-Back {
    if (-not $S.MainView) { return }
    if ($S.View -and @($S.View.Cards) -contains 'TestsPick' -and @($S.MainView.Cards) -contains 'Tests') { Load-Tests; Fill-Tests }
    Show-View $S.MainView
    if ($S.MainView.PrimaryDo -eq 'Do-Play') { Update-PlayButton }
}
function Update-PlayButton {
    if (-not $S.View -or $S.View.PrimaryDo -ne 'Do-Play') { return }
    $run = $(if ($S.Demo) { $false } else { Test-GameRunning })
    if ($run -eq $S.LastGame) { return }
    $S.LastGame = $run
    if ($run) { $C.PrimaryBtn.Content = 'The game is running'; $C.PrimaryBtn.IsEnabled = $false }
    else { $C.PrimaryBtn.Content = $S.View.Primary; $C.PrimaryBtn.IsEnabled = $true }
    if ($S.View.SecondaryDo -eq 'Do-Host') {
        # A game that is open can't be made ready for hosting afterwards: Host a game is switched off too.
        $C.SecondaryBtn.IsEnabled = (-not $run)
        $C.FootNote.Text = $(if ($run) { $HOST_OPEN_FOOT } else { "$($S.View.Foot)" })
        Set-Show $C.FootNote ([bool]$C.FootNote.Text)
    }
}

# ---- starting the game on the host PC (Play and Host a game)
function Get-GameDirNow {
    foreach ($known in "$($S.Settings.gameDir)", "$($S.Facts.game)") {
        $folder = $known.TrimEnd('\')
        if (Test-GameDir $folder) { return $folder }
    }
    return (Get-GameFolder (Get-SteamPath))
}
# HKCU ...\Valve\Steam\ActiveProcess: pid = Steam's own process, ActiveUser = logged-in account (0 = nobody).
# A Steam that was closed by force leaves both behind, so that pid must be a steam process running now.
function Get-SteamState {
    $steamNow = @(Get-Process -Name 'steam' -ErrorAction SilentlyContinue)
    if ($steamNow.Count -eq 0) { return 'closed' }
    try {
        $act = Get-ItemProperty -Path 'HKCU:\Software\Valve\Steam\ActiveProcess' -ErrorAction Stop
        if ([int64]$act.ActiveUser -ne 0 -and (@($steamNow | ForEach-Object { [int64]$_.Id }) -contains [int64]$act.pid)) { return 'ready' }
    } catch {}
    return 'open'
}
# Three "ready" looks in a row: a Steam restarting after a forced close shows its new pid next to the OLD
# account for a moment. A game started before Steam is ready runs without the Workshop mods (SteamUtils.init).
function Step-HostSteam {
    if ((Get-SteamState) -eq 'ready') { $S.SteamOkCount++ } else { $S.SteamOkCount = 0 }
    if ($S.SteamOkCount -ge 3) {
        Write-AppLog 'host: Steam shows someone logged in now'
        Start-HostGame
    } elseif (-not $S.View.SteamAsk -and $S.SteamAskAt -and (Get-Date) -ge $S.SteamAskAt) {
        Write-AppLog 'host: Steam still shows nobody logged in, asking instead'
        Show-HostSteamAsk
    }
}
function Show-Hosting {
    $C.NotesList.Children.Clear()
    $C.NotesTitle.Text = 'Good to know'
    $offerDetails = [bool]$S.HostReaderWhy
    if ($S.TestsStart) {
        if ($S.TestsStart.HelperTrouble) {
            $notLookedAfter = $(if (@($S.TestsStart.Running).Count -gt 0) { 'The tests could not be looked after this time' } else { 'This game gets no report this time' })
            [void](Add-Row $C.NotesList 'warn' 'WarnFg' $notLookedAfter 'The helper that runs beside the game could not be started. The game itself is fine. Show details says why.' $null)
            $offerDetails = $true
        } else {
            if ($S.TestsStart.DeskDir) { [void](Add-Row $C.NotesList 'ok' 'OkFg' 'This game gets a report' "When you quit, the start screen shows how it went: how it ended, its errors and our add-ons. Its logs are kept in $($S.TestsStart.DeskDir)." $null) }
            foreach ($one in @($S.TestsStart.Running)) {
                [void](Add-Row $C.NotesList 'ok' 'OkFg' "A test is running with this game: $($one.Title)" "$($one.What) It stops by itself when you quit the game." $null)
            }
        }
        foreach ($one in @($S.TestsStart.LeftOut)) {
            [void](Add-Row $C.NotesList 'warn' 'WarnFg' "A test was left out this time: $($one.Title)" 'It could not be made ready, so the game was started without it. Show details says why.' $null)
            $offerDetails = $true
        }
    }
    if ($S.HostReaderWhy) {
        [void](Add-Row $C.NotesList 'warn' 'WarnFg' 'If the Host screen stops at "Downloaded X of Y", press ABORT there and host again.' 'The helper that keeps your server from getting stuck there couldn''t be used this time. Show details says why.' $null)
    }
    [void](Add-Row $C.NotesList 'info' 'InfoFg' 'If a small ZombieBuddy window asks about a mod, choose Yes and tick remember before you host.' 'Your server loads only the Java mods you have approved that way. It never asks by itself.' $null)
    [void](Add-Row $C.NotesList 'info' 'InfoFg' 'Started the game from Steam instead?' 'Then the server you host runs without those parts. Quit the game and start it here, with Play or Host a game.' $null)
    $v = @{ Icon = 'play'; Title = 'Starting Project Zomboid for hosting...'
        Body = 'The game is opening. On the main menu choose Host, pick RVFriendsSPMP and start it, as usual. Because you started the game here, your server loads the mods'' Java parts too (ZombieBuddy).'
        Cards = @('Notes'); Primary = '_Close this window'; PrimaryDo = 'Do-Close'; Details = $offerDetails }
    if ($S.HostVia -eq 'Play') {
        $v.Title = 'Starting Project Zomboid...'
        $v.Body = 'The game is opening, and it is ready for hosting. If you choose Host on the main menu, your server loads the mods'' Java parts too (ZombieBuddy), because you started the game here.'
    }
    Show-View $v
}
function Show-HostSteam($openedIt) {
    $v = @{ Icon = 'busy'; Title = 'Opening Steam first...'
        Body = 'The game needs Steam, and Steam was closed. It is starting now. Log in if it asks. The game starts by itself as soon as Steam is ready.'
        Cards = @(); Busy = $true; Primary = '_Cancel'; PrimaryDo = 'Do-HostBack'; WaitForSteam = $true; Task = 'Paused' }
    if (-not $openedIt) {
        $v.Title = 'Waiting for Steam...'
        $v.Body = 'The game needs Steam, and Steam doesn''t show anyone logged in yet. Log in to Steam if it asks. The game starts by itself as soon as Steam is ready.'
    }
    Show-View $v
}
function Show-HostSteamAsk {
    Show-View @{ Icon = 'help'; Title = 'Is Steam ready?'
        Body = 'We can''t tell whether Steam has finished starting. Look at Steam: when you can see your Library there, press Start the game. If Steam is still loading or asks you to log in, finish that first.'
        Cards = @(); Primary = 'Start the _game'; PrimaryDo = 'Do-HostAnyway'; Secondary = '_Cancel'; SecondaryDo = 'Do-HostBack'; WaitForSteam = $true; SteamAsk = $true; Task = 'Paused'
        Foot = 'A game that starts before Steam is ready runs without Steam, and so without the mods.' }
}
function Show-HostTrouble($what) {
    if ($what -eq 'game') {
        Show-View @{ Icon = 'warn'; Title = 'We couldn''t find the game folder'
            Body = "Show us where Project Zomboid is, then press $($S.HostVia) again. In Steam: right-click Project Zomboid, then Manage, then Browse local files. That folder is the one to pick."
            Cards = @(); Primary = '_Choose the game folder...'; PrimaryDo = 'Do-PickGame'; Secondary = '_Back'; SecondaryDo = 'Do-HostBack'; Task = 'Paused' }
    } elseif ($what -eq 'steam') {
        Show-View @{ Icon = 'warn'; Title = 'Open Steam first'
            Body = 'The game needs Steam, and Steam is closed. We couldn''t open it for you. Open Steam and log in. When you can see your Library there, press Try again.'
            Cards = @(); Primary = '_Try again'; PrimaryDo = 'Do-HostAgain'; Secondary = '_Back'; SecondaryDo = 'Do-HostBack'; Details = $true; Task = 'Paused' }
    } else {
        Show-View @{ Icon = 'warn'; Title = 'The mod loader isn''t in the game folder'
            Body = "The mods need ZombieBuddy's two files in the game folder (ZombieBuddy.jar and zbNative.dll), and at least one of them is missing. Press Repair and the setup puts them back. Then press $($S.HostVia) again."
            Cards = @(); Primary = '_Repair'; PrimaryDo = 'Start-Setup'; Secondary = '_Back'; SecondaryDo = 'Do-HostBack'; Details = $true; Task = 'Paused' }
    }
}
function Do-HostBack {
    if (-not $S.HostFrom) { Start-Check; return }
    if (@($S.HostFrom.Cards) -contains 'Desk') { [void](Get-DeskCards) }
    if (@($S.HostFrom.Cards) -contains 'Tests') { Load-Tests; Fill-Tests }
    Show-View $S.HostFrom
    Update-PlayButton
}
# "$null =" keeps whatever those screens hand back out of this function's answer.
function Get-HostGameDir {
    $gameDir = Get-GameDirNow
    if (-not $gameDir) { $null = Show-HostTrouble 'game'; return $null }
    $lacking = @('ZombieBuddy.jar', 'zbNative.dll' | Where-Object { -not (Test-Path -LiteralPath (Join-Path $gameDir $_)) })
    if ($lacking.Count -gt 0) {
        $null = Add-Detail ("$($S.HostVia): not in the game folder: " + ($lacking -join ', ') + "  ($gameDir)")
        $null = Show-HostTrouble 'loader'
        return $null
    }
    return $gameDir
}
# $S.HostFrom: the screen to go back to. $S.HostVia: the name of the button pressed, for the screens after it.
function Do-Host {
    if ($S.Demo -or $S.Proc) { return }
    $S.HostFrom = $S.View; $S.HostVia = 'Host a game'
    Start-HostAsk
}
function Do-HostAgain {
    if ($S.Demo -or $S.Proc) { return }
    Start-HostWay
}
function Start-HostWay {
    if (Test-GameRunning) { Do-HostBack; return }
    if (-not (Get-HostGameDir)) { return }
    $S.SteamOkCount = 0
    $steamState = Get-SteamState
    Write-AppLog "host: $($S.HostVia) was pressed, Steam is $steamState"
    if ($steamState -eq 'ready') { Start-HostGame; return }
    if ($steamState -eq 'open') {
        $S.SteamAskAt = (Get-Date).AddSeconds($HOST_STEAM_ASK_OPEN_SEC)
        Show-HostSteam $false
        return
    }
    $steamDir = Get-SteamPath
    $steamExe = $(if ($steamDir) { Join-Path $steamDir 'steam.exe' } else { '' })
    if ($steamExe -and (Test-Path -LiteralPath $steamExe)) {
        try {
            $null = Start-Program $steamExe $steamDir $null $null
            $S.SteamAskAt = (Get-Date).AddSeconds($HOST_STEAM_ASK_SEC)
            Write-AppLog 'host: Steam was closed, so it was started first'
            Show-HostSteam $true
            return
        } catch { Add-Detail ("$($S.HostVia): Steam is closed and couldn't be started: " + $_.Exception.Message) }
    } else { Add-Detail "$($S.HostVia): Steam is closed, and steam.exe was not found to start it" }
    Show-HostTrouble 'steam'
}
function Do-HostAnyway {
    if ($S.Demo -or $S.Proc) { return }
    if ((Get-SteamState) -eq 'closed') { Start-HostWay; return }
    Write-AppLog 'host: starting on the word of the person at the PC that Steam is ready'
    Start-HostGame
}
function Start-HostGame {
    if ($S.Demo -or $S.Proc) { return }
    if (Test-GameRunning) { Do-HostBack; return }
    $gameDir = Get-HostGameDir
    if (-not $gameDir) { return }
    $deskDir = $(if (Test-DeskOn) { $S.DeskDir } else { '' })
    $started = Start-GameForHosting $gameDir $S.HostVia $deskDir $(if ($S.DeskChecks) { @($S.DeskChecks.Skipped) } else { $null })
    $S.HostReaderWhy = $started.ReaderWhy
    $S.TestsStart = $started.TestsStart
    foreach ($line in @($started.Details)) { Add-Detail $line }
    if ($started.Problem) { Show-Problem 'The game couldn''t be started' ('Windows wouldn''t start Project Zomboid. ' + $started.Problem) 'Do-HostAgain'; return }
    Show-Hosting
}

# ---- the host desk on the start screen (host PC only): before you host, and your last game
function Test-DeskOn { return ($deskLoaded -and $S.IsHost -and [bool]$S.DeskDir) }
function Get-DeskCards {
    if ($S.DeskDemo) { $S.DeskChecks = $S.DeskDemo.Checks; Fill-Desk; Fill-GameReport $S.DeskDemo.Report; return @('Desk', 'GameReport') }
    if (-not (Test-DeskOn)) { return @() }
    Start-DeskJob
    Fill-Desk
    $S.DeskReport = Get-DeskLastReport $S.DeskDir
    Fill-GameReport $(if ($S.DeskReport) { $S.DeskReport.Report } else { $null })
    return @('Desk', 'GameReport')
}
function Start-DeskJob {
    if ($S.DeskJob) { return }
    $request = New-DeskRequest (Get-GameDirNow) $S.DeskDir $S.DeskSettings
    try { $S.DeskJob = Start-DeskCheck $deskFile $request }
    catch { $S.DeskChecks = @{ Rows = @(New-DeskRow 'warn' 'The checks before hosting could not start' "$($_.Exception.Message)"); Asks = @(); Skipped = @() } }
}
function Step-Desk {
    if ($S.DeskJob -and $S.DeskJob.Handle.IsCompleted) {
        $S.DeskChecks = Receive-DeskCheck $S.DeskJob
        $S.DeskJob = $null
        if (@($S.View.Cards) -contains 'Desk') { Fill-Desk }
    }
    if ($S.Tick % 20 -ne 0 -or @($S.View.Cards) -notcontains 'GameReport' -or -not (Test-DeskOn)) { return }
    $newestFile = Get-DeskLastReportFile $S.DeskDir
    if (-not $newestFile -or $newestFile -eq "$($S.DeskReport.File)") { return }
    $newest = Get-DeskLastReport $S.DeskDir
    if ($newest -and $newest.File -ne "$($S.DeskReport.File)") { $S.DeskReport = $newest; Fill-GameReport $newest.Report }
}
function Fill-Desk {
    $C.DeskList.Children.Clear()
    $C.DeskCopyBtn.Content = '_Copy this for Claude'
    if (-not $S.DeskChecks) {
        [void](Add-Row $C.DeskList 'busy' 'InfoFg' 'Checking the game and your mods...' 'This takes a few seconds. You can press Play or Host a game already.' $null)
        Set-Show $C.DeskCopyBtn $false
        return
    }
    foreach ($row in @($S.DeskChecks.Rows)) { [void](Add-Row $C.DeskList $row.Glyph $row.Brush $row.Text $row.Sub $null) }
    Set-Show $C.DeskCopyBtn (@($S.DeskChecks.Asks).Count -gt 0)
}
function Fill-GameReport($report) {
    $C.GameReportList.Children.Clear()
    $C.GameReportCopyBtn.Content = 'Copy the _report for Claude'
    if (-not $report) {
        [void](Add-Row $C.GameReportList 'info' 'InfoFg' 'No game report yet' 'The next game you start here, with Play or Host a game, gets one when you quit.' $null)
        Set-Show $C.GameReportCopyBtn $false
        return
    }
    foreach ($row in @(Get-DeskGameRows $report)) { [void](Add-Row $C.GameReportList $row.Glyph $row.Brush $row.Text $row.Sub $null) }
    Set-Show $C.GameReportCopyBtn $true
}
function Do-DeskCopy {
    if (-not $S.DeskChecks) { return }
    try { [System.Windows.Clipboard]::SetText((Get-DeskChecksText $S.DeskChecks)); $C.DeskCopyBtn.Content = 'Copied. Paste it in a message to Claude' }
    catch { $C.DeskCopyBtn.Content = 'Couldn''t copy. Try again' }
}
function Do-GameReportCopy {
    $report = $(if ($S.DeskDemo) { $S.DeskDemo.Report } elseif ($S.DeskReport) { $S.DeskReport.Report } else { $null })
    if (-not $report) { return }
    $reportFile = $(if ($S.DeskReport) { $S.DeskReport.File } else { '' })
    try { [System.Windows.Clipboard]::SetText(((Get-DeskReportText $report $reportFile) -join "`r`n")); $C.GameReportCopyBtn.Content = 'Copied. Paste it in a message to Claude' }
    catch { $C.GameReportCopyBtn.Content = 'Couldn''t copy. Try again' }
}

# ---- tests that start with the game: the screens (host PC only)
function Load-Tests {
    if ($S.Demo) { return }
    $S.Tests = @()
    if (-not $S.IsHost) { return }
    try {
        $gameNow = Get-GameDirNow
        $S.Tests = @(Get-Tests $gameNow '00000000-000000' ([bool]$gameNow))
    } catch { Write-AppLog ("tests: the tests could not be looked up: " + $_.Exception.Message) }
}
function Test-TestsCard { return (@($S.Tests | Where-Object { ('on', 'new', 'off', 'stopped') -contains $_.State }).Count -gt 0) }
function Get-TestDayText($untilText) {
    try { return ([DateTime]::ParseExact("$untilText", 'yyyy-MM-dd', [Globalization.CultureInfo]::InvariantCulture)).ToString('MMMM d', [Globalization.CultureInfo]::InvariantCulture) } catch { return "$untilText" }
}
function Fill-Tests {
    $C.TestsList.Children.Clear()
    $offCount = 0
    foreach ($one in @($S.Tests)) {
        $asked = "Asked for by: $($one.From)."
        $lastDay = Get-TestDayText $one.UntilText
        if ($one.State -eq 'on') {
            $togo = [int]$one.Sessions - [int]$one.Counted
            if ($one.Sessions -gt 0 -and $togo -eq 1) { $howLong = "It needs one more play session, by $lastDay at the latest." }
            elseif ($one.Sessions -gt 0) { $howLong = "It needs $togo more play sessions, by $lastDay at the latest." }
            else { $howLong = "It runs with every play session until $lastDay." }
            [void](Add-Row $C.TestsList 'ok' 'OkFg' $one.Title "$asked $howLong" $null)
        } elseif ($one.State -eq 'new') {
            [void](Add-Row $C.TestsList 'info' 'InfoFg' "New: $($one.Title)" "$asked You are asked about it once, the next time you press Play or Host a game." $null)
        } elseif ($one.State -eq 'stopped') {
            [void](Add-Row $C.TestsList 'warn' 'WarnFg' "$($one.Title) was switched off" 'The game closed right after a start with this test, so it no longer starts with the game. You can switch it on again under Choose tests.' $null)
        } elseif ($one.State -eq 'off') { $offCount++ }
    }
    if ($offCount -gt 0) {
        $offText = New-Text $(if ($offCount -eq 1) { 'One test is switched off.' } else { "$offCount tests are switched off." }) 14 'Muted' $null
        $offText.Margin = '0,0,0,8'
        [void]$C.TestsList.Children.Add($offText)
    }
}
function Fill-TestsPick {
    $C.TestsPickList.Children.Clear()
    $notRunning = @()
    foreach ($one in @($S.Tests)) {
        if (('on', 'new', 'off', 'stopped') -notcontains $one.State) {
            $whyNot = switch ($one.State) { 'done' { 'finished' } 'ended' { "its last day was $(Get-TestDayText $one.UntilText)" } 'author-off' { 'switched off by whoever asked for it' } default { 'its file has a mistake' } }
            $notRunning += "$($one.Title) ($whyNot)"
            continue
        }
        $more = "$($one.What) Asked for by: $($one.From). Its last day is $(Get-TestDayText $one.UntilText)."
        if ($one.ChangesGame -or $one.ChangesServer) { $more += ' It also changes how the game runs while it is on.' }
        if ($one.State -eq 'stopped') { $more = 'The app switched it off, because the game closed right after a start with it. Tick it to let it start with the game again. ' + $more }
        elseif ($one.State -eq 'new') { $more = 'New. ' + $more }
        $box = New-Object System.Windows.Controls.CheckBox
        $box.Margin = '0,2,0,16'
        $box.Tag = "$($one.Id)"
        $box.IsChecked = ($one.State -eq 'on')
        $panel = New-Object System.Windows.Controls.StackPanel
        [void]$panel.Children.Add((New-Text $one.Title $null $null $null))
        $moreText = New-Text $more 14 'Muted' $null
        $moreText.Margin = '0,2,0,0'
        [void]$panel.Children.Add($moreText)
        $box.Content = $panel
        [System.Windows.Automation.AutomationProperties]::SetName($box, "$($one.Title)")
        [System.Windows.Automation.AutomationProperties]::SetHelpText($box, $more)
        # Checked/Unchecked, not Click: a screen reader flips a tick box without a click. Added after IsChecked is
        # set, so setting it here stays silent.
        $box.Add_Checked({ param($src, $ev) try { Do-TestToggle $src } catch { Write-AppLog ("tests: a tick in the list of tests could not be kept: " + $_.Exception.Message) } })
        $box.Add_Unchecked({ param($src, $ev) try { Do-TestToggle $src } catch { Write-AppLog ("tests: a tick in the list of tests could not be kept: " + $_.Exception.Message) } })
        [void]$C.TestsPickList.Children.Add($box)
    }
    if ($notRunning.Count -gt 0) {
        $restText = New-Text ('Not running: ' + ($notRunning -join ', ') + '.') 14 'Muted' $null
        $restText.Margin = '0,0,0,12'
        [void]$C.TestsPickList.Children.Add($restText)
    }
}
function Do-TestToggle($box) {
    if ($S.Demo) { return }
    $ticked = [bool]$box.IsChecked
    foreach ($one in @($S.Tests)) {
        if ("$($one.Id)" -ne "$($box.Tag)") { continue }
        if (($one.State -eq 'on') -eq $ticked) { continue }
        Set-TestAnswer $one.Id $one.Sha $ticked
        $one.State = $(if ($ticked) { 'on' } else { 'off' })
        Write-AppLog ("tests: $($one.Id) was switched " + $(if ($ticked) { 'on' } else { 'off' }) + ' in the list of tests')
    }
}
function Do-TestsAskBox {
    if ($S.Demo) { return }
    $answers = Load-TestAnswers
    $asks = [bool]$C.TestsAskBox.IsChecked
    if ([bool]$answers.ask -eq $asks) { return }
    $answers.ask = $asks
    Save-TestAnswers $answers
    Write-AppLog ('tests: asking before a new test runs for the first time was switched ' + $(if ($asks) { 'on' } else { 'off' }))
}
function Show-Tests {
    Load-Tests
    Fill-TestsPick
    $C.TestsAskBox.IsChecked = $(if ($S.Demo) { $true } else { [bool](Load-TestAnswers).ask })
    Show-View @{ Icon = 'settings'; Title = 'Tests that start with the game'
        Body = 'A test is a recording that runs beside the game while you play, so that a problem can be looked into afterwards. Tick the ones that may start with the game. Each one stops by itself when you quit the game.'
        Cards = @('TestsPick'); Primary = '_Back'; PrimaryDo = 'Do-Back'; Overlay = $true }
}
function Add-TestDetails($one) {
    Add-Detail ''
    Add-Detail ("Test ""$($one.Title)"" (file $($one.File)), asked for by: $($one.From). Its last day is $($one.UntilText)" + $(if ($one.Sessions -gt 0) { ", and it wants $($one.Sessions) play session(s)." } else { '.' }))
    foreach ($javaOption in @($one.GameOptions)) { Add-Detail "  adds to the game's Java: $javaOption" }
    foreach ($javaOption in @($one.ServerOptions)) { Add-Detail "  adds to the Java of a server you host: $javaOption" }
    foreach ($folder in @($one.Folders)) { Add-Detail "  makes the folder: $folder" }
    foreach ($step in @($one.Steps)) {
        $moment = switch ($step.When) { 'start' { 'when the game starts' } 'in-world' { 'once you are in the world' } default { 'when the game has ended' } }
        if ($step.AfterSec -gt 0) { $moment += " (after $([math]::Round($step.AfterSec / 60, 1)) min)" }
        Add-Detail ("  runs $moment" + $(if ($step.UntilExit) { ', until you quit the game' } else { '' }) + ": $($step.Run) " + (@($step.Words) -join ' '))
    }
}
function Show-TestsAsk {
    $asked = @($S.TestsAsked)
    $single = ($asked.Count -eq 1)
    $C.NotesList.Children.Clear()
    $C.NotesTitle.Text = $(if ($single) { 'The new test' } else { 'The new tests' })
    foreach ($one in $asked) {
        [void](Add-Row $C.NotesList 'info' 'InfoFg' $one.Title "$($one.What) Asked for by: $($one.From). Its last day is $(Get-TestDayText $one.UntilText)." 'SemiBold')
        if ($one.ChangesGame -or $one.ChangesServer) {
            [void](Add-Row $C.NotesList 'warn' 'WarnFg' "$($one.Title) also changes how the game runs" 'It does more than record: while it is on, it changes settings of the Java that runs the game or your server. Show details lists them.' $null)
        }
        Add-TestDetails $one
    }
    Show-View @{ Icon = 'help'; Title = $(if ($single) { 'Start the new test with the game?' } else { "Start the $($asked.Count) new tests with the game?" })
        Body = 'A test is a recording that runs beside the game while you play, so that a problem can be looked into afterwards. It starts with the game and stops by itself when you quit the game.'
        Cards = @('Notes'); Primary = $(if ($single) { '_Yes, start it too' } else { '_Yes, start them too' }); PrimaryDo = 'Do-TestsYes'
        Secondary = $(if ($single) { '_Not this one' } else { '_Not these' }); SecondaryDo = 'Do-TestsNo'; Details = $true; Task = 'Paused'
        Foot = 'The game starts either way. You are asked once for each new test. Later you can switch a test on or off under Choose tests.' }
}
function Save-AskedTests($yes) {
    foreach ($one in @($S.TestsAsked)) {
        Set-TestAnswer $one.Id $one.Sha $yes
        Write-AppLog ("tests: $($one.Id) is new, and the person at the PC said " + $(if ($yes) { 'yes' } else { 'no' }) + ' to it')
    }
    $S.TestsAsked = @()
}
function Do-TestsYes { if ($S.Demo -or $S.Proc) { return }; Save-AskedTests $true; Start-HostWay }
function Do-TestsNo { if ($S.Demo -or $S.Proc) { return }; Save-AskedTests $false; Start-HostWay }
function Start-HostAsk {
    if (-not (Test-GameRunning)) {
        Load-Tests
        $S.TestsAsked = @($S.Tests | Where-Object { $_.State -eq 'new' })
        if ($S.TestsAsked.Count -gt 0) {
            Write-AppLog "host: $($S.HostVia) was pressed, and $($S.TestsAsked.Count) new test(s) ask first"
            Show-TestsAsk
            return
        }
    }
    Start-HostWay
}
function Get-DemoTests {
    $recorder = @{ Number = 1; When = 'in-world'; AfterSec = 60; UntilExit = $true; Run = 'D:\Tests\Record-Fps.ps1'; Words = @() }
    $snapshot = @{ Number = 1; When = 'start'; AfterSec = 0; UntilExit = $false; Run = 'D:\Tests\Memory-Check.ps1'; Words = @() }
    $none = @{ Sha = 'preview'; Sessions = 0; Counted = 0; ChangesGame = $false; ChangesServer = $false; GameOptions = @(); ServerOptions = @(); Folders = @(); Steps = @(); Left = '' }
    $made = @(
        @{ Id = 'fps-recording'; State = 'on'; Title = 'Fps recording'; From = 'Raise fps without losing graphics quality'; UntilText = '2026-12-27'; Sessions = 1; Steps = @($recorder)
           What = 'One minute after you are in the world, saves the game''s fps numbers every 10 seconds until you quit. Drive, visit a town and open the map twice.' },
        @{ Id = 'java-memory-log'; State = 'new'; Title = 'Java memory log'; From = 'Java memory and garbage collection'; UntilText = '2026-12-31'; Sessions = 2; Steps = @($snapshot)
           GameOptions = @('-Xlog:gc:file=gclogs/client-%p.log'); ServerOptions = @('-Xlog:gc:file=gclogs/server-%p.log'); Folders = @('C:\Program Files (x86)\Steam\steamapps\common\ProjectZomboid\gclogs')
           What = 'Writes down when Java tidies its memory in the game and, if you host, in the server. Only records; changes nothing in the game.' },
        @{ Id = 'newer-memory-cleaner'; State = 'new'; Title = 'Newer memory cleaner'; From = 'Java memory and garbage collection'; UntilText = '2026-12-31'; Sessions = 1; ChangesGame = $true
           GameOptions = @('-XX:ShenandoahGCMode=generational'); What = 'Runs the game with a newer way of tidying Java''s memory, to see whether the short freezes get rarer.' },
        @{ Id = 'tick-recording'; State = 'stopped'; Title = 'Tick recording'; From = 'Speed up the game''s ticks'; UntilText = '2026-12-24'; GameOptions = @('-XX:StartFlightRecording=settings=profile'); What = 'Records for 40 minutes what the game spends its time on.' },
        @{ Id = 'server-log'; State = 'off'; Title = 'Server network log'; From = 'Hosted server and network'; UntilText = '2026-12-20'; Steps = @($snapshot); What = 'Counts what your server sends to each friend while you host.' },
        @{ Id = 'texture-count'; State = 'done'; Title = 'Texture cache count'; From = 'Raise fps without losing graphics quality'; UntilText = '2026-12-20'; Sessions = 1; Counted = 1; Steps = @($snapshot); What = 'Counts how often a texture is found in the cache.' }
    )
    foreach ($one in $made) {
        foreach ($name in @($none.Keys)) { if (-not $one.ContainsKey($name)) { $one[$name] = $none[$name] } }
        $one.File = $one.Id + '.json'
    }
    return $made
}

# ---- talking to GitHub
# WebClient's async calls do DNS, proxy detection and the connect on the calling thread, which is this window's.
function Start-Web($url, $toFile, $then, $timeoutSec) {
    $wc = New-Object Net.WebClient
    $wc.Encoding = [Text.Encoding]::UTF8
    $wc.Headers['Cache-Control'] = 'no-cache'
    $wc.Headers['User-Agent'] = 'RVFriendsApp'
    $task = if ($toFile) { $wc.DownloadFileTaskAsync($url, $toFile) } else { $wc.DownloadStringTaskAsync($url) }
    [void]$S.Jobs.Add(@{ Wc = $wc; Task = $task; Then = $then; Until = (Get-Date).AddSeconds($timeoutSec); Patience = $timeoutSec; File = $toFile; Size = 0 })
}
function Step-Web {
    foreach ($j in @($S.Jobs)) {
        if ($j.Getter) { Step-Getter $j; continue }
        if ($j.At) { if ((Get-Date) -ge $j.At) { $S.Jobs.Remove($j); & $j.Then }; continue }
        if (-not $j.Task.IsCompleted) {
            if ($j.File -and (Test-Path -LiteralPath $j.File)) {
                $size = (Get-Item -LiteralPath $j.File).Length
                if ($size -ne $j.Size) { $j.Size = $size; $j.Until = (Get-Date).AddSeconds($j.Patience) }
            }
            if ((Get-Date) -gt $j.Until) { $j.StoodStill = $true; try { $j.Wc.CancelAsync() } catch {}; $j.Until = (Get-Date).AddSeconds(30) }
            continue
        }
        $S.Jobs.Remove($j)
        $result = $null; $err = ''
        if ($j.Task.IsFaulted -or $j.Task.IsCanceled) {
            $err = 'timed out'
            if ($j.StoodStill) { $err = "nothing came for $($j.Patience) seconds" }
            elseif ($j.Task.Exception) { $x = $j.Task.Exception; while ($x.InnerException) { $x = $x.InnerException }; $err = $x.Message }
        } elseif ($j.File) { $result = $true } else { $result = $j.Task.Result }
        try { $j.Wc.Dispose() } catch {}
        & $j.Then $result $err
    }
}
function Test-OldHelper {
    # A setup helper from a window that was closed mid-way may still be running.
    $f = Join-Path $base 'setup.pid'
    if (-not (Test-Path -LiteralPath $f)) { return $false }
    $saved = @((Read-Text $f) -split '\|')
    $id = 0; $began = [long]0
    if ($saved.Count -eq 2 -and [int]::TryParse($saved[0], [ref]$id) -and [long]::TryParse($saved[1], [ref]$began)) {
        try { if ((Get-Process -Id $id -ErrorAction Stop).StartTime.ToFileTimeUtc() -eq $began) { return $true } } catch {}
    }
    Remove-Item -LiteralPath $f -Force -ErrorAction SilentlyContinue
    return $false
}
function Show-HelperWait($then) {
    Show-View @{ Icon = 'busy'; Title = 'Finishing up from last time...'; Body = 'The setup you closed earlier is still finishing in the background. This carries on by itself when it is done.'; Cards = @(); WaitForHelper = $true; Then = $then; Busy = $true }
}
function Start-Check {
    if ($S.Demo -or $S.Proc -or $S.Jobs.Count -gt 0) { return }
    $S.UndoAfterDownload = $false
    if (Test-OldHelper) { Show-HelperWait 'Start-Check'; return }
    if (-not ($S.View -and $S.View.Checking)) { Show-Checking }
    if (-not $window.IsVisible) { $S.CheckAtShow = $true; return }
    $S.VersionTries = 0; $S.AskedSince = Get-Date
    Ask-Version
}
function Ask-Version {
    $S.VersionTries++
    Start-Web ("$RAW_URL/version.txt?t=" + [DateTime]::UtcNow.Ticks) $null 'On-Version' 25
}
function On-Version($text, $err) {
    if ($S.Proc) { return }
    $remote = "$text".Trim()
    $S.Local = Get-LocalVersion; Set-VersionText
    if (-not (Test-Version $remote)) {
        $S.Remote = ''
        Add-Detail "Couldn't reach GitHub (try $($S.VersionTries)): $err"
        Write-AppLog ("check: no version came from GitHub (try $($S.VersionTries)): " + (Get-PlainText $err 200))
        if ($S.VersionTries -lt 3 -and ((Get-Date) - $S.AskedSince).TotalSeconds -lt 15) {
            [void]$S.Jobs.Add(@{ At = (Get-Date).AddSeconds(3); Then = 'Ask-Version' })
            return
        }
        Show-Offline
        return
    }
    $S.Remote = $remote
    $installed = Get-InstalledVersion
    Write-AppLog "check: GitHub has version $remote; on this PC: downloaded $(if ($S.Local) { $S.Local } else { 'none' }), set up $(if ($installed) { $installed } else { 'none' })"
    $haveSetup = Test-Path -LiteralPath (Join-Path $app 'installer\RVFriendsAllInOne.ps1')
    if ($Continue -and $haveSetup -and $S.Local -eq $remote) { $script:Continue = $false; Start-Setup; return }
    if (-not $installed) { Show-Welcome; return }
    if ($S.Local -ne $remote -or -not $haveSetup) {
        Start-Web ("$RAW_URL/CHANGES.txt?t=" + [DateTime]::UtcNow.Ticks) $null 'On-Changes' 25
        return
    }
    Start-Setup
}
function On-Changes($text, $err) {
    if ($S.Proc) { return }
    $S.Changes = @(Read-Changes $text $S.Local)
    Show-UpdateReady
}
function Do-Install {
    if ($S.Demo) { return }
    try { [IO.File]::WriteAllText((Join-Path $base 'approve-java.txt'), $(if ($C.ApproveBox.IsChecked) { 'yes' } else { 'no' }), $utf8NoBom) } catch {}
    $haveSetup = Test-Path -LiteralPath (Join-Path $app 'installer\RVFriendsAllInOne.ps1')
    if ($haveSetup -and $S.Local -eq $S.Remote) { Start-Setup } else { Start-Download }
}
function Do-Update { if ($S.Demo) { return }; Start-Download }
function Start-Download {
    $S.Notes.Clear(); $S.Lines.Clear()
    Reset-Steps $true
    Show-Working 'Getting the latest setup...' 'Downloading the newest mod list and fixes from Trevor''s page.'
    Enter-Step 'get'
    if ($AutoTest) { Start-Getter } else { Start-Web ("$RAW_URL/version.txt?t=" + [DateTime]::UtcNow.Ticks) $null 'On-NewestVersion' 25 }
}
function On-NewestVersion($text, $err) {
    $newest = "$text".Trim()
    if (Test-Version $newest) { $S.Remote = $newest } else { Write-AppLog ('update: no version came from GitHub: ' + (Get-PlainText $err 200)) }
    Start-Getter
}
function Start-Getter {
    $getter = Join-Path $app 'installer\GetChanges.ps1'
    if (-not $S.Remote -or -not (Test-Path -LiteralPath $getter)) { Start-WholeDownload; return }
    $psi = New-Object Diagnostics.ProcessStartInfo
    $psi.FileName = $psExe; $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true; $psi.WorkingDirectory = $base
    $psi.Arguments = '-NoProfile -ExecutionPolicy Bypass -File "{0}" -Base "{1}" -Version "{2}"' -f $getter, $base.TrimEnd('\'), $S.Remote
    Remove-Item -LiteralPath (Join-Path $base 'get-changes.txt') -Force -ErrorAction SilentlyContinue
    try { [void]$S.Jobs.Add(@{ Getter = [Diagnostics.Process]::Start($psi) }) }
    catch { Add-Detail "Couldn't look for the changes: $($_.Exception.Message)"; Start-WholeDownload }
}
function Step-Getter($job) {
    $ended = $job.Getter.HasExited
    $told = @((Read-Shared (Join-Path $base 'get-changes.txt')).Trim() -split '\|', 4)
    if (-not $ended) {
        if ($told[0] -eq 'get' -and $told.Count -eq 4) { Set-Bar ([double]$told[1]) ([double]$told[2]) $told[3] '' }
        return
    }
    $code = $job.Getter.ExitCode
    $S.Jobs.Remove($job); $job.Getter.Dispose()
    $why = $told[-1]
    if ($code -eq 0 -and $told[0] -eq 'done') { Add-Detail "Downloaded only what changed: $why"; Write-AppLog "update: downloaded only what changed: $why"; Use-NewSetup (Join-Path $base 'download\new'); return }
    Write-AppLog "update: could not get only what changed (code $code): $why"
    if ($code -eq 2) { Show-DownloadProblem $why; return }
    Add-Detail "Taking the whole download: $why"
    Start-WholeDownload
}
function Start-WholeDownload {
    $S.WholeTries = 0
    Try-WholeDownload
}
function Try-WholeDownload {
    $S.WholeTries++
    Set-Bar -1 0 'Getting the latest setup...' ''
    $zipFile = Join-Path $base 'download.zip'
    if (Test-Path -LiteralPath $zipFile) { Remove-Item -LiteralPath $zipFile -Force }
    Write-AppLog "update: the whole download starts (try $($S.WholeTries))"
    Start-Web $ZIP_URL $zipFile 'On-Download' 30
}
function Stop-WholeDownload($why) {
    Remove-Item -LiteralPath (Join-Path $base 'download.zip') -Force -ErrorAction SilentlyContinue
    if ($S.WholeTries -ge 3) { Show-DownloadProblem $why; return }
    Add-Detail "The whole download didn't get through, so it starts again: $why"
    Write-AppLog "update: the whole download didn't get through (try $($S.WholeTries)): $why"
    [void]$S.Jobs.Add(@{ At = (Get-Date).AddSeconds(4); Then = 'Try-WholeDownload' })
}
function Show-DownloadProblem($why) {
    Add-Detail "Download problem: $why"
    Set-StepState 'get' 'error'
    Show-Problem 'Couldn''t get the update' ("We couldn't download the latest setup from Trevor's page. $why Check your internet connection and try again.") 'Start-Download'
}
function On-Download($ok, $err) {
    $zipFile = Join-Path $base 'download.zip'; $tmp = Join-Path $base 'download'
    if (-not $ok) { Stop-WholeDownload "The download didn't work ($err)."; return }
    try {
        Write-AppLog "update: the whole download is here, $((Get-Item -LiteralPath $zipFile -ErrorAction Stop).Length) bytes"
        if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Recurse -Force }
        [IO.Compression.ZipFile]::ExtractToDirectory($zipFile, $tmp)
        $top = @(Get-ChildItem -LiteralPath $tmp -Directory) | Select-Object -First 1
        if (-not $top) { throw "The download didn't contain the setup." }
    } catch {
        Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
        Stop-WholeDownload $_.Exception.Message
        return
    }
    Use-NewSetup $top.FullName
}
function Use-NewSetup($fresh) {
    $zipFile = Join-Path $base 'download.zip'; $tmp = Join-Path $base 'download'
    try {
        if (-not (Test-Path -LiteralPath (Join-Path $fresh 'installer\RVFriendsAllInOne.ps1')) -or -not (Test-Version (Read-Text (Join-Path $fresh 'version.txt')))) { throw "The download didn't contain the setup." }
        $old = Join-Path $base 'app.old'
        if (Test-Path -LiteralPath $old) { Remove-Item -LiteralPath $old -Recurse -Force }
        if (Test-Path -LiteralPath $app) { Rename-Item -LiteralPath $app -NewName 'app.old' }
        try { Move-Item -LiteralPath $fresh -Destination $app }
        catch { if ((Test-Path -LiteralPath $old) -and -not (Test-Path -LiteralPath $app)) { Rename-Item -LiteralPath $old -NewName 'app' }; throw }
        Remove-Item -LiteralPath $old -Recurse -Force -ErrorAction SilentlyContinue
    } catch {
        if ($fresh -ne (Join-Path $tmp 'new')) { Remove-Item -LiteralPath $zipFile, $tmp -Recurse -Force -ErrorAction SilentlyContinue }
        Show-DownloadProblem $_.Exception.Message
        return
    }
    Remove-Item -LiteralPath $zipFile, $tmp -Recurse -Force -ErrorAction SilentlyContinue
    $S.Local = Get-LocalVersion; Set-VersionText
    Add-Detail "Downloaded version $($S.Local)"
    # The shortcuts start the copy in the RVFriends folder: a newer app file from the download replaces it here.
    $restart = $false
    try {
        $newApp = Join-Path $app 'gui\RVFriendsApp.ps1'; $newIco = Join-Path $app 'gui\rvfriends.ico'
        if (Test-Path -LiteralPath $newIco) { Copy-Item -LiteralPath $newIco -Destination $icoHome -Force }
        if ((Test-Path -LiteralPath $newApp) -and (Test-Path -LiteralPath $selfHome)) {
            if ((Get-FileHash -LiteralPath $newApp).Hash -ne (Get-FileHash -LiteralPath $selfHome).Hash) {
                $parseTokens = $null; $parseErrors = $null
                [void][Management.Automation.Language.Parser]::ParseFile($newApp, [ref]$parseTokens, [ref]$parseErrors)
                if ($parseErrors -or "$(Get-Content -LiteralPath $newApp -TotalCount 1)" -notlike '# RV Friends app*') { throw 'the app file in the download is not a working copy, so the one on this PC stays as it is' }
                Copy-Item -LiteralPath $newApp -Destination ($selfHome + '.new') -Force
                [IO.File]::Replace(($selfHome + '.new'), $selfHome, [NullString]::Value)
                $restart = (Test-AtHome)
            }
        }
    } catch { Add-Detail ("Couldn't refresh the app file: " + $_.Exception.Message); Write-AppLog ("update: couldn't refresh the app file: " + $_.Exception.Message) }
    if ((Test-HostPc) -and (Test-AtHome) -and (Update-DeskFile)) { $restart = $true }
    if ($restart -and -not $S.UndoAfterDownload) {
        Add-Detail 'The app was updated too; restarting it.'
        $S.Closing = $true
        try { if ($mutex) { $mutex.ReleaseMutex(); $mutex.Dispose(); $script:mutex = $null } } catch {}
        Start-Self '-Continue'
        $window.Close()
        return
    }
    if ($S.UndoAfterDownload) { $S.UndoAfterDownload = $false; Start-Setup -UndoMode } else { Start-Setup }
}

# ---- running the setup helper
function Start-Setup([switch]$UndoMode) {
    if ($S.Demo -or $S.Proc) { return }
    if (Test-OldHelper) { Show-HelperWait $(if ($UndoMode) { 'Do-UndoNow' } else { 'Start-Setup' }); return }
    $installer = Join-Path $app 'installer\RVFriendsAllInOne.ps1'
    if (-not (Test-Path -LiteralPath $installer)) { $S.UndoAfterDownload = [bool]$UndoMode; Start-Download; return }
    $S.Mode = $(if ($UndoMode) { 'undo' } else { 'setup' })
    $S.Fail = ''; $S.Need = ''; $S.ProgDone = -1; $S.ProgTotal = 0; $S.LogPos = 0; $S.SaidPart = 0
    $S.Notes.Clear()
    $keepGet = ($S.Steps.ContainsKey('get') -and $S.Steps['get'].State -eq 'now')
    if (-not $keepGet) { $S.Lines.Clear(); $C.DetailsBox.Clear() }
    try {
        [IO.File]::WriteAllText($S.Log, '', $utf8NoBom)
        if (Test-Path -LiteralPath $S.StopFile) { Remove-Item -LiteralPath $S.StopFile -Force }
    } catch {}
    $a = '-NoProfile -ExecutionPolicy Bypass -File "{0}" -FromUpdater -Gui -LogFile "{1}" -StopFile "{2}"' -f $installer, $S.Log, $S.StopFile
    if ($UndoMode) { $a += ' -Undo' }
    else {
        $ans = Read-Text (Join-Path $base 'approve-java.txt')
        $a += $(if ($ans -match '^(?i)n') { ' -ApproveJava no' } else { ' -ApproveJava yes' })
    }
    $gd = "$($S.Settings.gameDir)".TrimEnd('\')
    if (Test-GameDir $gd) { $a += ' -GameDir "{0}"' -f $gd }
    $psi = New-Object Diagnostics.ProcessStartInfo
    $psi.FileName = $psExe; $psi.Arguments = $a; $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true; $psi.WorkingDirectory = $base
    if ($UndoMode) {
        $C.StepsList.Children.Clear(); $S.Steps = @{}; $S.StepOrder = @(); $S.Step = ''
        Show-Working 'Putting everything back...' 'Restoring the files the setup changed, from its backups.'
        Set-Bar -1 0 'Restoring files...' ''
    } else {
        if ($keepGet) { Set-StepState 'get' 'done' '' } else { Reset-Steps $false }
        $first = -not (Get-InstalledVersion)
        if ($first) { Show-Working 'Setting things up...' "You can keep using your PC. The long part is Steam downloading the mods (about $MODS_GB GB the first time)." }
        else { Show-Working 'Checking your setup...' 'Making sure your mods and fixes are in place and up to date. This usually takes under a minute.' }
        Set-Bar -1 0 'Starting...' ''
    }
    try { $S.Proc = [Diagnostics.Process]::Start($psi) }
    catch { $S.Proc = $null; Add-Detail ("Couldn't start the setup: " + $_.Exception.Message); Show-Problem 'The setup couldn''t start' ('Windows wouldn''t start the setup helper. ' + $_.Exception.Message) 'Start-Setup'; return }
    $S.WorkStart = [DateTime]::UtcNow
    try { [IO.File]::WriteAllText((Join-Path $base 'setup.pid'), "$($S.Proc.Id)|$($S.Proc.StartTime.ToFileTimeUtc())", $utf8NoBom) } catch {}
}
function Read-SetupLog {
    if (-not (Test-Path -LiteralPath $S.Log)) { return }
    $text = ''
    try {
        $fs = New-Object IO.FileStream($S.Log, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
        try {
            if ($fs.Length -le $S.LogPos) { return }
            [void]$fs.Seek($S.LogPos, 'Begin')
            $buf = New-Object byte[] ($fs.Length - $S.LogPos)
            $n = $fs.Read($buf, 0, $buf.Length)
            if ($n -le 0) { return }
            # Whole lines only (the helper ends every message with a line break): no half line, no split character.
            $end = [Array]::LastIndexOf($buf, [byte]10, $n - 1)
            if ($end -lt 0) { return }
            $S.LogPos += ($end + 1)
            $text = [Text.Encoding]::UTF8.GetString($buf, 0, $end + 1)
        } finally { $fs.Dispose() }
    } catch { return }
    foreach ($part in ($text -split "\r?\n")) { if ($part) { Read-SetupLine $part } }
}
function Read-SetupLine($line) {
    $i = $line.IndexOf('|'); if ($i -lt 1) { Add-Detail $line; return }
    $tag = $line.Substring(0, $i); $rest = $line.Substring($i + 1)
    switch ($tag) {
        'STEP' {
            $j = $rest.IndexOf('|'); $key = $(if ($j -ge 0) { $rest.Substring(0, $j) } else { '' }); $title = $(if ($j -ge 0) { $rest.Substring($j + 1) } else { $rest })
            Add-Detail ''; Add-Detail $title
            if ($key) { Enter-Step $key }
        }
        'OK'   { Add-Detail "  [OK] $rest" }
        'INFO' { Add-Detail "  $($rest.Trim())" }
        'WARN' { Add-Detail "  [!]  $rest"; if (-not $S.Notes.Contains($rest)) { [void]$S.Notes.Add($rest) } }
        'FAIL' { Add-Detail "  [X]  $rest"; $S.Fail = $rest }
        'NEED' { $S.Need = $rest }
        'DONE' { }
        'FACT' {
            $j = $rest.IndexOf('|'); if ($j -gt 0) { $S.Facts[$rest.Substring(0, $j)] = $rest.Substring($j + 1) }
            $models = $rest -split '\|', 4
            if ($models[0] -eq 'models' -and $models.Count -eq 4 -and $S.Step -eq 'mods') {
                if ([double]$models[2] -gt 0) { Set-Bar ([double]$models[1]) ([double]$models[2]) $models[3] 'These are the 3D models of our own mods. They come once; after that only what changed.'; Offer-FinishLater }
                else { Set-Bar -1 0 'Putting our own mods in place...' '' }
            }
        }
        'PROGRESS' {
            $nums = $rest -split '\|'
            if ($nums.Count -ge 2) {
                $S.ProgDone = [int]$nums[0]; $S.ProgTotal = [int]$nums[1]
                if ($S.Step -eq 'mods') {
                    $part = [int][math]::Floor(4 * $S.ProgDone / [math]::Max(1, $S.ProgTotal))
                    if ($S.ProgDone -ge $S.ProgTotal) { Set-Bar $S.ProgDone $S.ProgTotal "All $($S.ProgTotal) mods are downloaded and up to date" '' }
                    else {
                        Set-Bar $S.ProgDone $S.ProgTotal "Downloaded $($S.ProgDone) of $($S.ProgTotal) mods" 'Steam is downloading the rest. You can watch the speed in Steam under Downloads. Big mods can sit on one number for a while.'
                        Offer-FinishLater
                    }
                    # Screen readers hear the count at each quarter, not at every single mod.
                    if ($part -gt $S.SaidPart) { $S.SaidPart = $part; Say-Aloud $C.BarText }
                }
            }
        }
        default { Add-Detail $line }
    }
    if ($tag -eq 'STEP' -and $S.MainView -and $S.MainView.SecondaryDo -eq 'Do-FinishLater' -and $S.Step -ne 'mods') {
        $S.MainView.Secondary = $null; $S.MainView.SecondaryDo = $null
        if ([object]::ReferenceEquals($S.View, $S.MainView)) { Set-Show $C.SecondaryBtn $false }
    }
}
function Offer-FinishLater {
    if (-not $S.MainView -or $S.MainView.Secondary) { return }
    $S.MainView.Secondary = '_Finish later'; $S.MainView.SecondaryDo = 'Do-FinishLater'
    if ([object]::ReferenceEquals($S.View, $S.MainView)) { $C.SecondaryBtn.Content = '_Finish later'; $C.SecondaryBtn.IsEnabled = $true; Set-Show $C.SecondaryBtn $true }
}
function Do-FinishLater {
    try { [IO.File]::WriteAllText($S.StopFile, 'stop', $utf8NoBom) } catch {}
    $C.SecondaryBtn.IsEnabled = $false
    Set-Bar -1 0 'Stopping the wait...' 'Finishing the steps that can be done now. Steam keeps downloading by itself.'
}
function Step-Setup {
    if (-not $S.Proc) { return }
    Read-SetupLog
    if (-not $S.Proc.HasExited) { return }
    Read-SetupLog
    $code = $S.Proc.ExitCode
    $mode = $S.Mode
    try { $S.Proc.Dispose() } catch {}
    $S.Proc = $null
    Remove-Item -LiteralPath (Join-Path $base 'setup.pid'), $S.StopFile -Force -ErrorAction SilentlyContinue
    Add-Detail ''; Add-Detail "(setup finished with code $code)"
    Write-AppLog "$($mode): ended with code $code after $([math]::Round(([DateTime]::UtcNow - $S.WorkStart).TotalSeconds, 1)) s"
    if ($S.Facts.game -and "$($S.Facts.game)".TrimEnd('\') -ne "$($S.Settings.gameDir)".TrimEnd('\')) { $S.Settings.gameDir = $S.Facts.game; Save-Settings }
    if ($mode -eq 'undo') {
        if ($code -eq 0) {
            Remove-Item -LiteralPath (Join-Path $base 'installed.txt') -Force -ErrorAction SilentlyContinue
            if (-not $AutoTest) { Remove-Item -LiteralPath (Get-StartupLink) -Force -ErrorAction SilentlyContinue }
            Show-UndoDone
        } elseif ($code -eq 4) { Show-View @{ Icon = 'warn'; Title = 'Close Project Zomboid first'; Body = 'Files can''t be put back while the game is running. Quit the game, then try again.'; Cards = @(); Primary = '_Try again'; PrimaryDo = 'Do-UndoNow'; Secondary = '_Cancel'; SecondaryDo = 'Start-Check' } }
        else { Show-Problem 'Undo didn''t finish' $(if ($S.Fail) { $S.Fail } else { 'Something stopped the undo before it finished.' }) 'Do-UndoNow' }
        return
    }
    switch ($code) {
        0 {
            foreach ($k in $S.StepOrder) { if ($S.Steps[$k].State -ne 'done') { Set-StepState $k 'done' '' } }
            try { [IO.File]::WriteAllText((Join-Path $base 'installed.txt'), (Get-LocalVersion), $utf8NoBom) } catch {}
            Show-Ready
        }
        2 {
            if ($S.Steps.ContainsKey('mods')) { Set-StepState 'mods' 'later' }
            Show-Partial
        }
        3 { Show-NeedGame }
        4 { Show-GameOpen }
        default {
            if ($S.Step) { Set-StepState $S.Step 'error' }
            $msg = $(if ($S.Fail) { $S.Fail } else { "The setup stopped unexpectedly (code $code)." })
            # NEED redownload: a file of the setup itself is missing, so Try again fetches a fresh copy first.
            Show-Problem 'Something went wrong' $msg $(if ($S.Need -eq 'redownload') { 'Start-Download' } else { 'Start-Setup' })
        }
    }
}
function Do-PickGame {
    if ($S.Demo) { return }
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
    $dlg.Description = 'Pick the Project Zomboid folder (the one that contains ProjectZomboid64.exe)'
    $dlg.ShowNewFolderButton = $false
    try {
        if ($dlg.ShowDialog() -ne 'OK') { return }
        $picked = $dlg.SelectedPath
    } finally { $dlg.Dispose() }
    if (-not (Test-GameDir $picked)) {
        [void][System.Windows.MessageBox]::Show($window, "That folder doesn't contain ProjectZomboid64.exe, so it isn't the game folder.`n`nIn Steam: right-click Project Zomboid > Manage > Browse local files. The folder that opens is the right one.", 'RV Friends', 'OK', 'Warning')
        return
    }
    $S.Settings.gameDir = $picked; Save-Settings
    if ($S.View -and $S.View.Overlay) { $C.GameDirText.Text = $picked } else { Start-Setup }
}
# Host PC: Play starts the game itself, like Host a game. A game Steam started hosts without the mods' Java
# parts and without the agent, and on 2026-12-12 such a game was used for hosting.
function Do-Play {
    if ($S.Demo) { return }
    if ((Test-GameRunning) -and $S.View.PrimaryDo -ne 'Do-Play') {
        [void][System.Windows.MessageBox]::Show($window, 'Project Zomboid is already running.', 'RV Friends', 'OK', 'Information')
        return
    }
    if ($S.IsHost) {
        if ($S.Proc) { return }
        $S.HostFrom = $S.View; $S.HostVia = 'Play'
        Start-HostAsk
        return
    }
    if (Test-GameRunning) { Update-PlayButton; return }
    Write-AppLog 'play: Play was pressed, Steam is asked to start the game'
    try { Start-Process 'steam://rungameid/108600' } catch {
        Write-AppLog ("play: Windows couldn't hand that to Steam: " + $_.Exception.Message)
        [void][System.Windows.MessageBox]::Show($window, "Couldn't ask Steam to start the game. Start Project Zomboid from Steam instead.", 'RV Friends', 'OK', 'Warning'); return
    }
    Show-Playing
}
function Do-Close { $window.Close() }
function Do-CopyDetails {
    try { [System.Windows.Clipboard]::SetText((Get-DetailsText)); $C.SecondaryBtn.Content = 'Copied. Paste it in a message to Trevor' }
    catch { $C.SecondaryBtn.Content = 'Couldn''t copy. Use Show details instead' }
}
function Do-Undo {
    if ($S.Demo -or $S.Proc) { return }
    $S.Asking = $true
    try { $r = [System.Windows.MessageBox]::Show($window, "Put back every file the setup changed?`n`nThe game goes back to how it was before RV Friends. You can't join Trevor's server until you set up again. Your Steam Workshop subscriptions stay.", 'Undo the setup', 'YesNo', 'Question', 'No') }
    finally { $S.Asking = $false }
    if ($r -ne 'Yes') { return }
    Stop-WebJobs
    Do-UndoNow
}
function Do-UndoNow { Start-Setup -UndoMode }
function Stop-WebJobs {
    foreach ($j in @($S.Jobs)) { try { if ($j.Getter) { $j.Getter.Kill() } else { $j.Wc.CancelAsync(); $j.Wc.Dispose() } } catch {} }
    $S.Jobs.Clear()
}
function Show-UndoAsk {
    Show-View @{ Icon = 'settings'; Title = 'Undo the setup'; Body = 'This puts back every file the setup changed, from the backups it made. Your Steam Workshop subscriptions stay.'
        Cards = @(); Primary = '_Undo the setup...'; PrimaryDo = 'Do-Undo'; Secondary = '_Cancel'; SecondaryDo = 'Start-Check' }
}
function Show-InFront {
    if ($window.WindowState -eq 'Minimized') { $window.WindowState = 'Normal' }
    if (-not $window.IsActive) { [void]$window.Activate() }
    # Windows may refuse the keyboard to a program that just started: Topmost on and off still raises the window.
    if (-not $window.IsActive) { $window.Topmost = $true; $window.Topmost = $false }
}
function Do-Wake {
    Show-InFront
    if ($undoEvent -and $undoEvent.WaitOne(0) -and -not $S.Proc -and -not ($S.View -and $S.View.Overlay)) { Stop-WebJobs; Show-UndoAsk }
}
function Ensure-Shortcuts {
    if (-not (Test-AtHome)) { return }      # a test copy somewhere else touches no shortcut
    try {
        $desc = 'Update the RV Friends mod setup, then start Project Zomboid'
        $menu = Join-Path ([Environment]::GetFolderPath('Programs', 'DoNotVerify')) 'RV Friends Zomboid.lnk'
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($menu))
        Set-Shortcut $menu '' $desc
        $desk = Join-Path ([Environment]::GetFolderPath('Desktop', 'DoNotVerify')) 'RV Friends Zomboid.lnk'
        # Desktop shortcut: made once, refreshed while it exists; if the player deletes it, it stays gone.
        if (-not $S.Settings.desktopLink -or (Test-Path -LiteralPath $desk)) {
            Set-Shortcut $desk '' $desc
            if (-not $S.Settings.desktopLink) { $S.Settings.desktopLink = $true; Save-Settings }
        }
    } catch { Add-Detail ("Couldn't create the shortcut: " + $_.Exception.Message) }
}
function Open-Guide {
    $f = Join-Path $app 'docs\READ ME FIRST.txt'
    try { if (Test-Path -LiteralPath $f) { Start-Process notepad.exe -ArgumentList ('"' + $f + '"') } else { Start-Process "$PAGE_URL/blob/$BRANCH/docs/READ%20ME%20FIRST.txt" } } catch {}
}

# ---- preview screens (made-up data, nothing is changed)
function Show-Demo($name) {
    $S.Local = '2026.12.12.1'; $S.Remote = '2026.12.20.1'; Set-VersionText
    $S.Notes.Clear(); $S.Facts = @{ items = '449'; mods = '511' }; $S.Need = ''; $S.IsHost = $false
    $S.Tests = @(); $S.TestsAsked = @(); $S.TestsStart = $null; $S.DeskDemo = $null; $S.DeskChecks = $null
    switch ($name) {
        'checking' { Show-Checking }
        'welcome'  { $S.Local = ''; Set-VersionText; Show-Welcome }
        'update'   {
            $S.Changes = @(Read-Changes "2026.12.20.1  Two new vehicle mods and a fix`r`n  - Added the W900 sleeper cab and the 53 ft trailer pack`r`n  - Fixed doors that looked open when they were shut`r`n  - Removed a mod that crashed the server on Tuesday`r`n" '2026.12.12.1')
            Show-UpdateReady
        }
        'working'  {
            Reset-Steps $true; Show-Working 'Setting things up...' "You can keep using your PC. The long part is Steam downloading the mods (about $MODS_GB GB the first time)."
            Set-StepState 'get' 'done' ''; Set-StepState 'find' 'done' ''; $S.Step = 'find'; Enter-Step 'mods'
            Read-SetupLine 'PROGRESS|187|449'
        }
        'models'   { Show-Demo 'working'; Read-SetupLine 'PROGRESS|449|449'; Read-SetupLine 'FACT|models|214000000|741000000|Getting 706.7 MB of models' }
        'modelsleft' { $S.Need = 'models'; [void]$S.Notes.Add('The connection broke before all models of RVFGuns had arrived. What came is kept, and Keep going gets the rest.'); Show-Partial }
        'checkup'  {
            Reset-Steps $false; Show-Working 'Checking your setup...' 'Making sure your mods and fixes are in place and up to date. This usually takes under a minute.'
            Enter-Step 'find'; Enter-Step 'mods'; Enter-Step 'loader'; Enter-Step 'fixes'
        }
        'ready'    { $S.Local = '2026.12.20.1'; Show-Ready }
        'readynotes' { $S.Local = '2026.12.20.1'; [void]$S.Notes.Add('Viewpoint has been updated since 0.1.7, so its signature file was left alone. If ZombieBuddy says ''Invalid signature'', tell Trevor.'); Show-Ready }
        'playing'  { Show-Playing }
        'host'     { $S.Local = '2026.12.20.1'; $S.IsHost = $true; Show-Ready }
        'hosting'  { $S.HostVia = 'Host a game'; $S.HostReaderWhy = ''; Show-Hosting }
        'hostplay' { $S.HostVia = 'Play'; $S.HostReaderWhy = ''; Show-Hosting }
        'hostplain' { $S.Lines.Clear(); $S.HostVia = 'Host a game'; $S.HostReaderWhy = 'the game''s Java would not start with it (code 1): Error opening zip file or JAR manifest missing'; [void]$S.Lines.Add('Host a game: the reader for the server''s error messages was left out: ' + $S.HostReaderWhy); Show-Hosting }
        'hosttests' { $S.Local = '2026.12.20.1'; $S.IsHost = $true; $S.Tests = @(Get-DemoTests); Show-Ready }
        'hostdesk' { $S.Local = '2026.12.20.1'; $S.IsHost = $true; if ($deskLoaded) { $S.DeskDemo = Get-DeskDemo }; $S.Tests = @(Get-DemoTests | Select-Object -First 1); Show-Ready }
        'testsask' { $S.IsHost = $true; $S.Lines.Clear(); $S.Tests = @(Get-DemoTests); $S.TestsAsked = @($S.Tests | Where-Object { $_.State -eq 'new' }); Show-TestsAsk }
        'tests' { $S.IsHost = $true; $S.Tests = @(Get-DemoTests); $S.MainView = @{ Icon = 'ok'; Title = 'You''re ready to play'; Cards = @(); Primary = '_Play'; PrimaryDo = 'Do-Play' }; Show-Tests }
        'hostingtests' {
            $S.Lines.Clear(); $S.HostVia = 'Play'; $S.HostReaderWhy = ''
            $demoTests = @(Get-DemoTests)
            $demoTests[2].Left = 'the game''s Java would not start with it (code 1): Error occurred during initialization of VM Multiple GCs selected'
            $S.TestsStart = @{ Running = @($demoTests[0], $demoTests[1]); LeftOut = @($demoTests[2]); HelperTrouble = '' }
            [void]$S.Lines.Add("Play: the test ""$($demoTests[2].Title)"" was left out of this start: $($demoTests[2].Left)")
            Show-Hosting
        }
        'hoststeam' { Show-HostSteam $true }
        'hostask'  { Show-HostSteamAsk }
        'partial'  { $S.ProgDone = 301; $S.ProgTotal = 449; [void]$S.Notes.Add('Steam made no progress for 15 minutes, so the wait was stopped.'); Show-Partial }
        'steam'    { $S.Need = 'steam'; Show-Partial }
        'needgame' { Show-NeedGame }
        'gameopen' { Show-GameOpen }
        'offline'  { Show-Offline }
        'problem'  {
            Reset-Steps $false; $S.Step = 'loader'; $S.Lines.Clear()
            $demoFail = 'A game file is missing (ProjectZomboid64.json). In Steam, right-click Project Zomboid, choose Properties, then Installed Files, then Verify integrity of game files. When Steam has finished, press Try again.'
            [void]$S.Lines.Add('Step 2 of 7: ZombieBuddy (lets Viewpoint''s Java parts run)'); [void]$S.Lines.Add('  [OK] ZombieBuddy.jar already up to date'); [void]$S.Lines.Add("  [X]  $demoFail")
            Show-Problem 'Something went wrong' $demoFail 'Start-Setup'
        }
        'details'  {
            Show-Demo 'problem'
            $C.DetailsBox.Text = ((@($S.Lines)) -join "`r`n"); Set-Show $C.DetailsBox $true; $C.DetailsBtn.Content = 'Hide _details'
        }
        'undone'   { Show-UndoDone }
        'guide'    { $S.MainView = @{ Icon = 'ok'; Title = 'You''re ready to play'; Cards = @(); Primary = '_Play'; PrimaryDo = 'Do-Play' }; Show-Guide }
        'settings' { $S.MainView = @{ Icon = 'ok'; Title = 'You''re ready to play'; Cards = @(); Primary = '_Play'; PrimaryDo = 'Do-Play' }; Show-Settings }
        default    { Show-Welcome }
    }
}
# tools\check.ps1 reads the next line by pattern (the names between quotes), so $DEMOS stands on one line.
$DEMOS = 'checking', 'welcome', 'update', 'working', 'models', 'modelsleft', 'checkup', 'ready', 'readynotes', 'playing', 'host', 'hosting', 'hostplay', 'hostplain', 'hosttests', 'hostdesk', 'testsask', 'tests', 'hostingtests', 'hoststeam', 'hostask', 'partial', 'steam', 'needgame', 'gameopen', 'offline', 'problem', 'details', 'undone', 'guide', 'settings'
function Wait-Idle { $window.Dispatcher.Invoke([Windows.Threading.DispatcherPriority]::ApplicationIdle, [Action]{ }) }
function Save-Shot($file) {
    Wait-Idle; Place-Actions; Wait-Idle
    $outer = [System.Windows.Media.VisualTreeHelper]::GetParent($C.Root)
    $target = $(if ($outer) { $outer } else { $C.Root })
    $rtb = New-Object System.Windows.Media.Imaging.RenderTargetBitmap(([int]($target.ActualWidth * 2)), ([int]($target.ActualHeight * 2)), 192, 192, [System.Windows.Media.PixelFormats]::Pbgra32)
    $rtb.Render($target)
    $enc = New-Object System.Windows.Media.Imaging.PngBitmapEncoder
    $enc.Frames.Add([System.Windows.Media.Imaging.BitmapFrame]::Create($rtb))
    $fs = [IO.File]::Create($file)
    try { $enc.Save($fs) } finally { $fs.Dispose() }
}

# -AutoTest: runs the RVF_TEST_PLAN list (bare, download, setup, undo) without clicks; tools\check.ps1 reads
# each result line: run<number>|<screen title>|<need>|<failure>|<notes shown>
$TEST_PLAN = @($(if ($env:RVF_TEST_PLAN) { $env:RVF_TEST_PLAN -split ',' } else { 'bare', 'setup' }) | ForEach-Object { "$_".Trim() } | Where-Object { $_ })
function Step-AutoTest {
    if (-not $AutoTest -or $S.Proc -or $S.Jobs.Count -gt 0 -or $S.TestPhase -gt $TEST_PLAN.Count -or ($S.View -and $S.View.WaitForHelper)) { return }
    if ($S.TestPhase -ge 1) {
        [IO.File]::AppendAllText($AutoTest, ("run{0}|{1}|{2}|{3}|{4}`r`n" -f $S.TestPhase, $S.View.Title, $S.Need, $S.Fail, ((@($S.Notes)) -join ' // ')), $utf8NoBom)
        [IO.File]::AppendAllText($AutoTest + '.details.txt', ("==== run $($S.TestPhase)`r`n" + (Get-DetailsText) + "`r`n"), $utf8NoBom)
        if ($Shot) { Save-Shot (Join-Path $Shot "autotest-run$($S.TestPhase).png") }
    }
    $S.TestPhase++
    if ($S.TestPhase -gt $TEST_PLAN.Count) { $S.Closing = $true; $window.Close(); return }
    $S.Settings.gameDir = ''
    switch ($TEST_PLAN[$S.TestPhase - 1]) {
        'download' { $S.Remote = "$env:RVF_TEST_VERSION"; Start-Download }
        'setup'    { $S.Settings.gameDir = "$env:RVF_TEST_GAME"; Start-Setup }
        'undo'     { $S.Settings.gameDir = "$env:RVF_TEST_GAME"; Start-Setup -UndoMode }
        default    { Start-Setup }
    }
}

# ---- wiring
function Invoke-Safe($what) {
    try { if ($what) { & $what } }
    catch {
        Write-AppLog ("ERROR " + $_.Exception.Message + " line " + $_.InvocationInfo.ScriptLineNumber)
        try { Add-Detail ("App error: " + $_.Exception.Message + " (line " + $_.InvocationInfo.ScriptLineNumber + ")"); Show-Problem 'Something went wrong in the app' ($_.Exception.Message) 'Start-Check' } catch { Show-Fatal $_; $window.Close() }
    }
}
$C.PrimaryBtn.Add_Click({ Invoke-Safe $S.View.PrimaryDo })
$C.SecondaryBtn.Add_Click({ Invoke-Safe $S.View.SecondaryDo })
# The second click of a double-click, or a held Enter, would press the button of the screen the first one opened.
$C.PrimaryBtn.Add_PreviewMouseLeftButtonDown({ param($src, $ev) if ($ev.ClickCount -gt 1) { $ev.Handled = $true } })
$C.SecondaryBtn.Add_PreviewMouseLeftButtonDown({ param($src, $ev) if ($ev.ClickCount -gt 1) { $ev.Handled = $true } })
$window.Add_PreviewKeyDown({ param($src, $ev) if ($ev.IsRepeat -and $ev.Key -eq [System.Windows.Input.Key]::Enter) { $ev.Handled = $true } })
$C.GuideBtn.Add_Click({ Invoke-Safe 'Show-Guide' })
$C.SettingsBtn.Add_Click({ Invoke-Safe 'Show-Settings' })
$C.RecheckBtn.Add_Click({ Invoke-Safe 'Start-Check' })
$C.FullGuideBtn.Add_Click({ Invoke-Safe 'Open-Guide' })
$C.WhatChangesBtn.Add_Click({ Invoke-Safe 'Open-Guide' })
$C.SourceBtn.Add_Click({ try { Start-Process $PAGE_URL } catch {} })
$C.UndoBtn.Add_Click({ Invoke-Safe 'Do-Undo' })
$C.GameDirBtn.Add_Click({ Invoke-Safe 'Do-PickGame' })
$C.TestsBtn.Add_Click({ Invoke-Safe 'Show-Tests' })
$C.DeskCopyBtn.Add_Click({ Invoke-Safe 'Do-DeskCopy' })
$C.GameReportCopyBtn.Add_Click({ Invoke-Safe 'Do-GameReportCopy' })
$C.TestsAskBox.Add_Checked({ Invoke-Safe 'Do-TestsAskBox' })
$C.TestsAskBox.Add_Unchecked({ Invoke-Safe 'Do-TestsAskBox' })
$C.ZoomInBtn.Add_Click({ Step-Zoom 0.1 })
$C.ZoomOutBtn.Add_Click({ Step-Zoom -0.1 })
$C.DetailsBtn.Add_Click({
    if ($C.DetailsBox.Visibility -eq 'Visible') { Set-Show $C.DetailsBox $false; $C.DetailsBtn.Content = 'Show _details' }
    else { $C.DetailsBox.Text = ((@($S.Lines)) -join "`r`n"); Set-Show $C.DetailsBox $true; $C.DetailsBtn.Content = 'Hide _details'; $C.DetailsBox.ScrollToEnd() }
})
function Do-StartupBox {
    if ($S.Demo) { return }
    $link = Get-StartupLink
    $isWanted = [bool]$C.StartupBox.IsChecked
    if ($isWanted -eq (Test-Path -LiteralPath $link)) { return }
    try {
        if ($isWanted) {
            [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($link))
            Set-Shortcut $link '-Background' 'Tells you when an RV Friends update is ready'
        } else { Remove-Item -LiteralPath $link -Force }
        Write-AppLog ('settings: telling you when an update is ready was switched ' + $(if ($isWanted) { 'on' } else { 'off' }))
    } catch {
        Write-AppLog ('settings: telling you when an update is ready could not be switched ' + $(if ($isWanted) { 'on' } else { 'off' }) + ': ' + $_.Exception.Message)
        $C.StartupBox.IsChecked = (Test-Path -LiteralPath $link)
    }
}
$C.StartupBox.Add_Checked({ Invoke-Safe 'Do-StartupBox' })
$C.StartupBox.Add_Unchecked({ Invoke-Safe 'Do-StartupBox' })
function Step-Zoom($by) {
    if ($by -eq 0) { $S.Settings.zoom = 1.0 } else { $S.Settings.zoom = [math]::Min(1.6, [math]::Max(0.9, [math]::Round($S.Settings.zoom + $by, 2))) }
    Set-Zoom; Save-Settings
}
# Handler arguments are named $src and $ev on purpose: $s would hide $S.
$window.Add_KeyDown({
    param($src, $ev)
    $key = "$($ev.Key)"
    if ($key -eq 'F5') { Invoke-Safe 'Start-Check'; $ev.Handled = $true }
    elseif ($key -eq 'F6' -and $Demo) {
        $at = [array]::IndexOf($DEMOS, $S.DemoName)
        $S.DemoName = $DEMOS[($at + 1) % $DEMOS.Count]
        Show-Demo $S.DemoName; $ev.Handled = $true
    }
    elseif ($key -eq 'Escape' -and $S.View -and $S.View.Overlay) { Invoke-Safe 'Do-Back'; $ev.Handled = $true }
    elseif ([System.Windows.Input.Keyboard]::Modifiers -eq [System.Windows.Input.ModifierKeys]::Control) {
        if ($key -in 'OemPlus', 'Add') { Step-Zoom 0.1; $ev.Handled = $true }
        elseif ($key -in 'OemMinus', 'Subtract') { Step-Zoom -0.1; $ev.Handled = $true }
        elseif ($key -in 'D0', 'NumPad0') { Step-Zoom 0; $ev.Handled = $true }
    }
})
$window.Add_SizeChanged({ try { Place-Actions } catch {} })
# The shortcut starts this process minimised or hidden. That shouldn't reach this window (check.ps1 -Starts),
# but Windows doesn't promise it: a window that opened minimised or behind others is put right and logged.
$window.Add_ContentRendered({
    try {
        $openedAs = "$($window.WindowState)"; $openedActive = $window.IsActive
        Show-InFront
        if ($openedAs -eq 'Minimized' -or -not $openedActive) { Write-AppLog "start: the window opened as $openedAs, in front: $openedActive; now in front: $($window.IsActive)" }
        if (-not $isPreview -and -not $AutoTest) { Write-AppLog "start: the window showed $([math]::Round(([DateTime]::UtcNow - (Get-Process -Id $PID).StartTime.ToUniversalTime()).TotalSeconds, 1)) s after this process began" }
    } catch {}
})
$window.Add_Closed({ Stop-WebJobs })
$window.Add_Closing({
    param($src, $ev)
    if ($S.Closing -or -not $S.Proc -or $S.Proc.HasExited) { return }
    $r = [System.Windows.MessageBox]::Show($window, "The setup is still working.`n`nClose anyway? It stops waiting for downloads, finishes the steps that can be done now in the background, and carries on the next time you open RV Friends. Steam keeps downloading by itself.", 'RV Friends', 'YesNo', 'Question', 'No')
    if ($r -ne 'Yes') { $ev.Cancel = $true; return }
    try { [IO.File]::WriteAllText($S.StopFile, 'stop', $utf8NoBom) } catch {}
})
$window.Dispatcher.add_UnhandledException({
    param($src, $ev)
    $ev.Handled = $true
    Write-AppLog ("UNHANDLED " + $ev.Exception.Message)
    try { Add-Detail ("App error: " + $ev.Exception.Message) } catch {}
})

$timer = New-Object System.Windows.Threading.DispatcherTimer
$timer.Interval = [TimeSpan]::FromMilliseconds(250)
$timer.Add_Tick({
    if ($S.Asking) { return }
    try {
        $S.Tick++
        if ($S.CheckAtShow) { $S.CheckAtShow = $false; Invoke-Safe 'Start-Check' }
        if ($wakeEvent -and $wakeEvent.WaitOne(0)) { Invoke-Safe 'Do-Wake' }
        Invoke-Safe 'Step-Web'
        Invoke-Safe 'Step-Setup'
        Invoke-Safe 'Step-AutoTest'
        Invoke-Safe 'Step-Desk'
        Place-Actions
        if ($S.Tick % 8 -eq 0 -and $S.View -and -not $S.Proc) {
            if ($S.View.PrimaryDo -eq 'Do-Play') { Update-PlayButton }
            elseif ($S.View.WaitForGameClose -and -not (Test-GameRunning)) { Invoke-Safe 'Start-Setup' }
            elseif ($S.View.WaitForHelper -and -not (Test-OldHelper)) { Invoke-Safe $S.View.Then }
            elseif ($S.View.WaitForSteam) { Invoke-Safe 'Step-HostSteam' }
            elseif ($S.View.PrimaryDo -eq 'Do-Install' -and $S.Tick % 16 -eq 0) { Fill-Checks }
        }
    } catch {
        Write-AppLog ("TICK " + $_.Exception.Message + " line " + $_.InvocationInfo.ScriptLineNumber)
        try { Add-Detail ("App error: " + $_.Exception.Message + " (line " + $_.InvocationInfo.ScriptLineNumber + ")") } catch {}
    }
})

try {
    Load-Settings
    foreach ($ico in (Join-Path $PSScriptRoot 'rvfriends.ico'), $icoHome) {
        if (-not (Test-Path -LiteralPath $ico)) { continue }
        try {
            $dec = New-Object System.Windows.Media.Imaging.IconBitmapDecoder((New-Object Uri($ico)), 'None', 'OnLoad')
            $big = $dec.Frames | Sort-Object PixelWidth -Descending | Select-Object -First 1
            $C.Logo.Source = $big; $window.Icon = $big
            break
        } catch {}
    }
    [System.Windows.Automation.AutomationProperties]::SetName($C.Logo, 'RV Friends')
    [System.Windows.Automation.AutomationProperties]::SetName($C.BusyBar, 'Working')
    try { $window.TaskbarItemInfo = New-Object System.Windows.Shell.TaskbarItemInfo } catch {}
    Set-Zoom
    $S.Local = Get-LocalVersion; Set-VersionText
    if (-not $isPreview) { $S.IsHost = Test-HostPc }
    if ($deskLoaded -and $S.IsHost -and -not $isPreview) { $S.DeskDir = Get-DeskDir $base; if ($S.DeskDir) { $S.DeskSettings = Read-DeskSettings $S.DeskDir } }

    if ($Shot -and -not (Test-Path -LiteralPath $Shot)) { New-Item -ItemType Directory -Path $Shot -Force | Out-Null }
    if ($AutoTest) {
        Show-Checking
        $timer.Start()
        [void]$window.ShowDialog()
        exit 0
    }
    if ($Shot) {
        $window.Show()
        $names = $(if ($Demo) { @($Demo) } else { $DEMOS })
        foreach ($d in $names) { Show-Demo $d; Save-Shot (Join-Path $Shot ("{0}-{1}.png" -f $(if ($Theme) { $Theme } else { 'auto' }), $d)) }
        $window.Close()
        Write-Output ("Saved {0} screens to {1}" -f $names.Count, $Shot)
        exit 0
    }
    if ($Demo) { $S.DemoName = $Demo; Show-Demo $Demo }
    else {
        Ensure-Shortcuts
        $timer.Start()
        if ($Undo) { Show-UndoAsk } else { Start-Check }
    }
    [void]$window.ShowDialog()
} catch { Show-Fatal $_ }
finally {
    try { $timer.Stop() } catch {}
    try { if ($mutex) { $mutex.ReleaseMutex(); $mutex.Dispose() } } catch {}
}
