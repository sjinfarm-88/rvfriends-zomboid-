# Checks run before a change goes out to players. GitHub runs all of them on a Windows test PC for every
# change (.github\workflows\check.yml). The first four also run on your own PC:  powershell -File tools\check.ps1
#   1. every script parses in this PowerShell, and is plain ASCII (Windows PowerShell 5.1 misreads
#      other characters in files without a BOM),
#   2. version.txt and the top entry of CHANGES.txt agree,
#   3. the download zip holds the current RVFriends.bat,
#   4. the only jar files in here are our own add-ons, byte for byte as tested (other authors' jars never go
#      in), and every mod bundled in installer\ is on the mod list and installed by the setup,
#   5. -Screens <folder>: the app draws every screen in light, dark and contrast colours (pictures saved),
#   6. -Starts: the app window really shows, as a normal window, when it is started the way the updater
#      (hidden) and the shortcuts (minimised) start it, and no console window is left on screen or in the
#      taskbar. Those start-up wishes are meant for PowerShell's console and must not reach the app
#      window. Uses the preview screens, so nothing is changed.
#   7. -FirstStart (GitHub's test PC only): what a new player does. It unpacks the download, double-clicks
#      RVFriends.bat, and checks that the updater and the app arrive from GitHub, the app opens by itself
#      on its Welcome screen, both shortcuts are made, a second start bows out, closing the window ends
#      the app, the shortcut opens it again, an update that brings a newer app is downloaded and the app
#      replaces itself and carries on (Install is pressed by its name, as a screen reader would), and
#      RVFriends-Undo.bat opens the Undo question. It makes the real shortcuts (and removes them again),
#      so it refuses to run anywhere else.
#      -StartShots <folder> keeps pictures of the whole screen from 6 and 7.
#   8. -Access: what a screen reader and the keyboard get. It opens every preview screen and asks Windows
#      (UI Automation, the interface Narrator uses) about each button, tick box, text box, progress bar and
#      picture: each must have a name to read out, and each one you can act on must be reachable with
#      the keyboard. It lists what would be read out. Uses the preview screens, so nothing is changed.
#   9. -Helper: the app and the setup helper work together from start to finish. On a PC without Steam it
#      builds a pretend Steam library and a pretend user folder in a temporary folder, then runs: no game
#      found, Steam not ready, a missing game file, a missing setup file, the whole setup twice, and undo,
#      and checks every file the setup should have changed or put back. It runs the real setup helper, so
#      it refuses to run on a PC that has Steam (it is meant for GitHub's test PC).
#      -HelperShots <folder> also saves a picture of the screen each run ended on.
#  10. -HostStart: Play and Host a game on the PC that hosts the server, and Play on a player's PC. On a
#      PC without Steam it builds a stand-in game and a stand-in Steam (two small programs that write
#      down how they were started; the stand-in Steam also keeps Steam's notes in the registry the way
#      the real one does), tells Windows to hand steam:// links to a third stand-in, and presses the
#      buttons by their names: a player's PC has no Host a game button, and its Play hands Windows the
#      link steam://rungameid/108600 and starts nothing itself; on the host PC, with someone logged in
#      to Steam, Host a game starts the game in the game folder with JDK_JAVA_OPTIONS set for that one
#      process (a program that the game starts sees it too) and with the host add-on of 11 on its start
#      line: one option for Java and then a lone "--", from the app's own copy of the jar; Play on the
#      host PC starts the game in exactly that way too, and never through Steam's link; the stand-in
#      game has a real Java of its own in jre64 (a copy of the Java kit in JAVA_HOME), on which the app
#      tries the add-on out first, and what the PC itself holds in _JAVA_OPTIONS doesn't mislead that
#      try-out; with a Java that can't load add-ons, or a jar that isn't ours, the game is started
#      without the add-on and the screen says what to do if the server stops; both buttons are switched
#      off while the game is open; with Steam open but nobody logged in the app waits, then asks, and
#      starts only when told; with Steam closed it opens Steam first, doesn't take what a Steam closed
#      by force left behind for a login, and starts the game by itself once someone is logged in;
#      without Steam's program, or without ZombieBuddy's files in the game folder, it explains instead
#      of starting anything, names the button that was pressed, and Try again goes on with that one;
#      and last, from the button to a server that gets through: the game is then the stand-in starter
#      with the stand-in game and server of 11, and hosting in it finishes with the add-on and stops
#      after 15 downloads without it. It writes stand-in notes into Steam's corner of the registry and
#      an entry for steam:// links (and removes them), so it refuses to run on a PC that has Steam.
#      Also here: the tests that start with the game on the host PC (docs\MAINTAINING.md, "Tests that
#      start with the game"). A player's PC shows and starts nothing of them; with an empty tests
#      folder the host PC starts the game to the letter as before; new tests ask once, and Yes starts
#      the game with their options for Java behind the reader and with their options for the server in
#      the variable; a test whose option can't go with the game's own is found by a try-out on the
#      game's own Java and left out; the steps run hidden, at the start, once the game's console.txt
#      shows the world, and when the game has ended, and a step that runs until then is ended with the
#      game; the helper outlives the app's window; a game that closes within seconds switches the test
#      off whose option it carried; the tick boxes in the list of tests work without a click; with "Ask
#      me" unticked only a test that changes how Java runs still asks; and in the last case a test's
#      option reaches the Java inside the stand-in starter, which names its log after its own process.
#  11. -HostAgent: the small Java add-on that the Host a game button gives the game
#      (gui\RVFriendsHostAgent.jar, source in hostagent\). The game starts its server as a second
#      program and reads what that says, but never its error messages; Windows holds 4120 unread bytes of
#      those, and a server that has written that much stops for good (the Host screen stays on
#      "Downloaded X of Y"). With a Java kit (JAVA_HOME) this builds a stand-in game and a stand-in
#      server that talk the way the real ones do, and checks: without the add-on the server stops, and
#      exactly where the arithmetic says; with it (the jar in here, and one built fresh from the source)
#      the server gets through, twice in one game; a server that is handed the add-on too leaves it
#      idle; every error message is kept in a file next to coop-console.txt; the same holds for a
#      stand-in of ProjectZomboid64.exe, which starts Java inside its own process and takes the add-on
#      from its start line (what stands in front of a lone "--"), as the real starter does; the add-on
#      can be loaded into a running game before Host is pressed; and a server that is already stuck is
#      let go when the add-on is loaded into its game.
#   The folders these tests make have spaces and brackets in their names, like "Program Files (x86)" and
#   the user folder of someone called "John Smith".
#   -EchoScreens also prints small copies of the pictures into the output as text (for reading a test
#   run's pictures from its log when the picture download isn't reachable).
param([string]$Screens = '', [switch]$Starts, [switch]$FirstStart, [string]$StartShots = '', [switch]$Access, [switch]$Helper, [string]$HelperShots = '', [switch]$HostStart, [switch]$HostAgent, [switch]$EchoScreens)

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$fail = 0
function Good($m) { Write-Host "  ok    $m" -ForegroundColor Green }
function Bad($m)  { Write-Host "  FAIL  $m" -ForegroundColor Red; $script:fail++ }
function Note($m) { Write-Host "  info  $m" -ForegroundColor Gray }
function Check($ok, $m) { if ($ok) { Good $m } else { Bad $m } }
function Hash256($path) { return (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLower() }
function Read-All($path) {
    if (-not (Test-Path -LiteralPath $path)) { return $null }
    $stream = New-Object IO.FileStream($path, [IO.FileMode]::Open, [IO.FileAccess]::Read, ([IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete))
    try { return (New-Object IO.StreamReader($stream)).ReadToEnd() } finally { $stream.Dispose() }
}
function Put-File($path, $text) {
    $dir = Split-Path $path -Parent
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    [IO.File]::WriteAllText($path, $text)
}
function Find-Text($path, $pattern) { if (("" + (Read-All $path)) -match $pattern) { return $Matches[1] }; return '' }

Write-Host "PowerShell $($PSVersionTable.PSVersion)"
foreach ($f in (Get-ChildItem -LiteralPath $root -Recurse -File | Where-Object { $_.Extension -in '.ps1', '.bat' -and $_.FullName -notmatch '\\\.git\\' })) {
    $rel = $f.FullName.Substring($root.Length + 1)
    $bytes = [IO.File]::ReadAllBytes($f.FullName)
    if ([Text.Encoding]::GetEncoding('iso-8859-1').GetString($bytes) -match '[^\x00-\x7F]') { Bad "$rel has non-ASCII characters" } else { Good "$rel is plain ASCII" }
    if ($f.Extension -eq '.ps1') {
        $toks = $null; $errs = $null
        [void][System.Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$toks, [ref]$errs)
        if ($errs) { Bad "$rel does not parse: line $($errs[0].Extent.StartLineNumber): $($errs[0].Message)" } else { Good "$rel parses" }
    }
}

$ver = ([IO.File]::ReadAllText((Join-Path $root 'version.txt'))).Trim()
$top = (Get-Content -LiteralPath (Join-Path $root 'CHANGES.txt') -TotalCount 1)
if ($top -match '^(\d{4}\.\d{1,2}\.\d{1,2}\.\d+)\s+\S' -and $Matches[1] -eq $ver) { Good "version.txt ($ver) matches the top of CHANGES.txt" }
else { Bad "version.txt says $ver but CHANGES.txt starts with: $top" }

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$ZIP_HOLDS = @{ 'RVFriends/RVFriends.bat' = 'RVFriends.bat'; 'RVFriends/READ ME FIRST.txt' = 'docs\READ ME FIRST.txt' }
$zipSeen = @{}
$zip = [IO.Compression.ZipFile]::OpenRead((Join-Path $root 'download\RVFriends-Updater.zip'))
try {
    foreach ($e in $zip.Entries) {
        $inZip = $e.FullName.Replace('\', '/')
        if ($inZip -eq 'RVFriends/') { continue }
        if (-not $ZIP_HOLDS.ContainsKey($inZip)) { Bad "download\RVFriends-Updater.zip holds $inZip, which does not belong in it: rebuild the zip"; continue }
        $zipSeen[$inZip] = $true
        $ms = New-Object IO.MemoryStream; $st = $e.Open(); $st.CopyTo($ms); $st.Dispose()
        $same = [Convert]::ToBase64String($ms.ToArray()) -eq [Convert]::ToBase64String([IO.File]::ReadAllBytes((Join-Path $root $ZIP_HOLDS[$inZip])))
        if ($same) { Good "the download zip holds the current $($e.Name)" } else { Bad "download\RVFriends-Updater.zip holds an older $($e.Name): rebuild the zip" }
    }
} finally { $zip.Dispose() }
foreach ($k in @($ZIP_HOLDS.Keys | Sort-Object)) { if (-not $zipSeen.ContainsKey($k)) { Bad "download\RVFriends-Updater.zip has no $k" } }

# Our own add-ons are the only jar files allowed in here: other authors' jars never go in (their fixes are
# shipped as patches). ZombieBuddy approves a jar by its fingerprint, so one changed byte would bring its
# question back for every player. After rebuilding an add-on, put its new SHA-256 here.
$OUR_JARS = @{
    'installer\RVFriendsTBFreezeFix\42\media\java\RVFriendsTBFreezeFix.jar' = '31672740378d79d430cf9654deec7567d52dd1475a86b2ea84dec99b40bb5972'
    'installer\RVFriendsHeldItemsFix\42\media\java\client\RVFriendsHeldItemsFix.jar' = '363095f9d86dfdd9f728eee8107202e865a25de4684896a056a53429b2c593f1'
    'installer\RVFriendsRecoil\42\media\java\client\RVFriendsRecoil.jar' = '0527e38abdab3a50fd60100b0dbd58ed8824603e0e5adf2e5a5cd5023b6b76f7'
    'gui\RVFriendsHostAgent.jar' = 'ceb92de7d36a65b6efbfaaf858952d088b4912d3dacc654027c9c32621c09558'      # the host PC's add-on, see 11
}
foreach ($f in (Get-ChildItem -LiteralPath $root -Recurse -File | Where-Object { $_.Extension -eq '.jar' -and $_.FullName -notmatch '\\\.git\\' })) {
    $rel = $f.FullName.Substring($root.Length + 1)
    if (-not $OUR_JARS.ContainsKey($rel)) { Bad "$rel is a jar that isn't one of ours: other authors' jars must not be in here" }
    elseif ((Hash256 $f.FullName) -ne $OUR_JARS[$rel]) { Bad "$rel has changed: its fingerprint isn't the one written in tools\check.ps1" }
    else { Good "$rel is our own add-on, byte for byte as tested" }
}
foreach ($k in @($OUR_JARS.Keys)) { if (-not (Test-Path -LiteralPath (Join-Path $root $k))) { Bad "$k is missing" } }
# The app hands the game the host add-on only when the file is the one it expects, byte for byte.
if ([IO.File]::ReadAllText((Join-Path $root 'gui\RVFriendsApp.ps1')) -match "(?m)^\`$HOST_AGENT_SHA256\s*=\s*'([0-9a-fA-F]{64})'") {
    Check ($Matches[1].ToLower() -eq $OUR_JARS['gui\RVFriendsHostAgent.jar']) 'the app expects exactly the host add-on that is in gui\ (its fingerprint in gui\RVFriendsApp.ps1)'
} else { Bad 'gui\RVFriendsApp.ps1 no longer names the fingerprint of the host add-on ($HOST_AGENT_SHA256)' }
$listedMods = @(([IO.File]::ReadAllText((Join-Path $root 'installer\playset-mods.txt'))).Trim() -split ';' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
$setupText = [IO.File]::ReadAllText((Join-Path $root 'installer\RVFriendsAllInOne.ps1'))
foreach ($d in (Get-ChildItem -LiteralPath (Join-Path $root 'installer') -Directory)) {
    $mi = Join-Path $d.FullName '42\mod.info'
    if (-not (Test-Path -LiteralPath $mi)) { continue }
    $modId = ("" + (Get-Content -LiteralPath $mi | Where-Object { $_ -like 'id=*' } | Select-Object -First 1) -replace '^id=', '').Trim()
    if ($modId -ne $d.Name) { Bad "installer\$($d.Name): its mod.info says id=$modId, which must be the folder's name" }
    elseif ($listedMods -notcontains $modId) { Bad "our mod $modId is bundled but isn't on the mod list (installer\playset-mods.txt)" }
    elseif ($setupText -notmatch ("id\s*=\s*'" + [regex]::Escape($modId) + "'")) { Bad "our mod $modId is bundled but the setup doesn't install it (`$LOCAL_MODS in installer\RVFriendsAllInOne.ps1)" }
    else { Good "our mod $modId is bundled, on the mod list and installed by the setup" }
}
foreach ($d in (Get-ChildItem -LiteralPath (Join-Path $root 'installer') -Directory)) {
    $mi = Join-Path $d.FullName '42\mod.info'
    if (("" + (Read-All $mi)) -notmatch '(?m)^javaJarFile=') { continue }
    $inInfo = Find-Text $mi '(?m)^modversion=(\S+)'
    $mains = @(Get-ChildItem -LiteralPath (Join-Path $d.FullName '42\src') -Recurse -File -Filter 'Main.java' -ErrorAction SilentlyContinue)
    $inJava = $(if ($mains.Count -eq 1) { Find-Text $mains[0].FullName 'String VERSION = "([^"]+)"' } else { '' })
    if ($inInfo -and $inInfo -ceq $inJava) { Good "$($d.Name) is version $inInfo in its mod.info and in what its jar prints (VERSION in its Main.java)" }
    else { Bad "$($d.Name) is version '$inInfo' in its mod.info but '$inJava' in what its jar prints (VERSION in its Main.java): the two must be the same" }
}
$agentInJava = Find-Text (Join-Path $root 'hostagent\src\rvfriends\hostagent\HostAgent.java') 'String VERSION = "([^"]+)"'
$agentInJar = Find-Text (Join-Path $root 'hostagent\MANIFEST.MF') '(?m)^Implementation-Version:\s*(\S+)'
if ($agentInJava -and $agentInJava -ceq $agentInJar) { Good "the host add-on is version $agentInJava in its source and in the manifest its jar is built with (hostagent\MANIFEST.MF)" }
else { Bad "the host add-on is version '$agentInJava' in its source (VERSION in HostAgent.java) but '$agentInJar' in hostagent\MANIFEST.MF: the two must be the same" }
$fixesAt = [Array]::IndexOf($listedMods, 'RVFriendsFixes')
foreach ($first in 'SWMG', 'Fletcher', 'LetMeDrive') {
    $at = [Array]::IndexOf($listedMods, $first)
    if ($at -ge 0 -and $at -lt $fixesAt) { Good "on the mod list $first comes before RVFriendsFixes, which wraps a function of it (the game loads the mods' Lua in the list's order)" }
    else { Bad "on the mod list (installer\playset-mods.txt) $first must come before RVFriendsFixes, which wraps a function of it: the game loads the mods' Lua in the list's order" }
}
$scriptsDir = Join-Path $root 'installer\RVFriendsFixes\42\media\scripts'
$vanScripts = @(Get-ChildItem -LiteralPath $scriptsDir -Recurse -File -Filter '*.txt' | Where-Object { (Read-All $_.FullName) -match '(?m)^\s*model\s+MZL_' })
if ($vanScripts.Count -eq 0) { Bad 'RVFriendsFixes has no script any more that changes a model of Motorious Zone Interiors (model MZL_... in installer\RVFriendsFixes\42\media\scripts): the cargo van''s size fix is gone' }
foreach ($f in $vanScripts) {
    $asGame = $f.FullName.Substring($scriptsDir.Length + 1).Replace('\', '/').ToLowerInvariant()
    if ([string]::CompareOrdinal($asGame, 'mzinteriorslids_models.txt') -gt 0 -and -not $f.Name.ToLowerInvariant().StartsWith('template_')) { Good "the script $($f.Name) is read after MZInteriorsLids_models.txt, whose models it changes (the game reads all mods' scripts in the order of their names in small letters)" }
    else { Bad "the script $($f.Name) must be read after MZInteriorsLids_models.txt, whose models it changes: the game reads all mods' scripts in the order of their names in small letters (names that begin with template_ first), so give it a name that sorts after mzinteriorslids_models.txt" }
}
$previewLine = [regex]::Match(("" + (Read-All (Join-Path $root 'gui\RVFriendsApp.ps1'))), '(?m)^\$DEMOS\s*=\s*(.+)$').Groups[1].Value.Trim()
$previewNames = @([regex]::Matches($previewLine, "'([a-z]+)'") | ForEach-Object { $_.Groups[1].Value })
if ($previewNames.Count -eq 0 -or $previewNames.Count -ne [regex]::Matches($previewLine, "'[^']*'").Count -or $previewLine.EndsWith(',')) {
    Bad "the app's list of preview screens (`$DEMOS in gui\RVFriendsApp.ps1) must be one line of names in small letters only: -Access reads it that way and would leave any other name out without a word"
} else { Good "the app's list of preview screens is one line of $($previewNames.Count) names in small letters, as -Access reads it" }
$docNames = @()
if (("" + (Read-All (Join-Path $root 'docs\MAINTAINING.md'))) -match '-Demo ([a-z]+)` \(also ([^;)]*)') { $docNames = @($Matches[1]) + @([regex]::Matches($Matches[2], '`([a-z]+)`') | ForEach-Object { $_.Groups[1].Value }) }
$notInDoc = @($previewNames | Where-Object { $docNames -notcontains $_ })
$notInApp = @($docNames | Where-Object { $previewNames -notcontains $_ })
if ($docNames.Count -eq $previewNames.Count -and $notInDoc.Count -eq 0 -and $notInApp.Count -eq 0) { Good "docs\MAINTAINING.md names the same $($previewNames.Count) preview screens as the app" }
else { Bad ("docs\MAINTAINING.md does not name the app's preview screens as they are (its line with -Demo welcome)" + $(if ($notInDoc) { '; missing there: ' + ($notInDoc -join ', ') } else { '' }) + $(if ($notInApp) { '; not in the app: ' + ($notInApp -join ', ') } else { '' })) }

$ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$appFile = Join-Path $root 'gui\RVFriendsApp.ps1'
function Write-Pictures($folder) {
    Add-Type -AssemblyName System.Drawing
    $jpg = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' }
    $q = New-Object System.Drawing.Imaging.EncoderParameters(1)
    $q.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter([System.Drawing.Imaging.Encoder]::Quality, [long]82)
    foreach ($png in (Get-ChildItem -LiteralPath $folder -Filter *.png)) {
        $src = [System.Drawing.Image]::FromFile($png.FullName)
        $shrink = $(if ($src.Width -gt 1400) { 2 } else { 1 })     # the app's screens are drawn at double size
        $bmp = New-Object System.Drawing.Bitmap([int]($src.Width / $shrink), [int]($src.Height / $shrink))
        $g = [System.Drawing.Graphics]::FromImage($bmp); $g.InterpolationMode = 'HighQualityBicubic'
        $g.DrawImage($src, 0, 0, $bmp.Width, $bmp.Height); $g.Dispose(); $src.Dispose()
        $ms = New-Object IO.MemoryStream; $bmp.Save($ms, $jpg, $q); $bmp.Dispose()
        $b64 = [Convert]::ToBase64String($ms.ToArray())
        for ($i = 0; $i -lt $b64.Length; $i += 3000) { Write-Host ("@@IMG|{0}|{1}" -f $png.BaseName, $b64.Substring($i, [math]::Min(3000, $b64.Length - $i))) }
    }
}
if ($Screens) {
    $shotBase = Join-Path ([IO.Path]::GetTempPath()) ('rvf screens ' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
    $shotKeep = [Environment]::GetEnvironmentVariable('RVF_BASE')
    $ownBase = Join-Path $env:LOCALAPPDATA 'RVFriends'
    $ownBaseThere = Test-Path -LiteralPath $ownBase
    try {
        $env:RVF_BASE = $shotBase
        foreach ($t in 'light', 'dark', 'contrast') {
            & $ps -NoProfile -ExecutionPolicy Bypass -File $appFile -Shot $Screens -Theme $t
            if ($LASTEXITCODE -eq 0) { Good "every screen draws ($t)" } else { Bad "drawing the screens failed ($t)" }
        }
    } finally {
        [Environment]::SetEnvironmentVariable('RVF_BASE', $shotKeep)
        Remove-Item -LiteralPath $shotBase -Recurse -Force -ErrorAction SilentlyContinue
    }
    if (-not $ownBaseThere) { Check (-not (Test-Path -LiteralPath $ownBase)) "drawing the screens left this PC without the app's own folder, as it was ($ownBase)" }
    if ($EchoScreens) { Write-Pictures $Screens }
}

# ---------------------------------------------------------------- windows on screen (used by 6, 7, 8 and 10)
if ($Starts -or $FirstStart -or $Access -or $HostStart) {
    if (-not ('RVFTest.Win32' -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;
namespace RVFTest {
    public static class Win32 {
        delegate bool EnumProc(IntPtr h, IntPtr l);
        [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc cb, IntPtr l);
        [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
        [DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);
        [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
        [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern int GetLongPathName(string path, StringBuilder full, int n);
        // A path with its short names (like RUNNER~1) written out in full, so two spellings of one folder compare equal.
        public static string Long(string path) {
            StringBuilder full = new StringBuilder(2048);
            int len = GetLongPathName(path, full, 2048);
            return (len > 0 && len < 2048) ? full.ToString() : path;
        }
        // Every top-level window that is on screen or in the taskbar, one entry each:
        //   handle|process id|window class|min or open|front or back|title
        public static string[] Visible() {
            List<string> list = new List<string>();
            IntPtr front = GetForegroundWindow();
            EnumWindows(delegate(IntPtr h, IntPtr l) {
                if (!IsWindowVisible(h)) return true;
                StringBuilder t = new StringBuilder(512); GetWindowText(h, t, 512);
                StringBuilder c = new StringBuilder(256); GetClassName(h, c, 256);
                uint pid; GetWindowThreadProcessId(h, out pid);
                list.Add(h.ToInt64() + "|" + pid + "|" + c + "|" + (IsIconic(h) ? "min" : "open") + "|" + (h == front ? "front" : "back") + "|" + t);
                return true;
            }, IntPtr.Zero);
            return list.ToArray();
        }
    }
}
'@
    }
    function Get-ScreenWindows {
        return @([RVFTest.Win32]::Visible() | ForEach-Object {
            $part = $_ -split '\|', 6
            [pscustomobject]@{ Handle = [long]$part[0]; ProcId = [int]$part[1]; Class = $part[2]; Min = ($part[3] -eq 'min'); Front = ($part[4] -eq 'front'); Title = $part[5] }
        })
    }
    # Console windows (PowerShell's black window, or a Windows Terminal window) that are on screen or in the
    # taskbar now and weren't there before. The app must never leave one behind.
    $CONSOLE_KINDS = @{ 'ConsoleWindowClass' = 'a console window'; 'CASCADIA_HOSTING_WINDOW_CLASS' = 'a Windows Terminal window' }
    function Get-NewConsoles($handlesBefore) {
        return @(Get-ScreenWindows | Where-Object { $CONSOLE_KINDS.ContainsKey($_.Class) -and $handlesBefore -notcontains $_.Handle })
    }
    function Tell-Consoles($list) {
        return (@($list | ForEach-Object { $CONSOLE_KINDS[$_.Class] + $(if ($_.Min) { ' in the taskbar' } else { ' on screen' }) + " titled '" + $_.Title + "'" }) -join '; ')
    }
    # The app's processes, found by a marker in their command line (the name of the test's own folder).
    function Get-MarkedApps($mark) {
        return @(Get-CimInstance Win32_Process -Filter "Name = 'powershell.exe'" | Where-Object { $_.CommandLine -like "*$mark*RVFriendsApp.ps1*" })
    }
    function Stop-MarkedApps($mark) {
        $stopped = @(Get-MarkedApps $mark | ForEach-Object { Get-Process -Id $_.ProcessId -ErrorAction SilentlyContinue })
        foreach ($proc in $stopped) { try { $null = $proc.Handle } catch {}; try { $proc.Kill() } catch {} }
        foreach ($proc in $stopped) { try { [void]$proc.WaitForExit(5000) } catch {} }
    }
    $SHORT_WAIT_SECONDS = 10
    $script:missedInARow = 0
    # Waits until the app has a window of its own (not its console) with the given title, lets it settle,
    # and reports what Windows says about that window.
    function Wait-AppWindow($mark, $titleLike, $seconds) {
        $found = @{ Started = $false; Seen = $false; Minimized = $false; Front = $false; Title = ''; ProcId = 0; Handle = [long]0; CutShort = '' }
        if ($script:missedInARow -ge 2 -and $seconds -gt $SHORT_WAIT_SECONDS) {
            $seconds = $SHORT_WAIT_SECONDS
            $found.CutShort = " (waited only $SHORT_WAIT_SECONDS seconds for it, because the two windows before it never showed)"
        }
        $waitUntil = (Get-Date).AddSeconds($seconds)
        while ((Get-Date) -lt $waitUntil) {
            Start-Sleep -Milliseconds 500
            $appIds = @(Get-MarkedApps $mark | ForEach-Object { [int]$_.ProcessId })
            if ($appIds.Count -eq 0) { continue }
            $found.Started = $true
            $own = @(Get-ScreenWindows | Where-Object { $appIds -contains $_.ProcId -and $_.Title -like 'RV Friends*' -and -not $CONSOLE_KINDS.ContainsKey($_.Class) })
            if ($own.Count -gt 0) { $found.Title = $own[0].Title }
            $hit = @($own | Where-Object { $_.Title -like $titleLike })
            if ($hit.Count -eq 0) { continue }
            Start-Sleep -Milliseconds 2000      # let the window settle before judging it
            $again = @(Get-ScreenWindows | Where-Object { $_.Handle -eq $hit[0].Handle })
            if ($again.Count -gt 0) {
                $found.Seen = $true; $found.Minimized = $again[0].Min; $found.Front = $again[0].Front
                $found.Title = $again[0].Title; $found.ProcId = $again[0].ProcId; $found.Handle = $again[0].Handle
            }
            break
        }
        if ($found.Seen) { $script:missedInARow = 0 }
        else {
            $script:missedInARow++
            if ($script:missedInARow -eq 2) { Note "two windows in a row never showed: until one shows again, each wait for a window is cut to $SHORT_WAIT_SECONDS seconds, so that the later steps still get their turn" }
        }
        return $found
    }
    function Tell-Window($found) {
        if (-not $found.Started) { return 'the app did not start' + $found.CutShort }
        if (-not $found.Seen) { return 'that window never showed' + $(if ($found.Title) { " (the app's window said: '$($found.Title)')" } else { ' (the app had no window at all)' }) + $found.CutShort }
        if ($found.Minimized) { return 'a minimised window' }
        return 'a normal window' + $(if ($found.Front) { ', in front' } else { ', not in front' })
    }
    # What a screen reader gets from a window: every control that Windows reports for it through UI
    # Automation, the interface Narrator and other screen readers use. Only the app's own controls (WPF).
    Add-Type -AssemblyName UIAutomationClient
    Add-Type -AssemblyName UIAutomationTypes
    function Get-UiaControls($handle) {
        $uiaTop = [System.Windows.Automation.AutomationElement]::FromHandle([IntPtr]$handle)
        $uiaAll = $uiaTop.FindAll([System.Windows.Automation.TreeScope]::Descendants, [System.Windows.Automation.Condition]::TrueCondition)
        $uiaList = @()
        foreach ($el in $uiaAll) {
            try {
                $cur = $el.Current
                # Not the title bar (that is Windows' own), and not what this screen doesn't show: the app keeps
                # the parts of its other screens folded away, and Windows marks those as off screen.
                if ("$($cur.FrameworkId)" -ne 'WPF' -or $cur.IsOffscreen) { continue }
                $uiaList += [pscustomobject]@{ Element = $el; Kind = ($cur.ControlType.ProgrammaticName -replace '^ControlType\.', ''); Name = "$($cur.Name)".Trim()
                    Id = "$($cur.AutomationId)"; Keys = "$($cur.AccessKey)"; Focusable = [bool]$cur.IsKeyboardFocusable; Enabled = [bool]$cur.IsEnabled; Help = "$($cur.HelpText)".Trim() }
            } catch {}
        }
        return $uiaList
    }
    $UIA_WORDS = @{ Button = 'button'; CheckBox = 'tick box'; RadioButton = 'choice'; Hyperlink = 'link'; Edit = 'text box'; ComboBox = 'drop-down list'; Slider = 'slider'; ProgressBar = 'progress bar'; Image = 'picture' }
    $UIA_KEYBOARD = 'Button', 'CheckBox', 'RadioButton', 'Hyperlink', 'Edit', 'ComboBox', 'Slider'
    # Checks one window: every button, tick box, text box, progress bar and picture must have a name to be
    # read out, and every one you can act on must be reachable with the keyboard. Says what it found.
    function Test-Uia($handle) {
        $audit = @{ Controls = 0; Texts = 0; Nameless = @(); Unreachable = @(); Clashes = @(); Said = @(); Focus = ''; Error = '' }
        $keysUsed = @()
        try {
            $walker = [System.Windows.Automation.TreeWalker]::ControlViewWalker
            foreach ($ctl in @(Get-UiaControls $handle)) {
                if ($ctl.Kind -eq 'Text') { if ($ctl.Name) { $audit.Texts++ }; continue }
                if (-not $UIA_WORDS.ContainsKey($ctl.Kind)) { continue }
                $parentKind = ''
                try { $parentKind = ($walker.GetParent($ctl.Element).Current.ControlType.ProgrammaticName -replace '^ControlType\.', '') } catch {}
                if ($parentKind -eq 'ScrollBar') { continue }       # the arrows of a scroll bar; the keyboard scrolls without them
                $audit.Controls++
                $word = $UIA_WORDS[$ctl.Kind]
                if (-not $ctl.Name) { $audit.Nameless += "a $word (id '$($ctl.Id)')"; continue }
                if ($UIA_KEYBOARD -contains $ctl.Kind -and $ctl.Enabled -and -not $ctl.Focusable) { $audit.Unreachable += "$word '$($ctl.Name)'" }
                if ($ctl.Keys -and $ctl.Enabled) { $keysUsed += $ctl.Keys.ToUpper() }
                # (Windows reports Enter as the key of the button that Enter presses, and Esc likewise.)
                $keyText = ($ctl.Keys -replace "`r", 'Enter' -replace [string][char]27, 'Esc')
                $audit.Said += ($word + ' "' + $ctl.Name + '"' + $(if ($keyText) { ' [' + $keyText + ']' } else { '' }) + $(if ($ctl.Help) { ' (more: "' + $ctl.Help + '")' } else { '' }))
            }
            $audit.Clashes = @($keysUsed | Group-Object | Where-Object { $_.Count -gt 1 } | ForEach-Object { $_.Name })
            try {
                $focused = [System.Windows.Automation.AutomationElement]::FocusedElement.Current
                $audit.Focus = (($focused.ControlType.ProgrammaticName -replace '^ControlType\.', '') + ' "' + "$($focused.Name)".Trim() + '"')
            } catch {}
        } catch { $audit.Error = $_.Exception.Message }
        return $audit
    }
    # Prints the verdict for one window and the list of what a screen reader can say there.
    function Show-Uia($what, $audit) {
        if ($audit.Error) { Bad "${what}: couldn't ask Windows about its controls ($($audit.Error))"; return }
        if ($audit.Nameless.Count -gt 0) { Bad "${what}: a screen reader has no name for $($audit.Nameless -join ', ')" }
        elseif ($audit.Unreachable.Count -gt 0) { Bad "${what}: the keyboard can't reach $($audit.Unreachable -join ', ')" }
        elseif ($audit.Clashes.Count -gt 0) { Bad "${what}: two controls share the shortcut key Alt+$($audit.Clashes -join ', Alt+')" }
        elseif ($audit.Texts -eq 0) { Bad "${what}: a screen reader finds no text at all" }
        else { Good "${what}: a screen reader gets a name for each of the $($audit.Controls) controls, the keyboard reaches every one you can act on, and no shortcut key is used twice" }
        Write-Host ("        | " + ($audit.Said -join '; '))
        if ($audit.Focus) { Write-Host ("        | the keyboard starts on: " + $audit.Focus) }
    }
    # Presses a button the way a screen reader or a switch device does (by its name, without the mouse).
    function Press-Button($handle, $name) {
        $match = @(Get-UiaControls $handle | Where-Object { $_.Kind -eq 'Button' -and $_.Name -eq $name -and $_.Enabled })
        if ($match.Count -eq 0) { return $false }
        $match[0].Element.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke()
        return $true
    }
    # A picture of the whole screen, the way the player sees it (kept only when -StartShots names a folder).
    function Save-Screen($name) {
        if (-not $StartShots) { return }
        try {
            Add-Type -AssemblyName System.Drawing
            Add-Type -AssemblyName System.Windows.Forms
            if (-not (Test-Path -LiteralPath $StartShots)) { New-Item -ItemType Directory -Path $StartShots -Force | Out-Null }
            $area = [System.Windows.Forms.SystemInformation]::VirtualScreen
            $shot = New-Object System.Drawing.Bitmap($area.Width, $area.Height)
            $gfx = [System.Drawing.Graphics]::FromImage($shot)
            $gfx.CopyFromScreen($area.Left, $area.Top, 0, 0, $shot.Size); $gfx.Dispose()
            $shot.Save((Join-Path $StartShots "$name.png"), [System.Drawing.Imaging.ImageFormat]::Png); $shot.Dispose()
        } catch { Note "couldn't take a picture of the screen ($name): $($_.Exception.Message)" }
    }
}

# ---------------------------------------------------------------- 6. the window shows however it is started
if ($Starts) {
    # The folder's name has a space in it, like the user folder of a player called "John Smith".
    $startDir = Join-Path ([IO.Path]::GetTempPath()) ('rvf start ' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
    $startMark = Split-Path $startDir -Leaf
    New-Item -ItemType Directory -Path (Join-Path $startDir 'copy') -Force | Out-Null
    Copy-Item -LiteralPath $appFile, (Join-Path $root 'gui\rvfriends.ico') -Destination (Join-Path $startDir 'copy')
    $startArgs = '-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + (Join-Path $startDir 'copy\RVFriendsApp.ps1') + '" -Demo ready'
    $startLog = Join-Path $startDir 'base\app-log.txt'
    $startKeep = [Environment]::GetEnvironmentVariable('RVF_BASE')
    try {
        $env:RVF_BASE = (Join-Path $startDir 'base')
        # Starts the app's preview each way, waits for its window, and reports what Windows says about it,
        # plus anything the app noted about putting its window right.
        foreach ($way in @(@{ how = 'hidden'; what = 'started hidden, the way the updater starts it' }, @{ how = 'shortcut'; what = 'started from a minimised shortcut, like the desktop shortcut' })) {
            if (Test-Path -LiteralPath $startLog) { Remove-Item -LiteralPath $startLog -Force }
            $thereBefore = @(Get-ScreenWindows | ForEach-Object { $_.Handle })
            if ($way.how -eq 'hidden') { Start-Process -FilePath $ps -ArgumentList $startArgs -WindowStyle Hidden -WorkingDirectory $startDir }
            else {
                $lnk = Join-Path $startDir 'RV Friends test.lnk'
                $sc = (New-Object -ComObject WScript.Shell).CreateShortcut($lnk)
                $sc.TargetPath = $ps; $sc.Arguments = $startArgs; $sc.WorkingDirectory = $startDir; $sc.WindowStyle = 7; $sc.Save()
                Start-Process -FilePath $lnk
            }
            $seen = Wait-AppWindow $startMark 'RV Friends*' 60
            $leftOver = @(Get-NewConsoles $thereBefore)
            if ($way.how -eq 'shortcut') { Save-Screen 'start-from-shortcut' }
            Stop-MarkedApps $startMark
            Check ($seen.Seen -and -not $seen.Minimized) ($way.what + ': ' + (Tell-Window $seen))
            if ($leftOver.Count -eq 0) { Good ($way.what + ': no console window is left on screen or in the taskbar') }
            else { Bad ($way.what + ': it left behind ' + (Tell-Consoles $leftOver)) }
            $appNote = ("" + (Read-All $startLog)).Trim()
            if ($appNote) { Note ("the app's own note about that start: " + $appNote) } else { Note 'the app had nothing to put right for that start (its window opened normal and in front by itself)' }
        }
    } finally {
        Stop-MarkedApps $startMark
        [Environment]::SetEnvironmentVariable('RVF_BASE', $startKeep)
        Remove-Item -LiteralPath $startDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}

# ---------------------------------------------------------------- 7. the real first start, from the download
if ($FirstStart) {
    if ($env:GITHUB_ACTIONS -ne 'true' -or -not $env:GITHUB_SHA) {
        Bad '-FirstStart double-clicks the real RVFriends.bat, which makes the real desktop and Start menu shortcuts, so it is only for GitHub''s test PC. It was skipped on this PC.'
    } else {
        # The app's folder for this test: next to where the real one would be, with a space in its name.
        $fsBase = Join-Path $env:LOCALAPPDATA ('RVFriends test ' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
        $fsMark = Split-Path $fsBase -Leaf
        $fsFrom = $fsBase + ' download'                 # where the player unpacked the download
        $deskLnk = Join-Path ([Environment]::GetFolderPath([Environment+SpecialFolder]::Desktop, [Environment+SpecialFolderOption]::Create)) 'RV Friends Zomboid.lnk'
        $menuLnk = Join-Path ([Environment]::GetFolderPath([Environment+SpecialFolder]::Programs, [Environment+SpecialFolderOption]::Create)) 'RV Friends Zomboid.lnk'
        $fsKeep = @{}
        foreach ($n in 'RVF_BASE', 'RVF_BRANCH') { $fsKeep[$n] = [Environment]::GetEnvironmentVariable($n) }
        function Read-Lnk($path) {
            $l = (New-Object -ComObject WScript.Shell).CreateShortcut($path)
            return @{ Target = "$($l.TargetPath)"; Args = "$($l.Arguments)"; Style = [int]$l.WindowStyle; Icon = "$($l.IconLocation)" }
        }
        # Starts a .bat the way a double-click does (in a console window of its own) and waits for it to end.
        function Invoke-Bat($bat, $seconds) {
            $wasThere = @(Get-ScreenWindows | ForEach-Object { $_.Handle })
            $batProc = Start-Process -FilePath $bat -WorkingDirectory (Split-Path $bat -Parent) -PassThru
            $null = $batProc.Handle                 # without this, Windows PowerShell can't tell the exit code afterwards
            Start-Sleep -Milliseconds 1500
            $batWindows = @(Get-NewConsoles $wasThere)
            $ran = @{ Ended = $batProc.WaitForExit($seconds * 1000); Code = $null; Console = $(if ($batWindows.Count -gt 0) { $CONSOLE_KINDS[$batWindows[0].Class] } else { '' }) }
            if ($ran.Ended) { $ran.Code = $batProc.ExitCode } else { & taskkill.exe /PID $batProc.Id /T /F | Out-Null }
            return $ran
        }
        function Tell-Bat($ran) { return $(if (-not $ran.Ended) { ': it was still open after the time allowed, so it was stopped' } elseif ($ran.Code -ne 0) { ": it ended with error code $($ran.Code)" } else { '' }) }
        # Closes the app's window the way the X button does, and says whether the app then ended.
        function Close-App($procId) {
            $running = Get-Process -Id $procId -ErrorAction SilentlyContinue
            if (-not $running) { return $true }
            [void]$running.CloseMainWindow()
            return $running.WaitForExit(15000)
        }
        try {
            # This change's files, by the exact commit under test (a branch name can lag a few minutes on GitHub).
            $env:RVF_BASE = $fsBase; $env:RVF_BRANCH = $env:GITHUB_SHA
            $probe = "https://raw.githubusercontent.com/sjinfarm-88/rvfriends-zomboid-/$($env:GITHUB_SHA)/version.txt"
            $reachable = $false
            foreach ($attempt in 1..12) {
                try { if (("" + (Invoke-WebRequest -UseBasicParsing -TimeoutSec 20 -Uri $probe).Content).Trim() -eq $ver) { $reachable = $true; break } } catch {}
                Start-Sleep -Seconds 5
            }
            if (-not $reachable) { throw "GitHub doesn't serve this commit's files yet ($probe)" }

            # ---- what a new player does: unpack the download, double-click RVFriends.bat
            [IO.Compression.ZipFile]::ExtractToDirectory((Join-Path $root 'download\RVFriends-Updater.zip'), $fsFrom)
            $theBat = @(Get-ChildItem -LiteralPath $fsFrom -Recurse -Filter 'RVFriends.bat')[0].FullName
            Write-Host "        double-clicking $theBat"
            $thereBefore = @(Get-ScreenWindows | ForEach-Object { $_.Handle })
            $ran = Invoke-Bat $theBat 150
            Check ($ran.Ended -and $ran.Code -eq 0) ('RVFriends.bat from the download ran to its end' + (Tell-Bat $ran))
            if ($ran.Console) { Note "its own black window was $($ran.Console) on this test PC" }
            $gotUp = Join-Path $fsBase 'Update.ps1'; $gotApp = Join-Path $fsBase 'RVFriendsApp.ps1'; $gotIco = Join-Path $fsBase 'rvfriends.ico'
            Check ((Test-Path -LiteralPath $gotUp) -and (Hash256 $gotUp) -eq (Hash256 (Join-Path $root 'updater\Update.ps1'))) 'it fetched the updater file from GitHub, byte for byte the one in this change'
            Check ((Test-Path -LiteralPath $gotApp) -and (Hash256 $gotApp) -eq (Hash256 $appFile)) 'the updater fetched the app file, byte for byte the one in this change'
            Check ((Test-Path -LiteralPath $gotIco) -and (Hash256 $gotIco) -eq (Hash256 (Join-Path $root 'gui\rvfriends.ico'))) 'and the app''s icon'
            $first = Wait-AppWindow $fsMark 'RV Friends - Welcome*' 90
            Check ($first.Seen -and -not $first.Minimized) ('the app then opened by itself on its Welcome screen: ' + (Tell-Window $first))
            $leftOver = @(Get-NewConsoles $thereBefore)
            if ($leftOver.Count -eq 0) { Good 'after the first start only the app window is left: no console window on screen or in the taskbar' }
            else { Bad ('the first start left behind ' + (Tell-Consoles $leftOver)) }
            Save-Screen 'firststart-1-welcome'

            # ---- the shortcuts the app made for next time
            $wantArgs = '-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + $gotApp + '"'
            foreach ($pair in @(@{ what = 'desktop'; path = $deskLnk }, @{ what = 'Start menu'; path = $menuLnk })) {
                if (-not (Test-Path -LiteralPath $pair.path)) { Bad "the app made no $($pair.what) shortcut"; continue }
                $l = Read-Lnk $pair.path
                Check ($l.Target -like '*\WindowsPowerShell\v1.0\powershell.exe' -and $l.Args -eq $wantArgs -and $l.Style -eq 7 -and $l.Icon -like ($gotIco + ',*')) "the app made its $($pair.what) shortcut: it starts the app file, minimised, with our icon"
                if ($l.Args -ne $wantArgs) { Note "that shortcut's arguments: $($l.Args)" }
            }
            $useLnk = $(if (Test-Path -LiteralPath $deskLnk) { $deskLnk } else { $menuLnk })

            if ($first.Seen -and (Test-Path -LiteralPath $useLnk)) {
                # ---- the shortcut pressed while the app is open: the second copy must bow out
                $wasDown = $false
                try {
                    [System.Windows.Automation.AutomationElement]::FromHandle([IntPtr]$first.Handle).GetCurrentPattern([System.Windows.Automation.WindowPattern]::Pattern).SetWindowVisualState([System.Windows.Automation.WindowVisualState]::Minimized)
                    Start-Sleep -Milliseconds 1000
                    $wasDown = (@(Get-ScreenWindows | Where-Object { $_.Handle -eq $first.Handle -and $_.Min }).Count -eq 1)
                } catch {}
                $second = Start-Process -FilePath $useLnk -PassThru
                if ($second) { $null = $second.Handle; [void]$second.WaitForExit(40000) } else { Start-Sleep -Seconds 15 }
                Start-Sleep -Milliseconds 700
                $appIds = @(Get-MarkedApps $fsMark | ForEach-Object { [int]$_.ProcessId })
                $stillThere = @(Get-ScreenWindows | Where-Object { $_.Handle -eq $first.Handle -and $_.Title -like 'RV Friends - Welcome*' })
                Check ($appIds.Count -eq 1 -and $appIds[0] -eq $first.ProcId -and $stillThere.Count -eq 1) "the shortcut pressed while the app is open: the second copy closed itself and the first window stayed ($($appIds.Count) running)"
                $leftOver = @(Get-NewConsoles $thereBefore)
                if ($leftOver.Count -gt 0) { Bad ('that second start left behind ' + (Tell-Consoles $leftOver)) }
                if ($wasDown) { Check (@(Get-ScreenWindows | Where-Object { $_.Handle -eq $first.Handle -and -not $_.Min }).Count -eq 1) 'the first window was in the taskbar then, and that second start brought it back up' }
                else { Note 'the first window could not be put into the taskbar here, so whether a second start brings it back up was not checked' }
                $withUndo = Start-Process -FilePath $ps -ArgumentList ('-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + $gotApp + '" -Undo') -WindowStyle Hidden -PassThru
                if ($withUndo) { $null = $withUndo.Handle; [void]$withUndo.WaitForExit(40000) }
                $undoShown = Wait-AppWindow $fsMark 'RV Friends - Undo the setup*' 15
                Check ($undoShown.Seen -and $undoShown.Handle -eq $first.Handle) ('a start with -Undo while the app is open (RVFriends-Undo.bat makes one) is not lost: the open window shows the Undo question: ' + (Tell-Window $undoShown))

                # ---- closing the window ends the app
                Check (Close-App $first.ProcId) 'closing the window ends the app (nothing keeps running afterwards)'
                Stop-MarkedApps $fsMark

                # ---- the next day: the player uses the shortcut
                $fsLog = Join-Path $fsBase 'app-log.txt'
                if (Test-Path -LiteralPath $fsLog) { Remove-Item -LiteralPath $fsLog -Force }
                $thereBefore = @(Get-ScreenWindows | ForEach-Object { $_.Handle })
                $goneDrive = @('Q', 'R', 'T', 'V', 'W', 'X', 'Y', 'Z' | Where-Object { -not (Test-Path -LiteralPath ($_ + ':\')) })[0]
                $fsSettings = Join-Path $fsBase 'settings.json'
                $fsSettingsText = '{ "zoom": 1.0, "gameDir": "' + $(if ($goneDrive) { $goneDrive } else { 'C' }) + ':\\SteamLibrary\\steamapps\\common\\ProjectZomboid", "desktopLink": true }'
                Put-File $fsSettings $fsSettingsText
                $lnkStamp = $(if ($useLnk -ne $menuLnk -and (Test-Path -LiteralPath $menuLnk)) { (Get-Item -LiteralPath $menuLnk).LastWriteTimeUtc } else { $null })
                $fsPid = Join-Path $fsBase 'setup.pid'
                Put-File $fsPid "$PID"
                Start-Process -FilePath $useLnk
                $next = Wait-AppWindow $fsMark 'RV Friends - Welcome*' 90
                Check ($next.Seen -and -not $next.Minimized) ('the app started from its own shortcut: ' + (Tell-Window $next))
                if ($goneDrive) { Check $next.Seen "a saved game folder on a drive this PC does not have ($($goneDrive):) did not keep the app from its first screen" }
                Check ($next.Seen -and -not (Test-Path -LiteralPath $fsPid)) 'a setup.pid left with the number of another PowerShell that is running (this test) did not hold the app up, and the app cleared it away'
                Check ($next.Seen -and (Read-All $fsSettings) -eq $fsSettingsText) 'that start had nothing new to keep in settings.json and did not write the file again'
                if ($lnkStamp) { Check ($next.Seen -and (Get-Item -LiteralPath $menuLnk).LastWriteTimeUtc -eq $lnkStamp) 'it found its Start menu shortcut as it should be and did not write that again either' }
                $leftOver = @(Get-NewConsoles $thereBefore)
                if ($leftOver.Count -eq 0) { Good 'started from its shortcut, only the app window shows: no console window on screen or in the taskbar' }
                else { Bad ('the shortcut start left behind ' + (Tell-Consoles $leftOver)) }
                $appNote = ("" + (Read-All $fsLog)).Trim()
                if ($appNote) { Note ("the app's own notes about that start: " + $appNote) }
                Save-Screen 'firststart-2-shortcut'
                if ($next.Seen) { [void](Close-App $next.ProcId) }
                Stop-MarkedApps $fsMark

                $holder = Start-Process -FilePath $ps -ArgumentList '-NoProfile -Command "Start-Sleep -Seconds 600"' -WindowStyle Hidden -PassThru
                if ($holder) {
                    try {
                        Put-File $fsPid ("$($holder.Id)|$($holder.StartTime.ToFileTimeUtc())")
                        Start-Process -FilePath $useLnk
                        $held = Wait-AppWindow $fsMark 'RV Friends - Finishing up from last time*' 90
                        Check ($held.Seen -and (Test-Path -LiteralPath $fsPid)) ('a setup.pid that names a process which is still running, by its number and its start time, holds the next start on "Finishing up from last time": ' + (Tell-Window $held))
                        Stop-Process -Id $holder.Id -Force -ErrorAction SilentlyContinue
                        $goesOn = Wait-AppWindow $fsMark 'RV Friends - Welcome*' 60
                        Check ($goesOn.Seen -and -not (Test-Path -LiteralPath $fsPid)) ('when that process has ended the app carries on by itself, and clears the file away: ' + (Tell-Window $goesOn))
                        if ($goesOn.Seen) { [void](Close-App $goesOn.ProcId) }
                    } finally { Stop-Process -Id $holder.Id -Force -ErrorAction SilentlyContinue }
                }
            }
            Stop-MarkedApps $fsMark

            # ---- an update that brings a newer app: Install, download, the app replaces itself and carries on
            # The copy in the RVFriends folder is made to differ (as an older app would), and this time the
            # files come from the branch by its name, the way players get them from main.
            $branchName = $(if ($env:GITHUB_HEAD_REF) { $env:GITHUB_HEAD_REF } else { $env:GITHUB_REF_NAME })
            if ($first.Seen -and $branchName -and (Test-Path -LiteralPath $useLnk)) {
                $env:RVF_BRANCH = $branchName
                [IO.File]::AppendAllText($gotApp, "# (made to differ from the newest app file, for the test)`r`n")
                $olderHash = Hash256 $gotApp
                $fsLog = Join-Path $fsBase 'app-log.txt'
                if (Test-Path -LiteralPath $fsLog) { Remove-Item -LiteralPath $fsLog -Force }
                $thereBefore = @(Get-ScreenWindows | ForEach-Object { $_.Handle })
                $fsPid = Join-Path $fsBase 'setup.pid'
                Put-File $fsPid "$PID|1"
                Start-Process -FilePath $useLnk
                $older = Wait-AppWindow $fsMark 'RV Friends - Welcome*' 90
                if (-not $older.Seen) { Bad ('the older app copy started from the shortcut: ' + (Tell-Window $older)) }
                else {
                    Check (-not (Test-Path -LiteralPath $fsPid)) 'a setup.pid with that number and a start time that is not that process''s own did not hold the app up either'
                    Show-Uia 'the real Welcome screen' (Test-Uia $older.Handle)
                    Check (Press-Button $older.Handle 'Install') 'the Install button can be pressed by its name, without the mouse'
                    # The setup can't find the game on this PC, so a restarted app that carried on ends on that question.
                    $newer = Wait-AppWindow $fsMark "RV Friends - We couldn't find Project Zomboid*" 150
                    $newApp = Join-Path $fsBase 'app\gui\RVFriendsApp.ps1'
                    Check ((Test-Path -LiteralPath $newApp) -and (Test-Path -LiteralPath (Join-Path $fsBase 'app\installer\RVFriendsAllInOne.ps1'))) 'Install downloaded and unpacked the setup from GitHub'
                    Check ((Test-Path -LiteralPath $newApp) -and (Hash256 $gotApp) -eq (Hash256 $newApp) -and (Hash256 $gotApp) -ne $olderHash) 'the app replaced its own older copy with the one from the download'
                    Check ($newer.Seen -and -not $newer.Minimized -and $newer.ProcId -ne $older.ProcId) ('it restarted itself and carried on with the setup, up to the question this PC must end on: ' + (Tell-Window $newer))
                    $appIds = @(Get-MarkedApps $fsMark | ForEach-Object { [int]$_.ProcessId })
                    Check ($appIds.Count -eq 1) "one copy of the app is running after the restart ($($appIds.Count) found)"
                    $ownLnk = Join-Path $fsBase 'RV Friends Zomboid.lnk'
                    $appNote = ("" + (Read-All $fsLog)).Trim()
                    $newerLine = "$(@(Get-MarkedApps $fsMark | Where-Object { [int]$_.ProcessId -eq $newer.ProcId } | ForEach-Object { $_.CommandLine })[0])"
                    Check ((Test-Path -LiteralPath $ownLnk) -and $newerLine -like '* -Continue*' -and $appNote -notlike '*through the shortcut*') 'the restart went through the app''s own shortcut (so the taskbar shows the app''s icon)'
                    Check ((Test-Path -LiteralPath $ownLnk) -and (Read-Lnk $ownLnk).Args -notlike '*-Continue*') 'the restarted app took -Continue out of that shortcut again, so a later start from it begins like any other'
                    if ($appNote) { Note ("the app's own notes: " + $appNote) }
                    $leftOver = @(Get-NewConsoles $thereBefore)
                    if ($leftOver.Count -eq 0) { Good 'after the restart only the app window shows: no console window on screen or in the taskbar' }
                    else { Bad ('the restart left behind ' + (Tell-Consoles $leftOver)) }
                    Save-Screen 'firststart-4-after-update'
                    if ($newer.Seen) { Show-Uia 'the real "We couldn''t find Project Zomboid" screen' (Test-Uia $newer.Handle) }
                }
                $env:RVF_BRANCH = $env:GITHUB_SHA
            }
            Stop-MarkedApps $fsMark

            # ---- RVFriends-Undo.bat opens the app on its Undo question
            $thereBefore = @(Get-ScreenWindows | ForEach-Object { $_.Handle })
            $ran = Invoke-Bat (Join-Path $root 'RVFriends-Undo.bat') 150
            Check ($ran.Ended -and $ran.Code -eq 0) ('RVFriends-Undo.bat ran to its end' + (Tell-Bat $ran))
            $undoWin = Wait-AppWindow $fsMark 'RV Friends - Undo the setup*' 90
            Check ($undoWin.Seen -and -not $undoWin.Minimized) ('it opened the app on its Undo question: ' + (Tell-Window $undoWin))
            $leftOver = @(Get-NewConsoles $thereBefore)
            if ($leftOver.Count -gt 0) { Bad ('RVFriends-Undo.bat left behind ' + (Tell-Consoles $leftOver)) }
            Save-Screen 'firststart-3-undo'
        } catch {
            Bad "the first-start test stopped: $($_.Exception.Message) (line $($_.InvocationInfo.ScriptLineNumber))"
        } finally {
            Stop-MarkedApps $fsMark
            foreach ($lnkPath in $deskLnk, $menuLnk) {
                # Only our test's own shortcuts (they point into the test folder).
                try { if ((Test-Path -LiteralPath $lnkPath) -and (Read-Lnk $lnkPath).Args -like "*$fsMark*") { Remove-Item -LiteralPath $lnkPath -Force } } catch {}
            }
            foreach ($n in $fsKeep.Keys) { [Environment]::SetEnvironmentVariable($n, $fsKeep[$n]) }
            Remove-Item -LiteralPath $fsBase, $fsFrom -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}
if (($Starts -or $FirstStart) -and $StartShots -and $EchoScreens -and (Test-Path -LiteralPath $StartShots)) { Write-Pictures $StartShots }

# ---------------------------------------------------------------- stand-ins for the game's Java side (used by 10 and 11)
# What a program says goes into files, never through a pipe that this script would have to read in time
# (that is the very fault the host add-on is for). $outFile gets what it prints, "$outFile.err" its errors.
function Start-Tool($exe, $argLine, $outFile) {
    $toolProc = Start-Process -FilePath $exe -ArgumentList $argLine -RedirectStandardOutput $outFile -RedirectStandardError ($outFile + '.err') -PassThru -WindowStyle Hidden
    $null = $toolProc.Handle
    return $toolProc
}
# Returns the program's exit code, or -999 when it had to be stopped after $waitSec seconds.
function Run-Tool($exe, $argLine, $outFile, $waitSec) {
    $toolProc = Start-Tool $exe $argLine $outFile
    if (-not $toolProc.WaitForExit($waitSec * 1000)) { try { $toolProc.Kill() } catch {}; [void]$toolProc.WaitForExit(5000); return -999 }
    $toolProc.WaitForExit()      # lets what it said reach the files
    return $toolProc.ExitCode
}
function Count-Text($hay, $needle) { if (-not $hay) { return 0 }; return ([regex]::Matches($hay, [regex]::Escape($needle))).Count }
function Wait-ForFile($path, $seconds) {
    $until = (Get-Date).AddSeconds($seconds)
    while ((Get-Date) -lt $until -and -not (Test-Path -LiteralPath $path)) { Start-Sleep -Milliseconds 200 }
    return (Test-Path -LiteralPath $path)
}
# Builds the stand-in game and server (Java, from hostagent\stand-in) into $classDir, and the stand-in for
# ProjectZomboid64.exe (hostagent\stand-in\launcher) as $launcherExe. $jdk: a Java kit. Returns what went
# wrong, or ''.
function Build-HostStandIns($jdk, $classDir, $launcherExe, $logDir) {
    $standSource = Join-Path $root 'hostagent\stand-in'
    New-Item -ItemType Directory -Path $classDir, $logDir -Force | Out-Null
    $standFiles = @(Get-ChildItem -LiteralPath $standSource -Recurse -Filter '*.java' | ForEach-Object { '"' + $_.FullName + '"' })
    $code = Run-Tool (Join-Path $jdk 'bin\javac.exe') ('--release 17 -d "' + $classDir + '" ' + ($standFiles -join ' ')) (Join-Path $logDir 'javac-stand-in.txt') 180
    if ($code -ne 0) { return ("javac answered $code" + ': ' + (Read-All (Join-Path $logDir 'javac-stand-in.txt.err'))) }
    Add-Type -TypeDefinition (Read-All (Join-Path $standSource 'launcher\StandInLauncher.cs')) -OutputAssembly $launcherExe -OutputType ConsoleApplication
    if (-not (Test-Path -LiteralPath $launcherExe)) { return 'the stand-in for ProjectZomboid64.exe was not built' }
    return ''
}
# The settings file of the stand-in for ProjectZomboid64.exe (it stands in for ProjectZomboid64.json).
# $more: further lines for it.
function Put-LauncherSettings($path, $classDir, $cacheDir, $more) {
    $lines = @('mainClass=standin/StandInHost', "classpath=$classDir", "vmArg=-Dstandin.cachedir=$cacheDir") + @($more)
    Put-File $path (($lines -join "`r`n") + "`r`n")
}

# ---------------------------------------------------------------- 10. Play and Host a game on the host PC, Play on a player's PC
if ($HostStart) {
    $valveKey  = 'HKCU:\Software\Valve'
    $steamKey  = 'HKCU:\Software\Valve\Steam'
    $activeKey = 'HKCU:\Software\Valve\Steam\ActiveProcess'
    $linkKey   = 'HKCU:\Software\Classes\steam'      # this user's entry for what Windows starts for a steam:// link
    $hsBusy = @(Get-Process -Name 'steam', 'ProjectZomboid64' -ErrorAction SilentlyContinue)
    $hsJdk = "$env:JAVA_HOME"
    if ((Test-Path $steamKey) -or (Test-Path 'Registry::HKEY_CLASSES_ROOT\steam') -or $hsBusy.Count -gt 0) {
        Bad '-HostStart starts a stand-in Steam and a stand-in game, writes stand-in notes into Steam''s corner of the registry and tells Windows to hand steam:// links to a stand-in, so it is only for a PC without Steam (GitHub''s test PC). It was skipped on this PC.'
    } elseif (-not $hsJdk -or @('bin\java.exe', 'bin\javac.exe', 'bin\instrument.dll', 'bin\server\jvm.dll' | Where-Object { -not (Test-Path -LiteralPath (Join-Path $hsJdk $_)) }).Count -gt 0) {
        Bad '-HostStart needs a Java development kit (JAVA_HOME): the stand-in game gets a Java of its own from it, as the real game has one, the app tries the host add-on out on that Java, and the last case hosts with it. It was skipped.'
    } else {
        $hadValve = Test-Path $valveKey
        # Folder names like the real ones: a user folder with a space, and Steam under "Program Files (x86)".
        $hsDir = Join-Path ([RVFTest.Win32]::Long([IO.Path]::GetTempPath())) ('rvf host ' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
        $hsMark  = Split-Path $hsDir -Leaf
        $hsBase  = Join-Path $hsDir 'base'                                  # the app's own folder for this test
        $hsHome  = Join-Path $hsDir 'Trevor Example'                        # stands in for the user folder
        $hsSteam = Join-Path $hsDir 'Program Files (x86)\Steam'
        $hsGame  = Join-Path $hsSteam 'steamapps\common\ProjectZomboid'
        $hsIni   = Join-Path $hsHome 'Zomboid\Server\RVFriendsSPMP.ini'     # what makes a PC the host PC
        $gameNote = Join-Path $hsGame 'stand-in-game.txt'; $serverNote = Join-Path $hsGame 'stand-in-server.txt'
        $steamNote = Join-Path $hsSteam 'stand-in-steam.txt'; $steamLogin = Join-Path $hsSteam 'stand-in-login.txt'
        # A player's Play hands Windows the link steam://rungameid/108600, and Windows starts the program
        # that is entered for steam:// links: on a real PC that is Steam, here a third stand-in, which
        # writes down the link it was handed. It stays entered through every case below, so that a link
        # from the host PC's app, which must never use one, would show up as well.
        $hsLink = Join-Path $hsDir 'Steam Link'
        $linkExe = Join-Path $hsLink 'steam-link.exe'; $linkNote = Join-Path $hsLink 'stand-in-link.txt'
        $WANT_LINK_LIKE = '^steam://rungameid/108600/?$'
        $madeLinkKey = $false; $linkWorks = $false
        $WANT_OPTIONS = '-agentlib:zbNative=policy=deny-new'
        # The reader for the hosted server's error messages (the host add-on, see 11): the app keeps its own
        # copy next to itself and puts it on the game's start line as one option for Java, followed by a
        # lone "--" (the game's starter gives what stands in front of that to Java).
        $hsJre = Join-Path $hsGame 'jre64'                                  # the stand-in game's own Java
        $hsJarHome = Join-Path $hsBase 'RVFriendsHostAgent.jar'
        $hsJarNew  = Join-Path $hsBase 'app\gui\RVFriendsHostAgent.jar'     # where an update of the app puts it
        $WANT_READER = '-javaagent:' + $hsJarHome
        $READER_OFF_TEXT = '*Downloaded X of Y*'                            # on the screen only when the reader could not be used
        $hsArgs = '-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + (Join-Path $hsDir 'copy\RVFriendsApp.ps1') + '"'
        $hsKeep = @{}
        foreach ($n in 'USERPROFILE', 'RVF_BASE', 'RVF_BRANCH', '_JAVA_OPTIONS', 'JAVA_TOOL_OPTIONS', 'JDK_JAVA_OPTIONS') { $hsKeep[$n] = [Environment]::GetEnvironmentVariable($n) }
        # The stand-in game: writes down the variables it was given, its folder and its start line (whole,
        # and as the arguments Windows makes of it), starts one more program the way the real game starts
        # its server (which writes down what IT was given), and then stays open until told to stop, like a
        # game that is running.
        $gameSource = @'
using System;
using System.IO;
using System.Collections;
using System.Diagnostics;
using System.Threading;
public static class StandInGame {
    static string Told() {
        string name = "", readerName = "";
        foreach (DictionaryEntry e in Environment.GetEnvironmentVariables()) {
            if (string.Equals((string)e.Key, "JDK_JAVA_OPTIONS", StringComparison.OrdinalIgnoreCase)) name = (string)e.Key;
            if (string.Equals((string)e.Key, "_JAVA_OPTIONS", StringComparison.OrdinalIgnoreCase)) readerName = (string)e.Key;
        }
        return "name=" + name + "\r\nvalue=" + Environment.GetEnvironmentVariable("JDK_JAVA_OPTIONS") +
               "\r\nreadername=" + readerName + "\r\nreader=" + Environment.GetEnvironmentVariable("_JAVA_OPTIONS") + "\r\nfolder=" + Environment.CurrentDirectory +
               "\r\npolicy=" + Environment.GetEnvironmentVariable("PSExecutionPolicyPreference") + "\r\n";
    }
    public static int Main(string[] args) {
        string dir = AppDomain.CurrentDomain.BaseDirectory;
        if (args.Length > 0 && args[0] == "server") { File.WriteAllText(Path.Combine(dir, "stand-in-server.txt"), Told()); return 0; }
        string told = Told() + "argc=" + args.Length + "\r\n";
        for (int i = 0; i < args.Length; i++) told += "arg" + (i + 1) + "=" + args[i] + "\r\n";
        File.WriteAllText(Path.Combine(dir, "stand-in-game.txt"), told + "line=" + Environment.CommandLine + "\r\n");
        ProcessStartInfo child = new ProcessStartInfo(Process.GetCurrentProcess().MainModule.FileName, "server");
        child.UseShellExecute = false;
        try { Process.Start(child).WaitForExit(20000); } catch (Exception) { }
        string stop = Path.Combine(dir, "stand-in-stop.txt");
        for (int i = 0; i < 900 && !File.Exists(stop); i++) Thread.Sleep(200);
        return 0;
    }
}
'@
        # The stand-in Steam keeps Steam's notes in the registry the way the real one does (ActiveProcess:
        # pid = its own process, ActiveUser = the account that is logged in, 0 while nobody is), in the
        # order the real one writes them when it starts after it was closed by force: for a moment the
        # notes of the Steam before it stay, then its own process shows next to the OLD account, and only
        # then the account is cleared. The real one clears it about a tenth of a second later; this one
        # takes 2.5 seconds, to be harder on the app. Someone "logs in" 16 seconds after that: at once
        # when a file named login-now.txt lies next to it, never with never-login.txt. Told to stop, it
        # clears its notes, like a Steam that was closed properly.
        $steamSource = @'
using System;
using System.IO;
using System.Diagnostics;
using System.Threading;
using Microsoft.Win32;
public static class StandInSteam {
    public static int Main(string[] args) {
        string dir = AppDomain.CurrentDomain.BaseDirectory;
        string key = "HKEY_CURRENT_USER\\Software\\Valve\\Steam\\ActiveProcess";
        File.WriteAllText(Path.Combine(dir, "stand-in-steam.txt"), "folder=" + Environment.CurrentDirectory +
                          "\r\npolicy=" + Environment.GetEnvironmentVariable("PSExecutionPolicyPreference") + "\r\n");
        Thread.Sleep(1400);
        Registry.SetValue(key, "pid", Process.GetCurrentProcess().Id, RegistryValueKind.DWord);
        Thread.Sleep(2500);
        Registry.SetValue(key, "ActiveUser", 0, RegistryValueKind.DWord);
        int loginAt = File.Exists(Path.Combine(dir, "login-now.txt")) ? 0 : (File.Exists(Path.Combine(dir, "never-login.txt")) ? -1 : 80);
        string stop = Path.Combine(dir, "stand-in-stop.txt");
        for (int i = 0; i < 3000 && !File.Exists(stop); i++) {
            if (i == loginAt) {
                Registry.SetValue(key, "ActiveUser", 4242, RegistryValueKind.DWord);
                File.WriteAllText(Path.Combine(dir, "stand-in-login.txt"), "logged in\r\n");
            }
            Thread.Sleep(200);
        }
        Registry.SetValue(key, "ActiveUser", 0, RegistryValueKind.DWord);
        Registry.SetValue(key, "pid", 0, RegistryValueKind.DWord);
        return 0;
    }
}
'@
        # The stand-in for the program Windows starts for a steam:// link: it writes down what it was handed.
        $linkSource = @'
using System;
using System.IO;
public static class StandInLink {
    public static int Main(string[] args) {
        string told = "argc=" + args.Length + "\r\n";
        for (int i = 0; i < args.Length; i++) told += "arg" + (i + 1) + "=" + args[i] + "\r\n";
        File.WriteAllText(Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "stand-in-link.txt"), told);
        return 0;
    }
}
'@
        $exitHolderSource = @'
using System;
using System.IO;
using System.Threading;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public static class ExitHolder {
    [DllImport("kernel32.dll", SetLastError = true)] static extern bool DebugActiveProcess(int processId);
    [DllImport("kernel32.dll")] static extern bool DebugSetProcessKillOnExit(bool killOnExit);
    [DllImport("kernel32.dll")] static extern bool WaitForDebugEvent(IntPtr debugEvent, int milliseconds);
    [DllImport("kernel32.dll")] static extern bool ContinueDebugEvent(int processId, int threadId, uint continueStatus);
    [DllImport("kernel32.dll")] static extern bool DebugActiveProcessStop(int processId);
    [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr handle);
    [DllImport("kernel32.dll")] static extern bool GetExitCodeProcess(IntPtr process, out uint exitCode);
    [DllImport("kernel32.dll")] static extern bool GetProcessTimes(IntPtr process, out long created, out long exited, out long kernel, out long user);
    [DllImport("kernel32.dll")] static extern uint SuspendThread(IntPtr thread);
    [DllImport("kernel32.dll")] static extern uint ResumeThread(IntPtr thread);
    const int ExceptionEvent = 1, CreateThreadEvent = 2, CreateProcessEvent = 3, ExitThreadEvent = 4, ExitProcessEvent = 5, LoadDllEvent = 6;
    const uint Continue = 0x00010002, ExceptionNotHandled = 0x80010001, Breakpoint = 0x80000003, Wow64Breakpoint = 0x4000001F, StillActive = 259;
    static IntPtr game = IntPtr.Zero;
    static bool GameHasExitCodeButNoExitTime() {
        uint exitCode; long created, exited, kernel, user;
        return game != IntPtr.Zero && GetExitCodeProcess(game, out exitCode) && exitCode != StillActive
            && GetProcessTimes(game, out created, out exited, out kernel, out user) && exited == 0;
    }
    public static int Main(string[] args) {
        int gameProcessId = int.Parse(args[0]);
        int holdMilliseconds = int.Parse(args[1]);
        string noteFile = args[2];
        if (!DebugActiveProcess(gameProcessId)) { File.WriteAllText(noteFile, "could not attach, Windows error " + Marshal.GetLastWin32Error()); return 2; }
        DebugSetProcessKillOnExit(false);
        IntPtr debugEvent = Marshal.AllocHGlobal(1024);
        int eventDetailsOffset = IntPtr.Size == 8 ? 16 : 12;
        Dictionary<int, IntPtr> otherThreads = new Dictionary<int, IntPtr>();
        bool hasHeld = false;
        DateTime giveUpAt = DateTime.UtcNow.AddMinutes(4);
        while (DateTime.UtcNow < giveUpAt) {
            if (!WaitForDebugEvent(debugEvent, 500)) continue;
            int eventCode = Marshal.ReadInt32(debugEvent, 0);
            int processId = Marshal.ReadInt32(debugEvent, 4);
            int threadId = Marshal.ReadInt32(debugEvent, 8);
            bool isTheGame = processId == gameProcessId;
            uint answer = Continue;
            if (eventCode == CreateProcessEvent || eventCode == LoadDllEvent) {
                IntPtr fileHandle = Marshal.ReadIntPtr(debugEvent, eventDetailsOffset);
                if (fileHandle != IntPtr.Zero) CloseHandle(fileHandle);
                if (eventCode == CreateProcessEvent && isTheGame) {
                    game = Marshal.ReadIntPtr(debugEvent, eventDetailsOffset + IntPtr.Size);
                    otherThreads[threadId] = Marshal.ReadIntPtr(debugEvent, eventDetailsOffset + 2 * IntPtr.Size);
                }
            } else if (eventCode == CreateThreadEvent && isTheGame) {
                otherThreads[threadId] = Marshal.ReadIntPtr(debugEvent, eventDetailsOffset);
            } else if (eventCode == ExceptionEvent) {
                uint exceptionCode = (uint)Marshal.ReadInt32(debugEvent, eventDetailsOffset);
                if (exceptionCode == Breakpoint || exceptionCode == Wow64Breakpoint) File.WriteAllText(noteFile, "attached");
                else answer = ExceptionNotHandled;
            } else if (eventCode == ExitThreadEvent && isTheGame) {
                otherThreads.Remove(threadId);
                if (!hasHeld && GameHasExitCodeButNoExitTime()) {
                    hasHeld = true;
                    foreach (IntPtr thread in otherThreads.Values) SuspendThread(thread);
                    File.WriteAllText(noteFile, "holding");
                    Thread.Sleep(holdMilliseconds);
                    File.WriteAllText(noteFile, GameHasExitCodeButNoExitTime() ? "released" : "released, but the game got an exit time while it was held");
                    foreach (IntPtr thread in otherThreads.Values) ResumeThread(thread);
                }
            } else if (eventCode == ExitProcessEvent && isTheGame) {
                ContinueDebugEvent(processId, threadId, Continue);
                if (!hasHeld) File.WriteAllText(noteFile, "the game went, and at no thread's end did it have an exit code without an exit time");
                return hasHeld ? 0 : 4;
            }
            ContinueDebugEvent(processId, threadId, answer);
        }
        DebugActiveProcessStop(gameProcessId);
        File.WriteAllText(noteFile, "gave up");
        return 3;
    }
}
'@
        $hsExitHolder = Join-Path $hsDir 'exit-holder.exe'
        function Get-StandIns { return @(Get-Process -Name 'steam', 'ProjectZomboid64' -ErrorAction SilentlyContinue | Where-Object { "$($_.Path)" -like "*$hsMark*" }) }
        # Tells a stand-in to end (it looks for a file next to itself) and waits until it has.
        function Stop-StandIn($procName, $folder) {
            Put-File (Join-Path $folder 'stand-in-stop.txt') 'stop'
            $until = (Get-Date).AddSeconds(15)
            while ((Get-Date) -lt $until -and @(Get-StandIns | Where-Object { $_.ProcessName -eq $procName }).Count -gt 0) { Start-Sleep -Milliseconds 300 }
            Get-StandIns | Where-Object { $_.ProcessName -eq $procName } | Stop-Process -Force -ErrorAction SilentlyContinue
            Remove-Item -LiteralPath (Join-Path $folder 'stand-in-stop.txt') -Force -ErrorAction SilentlyContinue
        }
        function Wait-File($path, $seconds) {
            $until = (Get-Date).AddSeconds($seconds)
            while ((Get-Date) -lt $until -and -not (Test-Path -LiteralPath $path)) { Start-Sleep -Milliseconds 300 }
            Start-Sleep -Milliseconds 400
            return (Test-Path -LiteralPath $path)
        }
        # Starts the stand-in Steam by hand, as a Steam that was open before the app: 'login-now' (someone
        # is logged in a few seconds after it starts) or 'never-login' (it stays at its log-in window).
        function Start-StandInSteam($how) {
            Remove-Item -LiteralPath $steamNote, $steamLogin, (Join-Path $hsSteam 'login-now.txt'), (Join-Path $hsSteam 'never-login.txt') -Force -ErrorAction SilentlyContinue
            Put-File (Join-Path $hsSteam "$how.txt") 'yes'
            Start-Process -FilePath (Join-Path $hsSteam 'steam.exe') -WorkingDirectory $hsSteam
            [void](Wait-File $steamNote 20)
        }
        # Does something to a file, with a few more tries when it fails: a program that has just ended can
        # hold on to its files for a moment longer.
        function Invoke-Soon($what) {
            foreach ($try in 1..20) {
                try { & $what; return } catch { if ($try -eq 20) { throw }; Start-Sleep -Milliseconds 500 }
            }
        }
        function Read-Note($path) {
            $note = @{}
            foreach ($noteLine in @(("" + (Read-All $path)) -split "\r?\n")) { $at = $noteLine.IndexOf('='); if ($at -gt 0) { $note[$noteLine.Substring(0, $at)] = $noteLine.Substring($at + 1) } }
            return $note
        }
        # The link that Windows handed to the stand-in for Steam's link program since the last look ('' when
        # it was handed none within $seconds). The note is taken away, so that the next look starts clean.
        function Take-LinkNote($seconds) {
            $gotLink = ''
            if (Wait-File $linkNote $seconds) { $gotLink = "$((Read-Note $linkNote).arg1)" }
            Invoke-Soon { if (Test-Path -LiteralPath $linkNote) { Remove-Item -LiteralPath $linkNote -Force } }
            return $gotLink
        }
        # Every text on a screen that holds $like (a screen reader's view of it).
        function Get-Said($handle, $like) { return @(Get-UiaControls $handle | Where-Object { $_.Kind -eq 'Text' -and $_.Name -like $like }) }
        function Same-Folder($one, $two) { return ([RVFTest.Win32]::Long("$one").TrimEnd('\') -ieq [RVFTest.Win32]::Long("$two").TrimEnd('\')) }
        function Get-Buttons($handle) { return @(Get-UiaControls $handle | Where-Object { $_.Kind -eq 'Button' }) }
        function Has-Button($handle, $name, $enabled) { return (@(Get-Buttons $handle | Where-Object { $_.Name -eq $name -and $_.Enabled -eq $enabled }).Count -eq 1) }
        function Start-HostApp($titleLike) {
            Start-Process -FilePath $ps -ArgumentList $hsArgs -WindowStyle Hidden -WorkingDirectory $hsDir
            return (Wait-AppWindow $hsMark $titleLike 90)
        }
        # Closes the app and the stand-in game, and clears the game's notes, before the next case.
        function Reset-HostCase {
            Stop-MarkedApps $hsMark
            Stop-StandIn 'ProjectZomboid64' $hsGame
            Remove-Item -LiteralPath $gameNote, $serverNote -Force -ErrorAction SilentlyContinue
        }
        # What the stand-in game wrote down must be exactly what the real game needs. $wantReader: the option
        # for Java that must stand on its start line, in front of a lone "--" (the reader), or '' when the
        # game must be started without the reader, which means with an empty start line. $pcOptions: what
        # this PC itself holds in the variable _JAVA_OPTIONS; the app must leave that as it is.
        function Check-GameStart($when, $wantReader, $pcOptions) {
            if (-not (Wait-File $gameNote 30)) { Bad "${when}: the game was not started (the stand-in game left no note)"; return }
            $told = Read-Note $gameNote
            Check ($told.name -ceq 'JDK_JAVA_OPTIONS' -and $told.value -ceq $WANT_OPTIONS) "${when}: the game was started with JDK_JAVA_OPTIONS=$WANT_OPTIONS (it got: $($told.name)=$($told.value))"
            if ($wantReader) { Check ("$($told.argc)" -eq '2' -and "$($told.arg1)" -ceq $wantReader -and "$($told.arg2)" -ceq '--') "${when}: and with the reader for its server's error messages on its start line: that one option for Java, whole, and then ""--"" (its start line: $($told.line))" }
            else { Check ("$($told.argc)" -eq '0') "${when}: and without the reader, which could not be used: nothing on its start line (its start line: $($told.line))" }
            Check ("$($told.reader)" -ceq "$pcOptions") "${when}: the app put nothing into the variable _JAVA_OPTIONS, which the game's starter deletes (the game got: '$($told.reader)')"
            Check (Same-Folder $told.folder $hsGame) "${when}: it was started in the game folder (it was in: $($told.folder))"
            Check ("$($told.policy)" -eq '') "${when}: without PowerShell's own start-up note"
            if (Wait-File $serverNote 30) {
                $toldServer = Read-Note $serverNote
                Check ($toldServer.value -ceq $WANT_OPTIONS) "${when}: a program started by the game, the way the game starts its server, sees JDK_JAVA_OPTIONS too (it got: $($toldServer.value))"
            } else { Bad "${when}: the stand-in game's own child program left no note" }
            Check (-not [Environment]::GetEnvironmentVariable('JDK_JAVA_OPTIONS', 'User') -and -not [Environment]::GetEnvironmentVariable('JDK_JAVA_OPTIONS', 'Machine')) "${when}: the variable was set for that one game only, not for the rest of the PC"
        }
        # The "Starting Project Zomboid for hosting" screen says what to do about a server that stops at
        # "Downloaded X of Y" only when the reader could not be used, and then it offers the details.
        function Check-ReaderNote($handle, $when, $readerOn) {
            $shown = @(Get-UiaControls $handle | Where-Object { $_.Kind -eq 'Text' -and $_.Name -like $READER_OFF_TEXT }).Count
            $details = @(Get-Buttons $handle | Where-Object { $_.Name -like '*details*' }).Count
            if ($readerOn) { Check ($shown -eq 0) "${when}: the screen has nothing to say about a server that stops while downloading" }
            else { Check ($shown -ge 1 -and $details -ge 1) "${when}: the screen says what to do if the server stops at ""Downloaded X of Y"", and offers the details" }
        }
        # ---- for the tests that start with the game (host PC only)
        # The stand-in game's own settings file, like the real ProjectZomboid64.json: options for Java of
        # its own, and two entries for versions of Windows, of which the game's starter takes the newer one.
        # One of its options loads the mod loader. A try-out must leave that one out (and here it could not
        # be loaded at all: the stand-in for zbNative.dll is a text file).
        $hsGameSettings = @'
{
    "mainClass": "zombie/gameStates/MainScreenState",
    "classpath": [".", "projectzomboid.jar"],
    "vmArgs": ["-agentlib:zbNative", "-Xmx256m", "-Dzomboid.steam=1"],
    "windows": {
        "6.1": { "vmArgs": ["-XX:+UseG1GC"] },
        "10.0.17134": { "vmArgs": ["-XX:+UseSerialGC"] }
    }
}
'@
        # Three programs for the steps of a test. Each writes down, next to itself, that it ran and what it
        # was told. The second is a recorder that goes on until somebody ends it.
        $noteTool = @'
param([string]$Name = 'note', [string]$Extra = '')
$told = "$Name|$Extra|pid=$env:RVF_GAME_PID|test=$env:RVF_TEST_ID|session=$env:RVF_SESSION|logs=$env:RVF_LOGS_DIR|game=$env:RVF_GAME_DIR|zomboid=$env:RVF_ZOMBOID_DIR|tests=$env:RVF_TESTS_DIR"
[IO.File]::WriteAllText((Join-Path $PSScriptRoot "$Name.txt"), $told)
Write-Output "the stand-in step $Name ran"
'@
        $recorderTool = @'
[IO.File]::WriteAllText((Join-Path $PSScriptRoot 'recorder-started.txt'), "$PID")
Write-Output 'the stand-in recorder is recording'
foreach ($second in 1..240) { Start-Sleep -Seconds 1 }
[IO.File]::WriteAllText((Join-Path $PSScriptRoot 'recorder-ended-by-itself.txt'), 'nobody ended it')
'@
        $batTool = @'
@echo off
> "%~dp0bat-ran.txt" echo bat ran with %~1 policy=[%PSExecutionPolicyPreference%]
pause
>> "%~dp0bat-ran.txt" echo after the pause, which left errorlevel %errorlevel%
echo the stand-in batch file ran
exit /b 0
'@
        $hsTests = Join-Path $hsDir 'My Tests'                              # the tests folder
        $hsTools = Join-Path $hsDir 'Test Tools (x86)'                      # the programs that the steps run
        # Writes a test file into the tests folder. $more: what it holds besides what every test must have.
        function Put-Test($id, $title, $more) {
            $test = [ordered]@{ format = 1; title = $title; what = "Stands in for a real test ($title)."; from = 'The checks on GitHub'; until = (Get-Date).AddDays(5).ToString('yyyy-MM-dd') }
            foreach ($name in @($more.Keys)) { $test[$name] = $more[$name] }
            Put-File (Join-Path $hsTests "$id.json") ($test | ConvertTo-Json -Depth 6)
        }
        function Read-Json($path) { try { return ((Read-All $path) | ConvertFrom-Json) } catch { return $null } }
        # What the app wrote down about a test, for whoever wrote the test (status\<id>.json in the tests folder).
        function Read-TestNote($id) { return (Read-Json (Join-Path $hsTests "status\$id.json")) }
        # The helper that runs a session's tests beside the game: the app's own file, started with -TestRunner.
        function Get-Runners { return @(Get-MarkedApps $hsMark | Where-Object { $_.CommandLine -like '*-TestRunner*' }) }
        function Wait-NoRunner($seconds) {
            $until = (Get-Date).AddSeconds($seconds)
            while ((Get-Date) -lt $until -and @(Get-Runners).Count -gt 0) { Start-Sleep -Milliseconds 500 }
            return (@(Get-Runners).Count -eq 0)
        }
        # A tick box, by its name: 'On', 'Off', or '' when there is no such box.
        function Get-Tick($handle, $name) {
            $match = @(Get-UiaControls $handle | Where-Object { $_.Kind -eq 'CheckBox' -and $_.Name -eq $name })
            if ($match.Count -ne 1) { return '' }
            return "$($match[0].Element.GetCurrentPattern([System.Windows.Automation.TogglePattern]::Pattern).Current.ToggleState)"
        }
        # Ticks or unticks a tick box the way a screen reader does it for its user (by its name, without the
        # mouse and without a key press). Answers whether the box then shows what was wanted.
        function Set-Tick($handle, $name, $on) {
            $match = @(Get-UiaControls $handle | Where-Object { $_.Kind -eq 'CheckBox' -and $_.Name -eq $name -and $_.Enabled })
            if ($match.Count -ne 1) { return $false }
            $toggle = $match[0].Element.GetCurrentPattern([System.Windows.Automation.TogglePattern]::Pattern)
            $want = $(if ($on) { 'On' } else { 'Off' })
            if ("$($toggle.Current.ToggleState)" -ne $want) { $toggle.Toggle(); Start-Sleep -Milliseconds 700 }
            return ("$($toggle.Current.ToggleState)" -eq $want)
        }
        # Like Check-GameStart, for a start that tests go with. $wantJava: the options for Java that must
        # stand behind the reader on the game's start line, in that order. $wantServer: what must follow
        # ZombieBuddy's option in the variable for the hosted server ('' for nothing).
        function Check-TestsStart($when, $wantJava, $wantServer) {
            if (-not (Wait-File $gameNote 30)) { Bad "${when}: the game was not started (the stand-in game left no note)"; return }
            $told = Read-Note $gameNote
            $gotWords = @()
            for ($at = 1; $at -le [int]"0$($told.argc)"; $at++) { $gotWords += "$($told["arg$at"])" }
            $wantWords = @($WANT_READER) + @($wantJava) + @('--')
            Check (($gotWords -join ' | ') -ceq ($wantWords -join ' | ')) "${when}: on the game's start line stand the reader, then the tests' options for Java, each one whole, and then ""--"" (its start line: $($told.line))"
            $wantValue = $WANT_OPTIONS + $(if ($wantServer) { ' ' + $wantServer } else { '' })
            Check ($told.name -ceq 'JDK_JAVA_OPTIONS' -and $told.value -ceq $wantValue) "${when}: the variable for the hosted server holds ZombieBuddy's option$(if ($wantServer) { ', and behind it what the tests add for the server' } else { ' and nothing more' }) (it got: $($told.value))"
            Check ((Same-Folder $told.folder $hsGame) -and "$($told.policy)" -eq '' -and "$($told.reader)" -eq '') "${when}: the game was started in the game folder, without PowerShell's own start-up note, and with nothing in _JAVA_OPTIONS"
            if (Wait-File $serverNote 30) { Check ((Read-Note $serverNote).value -ceq $wantValue) "${when}: a program started by the game, the way the game starts its server, sees the same variable" }
            else { Bad "${when}: the stand-in game's own child program left no note" }
        }
        function Read-WhileWritten($path) { try { return ("" + (Read-All $path)) } catch { return '' } }
        function Wait-Text($path, $like, $seconds) {
            $until = (Get-Date).AddSeconds($seconds)
            while ((Get-Date) -lt $until -and (Read-WhileWritten $path) -notlike $like) { Start-Sleep -Milliseconds 300 }
            return ((Read-WhileWritten $path) -like $like)
        }
        function Get-LastSessionId {
            $sessionStarts = [regex]::Matches((Read-WhileWritten (Join-Path $hsBase 'app-log.txt')), 'tests: session (\d{8}-\d{6}), started with the game')
            if ($sessionStarts.Count -eq 0) { return '' }
            return $sessionStarts[$sessionStarts.Count - 1].Groups[1].Value
        }
        function Check-GameThatClosesDownSlowly {
            $openGames = @(Get-StandIns | Where-Object { $_.ProcessName -eq 'ProjectZomboid64' })
            if ($openGames.Count -ne 1 -or @(Get-Runners).Count -ne 1) { Bad 'a game that closes down slowly: the game of the case before and the helper for its tests should still be open, and they are not'; return }
            $game = [Diagnostics.Process]::GetProcessById($openGames[0].Id)
            $handleThatOutlivesTheGame = $game.Handle
            $gameStarted = $game.StartTime
            $session = Get-LastSessionId
            $helperLog = Join-Path $hsTests "logs\$session\runner.log"
            $goneNote = Join-Path $hsTools 'gone.txt'
            $holderNote = Join-Path $hsDir 'exit-holder.txt'
            $holdMilliseconds = 20000
            $secondsThatAreNoEarlyExit = 34
            Remove-Item -LiteralPath $goneNote, $holderNote -Force -ErrorAction SilentlyContinue

            [IO.File]::WriteAllText($hsConsole, "LOG  : General      f:0> one more game starts`r`n")
            Start-Sleep -Seconds 2
            [IO.File]::AppendAllText($hsConsole, "LOG  : General      f:1> the world runs`r`n")
            Check (Wait-Text $helperLog '*the player is in the world*' 30) 'a game that closes down slowly: its helper sees the world first, so that the session can count'
            $stillToStay = $secondsThatAreNoEarlyExit - ((Get-Date) - $gameStarted).TotalSeconds
            if ($stillToStay -gt 0) { Start-Sleep -Milliseconds ([int]($stillToStay * 1000)) }

            $holder = Start-Process -FilePath $hsExitHolder -ArgumentList "$($game.Id) $holdMilliseconds `"$holderNote`"" -PassThru -WindowStyle Hidden
            $attached = Wait-Text $holderNote 'attached' 30
            Check ($attached -and -not $game.HasExited) "a debugger stand-in is attached to the game, and the game runs on (its note: '$(Read-WhileWritten $holderNote)')"
            if (-not $attached) { Stop-Process -Id $holder.Id -Force -ErrorAction SilentlyContinue; return }
            $stopTold = Get-Date
            Put-File (Join-Path $hsGame 'stand-in-stop.txt') 'stop'
            $held = Wait-Text $holderNote 'holding' 30
            $holderSaidFirst = Read-WhileWritten $holderNote

            $windowsCallsItExited = $game.HasExited
            $windowsSignalsItsEnd = $game.WaitForExit(0)
            $exitFileTime = -1
            try { $exitFileTime = $game.ExitTime.ToFileTimeUtc() } catch {}
            Check ($held -and $windowsCallsItExited -and -not $windowsSignalsItsEnd -and $exitFileTime -eq 0) "the game is quit, and held at the end of the first of its threads to go, in the state the host PC's real game was in when its helper looked on 2026-12-13: Windows calls it exited, does not signal its end yet, and has no exit time for it, which reads as the year 1601 (the debugger stand-in: '$holderSaidFirst', exited: $windowsCallsItExited, end signalled: $windowsSignalsItsEnd, exit time as a file time: $exitFileTime)"
            $lineUntil8 = ''
            try { $null = [int][math]::Max(0, ($game.ExitTime - $gameStarted).TotalSeconds) } catch { $lineUntil8 = $_.Exception.Message }
            Check ($lineUntil8 -like '*for "Max" to type "System.Int32"*') "the line that stopped the helper on the host PC (2026.12.13.5 to 2026.12.13.8) fails on this game with the same words ($lineUntil8)"
            $helperSawTheEnd = Wait-Text $helperLog '*the game has ended, * s after it started*' 15
            $helpersNow = @(Get-Runners).Count
            $exitStepRan = Test-Path -LiteralPath $goneNote
            $stillHeld = ((Read-WhileWritten $holderNote) -ceq 'holding')
            Check ($helperSawTheEnd -and $helpersNow -eq 1 -and -not $exitStepRan -and $stillHeld) "the helper sees that the game has ended, stays, and keeps the step for the end of the game back while the game is closing down (saw the end: $helperSawTheEnd, helpers: $helpersNow, step ran: $exitStepRan, still held: $stillHeld)"

            $released = $holder.WaitForExit($holdMilliseconds + 30000)
            if (-not $released) { Stop-Process -Id $holder.Id -Force -ErrorAction SilentlyContinue }
            $holderSaidLast = Read-WhileWritten $holderNote
            Check ($released -and $holderSaidLast -ceq 'released' -and (Wait-NoRunner 90)) "the game stayed like that for the $($holdMilliseconds / 1000) seconds it was held, and when it has closed down completely, the helper finishes and ends by itself (the debugger stand-in: '$holderSaidLast')"
            $helperSaid = Read-WhileWritten $helperLog
            $goneSaid = Read-WhileWritten $goneNote
            $closedDownAt = $helperSaid.IndexOf('the game closed down completely')
            $exitStepAt = $helperSaid.IndexOf('late step 1 (exit): started')
            $closedDownSeconds = $(if ($helperSaid -match 'the game closed down completely (\d+) s after it was seen to end') { [int]$Matches[1] } else { -1 })
            Check ($goneSaid.StartsWith("gone|$session|") -and $closedDownAt -ge 0 -and $exitStepAt -gt $closedDownAt -and $closedDownSeconds -ge 5) "the step for the end of the game ran only then, after the $closedDownSeconds seconds the game took to close down (it was told: $goneSaid)"
            $lateNote = Read-TestNote 'late'
            $last = $lateNote.last_session
            $endedAt = [DateTime]::MinValue
            [void][DateTime]::TryParse("$($last.ended)", [ref]$endedAt)
            $endIsTheMomentItWasSeen = ($endedAt -ge $stopTold.AddSeconds(-2) -and $endedAt -le $stopTold.AddSeconds(10))
            $secondsFitTheEnd = ([math]::Abs([int]$last.game_seconds - ($endedAt - $gameStarted).TotalSeconds) -le 3 -and [int]$last.game_seconds -ge $secondsThatAreNoEarlyExit)
            Check ($last.session -ceq $session -and $last.counted -eq $true -and $lateNote.sessions_counted -eq 1 -and $last.reached_world -eq $true -and $last.game_pid -eq $game.Id -and $endIsTheMomentItWasSeen -and $secondsFitTheEnd -and @($last.steps)[0].result -ceq 'ok') "the session is written down and counts: it ended at the moment the helper saw it end, and ran the seconds up to then (ended $($last.ended), $($last.game_seconds) s, $($lateNote.sessions_counted) counted, step: $(@($last.steps)[0].result), $($last.why_not_counted))"
            $quietNote = Read-TestNote 'quiet'
            Check ($quietNote.last_session.session -ceq $session -and $quietNote.last_session.counted -eq $true -and $quietNote.sessions_counted -eq 2) "for the other test of this game too ($($quietNote.sessions_counted) counted)"
            $appLog = Read-WhileWritten (Join-Path $hsBase 'app-log.txt')
            Check ($appLog -like "*tests: session $session is over:*it counts for: late, quiet; not for: none*" -and $appLog -notlike '*the helper for a session''s tests stopped*') ('the app''s log tells the same, and has no line about a helper that stopped: ' + (@($appLog -split "`r?`n" | Where-Object { $_ -like "*$session*" -or $_ -like '*helper for a session*' }) -join ' // '))
            Remove-Item -LiteralPath $holderNote -Force -ErrorAction SilentlyContinue
        }
        function Check-HelperThatStops {
            $session = '20260101-000000'
            $logs = Join-Path $hsTests "logs\$session"
            $planFile = Join-Path $hsDir 'plan-with-a-mistake.json'
            $stepWithAMistake = [ordered]@{ step = 1; when = 'start'; after_seconds = 'soon'; limit_seconds = 600; has_limit = $false; runs_until_exit = $false; folder = $hsTools; log = (Join-Path $logs 'mistake-step1.log'); line = 'echo never' }
            $test = [ordered]@{ id = 'mistake'; title = 'A plan with a mistake'; sha256 = 'none'; sessions_wanted = 0; carried_game_options = $false; game_java_options = @(); server_java_options = @(); steps = @($stepWithAMistake) }
            $plan = [ordered]@{ format = 1; session = $session; button = 'Play'; game_pid = 0; game_started = (Get-Date).ToString('s'); game_dir = $hsGame; zomboid_dir = (Join-Path $hsHome 'Zomboid'); tests_dir = $hsTests; logs_dir = $logs; tests = @($test) }
            Put-File $planFile ($plan | ConvertTo-Json -Depth 6)
            $helper = Start-Process -FilePath $ps -ArgumentList ($hsArgs + ' -TestRunner "' + $planFile + '"') -WindowStyle Hidden -WorkingDirectory $hsDir -PassThru
            $ended = $helper.WaitForExit(60000)
            if (-not $ended) { Stop-Process -Id $helper.Id -Force -ErrorAction SilentlyContinue }
            $note = Read-TestNote 'mistake'
            $why = "$($note.last_session.why_not_counted)"
            Check ($ended -and $note.last_session.session -ceq $session -and $note.last_session.counted -eq $false -and $why -like 'the helper that runs the steps stopped with an error:*soon*(line *)' -and [int]$note.sessions_counted -eq 0) "a helper that is stopped by an error nobody foresaw (here: a plan with a mistake in it) still tells the test's author that the session took place and why it has no result ($why)"
            Check ((Read-WhileWritten (Join-Path $logs 'runner.log')) -like '*this helper stopped with an error, so the session is not counted:*soon*' -and (Read-WhileWritten (Join-Path $hsBase 'app-log.txt')) -like '*tests: the helper for a session''s tests stopped:*soon*') 'and its own log and the app''s log say so too'
            Remove-Item -LiteralPath $planFile -Force -ErrorAction SilentlyContinue
        }
        function Check-UpdateNoticeTickBox($ready, $readyTitle) {
            $tickBox = 'Tell me when an update is ready'
            $startupLink = Join-Path ([Environment]::GetFolderPath('Startup', 'DoNotVerify')) 'RV Friends update check.lnk'
            $hasStartupFolder = Test-Path -LiteralPath (Split-Path -Parent $startupLink)
            $linkOfThisPc = $(if (Test-Path -LiteralPath $startupLink) { [IO.File]::ReadAllBytes($startupLink) } else { $null })
            try {
                Check (Press-Button $ready.Handle 'Settings') 'Settings is pressed'
                $settings = Wait-AppWindow $hsMark 'RV Friends - Settings*' 30
                Check ($settings.Seen) ("the settings open, here for a user whose Startup folder $(if ($hasStartupFolder) { 'is there' } else { 'is missing' }) ($startupLink): " + (Tell-Window $settings))
                if (-not $settings.Seen) { return }
                if ($linkOfThisPc) { [void](Set-Tick $settings.Handle $tickBox $false) }
                $isTicked = Set-Tick $settings.Handle $tickBox $true
                $linkStarts = $(if (Test-Path -LiteralPath $startupLink) { "$((New-Object -ComObject WScript.Shell).CreateShortcut($startupLink).Arguments)" } else { 'no shortcut' })
                Check ($isTicked -and $linkStarts -like '*RVFriendsApp.ps1" -Background') "`"$tickBox`" is ticked the way a screen reader does that for its user (without a click), and Windows now starts the app's update check when the PC starts ($linkStarts)"
                $isUnticked = Set-Tick $settings.Handle $tickBox $false
                Check ($isUnticked -and -not (Test-Path -LiteralPath $startupLink)) 'unticked the same way, and Windows no longer starts it'
                Check ((Press-Button $settings.Handle 'Back') -and (Wait-AppWindow $hsMark $readyTitle 20).Seen) 'Back returns to the screen with Play and Host a game'
            } finally {
                if ($linkOfThisPc) { [IO.File]::WriteAllBytes($startupLink, $linkOfThisPc) }
                elseif (Test-Path -LiteralPath $startupLink) { Remove-Item -LiteralPath $startupLink -Force }
            }
        }
        try {
            New-Item -ItemType Directory -Path (Join-Path $hsDir 'copy'), $hsBase, $hsHome, $hsGame, $hsLink, (Join-Path $hsDir 'No Steam Here') -Force | Out-Null
            Copy-Item -LiteralPath $appFile, (Join-Path $root 'gui\rvfriends.ico') -Destination (Join-Path $hsDir 'copy')
            Add-Type -TypeDefinition $gameSource -OutputAssembly (Join-Path $hsGame 'ProjectZomboid64.exe') -OutputType WindowsApplication
            Add-Type -TypeDefinition $steamSource -OutputAssembly (Join-Path $hsSteam 'steam.exe') -OutputType WindowsApplication
            Add-Type -TypeDefinition $linkSource -OutputAssembly $linkExe -OutputType WindowsApplication
            Add-Type -TypeDefinition $exitHolderSource -OutputAssembly $hsExitHolder -OutputType WindowsApplication
            Put-File (Join-Path $hsGame 'ZombieBuddy.jar') 'stand-in for ZombieBuddy.jar'
            Put-File (Join-Path $hsGame 'zbNative.dll') 'stand-in for zbNative.dll'
            # The stand-in game gets a Java of its own in jre64, as the real game has one: a copy of the kit's
            # runtime (a real Java, so the app's try-out of the reader is a real one). And the add-on lies where
            # an update of the app puts it.
            foreach ($n in '_JAVA_OPTIONS', 'JAVA_TOOL_OPTIONS', 'JDK_JAVA_OPTIONS') { [Environment]::SetEnvironmentVariable($n, $null) }
            foreach ($part in 'bin', 'conf', 'lib') {
                & robocopy (Join-Path $hsJdk $part) (Join-Path $hsJre $part) /E /MT:8 /XF src.zip ct.sym /NFL /NDL /NJH /NJS /NP /R:1 /W:1 | Out-Null
                if ($LASTEXITCODE -ge 8) { throw "could not copy the Java kit's $part folder for the stand-in game (robocopy answered $LASTEXITCODE)" }
            }
            $ownJava = Start-Process -FilePath (Join-Path $hsJre 'bin\java.exe') -ArgumentList '-version' -RedirectStandardOutput (Join-Path $hsDir 'own-java.txt') -RedirectStandardError (Join-Path $hsDir 'own-java-err.txt') -PassThru -WindowStyle Hidden
            $null = $ownJava.Handle
            $ownJavaDone = $ownJava.WaitForExit(120000)
            Check ($ownJavaDone -and $ownJava.ExitCode -eq 0) ('the stand-in game has a Java of its own in jre64 (a copy of the Java kit), and it starts: ' + ((("" + (Read-All (Join-Path $hsDir 'own-java-err.txt'))) -split "`r?`n")[0]))
            New-Item -ItemType Directory -Path (Split-Path $hsJarNew -Parent) -Force | Out-Null
            Copy-Item -LiteralPath (Join-Path $root 'gui\RVFriendsHostAgent.jar') -Destination $hsJarNew
            # The app was set up here before (so it offers Play), knows the game folder, and can't reach GitHub
            # (a branch that doesn't exist), so it opens on "Couldn't check for updates" without running a setup.
            Put-File (Join-Path $hsBase 'installed.txt') $ver
            Put-File (Join-Path $hsBase 'settings.json') (@{ zoom = 1.0; gameDir = $hsGame; desktopLink = $true } | ConvertTo-Json)
            # Tests that start with the game: the app finds the tests folder through tests-folder.txt in its
            # own folder. One test lies in it from the start, for the player's PC below.
            New-Item -ItemType Directory -Path $hsTests, $hsTools -Force | Out-Null
            Put-File (Join-Path $hsBase 'tests-folder.txt') ($hsTests + "`r`n")
            Put-File (Join-Path $hsGame 'ProjectZomboid64.json') $hsGameSettings
            Put-File (Join-Path $hsTools 'note.ps1') $noteTool
            Put-File (Join-Path $hsTools 'recorder.ps1') $recorderTool
            Put-File (Join-Path $hsTools 'note.bat') $batTool
            Put-Test 'quiet' 'Quiet log' @{ game_java_options = @('-Xlog:safepoint:file=gclogs/quiet-%p.log') }
            $env:RVF_BASE = $hsBase; $env:USERPROFILE = $hsHome; $env:RVF_BRANCH = 'no-such-branch-for-the-host-test'
            New-Item -Path $steamKey -Force | Out-Null
            Set-ItemProperty -Path $steamKey -Name 'SteamPath' -Value $hsSteam
            $offline = "RV Friends - Couldn't check for updates*"
            $hosting = 'RV Friends - Starting Project Zomboid for hosting*'      # the screen after Host a game
            $playing = 'RV Friends - Starting Project Zomboid...*'               # the screen after Play (a player's PC, and the host PC)
            # From here on Windows hands steam:// links to the stand-in (an entry of this user's own, taken
            # away again at the end). First of all: does this PC do that at all?
            New-Item -Path "$linkKey\shell\open\command" -Force | Out-Null
            $madeLinkKey = $true
            Set-ItemProperty -Path $linkKey -Name '(default)' -Value 'URL:steam (a stand-in, made by a test of RV Friends)'
            Set-ItemProperty -Path $linkKey -Name 'URL Protocol' -Value ''
            Set-ItemProperty -Path "$linkKey\shell\open\command" -Name '(default)' -Value ('"' + $linkExe + '" "%1"')
            $linkTrouble = ''
            try { Start-Process 'steam://rvfriends/test'; $linkTrouble = Take-LinkNote 20; $linkWorks = ($linkTrouble -match '^steam://rvfriends/test/?$') } catch { $linkTrouble = $_.Exception.Message }
            Check $linkWorks "on this test PC, Windows hands a steam:// link to the stand-in for Steam's link program (it got: '$linkTrouble')"

            # ---- a player's PC: no Host a game button, and Play asks Steam to start the game, as it always did
            $win = Start-HostApp $offline
            if (-not $win.Seen) { Bad ('a player''s PC: the app should open on "Couldn''t check for updates": ' + (Tell-Window $win)) }
            else {
                Check ((Has-Button $win.Handle 'Play' $true) -and (Has-Button $win.Handle 'Try again' $true) -and @(Get-Buttons $win.Handle | Where-Object { $_.Name -like '*Host*' }).Count -eq 0) 'a player''s PC (no server settings file): Play and Try again, and no Host a game button'
                Check (@(Get-Buttons $win.Handle | Where-Object { $_.Name -like '*tests*' }).Count -eq 0 -and @(Get-Said $win.Handle '*Quiet log*').Count -eq 0) 'and nothing about tests, although a tests folder with a test in it is there'
                if (-not $linkWorks) { Bad 'a player''s Play was not pressed: with no program for steam:// links the app could only show its message box' }
                else {
                    Check (Press-Button $win.Handle 'Play') 'a player''s PC: Play is pressed'
                    $after = Wait-AppWindow $hsMark $playing 40
                    Check ($after.Seen) ('the app says that the game is starting: ' + (Tell-Window $after))
                    $gotLink = Take-LinkNote 20
                    Check ($gotLink -match $WANT_LINK_LIKE) "a player's Play asks Steam to start the game: Windows was handed the link steam://rungameid/108600 (it got: '$gotLink')"
                    Start-Sleep -Seconds 2
                    Check (-not (Test-Path -LiteralPath $gameNote) -and @(Get-StandIns).Count -eq 0) 'and the app itself started neither the game nor Steam there'
                    Check (-not (Test-Path -LiteralPath (Join-Path $hsTests 'status')) -and -not (Test-Path -LiteralPath (Join-Path $hsBase 'tests-run')) -and @(Get-Runners).Count -eq 0) 'nor anything for the test in the tests folder: a player''s PC never looks at tests'
                    if ($after.Seen) {
                        Show-Uia 'a player''s "Starting Project Zomboid" screen' (Test-Uia $after.Handle); Save-Screen 'host-0-a-players-play'
                        Check (@(Get-Said $after.Handle '*Steam is opening the game*').Count -ge 1 -and @(Get-Said $after.Handle '*hosting*').Count -eq 0 -and (Has-Button $after.Handle 'How to join' $true)) 'the screen after it is the players'' own: Steam is opening the game, How to join, and not a word about hosting'
                    }
                    $hsLog = "" + (Read-All (Join-Path $hsBase 'app-log.txt'))
                    Check ($hsLog -like '*play: Play was pressed*' -and $hsLog -notlike '*host:*') 'the app noted that press in its log, and nothing about hosting'
                }
            }
            Stop-MarkedApps $hsMark
            # From here to the cases about tests further down, the tests folder is there and empty. So every
            # case in between also shows that the app then starts the game exactly as it did before there
            # were tests (Check-GameStart wants the start line and the variable to the letter).
            Remove-Item -LiteralPath (Join-Path $hsTests 'quiet.json') -Force

            # ---- the host PC, Steam open with someone logged in: the button starts the game for hosting, at once
            Put-File $hsIni "PVP=false`r`n"
            Start-StandInSteam 'login-now'
            if (-not (Wait-File $steamLogin 30)) { Bad 'the stand-in Steam did not get as far as "someone is logged in"' }
            $win = Start-HostApp $offline
            if (-not $win.Seen) { Bad ('the host PC: the app should open on "Couldn''t check for updates": ' + (Tell-Window $win)) }
            else {
                Show-Uia 'the host PC''s screen' (Test-Uia $win.Handle)
                Save-Screen 'host-1-button'
                Check ((Has-Button $win.Handle 'Play' $true) -and (Has-Button $win.Handle 'Host a game' $true)) 'the host PC (it has the server settings file): Play and Host a game'
                Check (@(Get-Said $win.Handle '*Play and Host a game both start the game ready for hosting*').Count -ge 1) 'and the screen says that both of them start the game ready for hosting'
                Check (Press-Button $win.Handle 'Host a game') 'Host a game can be pressed by its name, without the mouse'
                $after = Wait-AppWindow $hsMark $hosting 40
                Check ($after.Seen) ('Steam shows someone logged in, so the app starts the game at once and says so: ' + (Tell-Window $after))
                Check-GameStart 'Host a game, Steam open' $WANT_READER ''
                Check ((Test-Path -LiteralPath $hsJarHome) -and (Hash256 $hsJarHome) -eq $OUR_JARS['gui\RVFriendsHostAgent.jar']) 'the app keeps its own copy of the add-on next to itself (not in app\, which an update replaces while a game may still hold the file)'
                Check (@(Get-StandIns | Where-Object { $_.ProcessName -eq 'steam' }).Count -eq 1) 'Steam was already open, so the app did not start it again'
                Check ((Take-LinkNote 3) -eq '') 'and the start was not handed to Steam''s link'
                if ($after.Seen) { Show-Uia 'the "Starting Project Zomboid for hosting" screen' (Test-Uia $after.Handle); Save-Screen 'host-2-starting'; Check-ReaderNote $after.Handle 'with the reader in the game' $true }
                $hsLog = "" + (Read-All (Join-Path $hsBase 'app-log.txt'))
                Check ($hsLog -like '*host: Host a game was pressed, Steam is ready*' -and $hsLog -like '*host: started the game for hosting*' -and $hsLog -like '*host: the game got the reader*') 'the app noted the button, the start, and the reader, in its log'
            }
            Stop-MarkedApps $hsMark

            # ---- the game is open: neither button may start a second copy; both come back when it is closed
            if (@(Get-StandIns | Where-Object { $_.ProcessName -eq 'ProjectZomboid64' }).Count -eq 0) { Bad 'the stand-in game should still be open for the next check (it must outlive the app that started it), and it is not' }
            else {
                $win = Start-HostApp $offline
                if (-not $win.Seen) { Bad ('with the game open: ' + (Tell-Window $win)) }
                else {
                    Start-Sleep -Seconds 3
                    $said = @(Get-UiaControls $win.Handle | Where-Object { $_.Kind -eq 'Text' -and $_.Name -like '*quit the game first*' })
                    Check ((Has-Button $win.Handle 'The game is running' $false) -and (Has-Button $win.Handle 'Host a game' $false) -and $said.Count -ge 1) 'while the game is open: Play reads "The game is running", Host a game is switched off, and the screen says to quit the game first if it was started from Steam'
                    Check (-not (Press-Button $win.Handle 'Host a game') -and -not (Press-Button $win.Handle 'The game is running') -and -not (Press-Button $win.Handle 'Play')) 'and neither of the two buttons can be pressed then'
                    Stop-StandIn 'ProjectZomboid64' $hsGame
                    $back = $false
                    foreach ($try in 1..20) { Start-Sleep -Milliseconds 700; if ((Has-Button $win.Handle 'Play' $true) -and (Has-Button $win.Handle 'Host a game' $true)) { $back = $true; break } }
                    Check $back 'when the game is closed, Play and Host a game come back by themselves'
                }
            }
            Reset-HostCase

            # ---- the host PC, Play: it starts the game in the very same way, ready for hosting, and never through
            #      Steam's link. (Until 2026.12.13.3 Play asked Steam on the host PC too. A server hosted from a
            #      game that Steam started gets neither the mods' Java parts nor the reader, and on 2026-12-12
            #      such a game was used for hosting on the host PC.)
            Remove-Item -LiteralPath $gameNote, $serverNote -Force -ErrorAction SilentlyContinue
            $win = Start-HostApp $offline
            if (-not $win.Seen) { Bad ('the host PC, for Play: ' + (Tell-Window $win)) }
            else {
                Check (Press-Button $win.Handle 'Play') 'on the host PC, Play is pressed'
                $after = Wait-AppWindow $hsMark $playing 40
                Check ($after.Seen) ('Steam shows someone logged in, so the app starts the game at once and says so: ' + (Tell-Window $after))
                Check-GameStart 'Play on the host PC, Steam open' $WANT_READER ''
                Check ((Take-LinkNote 3) -eq '') 'and it did not hand the start to Steam''s link (a game that Steam starts hosts without the mods'' Java parts and without the reader)'
                Check (@(Get-StandIns | Where-Object { $_.ProcessName -eq 'ProjectZomboid64' }).Count -eq 1 -and @(Get-StandIns | Where-Object { $_.ProcessName -eq 'steam' }).Count -eq 1) 'one game is open, and Steam was not started a second time'
                if ($after.Seen) {
                    Show-Uia 'the host PC''s "Starting Project Zomboid" screen after Play' (Test-Uia $after.Handle); Save-Screen 'host-2b-after-play'
                    Check-ReaderNote $after.Handle 'after Play, with the reader in the game' $true
                    Check (@(Get-Said $after.Handle '*ready for hosting*').Count -ge 1 -and @(Get-Said $after.Handle '*Steam is opening the game*').Count -eq 0) 'the screen says that this game is ready for hosting (and not that Steam is opening it)'
                }
                $hsLog = "" + (Read-All (Join-Path $hsBase 'app-log.txt'))
                $sincePlay = $(if ($hsLog -match '(?s)^.*host: Play was pressed, Steam is ready(.*)$') { $Matches[1] } else { '' })
                Check ($sincePlay -like '*host: started the game for hosting*' -and $sincePlay -like '*host: the game got the reader*' -and $sincePlay -notlike '*play: *') 'the app noted in its log that it was Play, the start, and the reader (and no request to Steam)'
            }
            Reset-HostCase

            # ---- tests that start with the game. Looking into a problem on the host PC often needs a recording
            #      of a real play session, and nobody should have to find and start files for that before
            #      playing. A test is one small file in the tests folder, and the app starts what it names
            #      when Play or Host a game is pressed. (Steam is still open with someone logged in.)
            #      Three tests that can run: one with everything a test can have (an option that changes how
            #      Java runs, one that only writes a log, one for the hosted server, a folder to make, and
            #      four steps), one whose option can't go together with the game's own (the game's settings
            #      file picks another memory cleaner for this Windows), and one that only writes a log.
            #      And four files that must not run.
            $hsUntilDay = (Get-Date).AddDays(5).ToString('MMMM d', [Globalization.CultureInfo]::InvariantCulture)
            Put-Test 'check-all' 'Check everything' @{ sessions = 1
                game_java_options = @('-Drvf.test=one two', '-Xlog:gc:file=gclogs/client-%p.log'); server_java_options = @('-Drvf.server=yes'); folders = @('{game}\gclogs')
                steps = @(
                    @{ when = 'start'; run = (Join-Path $hsTools 'note.ps1'); args = @('start', '{logs} and {pid}') },
                    @{ when = 'in-world'; after_minutes = 0.05; run = (Join-Path $hsTools 'recorder.ps1'); runs_until_exit = $true },
                    @{ when = 'in-world'; run = (Join-Path $hsTools 'note.bat'); args = @('in the world') },
                    @{ when = 'exit'; run = (Join-Path $hsTools 'note.ps1'); args = @('exit', '{session}') }) }
            Put-Test 'clash' 'Second memory cleaner' @{ game_java_options = @('-XX:+UseG1GC') }
            Put-Test 'quiet' 'Quiet log' @{ game_java_options = @('-Xlog:safepoint:file=gclogs/quiet-%p.log') }
            Put-Test 'Bad Name' 'A file with a wrong name' @{ game_java_options = @('-Xlog:gc') }
            Put-Test 'loads-code' 'Loads other code' @{ game_java_options = @('-javaagent:other.jar') }
            Put-Test 'too-late' 'Past its last day' @{ until = (Get-Date).AddDays(-1).ToString('yyyy-MM-dd'); game_java_options = @('-Xlog:gc') }
            Put-Test 'put-off' 'Switched off by its author' @{ on = $false; game_java_options = @('-Xlog:gc') }
            # The console.txt of the game before is still there, and it shows a world.
            $hsConsole = Join-Path $hsHome 'Zomboid\console.txt'
            Put-File $hsConsole "LOG  : General      f:0> the game before this one`r`nLOG  : General      f:900> its world`r`n"
            (Get-Item -LiteralPath $hsConsole).LastWriteTime = (Get-Date).AddMinutes(-20)
            Remove-Item -LiteralPath $gameNote, $serverNote -Force -ErrorAction SilentlyContinue
            $hsSession = ''; $hsLogs = ''; $hsGamePid = -1
            $win = Start-HostApp $offline
            if (-not $win.Seen) { Bad ('the host PC, with tests in its tests folder: ' + (Tell-Window $win)) }
            else {
                Check (@(Get-Said $win.Handle 'New: Check everything').Count -eq 1 -and @(Get-Said $win.Handle 'New: Second memory cleaner').Count -eq 1 -and @(Get-Said $win.Handle 'New: Quiet log').Count -eq 1 -and (Has-Button $win.Handle 'Choose tests...' $true)) 'the host PC, with tests in its tests folder: the screen lists the three tests that can run, as new ones, and offers Choose tests'
                Check ((@(Get-Said $win.Handle '*wrong name*').Count + @(Get-Said $win.Handle '*Bad Name*').Count + @(Get-Said $win.Handle '*Loads other code*').Count + @(Get-Said $win.Handle '*Past its last day*').Count + @(Get-Said $win.Handle '*Switched off by its author*').Count) -eq 0) 'and says nothing about the four files that must not run'
                Show-Uia 'the host PC''s screen with tests' (Test-Uia $win.Handle); Save-Screen 'host-7-tests-listed'
                $badName = Read-TestNote 'Bad Name'; $loadsCode = Read-TestNote 'loads-code'; $tooLate = Read-TestNote 'too-late'; $putOff = Read-TestNote 'put-off'
                Check ($badName.state -ceq 'refused' -and $loadsCode.state -ceq 'refused' -and "$($loadsCode.why)" -like '*-javaagent*' -and $tooLate.state -ceq 'ended' -and $putOff.state -ceq 'author-off') ("for whoever wrote them, the app notes in the tests folder why each of those four does not run (wrong name: $($badName.state), $($badName.why); loads code: $($loadsCode.state), $($loadsCode.why); past its day: $($tooLate.state); put off: $($putOff.state))")
                Check (Press-Button $win.Handle 'Play') 'Play is pressed'
                $ask = Wait-AppWindow $hsMark 'RV Friends - Start the 3 new tests with the game*' 30
                Check ($ask.Seen) ('the app asks first whether the three new tests may start with the game: ' + (Tell-Window $ask))
                Check (-not (Test-Path -LiteralPath $gameNote)) 'and it has not started the game yet'
                if ($ask.Seen) {
                    Show-Uia 'the question about new tests' (Test-Uia $ask.Handle); Save-Screen 'host-8-tests-question'
                    Check (@(Get-Said $ask.Handle 'Check everything also changes how the game runs').Count -eq 1 -and @(Get-Said $ask.Handle 'Second memory cleaner also changes how the game runs').Count -eq 1 -and @(Get-Said $ask.Handle 'Quiet log also changes*').Count -eq 0) 'the question says which of them do more than record: the two with an option that changes how Java runs, and not the one that only writes a log'
                    $thereBefore = @(Get-ScreenWindows | ForEach-Object { $_.Handle })
                    Check (Press-Button $ask.Handle 'Yes, start them too') 'Yes, start them too is pressed'
                    $after = Wait-AppWindow $hsMark $playing 120
                    Check ($after.Seen) ('the app tries the tests'' options out on the game''s own Java, starts the game and says so: ' + (Tell-Window $after))
                    Check-TestsStart 'Play with tests' @('-Drvf.test=one two', '-Xlog:gc:file=gclogs/client-%p.log', '-Xlog:safepoint:file=gclogs/quiet-%p.log') '"-Drvf.server=yes"'
                    # (The program that the stand-in game starts the way the real game starts its server has the
                    # same name. It ends at once, and this waits until it has, so that one process is left.)
                    $gameProc = @()
                    foreach ($look in 1..20) {
                        $gameProc = @(Get-StandIns | Where-Object { $_.ProcessName -eq 'ProjectZomboid64' })
                        if ($gameProc.Count -le 1) { break }
                        Start-Sleep -Milliseconds 250
                    }
                    $gameStarted = Get-Date
                    if ($gameProc.Count -eq 1) { $hsGamePid = [int]$gameProc[0].Id; try { $gameStarted = $gameProc[0].StartTime } catch {} }
                    $leftOut = "$((Read-TestNote 'clash').last_session.left_out)"
                    Check ($leftOut -like '*would not start with it*' -and $leftOut -notlike '*could not be tried out*') "the test whose option can't go together with the game's own was found by trying, and left out of this start. That also shows the try-out used the game's own options: the entry for this Windows from its settings file, and not the option that loads the mod loader (its note says: $leftOut)"
                    Check ((Test-Path -LiteralPath (Join-Path $hsGame 'gclogs')) -and @(Get-ChildItem -LiteralPath (Join-Path $hsGame 'gclogs') -Filter 'client-*.log' -ErrorAction SilentlyContinue).Count -ge 1) 'the folder a test asked for was made in the game folder before the try-out, which ran there with the test''s own option (it left a small log of its own)'
                    if ($after.Seen) {
                        Show-Uia 'the "Starting Project Zomboid" screen with tests' (Test-Uia $after.Handle); Save-Screen 'host-9-tests-running'
                        Check (@(Get-Said $after.Handle 'A test is running with this game: Check everything').Count -eq 1 -and @(Get-Said $after.Handle 'A test is running with this game: Quiet log').Count -eq 1 -and @(Get-Said $after.Handle 'A test was left out this time: Second memory cleaner').Count -eq 1 -and (Has-Button $after.Handle 'Show details' $true)) 'the screen names the two tests that run with this game and the one that was left out, and offers the details'
                    }
                    # The step for the start of the game.
                    $startNote = Join-Path $hsTools 'start.txt'
                    if (-not (Wait-File $startNote 45)) { Bad 'the step for the start of the game did not run (its program left no note)' }
                    else {
                        $startSaid = "" + (Read-All $startNote)
                        if ($startSaid -match '\|session=(\d{8}-\d{6})\|') { $hsSession = $Matches[1]; $hsLogs = Join-Path $hsTests "logs\$hsSession" }
                        $startWant = "start|$hsLogs and $hsGamePid|pid=$hsGamePid|test=check-all|session=$hsSession|logs=$hsLogs|game=$hsGame|zomboid=$(Join-Path $hsHome 'Zomboid')|tests=$hsTests"
                        Check ($hsSession -and $startSaid -ceq $startWant) "the step for the start of the game ran: a PowerShell file in a folder with a space and brackets in its name, with both of its arguments whole, the game's process number in place of {pid}, and the variables that tell it the game, the test and this session's folders (it was told: $startSaid)"
                        Check (@(Get-NewConsoles $thereBefore).Count -eq 0) ('and neither the helper nor the step put a console window on screen or in the taskbar' + $(if (@(Get-NewConsoles $thereBefore).Count -gt 0) { ' (' + (Tell-Consoles (Get-NewConsoles $thereBefore)) + ')' } else { '' }))
                    }
                    # The steps for "in the world" wait until the game's own log shows that the world runs.
                    $recNote = Join-Path $hsTools 'recorder-started.txt'; $batNote = Join-Path $hsTools 'bat-ran.txt'
                    Start-Sleep -Seconds 3
                    Check (-not (Test-Path -LiteralPath $recNote) -and -not (Test-Path -LiteralPath $batNote)) 'the steps for "in the world" wait: the console.txt of the game before, which shows a world, does not count'
                    [IO.File]::WriteAllText($hsConsole, "LOG  : General      f:0> a new game starts`r`nLOG  : Mod          f:0> loading the mods`r`n")
                    Start-Sleep -Seconds 4
                    Check (-not (Test-Path -LiteralPath $recNote) -and -not (Test-Path -LiteralPath $batNote)) 'nor do the start, the main menu and the loading of this game (frame 0 in its console.txt)'
                    [IO.File]::AppendAllText($hsConsole, "LOG  : General      f:1> the world runs`r`n")
                    $batRan = Wait-File $batNote 30; $recRan = Wait-File $recNote 30
                    Check ($batRan -and $recRan) 'once the game''s console.txt shows a frame above 0, the steps for "in the world" start, the one that waits three more seconds too'
                    Start-Sleep -Seconds 1
                    $batSaid = "" + (Read-All $batNote)
                    Check ($batSaid -like 'bat ran with in the world policy=`[`]*after the pause*') ('a batch file runs with its argument and without PowerShell''s own start-up note, and a "pause" in it does not hold it up, because a step has no keyboard (it wrote: ' + (($batSaid.Trim()) -replace "`r?`n", ' / ') + ')')
                    # Closing the app's window ends neither the game nor the helper for its tests.
                    if ($after.Seen) {
                        Check (Press-Button $after.Handle 'Close this window') 'Close this window is pressed'
                        $until = (Get-Date).AddSeconds(20)
                        while ((Get-Date) -lt $until -and @(Get-MarkedApps $hsMark | Where-Object { $_.ProcessId -eq $after.ProcId }).Count -gt 0) { Start-Sleep -Milliseconds 400 }
                        Check (@(Get-MarkedApps $hsMark | Where-Object { $_.ProcessId -eq $after.ProcId }).Count -eq 0 -and @(Get-Runners).Count -eq 1 -and @(Get-StandIns | Where-Object { $_.ProcessName -eq 'ProjectZomboid64' }).Count -eq 1) 'the app is closed, and the game and the helper for its tests carry on without it'
                    }
                    # The game is quit after more than half a minute (a game that closes sooner is the next case).
                    $stay = 34 - ((Get-Date) - $gameStarted).TotalSeconds
                    if ($stay -gt 0) { Start-Sleep -Milliseconds ([int]($stay * 1000)) }
                    $recPid = 0; [void][int]::TryParse(("" + (Read-All $recNote)).Trim(), [ref]$recPid)
                    Stop-StandIn 'ProjectZomboid64' $hsGame
                    Check (Wait-NoRunner 90) 'when the game is quit, the helper finishes and ends by itself'
                    Check ($recPid -gt 0 -and -not (Get-Process -Id $recPid -ErrorAction SilentlyContinue) -and -not (Test-Path -LiteralPath (Join-Path $hsTools 'recorder-ended-by-itself.txt'))) 'the step that runs until the game ends was ended with the game (its program is gone, and it did not get to its own end)'
                    $exitSaid = "" + (Read-All (Join-Path $hsTools 'exit.txt'))
                    Check ($hsSession -and $exitSaid.StartsWith("exit|$hsSession|")) "and the step for the end of the game ran after that (it was told: $exitSaid)"
                    $allNote = Read-TestNote 'check-all'
                    $stepResults = (@($allNote.last_session.steps | ForEach-Object { "$($_.when)=$($_.result)" }) -join ', ')
                    Check ($allNote.state -ceq 'done' -and $allNote.sessions_counted -eq 1 -and $allNote.last_session.counted -eq $true -and $allNote.last_session.reached_world -eq $true -and $allNote.last_session.game_pid -eq $hsGamePid -and $stepResults -ceq 'start=ok, in-world=ended with the game, in-world=ok, exit=ok') ("the test's note in the tests folder tells its author all of it: the session counts, with one session wanted the test is done, the world was reached, and what became of each step (state $($allNote.state), $($allNote.sessions_counted) counted, $($allNote.last_session.why_not_counted); steps: $stepResults)")
                    $quietNote = Read-TestNote 'quiet'
                    Check ($quietNote.state -ceq 'on' -and $quietNote.sessions_counted -eq 1 -and $quietNote.last_session.game_java_options -ceq 'used') "the test that only writes a log has one session counted too, and stays on for the next one (state $($quietNote.state), $($quietNote.sessions_counted) counted)"
                    $stepPrinted = "" + $(if ($hsLogs) { Read-All (Join-Path $hsLogs 'check-all-step1.log') } else { '' })
                    Check ($stepPrinted -like '*the stand-in step start ran*' -and $hsLogs -and (Test-Path -LiteralPath (Join-Path $hsLogs 'runner.log'))) 'what a step prints is kept in this session''s folder of logs, next to the helper''s own log'
                    $hsLog = "" + (Read-All (Join-Path $hsBase 'app-log.txt'))
                    Check ($hsLog -like "*tests: session $hsSession, started with the game: check-all, quiet; their helper is process*" -and $hsLog -like '*tests: clash was left out of this start:*' -and $hsLog -like "*tests: session $hsSession is over:*it counts for: check-all, quiet; not for: none*") ('the app''s log tells the same: ' + (@($hsLog -split "`r?`n" | Where-Object { $_ -like '*tests: session*' }) -join ' // '))
                }
            }
            Stop-MarkedApps $hsMark
            Stop-StandIn 'ProjectZomboid64' $hsGame
            Remove-Item -LiteralPath $gameNote, $serverNote, (Join-Path $hsTests 'clash.json') -Force -ErrorAction SilentlyContinue

            # ---- a game that closes right after a start that carried a test's options for Java: the app can't
            #      know that the test was not the cause, so that test is switched off, and the next start is
            #      one without it. The person at the PC can switch it on again in the list of tests.
            $win = Start-HostApp $offline
            if (-not $win.Seen) { Bad ('the host PC, the second time with tests: ' + (Tell-Window $win)) }
            else {
                Check (@(Get-Said $win.Handle 'Quiet log').Count -eq 1 -and @(Get-Said $win.Handle "*It runs with every play session until $hsUntilDay.").Count -eq 1 -and @(Get-Said $win.Handle '*Check everything*').Count -eq 0) 'the next time the screen lists the test that goes on, with its last day, and no longer the one that is finished'
                Check (Press-Button $win.Handle 'Host a game') 'Host a game is pressed'
                $after = Wait-AppWindow $hsMark $hosting 90
                Check ($after.Seen) ('there is no question this time, because it was answered, and the game starts: ' + (Tell-Window $after))
                Check-TestsStart 'Host a game with the test that goes on' @('-Xlog:safepoint:file=gclogs/quiet-%p.log') ''
                Stop-StandIn 'ProjectZomboid64' $hsGame      # the game "closes" a few seconds after its start
                Check (Wait-NoRunner 90) 'the game closes a few seconds after its start, and the helper ends'
                $quietNote = Read-TestNote 'quiet'
                Check ($quietNote.state -ceq 'stopped' -and $quietNote.stopped_sha256 -ceq (Hash256 (Join-Path $hsTests 'quiet.json')) -and "$($quietNote.why)" -like 'the game closed * seconds after a start that carried this test*' -and $quietNote.sessions_counted -eq 1 -and $quietNote.last_session.counted -eq $false) "the test whose option that game carried is switched off, for the file as it is now, and the session does not count (state $($quietNote.state): $($quietNote.why))"
            }
            Stop-MarkedApps $hsMark
            Remove-Item -LiteralPath $gameNote, $serverNote -Force -ErrorAction SilentlyContinue
            $win = Start-HostApp $offline
            if (-not $win.Seen) { Bad ('the host PC, after a test was switched off: ' + (Tell-Window $win)) }
            else {
                Check (@(Get-Said $win.Handle 'Quiet log was switched off').Count -eq 1) 'the next time the screen says that this test was switched off, and where to switch it on again'
                Save-Screen 'host-10-a-test-was-switched-off'
                Check (Press-Button $win.Handle 'Choose tests...') 'Choose tests is pressed'
                $pick = Wait-AppWindow $hsMark 'RV Friends - Tests that start with the game*' 30
                Check ($pick.Seen) ('the list of tests opens: ' + (Tell-Window $pick))
                if ($pick.Seen) {
                    Show-Uia 'the list of tests' (Test-Uia $pick.Handle); Save-Screen 'host-11-choose-tests'
                    Check ((Get-Tick $pick.Handle 'Quiet log') -eq 'Off' -and (Get-Tick $pick.Handle 'Ask me before a new test runs for the first time') -eq 'On') 'it has a tick box for the test that was switched off, without a tick, and "Ask me before a new test runs for the first time" is ticked'
                    Check (@(Get-Said $pick.Handle 'Not running: *Check everything (finished)*Loads other code (its file has a mistake)*').Count -eq 1) ('and one line names the tests that can''t run any more, with the reason: ' + (@(Get-Said $pick.Handle 'Not running:*' | ForEach-Object { $_.Name }) -join ' '))
                    $tickedOn = Set-Tick $pick.Handle 'Quiet log' $true
                    $askOff = Set-Tick $pick.Handle 'Ask me before a new test runs for the first time' $false
                    Check ($tickedOn -and $askOff) 'the test is ticked and "Ask me" is unticked, the way a screen reader does that for its user (without a click)'
                    $kept = Read-Json (Join-Path $hsBase 'tests-answers.json')
                    Check ($kept.ask -eq $false -and $kept.tests.quiet.yes -eq $true -and $kept.tests.quiet.sha256 -ceq (Hash256 (Join-Path $hsTests 'quiet.json'))) 'and the app keeps both answers, the one about the test for the file as it is now'
                    Check ((Press-Button $pick.Handle 'Back') -and (Wait-AppWindow $hsMark $offline 20).Seen) 'Back returns to the screen with Play and Host a game'
                    Check (@(Get-Said $win.Handle 'Quiet log').Count -eq 1 -and @(Get-Said $win.Handle 'Quiet log was switched off').Count -eq 0) 'where the test is listed as one that starts with the game again'
                    try { Check-UpdateNoticeTickBox $win $offline } catch { Bad "the tick box for the update check in the settings: the check itself stopped: $($_.Exception.Message) (line $($_.InvocationInfo.ScriptLineNumber))" }

                    # ---- with "Ask me" unticked, a new test that only records starts without a question. A new
                    #      test that changes how Java runs asks all the same, and Not this one leaves it out.
                    Put-Test 'late' 'Late log' @{ game_java_options = @('-Xlog:gc+heap:file=gclogs/late-%p.log'); steps = @(@{ when = 'exit'; run = (Join-Path $hsTools 'note.ps1'); args = @('gone', '{session}') }) }
                    Put-Test 'late-change' 'Late change' @{ game_java_options = @('-Drvf.late=yes') }
                    Check (Press-Button $win.Handle 'Play') 'two more tests arrive while the app is open, and Play is pressed'
                    $ask = Wait-AppWindow $hsMark 'RV Friends - Start the new test with the game*' 30
                    Check ($ask.Seen) ('the app asks about one new test: ' + (Tell-Window $ask))
                    if ($ask.Seen) {
                        Show-Uia 'the question about one new test' (Test-Uia $ask.Handle); Save-Screen 'host-12-one-new-test'
                        Check (@(Get-Said $ask.Handle 'Late change also changes how the game runs').Count -eq 1 -and @(Get-Said $ask.Handle '*Late log*').Count -eq 0 -and -not (Test-Path -LiteralPath $gameNote)) 'it is the one that changes how Java runs; the one that only records is not asked about'
                        Check (Press-Button $ask.Handle 'Not this one') 'Not this one is pressed'
                        $after = Wait-AppWindow $hsMark $playing 90
                        Check ($after.Seen) ('the game starts all the same: ' + (Tell-Window $after))
                        Check-TestsStart 'Play, after Not this one' @('-Xlog:gc+heap:file=gclogs/late-%p.log', '-Xlog:safepoint:file=gclogs/quiet-%p.log') ''
                        if ($after.Seen) {
                            Check (@(Get-Said $after.Handle 'A test is running with this game: Late log').Count -eq 1 -and @(Get-Said $after.Handle 'A test is running with this game: Quiet log').Count -eq 1 -and @(Get-Said $after.Handle '*Late change*').Count -eq 0 -and @(Get-Said $after.Handle 'A test was left out*').Count -eq 0) 'with the new test that only records and the one that was ticked again, and without the one that was turned down'
                        }
                        Check ((Read-TestNote 'late-change').state -ceq 'off' -and (Read-TestNote 'late').state -ceq 'on' -and (Read-TestNote 'quiet').state -ceq 'on') 'and the notes in the tests folder say so: off, on, on'
                    }
                }
            }
            try { Check-GameThatClosesDownSlowly } catch { Bad "a game that closes down slowly: the check itself stopped: $($_.Exception.Message) (line $($_.InvocationInfo.ScriptLineNumber))" }
            Reset-HostCase
            try { Check-HelperThatStops } catch { Bad "a helper that is stopped by an error: the check itself stopped: $($_.Exception.Message) (line $($_.InvocationInfo.ScriptLineNumber))" }
            # The cases that follow are about other things: the tests folder is empty again, and "Ask me" stays
            # unticked for the test that goes with the very last case.
            Get-ChildItem -LiteralPath $hsTests -Filter '*.json' -File | Remove-Item -Force
            Put-File (Join-Path $hsBase 'tests-answers.json') '{ "ask": false, "tests": {} }'

            # ---- Steam is open but nobody is logged in: the app waits, then asks, and never starts on a guess.
            #      In this case the game's own Java can't load add-ons (its instrument.dll is gone): the app
            #      finds that out by trying, starts the game without the reader, and says so.
            Invoke-Soon { Rename-Item -LiteralPath (Join-Path $hsJre 'bin\instrument.dll') -NewName 'instrument.dll.off' }
            Stop-StandIn 'steam' $hsSteam
            Start-StandInSteam 'never-login'
            $win = Start-HostApp $offline
            if (-not $win.Seen) { Bad ('with Steam open and nobody logged in: ' + (Tell-Window $win)) }
            else {
                Check (Press-Button $win.Handle 'Host a game') 'with Steam open but nobody logged in, Host a game is pressed'
                $wait = Wait-AppWindow $hsMark 'RV Friends - Waiting for Steam*' 30
                Check ($wait.Seen) ('the app says it is waiting for Steam: ' + (Tell-Window $wait))
                if ($wait.Seen) { Show-Uia 'the "Waiting for Steam" screen' (Test-Uia $wait.Handle) }
                $ask = Wait-AppWindow $hsMark 'RV Friends - Is Steam ready*' 60
                Check ($ask.Seen) ('after a while it asks whether Steam is ready: ' + (Tell-Window $ask))
                Check (-not (Test-Path -LiteralPath $gameNote)) 'and in all that time it has not started the game'
                if ($ask.Seen) {
                    Show-Uia 'the "Is Steam ready?" screen' (Test-Uia $ask.Handle); Save-Screen 'host-3-is-steam-ready'
                    Check (Press-Button $ask.Handle 'Start the game') 'Start the game is pressed there (the person at the PC says that Steam is ready)'
                    $after = Wait-AppWindow $hsMark $hosting 40
                    Check ($after.Seen) ('the app then starts the game: ' + (Tell-Window $after))
                    Check-GameStart 'Start the game, on the word of the person at the PC, with a Java that can''t load add-ons' '' ''
                    if ($after.Seen) { Check-ReaderNote $after.Handle 'without the reader' $false; Save-Screen 'host-3b-without-the-reader' }
                    $hsLog = "" + (Read-All (Join-Path $hsBase 'app-log.txt'))
                    Check ($hsLog -like '*host: the game was started WITHOUT the reader*would not start with it*') ('and the app''s log says why: ' + (@($hsLog -split "`r?`n" | Where-Object { $_ -like '*WITHOUT the reader*' }) | Select-Object -Last 1))
                }
            }
            Reset-HostCase
            Invoke-Soon { Rename-Item -LiteralPath (Join-Path $hsJre 'bin\instrument.dll.off') -NewName 'instrument.dll' }

            # ---- Steam is closed, and was closed by force the last time (its old notes are still there): the app
            #      opens Steam, doesn't take the old notes for a login, and starts the game once someone is logged in
            $oldSteam = @(Get-StandIns | Where-Object { $_.ProcessName -eq 'steam' } | ForEach-Object { $_.Id })
            Stop-StandIn 'steam' $hsSteam
            Remove-Item -LiteralPath $steamNote, $steamLogin, (Join-Path $hsSteam 'login-now.txt'), (Join-Path $hsSteam 'never-login.txt') -Force -ErrorAction SilentlyContinue
            if (-not (Test-Path $activeKey)) { New-Item -Path $activeKey -Force | Out-Null }
            Set-ItemProperty -Path $activeKey -Name 'pid' -Value $(if ($oldSteam.Count -gt 0) { [int]$oldSteam[0] } else { 4 }) -Type DWord
            Set-ItemProperty -Path $activeKey -Name 'ActiveUser' -Value 9999 -Type DWord
            # This PC has something in the variable _JAVA_OPTIONS, and it is something Java can't use. The
            # game's Java never gets to see that variable (the game's starter deletes it), so the app's
            # try-out of the reader must not look at it either, and the app must leave it as it is.
            $env:_JAVA_OPTIONS = '-XX:NoSuchOptionOfJava'
            $win = Start-HostApp $offline
            Remove-Item Env:\_JAVA_OPTIONS -ErrorAction SilentlyContinue
            if (-not $win.Seen) { Bad ('with Steam closed: ' + (Tell-Window $win)) }
            else {
                Check (Press-Button $win.Handle 'Host a game') 'with Steam closed, Host a game is pressed'
                $wait = Wait-AppWindow $hsMark 'RV Friends - Opening Steam first*' 30
                Check ($wait.Seen) ('the app says it is opening Steam first: ' + (Tell-Window $wait))
                [void](Wait-File $steamNote 15)
                $toldSteam = Read-Note $steamNote
                Check (@(Get-StandIns | Where-Object { $_.ProcessName -eq 'steam' }).Count -eq 1 -and (Same-Folder $toldSteam.folder $hsSteam) -and "$($toldSteam.policy)" -eq '') 'it started Steam itself, in Steam''s own folder, and without PowerShell''s own start-up note'
                if ($wait.Seen) { Show-Uia 'the "Opening Steam first" screen' (Test-Uia $wait.Handle); Save-Screen 'host-4-steam-first' }
                Start-Sleep -Seconds 4
                Check (-not (Test-Path -LiteralPath $gameNote) -or (Test-Path -LiteralPath $steamLogin)) 'it does not start the game while nobody is logged in: what a Steam closed by force left behind doesn''t count as a login'
                $after = Wait-AppWindow $hsMark $hosting 90
                Check ($after.Seen) ('once Steam shows someone logged in, the app starts the game by itself: ' + (Tell-Window $after))
                Check-GameStart 'Host a game, Steam closed at first, on a PC whose own _JAVA_OPTIONS holds something Java can''t use' $WANT_READER '-XX:NoSuchOptionOfJava'
                if ((Test-Path -LiteralPath $gameNote) -and (Test-Path -LiteralPath $steamLogin)) {
                    Check ((Get-Item -LiteralPath $gameNote).LastWriteTimeUtc -gt (Get-Item -LiteralPath $steamLogin).LastWriteTimeUtc) 'and the game was started after Steam showed the login, not before'
                } else { Bad 'the stand-in Steam never showed a login, or the game was never started' }
            }
            Reset-HostCase

            # ---- the add-on's file is not the one this version of the app expects (and the app has no good copy
            #      of its own): it is not handed to the game, the game starts without the reader, the app says so
            Remove-Item -LiteralPath $hsJarHome -Force -ErrorAction SilentlyContinue
            Put-File $hsJarNew 'this is not the add-on'
            $win = Start-HostApp $offline
            if (-not $win.Seen) { Bad ('with a changed add-on file: ' + (Tell-Window $win)) }
            else {
                Check (Press-Button $win.Handle 'Host a game') 'with an add-on file that isn''t ours, Host a game is pressed'
                $after = Wait-AppWindow $hsMark $hosting 40
                Check ($after.Seen) ('the app starts the game all the same: ' + (Tell-Window $after))
                Check-GameStart 'Host a game, with an add-on file that isn''t ours' '' ''
                Check (-not (Test-Path -LiteralPath $hsJarHome)) 'and that file was not copied next to the app'
                if ($after.Seen) { Check-ReaderNote $after.Handle 'without the reader' $false }
            }
            Reset-HostCase
            Copy-Item -LiteralPath (Join-Path $root 'gui\RVFriendsHostAgent.jar') -Destination $hsJarNew -Force

            # ---- Steam is closed and its program isn't where the registry says: say so, start nothing
            Stop-StandIn 'steam' $hsSteam
            Set-ItemProperty -Path $steamKey -Name 'SteamPath' -Value (Join-Path $hsDir 'No Steam Here')
            $win = Start-HostApp $offline
            if (-not $win.Seen) { Bad ('with Steam closed and not to be found: ' + (Tell-Window $win)) }
            else {
                Check (Press-Button $win.Handle 'Host a game') 'with Steam closed and its program not to be found, Host a game is pressed'
                $trouble = Wait-AppWindow $hsMark 'RV Friends - Open Steam first*' 30
                Check ($trouble.Seen) ('the app asks to open Steam first: ' + (Tell-Window $trouble))
                Start-Sleep -Seconds 2
                Check (-not (Test-Path -LiteralPath $gameNote) -and @(Get-StandIns).Count -eq 0) 'and it did not start the game without Steam'
                if ($trouble.Seen) {
                    Show-Uia 'the "Open Steam first" screen' (Test-Uia $trouble.Handle); Save-Screen 'host-5-open-steam-first'
                    Check ((Press-Button $trouble.Handle 'Back') -and (Wait-AppWindow $hsMark $offline 20).Seen) 'Back returns to the screen with Play and Host a game'
                    # The same with Play. Then Steam's program can be found after all, and Try again goes on
                    # with what was pressed: the app opens Steam, waits for the login and starts the game, and
                    # the screen after that is the one that follows Play.
                    Check (Press-Button $win.Handle 'Play') 'there Play is pressed, with Steam still closed and its program not to be found'
                    $trouble = Wait-AppWindow $hsMark 'RV Friends - Open Steam first*' 30
                    Start-Sleep -Seconds 2
                    Check ($trouble.Seen -and -not (Test-Path -LiteralPath $gameNote) -and @(Get-StandIns).Count -eq 0 -and (Take-LinkNote 1) -eq '') ('Play asks to open Steam first too: no game without Steam, and nothing handed to Steam''s link: ' + (Tell-Window $trouble))
                    if ($trouble.Seen) {
                        Remove-Item -LiteralPath $steamNote, $steamLogin, (Join-Path $hsSteam 'never-login.txt') -Force -ErrorAction SilentlyContinue
                        Put-File (Join-Path $hsSteam 'login-now.txt') 'yes'
                        Set-ItemProperty -Path $steamKey -Name 'SteamPath' -Value $hsSteam
                        Check (Press-Button $trouble.Handle 'Try again') 'Steam''s program is where the registry says again, and Try again is pressed'
                        $after = Wait-AppWindow $hsMark $playing 90
                        Check ($after.Seen) ('the app opens Steam, waits for the login and starts the game, and the screen is the one that follows Play: ' + (Tell-Window $after))
                        Check-GameStart 'Play, then Try again once Steam''s program is found' $WANT_READER ''
                        if ((Test-Path -LiteralPath $gameNote) -and (Test-Path -LiteralPath $steamLogin)) {
                            Check ((Get-Item -LiteralPath $gameNote).LastWriteTimeUtc -gt (Get-Item -LiteralPath $steamLogin).LastWriteTimeUtc -and @(Get-StandIns | Where-Object { $_.ProcessName -eq 'steam' }).Count -eq 1) 'the app started Steam itself, once, and the game only after Steam showed the login'
                        } else { Bad 'after Try again the stand-in Steam never showed a login, or the game was never started' }
                        Check ((Take-LinkNote 3) -eq '') 'and all the way nothing was handed to Steam''s link'
                        $hsLog = "" + (Read-All (Join-Path $hsBase 'app-log.txt'))
                        $sinceClosed = $(if ($hsLog -match '(?s)^.*host: Play was pressed, Steam is closed(.*)$') { $Matches[1] } else { '' })
                        Check ($sinceClosed -like '*host: Steam was closed, so it was started first*host: Steam shows someone logged in now*host: the game got the reader*' -and $sinceClosed -notlike '*Host a game was pressed*') 'the app''s log tells it that way, and names Play throughout'
                    }
                }
            }
            Reset-HostCase
            Stop-StandIn 'steam' $hsSteam
            Set-ItemProperty -Path $steamKey -Name 'SteamPath' -Value $hsSteam

            # ---- ZombieBuddy's files are not in the game folder: explain, start nothing (not even Steam)
            Remove-Item -LiteralPath (Join-Path $hsGame 'zbNative.dll') -Force
            $win = Start-HostApp $offline
            if (-not $win.Seen) { Bad ('without the mod loader: ' + (Tell-Window $win)) }
            else {
                Check (Press-Button $win.Handle 'Host a game') 'with a ZombieBuddy file missing from the game folder, Host a game is pressed'
                $trouble = Wait-AppWindow $hsMark "RV Friends - The mod loader isn't in the game folder*" 30
                Check ($trouble.Seen) ('the app explains that the mod loader is missing: ' + (Tell-Window $trouble))
                Start-Sleep -Seconds 2
                Check (-not (Test-Path -LiteralPath $gameNote) -and @(Get-StandIns).Count -eq 0) 'and it started neither the game (its server could not have started) nor Steam'
                if ($trouble.Seen) {
                    Show-Uia 'the "mod loader isn''t in the game folder" screen' (Test-Uia $trouble.Handle); Save-Screen 'host-6-no-loader'
                    Check (@(Get-Said $trouble.Handle '*Then press Host a game again*').Count -ge 1) 'the screen says to press Host a game again after the repair'
                    Check ((Press-Button $trouble.Handle 'Back') -and (Wait-AppWindow $hsMark $offline 20).Seen) 'Back returns to the screen with Play and Host a game'
                    Check (Press-Button $win.Handle 'Play') 'there Play is pressed, with the ZombieBuddy file still missing'
                    $trouble = Wait-AppWindow $hsMark "RV Friends - The mod loader isn't in the game folder*" 30
                    Start-Sleep -Seconds 2
                    Check ($trouble.Seen -and -not (Test-Path -LiteralPath $gameNote) -and @(Get-StandIns).Count -eq 0 -and (Take-LinkNote 1) -eq '') ('Play explains the same, and starts neither the game nor Steam, nor hands anything to Steam''s link: ' + (Tell-Window $trouble))
                    if ($trouble.Seen) {
                        Check (@(Get-Said $trouble.Handle '*Then press Play again*').Count -ge 1 -and @(Get-Said $trouble.Handle '*Host a game again*').Count -eq 0) 'and this time the screen says to press Play again'
                        Check ((Press-Button $trouble.Handle 'Back') -and (Wait-AppWindow $hsMark $offline 20).Seen) 'Back returns to the screen with Play and Host a game from there too'
                    }
                }
            }
            Reset-HostCase
            Put-File (Join-Path $hsGame 'zbNative.dll') 'stand-in for zbNative.dll'

            # ---- from the button to a server that gets through. Until here the stand-in game only wrote down
            #      how it was started. Now the game is one that does with its start line what the real game
            #      does: a stand-in for ProjectZomboid64.exe (hostagent\stand-in\launcher) that gives what
            #      stands in front of "--" to the Java it starts inside its own process (the Java in its own
            #      jre64), deletes _JAVA_OPTIONS first, and then hosts with the stand-in game and server of
            #      11. That server stops after 15 downloads unless somebody reads its error messages.
            $hsClasses = Join-Path $hsDir 'stand-in classes'
            $hsStarter = Join-Path $hsDir 'StandInLauncher.exe'
            $hsStarterSays = Join-Path $hsGame 'launcher-says.txt'
            $buildTrouble = Build-HostStandIns $hsJdk $hsClasses $hsStarter (Join-Path $hsDir 'build notes')
            if ($buildTrouble) { Bad "the stand-in game with a Java side could not be built: $buildTrouble" }
            else {
                Invoke-Soon { Remove-Item -LiteralPath (Join-Path $hsGame 'ProjectZomboid64.exe') -Force }
                Copy-Item -LiteralPath $hsStarter -Destination (Join-Path $hsGame 'ProjectZomboid64.exe')
                Start-StandInSteam 'login-now'
                if (-not (Wait-File $steamLogin 30)) { Bad 'the stand-in Steam did not get as far as "someone is logged in"' }
                foreach ($hostRun in @(@{ Name = 'hosted'; Reader = $true; Wait = 30 }, @{ Name = 'hosted-plain'; Reader = $false; Wait = 10 })) {
                    $hsCache = Join-Path $hsDir $hostRun.Name
                    New-Item -ItemType Directory -Path $hsCache -Force | Out-Null
                    Remove-Item -LiteralPath $hsStarterSays -Force -ErrorAction SilentlyContinue
                    # In the first run a test goes with the game ("Ask me" is unticked, and it only writes a
                    # log, so there is no question). Its option must reach the Java that the starter starts
                    # inside its own process, and the %p in it must come out as the game's own process number.
                    Get-ChildItem -LiteralPath $hsTests -Filter '*.json' -File | Remove-Item -Force
                    if ($hostRun.Reader) { Put-Test 'starter-log' 'Starter log' @{ game_java_options = @('-Xlog:gc:file=gclogs/starter-%p.log'); folders = @('{game}\gclogs') } }
                    # JDK_JAVA_OPTIONS tells the real server to load ZombieBuddy. The stand-in server has no
                    # ZombieBuddy to load, so the stand-in starter writes down what the variable held and
                    # then forgets it.
                    Put-LauncherSettings (Join-Path $hsGame 'ProjectZomboid64.standin.txt') $hsClasses $hsCache @("vmArg=-Dstandin.args=40 1530 $($hostRun.Wait) 1", "says=$hsStarterSays", 'forget=JDK_JAVA_OPTIONS')
                    if (-not $hostRun.Reader) { Invoke-Soon { Rename-Item -LiteralPath (Join-Path $hsJre 'bin\instrument.dll') -NewName 'instrument.dll.off' } }
                    try {
                        $win = Start-HostApp $offline
                        if (-not $win.Seen) { Bad ("with a game that has a Java side ($($hostRun.Name)): " + (Tell-Window $win)) }
                        else {
                            $pressed = Press-Button $win.Handle 'Host a game'
                            $after = Wait-AppWindow $hsMark $hosting 40
                            $ranOut = Wait-ForFile (Join-Path $hsCache 'game-done.txt') ($hostRun.Wait + 90)
                            $gameSaid = "" + (Read-All (Join-Path $hsCache 'game-says.txt'))
                            $starterSaid = "" + (Read-All $hsStarterSays)
                            $starterFolder = $(if ($starterSaid -match '(?m)^LAUNCHER folder: (.+?)\r?$') { $Matches[1] } else { '' })
                            if ($hostRun.Reader) {
                                Check ($pressed -and $after.Seen -and $ranOut) ('Host a game with a game that does what the real one does with its start line: the app starts it, and it runs to its end' + $(if (-not $ranOut) { ' (it did not. It said: ' + (($starterSaid + $gameSaid) -replace "`r?`n", ' | ') + ')' } else { '' }))
                                Check ($starterSaid -match ('LAUNCHER vmArg \(args\) \d+: ' + [regex]::Escape($WANT_READER) + '\r?\n') -and $gameSaid -match ('GAME java-options=.*' + [regex]::Escape($WANT_READER))) '  the stand-in for ProjectZomboid64.exe took the reader from its start line and gave it to its Java as an option'
                                Check ((Same-Folder $starterFolder $hsGame) -and $starterSaid -match [regex]::Escape("LAUNCHER forgets JDK_JAVA_OPTIONS (it held: $WANT_OPTIONS)") -and $gameSaid -match 'GAME arguments=\r?\n') '  it was started in the game folder, with JDK_JAVA_OPTIONS for its server, and with nothing behind the "--"'
                                Check ($gameSaid -match 'RESULT 1 finished last=status@Done' -and $gameSaid -match 'GAME agent-threads=1') '  hosting in that game, the server gets through all 40 downloads'
                                # The stand-in game stays until the reader has written down all it read (a real game
                                # stays open anyway), so what is in the file now is all there will be.
                                $hsKept = "" + (Read-All (Join-Path $hsCache 'coop-server-stderr.txt'))
                                $hsKeptDownloads = Count-Text $hsKept '(2095) : Install library folder not found'
                                $hsKeptHeading = $hsKept -match 'reading its error output \(agent \d+\.\d+\.\d+, premain\)'
                                $hsKeptLength = $hsKept.Length
                                Check ($hsKeptDownloads -eq 40 -and $hsKeptHeading) ('  and its error messages are kept next to coop-console.txt, under a heading that says the reader came in when the game started (premain)' + $(if ($hsKeptDownloads -ne 40 -or -not $hsKeptHeading) { " (kept: $hsKeptDownloads of 40 downloads in $hsKeptLength characters; that heading is " + $(if ($hsKeptHeading) { 'there' } else { 'NOT there' }) + '; the game said: ' + (@($gameSaid -split "`r?`n" | Where-Object { $_ -match '^(RESULT|GAME (agent|add-on))' }) -join ' | ') + ')' } else { '' }))
                                # The test that went with this game.
                                $javaPid = $(if ($starterSaid -match 'LAUNCHER Java runs inside process (\d+)') { $Matches[1] } else { '' })
                                $ownLog = Join-Path $hsGame "gclogs\starter-$javaPid.log"
                                $ownLogSaid = ''
                                try {
                                    $ownLogFile = New-Object IO.FileStream($ownLog, [IO.FileMode]::Open, [IO.FileAccess]::Read, ([IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete))
                                    try { $ownLogSaid = (New-Object IO.StreamReader($ownLogFile)).ReadToEnd() } finally { $ownLogFile.Dispose() }
                                } catch {}
                                $lastPlan = @(Get-ChildItem -LiteralPath (Join-Path $hsBase 'tests-run') -Filter '*.json' -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime | Select-Object -Last 1)
                                $planPid = $(if ($lastPlan.Count -eq 1) { "$((Read-Json $lastPlan[0].FullName).game_pid)" } else { '' })
                                Check ($javaPid -and $starterSaid -match ('LAUNCHER vmArg \(args\) \d+: ' + [regex]::Escape('-Xlog:gc:file=gclogs/starter-%p.log') + '\r?\n') -and $ownLogSaid -match 'Using \w+') ("  a test's option for Java went the same way, behind the reader, and that Java wrote the log the test asked for, named after the game's own process (gclogs\starter-$javaPid.log" + $(if ($ownLogSaid) { ': ' + (($ownLogSaid -split "`r?`n")[0]) } else { ' is not there or is empty' }) + ')')
                                Check ($javaPid -and $planPid -ceq $javaPid) "  and the helper for the tests was told that same process to watch (it was told: $planPid)"
                            } else {
                                Check ($pressed -and $after.Seen -and $ranOut -and $starterSaid -match 'LAUNCHER Java runs inside process' -and $starterSaid -notmatch 'vmArg \(args\)') 'the same game, with a Java that can''t load add-ons: the app starts it with nothing on its start line'
                                Check ($gameSaid -match 'RESULT 1 stuck last=status@Downloaded 15 of 40' -and $gameSaid -match 'GAME agent-threads=0') ('  and hosting in it stops after 15 downloads, which is what the reader is there to prevent' + $(if ($gameSaid -notmatch 'RESULT 1 stuck') { ' (it said: ' + (($starterSaid + $gameSaid) -replace "`r?`n", ' | ') + ')' } else { '' }))
                            }
                        }
                    } finally {
                        if (-not $hostRun.Reader) {
                            Stop-StandIn 'ProjectZomboid64' $hsGame
                            Invoke-Soon { Rename-Item -LiteralPath (Join-Path $hsJre 'bin\instrument.dll.off') -NewName 'instrument.dll' }
                        }
                    }
                    Reset-HostCase
                }
            }
        } catch {
            Bad "the Play and Host a game test stopped: $($_.Exception.Message) (line $($_.InvocationInfo.ScriptLineNumber))"
        } finally {
            Stop-MarkedApps $hsMark
            Get-StandIns | Stop-Process -Force -ErrorAction SilentlyContinue
            Get-Process -Name 'exit-holder' -ErrorAction SilentlyContinue | Where-Object { "$($_.Path)" -like "*$hsMark*" } | Stop-Process -Force -ErrorAction SilentlyContinue
            Get-Process -Name 'java' -ErrorAction SilentlyContinue | Where-Object { "$($_.Path)" -like "*$hsMark*" } | Stop-Process -Force -ErrorAction SilentlyContinue
            # And whatever a step of a test may have left running (its programs lie in this test's own folder).
            Get-CimInstance Win32_Process -Filter "Name = 'powershell.exe' OR Name = 'cmd.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -like "*$hsMark*" -and $_.ProcessId -ne $PID } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
            Start-Sleep -Milliseconds 500
            # Only what this test put in the registry (the key wasn't there before; see the check at the top).
            Remove-Item -Path $(if ($hadValve) { $steamKey } else { $valveKey }) -Recurse -Force -ErrorAction SilentlyContinue
            # And the entry for steam:// links, which wasn't there before either (see the check at the top).
            if ($madeLinkKey) { Remove-Item -Path $linkKey -Recurse -Force -ErrorAction SilentlyContinue }
            foreach ($n in $hsKeep.Keys) { [Environment]::SetEnvironmentVariable($n, $hsKeep[$n]) }
            Remove-Item -LiteralPath $hsDir -Recurse -Force -ErrorAction SilentlyContinue
        }
        if ($StartShots -and $EchoScreens -and (Test-Path -LiteralPath $StartShots)) { Write-Pictures $StartShots }
    }
}

# ---------------------------------------------------------------- 8. what a screen reader and the keyboard get
if ($Access) {
    $accDir = Join-Path ([IO.Path]::GetTempPath()) ('rvf access ' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
    $accMark = Split-Path $accDir -Leaf
    New-Item -ItemType Directory -Path (Join-Path $accDir 'copy') -Force | Out-Null
    Copy-Item -LiteralPath $appFile, (Join-Path $root 'gui\rvfriends.ico') -Destination (Join-Path $accDir 'copy')
    $accKeep = [Environment]::GetEnvironmentVariable('RVF_BASE')
    $demoLine = [regex]::Match(("" + (Read-All $appFile)), '(?m)^\$DEMOS\s*=\s*(.+)$').Groups[1].Value
    $demoNames = @([regex]::Matches($demoLine, "'([a-z]+)'") | ForEach-Object { $_.Groups[1].Value })
    if ($demoNames.Count -lt 10) { Bad "couldn't read the list of preview screens from the app file (found $($demoNames.Count))" }
    try {
        $env:RVF_BASE = (Join-Path $accDir 'base')
        foreach ($demo in $demoNames) {
            $accArgs = '-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + (Join-Path $accDir 'copy\RVFriendsApp.ps1') + '" -Demo ' + $demo
            Start-Process -FilePath $ps -ArgumentList $accArgs -WindowStyle Hidden -WorkingDirectory $accDir
            $shown = Wait-AppWindow $accMark 'RV Friends*' 60
            if ($shown.Seen) { Show-Uia "screen '$demo'" (Test-Uia $shown.Handle) } else { Bad "screen '$demo': $(Tell-Window $shown)" }
            Stop-MarkedApps $accMark
        }
    } finally {
        Stop-MarkedApps $accMark
        [Environment]::SetEnvironmentVariable('RVF_BASE', $accKeep)
        Remove-Item -LiteralPath $accDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}

# ---------------------------------------------------------------- 9. the app and the setup helper, start to finish
if ($Helper) {
    $steamHere = [bool](@('HKCU:\Software\Valve\Steam', 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam', 'HKLM:\SOFTWARE\Valve\Steam') | Where-Object { Test-Path $_ })
    if ($steamHere -and $env:GITHUB_ACTIONS -ne 'true') {
        Bad '-Helper runs the real setup helper, so it is only for a PC without Steam (GitHub''s test PC). It was skipped on this PC.'
    } else {
        $ADDON = 'RVFriendsTBFreezeFix'
        $addonHash = $OUR_JARS["installer\$ADDON\42\media\java\$ADDON.jar"]
        # Folder names like the real ones: a user folder with a space, and Steam under "Program Files (x86)".
        $tmp = Join-Path ([IO.Path]::GetTempPath()) ('rvf test ' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
        $fakeHome = Join-Path $tmp 'John Smith'                             # stands in for the player's user folder
        $fakeLib  = Join-Path $tmp 'Program Files (x86)\Steam [masks]'      # a pretend Steam library
        $fakeGame = Join-Path $fakeLib 'steamapps\common\ProjectZomboid'
        $fakeWs   = Join-Path $fakeLib 'steamapps\workshop\content\108600'
        $bareGame = Join-Path $tmp 'game'                                   # a game folder with no library around it
        New-Item -ItemType Directory -Path $tmp, $fakeHome, $fakeGame, $fakeWs, $bareGame -Force | Out-Null
        function Put-Zip($path, $entryName, $text, $more = @{}) {
            $dir = Split-Path $path -Parent
            if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
            $zfs = [IO.File]::Create($path)
            try {
                $za = New-Object IO.Compression.ZipArchive($zfs, [IO.Compression.ZipArchiveMode]::Create)
                try {
                    foreach ($name in @($entryName) + @($more.Keys)) {
                        $zw = New-Object IO.StreamWriter(($za.CreateEntry($name)).Open()); $zw.Write($(if ($name -eq $entryName) { $text } else { $more[$name] })); $zw.Dispose()
                    }
                } finally { $za.Dispose() }
            } finally { $zfs.Dispose() }
        }
        function Read-Zip($path, $entryName) {
            try {
                $za = [IO.Compression.ZipFile]::OpenRead($path)
                try { $zr = New-Object IO.StreamReader(($za.GetEntry($entryName)).Open()); try { return $zr.ReadToEnd() } finally { $zr.Dispose() } } finally { $za.Dispose() }
            } catch { return '' }
        }
        # One run of the app, without anyone clicking: it carries out the plan and writes down the screen
        # each run ended on as  run<n>|<screen title>|<need>|<failure>|<notes shown>.
        function Invoke-App($name, $plan, $gameDir) {
            $out = Join-Path $tmp "result-$name.txt"
            $env:RVF_TEST_PLAN = $plan; $env:RVF_TEST_GAME = $gameDir
            $a = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + $appFile + '"'), '-AutoTest', ('"' + $out + '"'))
            $shotDir = Join-Path $tmp "shots-$name"
            if ($HelperShots) { $a += @('-Shot', ('"' + $shotDir + '"')) }
            $p = Start-Process -FilePath $ps -ArgumentList $a -PassThru -WindowStyle Hidden
            if (-not $p.WaitForExit(240000)) { try { $p.Kill() } catch {}; Bad "${name}: the app did not finish its test run in 4 minutes" }
            $lines = @(); if (Test-Path -LiteralPath $out) { $lines = @(Get-Content -LiteralPath $out) }
            $lines | ForEach-Object { Write-Host "        [$name] $_" }
            $details = "" + (Read-All ($out + '.details.txt'))
            ($details -split "\r?\n") | ForEach-Object { Write-Host "        | $_" }
            if ($HelperShots -and (Test-Path -LiteralPath $shotDir)) {
                if (-not (Test-Path -LiteralPath $HelperShots)) { New-Item -ItemType Directory -Path $HelperShots -Force | Out-Null }
                foreach ($png in (Get-ChildItem -LiteralPath $shotDir -Filter *.png)) { Copy-Item -LiteralPath $png.FullName -Destination (Join-Path $HelperShots ("$name-" + $png.Name.Replace('autotest-', ''))) -Force }
            }
            return @{ Lines = $lines; Details = $details }
        }
        function Game-Json($vmArgs) {
            return "{`r`n  `"mainClass`" : `"zombie/gameStates/MainScreenState`",`r`n  `"classpath`" : [ `".`", `"projectzomboid.jar`" ],`r`n  `"vmArgs`" : [ " + (($vmArgs | ForEach-Object { '"' + $_ + '"' }) -join ', ') + " ],`r`n  `"windows`" : {`r`n    `"6.1`" : {`r`n      `"vmArgs`" : [ `"-XX:+UseG1GC`" ]`r`n    },`r`n    `"10.0.17134`" : {`r`n      `"vmArgs`" : [ `"-XX:+UseShenandoahGC`", `"-XX:ShenandoahGCMode=generational`" ]`r`n    }`r`n  }`r`n}"
        }
        function Expect-Line($res, $n, $pattern, $what) {
            $line = $(if ($res.Lines.Count -ge $n) { $res.Lines[$n - 1] } else { '' })
            if ($line -like $pattern) { Good $what } else { Bad "$what (got: $line)" }
        }

        $keep = @{}
        foreach ($n in 'USERPROFILE', 'RVF_BASE', 'RVF_BRANCH', 'RVF_TEST_GAME', 'RVF_TEST_PLAN') { $keep[$n] = [Environment]::GetEnvironmentVariable($n) }
        try {
            # The setup helper keeps the player's Zomboid folder and ZombieBuddy's approvals under the user
            # folder; for the test that is a folder of our own, so nothing real is touched.
            $env:USERPROFILE = $fakeHome; $env:RVF_BASE = $tmp
            # On GitHub's test PC the app first downloads the commit under test the way a player's app would;
            # elsewhere it uses a copy of this folder.
            $branch = "$env:GITHUB_SHA"
            if ($branch) { $env:RVF_BRANCH = $branch; Write-Host "        downloading commit $branch like a player would" }
            else { Copy-Item -LiteralPath $root -Destination (Join-Path $tmp 'app') -Recurse }

            # What the player had before: an older main-menu mod list and one ZombieBuddy approval.
            $modsFile = Join-Path $fakeHome 'Zomboid\mods\default.txt'
            $modsBefore = "VERSION = 1,`r`n`r`nmods`r`n{`r`n    mod = SomeOldMod,`r`n}`r`n`r`nmaps`r`n{`r`n    map = Muldraugh, KY,`r`n}`r`n"
            Put-File $modsFile $modsBefore
            $apprFile = Join-Path $fakeHome '.zombie_buddy\mod_approvals.json'
            $apprBefore = '{"formatVersion":2,"mods":[{"id":"SomeEarlierMod","workshop_id":1234567890,"jar_hash":"00aa00aa00aa00aa00aa00aa00aa00aa00aa00aa00aa00aa00aa00aa00aa00aa","decision":true,"time":"2026-11-17T20:00:00Z"}]}'
            Put-File $apprFile $apprBefore

            # ---- first start: nothing on the PC, then a game folder but no Steam
            [IO.File]::WriteAllText((Join-Path $bareGame 'ProjectZomboid64.exe'), 'not a real game')
            $res = Invoke-App 'first' $(if ($branch) { 'download,setup' } else { 'bare,setup' }) $bareGame
            $all = $res.Details
            if ($branch) {
                $notSame = @('version.txt', 'installer\RVFriendsAllInOne.ps1', 'gui\RVFriendsApp.ps1' | Where-Object { -not (Test-Path -LiteralPath (Join-Path $tmp "app\$_")) -or (Hash256 (Join-Path $tmp "app\$_")) -ne (Hash256 (Join-Path $root $_)) })
                Check ($notSame.Count -eq 0) "the app downloaded and unpacked this very commit from GitHub: version.txt, the setup helper and the app file are byte for byte the ones under test$(if ($notSame) { ' (not the same: ' + ($notSame -join ', ') + ')' })"
            }
            Expect-Line $res 1 "run1|We couldn't find Project Zomboid|game-folder|*" 'no game on the PC: the app asks for the game folder'
            Expect-Line $res 2 "run2|Steam isn't ready yet|steam||Steam wasn't found on this PC*" 'no Steam on the PC: the app says Steam isn''t ready, and why'
            Check ($res.Details -like "*This game folder isn't inside a Steam library*") 'a game folder with no Steam library around it: the setup says so in the details and carries on'
            Check ($res.Details -like "*Installed Trevor's $ADDON mod*") 'the add-on is installed on the first run'

            # ---- pretend Steam downloads: ZombieBuddy, True Ballistics (not ours) with a stale backup, Interface (not the version our patch is for)
            [IO.File]::WriteAllText((Join-Path $fakeGame 'ProjectZomboid64.exe'), 'not a real game')
            $zbJar = Join-Path $fakeWs '3619862853\mods\ZombieBuddy\libs\ZombieBuddy.jar'
            Put-Zip $zbJar 'zb/Standin.class' 'stand-in for ZombieBuddy.jar'
            Put-File (Join-Path $fakeWs '3619862853\mods\ZombieBuddy\libs\zbNative.dll') 'stand-in for zbNative.dll'
            foreach ($v in '41', '42') { Put-File (Join-Path $fakeWs "3619862853\mods\ZombieBuddy\$v\mod.info") "name=ZombieBuddy stand-in`r`nid=ZombieBuddy`r`njavaJarFile=../libs/ZombieBuddy.jar`r`n" }
            $zbHash = Hash256 $zbJar
            $tbJar = Join-Path $fakeWs '3838190887\mods\ViewpointTrueBallistics\42\media\java\ViewpointTrueBallistics.jar'
            Put-Zip $tbJar 'vtb/aiming/CrosshairOverride.class' 'stand-in for the author''s own class'
            Put-File (Join-Path $fakeWs '3838190887\mods\ViewpointTrueBallistics\42\mod.info') "name=True Ballistics stand-in`r`nid=ViewpointTrueBallistics`r`njavaJarFile=media/java/ViewpointTrueBallistics.jar`r`n"
            Put-File ($tbJar + '.pre-rvfriends-backup') 'a backup left behind by an older setup'
            $tbHash = Hash256 $tbJar
            $uiJar = Join-Path $fakeWs '3812616893\mods\ViewpointUI\42\media\java\client\ViewpointUI.jar'
            Put-Zip $uiJar 'vpui/Standin.class' 'stand-in for a newer Interface'
            Put-File (Join-Path $fakeWs '3812616893\mods\ViewpointUI\42\mod.info') "name=Interface stand-in`r`nid=ViewpointUI`r`njavaJarFile=media/java/client/ViewpointUI.jar`r`n"
            $uiHash = Hash256 $uiJar
            $apprBefore = $apprBefore.Replace('"mods":[', '"notKnownToTheSetup":"kept","mods":[{"id":"ViewpointUI","workshop_id":3812616893,"jar_hash":"' + $uiHash + '","time":"2026-11-18T09:00:00Z"},')
            Put-File $apprFile $apprBefore
            $picOlder = 'iVBORw0KGgoAAAANSUhEUgAAAAQAAAAEAgMAAADUn3btAAAACVBMVEX/AAD///8AAAA6iY86AAAAEElEQVR42mMQZQhliGKIAgADrAEfl6RhuwAAAABJRU5ErkJggg=='
            $picNewer = 'iVBORw0KGgoAAAANSUhEUgAAAAQAAAAEBAMAAABb34NNAAAADFBMVEUAAP////8AAAAAgAASHzhUAAAAFElEQVR42mNgFGYQFGQQVGIwVAIAAzUAvauKYUwAAAAASUVORK5CYII='
            $picPlain = 'iVBORw0KGgoAAAANSUhEUgAAAAQAAAAEAQMAAACTPww9AAAABlBMVEUAgAD///8UPy9PAAAADklEQVR42mMoYPgAhA8AC3gDMSDk/k4AAAAASUVORK5CYII='
            $jackets = Join-Path $fakeWs '2684285534\mods\Spongie Clothing\common\media\textures\clothes\Jacket'
            New-Item -ItemType Directory -Path (Join-Path $jackets 'Masks') -Force | Out-Null
            $maskPng = Join-Path $jackets 'Masks\Chest.png'; $heldPng = Join-Path $jackets 'Masks\Belt.png'; $plainPng = Join-Path $jackets 'Chest.png'
            [IO.File]::WriteAllBytes($maskPng, [Convert]::FromBase64String($picNewer))
            [IO.File]::WriteAllBytes($maskPng + '.pre-vp017-backup', [Convert]::FromBase64String($picOlder))
            [IO.File]::WriteAllBytes($heldPng, [Convert]::FromBase64String($picOlder))
            [IO.File]::WriteAllBytes($plainPng, [Convert]::FromBase64String($picPlain))
            function Read-Pic($path) { if (Test-Path -LiteralPath $path) { return [Convert]::ToBase64String([IO.File]::ReadAllBytes($path)) }; return '' }
            $deepPng = Join-Path $jackets 'Masks\Vest\Front.png'
            New-Item -ItemType Directory -Path (Split-Path $deepPng -Parent) -Force | Out-Null
            [IO.File]::WriteAllBytes($deepPng, [Convert]::FromBase64String($picOlder))
            $nreLua = Join-Path $fakeWs '3790452346\mods\NicksRideableElevators\common\media\lua\client\NicksRideableElevators'
            Put-File (Join-Path $nreLua 'NRE_Scan.lua') "local Scan = {}`r`nScan.suspended = false`r`nreturn Scan`r`n"
            $nreOurs = Join-Path $nreLua 'NRE_zz_RVFriends_NoPanelScan.lua'

            # ---- a game file is missing: a real problem, shown with what to do
            $res = Invoke-App 'nogamefile' 'setup' $fakeGame; $all += $res.Details
            Expect-Line $res 1 'run1|Something went wrong|*|A game file is missing (ProjectZomboid64.json). In Steam,*' 'a missing game file: the app shows the problem and how to fix it'

            # ---- a file of the setup itself is missing: Try again downloads a fresh copy
            $listFile = Join-Path $tmp 'app\installer\playset-mods.txt'
            Move-Item -LiteralPath $listFile -Destination ($listFile + '.away')
            $res = Invoke-App 'nosetupfile' 'setup' $fakeGame; $all += $res.Details
            Move-Item -LiteralPath ($listFile + '.away') -Destination $listFile
            Expect-Line $res 1 'run1|Something went wrong|redownload|A part of the setup is missing (playset-mods.txt). Press Try again*' 'a missing setup file: the app offers a fresh download'
            $itemsFile = Join-Path $tmp 'app\installer\playset-items.txt'
            $itemsText = Read-All $itemsFile
            [IO.File]::WriteAllText($itemsFile, '')
            $res = Invoke-App 'emptysetupfile' 'setup' $fakeGame; $all += $res.Details
            [IO.File]::WriteAllText($itemsFile, $itemsText)
            Expect-Line $res 1 'run1|Something went wrong|redownload|A part of the setup is missing (playset-items.txt). Press Try again*' 'a setup file that arrived empty: the app offers a fresh download'

            # ---- the whole setup, twice
            $jsonFile = Join-Path $fakeGame 'ProjectZomboid64.json'
            $jsonBefore = Game-Json '-Djava.awt.headless=true', '-Xmx3072m', '-Dzomboid.steam=1', '-Djava.library.path=win64/;.'
            Put-File $jsonFile $jsonBefore
            $batFile = Join-Path $fakeGame 'ProjectZomboid64.bat'
            $batBefore = "@setlocal enableextensions`r`n@cd /d `"%~dp0`"`r`n`r`nSET PZ_CLASSPATH=./;projectzomboid.jar`r`n`".\jre64\bin\java.exe`" -Xmx3072m -cp %PZ_CLASSPATH% zombie.gameStates.MainScreenState %1 %2`r`n`r`nPAUSE`r`n"
            Put-File $batFile $batBefore
            $ramGB = 0; try { $ramGB = [math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB) } catch {}
            $memMB = $(if ($ramGB -ge 30) { 8192 } elseif ($ramGB -ge 15) { 6144 } else { 3072 })
            $zmods = Join-Path $fakeHome 'Zomboid\mods'
            $retired = Join-Path $zmods 'RVFriendsReloadTrace'
            $retiredInfo = "name=A mod of ours that came off the server's list`r`nid=RVFriendsReloadTrace`r`n"
            Put-File (Join-Path $retired '42\mod.info') $retiredInfo
            Put-File ($retired + '.rvfriends-created') 'put there by an earlier setup'
            $held = [IO.File]::Open($heldPng, 'Open', 'Read', 'None')
            try { $res = Invoke-App 'setup' 'setup,setup' $fakeGame; $all += $res.Details } finally { $held.Dispose() }
            Expect-Line $res 1 "run1|Steam isn't ready yet|steam||*" 'the whole setup runs (it ends on "Steam isn''t ready yet", as it must without Steam)'
            Expect-Line $res 2 "run2|Steam isn't ready yet|steam||*" 'a second setup runs the same way'

            $addonJar = Join-Path $zmods "$ADDON\42\media\java\$ADDON.jar"
            Check ((Test-Path -LiteralPath $addonJar) -and (Hash256 $addonJar) -eq $addonHash) 'the add-on is in Zomboid\mods, byte for byte'
            function Files-Of($dir) {
                if (-not (Test-Path -LiteralPath $dir)) { return 'not there' }
                return (@(Get-ChildItem -LiteralPath $dir -Recurse -File | ForEach-Object { $_.FullName.Substring($dir.Length) + ' ' + (Hash256 $_.FullName) } | Sort-Object) -join '; ')
            }
            $bundled = Join-Path $tmp 'app\installer'
            $ourMods = @(Get-ChildItem -LiteralPath $bundled -Directory | Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName '42\mod.info') } | ForEach-Object { $_.Name })
            $inRepo = @(Get-ChildItem -LiteralPath (Join-Path $root 'installer') -Directory | Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName '42\mod.info') })
            $notWhole = @($ourMods | Where-Object { (Files-Of (Join-Path $zmods $_)) -ne (Files-Of (Join-Path $bundled $_)) -or -not (Test-Path -LiteralPath (Join-Path $zmods "$_\common")) -or -not (Test-Path -LiteralPath (Join-Path $zmods ($_ + '.rvfriends-created'))) })
            Check ($ourMods.Count -ge 2 -and $ourMods.Count -eq $inRepo.Count -and $notWhole.Count -eq 0) "each of our $($ourMods.Count) mods ($($ourMods -join ', ')) is in Zomboid\mods, file for file and byte for byte, with its (empty) common folder and the marker that undo goes by$(if ($notWhole) { ' (not so: ' + ($notWhole -join ', ') + ')' })"
            Check (-not (Test-Path -LiteralPath $retired) -and -not (Test-Path -LiteralPath ($retired + '.rvfriends-created')) -and $res.Details -like '*Removed the RVFriendsReloadTrace mod*') 'a mod of ours that came off the server''s list, in a folder an earlier setup had made, was removed'

            $serverList = @(("" + (Read-All $listFile)).Trim() -split ';' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
            $modsNow = "" + (Read-All $modsFile)
            $ticked = @([regex]::Matches($modsNow, '(?m)^\s*mod\s*=\s*([^,\r\n]+),') | ForEach-Object { $_.Groups[1].Value.Trim() })
            Check ($serverList.Count -gt 400 -and ($ticked -join ';') -eq ($serverList -join ';')) "the main-menu mod list is the server's list ($($ticked.Count) of $($serverList.Count) mods, same order)"
            Check ([Array]::IndexOf($ticked, $ADDON) -gt [Array]::IndexOf($ticked, 'ViewpointTrueBallistics') -and [Array]::IndexOf($ticked, 'ViewpointTrueBallistics') -ge 0) 'the add-on is ticked, after True Ballistics'
            Check ($modsNow -like '*map = Muldraugh, KY,*') 'the maps part of the earlier list was kept'
            Check ((Read-All ($modsFile + '.pre-rvfriends-backup')) -eq $modsBefore) 'the earlier main-menu list is backed up'

            $apprText = "" + (Read-All $apprFile)
            $appr = $null; try { $appr = $apprText | ConvertFrom-Json } catch {}
            $am = @(); if ($appr) { $am = @($appr.mods) }
            $mine = @($am | Where-Object { $_.id -eq $ADDON })
            Check ($mine.Count -eq 1 -and $mine[0].jar_hash -eq $addonHash -and $mine[0].decision -eq $true) 'ZombieBuddy has the add-on approved, by its exact fingerprint'
            Check ($mine.Count -eq 1 -and @($mine[0].PSObject.Properties | Where-Object { $_.Name -eq 'workshop_id' }).Count -eq 0 -and $apprText -notmatch '"workshop_id"\s*:\s*null') 'the add-on''s approval carries no Workshop number (it isn''t on the Workshop)'
            $theirs = @($am | Where-Object { $_.jar_hash -eq $tbHash })
            Check ($theirs.Count -eq 1 -and "$($theirs[0].workshop_id)" -eq '3838190887' -and $theirs[0].decision -eq $true) 'True Ballistics'' own file is approved too, with its Workshop number'
            $noAnswer = @($am | Where-Object { $_.jar_hash -eq $uiHash })
            Check ($noAnswer.Count -eq 1 -and @($noAnswer[0].PSObject.Properties | Where-Object { $_.Name -eq 'decision' }).Count -eq 0) 'an entry the player''s file already had for Interface''s file, without a decision, is left as it is'
            Check ($appr -and $appr.notKnownToTheSetup -eq 'kept') 'a part of the approvals file that the setup doesn''t know is kept'
            Check (@($am | Where-Object { $_.id -eq 'SomeEarlierMod' -and $_.decision -eq $true -and "$($_.workshop_id)" -eq '1234567890' }).Count -eq 1) 'an approval the player already had is kept'
            $held = @($am | Where-Object { $_.id -eq 'RVFriendsHeldItemsFix' })
            $heldHash = $OUR_JARS['installer\RVFriendsHeldItemsFix\42\media\java\client\RVFriendsHeldItemsFix.jar']
            Check ($held.Count -eq 1 -and $held[0].jar_hash -eq $heldHash -and $held[0].decision -eq $true -and @($held[0].PSObject.Properties | Where-Object { $_.Name -eq 'workshop_id' }).Count -eq 0) 'ZombieBuddy has the Held Items Fix approved, by its exact fingerprint, with no Workshop number'
            $recoilJar = Join-Path $zmods 'RVFriendsRecoil\42\media\java\client\RVFriendsRecoil.jar'
            $recoilHash = $OUR_JARS['installer\RVFriendsRecoil\42\media\java\client\RVFriendsRecoil.jar']
            Check ((Test-Path -LiteralPath $recoilJar) -and (Hash256 $recoilJar) -eq $recoilHash -and [Array]::IndexOf($ticked, 'RVFriendsRecoil') -gt [Array]::IndexOf($ticked, 'ProjectViewpointADS') -and [Array]::IndexOf($ticked, 'ProjectViewpointADS') -ge 0) 'Steady Recoil is in Zomboid\mods, byte for byte, and ticked after Recoil & ADS'
            $recoil = @($am | Where-Object { $_.id -eq 'RVFriendsRecoil' })
            Check ($recoil.Count -eq 1 -and $recoil[0].jar_hash -eq $recoilHash -and $recoil[0].decision -eq $true -and @($recoil[0].PSObject.Properties | Where-Object { $_.Name -eq 'workshop_id' }).Count -eq 0) 'ZombieBuddy has Steady Recoil approved, by its exact fingerprint, with no Workshop number'
            Check (@($am | Where-Object { $_.jar_hash -eq $zbHash -and $_.id -eq 'ZombieBuddy' }).Count -eq 1) 'ZombieBuddy''s own file, which its two mod.info files both name as ../libs/ZombieBuddy.jar, is approved once'
            Check ($am.Count -eq 7) "the second run added nothing twice ($($am.Count) approvals, 7 expected)"
            Check ((Read-All ($apprFile + '.pre-rvfriends-backup')) -eq $apprBefore) 'the earlier approvals are backed up'

            Check ((Hash256 $tbJar) -eq $tbHash) 'a True Ballistics file that isn''t our old fix was left exactly as it was'
            Check (-not (Test-Path -LiteralPath ($tbJar + '.pre-rvfriends-backup'))) 'the stale True Ballistics backup was cleared away'
            Check ((Hash256 $uiJar) -eq $uiHash) 'an Interface file our patch wasn''t made for was left exactly as it was'
            Expect-Line $res 2 "run2|Steam isn't ready yet|steam||*Viewpoint - Interface: the author has updated this mod since our fix was made, so the fix was skipped. Tell Trevor.*" 'the screen tells the player that the Interface fix was skipped'

            Check ((Test-Path -LiteralPath (Join-Path $fakeGame 'ZombieBuddy.jar')) -and (Hash256 (Join-Path $fakeGame 'ZombieBuddy.jar')) -eq (Hash256 $zbJar) -and (Test-Path -LiteralPath (Join-Path $fakeGame 'zbNative.dll'))) 'ZombieBuddy''s two files are in the game folder'
            Check ((Read-All $jsonFile) -eq (Game-Json '-agentlib:zbNative', '-Djava.awt.headless=true', "-Xmx${memMB}m", '-Dzomboid.steam=1', '-Djava.library.path=win64/;.')) "the Play button starts ZombieBuddy: ProjectZomboid64.json has it once, at the front, the game's memory is $memMB MB (this PC has about $ramGB GB), and the rest of the file is as it was"
            Check ((Read-All ($jsonFile + '.pre-rvfriends-backup')) -eq $jsonBefore) 'the game''s launch file is backed up'
            Check ((Read-All $batFile) -eq $batBefore.Replace("`"%~dp0`"`r`n", "`"%~dp0`"`r`nSET _JAVA_OPTIONS=-agentlib:zbNative`r`n")) 'Alternate Launch starts ZombieBuddy: ProjectZomboid64.bat has one new line for it, and the rest of the file is as it was'
            $propsFile = Join-Path $fakeHome 'Zomboid\viewpoint-live.properties'; $optsFile = Join-Path $fakeHome 'Zomboid\Lua\ModOptions.ini'
            Check (("" + (Read-All $propsFile)) -like '*inventory.screen=false*' -and ("" + (Read-All $optsFile)) -like '*combobox|VPInterface|interactStyle|3*') 'the Viewpoint and Interface settings are set'

            Add-Type -AssemblyName System.Drawing
            $topLeft = 0; try { $shown = New-Object System.Drawing.Bitmap($maskPng); $topLeft = $shown.GetPixel(0, 0).ToArgb(); $shown.Dispose() } catch {}
            Check ([IO.File]::ReadAllBytes($maskPng)[24] -eq 8 -and $topLeft -eq 0xFF0000FF) "a clothing mask picture with 4 bits per colour was saved again with 8, and it is the picture that was there, not the older one in a backup from an earlier setup (bits: $([IO.File]::ReadAllBytes($maskPng)[24]), top left: $('{0:X8}' -f $topLeft))"
            Check ((Read-Pic ($maskPng + '.pre-vp017-backup')) -eq $picNewer) 'the backup beside it now holds the picture as it was before this setup'
            Check ((Read-Pic $plainPng) -eq $picPlain -and -not (Test-Path -LiteralPath ($plainPng + '.pre-vp017-backup'))) 'a picture outside the mask folders was left alone, though the library folder has "masks" in its name'
            Expect-Line $res 1 "run1|Steam isn't ready yet|steam||*1 image(s) couldn't be re-saved*" 'a mask picture that another program holds open: the setup says so and carries on'
            Check ((Read-Pic $heldPng) -eq $picOlder) 'that picture was left as it was'
            Check ([IO.File]::ReadAllBytes($deepPng)[24] -eq 8 -and (Read-Pic ($deepPng + '.pre-vp017-backup')) -eq $picOlder) 'a mask picture in a folder below a mask folder was saved again too'
            Check ($res.Details -like "*Spongie's Open Jackets isn't downloaded yet*" -and $res.Details -like "*Every Texture Optimized isn't downloaded yet*" -and $res.Details -notmatch 'Workshop item \d+ isn') 'the clothing mods that are not on this PC yet are called by their names in the details'

            $second = @($res.Details -split '==== run 2')[-1]
            Check ($second -like "*$ADDON mod already up to date*" -and $second -like '*were already approved*' -and $second -like '*Main-menu Mods list already has all*' -and $second -like '*Play button already starts ZombieBuddy*' -and $second -like '*Alternate Launch already starts ZombieBuddy*' -and $second -notlike '*Updated ProjectZomboid64*') 'the second run found everything already done'
            Check ((Test-Path -LiteralPath $nreOurs) -and (Hash256 $nreOurs) -eq (Hash256 (Join-Path $tmp 'app\installer\NRE_zz_RVFriends_NoPanelScan.lua')) -and (Test-Path -LiteralPath ($nreOurs + '.rvfriends-created')) -and $second -like '*Elevators panel-scan fix already in place*') 'the elevators fix: our Lua file is in Nick''s Rideable Elevators, and the second run found it there'

            $classBefore = 'ORIGINAL-CLASS-BYTES-0123456789'; $classAfter = 'ORIGINAL-patched!-0123456789'
            Put-Zip $uiJar 'vpui/VP.class' $classBefore @{ 'vpui/Other.class' = 'another class of the mod' }
            $uiHash = Hash256 $uiJar
            function Put-Patch($classAfterPatch) {
                $sha = [Security.Cryptography.SHA256]::Create()
                $hashes = @($classBefore, $classAfterPatch | ForEach-Object { ([BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::ASCII.GetBytes($_)))).Replace('-', '') })
                $sha.Dispose()
                Put-File (Join-Path $tmp 'app\installer\patches\ViewpointUI-for-Viewpoint-0.1.7.json') ('{"jar":"mods/ViewpointUI/42/media/java/client/ViewpointUI.jar","entry":"vpui/VP.class","jarSha1Original":"' + (Get-FileHash -LiteralPath $uiJar -Algorithm SHA1).Hash + '","jarSha1Bundled":"' + ('0' * 40) + '","classSha256Original":"' + $hashes[0] + '","classSha256Fixed":"' + $hashes[1] + '","ops":[[0,0,9],[1,"' + [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes('patched!')) + '"],[0,20,11]]}')
            }
            Put-Patch 'what the steps of this patch do not build'
            $res = Invoke-App 'patchwrong' 'setup' $fakeGame; $all += $res.Details
            Expect-Line $res 1 'run1|Something went wrong|*|Viewpoint - Interface: building the fix gave the wrong result; nothing was changed. Tell Trevor.*' 'a patch file whose steps build something else than it promises: the setup stops and says that nothing was changed'
            Check ((Hash256 $uiJar) -eq $uiHash -and -not (Test-Path -LiteralPath ($uiJar + '.pre-rvfriends-backup'))) 'and the mod''s jar is as it was, with no backup made'
            Put-Patch $classAfter
            $holder = [IO.File]::Open($uiJar, 'Open', 'Read', 'Read')
            try { $res = Invoke-App 'patchheld' 'setup' $fakeGame; $all += $res.Details } finally { $holder.Dispose() }
            Expect-Line $res 1 "run1|Something went wrong|*|Viewpoint - Interface: the fix couldn't be applied; the mod's file is as it was before. Make sure the game is closed, then press Try again.*" 'a jar that another program holds open: the setup stops and says that the mod''s file is as it was'
            Check ((Hash256 $uiJar) -eq $uiHash -and -not (Test-Path -LiteralPath ($uiJar + '.rvfriends-new'))) 'and it is, with no half-made file beside it'

            # ---- undo
            Put-File $optsFile "slider|ZombieBuddy|watermarkOpacity|0.4`r`ntickbox|NicksRideableElevators|sound|true`r`ntickbox|NicksRideableElevators|floorSign|false`r`ntickbox|VPInterface|enabled|true`r`ncombobox|VPInterface|interactStyle|3`r`n"
            $res = Invoke-App 'undo' 'undo' $fakeGame; $all += $res.Details
            Expect-Line $res 1 'run1|Everything was put back|*' 'undo ends on "Everything was put back"'
            Check (@($ourMods | Where-Object { Test-Path -LiteralPath (Join-Path $zmods $_) }).Count -eq 0 -and @(Get-ChildItem -LiteralPath $zmods -Filter '*.rvfriends-created').Count -eq 0) "undo removed each of our $($ourMods.Count) mods, and its marker"
            Check ((Read-All $modsFile) -eq $modsBefore -and -not (Test-Path -LiteralPath ($modsFile + '.pre-rvfriends-backup'))) 'undo put the earlier main-menu mod list back'
            Check ((Read-All $apprFile) -eq $apprBefore -and -not (Test-Path -LiteralPath ($apprFile + '.pre-rvfriends-backup'))) 'undo put the earlier ZombieBuddy approvals back'
            Check ((Read-All $jsonFile) -eq $jsonBefore -and (Read-All $batFile) -eq $batBefore) 'undo put the game''s two launch files back'
            Check (-not (Test-Path -LiteralPath $propsFile)) 'undo removed the Viewpoint settings file the setup had created'
            Check ((@(("" + (Read-All $optsFile)) -split "\r?\n" | Where-Object { $_ }) -join ' ') -eq 'slider|ZombieBuddy|watermarkOpacity|0.4 tickbox|NicksRideableElevators|sound|true tickbox|VPInterface|enabled|true' -and -not (Test-Path -LiteralPath ($optsFile + '.rvfriends-created'))) 'undo took the setup''s two settings out of a ModOptions.ini the setup had created, and kept the options the game has written into it since'
            Check ((Hash256 $tbJar) -eq $tbHash -and (Hash256 $uiJar) -eq $uiHash) 'undo left True Ballistics and Interface alone'
            Check ((Read-Pic $maskPng) -eq $picNewer -and -not (Test-Path -LiteralPath ($maskPng + '.pre-vp017-backup'))) 'undo put the clothing mask picture back'
            Check (-not (Test-Path -LiteralPath $nreOurs) -and -not (Test-Path -LiteralPath ($nreOurs + '.rvfriends-created'))) 'undo took our Lua file out of Nick''s Rideable Elevators'

            $answerFile = Join-Path $tmp 'approve-java.txt'
            Put-File $answerFile 'no'
            $apprOwn = '{"formatVersion":2,"mods":[{"id":"ViewpointTrueBallistics","workshop_id":3838190887,"jar_hash":"' + $tbHash + '","decision":true,"time":"2026-12-01T10:00:00Z"},{"id":"RVFriendsRecoil","jar_hash":"' + $recoilHash + '","decision":false,"time":"2026-12-01T10:00:05Z"}]}'
            Put-File $apprFile $apprOwn
            Put-Zip $zbJar 'zb/Standin.class' 'stand-in for a newer ZombieBuddy.jar'
            $jsonOwn = Game-Json '-Djava.awt.headless=true', '-Xms8192m', '-Xmx12288m', '-Dzomboid.steam=1'
            Put-File $jsonFile $jsonOwn
            if (Test-Path -LiteralPath $optsFile) { Remove-Item -LiteralPath $optsFile -Force }
            $propsOwn = "inventory.screen=false`r`ninventory.vanillaKeys=false`r`nroofs.perBuilding=false`r`nshadows.size=4096`r`n"
            Put-File $propsFile $propsOwn
            Put-File (Join-Path $retired '42\mod.info') $retiredInfo
            [IO.File]::WriteAllText($itemsFile, (@($itemsText -split '[;\s]+' | Where-Object { $_ -and $_ -ne '3809306528' }) -join "`n"))
            $res = Invoke-App 'approveno' 'setup' $fakeGame; $all += $res.Details
            [IO.File]::WriteAllText($itemsFile, $itemsText)
            Check ($res.Details -like "*Viewpoint is no longer on the server's mod list, so nothing was done for it.*" -and $res.Details -notlike "*Viewpoint isn't downloaded yet*") 'a mod the setup has a fix for that came off the server''s list (Viewpoint, taken off playset-items.txt for this run): its step is skipped, and nobody is told to wait for it'
            Check ((Read-All (Join-Path $retired '42\mod.info')) -eq $retiredInfo -and $res.Details -notlike '*Removed the RVFriendsReloadTrace mod*') 'the same folder without the setup''s marker (the player put it there) was left alone'
            Check ((Read-All $propsFile) -eq $propsOwn -and -not (Test-Path -LiteralPath ($propsFile + '.pre-rvfriends-backup')) -and -not (Test-Path -LiteralPath ($propsFile + '.rvfriends-created'))) 'Viewpoint settings that are already as the setup wants them: the file is not written, and gets no backup'
            Check ((Read-All $jsonFile) -eq (Game-Json '-agentlib:zbNative', '-Djava.awt.headless=true', '-Xms8192m', '-Xmx12288m', '-Dzomboid.steam=1')) 'a player who gave the game more memory than the setup recommends keeps it (-Xmx12288m and -Xms8192m stay)'
            Check ((Hash256 (Join-Path $fakeGame 'ZombieBuddy.jar')) -eq (Hash256 $zbJar) -and $res.Details -like '*Copied ZombieBuddy.jar into the game folder*') 'a newer ZombieBuddy.jar from the Workshop replaces the one in the game folder (the library folder has [ ] in its name)'
            Expect-Line $res 1 "run1|Steam isn't ready yet|steam||*You chose to approve the server's mods yourself, and 4 of its 6 Java mod files have no answer yet.*" 'a No to "Approve the server''s mods for me", with a Yes for one mod and a No for another already in ZombieBuddy''s own file: the player is told that the game will still ask about 4 of the 6'
            Expect-Line $res 1 "run1|*ZombieBuddy remembers a No for 1 of the server's Java mod files*" 'and that ZombieBuddy remembers a No for one of them'
            Check ((Read-All $apprFile) -eq $apprOwn -and -not (Test-Path -LiteralPath ($apprFile + '.pre-rvfriends-backup')) -and -not (Test-Path -LiteralPath ($apprFile + '.rvfriends-created')) -and $res.Details -notlike '*Approved * Java mod file*') 'after that No the setup left ZombieBuddy''s approvals exactly as they were'
            Check ([IO.File]::ReadAllBytes($heldPng)[24] -eq 8 -and (Read-Pic ($heldPng + '.pre-vp017-backup')) -eq $picOlder) 'the mask picture that was held open before is saved again now, with its backup'
            Check ((Read-Zip $uiJar 'vpui/VP.class') -eq $classAfter -and (Read-Zip $uiJar 'vpui/Other.class') -eq 'another class of the mod' -and $res.Details -like '*Viewpoint - Interface: fix applied to your copy*') 'the Interface fix, tried on a small jar with a patch made for it on the spot: once the jar is free the class in it is the fixed one, and the jar''s other class is as it was'
            Check ((Test-Path -LiteralPath ($uiJar + '.pre-rvfriends-backup')) -and (Hash256 ($uiJar + '.pre-rvfriends-backup')) -eq $uiHash -and -not (Test-Path -LiteralPath ($uiJar + '.rvfriends-new'))) 'the jar as it was before is kept beside it, and no half-made file is left'
            $uiFixed = Hash256 $uiJar
            $apprAllYes = '{"formatVersion":2,"mods":[' + ((@($tbHash, $recoilHash, $addonHash, $heldHash, $uiFixed, (Hash256 $zbJar)) | ForEach-Object { '{"id":"answered in the game","jar_hash":"' + $_ + '","decision":true,"time":"2026-12-01T10:00:00Z"}' }) -join ',') + ']}'
            Put-File $apprFile $apprAllYes
            $res = Invoke-App 'approvedbyhand' 'setup' $fakeGame; $all += $res.Details
            Check ((@($res.Lines) -join ' ') -notlike '*You chose to approve*' -and $res.Details -like '*all 6 Java mod files on the server list have your Yes*' -and (Read-All $apprFile) -eq $apprAllYes) 'once the player has said Yes to all 6 in the game, the note about approving them is gone, and the approvals are still exactly the player''s own'
            Put-File $answerFile 'yes'

            $res = Invoke-App 'undonogame' 'undo' (Join-Path $tmp 'no game here'); $all += $res.Details
            Expect-Line $res 1 "run1|Everything was put back|||Project Zomboid wasn't found on this PC*" 'undo after the game was removed from the PC: it ends on "Everything was put back", with a note about the game''s own files'
            Check (@($ourMods | Where-Object { Test-Path -LiteralPath (Join-Path $zmods $_) }).Count -eq 0 -and (Read-All $modsFile) -eq $modsBefore -and -not (Test-Path -LiteralPath ($modsFile + '.pre-rvfriends-backup'))) 'undo without the game: our mods and the main-menu mod list in the user folder were put back all the same'
            Check ((Read-All (Join-Path $retired '42\mod.info')) -eq $retiredInfo) 'undo left the player''s own folder of the mod that came off the list alone as well'
            Check (("" + (Read-All $jsonFile)) -like '*zbNative*' -and (Test-Path -LiteralPath ($jsonFile + '.pre-rvfriends-backup'))) 'undo without the game: the launch files in the game folder it could not find stayed as they were'
            Check (-not (Test-Path -LiteralPath $optsFile) -and -not (Test-Path -LiteralPath ($optsFile + '.rvfriends-created')) -and (Read-All $propsFile) -eq $propsOwn) 'undo removed a ModOptions.ini that held nothing but the setup''s two settings, and left the Viewpoint settings it had not changed'

            $hostIni = Join-Path $fakeHome 'Zomboid\Server\RVFriendsSPMP.ini'
            Put-File $hostIni "Mods=ZombieBuddy`r`n"
            $ownMod = Join-Path $zmods 'RVFriendsFixes'; $newMod = Join-Path $zmods 'RVFriendsCareers'
            foreach ($gone in $ownMod, ($ownMod + '.rvfriends-created'), $newMod, ($newMod + '.rvfriends-created'), ($propsFile + '.rvfriends-created'), $retired) {
                if (Test-Path -LiteralPath $gone) { Remove-Item -LiteralPath $gone -Recurse -Force }
            }
            Copy-Item -LiteralPath (Join-Path $tmp 'app\installer\RVFriendsFixes') -Destination $ownMod -Recurse
            $ownFile = Join-Path $ownMod '42\mod.info'
            $ownText = (Read-All $ownFile) + "changedOnTheHostPc=yes`r`n"
            Put-File $ownFile $ownText
            $hostList = "VERSION = 1,`r`n`r`nmods`r`n{`r`n    mod = OnlyOnTheHostPc,`r`n}`r`n`r`nmaps`r`n{`r`n}`r`n"
            Put-File $modsFile $hostList
            Put-File ($modsFile + '.pre-rvfriends-backup') $modsBefore
            Put-File $propsFile "inventory.screen=true`r`nshadows.size=4096`r`n"
            Put-File ($propsFile + '.pre-rvfriends-backup') "an older copy of the host's Viewpoint settings`r`n"
            Put-File $jsonFile (Game-Json '-agentlib:zbNative', '-Djava.awt.headless=true', '-Xms8192m', '-Xmx6144m', '-Dzomboid.steam=1')
            $apprNewer = '{"formatVersion":3,"trusted":[1,2],"mods":[]}'
            Put-File $apprFile $apprNewer
            Put-File $tbJar 'not a jar any more'
            Put-File ($tbJar + '.pre-rvfriends-backup') 'what an older setup saved'
            Put-File (Join-Path $nreLua 'NRE_Scan.lua') "local Scan = {}`r`nScan.paused = false`r`nreturn Scan`r`n"
            $res = Invoke-App 'hostsetup' 'setup' $fakeGame; $all += $res.Details
            Expect-Line $res 1 "run1|Steam isn't ready yet|steam||*Nick's Rideable Elevators has changed, so its panel-scan fix may no longer work. Tell Trevor.*" 'Nick''s Rideable Elevators changes while our Lua file is in it: the screen says that the fix may no longer work'
            Check ((Read-All ($tbJar + '.pre-rvfriends-backup')) -eq 'what an older setup saved' -and $res.Details -like "*True Ballistics: its file couldn't be read, so it was left as it is*") 'a True Ballistics file that can''t be read as a jar: the original an older setup saved beside it is kept, and the setup says so'
            Expect-Line $res 1 "run1|Steam isn't ready yet|steam||*Your ZombieBuddy approvals file is in a newer form than this setup knows (format 3)*" 'an approvals file in a form newer than the setup knows: the screen says that it wasn''t changed'
            Check ((Read-All $apprFile) -eq $apprNewer -and -not (Test-Path -LiteralPath ($apprFile + '.pre-rvfriends-backup'))) 'that approvals file is exactly as it was'
            Check ((Hash256 $uiJar) -eq $uiFixed -and $res.Details -like '*Viewpoint - Interface: fix already in place*') 'a later setup finds the Interface fix in place and leaves the jar as it is'
            $topMB = [Math]::Max(6144, $memMB)
            Check ((Read-All $jsonFile) -eq (Game-Json '-agentlib:zbNative', '-Djava.awt.headless=true', "-Xms${topMB}m", "-Xmx${topMB}m", '-Dzomboid.steam=1')) "a launch file whose starting memory is above its maximum (-Xms8192m with -Xmx6144m, which Java refuses to start with): the starting memory is lowered to the maximum, $topMB MB"
            Expect-Line $res 1 "run1|Steam isn't ready yet|steam||*" 'the host PC (the one with Server\RVFriendsSPMP.ini): the setup runs'
            Check ((Read-All $ownFile) -eq $ownText -and -not (Test-Path -LiteralPath ($ownMod + '.rvfriends-created')) -and $res.Details -like '*RVFriendsFixes is already in your mods folder (host PC: left as it is)*') 'the host PC: its own copy of one of our mods was left exactly as it was'
            Check ((Test-Path -LiteralPath (Join-Path $newMod '42\mod.info')) -and (Test-Path -LiteralPath ($newMod + '.rvfriends-created'))) 'the host PC: a mod of ours that it doesn''t have yet is installed'
            Check ((Read-All $modsFile) -eq $hostList -and $res.Details -like '*your main-menu Mods list was left as it is*') 'the host PC: its main-menu mod list was left exactly as it was'
            $hostProps = "" + (Read-All $propsFile)
            Check ($hostProps -like '*inventory.screen=false*' -and $hostProps -like '*shadows.size=4096*') 'the host PC: the Viewpoint settings the setup needs are set, and the others kept'
            $res = Invoke-App 'hostundo' 'undo' $fakeGame; $all += $res.Details
            Expect-Line $res 1 'run1|Everything was put back|*' 'the host PC: undo ends on "Everything was put back"'
            Check ((Read-All $modsFile) -eq $hostList -and (Read-All $propsFile) -eq $hostProps -and $res.Details -like '*your main-menu Mods list and your Viewpoint settings were left as they are*') 'the host PC: undo left its main-menu mod list and its Viewpoint settings exactly as they were'
            Check ((Read-All $ownFile) -eq $ownText -and -not (Test-Path -LiteralPath $newMod)) 'the host PC: undo left its own copy of our mod alone, and removed the one the setup had put there'
            Check ((Read-All $jsonFile) -eq $jsonOwn -and (Read-All $batFile) -eq $batBefore) 'the host PC: undo put the game''s two launch files back'
            Check ((Read-All ($tbJar + '.pre-rvfriends-backup')) -eq 'what an older setup saved' -and (Read-All $tbJar) -eq 'not a jar any more') 'undo left the True Ballistics file it couldn''t read, and its saved original, as they were'
            Check ((Hash256 $uiJar) -eq $uiHash -and -not (Test-Path -LiteralPath ($uiJar + '.pre-rvfriends-backup')) -and $res.Details -like '*Original ViewpointUI.jar restored*') 'undo put the Interface jar back as it was before the fix, byte for byte'
            foreach ($gone in $hostIni, $ownMod, $propsFile, ($propsFile + '.pre-rvfriends-backup'), ($modsFile + '.pre-rvfriends-backup'), $apprFile) {
                if (Test-Path -LiteralPath $gone) { Remove-Item -LiteralPath $gone -Recurse -Force }
            }
            Put-File $modsFile $modsBefore

            $simFile = Join-Path $tmp 'pretend-steam.ps1'
            [IO.File]::WriteAllText($simFile, @'
param([string]$Installer, [string]$Log, [string]$Game, [string]$Said)
$ErrorActionPreference = 'Stop'
$Gui = $true; $LogFile = $Log; $StopFile = ''; $steam = 'C:\Steam'
function Put-Line($line) { [IO.File]::AppendAllText($Said, "$line`r`n") }
try {
    $tokens = $null; $errors = $null
    $top = @([System.Management.Automation.Language.Parser]::ParseFile($Installer, [ref]$tokens, [ref]$errors).EndBlock.Statements)
    $upTo = -1
    for ($i = 0; $i -lt $top.Count; $i++) { if ($top[$i] -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $top[$i].Name -eq 'Sync-Workshop') { $upTo = $i } }
    if ($upTo -lt 0) { throw 'the setup helper has no Sync-Workshop function' }
    foreach ($st in $top[0..$upTo]) { . ([scriptblock]::Create($st.Extent.Text)) }
    Add-Type -TypeDefinition '
using System; using System.Collections.Generic;
public static class RVFSteam {
  public static Dictionary<ulong, uint> States = new Dictionary<ulong, uint>();
  public static Dictionary<ulong, uint> Stamps = new Dictionary<ulong, uint>();
  public static Dictionary<ulong, ulong> Bytes = new Dictionary<ulong, ulong>();
  public static List<ulong> Asked = new List<ulong>();
  public static void Reset() { States.Clear(); Stamps.Clear(); Bytes.Clear(); Asked.Clear(); }
  public static string Init(string dll) { return null; }
  public static void Subscribe(ulong id) { }
  public static uint State(ulong id) { uint s; return States.TryGetValue(id, out s) ? s : 0; }
  public static void Download(ulong id) { Asked.Add(id); }
  public static uint Stamp(ulong id) { uint s; return Stamps.TryGetValue(id, out s) ? s : 0; }
  public static bool HasStamp() { return true; }
  public static ulong Downloaded(ulong id) { ulong b; return Bytes.TryGetValue(id, out b) ? b : 0; }
  public static void Pump() { }
  public static void Shutdown() { }
}
'
    function Get-Date { return $script:now }
    function Start-Sleep($Seconds, $Milliseconds) {
        $d = $(if ($Milliseconds) { $Milliseconds / 1000.0 } else { [double]$Seconds })
        $script:slept += $d; $script:now = $script:now.AddSeconds($d)
        $null = & $script:world
    }
    function Get-Process { return 1 }
    function Write-Host { }
    function Invoke-RestMethod($Method, $Uri, $Body, $ContentType, $TimeoutSec) {
        if ($script:webDown) { throw 'The remote name could not be resolved (pretend)' }
        $details = @([regex]::Matches($Body, 'publishedfileids%5B\d+%5D=(\d+)') | ForEach-Object {
            $asked = $_.Groups[1].Value
            if ($script:web.ContainsKey($asked)) { New-Object psobject -Property @{ publishedfileid = $asked; result = 1; time_updated = $script:web[$asked] } }
            else { New-Object psobject -Property @{ publishedfileid = $asked; result = 9 } }
        })
        return (New-Object psobject -Property @{ response = (New-Object psobject -Property @{ result = 1; resultcount = $details.Count; publishedfiledetails = $details }) })
    }
    function Run-Case($name, $count, $prepare) {
        $ids = @(1..$count | ForEach-Object { "$(3000000000 + $_)" })
        [RVFSteam]::Reset()
        $script:web = @{}; $script:webDown = $false; $script:world = { }; $script:slept = 0.0; $script:now = [datetime]'2026-12-13T12:00:00'
        foreach ($id in $ids) { [RVFSteam]::States[[uint64]$id] = [uint32]5; [RVFSteam]::Stamps[[uint64]$id] = [uint32]1000; $script:web[$id] = 1000 }
        $script:odd = [uint64]$ids[7]
        $null = & $prepare
        [IO.File]::WriteAllText($Log, '')
        $returned = Sync-Workshop $Game $ids
        $lines = @([IO.File]::ReadAllLines($Log))
        $warns = @($lines | Where-Object { $_ -like 'WARN|*' } | ForEach-Object { $_.Substring(5) })
        Put-Line ("$name|$returned|$($script:slept)|$(@([RVFSteam]::Asked | Where-Object { $_ -eq $script:odd }).Count) of $([RVFSteam]::Asked.Count)|" + ($warns -join ' // '))
        $lines | Where-Object { $_ -notlike 'PROGRESS|*' } | ForEach-Object { Put-Line "    $_" }
    }
    Run-Case 'unchanged' 230 { }
    Run-Case 'gone' 30 { [RVFSteam]::States[$script:odd] = [uint32]1; [RVFSteam]::Stamps[$script:odd] = [uint32]0; $script:web.Remove("$($script:odd)") }
    Run-Case 'quiet' 30 { [RVFSteam]::States[$script:odd] = [uint32]1; [RVFSteam]::Stamps[$script:odd] = [uint32]0 }
    Run-Case 'offline' 30 { [RVFSteam]::States[$script:odd] = [uint32]1; [RVFSteam]::Stamps[$script:odd] = [uint32]0; $script:webDown = $true }
    Run-Case 'big' 30 {
        [RVFSteam]::States[$script:odd] = [uint32]17; [RVFSteam]::Stamps[$script:odd] = [uint32]0
        $script:world = {
            if ($script:slept -lt 1200) { [RVFSteam]::Bytes[$script:odd] = [uint64]($script:slept * 2MB) }
            else { [RVFSteam]::States[$script:odd] = [uint32]5; [RVFSteam]::Stamps[$script:odd] = [uint32]1000 }
        }
    }
    Run-Case 'stalled' 30 { [RVFSteam]::States[$script:odd] = [uint32]17; [RVFSteam]::Stamps[$script:odd] = [uint32]0; [RVFSteam]::Bytes[$script:odd] = [uint64]5MB }
} catch { Put-Line "ERROR|$($_.Exception.Message) (line $($_.InvocationInfo.ScriptLineNumber))" }
'@)
            $simSaid = Join-Path $tmp 'pretend-steam-said.txt'
            & $ps -NoProfile -ExecutionPolicy Bypass -File $simFile -Installer (Join-Path $tmp 'app\installer\RVFriendsAllInOne.ps1') -Log (Join-Path $tmp 'pretend-steam-log.txt') -Game $fakeGame -Said $simSaid
            $simOut = @(); if (Test-Path -LiteralPath $simSaid) { $simOut = @(Get-Content -LiteralPath $simSaid) }
            $simOut | ForEach-Object { Write-Host "        [pretend Steam] $_" }
            function Expect-Steam($pattern, $what) {
                $line = "" + ($simOut | Where-Object { $_ -like (($pattern -split '\|')[0] + '|*') } | Select-Object -First 1)
                if ($line -like $pattern) { Good $what } else { Bad "$what (got: $line)" }
            }
            Check ($simOut.Count -gt 0 -and @($simOut | Where-Object { $_ -like 'ERROR|*' }).Count -eq 0) 'the setup''s own Workshop wait (Sync-Workshop) runs against a pretend Steam with a clock that can be moved forward'
            Expect-Steam 'unchanged|True|0|0 of 0|' 'pretend Steam, every mod already the latest: the setup asks for no download and waits 0 seconds'
            Expect-Steam "gone|True|135|3 of 3|Steam can't download 1 Workshop item(s) on the server's list (3000000008): *Tell Trevor." 'pretend Steam, an item the Workshop has no page for and Steam never downloads: after its three requests (135 seconds) the setup carries on without it, with one note that names it'
            Expect-Steam 'quiet|False|900|3 of 3|Steam made no progress for 15 minutes, so the wait was stopped.' 'pretend Steam, an item the Workshop does show but Steam never downloads: the setup goes on waiting for it, and stops after 15 minutes without progress'
            Expect-Steam "offline|False|900|3 of 3|Couldn't check the Workshop for updates directly; relying on Steam's own update check. // Steam made no progress for 15 minutes, so the wait was stopped." 'pretend Steam, the Workshop can''t be asked: no item is given up on'
            Expect-Steam 'big|True|1200|1 of 1|' 'pretend Steam, one download that takes 20 minutes and keeps growing: the growing bytes count as progress, so the wait goes on to the end'
            Expect-Steam 'stalled|False|900|1 of 1|Steam made no progress for 15 minutes, so the wait was stopped.' 'pretend Steam, a download that stands still: the wait is stopped after 15 minutes'

            if ($branch) {
                Remove-Item -LiteralPath (Join-Path $tmp 'app') -Recurse -Force
                $res = Invoke-App 'undo-nofiles' 'undo' $fakeGame; $all += $res.Details
                Expect-Line $res 1 'run1|Everything was put back|*' 'undo on a PC that no longer has the setup files: the app fetches them and ends on "Everything was put back"'
                Check ($res.Details -like '*Downloaded version*' -and $res.Details -notlike '*Step 1 of 7*' -and (Test-Path -LiteralPath (Join-Path $tmp 'app\installer\RVFriendsAllInOne.ps1'))) 'that run downloaded the setup files and then ran the undo, not a setup'
            }

            Check ($all -notmatch 'Unexpected error|App error') 'no unexpected error in any run'
            if ($HelperShots -and $EchoScreens -and (Test-Path -LiteralPath $HelperShots)) { Write-Pictures $HelperShots }
        } finally {
            foreach ($n in $keep.Keys) { [Environment]::SetEnvironmentVariable($n, $keep[$n]) }
            Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}
# ---------------------------------------------------------------- 11. the host agent (reads the hosted server's error messages)
if ($HostAgent) {
    $haJdk = "$env:JAVA_HOME"
    $haTools = @{}
    foreach ($n in 'java', 'javac', 'jar', 'jcmd') { $haTools[$n] = $(if ($haJdk) { Join-Path $haJdk "bin\$n.exe" } else { '' }) }
    if (-not $haJdk -or @($haTools.Values | Where-Object { -not (Test-Path -LiteralPath $_) }).Count -gt 0 -or -not (Test-Path -LiteralPath (Join-Path $haJdk 'bin\server\jvm.dll'))) {
        Bad '-HostAgent needs a Java development kit: JAVA_HOME must name a folder that has bin\java, javac, jar and jcmd. It was skipped.'
    } else {
        # A space in the folder's name, like the user folder of someone called "John Smith".
        $haDir = Join-Path ([IO.Path]::GetTempPath()) ('rvf agent ' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
        $haMark = Split-Path $haDir -Leaf
        $haBuilt = Join-Path $haDir 'built'; $haStand = Join-Path $haDir 'stand-in'
        New-Item -ItemType Directory -Path $haDir, (Join-Path $haBuilt 'classes'), (Join-Path $haDir 'app folder') -Force | Out-Null
        $haSource = Join-Path $root 'hostagent'
        $haShipped = Join-Path $root 'gui\RVFriendsHostAgent.jar'
        $haFresh = Join-Path $haBuilt 'RVFriendsHostAgent.jar'
        $haSpaced = Join-Path $haDir 'app folder\RVFriendsHostAgent.jar'      # the jar in gui\, in a folder with a space in its name
        $haLauncher = Join-Path $haDir 'StandInLauncher.exe'
        $haLoose = Join-Path $env:PUBLIC ('rvf-agent-' + [Guid]::NewGuid().ToString('N').Substring(0, 8) + '.jar')     # a path without a space, for jcmd
        $haOther = Join-Path $env:PUBLIC ('RvfOther' + [Guid]::NewGuid().ToString('N').Substring(0, 8) + '.java')
        $haOtherJava = $null
        $haKeep = @{}
        foreach ($n in '_JAVA_OPTIONS', 'JAVA_TOOL_OPTIONS', 'JDK_JAVA_OPTIONS') { $haKeep[$n] = [Environment]::GetEnvironmentVariable($n) }
        # What the host PC's server really writes to its error output (measured there on 2026-12-12, game
        # 42.22.2): 1530 bytes at start-up when the game was started for hosting (566 from Java and Steam,
        # 964 more from ZombieBuddy and from Java about it), 566 when it was started any other way, and then
        # 164 bytes for every download.
        $HA_START_HOSTING = 1530; $HA_START_PLAIN = 566
        function New-HaCache($runName) {
            $cache = Join-Path $haDir $runName
            New-Item -ItemType Directory -Path $cache -Force | Out-Null
            return $cache
        }
        # The command line for java.exe that runs the stand-in game. $waitFor: a file the game waits for
        # before it hosts (a game that sits at its main menu until Host is pressed), or nothing.
        # $agentJar: the add-on, as an option for Java, or nothing.
        function Get-HaHostArgs($runName, $downloads, $startBytes, $waitSec, $times, $waitFor, $agentJar) {
            $cache = New-HaCache $runName
            return ($(if ($agentJar) { '"-javaagent:' + $agentJar + '" ' } else { '' }) + '-cp "' + $haStand + '" "-Dstandin.cachedir=' + $cache + '" standin.StandInHost ' + "$downloads $startBytes $waitSec $times" + $(if ($waitFor) { ' 0 "' + $waitFor + '"' } else { '' }))
        }
        # Hosts with the stand-in game. $how: how the game is started, and how it gets the add-on $agentJar
        # (when there is one):
        #   java              java.exe, the add-on as an option for Java on its command line
        #   variable          java.exe, the add-on in the variable _JAVA_OPTIONS (java.exe reads that, and so
        #                     does the server the game starts, which takes the game's variables over)
        #   starter           the stand-in for ProjectZomboid64.exe, the add-on on its start line in front
        #                     of "--": what the Host a game button does
        #   starter-variable  the stand-in for ProjectZomboid64.exe, the add-on in _JAVA_OPTIONS only
        function Run-HaHost($runName, $downloads, $startBytes, $waitSec, $times, $agentJar, $how) {
            $outFile = Join-Path $haDir ($runName + '-out.txt')
            $waitAll = ($waitSec + 5) * $times + 60
            Remove-Item Env:\_JAVA_OPTIONS -ErrorAction SilentlyContinue
            if ($agentJar -and $how -like '*variable') { $env:_JAVA_OPTIONS = '-javaagent:"' + $agentJar + '"' }
            try {
                if ($how -like 'starter*') {
                    $settings = Join-Path $haDir ($runName + '-settings.txt')
                    Put-LauncherSettings $settings $haStand (New-HaCache $runName) @("javaHome=$haJdk")
                    $onLine = $(if ($agentJar -and $how -eq 'starter') { '"-javaagent:' + $agentJar + '" ' } else { '' })
                    $code = Run-Tool $haLauncher ('-pzexeconfig "' + $settings + '" ' + $onLine + "-- $downloads $startBytes $waitSec $times") $outFile $waitAll
                } else {
                    $code = Run-Tool $haTools.java (Get-HaHostArgs $runName $downloads $startBytes $waitSec $times $null $(if ($how -eq 'java') { $agentJar } else { $null })) $outFile $waitAll
                }
            } finally { Remove-Item Env:\_JAVA_OPTIONS -ErrorAction SilentlyContinue }
            return ("exit=$code`n" + (Read-All $outFile))
        }
        function Get-StoppedAt($said) { if ($said -match 'RESULT 1 stuck last=status@Downloaded (\d+) of 40') { return [int]$Matches[1] }; return -1 }
        # Checks one hosted run that the add-on took care of. $how: premain (the game got it when it
        # started) or agentmain (it was loaded into the running game).
        function Check-HaKept($runName, $said, $how, $what) {
            Check ($said -match 'RESULT 1 finished last=status@Done') "$what the server gets through all 40 downloads"
            if ($said -notmatch 'RESULT 1 finished') { Note ($said -replace "`r?`n", ' | '); Note ('' + (Read-All (Join-Path $haDir ($runName + '-out.txt.err')))) }
            Check ($said -match 'GAME agent-threads=1' -and $said -match 'status@Done agent-threads=0') '  the add-on runs in the game, and nothing of it runs in the server'
            Check ($said -match '\[RVFriends\] Host agent \d+\.\d+\.\d+: reading the hosted server''s error output') '  the game''s own log gets one line that says so'
            # The stand-in game stays until the add-on has written down all it read, so the file is whole now.
            $kept = Read-All (Join-Path $haDir ($runName + '\coop-server-stderr.txt'))
            $keptWhole = (Count-Text $kept '(2094) : Staging library folder not found') -eq 40 -and (Count-Text $kept '(2095) : Install library folder not found') -eq 40 -and (Count-Text $kept 'WARNING: a line of start-up text') -ge 20
            Check $keptWhole '  every error message of the server is kept next to coop-console.txt (coop-server-stderr.txt)'
            if (-not $keptWhole) {
                $keptDownloads = Count-Text $kept '(2095) : Install library folder not found'
                $keptLength = ('' + $kept).Length
                Note ("kept: $keptDownloads of 40 downloads in $keptLength characters; the game said: " + (@($said -split "`r?`n" | Where-Object { $_ -match '^(RESULT|GAME (agent|add-on))' }) -join ' | '))
            }
            Check ((Count-Text $kept 'reading its error output') -eq 1 -and $kept -match ('reading its error output \(agent \d+\.\d+\.\d+, ' + $how + '\)')) "  under one heading, which says how the add-on came into the game ($how)"
            Check ((Count-Text (Read-All (Join-Path $haDir ($runName + '\coop-server-stderr-times.txt'))) ' bytes (from byte ') -ge 1) '  and when each piece arrived is kept too (coop-server-stderr-times.txt)'
            return $kept
        }
        function Stop-HaPrograms {
            $mine = @(Get-CimInstance Win32_Process -Filter "Name = 'java.exe' OR Name = 'StandInLauncher.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -like "*$haMark*" } | ForEach-Object { Get-Process -Id $_.ProcessId -ErrorAction SilentlyContinue })
            foreach ($proc in $mine) { try { $null = $proc.Handle } catch {}; try { $proc.Kill() } catch {} }
            foreach ($proc in $mine) { try { [void]$proc.WaitForExit(5000) } catch {} }
        }
        try {
            foreach ($n in $haKeep.Keys) { [Environment]::SetEnvironmentVariable($n, $null) }
            Write-Host '11. The host agent: the hosted server must not stop on its own unread error messages'
            Note ('Java kit: ' + $haJdk)

            # --- build: the add-on from its source, the stand-in game and server, and the stand-in starter
            $code = Run-Tool $haTools.javac ('--release 17 -Xlint:all -d "' + (Join-Path $haBuilt 'classes') + '" "' + (Join-Path $haSource 'src\rvfriends\hostagent\HostAgent.java') + '"') (Join-Path $haDir 'javac-agent.txt') 180
            $said = ("" + (Read-All (Join-Path $haDir 'javac-agent.txt')) + (Read-All (Join-Path $haDir 'javac-agent.txt.err'))).Trim()
            Check ($code -eq 0 -and $said -notmatch 'warning') ('the add-on compiles from its source (hostagent\src) with no warning' + $(if ($said) { ': ' + $said } else { '' }))
            $code = Run-Tool $haTools.jar ('--create --file "' + $haFresh + '" --manifest "' + (Join-Path $haSource 'MANIFEST.MF') + '" -C "' + (Join-Path $haBuilt 'classes') + '" .') (Join-Path $haDir 'jar.txt') 120
            Check ($code -eq 0 -and (Test-Path -LiteralPath $haFresh)) 'a fresh jar was built from that source'
            $trouble = Build-HostStandIns $haJdk $haStand $haLauncher $haDir
            Check (-not $trouble) ('the stand-in game and server compile, and the stand-in for ProjectZomboid64.exe was built' + $(if ($trouble) { ': ' + $trouble } else { '' }))
            Copy-Item -LiteralPath $haShipped -Destination $haSpaced -Force

            # --- 1. without the add-on the server stops, and where the arithmetic says.
            # The pipe holds 4120 bytes. Each download writes two lines of 82 bytes to it. After the start-up
            # text of a game started for hosting, 15 whole downloads fit (1530 + 30 x 82 = 3990) and so does
            # the first line of the 16th (4072), but not its second (4154): the server stops inside its 16th
            # download, which is where every stuck start on the host PC stopped since it hosts with
            # ZombieBuddy. With the shorter start-up text it is the 22nd (566 + 43 x 82 = 4092, then 4174),
            # where its stuck starts stopped before that.
            $plain = Run-HaHost 'plain' 40 $HA_START_HOSTING 8 1 $null 'java'
            $stoppedAt = Get-StoppedAt $plain
            Check ($stoppedAt -eq 15) "without the add-on the stand-in server stops for good after 15 downloads, inside its 16th ($HA_START_HOSTING bytes of start-up text, as on the host PC): got $stoppedAt"
            if ($stoppedAt -ne 15) { Note ($plain -replace "`r?`n", ' | ') }
            $plain2 = Run-HaHost 'plain2' 40 $HA_START_PLAIN 8 1 $null 'java'
            $stoppedAt2 = Get-StoppedAt $plain2
            Check ($stoppedAt2 -eq 21) "with the shorter start-up text ($HA_START_PLAIN bytes) it stops after 21 downloads, inside its 22nd: got $stoppedAt2"
            Check ($plain -match 'GAME agent-threads=0') 'no add-on runs in that game'
            if ($stoppedAt2 -ne 21) { Note ($plain2 -replace "`r?`n", ' | ') }
            Check (-not (Test-Path -LiteralPath (Join-Path $haDir 'plain\coop-server-stderr.txt'))) 'and nothing kept a copy of its error messages'

            # --- 2. with the add-on, given to the game's Java as an option
            foreach ($jarRun in @(@{ Name = 'shipped'; Jar = $haShipped; Says = 'the jar in gui\' }, @{ Name = 'fresh'; Jar = $haFresh; Says = 'the jar built fresh from the source' })) {
                $with = Run-HaHost $jarRun.Name 40 $HA_START_HOSTING 30 1 $jarRun.Jar 'java'
                $null = Check-HaKept $jarRun.Name $with 'premain' "with $($jarRun.Says), given to the game's Java as an option,"
            }

            # --- 3. hosting twice in one game (Abort, or a session that ended, then Host again)
            $twice = Run-HaHost 'twice' 40 $HA_START_HOSTING 30 2 $haShipped 'java'
            Check ($twice -match 'RESULT 1 finished last=status@Done' -and $twice -match 'RESULT 2 finished last=status@Done') 'hosting twice in the same game: both servers get through'
            Check ((Count-Text (Read-All (Join-Path $haDir 'twice\coop-server-stderr.txt')) 'reading its error output') -eq 2) '  and each server''s messages are kept under its own heading'

            # --- 4. a server that is handed the add-on too. That happens when the add-on comes in a variable:
            #        the server takes the game's variables over. It must leave the add-on idle.
            $viaVariable = Run-HaHost 'variable' 40 $HA_START_HOSTING 30 1 $haShipped 'variable'
            $kept = Check-HaKept 'variable' $viaVariable 'premain' 'given in a variable (java.exe reads _JAVA_OPTIONS), which the server takes over from the game,'
            Check ((Count-Text $kept 'Picked up _JAVA_OPTIONS: -javaagent:') -eq 1) '  the server was handed the add-on too (Java''s own line about the variable is among its error messages), and left it idle'

            # --- 5. a game that is started the way the real one is. ProjectZomboid64.exe is not java.exe: it
            #        starts Java inside its own process, with the options from its settings file and then the
            #        ones that stand in front of a lone "--" on its start line, and it deletes _JAVA_OPTIONS
            #        before Java starts. The stand-in (hostagent\stand-in\launcher) does the same.
            $starterPlain = Run-HaHost 'starter-plain' 40 $HA_START_HOSTING 8 1 $null 'starter'
            $stoppedAt3 = Get-StoppedAt $starterPlain
            Check ($starterPlain -match 'LAUNCHER Java runs inside process' -and $starterPlain -match 'GAME sun\.java\.command=\(not set\)' -and $stoppedAt3 -eq 15) "a game that starts Java inside its own process, as ProjectZomboid64.exe does: without the add-on its server stops after 15 downloads too (got $stoppedAt3)"
            if ($stoppedAt3 -ne 15) { Note ($starterPlain -replace "`r?`n", ' | '); Note ('' + (Read-All (Join-Path $haDir 'starter-plain-out.txt.err'))) }
            $starter = Run-HaHost 'starter' 40 $HA_START_HOSTING 30 1 $haSpaced 'starter'
            $null = Check-HaKept 'starter' $starter 'premain' 'with the add-on on such a game''s start line, in front of "--" (what the Host a game button does),'
            $wantOption = [regex]::Escape('-javaagent:' + $haSpaced)
            Check ($starter -match ('LAUNCHER vmArg \(args\) \d+: ' + $wantOption + '\r?\n') -and $starter -match ('GAME java-options=.*' + $wantOption)) '  the starter gave it to Java as one option, whole (the folder it is in has a space in its name)'
            Check ($starter -match 'GAME sun\.java\.command=\(not set\)' -and $starter -match 'GAME arguments=40 1530 30 1\r?\n') '  and what follows the "--" went to the game'
            if ($starter -notmatch 'RESULT 1 finished') { Note ('' + (Read-All (Join-Path $haDir 'starter-out.txt.err'))) }
            # The same add-on in the variable _JAVA_OPTIONS and not on the start line. This is no check of the
            # add-on: it shows what the starter's deleting of that variable comes to, which is why the Host a
            # game button does not use the variable.
            $starterVariable = Run-HaHost 'starter-variable' 40 $HA_START_HOSTING 8 1 $haSpaced 'starter-variable'
            Check ($starterVariable -match 'LAUNCHER set _JAVA_OPTIONS=') 'handed the add-on in the variable _JAVA_OPTIONS instead, the stand-in starter deletes that variable before it starts Java, as the real starter does'
            $javaSawIt = (("" + (Read-All (Join-Path $haDir 'starter-variable-out.txt.err'))) -match 'Picked up _JAVA_OPTIONS') -or ($starterVariable -match 'GAME agent-threads=1')
            if ($javaSawIt) { Note 'on this PC, Java in that process read the variable all the same (it keeps its own copy of the variables from before the starter deleted this one). Whether the real game''s Java does that too has not been tried, so the Host a game button does not count on it.' }
            else { Check ((Get-StoppedAt $starterVariable) -eq 15 -and $starterVariable -match 'GAME agent-threads=0') "  and Java then starts without the add-on: the server stops after 15 downloads (got $(Get-StoppedAt $starterVariable)). A variable is no way to hand the add-on to the game" }

            # --- 6. loaded into a game that is already running, before Host is pressed. This is how the add-on
            #        first ran on the host PC (2026-12-12, 1:18 PM: D:\Claude Work\rvfriends-host-fix\Unstick-Host.bat
            #        loaded it with jcmd, and the server then got through 64 downloads in one start).
            Copy-Item -LiteralPath $haShipped -Destination $haLoose -Force
            $earlyGo = Join-Path $haDir 'press-host.txt'
            $earlyOut = Join-Path $haDir 'early-out.txt'
            $earlyGame = Start-Tool $haTools.java (Get-HaHostArgs 'early' 40 $HA_START_HOSTING 30 1 $earlyGo $null) $earlyOut
            if (-not (Wait-ForFile (Join-Path $haDir 'early\game-pid.txt') 30)) { Bad 'the stand-in game did not get as far as its main menu' }
            $code = Run-Tool $haTools.jcmd ("$($earlyGame.Id) JVMTI.agent_load `"$haLoose`"") (Join-Path $haDir 'jcmd-early.txt') 60
            Check ($code -eq 0 -and "$(Read-All (Join-Path $haDir 'jcmd-early.txt'))" -match 'return code: 0') ('jcmd loads the add-on into a game that is running (at its main menu)' + $(if ($code -ne 0) { ': ' + (Read-All (Join-Path $haDir 'jcmd-early.txt')) + (Read-All (Join-Path $haDir 'jcmd-early.txt.err')) } else { '' }))
            Put-File $earlyGo 'host'
            if (-not $earlyGame.WaitForExit(60000)) { try { $earlyGame.Kill() } catch {} }
            $earlyGame.WaitForExit()
            $early = "" + (Read-All $earlyOut)
            Check ($early -match 'GAME Host was pressed') '  Host is pressed after that'
            $null = Check-HaKept 'early' $early 'agentmain' '  and'

            # --- 7. loaded into a game whose server is already stuck: the server is let go at once, which shows
            #        that the unread error output was what held it. (On the host PC the same thing happened at
            #        1:17 PM that day, and then Steam, inside the server, ended it for having stood still for
            #        more than 15 seconds. The stand-in has no Steam. So the add-on has to be in the game
            #        before Host is pressed: it is no rescue for a server that is stuck already.)
            $stuckOut = Join-Path $haDir 'stuck-out.txt'
            $stuckGame = Start-Tool $haTools.java (Get-HaHostArgs 'stuck' 40 $HA_START_HOSTING 60 1 $null $null) $stuckOut
            if (-not (Wait-ForFile (Join-Path $haDir 'stuck\hosting-1.txt') 30)) { Bad 'the stand-in game did not get as far as hosting' }
            Start-Sleep -Seconds 5
            Check (-not $stuckGame.HasExited) 'a stand-in game without the add-on is still stuck five seconds after it began to host'
            $code = Run-Tool $haTools.jcmd ("$($stuckGame.Id) JVMTI.agent_load `"$haLoose`"") (Join-Path $haDir 'jcmd.txt') 60
            Check ($code -eq 0 -and "$(Read-All (Join-Path $haDir 'jcmd.txt'))" -match 'return code: 0') ('jcmd loads the add-on into that game' + $(if ($code -ne 0) { ': ' + (Read-All (Join-Path $haDir 'jcmd.txt')) + (Read-All (Join-Path $haDir 'jcmd.txt.err')) } else { '' }))
            $gotGoing = $stuckGame.WaitForExit(30000)
            if (-not $gotGoing) { try { $stuckGame.Kill() } catch {} }
            $stuckGame.WaitForExit()
            Check ($gotGoing -and "$(Read-All $stuckOut)" -match 'RESULT 1 finished last=status@Done') 'and its stuck server is let go at once and finishes'
            $kept = Read-All (Join-Path $haDir 'stuck\coop-server-stderr.txt')
            Check ((Count-Text $kept '(2094) : Staging library folder not found') -eq 40 -and (Count-Text $kept 'WARNING: a line of start-up text') -ge 20) '  with every error message since the server''s start kept, the ones written before the add-on came too'

            Put-File $haOther ('public class ' + [IO.Path]::GetFileNameWithoutExtension($haOther) + ' { public static void main(String[] a) throws Exception { System.out.println("OTHER is running"); Thread.sleep(600000); } }')
            $otherOut = Join-Path $haDir 'other-out.txt'
            $haOtherJava = Start-Tool $haTools.java ('"' + $haOther + '"') $otherOut
            $leftGame = Start-Tool $haTools.java (Get-HaHostArgs 'left' 40 $HA_START_HOSTING 60 1 $null $null) (Join-Path $haDir 'left-out.txt')
            $until = (Get-Date).AddSeconds(60)
            do {
                Start-Sleep -Milliseconds 200
                $leftServer = ("" + (Read-All (Join-Path $haDir 'left\hosting-1.txt'))).Trim()
                $otherUp = "$(Read-All $otherOut)" -match 'OTHER is running'
            } while ((Get-Date) -lt $until -and -not ($leftServer -match '^\d+$' -and $otherUp))
            if ($leftServer -notmatch '^\d+$' -or -not $otherUp) { Bad 'the stand-in game or the other Java program did not get going, so the clean-up could not be tried' }
            else {
                Stop-HaPrograms
                Check ($leftGame.HasExited -and -not (Get-Process -Id ([int]$leftServer) -ErrorAction SilentlyContinue)) 'the clean-up stops a stand-in game of this test that is still open, and its server'
                Check (-not $haOtherJava.HasExited) '  and it leaves alone another Java program from the same Java kit that is no part of this test'
            }
        } catch {
            Bad "the host agent test stopped: $($_.Exception.Message) (line $($_.InvocationInfo.ScriptLineNumber))"
        } finally {
            foreach ($n in $haKeep.Keys) { [Environment]::SetEnvironmentVariable($n, $haKeep[$n]) }
            if ($haOtherJava) { try { $haOtherJava.Kill() } catch {}; try { [void]$haOtherJava.WaitForExit(5000) } catch {} }
            Stop-HaPrograms
            Remove-Item -LiteralPath $haLoose, $haOther -Force -ErrorAction SilentlyContinue
            Remove-Item -LiteralPath $haDir -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}
if ($fail) { Write-Host "$fail check(s) failed." -ForegroundColor Red; exit 1 }
Write-Host 'All checks passed.' -ForegroundColor Green
exit 0
