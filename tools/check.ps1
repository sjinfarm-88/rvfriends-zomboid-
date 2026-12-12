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
#  10. -HostStart: the Host a game button of the PC that hosts the server. On a PC without Steam it builds
#      a stand-in game and a stand-in Steam (two small programs that write down how they were started;
#      the stand-in Steam also keeps Steam's notes in the registry the way the real one does) and presses
#      the button by its name: a player's PC has no such button; on the host PC, with someone logged in
#      to Steam, it starts the game in the game folder with JDK_JAVA_OPTIONS set for that one process
#      (and a program that the game starts sees it too); it is switched off while the game is open; with
#      Steam open but nobody logged in the app waits, then asks, and starts only when told; with Steam
#      closed it opens Steam first, doesn't take what a Steam closed by force left behind for a login,
#      and starts the game by itself once someone is logged in; and without Steam's program, or without
#      ZombieBuddy's files in the game folder, it explains instead of starting anything. It writes
#      stand-in notes into Steam's corner of the registry (and removes them), so it refuses to run on a
#      PC that has Steam.
#  11. -HostAgent: the small Java add-on that the Host a game button gives the game
#      (gui\RVFriendsHostAgent.jar, source in hostagent\). The game starts its server as a second
#      program and reads what that says, but never its error messages; Windows holds 4120 unread bytes of
#      those, and a server that has written that much stops for good (the Host screen stays on
#      "Downloaded X of Y"). With a Java kit (JAVA_HOME) this builds a stand-in game and a stand-in
#      server that talk the way the real ones do, and checks: without the add-on the server stops, and
#      exactly where the arithmetic says; with it (the jar in here, and one built fresh from the source)
#      the server gets through, twice in one game; the server itself, which is given the same variable,
#      leaves the add-on idle; every error message is kept in a file next to coop-console.txt; and a game
#      that is already stuck gets going when the add-on is loaded into it while it runs.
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
$OUR_JARS = @{
    'installer\RVFriendsTBFreezeFix\42\media\java\RVFriendsTBFreezeFix.jar' = '31672740378d79d430cf9654deec7567d52dd1475a86b2ea84dec99b40bb5972'
    'gui\RVFriendsHostAgent.jar' = 'ceb92de7d36a65b6efbfaaf858952d088b4912d3dacc654027c9c32621c09558'      # the host PC's add-on, see 11
}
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
    foreach ($t in 'light', 'dark', 'contrast') {
        & $ps -NoProfile -ExecutionPolicy Bypass -File $appFile -Shot $Screens -Theme $t
        if ($LASTEXITCODE -eq 0) { Good "every screen draws ($t)" } else { Bad "drawing the screens failed ($t)" }
    }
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
        foreach ($proc in (Get-MarkedApps $mark)) { Stop-Process -Id $proc.ProcessId -Force -ErrorAction SilentlyContinue }
        Start-Sleep -Milliseconds 800
    }
    # Waits until the app has a window of its own (not its console) with the given title, lets it settle,
    # and reports what Windows says about that window.
    function Wait-AppWindow($mark, $titleLike, $seconds) {
        $found = @{ Started = $false; Seen = $false; Minimized = $false; Front = $false; Title = ''; ProcId = 0; Handle = [long]0 }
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
        return $found
    }
    function Tell-Window($found) {
        if (-not $found.Started) { return 'the app did not start' }
        if (-not $found.Seen) { return 'that window never showed' + $(if ($found.Title) { " (the app's window said: '$($found.Title)')" } else { ' (the app had no window at all)' }) }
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
                $second = Start-Process -FilePath $useLnk -PassThru
                if ($second) { $null = $second.Handle; [void]$second.WaitForExit(40000) } else { Start-Sleep -Seconds 15 }
                Start-Sleep -Milliseconds 700
                $appIds = @(Get-MarkedApps $fsMark | ForEach-Object { [int]$_.ProcessId })
                $stillThere = @(Get-ScreenWindows | Where-Object { $_.Handle -eq $first.Handle -and $_.Title -like 'RV Friends - Welcome*' })
                Check ($appIds.Count -eq 1 -and $appIds[0] -eq $first.ProcId -and $stillThere.Count -eq 1) "the shortcut pressed while the app is open: the second copy closed itself and the first window stayed ($($appIds.Count) running)"
                $leftOver = @(Get-NewConsoles $thereBefore)
                if ($leftOver.Count -gt 0) { Bad ('that second start left behind ' + (Tell-Consoles $leftOver)) }

                # ---- closing the window ends the app
                Check (Close-App $first.ProcId) 'closing the window ends the app (nothing keeps running afterwards)'
                Stop-MarkedApps $fsMark

                # ---- the next day: the player uses the shortcut
                $fsLog = Join-Path $fsBase 'app-log.txt'
                if (Test-Path -LiteralPath $fsLog) { Remove-Item -LiteralPath $fsLog -Force }
                $thereBefore = @(Get-ScreenWindows | ForEach-Object { $_.Handle })
                Start-Process -FilePath $useLnk
                $next = Wait-AppWindow $fsMark 'RV Friends - Welcome*' 90
                Check ($next.Seen -and -not $next.Minimized) ('the app started from its own shortcut: ' + (Tell-Window $next))
                $leftOver = @(Get-NewConsoles $thereBefore)
                if ($leftOver.Count -eq 0) { Good 'started from its shortcut, only the app window shows: no console window on screen or in the taskbar' }
                else { Bad ('the shortcut start left behind ' + (Tell-Consoles $leftOver)) }
                $appNote = ("" + (Read-All $fsLog)).Trim()
                if ($appNote) { Note ("the app's own notes about that start: " + $appNote) }
                Save-Screen 'firststart-2-shortcut'
                if ($next.Seen) { [void](Close-App $next.ProcId) }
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
                Start-Process -FilePath $useLnk
                $older = Wait-AppWindow $fsMark 'RV Friends - Welcome*' 90
                if (-not $older.Seen) { Bad ('the older app copy started from the shortcut: ' + (Tell-Window $older)) }
                else {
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
                    Check ((Test-Path -LiteralPath $ownLnk) -and (Read-Lnk $ownLnk).Args -like '* -Continue' -and $appNote -notlike '*through the shortcut*') 'the restart went through the app''s own shortcut (so the taskbar shows the app''s icon)'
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

# ---------------------------------------------------------------- 10. Host a game (the host PC's button)
if ($HostStart) {
    $valveKey  = 'HKCU:\Software\Valve'
    $steamKey  = 'HKCU:\Software\Valve\Steam'
    $activeKey = 'HKCU:\Software\Valve\Steam\ActiveProcess'
    $hsBusy = @(Get-Process -Name 'steam', 'ProjectZomboid64' -ErrorAction SilentlyContinue)
    if ((Test-Path $steamKey) -or $hsBusy.Count -gt 0) {
        Bad '-HostStart starts a stand-in Steam and a stand-in game and writes stand-in notes into Steam''s corner of the registry, so it is only for a PC without Steam (GitHub''s test PC). It was skipped on this PC.'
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
        $WANT_OPTIONS = '-agentlib:zbNative=policy=deny-new'
        $hsArgs = '-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + (Join-Path $hsDir 'copy\RVFriendsApp.ps1') + '"'
        $hsKeep = @{}
        foreach ($n in 'USERPROFILE', 'RVF_BASE', 'RVF_BRANCH') { $hsKeep[$n] = [Environment]::GetEnvironmentVariable($n) }
        # The stand-in game: writes down the variable it was given, its folder and its arguments, starts one
        # more program the way the real game starts its server (which writes down what IT was given), and
        # then stays open until told to stop, like a game that is running.
        $gameSource = @'
using System;
using System.IO;
using System.Collections;
using System.Diagnostics;
using System.Threading;
public static class StandInGame {
    static string Told() {
        string name = "";
        foreach (DictionaryEntry e in Environment.GetEnvironmentVariables()) {
            if (string.Equals((string)e.Key, "JDK_JAVA_OPTIONS", StringComparison.OrdinalIgnoreCase)) name = (string)e.Key;
        }
        return "name=" + name + "\r\nvalue=" + Environment.GetEnvironmentVariable("JDK_JAVA_OPTIONS") + "\r\nfolder=" + Environment.CurrentDirectory +
               "\r\npolicy=" + Environment.GetEnvironmentVariable("PSExecutionPolicyPreference") + "\r\n";
    }
    public static int Main(string[] args) {
        string dir = AppDomain.CurrentDomain.BaseDirectory;
        if (args.Length > 0 && args[0] == "server") { File.WriteAllText(Path.Combine(dir, "stand-in-server.txt"), Told()); return 0; }
        File.WriteAllText(Path.Combine(dir, "stand-in-game.txt"), Told() + "args=" + string.Join(" ", args) + "\r\n");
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
        function Read-Note($path) {
            $note = @{}
            foreach ($noteLine in @(("" + (Read-All $path)) -split "\r?\n")) { $at = $noteLine.IndexOf('='); if ($at -gt 0) { $note[$noteLine.Substring(0, $at)] = $noteLine.Substring($at + 1) } }
            return $note
        }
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
        # What the stand-in game wrote down must be exactly what the real game needs.
        function Check-GameStart($when) {
            if (-not (Wait-File $gameNote 30)) { Bad "${when}: the game was not started (the stand-in game left no note)"; return }
            $told = Read-Note $gameNote
            Check ($told.name -ceq 'JDK_JAVA_OPTIONS' -and $told.value -ceq $WANT_OPTIONS) "${when}: the game was started with JDK_JAVA_OPTIONS=$WANT_OPTIONS (it got: $($told.name)=$($told.value))"
            Check (Same-Folder $told.folder $hsGame) "${when}: it was started in the game folder (it was in: $($told.folder))"
            Check ("$($told.args)" -eq '' -and "$($told.policy)" -eq '') "${when}: with no arguments, and without PowerShell's own start-up note"
            if (Wait-File $serverNote 30) {
                $toldServer = Read-Note $serverNote
                Check ($toldServer.value -ceq $WANT_OPTIONS) "${when}: a program started by the game, the way the game starts its server, sees the variable too (it got: $($toldServer.value))"
            } else { Bad "${when}: the stand-in game's own child program left no note" }
            Check (-not [Environment]::GetEnvironmentVariable('JDK_JAVA_OPTIONS', 'User') -and -not [Environment]::GetEnvironmentVariable('JDK_JAVA_OPTIONS', 'Machine')) "${when}: the variable was set for that one game only, not for the rest of the PC"
        }
        try {
            New-Item -ItemType Directory -Path (Join-Path $hsDir 'copy'), $hsBase, $hsHome, $hsGame, (Join-Path $hsDir 'No Steam Here') -Force | Out-Null
            Copy-Item -LiteralPath $appFile, (Join-Path $root 'gui\rvfriends.ico') -Destination (Join-Path $hsDir 'copy')
            Add-Type -TypeDefinition $gameSource -OutputAssembly (Join-Path $hsGame 'ProjectZomboid64.exe') -OutputType WindowsApplication
            Add-Type -TypeDefinition $steamSource -OutputAssembly (Join-Path $hsSteam 'steam.exe') -OutputType WindowsApplication
            Put-File (Join-Path $hsGame 'ZombieBuddy.jar') 'stand-in for ZombieBuddy.jar'
            Put-File (Join-Path $hsGame 'zbNative.dll') 'stand-in for zbNative.dll'
            # The app was set up here before (so it offers Play), knows the game folder, and can't reach GitHub
            # (a branch that doesn't exist), so it opens on "Couldn't check for updates" without running a setup.
            Put-File (Join-Path $hsBase 'installed.txt') $ver
            Put-File (Join-Path $hsBase 'settings.json') (@{ zoom = 1.0; gameDir = $hsGame; desktopLink = $true } | ConvertTo-Json)
            $env:RVF_BASE = $hsBase; $env:USERPROFILE = $hsHome; $env:RVF_BRANCH = 'no-such-branch-for-the-host-test'
            New-Item -Path $steamKey -Force | Out-Null
            Set-ItemProperty -Path $steamKey -Name 'SteamPath' -Value $hsSteam
            $offline = "RV Friends - Couldn't check for updates*"
            $hosting = 'RV Friends - Starting Project Zomboid for hosting*'

            # ---- a player's PC: no Host a game button
            $win = Start-HostApp $offline
            if (-not $win.Seen) { Bad ('a player''s PC: the app should open on "Couldn''t check for updates": ' + (Tell-Window $win)) }
            else { Check ((Has-Button $win.Handle 'Play' $true) -and (Has-Button $win.Handle 'Try again' $true) -and @(Get-Buttons $win.Handle | Where-Object { $_.Name -like '*Host*' }).Count -eq 0) 'a player''s PC (no server settings file): Play and Try again, and no Host a game button' }
            Stop-MarkedApps $hsMark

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
                Check (Press-Button $win.Handle 'Host a game') 'Host a game can be pressed by its name, without the mouse'
                $after = Wait-AppWindow $hsMark $hosting 40
                Check ($after.Seen) ('Steam shows someone logged in, so the app starts the game at once and says so: ' + (Tell-Window $after))
                Check-GameStart 'Host a game, Steam open'
                Check (@(Get-StandIns | Where-Object { $_.ProcessName -eq 'steam' }).Count -eq 1) 'Steam was already open, so the app did not start it again'
                if ($after.Seen) { Show-Uia 'the "Starting Project Zomboid for hosting" screen' (Test-Uia $after.Handle); Save-Screen 'host-2-starting' }
                Check (("" + (Read-All (Join-Path $hsBase 'app-log.txt'))) -like '*host: started the game for hosting*') 'the app noted the start in its log'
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
                    Check ((Has-Button $win.Handle 'The game is running' $false) -and (Has-Button $win.Handle 'Host a game' $false) -and $said.Count -ge 1) 'while the game is open: Play reads "The game is running", Host a game is switched off, and the screen says to quit the game first'
                    Check (-not (Press-Button $win.Handle 'Host a game')) 'and Host a game can''t be pressed then'
                    Stop-StandIn 'ProjectZomboid64' $hsGame
                    $back = $false
                    foreach ($try in 1..20) { Start-Sleep -Milliseconds 700; if ((Has-Button $win.Handle 'Play' $true) -and (Has-Button $win.Handle 'Host a game' $true)) { $back = $true; break } }
                    Check $back 'when the game is closed, Play and Host a game come back by themselves'
                }
            }
            Reset-HostCase

            # ---- Steam is open but nobody is logged in: the app waits, then asks, and never starts on a guess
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
                    Check-GameStart 'Start the game, on the word of the person at the PC'
                }
            }
            Reset-HostCase

            # ---- Steam is closed, and was closed by force the last time (its old notes are still there): the app
            #      opens Steam, doesn't take the old notes for a login, and starts the game once someone is logged in
            $oldSteam = @(Get-StandIns | Where-Object { $_.ProcessName -eq 'steam' } | ForEach-Object { $_.Id })
            Stop-StandIn 'steam' $hsSteam
            Remove-Item -LiteralPath $steamNote, $steamLogin, (Join-Path $hsSteam 'login-now.txt'), (Join-Path $hsSteam 'never-login.txt') -Force -ErrorAction SilentlyContinue
            if (-not (Test-Path $activeKey)) { New-Item -Path $activeKey -Force | Out-Null }
            Set-ItemProperty -Path $activeKey -Name 'pid' -Value $(if ($oldSteam.Count -gt 0) { [int]$oldSteam[0] } else { 4 }) -Type DWord
            Set-ItemProperty -Path $activeKey -Name 'ActiveUser' -Value 9999 -Type DWord
            $win = Start-HostApp $offline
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
                Check-GameStart 'Host a game, Steam closed at first'
                if ((Test-Path -LiteralPath $gameNote) -and (Test-Path -LiteralPath $steamLogin)) {
                    Check ((Get-Item -LiteralPath $gameNote).LastWriteTimeUtc -gt (Get-Item -LiteralPath $steamLogin).LastWriteTimeUtc) 'and the game was started after Steam showed the login, not before'
                } else { Bad 'the stand-in Steam never showed a login, or the game was never started' }
            }
            Reset-HostCase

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
                }
            }
            Reset-HostCase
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
                    Check ((Press-Button $trouble.Handle 'Back') -and (Wait-AppWindow $hsMark $offline 20).Seen) 'Back returns to the screen with Play and Host a game'
                }
            }
        } catch {
            Bad "the Host a game test stopped: $($_.Exception.Message) (line $($_.InvocationInfo.ScriptLineNumber))"
        } finally {
            Stop-MarkedApps $hsMark
            Get-StandIns | Stop-Process -Force -ErrorAction SilentlyContinue
            Start-Sleep -Milliseconds 500
            # Only what this test put in the registry (the key wasn't there before; see the check at the top).
            Remove-Item -Path $(if ($hadValve) { $steamKey } else { $valveKey }) -Recurse -Force -ErrorAction SilentlyContinue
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
        $fakeLib  = Join-Path $tmp 'Program Files (x86)\Steam'              # a pretend Steam library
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
# ---------------------------------------------------------------- 11. the host agent (reads the hosted server's error messages)
if ($HostAgent) {
    $haJdk = "$env:JAVA_HOME"
    $haTools = @{}
    foreach ($n in 'java', 'javac', 'jar', 'jcmd') { $haTools[$n] = $(if ($haJdk) { Join-Path $haJdk "bin\$n.exe" } else { '' }) }
    if (-not $haJdk -or @($haTools.Values | Where-Object { -not (Test-Path -LiteralPath $_) }).Count -gt 0) {
        Bad '-HostAgent needs a Java development kit: JAVA_HOME must name a folder that has bin\java, javac, jar and jcmd. It was skipped.'
    } else {
        # A space in the folder's name, like the user folder of someone called "John Smith".
        $haDir = Join-Path ([IO.Path]::GetTempPath()) ('rvf agent ' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
        $haBuilt = Join-Path $haDir 'built'; $haStand = Join-Path $haDir 'stand-in'
        New-Item -ItemType Directory -Path $haDir, (Join-Path $haBuilt 'classes'), $haStand -Force | Out-Null
        $haSource = Join-Path $root 'hostagent'
        $haShipped = Join-Path $root 'gui\RVFriendsHostAgent.jar'
        $haFresh = Join-Path $haBuilt 'RVFriendsHostAgent.jar'
        $haLoose = Join-Path $env:PUBLIC ('rvf-agent-' + [Guid]::NewGuid().ToString('N').Substring(0, 8) + '.jar')     # a path without a space, for jcmd
        $haKeep = @{}
        foreach ($n in '_JAVA_OPTIONS', 'JAVA_TOOL_OPTIONS', 'JDK_JAVA_OPTIONS') { $haKeep[$n] = [Environment]::GetEnvironmentVariable($n) }
        # What a program says goes into files, never through a pipe that this script would have to read in
        # time (that is the very fault under test). Returns the exit code, or -999 when it had to be stopped.
        function Start-HaTool($exe, $argLine, $outFile) {
            $toolProc = Start-Process -FilePath $exe -ArgumentList $argLine -RedirectStandardOutput $outFile -RedirectStandardError ($outFile + '.err') -PassThru -WindowStyle Hidden
            $null = $toolProc.Handle
            return $toolProc
        }
        function Run-HaTool($exe, $argLine, $outFile, $waitSec) {
            $toolProc = Start-HaTool $exe $argLine $outFile
            if (-not $toolProc.WaitForExit($waitSec * 1000)) { try { $toolProc.Kill() } catch {}; return -999 }
            return $toolProc.ExitCode
        }
        # Hosts with the stand-in game. $agentJar: the add-on to give it the way the Host a game button does
        # (the _JAVA_OPTIONS variable, which the server it starts gets too), or nothing.
        function Get-HaHostArgs($runName, $downloads, $startBytes, $waitSec, $times) {
            $cache = Join-Path $haDir $runName
            New-Item -ItemType Directory -Path $cache -Force | Out-Null
            return ('-cp "' + $haStand + '" "-Dstandin.cachedir=' + $cache + '" standin.StandInHost ' + "$downloads $startBytes $waitSec $times")
        }
        function Run-HaHost($runName, $downloads, $startBytes, $waitSec, $times, $agentJar) {
            $outFile = Join-Path $haDir ($runName + '-out.txt')
            if ($agentJar) { $env:_JAVA_OPTIONS = '-javaagent:"' + $agentJar + '"' } else { Remove-Item Env:\_JAVA_OPTIONS -ErrorAction SilentlyContinue }
            try { $code = Run-HaTool $haTools.java (Get-HaHostArgs $runName $downloads $startBytes $waitSec $times) $outFile (($waitSec + 5) * $times + 60) }
            finally { Remove-Item Env:\_JAVA_OPTIONS -ErrorAction SilentlyContinue }
            return ("exit=$code`n" + (Read-All $outFile))
        }
        function Count-Text($hay, $needle) { if (-not $hay) { return 0 }; return ([regex]::Matches($hay, [regex]::Escape($needle))).Count }
        try {
            foreach ($n in $haKeep.Keys) { [Environment]::SetEnvironmentVariable($n, $null) }
            Write-Host '11. The host agent: the hosted server must not stop on its own unread error messages'
            Note ('Java kit: ' + $haJdk)

            # --- build: the add-on from its source, and the stand-ins
            $code = Run-HaTool $haTools.javac ('--release 17 -Xlint:all -d "' + (Join-Path $haBuilt 'classes') + '" "' + (Join-Path $haSource 'src\rvfriends\hostagent\HostAgent.java') + '"') (Join-Path $haDir 'javac-agent.txt') 180
            $said = ("" + (Read-All (Join-Path $haDir 'javac-agent.txt')) + (Read-All (Join-Path $haDir 'javac-agent.txt.err'))).Trim()
            Check ($code -eq 0 -and $said -notmatch 'warning') ('the add-on compiles from its source (hostagent\src) with no warning' + $(if ($said) { ': ' + $said } else { '' }))
            $code = Run-HaTool $haTools.jar ('--create --file "' + $haFresh + '" --manifest "' + (Join-Path $haSource 'MANIFEST.MF') + '" -C "' + (Join-Path $haBuilt 'classes') + '" .') (Join-Path $haDir 'jar.txt') 120
            Check ($code -eq 0 -and (Test-Path -LiteralPath $haFresh)) 'a fresh jar was built from that source'
            $standFiles = @(Get-ChildItem -LiteralPath (Join-Path $haSource 'stand-in') -Recurse -Filter '*.java' | ForEach-Object { '"' + $_.FullName + '"' })
            $code = Run-HaTool $haTools.javac ('--release 17 -d "' + $haStand + '" ' + ($standFiles -join ' ')) (Join-Path $haDir 'javac-stand-in.txt') 180
            Check ($code -eq 0) ('the stand-in game and server compile' + $(if ($code -ne 0) { ': ' + (Read-All (Join-Path $haDir 'javac-stand-in.txt.err')) } else { '' }))

            # --- 1. without the add-on the server stops, and where the arithmetic says.
            # The pipe holds 4120 bytes. Each download writes two lines of 82 bytes to it. With 1500 bytes of
            # start-up text, 15 whole downloads fit (1500 + 30 x 82 = 3960) and so does the first line of the
            # 16th (4042), but not its second (4124): the server stops inside its 16th download, as on the
            # host PC since the game update of Nov 12. With 520 bytes it is the 22nd (520 + 43 x 82 = 4046).
            $plain = Run-HaHost 'plain' 40 1500 8 1 $null
            $stoppedAt = $(if ($plain -match 'RESULT 1 stuck last=status@Downloaded (\d+) of 40') { [int]$Matches[1] } else { -1 })
            Check ($stoppedAt -eq 15) "without the add-on the stand-in server stops for good after 15 downloads, inside its 16th (1500 bytes of start-up text): got $stoppedAt"
            if ($stoppedAt -ne 15) { Note ($plain -replace "`r?`n", ' | ') }
            $plain2 = Run-HaHost 'plain2' 40 520 8 1 $null
            $stoppedAt2 = $(if ($plain2 -match 'RESULT 1 stuck last=status@Downloaded (\d+) of 40') { [int]$Matches[1] } else { -1 })
            Check ($stoppedAt2 -eq 21) "with less start-up text (520 bytes) it stops after 21 downloads, inside its 22nd: got $stoppedAt2"
            Check ($plain -match 'GAME agent-threads=0') 'no add-on runs in that game'
            if ($stoppedAt2 -ne 21) { Note ($plain2 -replace "`r?`n", ' | ') }
            Check (-not (Test-Path -LiteralPath (Join-Path $haDir 'plain\coop-server-stderr.txt'))) 'and nothing kept a copy of its error messages'

            # --- 2. with the add-on, given the way the Host a game button gives it
            foreach ($jarRun in @(@{ Name = 'shipped'; Jar = $haShipped; Says = 'the jar in gui\' }, @{ Name = 'fresh'; Jar = $haFresh; Says = 'the jar built fresh from the source' })) {
                $with = Run-HaHost $jarRun.Name 40 1500 30 1 $jarRun.Jar
                Check ($with -match 'RESULT 1 finished last=status@Done') "with $($jarRun.Says) the server gets through all 40 downloads"
                Check ($with -match 'GAME agent-threads=1' -and $with -match 'status@Done agent-threads=0') '  the add-on runs in the game, and stays idle in the server (which is given the same variable)'
                if ($with -notmatch 'RESULT 1 finished') { Note ($with -replace "`r?`n", ' | '); Note ('' + (Read-All (Join-Path $haDir ($jarRun.Name + '-out.txt.err')))) }
                Check ($with -match '\[RVFriends\] Host agent \d+\.\d+\.\d+: reading the hosted server''s error output') '  the game''s own log gets one line that says so'
                $kept = Read-All (Join-Path $haDir ($jarRun.Name + '\coop-server-stderr.txt'))
                Check ((Count-Text $kept '(2094) : Staging library folder not found') -eq 40 -and (Count-Text $kept '(2095) : Install library folder not found') -eq 40 -and (Count-Text $kept 'WARNING: a line of start-up text') -ge 20) '  every error message of the server is kept next to coop-console.txt (coop-server-stderr.txt)'
                Check ((Count-Text $kept 'Picked up _JAVA_OPTIONS: -javaagent:') -eq 1 -and (Count-Text $kept 'reading its error output') -eq 1) '  Java''s own line about that variable, which the server writes to its error output, is in that file too'
                Check ((Count-Text (Read-All (Join-Path $haDir ($jarRun.Name + '\coop-server-stderr-times.txt'))) ' bytes (from byte ') -ge 1) '  and when each piece arrived is kept too (coop-server-stderr-times.txt)'
            }

            # --- 3. hosting twice in one game (Abort, or a session that ended, then Host again)
            $twice = Run-HaHost 'twice' 40 1500 30 2 $haShipped
            Check ($twice -match 'RESULT 1 finished last=status@Done' -and $twice -match 'RESULT 2 finished last=status@Done') 'hosting twice in the same game: both servers get through'
            Check ((Count-Text (Read-All (Join-Path $haDir 'twice\coop-server-stderr.txt')) 'reading its error output') -eq 2) '  and each server''s messages are kept under its own heading'

            # --- 4. a game that is already stuck (how D:\Claude Work\rvfriends-host-fix\Unstick-Host.bat was used
            #        on the host PC on 2026-12-12): the add-on is loaded into the running game with jcmd.
            Copy-Item -LiteralPath $haShipped -Destination $haLoose -Force
            $stuckOut = Join-Path $haDir 'stuck-out.txt'
            $stuckGame = Start-HaTool $haTools.java (Get-HaHostArgs 'stuck' 40 1500 60 1) $stuckOut
            $until = (Get-Date).AddSeconds(30)
            while ((Get-Date) -lt $until -and "$(Read-All $stuckOut)" -notmatch 'HOST 1 server pid') { Start-Sleep -Milliseconds 300 }
            Start-Sleep -Seconds 5
            Check (-not $stuckGame.HasExited -and "$(Read-All $stuckOut)" -notmatch 'RESULT') 'a stand-in game without the add-on is stuck five seconds after hosting'
            $code = Run-HaTool $haTools.jcmd ("$($stuckGame.Id) JVMTI.agent_load `"$haLoose`"") (Join-Path $haDir 'jcmd.txt') 60
            Check ($code -eq 0 -and "$(Read-All (Join-Path $haDir 'jcmd.txt'))" -match 'return code: 0') ('jcmd loaded the add-on into the running game' + $(if ($code -ne 0) { ': ' + (Read-All (Join-Path $haDir 'jcmd.txt')) + (Read-All (Join-Path $haDir 'jcmd.txt.err')) } else { '' }))
            $gotGoing = $stuckGame.WaitForExit(30000)
            if (-not $gotGoing) { try { $stuckGame.Kill() } catch {} }
            Check ($gotGoing -and "$(Read-All $stuckOut)" -match 'RESULT 1 finished last=status@Done') 'and the stuck server got going at once and finished'
            $kept = Read-All (Join-Path $haDir 'stuck\coop-server-stderr.txt')
            Check ((Count-Text $kept '(2094) : Staging library folder not found') -eq 40 -and (Count-Text $kept 'WARNING: a line of start-up text') -ge 20) '  with every error message since the server''s start kept, the ones written before the add-on came too'
        } catch {
            Bad ('the host agent test stopped: ' + $_.Exception.Message)
        } finally {
            foreach ($n in $haKeep.Keys) { [Environment]::SetEnvironmentVariable($n, $haKeep[$n]) }
            Get-Process -Name 'java' -ErrorAction SilentlyContinue | Where-Object { try { $_.Path -and $_.Path.StartsWith($haJdk, [StringComparison]::OrdinalIgnoreCase) } catch { $false } } | ForEach-Object { try { $_.Kill() } catch {} }
            Start-Sleep -Milliseconds 500
            Remove-Item -LiteralPath $haLoose -Force -ErrorAction SilentlyContinue
            Remove-Item -LiteralPath $haDir -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}
if ($fail) { Write-Host "$fail check(s) failed." -ForegroundColor Red; exit 1 }
Write-Host 'All checks passed.' -ForegroundColor Green
exit 0
