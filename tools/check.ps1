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
#      (hidden) and the shortcuts (minimised) start it. Those start-up wishes are meant for PowerShell's
#      console and must not reach the app window. Uses the preview screens, so nothing is changed.
#   7. -Helper: the app and the setup helper work together from start to finish. On a PC without Steam it
#      builds a pretend Steam library and a pretend user folder in a temporary folder, then runs: no game
#      found, Steam not ready, a missing game file, a missing setup file, the whole setup twice, and undo,
#      and checks every file the setup should have changed or put back. It runs the real setup helper, so
#      it refuses to run on a PC that has Steam (it is meant for GitHub's test PC).
#      -HelperShots <folder> also saves a picture of the screen each run ended on.
#   -EchoScreens also prints small copies of the pictures into the output as text (for reading a test
#   run's pictures from its log when the picture download isn't reachable).
param([string]$Screens = '', [switch]$Starts, [switch]$Helper, [string]$HelperShots = '', [switch]$EchoScreens)

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$fail = 0
function Good($m) { Write-Host "  ok    $m" -ForegroundColor Green }
function Bad($m)  { Write-Host "  FAIL  $m" -ForegroundColor Red; $script:fail++ }
function Note($m) { Write-Host "  info  $m" -ForegroundColor Gray }
function Check($ok, $m) { if ($ok) { Good $m } else { Bad $m } }
function Hash256($path) { return (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLower() }
function Read-All($path) { if (Test-Path -LiteralPath $path) { return [IO.File]::ReadAllText($path) }; return $null }
function Put-File($path, $text) {
    $dir = Split-Path $path -Parent
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    [IO.File]::WriteAllText($path, $text)
}

Write-Host "PowerShell $($PSVersionTable.PSVersion)"
foreach ($f in (Get-ChildItem -LiteralPath $root -Recurse -File | Where-Object { $_.Extension -in '.ps1', '.bat' -and $_.FullName -notmatch '\\\.git\\' })) {
    $rel = $f.FullName.Substring($root.Length + 1)
    $bytes = [IO.File]::ReadAllBytes($f.FullName)
    if ($bytes | Where-Object { $_ -gt 127 } | Select-Object -First 1) { Bad "$rel has non-ASCII characters" } else { Good "$rel is plain ASCII" }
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
$zip = [IO.Compression.ZipFile]::OpenRead((Join-Path $root 'download\RVFriends-Updater.zip'))
try {
    $e = $zip.Entries | Where-Object { $_.Name -eq 'RVFriends.bat' } | Select-Object -First 1
    if (-not $e) { Bad 'download\RVFriends-Updater.zip has no RVFriends.bat' }
    else {
        $ms = New-Object IO.MemoryStream; $st = $e.Open(); $st.CopyTo($ms); $st.Dispose()
        $same = [Convert]::ToBase64String($ms.ToArray()) -eq [Convert]::ToBase64String([IO.File]::ReadAllBytes((Join-Path $root 'RVFriends.bat')))
        if ($same) { Good 'the download zip holds the current RVFriends.bat' } else { Bad 'download\RVFriends-Updater.zip holds an older RVFriends.bat: rebuild the zip' }
    }
} finally { $zip.Dispose() }

# Our own add-ons are the only jar files allowed in here: other authors' jars never go in (their fixes are
# shipped as patches). ZombieBuddy approves a jar by its fingerprint, so one changed byte would bring its
# question back for every player. After rebuilding an add-on, put its new SHA-256 here.
$OUR_JARS = @{ 'installer\RVFriendsTBFreezeFix\42\media\java\RVFriendsTBFreezeFix.jar' = '31672740378d79d430cf9654deec7567d52dd1475a86b2ea84dec99b40bb5972' }
foreach ($f in (Get-ChildItem -LiteralPath $root -Recurse -File | Where-Object { $_.Extension -eq '.jar' -and $_.FullName -notmatch '\\\.git\\' })) {
    $rel = $f.FullName.Substring($root.Length + 1)
    if (-not $OUR_JARS.ContainsKey($rel)) { Bad "$rel is a jar that isn't one of ours: other authors' jars must not be in here" }
    elseif ((Hash256 $f.FullName) -ne $OUR_JARS[$rel]) { Bad "$rel has changed: its fingerprint isn't the one written in tools\check.ps1" }
    else { Good "$rel is our own add-on, byte for byte as tested" }
}
foreach ($k in @($OUR_JARS.Keys)) { if (-not (Test-Path -LiteralPath (Join-Path $root $k))) { Bad "$k is missing" } }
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

$ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$appFile = Join-Path $root 'gui\RVFriendsApp.ps1'
function Write-Pictures($folder) {
    Add-Type -AssemblyName System.Drawing
    $jpg = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' }
    $q = New-Object System.Drawing.Imaging.EncoderParameters(1)
    $q.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter([System.Drawing.Imaging.Encoder]::Quality, [long]82)
    foreach ($png in (Get-ChildItem -LiteralPath $folder -Filter *.png)) {
        $src = [System.Drawing.Image]::FromFile($png.FullName)
        $bmp = New-Object System.Drawing.Bitmap([int]($src.Width / 2), [int]($src.Height / 2))
        $g = [System.Drawing.Graphics]::FromImage($bmp); $g.InterpolationMode = 'HighQualityBicubic'
        $g.DrawImage($src, 0, 0, $bmp.Width, $bmp.Height); $g.Dispose(); $src.Dispose()
        $ms = New-Object IO.MemoryStream; $bmp.Save($ms, $jpg, $q); $bmp.Dispose()
        $b64 = [Convert]::ToBase64String($ms.ToArray())
        for ($i = 0; $i -lt $b64.Length; $i += 3000) { Write-Host ("@@IMG|{0}|{1}" -f $png.BaseName, $b64.Substring($i, [math]::Min(3000, $b64.Length - $i))) }
    }
}
if ($Screens) {
    foreach ($t in 'light', 'dark', 'contrast') {
        & $ps -NoProfile -ExecutionPolicy Bypass -File $appFile -Shot $Screens -Theme $t
        if ($LASTEXITCODE -eq 0) { Good "every screen draws ($t)" } else { Bad "drawing the screens failed ($t)" }
    }
    if ($EchoScreens) { Write-Pictures $Screens }
}

# ---------------------------------------------------------------- 6. the window shows however it is started
if ($Starts) {
    Add-Type -Namespace RVFTest -Name Win32 -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool IsIconic(IntPtr hWnd);
[DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
'@
    $startDir = Join-Path ([IO.Path]::GetTempPath()) ('rvf-start-' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
    $startMark = Split-Path $startDir -Leaf
    New-Item -ItemType Directory -Path (Join-Path $startDir 'copy') -Force | Out-Null
    Copy-Item -LiteralPath $appFile, (Join-Path $root 'gui\rvfriends.ico') -Destination (Join-Path $startDir 'copy')
    $startArgs = '-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + (Join-Path $startDir 'copy\RVFriendsApp.ps1') + '" -Demo ready'
    function Get-StartedApps { return @(Get-CimInstance Win32_Process -Filter "Name = 'powershell.exe'" | Where-Object { $_.CommandLine -like "*$startMark*" }) }
    # Starts the app's preview the given way, waits for a window titled "RV Friends...", and reports what
    # Windows says about it, plus anything the app noted about putting its window right.
    function Test-Start($how) {
        $env:RVF_BASE = (Join-Path $startDir 'base')
        $startLog = Join-Path $startDir 'base\app-log.txt'
        if (Test-Path -LiteralPath $startLog) { Remove-Item -LiteralPath $startLog -Force }
        if ($how -eq 'hidden') { Start-Process -FilePath $ps -ArgumentList $startArgs -WindowStyle Hidden -WorkingDirectory $startDir }
        else {
            $lnk = Join-Path $startDir 'RV Friends test.lnk'
            $sc = (New-Object -ComObject WScript.Shell).CreateShortcut($lnk)
            $sc.TargetPath = $ps; $sc.Arguments = $startArgs; $sc.WorkingDirectory = $startDir; $sc.WindowStyle = 7; $sc.Save()
            Start-Process -FilePath $lnk
        }
        $r = @{ Started = $false; Seen = $false; Minimized = $false; Front = $false; Log = '' }
        $until = (Get-Date).AddSeconds(60)
        while ((Get-Date) -lt $until) {
            Start-Sleep -Milliseconds 500
            $apps = Get-StartedApps
            if ($apps.Count -eq 0) { continue }
            $r.Started = $true
            $gp = Get-Process -Id $apps[0].ProcessId -ErrorAction SilentlyContinue
            if ($gp -and $gp.MainWindowHandle -ne [IntPtr]::Zero -and $gp.MainWindowTitle -like 'RV Friends*') {
                Start-Sleep -Milliseconds 2000      # let the window settle before judging it
                $gp.Refresh()
                $r.Seen = ($gp.MainWindowHandle -ne [IntPtr]::Zero)
                if ($r.Seen) { $r.Minimized = [RVFTest.Win32]::IsIconic($gp.MainWindowHandle); $r.Front = ([RVFTest.Win32]::GetForegroundWindow() -eq $gp.MainWindowHandle) }
                break
            }
        }
        foreach ($a in (Get-StartedApps)) { Stop-Process -Id $a.ProcessId -Force -ErrorAction SilentlyContinue }
        $env:RVF_BASE = $null
        Start-Sleep -Milliseconds 800
        $r.Log = ("" + (Read-All $startLog)).Trim()
        return $r
    }
    function Tell-Start($r) { return $(if (-not $r.Started) { 'the app did not start' } elseif (-not $r.Seen) { 'no window on screen' } elseif ($r.Minimized) { 'a minimised window' } else { 'a normal window' + $(if ($r.Front) { ', in front' } else { ', not in front' }) }) }
    foreach ($way in @(@{ how = 'hidden'; what = 'started hidden, the way the updater starts it' }, @{ how = 'shortcut'; what = 'started from a minimised shortcut, like the desktop shortcut' })) {
        $s = Test-Start $way.how
        Check ($s.Seen -and -not $s.Minimized) ($way.what + ': ' + (Tell-Start $s))
        if ($s.Log) { Note ("the app's own note about that start: " + $s.Log) } else { Note 'the app had nothing to put right for that start (its window opened normal and in front by itself)' }
    }
    Remove-Item -LiteralPath $startDir -Recurse -Force -ErrorAction SilentlyContinue
}

# ---------------------------------------------------------------- 7. the app and the setup helper, start to finish
if ($Helper) {
    $steamHere = [bool](@('HKCU:\Software\Valve\Steam', 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam', 'HKLM:\SOFTWARE\Valve\Steam') | Where-Object { Test-Path $_ })
    if ($steamHere -and $env:GITHUB_ACTIONS -ne 'true') {
        Bad '-Helper runs the real setup helper, so it is only for a PC without Steam (GitHub''s test PC). It was skipped on this PC.'
    } else {
        $ADDON = 'RVFriendsTBFreezeFix'
        $addonHash = $OUR_JARS["installer\$ADDON\42\media\java\$ADDON.jar"]
        $tmp = Join-Path ([IO.Path]::GetTempPath()) ('rvf-test-' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
        $fakeHome = Join-Path $tmp 'home'                                   # stands in for the player's user folder
        $fakeLib  = Join-Path $tmp 'lib'                                    # a pretend Steam library
        $fakeGame = Join-Path $fakeLib 'steamapps\common\ProjectZomboid'
        $fakeWs   = Join-Path $fakeLib 'steamapps\workshop\content\108600'
        $bareGame = Join-Path $tmp 'game'                                   # a game folder with no library around it
        New-Item -ItemType Directory -Path $tmp, $fakeHome, $fakeGame, $fakeWs, $bareGame -Force | Out-Null
        function Put-Zip($path, $entryName, $text) {
            $dir = Split-Path $path -Parent
            if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
            $zfs = [IO.File]::Create($path)
            try {
                $za = New-Object IO.Compression.ZipArchive($zfs, [IO.Compression.ZipArchiveMode]::Create)
                try { $zw = New-Object IO.StreamWriter(($za.CreateEntry($entryName)).Open()); $zw.Write($text); $zw.Dispose() } finally { $za.Dispose() }
            } finally { $zfs.Dispose() }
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
            # On GitHub's test PC the app first downloads this branch the way a player's app would; elsewhere
            # it uses a copy of this folder.
            $branch = $(if ($env:GITHUB_HEAD_REF) { $env:GITHUB_HEAD_REF } elseif ($env:GITHUB_REF_NAME) { $env:GITHUB_REF_NAME } else { '' })
            if ($branch) { $env:RVF_BRANCH = $branch; Write-Host "        downloading branch $branch like a player would" }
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
                $got = ("" + (Read-All (Join-Path $tmp 'app\version.txt'))).Trim()
                Check ($got -eq $ver) "the app downloaded and unpacked version $ver from GitHub (found '$got')"
            }
            Expect-Line $res 1 "run1|We couldn't find Project Zomboid|game-folder|*" 'no game on the PC: the app asks for the game folder'
            Expect-Line $res 2 "run2|Steam isn't ready yet|steam||Steam wasn't found on this PC*" 'no Steam on the PC: the app says Steam isn''t ready, and why'
            Check ($res.Details -like "*Installed Trevor's $ADDON mod*") 'the add-on is installed on the first run'

            # ---- pretend Steam downloads: ZombieBuddy, True Ballistics (not ours) with a stale backup, Interface (not the version our patch is for)
            [IO.File]::WriteAllText((Join-Path $fakeGame 'ProjectZomboid64.exe'), 'not a real game')
            $zbJar = Join-Path $fakeWs '3619862853\mods\ZombieBuddy\libs\ZombieBuddy.jar'
            Put-Zip $zbJar 'zb/Standin.class' 'stand-in for ZombieBuddy.jar'
            Put-File (Join-Path $fakeWs '3619862853\mods\ZombieBuddy\libs\zbNative.dll') 'stand-in for zbNative.dll'
            Put-File (Join-Path $fakeWs '3619862853\mods\ZombieBuddy\42\mod.info') "name=ZombieBuddy stand-in`r`nid=ZombieBuddy`r`n"
            $tbJar = Join-Path $fakeWs '3838190887\mods\ViewpointTrueBallistics\42\media\java\ViewpointTrueBallistics.jar'
            Put-Zip $tbJar 'vtb/aiming/CrosshairOverride.class' 'stand-in for the author''s own class'
            Put-File (Join-Path $fakeWs '3838190887\mods\ViewpointTrueBallistics\42\mod.info') "name=True Ballistics stand-in`r`nid=ViewpointTrueBallistics`r`njavaJarFile=media/java/ViewpointTrueBallistics.jar`r`n"
            Put-File ($tbJar + '.pre-rvfriends-backup') 'a backup left behind by an older setup'
            $tbHash = Hash256 $tbJar
            $uiJar = Join-Path $fakeWs '3812616893\mods\ViewpointUI\42\media\java\client\ViewpointUI.jar'
            Put-Zip $uiJar 'vpui/Standin.class' 'stand-in for a newer Interface'
            Put-File (Join-Path $fakeWs '3812616893\mods\ViewpointUI\42\mod.info') "name=Interface stand-in`r`nid=ViewpointUI`r`njavaJarFile=media/java/client/ViewpointUI.jar`r`n"
            $uiHash = Hash256 $uiJar

            # ---- a game file is missing: a real problem, shown with what to do
            $res = Invoke-App 'nogamefile' 'setup' $fakeGame; $all += $res.Details
            Expect-Line $res 1 'run1|Something went wrong|*|A game file is missing (ProjectZomboid64.json). In Steam,*' 'a missing game file: the app shows the problem and how to fix it'

            # ---- a file of the setup itself is missing: Try again downloads a fresh copy
            $listFile = Join-Path $tmp 'app\installer\playset-mods.txt'
            Move-Item -LiteralPath $listFile -Destination ($listFile + '.away')
            $res = Invoke-App 'nosetupfile' 'setup' $fakeGame; $all += $res.Details
            Move-Item -LiteralPath ($listFile + '.away') -Destination $listFile
            Expect-Line $res 1 'run1|Something went wrong|redownload|A part of the setup is missing (playset-mods.txt). Press Try again*' 'a missing setup file: the app offers a fresh download'

            # ---- the whole setup, twice
            $jsonFile = Join-Path $fakeGame 'ProjectZomboid64.json'
            $jsonBefore = "{`r`n    `"mainClass`": `"zombie/gameStates/MainScreenState`",`r`n    `"classpath`": [ `".`", `"projectzomboid.jar`" ],`r`n    `"vmArgs`": [`r`n        `"-Djava.awt.headless=true`",`r`n        `"-Xmx3072m`",`r`n        `"-Dzomboid.steam=1`"`r`n    ]`r`n}`r`n"
            Put-File $jsonFile $jsonBefore
            $batFile = Join-Path $fakeGame 'ProjectZomboid64.bat'
            $batBefore = "@setlocal`r`n@cd /d `"%~dp0`"`r`n.\jre64\bin\java.exe -cp projectzomboid.jar zombie.gameStates.MainScreenState %1 %2`r`n"
            Put-File $batFile $batBefore
            $res = Invoke-App 'setup' 'setup,setup' $fakeGame; $all += $res.Details
            Expect-Line $res 1 "run1|Steam isn't ready yet|steam||*" 'the whole setup runs (it ends on "Steam isn''t ready yet", as it must without Steam)'
            Expect-Line $res 2 "run2|Steam isn't ready yet|steam||*" 'a second setup runs the same way'

            $zmods = Join-Path $fakeHome 'Zomboid\mods'
            $addonJar = Join-Path $zmods "$ADDON\42\media\java\$ADDON.jar"
            Check ((Test-Path -LiteralPath $addonJar) -and (Hash256 $addonJar) -eq $addonHash) 'the add-on is in Zomboid\mods, byte for byte'
            Check ((Test-Path -LiteralPath (Join-Path $zmods "$ADDON\42\mod.info")) -and (Test-Path -LiteralPath (Join-Path $zmods 'RVFriendsFixes\42\mod.info'))) 'both of our mods have their mod.info'
            Check ((Test-Path -LiteralPath (Join-Path $zmods "$ADDON\common")) -and (Test-Path -LiteralPath (Join-Path $zmods 'RVFriendsFixes\common'))) 'both of our mods have their (empty) common folder'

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
            Check (@($am | Where-Object { $_.jar_hash -eq $uiHash }).Count -eq 1) 'Interface''s file is approved too'
            Check (@($am | Where-Object { $_.id -eq 'SomeEarlierMod' -and $_.decision -eq $true -and "$($_.workshop_id)" -eq '1234567890' }).Count -eq 1) 'an approval the player already had is kept'
            Check ($am.Count -eq 4) "the second run added nothing twice ($($am.Count) approvals, 4 expected)"
            Check ((Read-All ($apprFile + '.pre-rvfriends-backup')) -eq $apprBefore) 'the earlier approvals are backed up'

            Check ((Hash256 $tbJar) -eq $tbHash) 'a True Ballistics file that isn''t our old fix was left exactly as it was'
            Check (-not (Test-Path -LiteralPath ($tbJar + '.pre-rvfriends-backup'))) 'the stale True Ballistics backup was cleared away'
            Check ((Hash256 $uiJar) -eq $uiHash) 'an Interface file our patch wasn''t made for was left exactly as it was'

            Check ((Test-Path -LiteralPath (Join-Path $fakeGame 'ZombieBuddy.jar')) -and (Hash256 (Join-Path $fakeGame 'ZombieBuddy.jar')) -eq (Hash256 $zbJar) -and (Test-Path -LiteralPath (Join-Path $fakeGame 'zbNative.dll'))) 'ZombieBuddy''s two files are in the game folder'
            $cfgNow = $null; try { $cfgNow = (Read-All $jsonFile) | ConvertFrom-Json } catch {}
            Check ($cfgNow -and @($cfgNow.vmArgs)[0] -eq '-agentlib:zbNative') 'the Play button starts ZombieBuddy (ProjectZomboid64.json)'
            Check ((Read-All ($jsonFile + '.pre-rvfriends-backup')) -eq $jsonBefore) 'the game''s launch file is backed up'
            Check (("" + (Read-All $batFile)) -like '*zbNative*') 'Alternate Launch starts ZombieBuddy (ProjectZomboid64.bat)'
            $propsFile = Join-Path $fakeHome 'Zomboid\viewpoint-live.properties'; $optsFile = Join-Path $fakeHome 'Zomboid\Lua\ModOptions.ini'
            Check (("" + (Read-All $propsFile)) -like '*inventory.screen=false*' -and ("" + (Read-All $optsFile)) -like '*combobox|VPInterface|interactStyle|3*') 'the Viewpoint and Interface settings are set'

            $second = @($res.Details -split '==== run 2')[-1]
            Check ($second -like "*$ADDON mod already up to date*" -and $second -like '*were already approved*' -and $second -like '*Main-menu Mods list already has all*') 'the second run found everything already done'

            # ---- undo
            $res = Invoke-App 'undo' 'undo' $fakeGame; $all += $res.Details
            Expect-Line $res 1 'run1|Everything was put back|*' 'undo ends on "Everything was put back"'
            Check (-not (Test-Path -LiteralPath (Join-Path $zmods $ADDON)) -and -not (Test-Path -LiteralPath (Join-Path $zmods 'RVFriendsFixes')) -and @(Get-ChildItem -LiteralPath $zmods -Filter '*.rvfriends-created').Count -eq 0) 'undo removed both of our mods'
            Check ((Read-All $modsFile) -eq $modsBefore -and -not (Test-Path -LiteralPath ($modsFile + '.pre-rvfriends-backup'))) 'undo put the earlier main-menu mod list back'
            Check ((Read-All $apprFile) -eq $apprBefore -and -not (Test-Path -LiteralPath ($apprFile + '.pre-rvfriends-backup'))) 'undo put the earlier ZombieBuddy approvals back'
            Check ((Read-All $jsonFile) -eq $jsonBefore -and (Read-All $batFile) -eq $batBefore) 'undo put the game''s two launch files back'
            Check (-not (Test-Path -LiteralPath $propsFile) -and -not (Test-Path -LiteralPath $optsFile)) 'undo removed the settings files the setup had created'
            Check ((Hash256 $tbJar) -eq $tbHash -and (Hash256 $uiJar) -eq $uiHash) 'undo left True Ballistics and Interface alone'

            Check ($all -notmatch 'Unexpected error|App error') 'no unexpected error in any run'
            if ($HelperShots -and $EchoScreens -and (Test-Path -LiteralPath $HelperShots)) { Write-Pictures $HelperShots }
        } finally {
            foreach ($n in $keep.Keys) { [Environment]::SetEnvironmentVariable($n, $keep[$n]) }
        }
    }
}
if ($fail) { Write-Host "$fail check(s) failed." -ForegroundColor Red; exit 1 }
Write-Host 'All checks passed.' -ForegroundColor Green
exit 0
