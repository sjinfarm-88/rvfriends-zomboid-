# RV Friends app for Project Zomboid.
# A normal window (no console) that sets up a friend's PC for the RV Friends server, tells them when
# an update is ready and what changed, applies it, and starts the game.
#
# It is plain PowerShell showing a WPF window, both of which are part of Windows, so there is no
# program to install and nothing unsigned to run. What it does:
#   1. Reads version.txt on GitHub and compares it with the copy on this PC.
#   2. When there is a newer version, shows what changed (CHANGES.txt) and, when the player agrees,
#      downloads the repo into %LOCALAPPDATA%\RVFriends\app.
#   3. Runs the setup (installer\RVFriendsAllInOne.ps1 -Gui) as a hidden helper and shows its progress.
#   4. Offers a Play button. On a player's PC it asks Steam to start the game.
#   5. On the PC that hosts the server (the one that has Zomboid\Server\RVFriendsSPMP.ini) it also offers
#      Host a game. The game's own Host button starts its server as a separate java.exe with a fixed list
#      of options, and ZombieBuddy isn't on it, so that server would run without the mods' Java parts.
#      On that PC both buttons, Play and Host a game, start the game themselves, with one extra
#      environment variable that only that java.exe reads. So a server hosted from that game is right
#      whichever of the two was pressed.
#   6. On that PC it can also start tests with the game: recordings of a play session that someone who is
#      looking into a problem there has asked for. See $TESTS_POINTER_FILE below.
# Everything stays in %LOCALAPPDATA%\RVFriends. Source: https://github.com/sjinfarm-88/rvfriends-zomboid-
#
# Switches: -Background  check quietly and show a Windows notification if an update is ready (optional
#                        "tell me when Windows starts" setting); -Undo  open on the undo question;
#           -Continue    carry on with the setup after the app restarted itself for an update;
#           -Demo <screen> and -Shot <folder>  preview screens with made-up data, changing nothing
#                        (used for testing); -Theme light|dark|contrast  force a colour scheme;
#           -AutoTest <file>  run the real setup helper without anyone clicking and write down which
#                        screen each run ended on (used by tools\check.ps1 on GitHub's test PC, together
#                        with the RVF_BASE variable, which moves the app's folder, and RVF_TEST_PLAN,
#                        which lists the runs: bare, download, setup, undo);
#           -TestRunner <file>  no window: the hidden helper for the tests that started with a game on the
#                        host PC. The app starts it itself, right after the game (see Invoke-TestRunner).
# Keep this file plain ASCII: Windows PowerShell 5.1 misreads other characters in a file without a BOM.
# Naming: PowerShell ignores case and a function sees the variables of whoever called it, so a local
# $zip would hide a script-wide $ZIP. Script-wide names here are therefore long or end in _URL, and the
# one-letter tables ($S state, $C controls, $B brushes, $P palette) must never be reused as locals.
param([switch]$Background, [switch]$Undo, [switch]$Continue, [string]$Demo = '', [string]$Shot = '', [string]$Theme = '', [string]$AutoTest = '', [string]$TestRunner = '')

$ErrorActionPreference = 'Stop'
$REPO    = 'sjinfarm-88/rvfriends-zomboid-'
$BRANCH  = $(if ($env:RVF_BRANCH) { $env:RVF_BRANCH } else { 'main' })     # RVF_BRANCH: test runs only
$RAW_URL     = "https://raw.githubusercontent.com/$REPO/$BRANCH"
$ZIP_URL     = "https://codeload.github.com/$REPO/zip/" + $(if ($BRANCH -match '^[0-9a-f]{40}$') { $BRANCH } else { "refs/heads/$BRANCH" })
$PAGE_URL    = "https://github.com/$REPO"
$MODS_GB = 12                      # size of the server's Workshop items on disk (measured 2026-12-12)
# Starting the game on the host PC (Play and Host a game there; a player's Play asks Steam). The server
# that the game's Host button starts is a child java.exe; it takes over the game's environment, and
# java.exe adds whatever JDK_JAVA_OPTIONS holds to its own options. The game itself
# (ProjectZomboid64.exe) never reads that variable. So the game is started with it set, for that one
# process and nowhere else on the PC. deny-new: the server loads only the Java mods that were already
# approved in the game, and never stops to ask (nobody could answer it).
$HOST_JAVA_OPTIONS = '-agentlib:zbNative=policy=deny-new'
$HOST_SERVER_FILE  = 'Zomboid\Server\RVFriendsSPMP.ini'      # under the user folder; only the host PC has it
$HOST_FOOT      = 'On this PC, Play and Host a game both start the game ready for hosting: a server you host loads the mods'' Java parts too (ZombieBuddy). To host, choose Host on the game''s main menu, as usual. A game started from Steam itself is not ready for hosting.'
$HOST_OPEN_FOOT = 'Project Zomboid is open. If you started it here, with Play or Host a game, it is ready for hosting. If it was started from Steam, quit the game first and start it here before you host: otherwise your server runs without the mods'' Java parts.'
$HOST_STEAM_ASK_SEC      = 45      # how long the app waits for a Steam it opened itself before it asks instead
$HOST_STEAM_ASK_OPEN_SEC = 15      # the same for a Steam that was open already but shows nobody logged in
# The reader for the hosted server's error messages (host PC only; source and tests: hostagent\ in the
# repository). The game reads what its server prints, but never what the server writes to its error
# output. Windows keeps 4120 bytes of that for a reader who never comes, and once they are full the
# server stops for good. On the host PC that showed as the Host screen staying on "Downloaded X of Y":
# Java's start-up warnings and two lines from Steam for every download filled it after 15 downloads
# (2026-12-12). The app hands the game this small Java add-on, which does the reading. It goes on
# the game's start line: ProjectZomboid64.exe gives whatever stands in front of a lone "--" there to the
# Java it starts, after the options from ProjectZomboid64.json (read from the starter's own code, game
# 42.22.2; the game's wiki says the same under "Startup parameters"). A variable is no way in: the
# starter deletes _JAVA_OPTIONS before it starts Java. No file of the game changes, and the add-on
# changes nothing in the game.
$HOST_AGENT_FILE    = 'RVFriendsHostAgent.jar'
$HOST_AGENT_SHA256  = 'ceb92de7d36a65b6efbfaaf858952d088b4912d3dacc654027c9c32621c09558'      # gui\RVFriendsHostAgent.jar, byte for byte
$HOST_AGENT_TRY_SEC = 20      # how long the game's own Java gets to show that it starts with the add-on
# Tests that start with the game (host PC only). Looking into a problem on the host PC often needs a
# recording of a real play session: a log of Java's memory, a recorder for frame times, and the like. So
# that nobody has to find and start files for that before playing, the app starts them with the game. A
# test is one small JSON file in the tests folder, and the file tests-folder.txt in this app's folder says
# where that folder is. Without that file there are no tests and nothing of this shows: no player's PC has
# it, and neither the folder nor any test is part of this repository. What a test file may hold, and what
# the app writes back, is in docs\MAINTAINING.md ("Tests that start with the game"). In short: a test can
# add options for Java to the game's start line and to the variable for the hosted server, for that one
# start, and it can name programs that run hidden beside the game. A new or changed test asks once before
# it runs. And no test can keep the game from starting: every option is tried out on the game's own Java
# first, and a test whose options went into a start that ended within half a minute is switched off.
$TESTS_POINTER_FILE   = 'tests-folder.txt'
$TESTS_ANSWERS_FILE   = 'tests-answers.json'      # which tests the person at the PC said yes or no to
$TESTS_PLAN_FOLDER    = 'tests-run'               # what the helper that runs a session's steps is told
$TESTS_MOST           = 12        # test files looked at; any more are left alone
$TESTS_FILE_BYTES     = 20000     # a test file is small
$TESTS_UNTIL_DAYS     = 31        # how far ahead a test's last day may lie
$TESTS_EARLY_EXIT_SEC = 30        # a game that closes this soon after a start with a test's Java options switches that test off
$TESTS_STEP_MINUTES   = 10        # a step's time limit when the test names none
$TESTS_RUNNER_HOURS   = 24        # the helper that runs the steps never stays longer than this
$TESTS_WAIT_FOR_GAME_FULLY_EXITED_SEC = 60
$TESTS_SAME_PROCESS_START_SLACK_SEC   = 5
# Options for Java that a test may never add: they load other code into Java, hand it a file of further
# options, run a program of their own, or make Java print something and end instead of running the game.
$TESTS_JAVA_REFUSED  = '-javaagent', '-agentlib', '-agentpath', '-Xrun', '-Xdebug', '-Xbootclasspath', '-Xshare:dump', '-Xinternalversion', '-XshowSettings', '-Xdiag', '-Xlog:help',
    '-XX:Flags', '-XX:VMOptionsFile', '-XX:OnError', '-XX:OnOutOfMemoryError', '-XX:+PrintFlagsInitial', '-Djava.class.path', '-Djava.library.path',
    '-XX:SharedArchiveFile', '-XX:AOTCache', '-XX:AOTConfiguration', '-XX:AOTMode', '-XX:CompileCommandFile', '-XX:CompilerDirectivesFile', '-Djava.system.class.loader', '-Dsun.boot.library.path'
# The options of the form --name=value that Java itself knows when a program starts it the way the game
# does (the others are for java.exe only, and the game's Java would refuse to start with them).
$TESTS_JAVA_DASHDASH = 'add-reads', 'add-exports', 'add-opens', 'add-modules', 'enable-native-access', 'illegal-native-access', 'limit-modules', 'sun-misc-unsafe-memory-access', 'finalization'
# Options that only watch and write down. A test with any other option is shown as one that changes how
# the game runs.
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

# ---------------------------------------------------------------- small helpers (no window needed)
function Write-AppLog($m) {
    try { [IO.File]::AppendAllText((Join-Path $base 'app-log.txt'), ((Get-Date).ToString('s') + '  ' + $m + "`r`n"), $utf8NoBom) } catch {}
}
function Read-Text($path) { if (Test-Path -LiteralPath $path) { return ([IO.File]::ReadAllText($path)).Trim() }; return '' }
function Get-LocalVersion { return (Read-Text (Join-Path $app 'version.txt')) }
function Get-InstalledVersion { return (Read-Text (Join-Path $base 'installed.txt')) }
function Test-Version($v) { return [bool]($v -and $v.Length -le 40 -and $v -match '^[0-9A-Za-z][0-9A-Za-z.\-]*$') }
function Compare-Version($one, $two) {
    # 1 when the first is newer than the second, -1 when older, 0 when the same. Versions look like
    # 2026.12.12.2; a part that isn't a number makes the first count as newer.
    $x = @($one -split '\.'); $y = @($two -split '\.')
    for ($i = 0; $i -lt [math]::Max($x.Count, $y.Count); $i++) {
        $m = 0; $n = 0
        if ($i -lt $x.Count -and -not [int]::TryParse($x[$i], [ref]$m)) { return 1 }
        if ($i -lt $y.Count -and -not [int]::TryParse($y[$i], [ref]$n)) { return 1 }
        if ($m -gt $n) { return 1 }; if ($m -lt $n) { return -1 }
    }
    return 0
}
# CHANGES.txt: a line starting with a version number begins an entry, the lines under it are its points.
#   2026.12.12.2  New app window
#     - Shows what changed before you update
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
# The PC that hosts the server is the one that has the server's settings file (the setup helper uses the
# same test). Only there the app offers Host a game, and starts the game itself when Play is pressed.
function Test-HostPc {
    try { return [bool](Test-Path -LiteralPath (Join-Path $env:USERPROFILE $HOST_SERVER_FILE)) } catch { return $false }
}
# True when this running file is the copy in the RVFriends folder, the one the shortcuts start (and not a
# test copy somewhere else).
function Test-AtHome {
    try { return ([IO.Path]::GetFullPath($PSCommandPath) -eq [IO.Path]::GetFullPath($selfHome)) } catch { return ($PSCommandPath -eq $selfHome) }
}
# Opens the app in a new process of its own. That goes through a shortcut kept in the RVFriends folder,
# because Windows then shows the app's own icon and name in the taskbar; started directly, the taskbar
# would show PowerShell's. If the shortcut can't be made or opened, it is started directly after all.
function Set-OwnShortcut($extra) {
    $lnk = Join-Path $base 'RV Friends Zomboid.lnk'
    Set-Shortcut $lnk $extra 'Update the RV Friends mod setup, then start Project Zomboid'
    return $lnk
}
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
    # Started minimised: Windows then keeps PowerShell's console in its own small host and never passes it
    # to Windows Terminal (the console host only hands over starts that are neither hidden nor minimised),
    # and -WindowStyle Hidden takes it off the taskbar a moment later. Nothing shows on screen.
    $link.WindowStyle = 7
    $link.Description = $description
    if (Test-Path -LiteralPath $icoHome) { $link.IconLocation = "$icoHome,0" }
    $asItIs = "$($link.TargetPath)|$($link.Arguments)|$($link.WorkingDirectory)|$($link.WindowStyle)|$($link.Description)|$($link.IconLocation)"
    if ($asItIs -ne $asItWas -or -not (Test-Path -LiteralPath $lnk)) { $link.Save() }
}
function Get-StartupLink { return (Join-Path ([Environment]::GetFolderPath('Startup', 'DoNotVerify')) 'RV Friends update check.lnk') }

# ---------------------------------------------------------------- tests that start with the game (host PC only; see $TESTS_POINTER_FILE above)
# Text from a test file or from a program, made fit to show and to write down: one line, not too long.
function Get-PlainText($text, $most) {
    $plain = ("$text" -replace '[\x00-\x1F\x7F]+', ' ').Trim()
    if ($plain.Length -gt $most) { $plain = $plain.Substring(0, $most) + '...' }
    return $plain
}
# A time read back from one of our own files, as the text it was written as (some PowerShell versions hand
# such a text back as a date).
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
# '' for a path a test may name (a folder to make, a program to run): a full one, with its drive letter.
# Otherwise what is wrong with it.
function Get-TestPathTrouble($path) {
    $full = "$path"
    if ($full.Length -lt 4 -or $full.Length -gt 240) { return 'a path must be 4 to 240 characters long' }
    if ($full -notmatch '^[A-Za-z]:\\[^\\]') { return 'a path must be a full one that starts with its drive letter: ' + (Get-PlainText $full 120) }
    if ($full.Substring(2) -match '[\x00-\x1F\x7F"<>|*?:]') { return 'a path has a character that Windows does not allow in the name of a file: ' + (Get-PlainText $full 120) }
    if ($full -match '\\\.{1,2}(\\|$)') { return 'a path must not go through . or ..: ' + (Get-PlainText $full 120) }
    return ''
}
# The folder that holds the tests: the one named in tests-folder.txt in this app's folder, when both are
# there. Otherwise '', and then there are no tests. (No % in its name: a step's line goes through cmd.exe.)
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
# '' for an option for Java that a test may add, otherwise why not. The game's starter cuts its start line
# into arguments the way Windows does and turns each into this PC's own set of letters (its ANSI code
# page), so an option must survive both: no double quote in it, no backslash at its end, no letter from
# outside that set.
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
# Puts the folders of this start into a text from a test file: {game}, {zomboid}, {tests}, {logs}, {session}.
# ({pid}, the game's process number, is known only once the game runs, and stays for later.)
function Expand-TestText($text, $places) {
    $expanded = "$text"
    foreach ($placeName in @($places.Keys)) { $expanded = $expanded.Replace('{' + $placeName + '}', "$($places[$placeName])") }
    return $expanded
}
# Reads one test file and checks every field of it. Answers a table. Its Trouble is '' when the file is
# fine, and otherwise says what is wrong with it (the test is then refused as a whole).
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
# What the app wrote down about a test the last time (status\<id>.json in the tests folder), or a fresh note.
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
# Changes some lines of that note and writes it back. The file is read again first, because the app and the
# helper that runs a session's steps both write it.
function Save-TestStatus($testsDir, $id, $changes) {
    $status = Read-TestStatus $testsDir $id
    $stateWas = "$($status['state'])|$($status['why'])"
    foreach ($name in @($changes.Keys)) { $status["$name"] = $changes[$name] }
    if ("$($status['state'])|$($status['why'])" -ne $stateWas -or -not $status['state_since']) { $status['state_since'] = (Get-Date).ToString('s') }
    Write-JsonFile (Join-Path (Join-Path $testsDir 'status') ("$id" + '.json')) $status
}
# What the person at the PC answered: ask = ask before a new test runs for the first time; tests = for each
# test the file it was about (its SHA-256), yes or no, and when.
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
# Every test in the tests folder, with what the app makes of it. State: new (asks before its first run), on,
# off (the person at the PC said no), author-off (whoever wrote it switched it off), done (it ran the
# sessions it wanted), ended (past its last day), refused (something is wrong with its file) or stopped (the
# game closed right after a start that carried its options for Java). A test that only watches can be let
# off the question (the person at the PC unticks "ask me"). A test that changes how Java runs always asks.
# With $record the state is also written to the test's status file, where whoever wrote the test reads
# what became of it.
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
        $one.Counted = $(if ("$($status['file_sha256'])" -eq $one.Sha) { [int]$status['sessions_counted'] } else { 0 })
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
            $want = @{ title = $one.Title; file_sha256 = $one.Sha; state = $one.State; why = $one.Why; sessions_wanted = $one.Sessions; sessions_counted = $one.Counted }
            $differs = $false
            foreach ($name in @($want.Keys)) { if ("$($status[$name])" -cne "$($want[$name])") { $differs = $true } }
            if ($differs) { try { Save-TestStatus $testsDir $one.Id $want } catch {} }
        }
        $found += $one
    }
    return $found
}
# The options for Java that the game's starter takes from the game's settings file (ProjectZomboid64.json;
# a ProjectZomboid64.site.json comes first when there is one), with the ones for this version of Windows:
# the starter takes the entry under "windows" with the highest version that is not above this Windows
# (read from the starter's own code, game 42.22.2). The options that load an add-on into Java are left
# out: this list is only for trying a test's options out next to the game's own, and a try-out must not
# start the mod loader.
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
# Lets the game's own Java start once with the given options (it only prints its version). Answers '' when
# Java started and got as far as printing that version, otherwise what went wrong. $serverOptions, when
# there are any, go into JDK_JAVA_OPTIONS, which is how the hosted server gets its extra options; the
# try-out gets no _JAVA_OPTIONS, because the game's starter deletes that variable.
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
# Options for Java the way JDK_JAVA_OPTIONS wants them: java.exe cuts that variable at spaces, and takes
# what stands between two double quotes as one piece.
function Get-ServerOptionsText($javaOptions) {
    $quoted = @()
    foreach ($javaOption in @($javaOptions)) { if ("$javaOption") { $quoted += ('"' + $javaOption + '"') } }
    return ($quoted -join ' ')
}
# Java would not start with the options of the tests in $set. With one test in it, that one is to blame.
# With several, each is tried alone and the ones that fail are left out; when each works alone, they don't
# go together, and all of them are left out. A Java that gave no answer at all is not asked again: every
# test in the set is left out.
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
# When the game's Java gave no answer to one try-out, it is not asked again for this start (each try waits
# $HOST_AGENT_TRY_SEC seconds for it, and the person at the PC is waiting for the game). Then only the
# tests stay in whose options Java has started with, in the very set that is left; every other test is
# left out. Answers whether Java gave no answer.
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
# Tries the tests' options for Java out before the game gets them: on the game's own Java, in the game
# folder, next to the game's own options and the reader. A test that Java would not start with gets the
# reason in its Left, and is then left out of this start as a whole. The options for the hosted server are
# tried the way that server gets them (in JDK_JAVA_OPTIONS), without the options the game itself gives its
# server: those are fixed in the game's code and can't be seen from here.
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
            # The game's own options can't be tried out on this PC. An option that only watches can't clash
            # with them, so those are tried without them. A test that changes how Java runs is left out.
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
    # Still no set that Java starts with (with at most 12 tests it can't get here): none of them goes in.
    foreach ($one in $withJava) { if (-not $one.Left) { $one.Left = 'its options for Java could not be tried out to the end' } }
}
# Everything a start of the game needs to know about the tests that go with it, or nothing when no test is
# on. It makes the folders the tests ask for and tries their options for Java out. Running: the tests that
# start with the game. LeftOut: tests that are on but are left out of this start, each with the reason in
# its Left. GameOptions and ServerOptions: what the tests in Running add for Java.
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
# The line for cmd.exe that runs one step: the program with its arguments, what it prints into the step's
# log, and no keyboard (a "pause" or a question in it returns at once). A .ps1 runs in Windows PowerShell.
# Paths and arguments hold neither a double quote nor a percent sign, and no argument ends in a backslash
# (checked when the test file is read), so between their quotes cmd.exe and the program take them as they are.
function Get-TestStepLine($step, $stepLog) {
    $kind = [IO.Path]::GetExtension($step.Run).ToLowerInvariant()
    if ($kind -eq '.ps1') { $line = '"' + $psExe + '" -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' + $step.Run + '"' }
    elseif ($kind -eq '.exe') { $line = '"' + $step.Run + '"' }
    else { $line = 'call "' + $step.Run + '"' }
    foreach ($word in @($step.Words)) { $line += ' "' + $word + '"' }
    return ($line + ' > "' + $stepLog + '" 2>&1 < nul')
}
# The game runs: write down what this session's helper has to do (the plan), and start the helper. It is
# this same file with -TestRunner, hidden, as a process of its own, so closing the app's window does not
# end it. The tests that were left out get their note at once. Answers the helper's process number, or 0
# when no helper was needed.
function Start-TestsRunner($start, $gameRun, $button) {
    $startedText = $gameRun.StartTime.ToString('s')
    foreach ($one in @($start.LeftOut)) {
        try {
            Save-TestStatus $start.TestsDir $one.Id @{ last_session = [ordered]@{ session = $start.Session; started = $startedText; button = "$button"; left_out = "$($one.Left)"; counted = $false; why_not_counted = 'it was left out of this start' } }
        } catch {}
    }
    if (@($start.Running).Count -eq 0) { return 0 }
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
                        zomboid_dir = (Join-Path $env:USERPROFILE 'Zomboid'); tests_dir = $start.TestsDir; logs_dir = $start.LogsDir; tests = @($planTests.ToArray()) }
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

# ---------------------------------------------------------------- the helper that runs a session's steps (-TestRunner)
function Write-RunnerLog($line) {
    try { [IO.File]::AppendAllText($script:RunnerLogFile, ((Get-Date).ToString('s') + '  ' + $line + "`r`n"), $utf8NoBom) } catch {}
}
# Has the player reached the world? The game's own log says so: every line in console.txt carries the
# number of the frame it was written in, like "LOG  : General      f:0> ...", and that number stays 0
# through the start, the main menu and the loading, and counts up once the world runs (seen in the host
# PC's logs, game 42.22.2). This reads what is new in the file since the last look and answers yes when a
# line carries a frame above 0. The file of the game before may still be there when this starts: such a
# file is left alone until it changes, and then only what is new in it counts. The game also starts the
# file afresh in the middle of a session (it packs the old part away); a file that got shorter is read
# from its beginning.
function Read-ConsoleTail($tail) {
    if (-not (Test-Path -LiteralPath $tail.Path)) { return $false }
    $stream = $null
    try {
        $stream = New-Object IO.FileStream($tail.Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, ([IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete))
        $length = $stream.Length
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
        # Whole lines only, so a line that is still being written is read the next time.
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
# Ends a step together with everything it started (taskkill /T takes the whole tree of processes).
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
# Looks at a step that is running: has it ended, or is its time over?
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
function Hold-ProcessHandle($process) { [void]$process.Handle }
function Get-ProcessStartedAt($processId, $startedAt) {
    try {
        $process = [Diagnostics.Process]::GetProcessById([int]$processId)
        Hold-ProcessHandle $process
        $startsApartSeconds = [math]::Abs(($process.StartTime - $startedAt).TotalSeconds)
        if ($startsApartSeconds -gt $TESTS_SAME_PROCESS_START_SLACK_SEC) { return $null }
        return $process
    } catch { return $null }
}
function Wait-GameFullyExited($game) {
    $waited = [Diagnostics.Stopwatch]::StartNew()
    try { $hasFullyExited = [bool]$game.WaitForExit($TESTS_WAIT_FOR_GAME_FULLY_EXITED_SEC * 1000) } catch { $hasFullyExited = $true }
    $waitedSeconds = [int][math]::Round($waited.Elapsed.TotalSeconds)
    if ($hasFullyExited) { Write-RunnerLog "the game closed down completely $waitedSeconds s after it was seen to end" }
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
# The helper. It watches the game it was started for, starts each step when its moment has come (as the
# game starts, once the player is in the world, when the game has ended), ends what is still running when
# the game ends, and writes down what became of every test: status\<id>.json and logs\<session>\ in the
# tests folder. It works at below-normal priority, and so does everything it starts.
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
                                    State = 'waiting'; Proc = $null; StartedAt = $null; Result = 'not reached'; Good = $false; ExitCode = $null; Seconds = 0 })
            }
        }
        Write-RunnerLog "session $($plan.session): the game (process $($plan.game_pid)) was started with $($plan.button) at $(Get-TimeText $plan.game_started); tests: $((@($plan.tests | ForEach-Object { $_.id }) -join ', ')); $($steps.Count) step(s)"
        $game = Get-ProcessStartedAt $plan.game_pid $gameStart
        if (-not $game) { Write-RunnerLog 'the game had ended already when this helper looked for it' }
        $tail = @{ Path = (Join-Path "$($plan.zomboid_dir)" 'console.txt'); GameStart = $gameStartUtc; Looked = $false; Offset = -1; OldLength = 0; OldHead = '' }
        $worldAt = $null; $gameEnd = $null; $tooLong = $false
        $giveUpAt = (Get-Date).AddHours($TESTS_RUNNER_HOURS)
        while ($true) {
            $now = Get-Date
            $gone = $true
            if ($game) { try { $gone = $game.HasExited } catch { $gone = $true } }
            if ($gone) { $gameEnd = $now; break }
            if ($now -gt $giveUpAt) { $tooLong = $true; $gameEnd = $now; break }
            if (-not $worldAt -and (Read-ConsoleTail $tail)) {
                $worldAt = $now
                Write-RunnerLog "the player is in the world ($(Get-WholeSecondsBetween $gameStartUtc $now) s after the game started)"
            }
            foreach ($step in $steps) {
                if ($step.State -eq 'waiting') {
                    if ($step.When -eq 'start' -and ($now.ToUniversalTime() - $gameStartUtc).TotalSeconds -ge $step.AfterSec) { Start-TestStep $step $plan }
                    elseif ($step.When -eq 'in-world' -and $worldAt -and ($now.ToUniversalTime() - $worldAt.ToUniversalTime()).TotalSeconds -ge $step.AfterSec) { Start-TestStep $step $plan }
                } elseif ($step.State -eq 'running') { Watch-TestStep $step }
            }
            Start-Sleep -Milliseconds 1000
        }
        $gameSeconds = Get-WholeSecondsBetween $gameStartUtc $gameEnd
        $early = (-not $tooLong -and $gameSeconds -lt $TESTS_EARLY_EXIT_SEC)
        Write-RunnerLog $(if ($tooLong) { "the game is still open after $TESTS_RUNNER_HOURS hours: this helper ends its steps and stops" } else { "the game has ended, $gameSeconds s after it started" })
        # A game that closed this soon may have been kept from starting by an option for Java: the tests whose
        # options it carried are switched off at once, before anything else that takes time.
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
        if (-not $tooLong) {
            $exitSteps = @($steps | Where-Object { $_.State -eq 'waiting' -and $_.When -eq 'exit' })
            if ($game -and $exitSteps.Count -gt 0) { Wait-GameFullyExited $game }
            foreach ($step in $exitSteps) {
                if ($step.AfterSec -gt 0) { Start-Sleep -Milliseconds ([int]($step.AfterSec * 1000)) }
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
    } catch {
        $trouble = (Get-PlainText "$($_.Exception.Message)" 300) + " (line $($_.InvocationInfo.ScriptLineNumber))"
        Write-RunnerLog "this helper stopped with an error, so the session is not counted: $trouble"
        Save-NotesOfStoppedHelper $plan $steps $testsWithNote $trouble
        throw
    } finally {
        # Whatever went wrong above: nothing that this helper started is left running.
        foreach ($step in $steps) { if ($step.State -eq 'running' -and $step.Proc) { Stop-TestStep $step } }
    }
}

# ---------------------------------------------------------------- quiet check at Windows start (optional)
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

# ---------------------------------------------------------------- the helper for the tests that started with a game (no window)
if ($TestRunner) {
    try { Invoke-TestRunner $TestRunner }
    catch { Write-AppLog ("tests: the helper for a session's tests stopped: " + $_.Exception.Message + " (line " + $_.InvocationInfo.ScriptLineNumber + ")") }
    exit 0
}

# ---------------------------------------------------------------- the window
if ([Threading.Thread]::CurrentThread.GetApartmentState() -ne 'STA') {
    # WPF needs a single-threaded apartment; Windows PowerShell has one by default, but make sure.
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

# One copy at a time (the preview modes don't count).
$mutex = $null; $wakeEvent = $null; $undoEvent = $null
if (-not $isPreview -and -not $AutoTest) {
    if ($Continue -and (Test-AtHome)) { try { $null = Set-OwnShortcut '' } catch {} }
    $mutex = New-Object Threading.Mutex($false, 'Local\RVFriendsApp')
    $got = $false
    try { $got = $mutex.WaitOne($(if ($Continue) { 8000 } else { 0 })) } catch [Threading.AbandonedMutexException] { $got = $true }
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

# Colours. Light and dark follow the Windows app mode; with a Windows contrast theme on, every colour
# comes from that theme. All text/background pairs below are at least 4.5:1.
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
            <!-- A tick box whose label is more than plain text needs its name spelled out for screen readers
                 (Name = the label, HelpText = the smaller line under it). Keep them the same as the text shown. -->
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
            <!-- One tick box for each test goes into TestsPickList (Fill-TestsPick), with its name spelled out for
                 screen readers in the same way as the tick boxes above. -->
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

# Every named control, as $C.Name
$C = @{}
foreach ($n in 'Root', 'VersionText', 'Logo', 'Scroller', 'Page', 'IconBack', 'IconGlyph', 'Headline', 'BodyText', 'BusyBar', 'CardChanges', 'ChangesList', 'CardChecks', 'ChecksList',
    'CardWhat', 'WhatList', 'CardSteps', 'StepsList', 'Bar', 'BarText', 'BarHint', 'CardNotes', 'NotesTitle', 'NotesList', 'CardTests', 'TestsList', 'TestsBtn', 'CardJoin', 'JoinList', 'FullGuideBtn', 'CardSettings',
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

# State. Handlers change it through this one table.
$S = @{
    Demo = $isPreview; DemoName = ''; ChecksSig = ''; TestPhase = 0; View = $null; MainView = $null; Jobs = (New-Object System.Collections.ArrayList)
    Local = ''; Remote = ''; Changes = @(); UndoAfterDownload = $false
    Proc = $null; Log = (Join-Path $base 'setup-log.txt'); StopFile = (Join-Path $base 'stop-waiting.flag'); LogPos = 0; Lines = (New-Object System.Collections.ArrayList)
    Mode = ''; Step = ''; Steps = @{}; StepOrder = @(); Notes = (New-Object System.Collections.ArrayList); Fail = ''; Need = ''; ProgDone = -1; ProgTotal = 0; SaidPart = 0
    Facts = @{}; WorkStart = $null; Tick = 0; Asking = $false; CheckAtShow = $false; Settings = @{ zoom = 1.0; gameDir = ''; desktopLink = $false }; WinScale = 1.0; Closing = $false; LastGame = $null
    IsHost = $false; HostFrom = $null; HostVia = 'Host a game'; SteamAskAt = $null; SteamOkCount = 0; HostReaderWhy = ''
    Tests = @(); TestsAsked = @(); TestsStart = $null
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
    # Windows' own "make text bigger" setting (Settings > Accessibility > Text size)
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
        # A bigger window must not hang off the edge of the screen.
        if ($window.Left + $window.Width -gt $wa.Right) { $window.Left = [math]::Max($wa.Left, $wa.Right - $window.Width) }
        if ($window.Top + $window.Height -gt $wa.Bottom) { $window.Top = [math]::Max($wa.Top, $wa.Bottom - $window.Height) }
    }
}
# The app's button on the taskbar doubles as a progress bar: green while it works, yellow when it waits
# for the player or for Steam, red on a problem.
function Set-TaskProgress($state, $value) {
    try {
        if (-not $window.TaskbarItemInfo) { return }
        $window.TaskbarItemInfo.ProgressState = $state
        if ($state -in 'Normal', 'Paused', 'Error') { $window.TaskbarItemInfo.ProgressValue = [math]::Max(0.0, [math]::Min(1.0, [double]$value)) }
    } catch {}
}

# ---------------------------------------------------------------- building blocks for the screens
function New-Text($text, $size, $brush, $weight) {
    $t = New-Object System.Windows.Controls.TextBlock
    $t.Text = "$text"; $t.TextWrapping = 'Wrap'
    if ($size) { $t.FontSize = $size }
    if ($brush) { $t.Foreground = $B[$brush] }
    if ($weight) { $t.FontWeight = $weight }
    return $t
}
# A line with a small symbol on the left, a sentence, and an optional quieter second line.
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
    # Tell screen readers that the text changed (needs .NET 4.7.1 or newer; quietly skipped on older).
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
# Show one screen. $v: Icon, Title, Body, Cards (names), Primary/PrimaryDo, Secondary/SecondaryDo, Foot,
# Details (offer the details box), Approve (show the approve tick box), Busy (show the small "working"
# bar), Task (what the taskbar button shows: Paused or Error), Overlay (Settings and the guide: they
# don't replace the screen to go back to).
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
    # What a screen reader says for the headline: the title, then the text under it (no second full stop
    # after a title that already ends its sentence, like "Is Steam ready?" or "Checking for updates...").
    $headSays = "$($v.Title)"
    if ($headSays -notmatch '[.?!]$') { $headSays += '.' }
    [System.Windows.Automation.AutomationProperties]::SetName($C.Headline, ("$headSays $($v.Body)").Trim())
    $cards = @($v.Cards)
    if (-not $v.Overlay) {
        if ($v.Task) { Set-TaskProgress $v.Task 1 } elseif ($cards -notcontains 'Steps') { Set-TaskProgress 'None' 0 }
    }
    foreach ($n in 'Changes', 'Checks', 'What', 'Steps', 'Notes', 'Tests', 'Join', 'Settings', 'TestsPick') { Set-Show $C["Card$n"] ($cards -contains $n) }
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
    # Keyboard and screen reader users land on the headline; Enter presses the main button.
    Place-Actions
    try { [void]$C.Headline.Focus() } catch {}
    Say-Aloud $C.Headline
}
# Keep the buttons in view: under the content when everything fits, otherwise in a bar that stays put
# above the footer while the content scrolls.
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

# ---------------------------------------------------------------- the progress list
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
# done < 0 = "working, no number yet"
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

# ---------------------------------------------------------------- screens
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
    # On the host PC the second button is Host a game (the guide for joining stays one click away, below),
    # and the tests that start with the game are listed, when there are any.
    if ($S.IsHost) {
        $v.Secondary = 'H_ost a game'; $v.SecondaryDo = 'Do-Host'; $v.Foot = $HOST_FOOT
        Load-Tests
        if (Test-TestsCard) { Fill-Tests; $v.Cards = @($cards) + 'Tests' }
    }
    Show-View $v
    Update-PlayButton
}
# After Play on a player's PC. (On the host PC, Play ends on Show-Hosting: see Do-Play.)
function Show-Playing {
    Show-View @{ Icon = 'play'; Title = 'Starting Project Zomboid...'
        Body = 'Steam is opening the game. The first start takes a few minutes while about 500 mods load. Then: Join > Favorites > RV Friends SP Multiplayer.'
        Cards = @(); Primary = '_Close this window'; PrimaryDo = 'Do-Close'; Secondary = 'How to _join'; SecondaryDo = 'Show-Guide' }
}
function Show-Partial {
    Fill-Notes 'What we know'
    if ($S.Need -eq 'steam') {
        # The helper couldn't reach Steam at all, so nothing is downloading yet.
        Show-View @{ Icon = 'warn'; Title = 'Steam isn''t ready yet'
            Body = 'The mods come through Steam, and the setup couldn''t reach it. Open Steam and log in. When you can see your Library there, press Keep going.'
            Cards = $(if ($S.Notes.Count -gt 0) { @('Notes') } else { @() }); Primary = '_Keep going'; PrimaryDo = 'Start-Setup'; Secondary = '_Close'; SecondaryDo = 'Do-Close'; Details = $true; Task = 'Paused'
            Foot = 'Steam has to stay open while the mods download. This picks up where it left off.' }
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
        # On the host PC: Host a game takes the place of Try again (Check for updates, below, does the same).
        if ($S.IsHost) {
            $v.Secondary = 'H_ost a game'; $v.SecondaryDo = 'Do-Host'; $v.Foot = $HOST_FOOT + ' To look for updates again, press Check for updates below.'
            Load-Tests
            if (Test-TestsCard) { Fill-Tests; $v.Cards = @('Tests') }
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
    # Back from the list of tests: what was ticked there shows on the screen behind it.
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
        # A second copy of the game must not be started, and a game that is already open can't be made
        # ready for hosting afterwards: say so where the hint for hosting stands.
        $C.SecondaryBtn.IsEnabled = (-not $run)
        $C.FootNote.Text = $(if ($run) { $HOST_OPEN_FOOT } else { "$($S.View.Foot)" })
        Set-Show $C.FootNote ([bool]$C.FootNote.Text)
    }
}

# ---------------------------------------------------------------- starting the game on the host PC (Play and Host a game)
# The game folder as far as the app knows it now: the one from Settings, the one the last setup run found,
# or the one Steam's own lists point to.
function Get-GameDirNow {
    foreach ($known in "$($S.Settings.gameDir)", "$($S.Facts.game)") {
        $folder = $known.TrimEnd('\')
        if (Test-GameDir $folder) { return $folder }
    }
    return (Get-GameFolder (Get-SteamPath))
}
# Starts a program in its own folder. It gets this app's environment without PowerShell's own start-up
# note (that is of no use to it, and whatever it starts would take the note over too), plus the variables
# in $extraVars when there are any (those exist for the started program only, nowhere else on the PC),
# and $startLine as its arguments when there is one. Answers the number of the process it started and the
# moment it started (the two together name one process for good; a number alone is used again later).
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
# Steam as far as this PC shows it: 'closed' (no Steam program is running), 'ready' (it is running, and its
# own notes in the registry name that running program and a logged-in user) or 'open' (it is running and
# nothing more is known: still starting, at its log-in window, or its notes can't be read).
# Steam keeps those notes under ActiveProcess: pid is its own process, ActiveUser is the account that is
# logged in and 0 while nobody is. A Steam that was closed by force leaves both behind, which is why the
# process named there must be one that is running now.
function Get-SteamState {
    $steamNow = @(Get-Process -Name 'steam' -ErrorAction SilentlyContinue)
    if ($steamNow.Count -eq 0) { return 'closed' }
    try {
        $act = Get-ItemProperty -Path 'HKCU:\Software\Valve\Steam\ActiveProcess' -ErrorAction Stop
        if ([int64]$act.ActiveUser -ne 0 -and (@($steamNow | ForEach-Object { [int64]$_.Id }) -contains [int64]$act.pid)) { return 'ready' }
    } catch {}
    return 'open'
}
# While the app waits for Steam (looked at every two seconds). The game follows by itself once Steam's
# notes have said three times in a row that someone is logged in: a Steam that is just starting after it
# was closed by force shows its new process next to the OLD account for a moment, and one look could
# land on that. The game is never started on a guess: started before Steam is ready it carries on without
# Steam (SteamUtils.init in the game's code), which means without the Workshop mods. When Steam's notes
# stay silent, the app asks the person at the PC instead.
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
# The game was started on the host PC. After Host a game the screen says how to host. After Play it has
# the title a player sees after Play, and says that this game is ready for hosting.
function Show-Hosting {
    $C.NotesList.Children.Clear()
    $C.NotesTitle.Text = 'Good to know'
    $offerDetails = [bool]$S.HostReaderWhy
    # The tests that started with this game, when there are any, and the ones that had to be left out.
    if ($S.TestsStart) {
        if ($S.TestsStart.HelperTrouble) {
            [void](Add-Row $C.NotesList 'warn' 'WarnFg' 'The tests could not be looked after this time' 'The helper that runs them beside the game could not be started. The game itself is fine. Show details says why.' $null)
            $offerDetails = $true
        } else {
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
# $openedIt: the app started Steam itself just now (otherwise Steam was open but showed nobody logged in).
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
# Steam has been open for a while and its notes don't say that someone is logged in: the person at the
# PC can see what Steam is doing, so ask. (The game still follows by itself if the notes turn up.)
function Show-HostSteamAsk {
    Show-View @{ Icon = 'help'; Title = 'Is Steam ready?'
        Body = 'We can''t tell whether Steam has finished starting. Look at Steam: when you can see your Library there, press Start the game. If Steam is still loading or asks you to log in, finish that first.'
        Cards = @(); Primary = 'Start the _game'; PrimaryDo = 'Do-HostAnyway'; Secondary = '_Cancel'; SecondaryDo = 'Do-HostBack'; WaitForSteam = $true; SteamAsk = $true; Task = 'Paused'
        Foot = 'A game that starts before Steam is ready runs without Steam, and so without the mods.' }
}
# These screens name the button that was pressed ($S.HostVia: Play or Host a game).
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
    if (@($S.HostFrom.Cards) -contains 'Tests') { Load-Tests; Fill-Tests }      # an answer about a new test may have been given since
    Show-View $S.HostFrom
    Update-PlayButton
}
# The game folder, once ZombieBuddy's two files are in it. Otherwise nothing, after showing what is missing
# (a server started without them could not start at all). The "$null =" keeps anything those screens
# might hand back out of this function's answer.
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
# Host a game was pressed. (Play on the host PC goes the same way: see Do-Play.) $S.HostFrom is the screen
# to go back to, and $S.HostVia the name of the button, for the screens that follow.
function Do-Host {
    if ($S.Demo -or $S.Proc) { return }
    $S.HostFrom = $S.View; $S.HostVia = 'Host a game'
    Start-HostAsk
}
# Try again was pressed on a screen that followed Play or Host a game on the host PC.
function Do-HostAgain {
    if ($S.Demo -or $S.Proc) { return }
    Start-HostWay
}
# The way from either button to the game on the host PC. The game needs Steam with someone logged in.
# When Steam shows that, the game starts at once. When Steam is closed the app opens it first. In between
# (Steam is open but shows nobody logged in) it waits, and asks if that lasts.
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
# Start the game was pressed on the question screen: the person at the PC says that Steam is ready.
function Do-HostAnyway {
    if ($S.Demo -or $S.Proc) { return }
    if ((Get-SteamState) -eq 'closed') { Start-HostWay; return }      # Steam was closed in the meantime: open it again first
    Write-AppLog 'host: starting on the word of the person at the PC that Steam is ready'
    Start-HostGame
}
function Test-HostAgentFile($path) {
    try { return [bool]((Test-Path -LiteralPath $path) -and ((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ieq $HOST_AGENT_SHA256)) } catch { return $false }
}
# Lets the game's own Java start once (it only prints its version) with the very option the game is about
# to get. Answers '' when that went well, otherwise what went wrong. A Java that is handed an add-on it
# can't load doesn't start at all, and then the game would not start either: so it is tried out first.
# The try-out gets neither _JAVA_OPTIONS nor JDK_JAVA_OPTIONS, because the game's Java gets neither: the
# game's starter deletes the first, and the second is read by java.exe only, which the game doesn't use.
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
        # Both of its outputs are read while it runs: a program whose output nobody reads can stop on it,
        # which is the very fault this add-on is for.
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
# What the app puts on the game's start line on the host PC so that the reader runs: one option for Java, or ''
# when the reader can't be used. The game is then started without it, as it was before there was one, and
# $S.HostReaderWhy says why. The add-on must be ours byte for byte. It is used from this app's own folder
# and not from app\: a running game keeps the file open, and an update must still be able to replace app\.
function Get-HostAgentOption($gameDir) {
    $S.HostReaderWhy = ''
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
        # The game's starter turns its start line into this PC's own set of letters (its ANSI code page)
        # before Java gets it. A folder name that doesn't survive that would give Java a file that isn't there.
        $pcLetters = [Text.Encoding]::Default
        if ($readerOption.Contains('"') -or $pcLetters.GetString($pcLetters.GetBytes($readerOption)) -cne $readerOption) { throw "the name of this app's folder has letters that the game's starter can't pass on to Java ($jarHome)" }
        $startTrouble = Test-HostAgentStart $javaExe $gameDir $readerOption
        if ($startTrouble) { throw $startTrouble }
        return $readerOption
    } catch {
        $S.HostReaderWhy = "$($_.Exception.Message)"
        return ''
    }
}
# Starts the game the way Steam's Play button does (the same program, in the game folder, with the settings
# from ProjectZomboid64.json), plus two things: a variable for the server it will host (ZombieBuddy), and,
# on its start line, the reader for that server's error messages. The start line is that one option for
# Java and then a lone "--", which is where the game's starter ends the options for Java. When tests start
# with this game (New-TestsStart), the options for Java that they add follow the reader in front of the
# "--", and the ones for the hosted server follow ZombieBuddy's in the variable.
function Start-HostGame {
    if ($S.Demo -or $S.Proc) { return }
    if (Test-GameRunning) { Do-HostBack; return }
    $gameDir = Get-HostGameDir
    if (-not $gameDir) { return }
    $readerOption = Get-HostAgentOption $gameDir
    # Whatever goes wrong with the tests, the game starts: then without them, and the details say why.
    $S.TestsStart = $null
    $testsStart = $null
    try { $testsStart = New-TestsStart $gameDir $readerOption }
    catch {
        $testsStart = $null
        Write-AppLog ("tests: left out of this start, because they could not be made ready: " + $_.Exception.Message)
        Add-Detail ("$($S.HostVia): the tests were left out of this start: " + $_.Exception.Message)
    }
    $javaWords = @()
    if ($readerOption) { $javaWords += ('"' + $readerOption + '"') }
    if ($testsStart) { foreach ($testOption in @($testsStart.GameOptions)) { $javaWords += ('"' + $testOption + '"') } }
    $startLine = $(if ($javaWords.Count -gt 0) { ($javaWords -join ' ') + ' --' } else { '' })
    $serverOptions = $HOST_JAVA_OPTIONS
    if ($testsStart -and @($testsStart.ServerOptions).Count -gt 0) { $serverOptions += ' ' + (Get-ServerOptionsText $testsStart.ServerOptions) }
    $gameRun = $null
    try {
        $gameRun = Start-Program (Join-Path $gameDir 'ProjectZomboid64.exe') $gameDir @{ 'JDK_JAVA_OPTIONS' = $serverOptions } $startLine
    } catch {
        Add-Detail ("$($S.HostVia): couldn't start the game: " + $_.Exception.Message)
        Show-Problem 'The game couldn''t be started' ('Windows wouldn''t start Project Zomboid. ' + $_.Exception.Message) 'Do-HostAgain'
        return
    }
    Write-AppLog "host: started the game for hosting from $gameDir"
    if ($readerOption) { Write-AppLog "host: the game got the reader for its server's error messages (its start line: $startLine)" }
    else {
        Write-AppLog "host: the game was started WITHOUT the reader for its server's error messages: $($S.HostReaderWhy)"
        Add-Detail ("$($S.HostVia): the reader for the server's error messages was left out: " + $S.HostReaderWhy)
    }
    if ($testsStart) { Start-HostTests $testsStart $gameRun }
    Show-Hosting
}

# ---------------------------------------------------------------- tests that start with the game: the screens (host PC only)
# Looks the tests up afresh (the tests folder can change while the app is open) and keeps them in $S.Tests.
function Load-Tests {
    if ($S.Demo) { return }
    $S.Tests = @()
    if (-not $S.IsHost) { return }
    try {
        $gameNow = Get-GameDirNow
        $S.Tests = @(Get-Tests $gameNow '00000000-000000' ([bool]$gameNow))
    } catch { Write-AppLog ("tests: the tests could not be looked up: " + $_.Exception.Message) }
}
# The card with the tests shows when there is a test the person at the PC can do something about.
function Test-TestsCard { return (@($S.Tests | Where-Object { ('on', 'new', 'off', 'stopped') -contains $_.State }).Count -gt 0) }
# A test's last day the way a person says it: December 27.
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
# The list to tick: one tick box for each test that can run. Its label is the test's name, and the smaller
# line under it says what the test does, who asked for it and until when (for a screen reader: the name
# and the "more" of the tick box). Tests that can't run any more are named in one line under the boxes.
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
        # (Checked and Unchecked, not Click: a screen reader that flips a tick box for its user changes
        # the tick without a click. They are added after the tick is set, so setting it here stays silent.)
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
# A tick box in that list was ticked or unticked: keep the answer for that test (for the file it is now).
function Do-TestToggle($box) {
    if ($S.Demo) { return }
    $ticked = [bool]$box.IsChecked
    foreach ($one in @($S.Tests)) {
        if ("$($one.Id)" -ne "$($box.Tag)") { continue }
        if (($one.State -eq 'on') -eq $ticked) { continue }      # it shows what is kept already
        Set-TestAnswer $one.Id $one.Sha $ticked
        $one.State = $(if ($ticked) { 'on' } else { 'off' })
        Write-AppLog ("tests: $($one.Id) was switched " + $(if ($ticked) { 'on' } else { 'off' }) + ' in the list of tests')
    }
}
# The "Ask me" tick box changed (by the person at the PC, or because Show-Tests set it to what is kept).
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
# What a test adds and runs, word for word, for Show details.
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
# Play or Host a game was pressed, and there is a test that has not run before (or whose file has changed
# since): ask, once. Either answer goes on to the game.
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
# The first stop on the way from Play or Host a game to the game, on the host PC: a new test asks first.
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
# The game runs: hand the tests of this start to their helper, and note what went with the game.
function Start-HostTests($testsStart, $gameRun) {
    $testsStart.HelperTrouble = ''
    $helperId = 0
    try { $helperId = Start-TestsRunner $testsStart $gameRun $S.HostVia }
    catch {
        $testsStart.HelperTrouble = "$($_.Exception.Message)"
        Add-Detail ("$($S.HostVia): the helper that runs the tests beside the game could not be started: " + $testsStart.HelperTrouble)
    }
    $S.TestsStart = $testsStart
    $withGame = (@($testsStart.Running | ForEach-Object { $_.Id }) -join ', ')
    Write-AppLog ("tests: session $($testsStart.Session), started with the game: " + $(if ($withGame) { $withGame } else { 'none' }) +
        $(if ($testsStart.HelperTrouble) { '; their helper could NOT be started: ' + $testsStart.HelperTrouble } elseif ($helperId) { "; their helper is process $helperId" } else { '' }))
    foreach ($one in @($testsStart.LeftOut)) {
        Write-AppLog "tests: $($one.Id) was left out of this start: $($one.Left)"
        Add-Detail ("$($S.HostVia): the test ""$($one.Title)"" was left out of this start: $($one.Left)")
    }
}
# Made-up tests for the preview screens.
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

# ---------------------------------------------------------------- talking to GitHub (never blocks the window)
function Start-Web($url, $toFile, $then, $timeoutSec) {
    $wc = New-Object Net.WebClient
    $wc.Encoding = [Text.Encoding]::UTF8
    $wc.Headers['Cache-Control'] = 'no-cache'
    $wc.Headers['User-Agent'] = 'RVFriendsApp'
    $task = if ($toFile) { $wc.DownloadFileTaskAsync($url, $toFile) } else { $wc.DownloadStringTaskAsync($url) }
    [void]$S.Jobs.Add(@{ Wc = $wc; Task = $task; Then = $then; Until = (Get-Date).AddSeconds($timeoutSec); File = $toFile })
}
function Step-Web {
    foreach ($j in @($S.Jobs)) {
        if (-not $j.Task.IsCompleted) {
            if ((Get-Date) -gt $j.Until) { try { $j.Wc.CancelAsync() } catch {}; $j.Until = (Get-Date).AddSeconds(30) }
            continue
        }
        $S.Jobs.Remove($j)
        $result = $null; $err = ''
        if ($j.Task.IsFaulted -or $j.Task.IsCanceled) {
            $err = 'timed out'
            if ($j.Task.Exception) { $x = $j.Task.Exception; while ($x.InnerException) { $x = $x.InnerException }; $err = $x.Message }
        } elseif ($j.File) { $result = $true } else { $result = $j.Task.Result }
        try { $j.Wc.Dispose() } catch {}
        & $j.Then $result $err
    }
}
function Test-OldHelper {
    # A setup helper from a window that was closed mid-way may still be finishing its step.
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
    Start-Web ("$RAW_URL/version.txt?t=" + [DateTime]::UtcNow.Ticks) $null 'On-Version' 25
}
function On-Version($text, $err) {
    if ($S.Proc) { return }
    $remote = "$text".Trim()
    $S.Local = Get-LocalVersion; Set-VersionText
    if (-not (Test-Version $remote)) {
        $S.Remote = ''
        Add-Detail "Couldn't reach GitHub: $err"
        Write-AppLog ('check: no version came from GitHub: ' + (Get-PlainText $err 200))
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
    $zipFile = Join-Path $base 'download.zip'
    if (Test-Path -LiteralPath $zipFile) { Remove-Item -LiteralPath $zipFile -Force }
    Start-Web $ZIP_URL $zipFile 'On-Download' 240
}
function On-Download($ok, $err) {
    $zipFile = Join-Path $base 'download.zip'; $tmp = Join-Path $base 'download'
    try {
        if (-not $ok) { throw "The download didn't work ($err)." }
        if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Recurse -Force }
        [IO.Compression.ZipFile]::ExtractToDirectory($zipFile, $tmp)
        $top = @(Get-ChildItem -LiteralPath $tmp -Directory) | Select-Object -First 1
        if (-not $top -or -not (Test-Path -LiteralPath (Join-Path $top.FullName 'installer\RVFriendsAllInOne.ps1')) -or -not (Test-Version (Read-Text (Join-Path $top.FullName 'version.txt')))) { throw "The download didn't contain the setup." }
        $old = Join-Path $base 'app.old'
        if (Test-Path -LiteralPath $old) { Remove-Item -LiteralPath $old -Recurse -Force }
        if (Test-Path -LiteralPath $app) { Rename-Item -LiteralPath $app -NewName 'app.old' }
        try { Move-Item -LiteralPath $top.FullName -Destination $app }
        catch { if ((Test-Path -LiteralPath $old) -and -not (Test-Path -LiteralPath $app)) { Rename-Item -LiteralPath $old -NewName 'app' }; throw }
        Remove-Item -LiteralPath $old -Recurse -Force -ErrorAction SilentlyContinue
    } catch {
        Remove-Item -LiteralPath $zipFile, $tmp -Recurse -Force -ErrorAction SilentlyContinue
        Add-Detail ("Download problem: " + $_.Exception.Message)
        Set-StepState 'get' 'error'
        Show-Problem 'Couldn''t get the update' ('We couldn''t download the latest setup from Trevor''s page. ' + $_.Exception.Message + ' Check your internet connection and try again.') 'Start-Download'
        return
    }
    Remove-Item -LiteralPath $zipFile, $tmp -Recurse -Force -ErrorAction SilentlyContinue
    $S.Local = Get-LocalVersion; Set-VersionText
    Add-Detail "Downloaded version $($S.Local)"
    # Keep the app itself current: the shortcuts start the copy in the RVFriends folder.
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
    if ($restart -and -not $S.UndoAfterDownload) {
        # A newer app came with the update: start it and let it carry on with the setup.
        Add-Detail 'The app was updated too; restarting it.'
        $S.Closing = $true
        try { if ($mutex) { $mutex.ReleaseMutex(); $mutex.Dispose(); $script:mutex = $null } } catch {}
        Start-Self '-Continue'
        $window.Close()
        return
    }
    if ($S.UndoAfterDownload) { $S.UndoAfterDownload = $false; Start-Setup -UndoMode } else { Start-Setup }
}

# ---------------------------------------------------------------- running the setup helper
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
            # Whole lines only (the helper ends every message with a line break), so a line that is still
            # being written, or a character of several bytes, is never cut in two.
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
        'FACT' { $j = $rest.IndexOf('|'); if ($j -gt 0) { $S.Facts[$rest.Substring(0, $j)] = $rest.Substring($j + 1) } }
        'PROGRESS' {
            $nums = $rest -split '\|'
            if ($nums.Count -ge 2) {
                $S.ProgDone = [int]$nums[0]; $S.ProgTotal = [int]$nums[1]
                if ($S.Step -eq 'mods') {
                    $part = [int][math]::Floor(4 * $S.ProgDone / [math]::Max(1, $S.ProgTotal))
                    if ($S.ProgDone -ge $S.ProgTotal) { Set-Bar $S.ProgDone $S.ProgTotal "All $($S.ProgTotal) mods are downloaded and up to date" '' }
                    else {
                        Set-Bar $S.ProgDone $S.ProgTotal "Downloaded $($S.ProgDone) of $($S.ProgTotal) mods" 'Steam is downloading the rest. You can watch the speed in Steam under Downloads. Big mods can sit on one number for a while.'
                        if ($S.MainView -and -not $S.MainView.Secondary) {
                            $S.MainView.Secondary = '_Finish later'; $S.MainView.SecondaryDo = 'Do-FinishLater'
                            if ([object]::ReferenceEquals($S.View, $S.MainView)) { $C.SecondaryBtn.Content = '_Finish later'; $C.SecondaryBtn.IsEnabled = $true; Set-Show $C.SecondaryBtn $true }
                        }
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
            # A file of the setup itself is missing: Try again fetches a fresh copy before it runs the setup.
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
# Play was pressed. On a player's PC the app asks Steam to start the game. On the host PC it starts the
# game itself, the way Host a game does (Start-HostWay). Nothing tells the app whether the person is
# about to host, and a game that Steam started hosts a server without the mods' Java parts and without
# the reader for its error messages. On 2026-12-12 a game on the host PC that had been started through
# Steam (the app's log shows no Host a game for it; most likely it was this Play) was used for hosting,
# although this screen said to press Host a game for that. So on that PC neither button is the wrong
# one any more.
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
    foreach ($j in @($S.Jobs)) { try { $j.Wc.CancelAsync(); $j.Wc.Dispose() } catch {} }
    $S.Jobs.Clear()
}
function Show-UndoAsk {
    Show-View @{ Icon = 'settings'; Title = 'Undo the setup'; Body = 'This puts back every file the setup changed, from the backups it made. Your Steam Workshop subscriptions stay.'
        Cards = @(); Primary = '_Undo the setup...'; PrimaryDo = 'Do-Undo'; Secondary = '_Cancel'; SecondaryDo = 'Start-Check' }
}
function Show-InFront {
    if ($window.WindowState -eq 'Minimized') { $window.WindowState = 'Normal' }
    if (-not $window.IsActive) { [void]$window.Activate() }
    if (-not $window.IsActive) { $window.Topmost = $true; $window.Topmost = $false }
}
function Do-Wake {
    Show-InFront
    if ($undoEvent -and $undoEvent.WaitOne(0) -and -not $S.Proc -and -not ($S.View -and $S.View.Overlay)) { Stop-WebJobs; Show-UndoAsk }
}
function Ensure-Shortcuts {
    if (-not (Test-AtHome)) { return }      # running from somewhere else (a test copy): leave shortcuts alone
    try {
        $desc = 'Update the RV Friends mod setup, then start Project Zomboid'
        $menu = Join-Path ([Environment]::GetFolderPath('Programs', 'DoNotVerify')) 'RV Friends Zomboid.lnk'
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($menu))
        Set-Shortcut $menu '' $desc
        $desk = Join-Path ([Environment]::GetFolderPath('Desktop', 'DoNotVerify')) 'RV Friends Zomboid.lnk'
        # Once on the desktop (and whenever an older shortcut of ours is there); if the player deletes it, it stays gone.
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

# ---------------------------------------------------------------- preview screens (made-up data, nothing is changed)
function Show-Demo($name) {
    $S.Local = '2026.12.12.1'; $S.Remote = '2026.12.20.1'; Set-VersionText
    $S.Notes.Clear(); $S.Facts = @{ items = '449'; mods = '511' }; $S.Need = ''; $S.IsHost = $false
    $S.Tests = @(); $S.TestsAsked = @(); $S.TestsStart = $null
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
$DEMOS = 'checking', 'welcome', 'update', 'working', 'checkup', 'ready', 'readynotes', 'playing', 'host', 'hosting', 'hostplay', 'hostplain', 'hosttests', 'testsask', 'tests', 'hostingtests', 'hoststeam', 'hostask', 'partial', 'steam', 'needgame', 'gameopen', 'offline', 'problem', 'details', 'undone', 'guide', 'settings'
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

# Test run without a person. The plan lists the runs, in turn: bare = the setup helper with no game folder
# given; download = fetch the repo first, then the same; setup = the helper with the game folder from
# RVF_TEST_GAME; undo = the undo helper. After each run the screen it ended on is written to the
# -AutoTest file as  run<number>|<screen title>|<need>|<failure>|<notes shown>.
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
        'download' { Start-Download }
        'setup'    { $S.Settings.gameDir = "$env:RVF_TEST_GAME"; Start-Setup }
        'undo'     { $S.Settings.gameDir = "$env:RVF_TEST_GAME"; Start-Setup -UndoMode }
        default    { Start-Setup }
    }
}

# ---------------------------------------------------------------- wiring
function Invoke-Safe($what) {
    try { if ($what) { & $what } }
    catch {
        Write-AppLog ("ERROR " + $_.Exception.Message + " line " + $_.InvocationInfo.ScriptLineNumber)
        try { Add-Detail ("App error: " + $_.Exception.Message + " (line " + $_.InvocationInfo.ScriptLineNumber + ")"); Show-Problem 'Something went wrong in the app' ($_.Exception.Message) 'Start-Check' } catch { Show-Fatal $_; $window.Close() }
    }
}
$C.PrimaryBtn.Add_Click({ Invoke-Safe $S.View.PrimaryDo })
$C.SecondaryBtn.Add_Click({ Invoke-Safe $S.View.SecondaryDo })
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
    } catch { $C.StartupBox.IsChecked = (Test-Path -LiteralPath $link) }
}
$C.StartupBox.Add_Checked({ Invoke-Safe 'Do-StartupBox' })
$C.StartupBox.Add_Unchecked({ Invoke-Safe 'Do-StartupBox' })
function Step-Zoom($by) {
    if ($by -eq 0) { $S.Settings.zoom = 1.0 } else { $S.Settings.zoom = [math]::Min(1.6, [math]::Max(0.9, [math]::Round($S.Settings.zoom + $by, 2))) }
    Set-Zoom; Save-Settings
}
# (Handler arguments are named $src and $ev on purpose: PowerShell ignores case, so $s would hide $S.)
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
# Once the first screen is drawn: make sure the window is really in front of the player. The shortcut and
# the updater start this process minimised or hidden (to keep PowerShell's console out of sight). On the
# Windows versions tested that does not reach this window (tools\check.ps1 -Starts), but Windows doesn't
# promise it, so a window that opened minimised or behind the others is put right here, and noted in the log.
$window.Add_ContentRendered({
    try {
        $openedAs = "$($window.WindowState)"; $openedActive = $window.IsActive
        # Windows sometimes refuses to hand over the keyboard to a program that just started; then at
        # least put the window on top of the others, so it isn't hiding behind them.
        Show-InFront
        if ($openedAs -eq 'Minimized' -or -not $openedActive) { Write-AppLog "start: the window opened as $openedAs, in front: $openedActive; now in front: $($window.IsActive)" }
        if (-not $isPreview -and -not $AutoTest) { Write-AppLog "start: the window showed $([math]::Round(([DateTime]::UtcNow - (Get-Process -Id $PID).StartTime.ToUniversalTime()).TotalSeconds, 1)) s after this process began" }
    } catch {}
})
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
    # Icon: next to this file (repo copy) or in the RVFriends folder.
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
