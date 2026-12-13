# RVFriends ALL-IN-ONE setup for Project Zomboid (RVFriendsSPMP playset, Viewpoint 0.1.7)
# 2026-11-21: copy of the Tomb A-Life installer for Trevor's SP-turned-multiplayer list.
# 2026-12-12: one-click version. No second run, no ZombieBuddy pop-ups (one question up front),
# no memory question, and every server mod is ticked in the main-menu Mods list (body and face
# textures only load at game start). Re-subscribes items Steam dropped on the first try.
# 2026-12-12 later: also copies the bundled local mod RVFriendsFixes (3D barricades + right-click
# ashes menu fix, not on the Workshop) into Zomboid\mods, and leaves the main-menu Mods list alone
# on the host's own PC (the one with Server\RVFriendsSPMP.ini).
# Also 12-12: True Ballistics 1.4.9 aim-freeze fix jar and the Elevators no-panel-scan file
# (stops the two white dots Viewpoint shows and ~7 ms per update indoors), plus Elevators floor sign off.
# Differences: -UpdateList reads RVFriendsSPMP.ini, and step 6b also sets roofs.perBuilding=false
# (Viewpoint Roofs first-person crash workaround).
# 2026-12-12 GitHub version: run by RVFriends.bat (updater/Update.ps1), which downloads the newest copy of
# this folder from GitHub first. The Interface and True Ballistics fixes are no longer shipped as jars:
# patches\*.json hold only our changed bytes, applied to the player's own Workshop copy after checking
# it is the exact version the fix was made for.
# 2026-12-12 app version: -Gui makes it report to the RV Friends app window (gui\RVFriendsApp.ps1) through
# a log file instead of asking questions in a console. Without -Gui it works in a console as before.
# 2026-12-12 add-on version: the True Ballistics freeze fix is now our own ZombieBuddy add-on
# (RVFriendsTBFreezeFix, bundled here and copied to Zomboid\mods) instead of a change to True Ballistics'
# jar. A jar an earlier setup changed is put back to the author's original from its backup.
# Written for Trevor's group, 2026-11-17. Combines RVFriends-Setup (ZombieBuddy) and
# Interface-Fix-0.1.7 and adds the mod download and first-launch settings.
#
# What it does, step by step (every step is skipped if it is already done, so it is safe
# to run as many times as you like):
#   1. Finds Steam and Project Zomboid on any drive.
#   2. Subscribes you to every Workshop item on Trevor's server (playset-items.txt) and waits
#      while Steam downloads them. Each item's copy on disk is compared with the Workshop's
#      "last updated" time (public Steam Web API), so out-of-date copies are re-downloaded even
#      when Steam hasn't noticed the update yet. It uses the game's own steam_api64.dll, so Steam shows you
#      as "playing Project Zomboid" while this runs. Nothing else is downloaded.
#   3. ZombieBuddy (the Java loader Viewpoint needs): copies ZombieBuddy.jar + zbNative.dll from
#      your Workshop copy into the game folder and adds -agentlib:zbNative to
#      ProjectZomboid64.json (Play button) and ProjectZomboid64.bat (Alternate Launch).
#      Optionally sets game memory (-Xmx) to suit your RAM.
#   4. Viewpoint 0.1.7: moves aside Viewpoint.jar.zbs (a broken signature file that makes
#      ZombieBuddy block Viewpoint with "Invalid signature"; the author's own advice).
#   5. Viewpoint - Interface: applies our patch (patches\ViewpointUI-*.json) to your ViewpointUI.jar (one-line
#      fix for Viewpoint 0.1.7). Skipped if the author has updated Interface since.
#   6. Re-saves clothing mask PNGs in Spongie's Clothing, Spongie's Open Jackets and Every
#      Texture Optimized that Viewpoint 0.1.7 can't read (it switches off when it meets one).
#   7. ZombieBuddy approvals: after one yes from you, records the server's Java mods (by their
#      exact SHA-256 fingerprint, the same thing ZombieBuddy's pop-up asks about) in
#      %USERPROFILE%\.zombie_buddy\mod_approvals.json, so no pop-ups appear. A changed or new
#      jar still gets ZombieBuddy's normal pop-up.
#   8. Settings: main-menu mods (the server's whole mod list, ZombieBuddy first),
#      Viewpoint's own inventory screen off (so Interface's opens), and Viewpoint Interface
#      "Interaction style" = Vanilla.
#
# Every file it changes is backed up first (.pre-rvfriends-backup next to it).
# It never touches saves or Steam settings.
# Undo: RVFriends-Undo.bat. Trevor only: RVFriendsAllInOne.ps1 -UpdateList refreshes playset-items.txt.

param([switch]$Undo, [switch]$UpdateList, [switch]$NoDownload, [string]$ApproveJava = '', [switch]$FromUpdater,
      # Used by the RV Friends app window: report progress as "TAG|text" lines in -LogFile, never ask a
      # question, stop waiting for downloads when -StopFile appears, and use -GameDir if the player picked it.
      [switch]$Gui, [string]$LogFile = '', [string]$StopFile = '', [string]$GameDir = '')

$ErrorActionPreference = 'Stop'
$PZ_APP   = '108600'
$ZB_ITEM  = '3619862853'
$VP_ITEM  = '3809306528'
$UI_ITEM  = '3812616893'
$PNG_ITEMS = [ordered]@{ '2684285534' = "Spongie's Clothing"; '2812326159' = "Spongie's Open Jackets"; '3119788162' = 'Every Texture Optimized' }
$ZB_ARG   = '-agentlib:zbNative'
$SUFFIX   = '.pre-rvfriends-backup'
$NONE     = '.rvfriends-created'          # marker: the file didn't exist before, undo deletes it
$GAME_VERSION = '42.22.2'
$VP017_JAR_SHA1 = '1A7406709BACD46A1E0B0A58C2152F6F1BAEC1A2'
$TB_ITEM  = '3838190887'                    # True Ballistics (Unofficial Update)
$TB_ORIGINAL_SHA1 = '4DC88F7B2C31D7E17DF951B2C0838BD87E3B2C78'   # 1.4.9 as Steam ships it
$TB_FIXED_SHA1    = '6CF935104766A4972E4048D73CC4751A02DAB837'   # 1.4.9 + aim-freeze fix (CrosshairOverride only)
# Our earlier fix lived in this one class of True Ballistics' jar. The old zip setups copied a whole fixed
# jar (the SHA-1 above); the GitHub setup rebuilt the class inside the player's own jar, which gives a
# different jar on every PC, so the class itself is what tells a jar we changed from the author's.
$TB_OLD_FIX_ENTRY  = 'vtb/aiming/CrosshairOverride.class'
$TB_OLD_FIX_SHA256 = '4725C1E0F3871B9B4B5F5634BEF46E18D0AB3F0C0A61E12E3E494824F01166BE'
$NRE_ITEM = '3790452346'                    # Nick's Rideable Elevators
$NRE_PATCH = 'NRE_zz_RVFriends_NoPanelScan.lua'
$UI_OPTION   = 'combobox|VPInterface|interactStyle|3'
$SIGN_OPTION = 'tickbox|NicksRideableElevators|floorSign|false'
$OLD_UI_SUFFIX = '.pre-vp017-patch-backup'   # used by the older Interface-Fix, still honoured
# Our own mods: bundled next to this script and copied to Zomboid\mods. They are not on the Workshop and
# they are on the server's mod list, so every player needs them.
$LOCAL_MODS = @(
    @{ id = 'RVFriendsFixes';       what = '3D barricades, right-click menu fix, cargo van size fix, server and Service Rifle fixes' },
    @{ id = 'RVFriendsTBFreezeFix'; what = 'stops the True Ballistics aim freeze' },
    @{ id = 'RVFriendsHeldItemsFix'; what = 'held items look right on the inventory 3D character' },
    @{ id = 'RVFriendsCareers';     what = 'our own careers: Nomad (starts with an RV), Semi Truck Driver (starts with a semi), Professor (starts at a school, learns fast)' },
    @{ id = 'RVFriendsRecoil';      what = 'recoil with the sights up that stays steady when the game runs slowly' }
)
# Our own mods that came off the server's list. The setup removes a folder it put there itself (marker
# file next to it); on the host's PC, or a folder without the marker, it is left as it is.
$RETIRED_LOCAL_MODS = @('RVFriendsReloadTrace')
$utf8NoBom = New-Object System.Text.UTF8Encoding $false
$zomboidDir = Join-Path $env:USERPROFILE 'Zomboid'

# App window mode: one "TAG|text" line per message. Tags: STEP|key|title, OK, WARN, INFO, FAIL,
# PROGRESS|done|total, NEED|what, FACT|name|value, DONE|ok or partial or undo.
function Emit($tag, $m) {
    if (-not $Gui -or -not $LogFile) { return }
    $line = "$tag|" + (("$m") -replace '[\r\n]+', ' ').Trim() + "`r`n"
    for ($try = 0; $try -lt 5; $try++) { try { [IO.File]::AppendAllText($LogFile, $line, $utf8NoBom); return } catch { Start-Sleep -Milliseconds 40 } }
}
function Stop-Asked { return [bool]($StopFile -and (Test-Path -LiteralPath $StopFile)) }
function Out-Line($m, $c = 'Gray') { Write-Host $m -ForegroundColor $c }
function Say($m, $c = 'Gray') { Out-Line $m $c; if ($Gui -and "$m".Trim() -and "$m" -notmatch '^\s*=+\s*$') { Emit 'INFO' $m } }
function Ok($m)   { Out-Line "  [OK] $m" 'Green'; Emit 'OK' $m }
function Warn($m) { Out-Line "  [!]  $m" 'Yellow'; Emit 'WARN' $m }
$clock = [Diagnostics.Stopwatch]::StartNew(); $part = ''
function Took { if ($part) { Emit 'INFO' "($part took $([math]::Round($clock.Elapsed.TotalSeconds, 1)) s)" }; $clock.Restart() }
function Step($m, $key = '') { Took; $script:part = ($m -split ':')[0]; Out-Line ""; Out-Line $m 'Cyan'; Emit 'STEP' "$key|$m" }
function Fail($m) {
    if ($Gui) { Emit 'FAIL' $m; exit 1 }
    Say ""
    Say "  [X]  $m" 'Red'
    Say ""
    Say "Steps above with [OK] are done and stay done. Fix this one and run the setup again." 'Red'
    Say "Stuck? Send Trevor a screenshot of this whole window." 'Red'
    exit 1
}
function AskYes($q) { if ($Gui) { return $true }; $a = Read-Host "$q [Y/n]"; return ($a -eq '' -or $a -match '^[Yy]') }
function Sha1($p) { (Get-FileHash -LiteralPath $p -Algorithm SHA1).Hash.ToUpper() }
$RUN_AGAIN = if ($Gui) { 'RV Friends' } else { 'RVFriends.bat (or the RV Friends desktop shortcut)' }
# How the player carries on, in the words of the place they read it: a button in the app window, running
# the file again in the console.
$AGAIN      = if ($Gui) { 'press Try again' } else { 'run this again' }
$KEEP_GOING = if ($Gui) { 'press Keep going' } else { 'run this again' }
$TELL       = if ($Gui) { 'Press Copy details and send them to Trevor.' } else { 'Send Trevor a screenshot.' }
# Advice the app window already gives in its own words: a warning in the console, details only in the app.
function Advise($m) { if ($Gui) { Out-Line "  [!]  $m" 'Yellow'; Emit 'INFO' $m } else { Warn $m } }
# A file that should have come with the download is gone. The app fetches a fresh copy on Try again.
function Fail-Missing($what) {
    if ($Gui) { Emit 'NEED' 'redownload'; Fail "A part of the setup is missing ($what). Press Try again to download a fresh copy." }
    Fail "A part of the setup is missing ($what). Run $RUN_AGAIN again to re-download it."
}
# A mod that a later step works on isn't on disk yet. While Steam is still downloading, the app window
# says so itself, so there it only goes in the details.
function Warn-NotYet($what) {
    if (-not $Gui) { Warn "$what isn't downloaded yet; run this again once Steam has finished." }
    elseif ($allDownloaded) { Warn "$what wasn't found on this PC, so its fix was skipped. Tell Trevor if the game misbehaves." }
    else { Emit 'INFO' "$what isn't downloaded yet; its fix is added once Steam has finished." }
}
function Mod-Dir($id, $what) {
    if ($ids -notcontains $id) { Say "  $what is no longer on the server's mod list, so nothing was done for it."; return }
    $dir = Item-Dir $id
    if (-not $dir) { Warn-NotYet $what }
    return $dir
}
# Anything unexpected: tell the app window what and where, instead of dying silently in a hidden process.
trap {
    if ($Gui) { Emit 'FAIL' ("Unexpected error: " + $_.Exception.Message + " (setup line " + $_.InvocationInfo.ScriptLineNumber + ")"); exit 1 }
    break
}

# ---------------------------------------------------------------- jar fixes from patch files
# A patch file names one class inside one mod's jar, the SHA-1 of the exact jar it was made for, the
# SHA-256 of that class before and after, and a list of steps: [0, offset, length] copies bytes from the
# player's own original class, [1, base64] adds our new bytes. Nothing of the author's jar is shipped.
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
function Sha256Bytes([byte[]]$b) { $s = [Security.Cryptography.SHA256]::Create(); try { return ([BitConverter]::ToString($s.ComputeHash($b))).Replace('-', '') } finally { $s.Dispose() } }
function Read-JarEntry($jar, $entry) {
    $z = [IO.Compression.ZipFile]::OpenRead($jar)
    try {
        $e = $z.GetEntry($entry); if (-not $e) { return $null }
        $ms = New-Object IO.MemoryStream; $st = $e.Open(); try { $st.CopyTo($ms) } finally { $st.Dispose() }
        return ,$ms.ToArray()
    } finally { $z.Dispose() }
}
# True when this True Ballistics jar carries our earlier in-jar fix (whichever way it got there).
function Test-TbOurs($jar) {
    try {
        $sha = Sha1 $jar
        if ($sha -eq $TB_FIXED_SHA1) { return $true }
        if ($sha -eq $TB_ORIGINAL_SHA1) { return $false }
        $cls = Read-JarEntry $jar $TB_OLD_FIX_ENTRY
        return [bool]($cls -and (Sha256Bytes $cls) -eq $TB_OLD_FIX_SHA256)
    } catch { return $null }
}
function Apply-JarPatch($itemDir, $patchName, $label, $oldSuffixes) {
    $pf = Join-Path $PSScriptRoot "patches\$patchName.json"
    if (-not (Test-Path -LiteralPath $pf)) { Fail-Missing "patches\$patchName.json" }
    $p = [IO.File]::ReadAllText($pf) | ConvertFrom-Json
    $jar = Join-Path $itemDir ($p.jar -replace '/', '\')
    if (-not (Test-Path -LiteralPath $jar)) { Warn-NotYet $label; return }
    $h = Sha1 $jar
    if ($h -eq $p.jarSha1Bundled) { Ok "$label`: fix already in place"; return }
    $cls = Read-JarEntry $jar $p.entry
    if ($cls -and (Sha256Bytes $cls) -eq $p.classSha256Fixed) { Ok "$label`: fix already in place"; return }
    if ($h -ne $p.jarSha1Original) { Warn "$label`: the author has updated this mod since our fix was made, so the fix was skipped. Tell Trevor."; return }
    if (-not $cls -or (Sha256Bytes $cls) -ne $p.classSha256Original) { Warn "$label`: unexpected file contents, fix skipped. Tell Trevor."; return }
    $ms = New-Object IO.MemoryStream
    foreach ($op in $p.ops) {
        if ([int]$op[0] -eq 0) { $ms.Write($cls, [int]$op[1], [int]$op[2]) }
        else { $add = [Convert]::FromBase64String([string]$op[1]); $ms.Write($add, 0, $add.Length) }
    }
    $new = $ms.ToArray()
    if ((Sha256Bytes $new) -ne $p.classSha256Fixed) { Fail "$label`: building the fix gave the wrong result; nothing was changed. Tell Trevor." }
    $haveBackup = $false
    foreach ($s in @($SUFFIX) + @($oldSuffixes)) { if ($s -and (Test-Path -LiteralPath ($jar + $s))) { $haveBackup = $true } }
    $newJar = $jar + '.rvfriends-new'; $touched = $false
    try {
        [IO.File]::Open($jar, 'Open', 'ReadWrite', 'None').Dispose()
        Copy-Item -LiteralPath $jar -Destination $newJar -Force
        $fs = [IO.File]::Open($newJar, 'Open', 'ReadWrite')
        $z = New-Object IO.Compression.ZipArchive($fs, [IO.Compression.ZipArchiveMode]::Update)
        try {
            $z.GetEntry($p.entry).Delete()
            $e = $z.CreateEntry($p.entry, [IO.Compression.CompressionLevel]::Optimal)
            $w = $e.Open(); try { $w.Write($new, 0, $new.Length) } finally { $w.Dispose() }
        } finally { $z.Dispose(); $fs.Dispose() }
        $chk = Read-JarEntry $newJar $p.entry
        if (-not $chk -or (Sha256Bytes $chk) -ne $p.classSha256Fixed) { throw "check after writing failed" }
        if (-not $haveBackup) { Copy-Item -LiteralPath $jar -Destination ($jar + $SUFFIX) }
        $touched = $true
        Move-Item -LiteralPath $newJar -Destination $jar -Force
    } catch {
        $why = $_.Exception.Message; $intact = -not $touched
        try { if (Test-Path -LiteralPath $newJar) { Remove-Item -LiteralPath $newJar -Force } } catch {}
        if ($touched) {
            try {
                if (-not (Test-Path -LiteralPath $jar) -or (Sha1 $jar) -ne $p.jarSha1Original) {
                    foreach ($s in @($SUFFIX) + @($oldSuffixes)) {
                        if ($s -and (Test-Path -LiteralPath ($jar + $s)) -and (Sha1 ($jar + $s)) -eq $p.jarSha1Original) { Copy-Item -LiteralPath ($jar + $s) -Destination $jar -Force; break }
                    }
                }
                $intact = (Sha1 $jar) -eq $p.jarSha1Original
            } catch {}
        }
        if ($intact) { Fail "$label`: the fix couldn't be applied; the mod's file is as it was before. Make sure the game is closed, then $AGAIN. ($why)" }
        Fail "$label`: the fix couldn't be applied, and the mod's file couldn't be put back as it was. In Steam, unsubscribe from $label and subscribe again; when Steam has downloaded it, $AGAIN. ($why)"
    }
    Ok "$label`: fix applied to your copy (original kept next to it)"
}

# Back up a file once. If it doesn't exist yet, leave a marker so Undo knows to delete it.
function Backup-Once($path) {
    if (Test-Path -LiteralPath $path) {
        $b = $path + $SUFFIX
        if (-not (Test-Path -LiteralPath $b) -and -not (Test-Path -LiteralPath ($path + $NONE))) { Copy-Item -LiteralPath $path -Destination $b }
    } elseif (-not (Test-Path -LiteralPath ($path + $NONE))) {
        $dir = Split-Path $path -Parent
        if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
        [IO.File]::WriteAllText($path + $NONE, "Created by RVFriends all-in-one setup. Undo deletes the file next to this one.", $utf8NoBom)
    }
}
function Restore-One($path) {
    $name = Split-Path $path -Leaf
    if (Test-Path -LiteralPath ($path + $SUFFIX)) {
        Copy-Item -LiteralPath ($path + $SUFFIX) -Destination $path -Force
        Remove-Item -LiteralPath ($path + $SUFFIX)
        Ok "Restored $name"
    } elseif (Test-Path -LiteralPath ($path + $NONE)) {
        if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path }
        Remove-Item -LiteralPath ($path + $NONE)
        Ok "Removed $name (it didn't exist before the setup)"
    }
}

# ---------------------------------------------------------------- finding Steam and the game
function Get-SteamPath {
    foreach ($key in 'HKCU:\Software\Valve\Steam', 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam', 'HKLM:\SOFTWARE\Valve\Steam') {
        try {
            $p = Get-ItemProperty -Path $key -ErrorAction Stop
            foreach ($n in 'SteamPath', 'InstallPath') { if ($p.$n -and (Test-Path -LiteralPath $p.$n)) { return [IO.Path]::GetFullPath(($p.$n -replace '/', '\')) } }
        } catch {}
    }
    return $null
}
function Get-SteamLibraries($steam) {
    $libs = New-Object System.Collections.Generic.List[string]
    if ($steam) {
        $libs.Add($steam)
        foreach ($vdf in (Join-Path $steam 'steamapps\libraryfolders.vdf'), (Join-Path $steam 'config\libraryfolders.vdf')) {
            if (-not (Test-Path -LiteralPath $vdf)) { continue }
            foreach ($m in [regex]::Matches([IO.File]::ReadAllText($vdf), '"path"\s+"([^"]+)"')) {
                $p = $m.Groups[1].Value -replace '\\\\', '\'
                if ((Test-Path -LiteralPath $p) -and -not $libs.Contains($p)) { $libs.Add($p) }
            }
        }
    }
    return ,$libs
}
function Add-DriveScan($libs) {
    $names = 'SteamLibrary', 'Steam', 'Games\Steam', 'Games\SteamLibrary', 'Program Files (x86)\Steam', 'Program Files\Steam'
    foreach ($d in (Get-PSDrive -PSProvider FileSystem -ErrorAction SilentlyContinue)) {
        $root = $d.Root
        if (-not $root -or -not (Test-Path -LiteralPath $root)) { continue }
        foreach ($n in $names) {
            $p = Join-Path $root $n
            if ((Test-Path -LiteralPath (Join-Path $p 'steamapps')) -and -not $libs.Contains($p)) { $libs.Add($p) }
        }
        foreach ($top in (Get-ChildItem -LiteralPath $root -Directory -Force -ErrorAction SilentlyContinue)) {
            foreach ($c in @($top) + @(Get-ChildItem -LiteralPath $top.FullName -Directory -Force -ErrorAction SilentlyContinue)) {
                if ($c -and (Test-Path -LiteralPath (Join-Path $c.FullName 'steamapps')) -and -not $libs.Contains($c.FullName)) { $libs.Add($c.FullName) }
            }
        }
    }
}
function Find-InLibraries($libs, $relative, $marker) {
    foreach ($lib in $libs) {
        $p = Join-Path $lib $relative
        if ($marker) { $ok = Test-Path -LiteralPath (Join-Path $p $marker) } else { $ok = Test-Path -LiteralPath $p }
        if ($ok) { return $p }
    }
    return $null
}
function Item-Dir($id) { return Find-InLibraries $script:libs "steamapps\workshop\content\$PZ_APP\$id" 'mods' }

# ---------------------------------------------------------------- Steam Workshop (via the game's steam_api64.dll)
$steamCs = @'
using System; using System.Runtime.InteropServices; using System.Text;
public static class RVFSteam {
  [DllImport("kernel32", SetLastError=true, CharSet=CharSet.Unicode)] static extern IntPtr LoadLibrary(string p);
  [DllImport("kernel32", CharSet=CharSet.Ansi)] static extern IntPtr GetProcAddress(IntPtr h, string n);
  [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate int InitFlat(StringBuilder err);
  [UnmanagedFunctionPointer(CallingConvention.Cdecl)] [return: MarshalAs(UnmanagedType.I1)] delegate bool InitB();
  [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate void V();
  [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate IntPtr P();
  [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate ulong SubF(IntPtr u, ulong id);
  [UnmanagedFunctionPointer(CallingConvention.Cdecl)] delegate uint St(IntPtr u, ulong id);
  [UnmanagedFunctionPointer(CallingConvention.Cdecl)] [return: MarshalAs(UnmanagedType.I1)] delegate bool Dl(IntPtr u, ulong id, [MarshalAs(UnmanagedType.I1)] bool hi);
  [UnmanagedFunctionPointer(CallingConvention.Cdecl)] [return: MarshalAs(UnmanagedType.I1)] delegate bool Ii(IntPtr u, ulong id, out ulong size, StringBuilder folder, uint cch, out uint stamp);
  [UnmanagedFunctionPointer(CallingConvention.Cdecl)] [return: MarshalAs(UnmanagedType.I1)] delegate bool Di(IntPtr u, ulong id, out ulong got, out ulong total);
  static IntPtr h, ugc; static V rc, sd; static SubF su; static St gs; static Dl dl; static Ii ii; static Di di;
  static T F<T>(string n) where T: class { IntPtr p = GetProcAddress(h, n); return p == IntPtr.Zero ? null : (T)(object)Marshal.GetDelegateForFunctionPointer(p, typeof(T)); }
  public static string Init(string dll) {
    h = LoadLibrary(dll); if (h == IntPtr.Zero) return "LoadLibrary failed (" + Marshal.GetLastWin32Error() + ")";
    bool ok = false; string err = "";
    InitFlat fl = F<InitFlat>("SteamAPI_InitFlat");
    if (fl != null) { StringBuilder sb = new StringBuilder(1024); int r = fl(sb); ok = r == 0; err = sb.ToString(); }
    if (!ok) { InitB s = F<InitB>("SteamAPI_InitSafe"); if (s != null) ok = s(); }
    if (!ok) { InitB s = F<InitB>("SteamAPI_Init"); if (s != null) ok = s(); }
    if (!ok) return "Steam API init failed " + err;
    for (int v = 21; v >= 14; v--) { P g = F<P>("SteamAPI_SteamUGC_v0" + v.ToString("00")); if (g != null) { ugc = g(); break; } }
    if (ugc == IntPtr.Zero) return "Steam Workshop interface not found";
    rc = F<V>("SteamAPI_RunCallbacks"); sd = F<V>("SteamAPI_Shutdown");
    su = F<SubF>("SteamAPI_ISteamUGC_SubscribeItem"); gs = F<St>("SteamAPI_ISteamUGC_GetItemState"); dl = F<Dl>("SteamAPI_ISteamUGC_DownloadItem");
    ii = F<Ii>("SteamAPI_ISteamUGC_GetItemInstallInfo"); di = F<Di>("SteamAPI_ISteamUGC_GetItemDownloadInfo");
    if (su == null || gs == null) return "Steam Workshop functions not found";
    return null;
  }
  public static void Subscribe(ulong id) { su(ugc, id); rc(); }
  public static uint State(ulong id) { return gs(ugc, id); }
  public static void Download(ulong id) { if (dl != null) dl(ugc, id, true); }
  // Workshop "last updated" time of the copy on disk (0 = not installed or unknown).
  public static uint Stamp(ulong id) {
    if (ii == null) return 0; ulong size; uint stamp; StringBuilder sb = new StringBuilder(1024);
    return ii(ugc, id, out size, sb, 1024, out stamp) ? stamp : 0;
  }
  public static bool HasStamp() { return ii != null; }
  public static ulong Downloaded(ulong id) { if (di == null) return 0; ulong got, total; return di(ugc, id, out got, out total) ? got : 0; }
  public static void Pump() { rc(); }
  public static void Shutdown() { if (sd != null) sd(); }
}
'@

# When was each item last updated on the Workshop? Public Steam Web API, no key or login needed.
# Returns @{ id = unix time }. Empty if Steam's web API can't be reached (the check then falls back
# to Steam's own flags).
function Get-WorkshopTimes($ids) {
    $times = @{}
    try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}
    [Net.ServicePointManager]::Expect100Continue = $false
    for ($at = 0; $at -lt $ids.Count; $at += 100) {
        $batch = @($ids[$at..([math]::Min($at + 99, $ids.Count - 1))])
        $body = "itemcount=$($batch.Count)"
        for ($i = 0; $i -lt $batch.Count; $i++) { $body += "&publishedfileids%5B$i%5D=$($batch[$i])" }
        try {
            $r = Invoke-RestMethod -Method Post -Uri 'https://api.steampowered.com/ISteamRemoteStorage/GetPublishedFileDetails/v1/' -Body $body -ContentType 'application/x-www-form-urlencoded' -TimeoutSec 30
            foreach ($d in $r.response.publishedfiledetails) { if ($d.result -eq 1 -and $d.time_updated) { $times["$($d.publishedfileid)"] = [uint32]$d.time_updated } }
        } catch { return @{} }
    }
    return $times
}

# Installed, nothing pending, and (when we know the Workshop's time) not older than the Workshop's copy.
function Test-ItemCurrent($id) {
    if ($script:gone -and $script:gone.ContainsKey("$id")) { return $true }
    $u = [uint64]$id
    $s = [RVFSteam]::State($u)
    if (($s -band 4) -eq 0 -or ($s -band 8) -ne 0 -or ($s -band 48) -ne 0) { return $false }
    if (-not $script:webTimes -or -not $script:webTimes.ContainsKey("$id")) { return $true }
    if ([RVFSteam]::Stamp($u) -ge $script:webTimes["$id"]) { return $true }
    return ($script:tries -and $script:tries["$id"] -gt 3)
}

function Sync-Workshop($pz, $ids) {
    if (-not (Get-Process -Name 'steam' -ErrorAction SilentlyContinue)) {
        if ($steam) {
            Advise "Steam isn't running. Starting it; log in if it asks, then this continues."
            Start-Process 'steam://open/main'
            $deadline = (Get-Date).AddMinutes(3)
            while (-not (Get-Process -Name 'steam' -ErrorAction SilentlyContinue) -and (Get-Date) -lt $deadline -and -not (Stop-Asked)) { Start-Sleep 3 }
            if (-not (Stop-Asked)) { Start-Sleep 20 }
        } else {
            # No Steam on this PC at all: there is nothing to start, so don't wait for it.
            Warn "Steam wasn't found on this PC. Install Steam, log in to it and install Project Zomboid first."
        }
    }
    $missing = @($ids | Where-Object { -not (Item-Dir $_) })
    $env:SteamAppId = $PZ_APP; $env:SteamGameId = $PZ_APP
    try {
        if (-not ('RVFSteam' -as [type])) { Add-Type -TypeDefinition $steamCs -Language CSharp }
        $err = [RVFSteam]::Init((Join-Path $pz 'steam_api64.dll'))
    } catch { $err = $_.Exception.Message }
    if ($err) {
        if ($missing.Count -eq 0) {
            Warn "Couldn't talk to Steam ($err), so mod updates weren't checked this time. The mods already on this PC were used."
            Ok "All $($ids.Count) mods are already on disk, carrying on."
            return $true
        }
        # The app window has a screen of its own for this ("Steam isn't ready yet"), so there these lines
        # only go in the details.
        Emit 'NEED' 'steam'
        Advise "Couldn't talk to Steam ($err)."
        Advise "$($missing.Count) of $($ids.Count) mods aren't downloaded. Make sure Steam is open and logged in, then $KEEP_GOING."
        Advise "Or: start the game, join Trevor once and let it download everything, quit, and run this again."
        return $false
    }
    try {
        $n = 0
        foreach ($id in $ids) {
            $u = [uint64]$id
            if (([RVFSteam]::State($u) -band 1) -eq 0) { [RVFSteam]::Subscribe($u); $n++; Start-Sleep -Milliseconds 120 }
        }
        if ($n -gt 0) { Ok "Subscribed to $n new Workshop item(s)." } else { Ok "Already subscribed to all $($ids.Count) items." }

        # Steam's own "needs update" flag is only as fresh as Steam's last look at each item, so it can
        # say "installed" for a copy that is days old. Ask the Workshop when each item was last updated
        # and compare that with the copy on disk; anything older gets downloaded again.
        $webClock = [Diagnostics.Stopwatch]::StartNew()
        $script:webTimes = $(if ([RVFSteam]::HasStamp()) { Get-WorkshopTimes $ids } else { @{} })
        if ($script:webTimes.Count -gt 0) {
            Ok "Checked the Workshop for the latest version of $($script:webTimes.Count) items (it answered in $([math]::Round($webClock.Elapsed.TotalSeconds, 1)) s)."
            $noDetails = @($ids | Where-Object { -not $script:webTimes.ContainsKey("$_") })
            if ($noDetails.Count -gt 0) { Say "  The Workshop gave no details for $($noDetails.Count) item(s): $($noDetails -join ', '). For those, Steam's own update check is used." }
        } else { $noDetails = @(); Warn "Couldn't check the Workshop for updates directly; relying on Steam's own update check." }
        $script:tries = @{}; $script:gone = @{}
        $stale = @($ids | Where-Object { -not (Test-ItemCurrent $_) })
        foreach ($id in $stale) { [RVFSteam]::Download([uint64]$id); $script:tries[$id] = 1 }
        $outdated = @($stale | Where-Object { ([RVFSteam]::State([uint64]$_) -band 4) -ne 0 }).Count
        if ($stale.Count -eq 0) { Ok "Every mod on disk is the latest version." }
        elseif ($outdated -gt 0) { Ok "$outdated mod(s) have updates and $($stale.Count - $outdated) aren't downloaded yet; asked Steam for them." }

        if ($stale.Count -gt 0) {
            Say "  Waiting for Steam to download them. The first time this is several GB and can take a while." 'Gray'
            if (-not $Gui) { Say "  You can watch it in Steam > Downloads. Press S to stop waiting (run the setup again later)." 'Gray' }
        }
        $last = -1; $lastBytes = 0; $lastChange = Get-Date; $lastRetry = Get-Date; $skipped = $false
        while ($true) {
            # Every 45 s, ask again for items Steam has gone quiet on. After 3 asks, if Steam still says
            # its copy is the newest, trust Steam (the Workshop page was edited without a new upload).
            if (((Get-Date) - $lastRetry).TotalSeconds -ge 45) {
                $lastRetry = Get-Date
                foreach ($id in $ids) {
                    $s = [RVFSteam]::State([uint64]$id)
                    if (($s -band 48) -ne 0 -or (Test-ItemCurrent $id)) { continue }
                    if (($s -band 1) -eq 0) { [RVFSteam]::Subscribe([uint64]$id) }   # Steam sometimes drops a first subscribe
                    if (-not $script:tries.ContainsKey($id)) { $script:tries[$id] = 0 }
                    $script:tries[$id]++
                    if ($script:tries[$id] -le 3) { [RVFSteam]::Download([uint64]$id) }
                    elseif (($s -band 4) -eq 0 -and $noDetails -contains $id) { $script:gone["$id"] = $true }
                }
            }
            $done = 0; $bytes = 0.0
            foreach ($id in $ids) { if (Test-ItemCurrent $id) { $done++ } else { $bytes += [double][RVFSteam]::Downloaded([uint64]$id) } }
            if ($bytes -ne $lastBytes) { $lastBytes = $bytes; $lastChange = Get-Date }
            if ($done -ne $last) { $last = $done; $lastChange = Get-Date; Emit 'PROGRESS' "$done|$($ids.Count)" }
            Write-Host ("`r  Downloaded {0} of {1}   " -f $done, $ids.Count) -NoNewline
            if ($done -ge $ids.Count) { break }
            try { while ([Console]::KeyAvailable) { if ([Console]::ReadKey($true).Key -eq 'S') { $skipped = $true } } } catch {}
            if (Stop-Asked) { $skipped = $true }
            if ($skipped) { break }
            if (((Get-Date) - $lastChange).TotalMinutes -ge 15) { Say ""; Warn "Steam made no progress for 15 minutes, so the wait was stopped."; $skipped = $true; break }
            for ($i = 0; $i -lt 20; $i++) { [RVFSteam]::Pump(); Start-Sleep -Milliseconds 250; if (Stop-Asked) { break } }
        }
        Say ""
        if ($skipped) {
            Advise "Not everything is downloaded yet ($last of $($ids.Count))."
            $left = @($ids | Where-Object { -not (Test-ItemCurrent $_) })
            Say ("  Still waiting on: " + (($left | Select-Object -First 12) -join ', ') + $(if ($left.Count -gt 12) { " and $($left.Count - 12) more" } else { '' })) 'Yellow'
            Advise "Let Steam finish (Steam > Downloads), then run this setup again. It picks up where it left off."
            Advise "If Steam is stuck, start the game once: it downloads missing mods too. Then quit and run this again."
            return $false
        }
        $lost = @($ids | Where-Object { $script:gone.ContainsKey("$_") })
        if ($lost.Count -gt 0) {
            Warn "Steam can't download $($lost.Count) Workshop item(s) on the server's list ($($lost -join ', ')): the Workshop has no public page for them (removed or hidden), and Steam didn't react to three requests. The setup carried on without them. Tell Trevor."
            Ok "The other $($ids.Count - $lost.Count) mods are downloaded and up to date."
        } else { Ok "All $($ids.Count) mods are downloaded and up to date." }
        return $true
    } finally {
        [RVFSteam]::Shutdown()
    }
}

# ---------------------------------------------------------------- start
if (-not $Gui) { Clear-Host }
Say "=============================================================" 'Cyan'
if ($Undo) { Say "  UNDO: RVFriends all-in-one setup" 'Cyan' } else { Say "  RVFriends all-in-one setup for Project Zomboid $GAME_VERSION" 'Cyan' }
Say "=============================================================" 'Cyan'

# Trevor only: refresh playset-items.txt from his server settings.
if ($UpdateList) {
    $ini = Join-Path $zomboidDir 'Server\RVFriendsSPMP.ini'
    if (-not (Test-Path -LiteralPath $ini)) { Fail "Couldn't find $ini" }
    $line = (Get-Content -LiteralPath $ini | Where-Object { $_ -like 'WorkshopItems=*' } | Select-Object -First 1)
    $list = ("$line" -replace '^WorkshopItems=', '').Trim()
    $mline = (Get-Content -LiteralPath $ini | Where-Object { $_ -like 'Mods=*' } | Select-Object -First 1)
    $mlist = ("$mline" -replace '^Mods=', '').Trim()
    if (-not $list -or -not $mlist) { Fail "$ini has no WorkshopItems= line or no Mods= line with anything in it, so playset-items.txt and playset-mods.txt were not changed." }
    [IO.File]::WriteAllText((Join-Path $PSScriptRoot 'playset-items.txt'), $list, $utf8NoBom)
    [IO.File]::WriteAllText((Join-Path $PSScriptRoot 'playset-mods.txt'), $mlist, $utf8NoBom)
    Ok "playset-mods.txt now has $(@($mlist -split ';' | Where-Object { $_ }).Count) mods."
    Ok "playset-items.txt now has $(@($list -split ';' | Where-Object { $_ }).Count) items from RVFriendsSPMP.ini. Send them to Claude to publish on GitHub."
    exit 0
}

if (Get-Process -Name 'ProjectZomboid64', 'ProjectZomboid32' -ErrorAction SilentlyContinue) {
    if ($Gui) { Emit 'NEED' 'game-running'; exit 4 }
    Warn "Project Zomboid is running. Close the game completely, then press Enter."
    Read-Host | Out-Null
    if (Get-Process -Name 'ProjectZomboid64', 'ProjectZomboid32' -ErrorAction SilentlyContinue) { Fail "The game is still running." }
}

Step "Finding Steam and Project Zomboid" 'find'
$steam = Get-SteamPath
if ($steam) { Ok "Steam: $steam" } else { Advise "Couldn't find Steam in the registry; searching your drives instead." }
$script:libs = Get-SteamLibraries $steam
$pz = $null
if ($GameDir -and (Test-Path -LiteralPath (Join-Path $GameDir 'ProjectZomboid64.exe'))) { $pz = [IO.Path]::GetFullPath($GameDir) }
if (-not $pz) { $pz = Find-InLibraries $libs 'steamapps\common\ProjectZomboid' 'ProjectZomboid64.exe' }
if (-not $pz) { Say "  Searching all drives (a few seconds)..."; Add-DriveScan $libs; $pz = Find-InLibraries $libs 'steamapps\common\ProjectZomboid' 'ProjectZomboid64.exe' }
if (-not $pz -and -not $Undo) {
    if ($Gui) { Emit 'NEED' 'game-folder'; exit 3 }
    Warn "Couldn't find Project Zomboid automatically."
    Say  "  In Steam: right-click Project Zomboid > Manage > Browse local files." 'Yellow'
    Say  "  Copy the folder path from the address bar and paste it here (right-click pastes)." 'Yellow'
    $typed = (Read-Host "  Game folder").Trim().Trim('"')
    if ($typed -and (Test-Path -LiteralPath (Join-Path $typed 'ProjectZomboid64.exe'))) { $pz = [IO.Path]::GetFullPath($typed) }
    else { Fail "That folder doesn't contain ProjectZomboid64.exe. Is Project Zomboid installed in Steam?" }
}
$pzLib = $null
if ($pz) {
    Ok "Project Zomboid: $pz"
    Emit 'FACT' "game|$pz"
    $commonDir = Split-Path $pz -Parent
    $steamappsDir = $(if ($commonDir) { Split-Path $commonDir -Parent })
    if ($steamappsDir -and (Split-Path $commonDir -Leaf) -eq 'common' -and (Split-Path $steamappsDir -Leaf) -eq 'steamapps') { $pzLib = Split-Path $steamappsDir -Parent }
    if ($pzLib) { [void]$libs.Remove($pzLib); $libs.Insert(0, $pzLib) }
    else { Say "  This game folder isn't inside a Steam library (steamapps\common), so the mods are looked for in Steam's own libraries." }
    $json = Join-Path $pz 'ProjectZomboid64.json'
    $bat  = Join-Path $pz 'ProjectZomboid64.bat'
}
$props = Join-Path $zomboidDir 'viewpoint-live.properties'
$modsTxt = Join-Path $zomboidDir 'mods\default.txt'
$modOpts = Join-Path $zomboidDir 'Lua\ModOptions.ini'
$zbApprovals = Join-Path $env:USERPROFILE '.zombie_buddy\mod_approvals.json'
$isHost = Test-Path -LiteralPath (Join-Path $zomboidDir 'Server\RVFriendsSPMP.ini')

$acf = $(if ($pzLib) { Join-Path $pzLib 'steamapps\appmanifest_108600.acf' })
if ($acf -and (Test-Path -LiteralPath $acf)) {
    $acfText = Get-Content -LiteralPath $acf -Raw
    $beta = ([regex]'"BetaKey"\s+"([^"]*)"').Match($acfText)
    $branch = if ($beta.Success -and $beta.Groups[1].Value) { $beta.Groups[1].Value } else { 'public (default)' }
    Say "  Steam branch: $branch. Trevor is on $GAME_VERSION; the main menu shows your version bottom-left." 'Gray'
}

# ---------------------------------------------------------------- undo
if ($Undo) {
    Step "Putting everything back" 'undo'
    $restore = @()
    if ($pz) { $restore += $json, $bat }
    else { Warn "Project Zomboid wasn't found on this PC, so the game's two launch files (ProjectZomboid64.json and ProjectZomboid64.bat) were not put back. If the game is still installed: in Steam, right-click Project Zomboid, choose Properties, then Installed Files, then Verify integrity of game files." }
    if ($isHost) { Ok "Host PC (RVFriendsSPMP.ini found): your main-menu Mods list and your Viewpoint settings were left as they are" }
    else { $restore += $props, $modsTxt }
    $restore += $zbApprovals
    foreach ($f in $restore) { Restore-One $f }
    if ((Test-Path -LiteralPath ($modOpts + $NONE)) -and (Test-Path -LiteralPath $modOpts)) {
        $others = @([IO.File]::ReadAllLines($modOpts) | Where-Object { $_ -ne $UI_OPTION -and $_ -ne $SIGN_OPTION })
        if (@($others | Where-Object { $_.Trim() }).Count -gt 0) {
            [IO.File]::WriteAllLines($modOpts, [string[]]$others, $utf8NoBom)
            Remove-Item -LiteralPath ($modOpts + $NONE)
            Ok "Took the setup's two settings out of ModOptions.ini (your other mod options are still there)"
        }
    }
    Restore-One $modOpts
    foreach ($lm in @($LOCAL_MODS) + @($RETIRED_LOCAL_MODS | ForEach-Object { @{ id = $_ } })) {
        $dst = Join-Path $zomboidDir "mods\$($lm.id)"
        if (Test-Path -LiteralPath ($dst + $NONE)) {
            if (Test-Path -LiteralPath $dst) { Remove-Item -LiteralPath $dst -Recurse -Force }
            Remove-Item -LiteralPath ($dst + $NONE)
            Ok "Removed the $($lm.id) mod folder (the setup had put it there)"
        }
    }
    $vpDir = Item-Dir $VP_ITEM
    if ($vpDir) {
        $zbs = Join-Path $vpDir 'mods\Viewpoint\42\media\java\client\Viewpoint.jar.zbs'
        if (Test-Path -LiteralPath ($zbs + $SUFFIX)) { Move-Item -LiteralPath ($zbs + $SUFFIX) -Destination $zbs -Force; Ok "Put Viewpoint.jar.zbs back" }
    }
    $uiDir = Item-Dir $UI_ITEM
    if ($uiDir) {
        $jar = Join-Path $uiDir 'mods\ViewpointUI\42\media\java\client\ViewpointUI.jar'
        foreach ($sfx in $SUFFIX, $OLD_UI_SUFFIX) {
            if (Test-Path -LiteralPath ($jar + $sfx)) { Copy-Item -LiteralPath ($jar + $sfx) -Destination $jar -Force; Remove-Item -LiteralPath ($jar + $sfx); Ok "Original ViewpointUI.jar restored"; break }
        }
    }
    $tbDir = Item-Dir $TB_ITEM
    if ($tbDir) {
        $tbJar = Join-Path $tbDir 'mods\ViewpointTrueBallistics\42\media\java\ViewpointTrueBallistics.jar'
        $tbBak = $tbJar + $SUFFIX
        # A backup only goes back over a jar we changed, and only when it is the author's 1.4.9 file. A newer
        # jar from the author stays as it is; so does a jar whose saved original is from another version.
        $tbOurs = $(if (Test-Path -LiteralPath $tbJar) { Test-TbOurs $tbJar } else { $false })
        if ($tbOurs -and (Test-Path -LiteralPath $tbBak) -and (Sha1 $tbBak) -eq $TB_ORIGINAL_SHA1) {
            Copy-Item -LiteralPath $tbBak -Destination $tbJar -Force
            Ok "Original True Ballistics jar restored"
        }
        elseif ($tbOurs) { Warn "True Ballistics still has our earlier fix inside, because its saved original wasn't found. To get the author's own file back, unsubscribe from True Ballistics in Steam and subscribe again." }
        if ($null -eq $tbOurs) { Warn "True Ballistics: its file couldn't be read, so it and its saved original were left as they are." }
        elseif (Test-Path -LiteralPath $tbBak) { Remove-Item -LiteralPath $tbBak -Force }
    }
    $nreDir = Item-Dir $NRE_ITEM
    if ($nreDir) {
        $nreFile = Join-Path $nreDir "mods\NicksRideableElevators\common\media\lua\client\NicksRideableElevators\$NRE_PATCH"
        Restore-One $nreFile
    }
    $n = 0
    foreach ($it in $PNG_ITEMS.Keys) {
        $root = Item-Dir $it; if (-not $root) { continue }
        foreach ($b in (Get-ChildItem -LiteralPath $root -Recurse -File -Filter '*.pre-vp017-backup' -ErrorAction SilentlyContinue)) {
            Copy-Item -LiteralPath $b.FullName -Destination ($b.FullName -replace '\.pre-vp017-backup$', '') -Force; Remove-Item -LiteralPath $b.FullName; $n++
        }
    }
    if ($n -gt 0) { Ok "Restored $n original clothing mask image(s)" }
    Took
    Emit 'DONE' 'undo'
    Say ""
    Say "  Done. ZombieBuddy.jar and zbNative.dll stay in the game folder; they do nothing without the launch option." 'Green'
    Say "  Your Workshop subscriptions were left alone. To drop them: Steam > Workshop > Browse > Subscribed items." 'Gray'
    Say "  Steam > Project Zomboid > Properties > Installed Files > Verify also resets the game's launch files." 'Gray'
    exit 0
}

# ---------------------------------------------------------------- the one question
# (The app window asks this itself, on its welcome screen, and passes the answer in -ApproveJava.)
if (-not $Gui) {
Say ""
Say "  Trevor's server runs about 60 Java mods (Viewpoint and its add-ons). ZombieBuddy normally" 'White'
Say "  pops up a window for each one before it may run. This setup can approve exactly the" 'White'
Say "  versions on Trevor's server list in one go, so you get no pop-ups. A jar that changes later" 'White'
Say "  (a mod update) still gets ZombieBuddy's normal pop-up." 'White'
}
if ($ApproveJava -match '^(?i)y') { $approve = $true; if (-not $Gui) { Say "  (Using your earlier answer: yes.)" 'Gray' } }
elseif ($ApproveJava -match '^(?i)n') { $approve = $false; if (-not $Gui) { Say "  (Using your earlier answer: no.)" 'Gray' } }
else { $approve = AskYes "  Approve the server's Java mods now? (Enter = yes)" }
# (The app window keeps this answer itself; only the console updater needs it written down here.)
if ($FromUpdater -and -not $Gui) { $ansFile = Join-Path $env:LOCALAPPDATA 'RVFriends\approve-java.txt'; [IO.File]::WriteAllText($ansFile, $(if ($approve) { 'yes' } else { 'no' }), $utf8NoBom) }
if (-not $approve -and -not $Gui) { Warn "OK. ZombieBuddy will ask about each one when the game starts: click Yes and tick remember." }
if (-not $Gui) { Say "  That's the only question. The rest runs by itself; it can take a while the first time." 'Gray' }

# ---------------------------------------------------------------- 1. mods
Step "Step 1 of 7: downloading the server's mods from the Steam Workshop" 'mods'
$listFile = Join-Path $PSScriptRoot 'playset-items.txt'
if (-not (Test-Path -LiteralPath $listFile)) { Fail-Missing 'playset-items.txt' }
$ids = @("$(Get-Content -LiteralPath $listFile -Raw)" -split '[;\s]+' | Where-Object { $_ -match '^\d+$' } | Select-Object -Unique)
if ($ids.Count -eq 0) { Fail-Missing 'playset-items.txt' }
$modsFile = Join-Path $PSScriptRoot 'playset-mods.txt'
if (-not (Test-Path -LiteralPath $modsFile)) { Fail-Missing 'playset-mods.txt' }
$serverMods = @("$(Get-Content -LiteralPath $modsFile -Raw)" -split ';' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
if ($serverMods.Count -eq 0) { Fail-Missing 'playset-mods.txt' }
if ($serverMods -notcontains 'ZombieBuddy') { $serverMods = @('ZombieBuddy') + $serverMods }
if ($ids -notcontains $ZB_ITEM) { $ids = @($ZB_ITEM) + $ids }
Say "  The server uses $($ids.Count) Workshop items."
Emit 'FACT' "items|$($ids.Count)"
Emit 'FACT' "mods|$($serverMods.Count)"
$allDownloaded = $false
if ($NoDownload) { Warn "Skipping downloads (-NoDownload)." } else { $allDownloaded = Sync-Workshop $pz $ids }

# 1b. Trevor's own fix mods: not on the Workshop, so they come in this folder and go to Zomboid\mods.
# They are on the server's mod list, so every player needs them. On the host's PC they are left as they are.
function Get-TreeHashes($root) {
    $h = @{}
    foreach ($f in (Get-ChildItem -LiteralPath $root -Recurse -File)) {
        $h[$f.FullName.Substring($root.Length).TrimStart('\')] = (Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256).Hash
    }
    return $h
}
foreach ($lmod in $LOCAL_MODS) {
    $lm = $lmod.id
    $src = Join-Path $PSScriptRoot $lm
    $dst = Join-Path $zomboidDir "mods\$lm"
    if (-not (Test-Path -LiteralPath (Join-Path $src '42\mod.info'))) { Fail-Missing "the $lm folder" }
    if ($isHost -and (Test-Path -LiteralPath $dst)) { Ok "$lm is already in your mods folder (host PC: left as it is)"; continue }
    $same = $false
    if (Test-Path -LiteralPath $dst) {
        $a = Get-TreeHashes ((Resolve-Path -LiteralPath $src).Path); $b = Get-TreeHashes ((Resolve-Path -LiteralPath $dst).Path)
        $same = ($a.Count -eq $b.Count) -and -not ($a.Keys | Where-Object { $b[$_] -ne $a[$_] })
    }
    if ($same) { Ok "$lm mod already up to date" }
    else {
        if (-not (Test-Path -LiteralPath $dst)) {
            New-Item -ItemType Directory -Path (Split-Path $dst -Parent) -Force | Out-Null
            [IO.File]::WriteAllText($dst + $NONE, "Created by RVFriends all-in-one setup. Undo deletes the $lm folder next to this file.", $utf8NoBom)
        } else { Remove-Item -LiteralPath $dst -Recurse -Force }
        Copy-Item -LiteralPath $src -Destination $dst -Recurse -Force
        Ok "Installed Trevor's $lm mod ($($lmod.what)) in Zomboid\mods"
    }
    # The game's mod layout has a "common" folder next to "42". Ours are empty, and a download can't carry
    # an empty folder, so it is made here.
    $common = Join-Path $dst 'common'
    if (-not (Test-Path -LiteralPath $common)) { New-Item -ItemType Directory -Path $common -Force | Out-Null }
}
foreach ($rm in $RETIRED_LOCAL_MODS) {
    $dst = Join-Path $zomboidDir "mods\$rm"
    if ($isHost -or -not (Test-Path -LiteralPath ($dst + $NONE))) { continue }
    if (Test-Path -LiteralPath $dst) { Remove-Item -LiteralPath $dst -Recurse -Force }
    Remove-Item -LiteralPath ($dst + $NONE)
    Ok "Removed the $rm mod: it is no longer on the server's mod list"
}

# ---------------------------------------------------------------- 2. ZombieBuddy
Step "Step 2 of 7: ZombieBuddy (lets Viewpoint's Java parts run)" 'loader'
$zbLibs = Find-InLibraries $libs "steamapps\workshop\content\$PZ_APP\$ZB_ITEM\mods\ZombieBuddy\libs" 'zbNative.dll'
if (-not $zbLibs) {
    # While Steam is still downloading this is no failure: the app shows its "not finished yet" screen and
    # the next run carries on from here.
    if ($Gui -and -not $allDownloaded -and -not $NoDownload) {
        Emit 'INFO' "ZombieBuddy isn't downloaded yet, so the rest of the setup waits until Steam has finished."
        Emit 'DONE' 'partial'; exit 2
    }
    Fail "ZombieBuddy isn't downloaded yet. Let Steam finish downloading (Steam > Downloads), then $AGAIN."
}
foreach ($f in 'ZombieBuddy.jar', 'zbNative.dll') {
    $src = Join-Path $zbLibs $f; $dst = Join-Path $pz $f
    if (-not (Test-Path -LiteralPath $src)) { Fail "Your ZombieBuddy download is missing $f. Unsubscribe and resubscribe ZombieBuddy in Steam, then $AGAIN." }
    try {
        if ((Test-Path -LiteralPath $dst) -and ((Get-FileHash -LiteralPath $src).Hash -eq (Get-FileHash -LiteralPath $dst).Hash)) { Ok "$f already up to date"; continue }
        Copy-Item -LiteralPath $src -Destination $dst -Force
        Ok "Copied $f into the game folder"
    } catch {
        if ($Gui) { Fail "Couldn't copy $f into the game folder ($pz). Make sure the game is closed, then press Try again. ($($_.Exception.Message))" }
        Fail "Couldn't copy $f into $pz. Right-click $RUN_AGAIN > Run as administrator, then try again. ($($_.Exception.Message))"
    }
}

$VERIFY = "In Steam, right-click Project Zomboid, choose Properties, then Installed Files, then Verify integrity of game files. When Steam has finished, $AGAIN."
if (-not (Test-Path -LiteralPath $json)) { Fail "A game file is missing (ProjectZomboid64.json). $VERIFY" }
$jsonText = [IO.File]::ReadAllText($json)
try { $cfg = $jsonText | ConvertFrom-Json } catch { Fail "A game file is damaged (ProjectZomboid64.json). $VERIFY" }
$newJson = $jsonText; $jsonChanged = $false
if ($cfg.vmArgs -match '^-agentlib:zbNative') { Ok "Play button already starts ZombieBuddy" }
else {
    $re = [regex]'("vmArgs"\s*:\s*\[)'
    if (-not $re.IsMatch($newJson)) { Fail "A game file looks different than expected (ProjectZomboid64.json has no vmArgs list), so nothing in it was changed. $TELL" }
    $newJson = $re.Replace($newJson, ('$1 "' + $ZB_ARG + '",'), 1); $jsonChanged = $true
}
$ramGB = 0
try { $ramGB = [math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB) } catch { }
$mem = @{}
foreach ($k in 'Xmx', 'Xms') {
    $m = ([regex]"-$k(\d+)([mMgG])").Match($newJson)
    if ($m.Success) { $mem[$k] = [long]$m.Groups[1].Value * $(if ($m.Groups[2].Value -match 'g') { 1024 } else { 1 }) }
}
# Without -Xmx, Java lets the game use at least its starting size (-Xms).
$curMB = $(if ($mem.Xmx) { $mem.Xmx } else { $mem.Xms }); $maxMB = $mem.Xmx
if ($ramGB -ge 30) { $wantMB = 8192 } elseif ($ramGB -ge 15) { $wantMB = 6144 } else { $wantMB = $null }
if (-not $ramGB) { Say "  Windows didn't say how much memory this PC has, so the game's memory setting was left as it is." }
else {
    Say "  Your PC has about $ramGB GB of RAM; game memory is $(if ($curMB) { "$curMB MB" } else { 'the default' })."
    if (-not $wantMB) { Warn "This PC has under 16 GB of memory. The server's mod list is heavy (about 500 mods and Viewpoint's 3D models), so the game will probably struggle." }
    elseif ($curMB -gt $wantMB) { Ok "Game memory left at $curMB MB, which is more than the recommended $wantMB MB" }
    elseif ($curMB -eq $wantMB) { Ok "Game memory already at $wantMB MB" }
    else {
        if ($mem.Xmx) { $newJson = ([regex]'-Xmx\d+[mMgG]').Replace($newJson, "-Xmx${wantMB}m") }
        else { $newJson = ([regex]'("vmArgs"\s*:\s*\[)').Replace($newJson, ('$1 "-Xmx' + $wantMB + 'm",'), 1) }
        $jsonChanged = $true; $maxMB = $wantMB
        Ok "Game memory set to the recommended $wantMB MB"
    }
}
if ($maxMB -and $mem.Xms -gt $maxMB) {
    $newJson = ([regex]'-Xms\d+[mMgG]').Replace($newJson, "-Xms${maxMB}m"); $jsonChanged = $true
    Ok "The game's starting memory (-Xms) was above its maximum, and Java doesn't start like that: lowered to $maxMB MB"
}
if ($jsonChanged) {
    $sound = $false; try { $sound = [bool](($newJson | ConvertFrom-Json).vmArgs -match '^-agentlib:zbNative') } catch { }
    if (-not $sound) { Fail "A safety check failed, so ProjectZomboid64.json was NOT changed. $TELL" }
    Backup-Once $json
    [IO.File]::WriteAllText($json, $newJson, $utf8NoBom)
    Ok "Updated ProjectZomboid64.json (Play button)"
}
if (Test-Path -LiteralPath $bat) {
    $batText = [IO.File]::ReadAllText($bat)
    $nl = if ($batText.Contains("`r`n")) { "`r`n" } else { "`n" }
    $lines = $batText -split "\r?\n"; $idx = -1
    for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -match '^\s*@?set\s+"?_JAVA_OPTIONS=') { $idx = $i; break } }
    if ($idx -ge 0 -and $lines[$idx] -match 'zbNative') { Ok "Alternate Launch already starts ZombieBuddy" }
    else {
        Backup-Once $bat
        if ($idx -ge 0) {
            $l = $lines[$idx].TrimEnd(); $q = $l.EndsWith('"'); if ($q) { $l = $l.Substring(0, $l.Length - 1) }
            if ($l -notmatch '=$') { $l += ' ' }; $l += $ZB_ARG; if ($q) { $l += '"' }; $lines[$idx] = $l
        } else {
            $at = 0; for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -match '^\s*@?cd\s') { $at = $i + 1; break } }
            $list = New-Object System.Collections.Generic.List[string]; $list.AddRange([string[]]$lines); $list.Insert($at, "SET _JAVA_OPTIONS=$ZB_ARG"); $lines = $list.ToArray()
        }
        [IO.File]::WriteAllText($bat, ($lines -join $nl), $utf8NoBom)
        Ok "Updated ProjectZomboid64.bat (Alternate Launch)"
    }
}

# ---------------------------------------------------------------- 3. Viewpoint signature
Step "Step 3 of 7: Viewpoint 0.1.7 signature fix" 'fixes'
$vpDir = Mod-Dir $VP_ITEM 'Viewpoint'
if ($vpDir) {
    $vpJar = Join-Path $vpDir 'mods\Viewpoint\42\media\java\client\Viewpoint.jar'
    $zbs = $vpJar + '.zbs'
    if (-not (Test-Path -LiteralPath $zbs)) { Ok "No Viewpoint.jar.zbs to remove" }
    elseif ((Test-Path -LiteralPath $vpJar) -and (Sha1 $vpJar) -eq $VP017_JAR_SHA1) {
        if (Test-Path -LiteralPath ($zbs + $SUFFIX)) { Remove-Item -LiteralPath ($zbs + $SUFFIX) }
        Move-Item -LiteralPath $zbs -Destination ($zbs + $SUFFIX)
        Ok "Moved aside Viewpoint.jar.zbs (stops ZombieBuddy's 'Invalid signature' block)"
    } else { Warn "Viewpoint has been updated since 0.1.7, so its signature file was left alone. If ZombieBuddy says 'Invalid signature', tell Trevor." }
}

# ---------------------------------------------------------------- 4. Interface patch
Step "Step 4 of 7: Viewpoint - Interface fix for Viewpoint 0.1.7" 'fixes'
$uiDir = Mod-Dir $UI_ITEM 'Viewpoint - Interface'
if ($uiDir) { Apply-JarPatch $uiDir 'ViewpointUI-for-Viewpoint-0.1.7' 'Viewpoint - Interface' @($OLD_UI_SUFFIX) }

# 4b. True Ballistics: the aim-freeze fix (the game could hang for good when Recoil & ADS's kick threw the
# gun sight to an impossible spot) used to be a changed class inside True Ballistics' jar. It is now our
# own add-on, RVFriendsTBFreezeFix, copied to Zomboid\mods in step 1: it changes no file of True
# Ballistics, so a Steam update of that mod no longer removes the fix. A jar an earlier setup changed goes
# back to the author's original, from the backup made at the time and only when that backup is the
# author's 1.4.9 file. Any other jar is left exactly as it is.
$tbDir = Item-Dir $TB_ITEM
$tbJar = $(if ($tbDir) { Join-Path $tbDir 'mods\ViewpointTrueBallistics\42\media\java\ViewpointTrueBallistics.jar' } else { $null })
if (-not $tbJar -or -not (Test-Path -LiteralPath $tbJar)) { Say "  True Ballistics isn't downloaded yet (nothing to do for it here)." }
else {
    $tbBak = $tbJar + $SUFFIX; $tbOurs = Test-TbOurs $tbJar
    if ($null -eq $tbOurs) { Warn "True Ballistics: its file couldn't be read, so it was left as it is. If the game has trouble with it, unsubscribe from True Ballistics in Steam and subscribe again." }
    elseif (-not $tbOurs) {
        # The author's own file (1.4.9 or newer). A leftover backup of ours would only confuse a later undo.
        if (Test-Path -LiteralPath $tbBak) { Remove-Item -LiteralPath $tbBak -Force }
        Ok "True Ballistics: the author's own file is in place (the freeze fix is our separate add-on now)"
    }
    elseif ((Test-Path -LiteralPath $tbBak) -and (Sha1 $tbBak) -eq $TB_ORIGINAL_SHA1) {
        Copy-Item -LiteralPath $tbBak -Destination $tbJar -Force
        if ((Sha1 $tbJar) -ne $TB_ORIGINAL_SHA1) { Fail "True Ballistics: couldn't put the author's original file back. $TELL" }
        Remove-Item -LiteralPath $tbBak -Force
        Ok "True Ballistics: put the author's original file back (the freeze fix is our separate add-on now)"
    }
    else { Ok "True Ballistics: still has our earlier fix inside and there is no original to put back, so it was left as it is (it works the same with the add-on)" }
}

# 4c. Nick's Rideable Elevators: switch off its panel scan (call-button lights). Under Viewpoint those
# lights show as two white dots sliding along the screen edge, and the scan costs ~7 ms per update
# indoors. Calling and riding elevators still work. Only added if the mod still has the switch it uses.
$nreDir = Mod-Dir $NRE_ITEM "Nick's Rideable Elevators"
if ($nreDir) {
    $luaDir = Join-Path $nreDir 'mods\NicksRideableElevators\common\media\lua\client\NicksRideableElevators'
    $dst = Join-Path $luaDir $NRE_PATCH
    $src = Join-Path $PSScriptRoot $NRE_PATCH
    $scan = Join-Path $luaDir 'NRE_Scan.lua'
    if (-not (Test-Path -LiteralPath $src)) { Fail-Missing $NRE_PATCH }
    $inPlace = (Test-Path -LiteralPath $dst) -and ((Get-FileHash -LiteralPath $dst).Hash -eq (Get-FileHash -LiteralPath $src).Hash)
    if (-not (Test-Path -LiteralPath $scan) -or -not (Select-String -LiteralPath $scan -SimpleMatch 'Scan.suspended' -Quiet)) { Warn "Nick's Rideable Elevators has changed, so its panel-scan fix $(if ($inPlace) { 'may no longer work' } else { 'was skipped' }). Tell Trevor." }
    elseif ($inPlace) { Ok "Elevators panel-scan fix already in place" }
    else {
        Backup-Once $dst
        Copy-Item -LiteralPath $src -Destination $dst -Force
        Ok "Elevators panel-scan fix added (no white dots, less lag indoors)"
    }
}

# ---------------------------------------------------------------- 5. clothing mask PNGs
Step "Step 5 of 7: clothing images Viewpoint 0.1.7 can't read (can take a minute)" 'fixes'
Add-Type -AssemblyName System.Drawing
$fixed = 0; $failed = 0; $seen = 0
foreach ($it in $PNG_ITEMS.Keys) {
    $root = Mod-Dir $it $PNG_ITEMS[$it]
    if (-not $root) { continue }
    $seen++
    $maskDirs = @(Get-ChildItem -LiteralPath $root -Recurse -Directory -ErrorAction SilentlyContinue | Where-Object { $_.FullName.Substring($root.Length) -match '(?i)mask' })
    foreach ($f in @($maskDirs | ForEach-Object { Get-ChildItem -LiteralPath $_.FullName -File -Filter *.png -ErrorAction SilentlyContinue })) {
        try {
            $hdr = New-Object byte[] 29
            $fs = [IO.File]::OpenRead($f.FullName); try { $null = $fs.Read($hdr, 0, 29) } finally { $fs.Close() }
            if ($hdr[1] -ne 0x50 -or $hdr[24] -ge 8) { continue }
            $bak = $f.FullName + '.pre-vp017-backup'
            Copy-Item -LiteralPath $f.FullName -Destination $bak -Force
            $src = [System.Drawing.Image]::FromFile($bak)
            $bmp = New-Object System.Drawing.Bitmap($src.Width, $src.Height, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
            $g = [System.Drawing.Graphics]::FromImage($bmp)
            $g.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceCopy
            $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
            $g.DrawImage($src, 0, 0, $src.Width, $src.Height)
            $g.Dispose(); $src.Dispose()
            $bmp.Save($f.FullName, [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
            $fixed++
        } catch { $failed++ }
    }
}
if ($fixed -gt 0) { Ok "Re-saved $fixed clothing mask image(s) in a format Viewpoint can read" } elseif ($seen -gt 0) { Ok "Clothing mask images already OK" }
if ($failed -gt 0) { Warn "$failed image(s) couldn't be re-saved. Viewpoint may switch off near some jackets; tell Trevor." }

# ---------------------------------------------------------------- 6. ZombieBuddy approvals
Step "Step 6 of 7: ZombieBuddy approvals for the server's Java mods" 'approve'
function Read-ModInfo($path) {
    $h = @{}
    foreach ($l in [IO.File]::ReadAllLines($path)) { $i = $l.IndexOf('='); if ($i -gt 0) { $k = $l.Substring(0, $i).Trim().ToLower(); if (-not $h.ContainsKey($k)) { $h[$k] = $l.Substring($i + 1).Trim() } } }
    return $h
}
if (-not $approve) {
    if ($Gui) { Warn "You chose to approve the server's mods yourself. The game asks about each one the first time: choose Yes and tick remember." }
    else { Warn "Skipped (you said no at the start). ZombieBuddy will ask in game." }
}
else {
    $want = @{}; foreach ($m in $serverMods) { $want[$m] = $true }
    $jars = @()   # each: @{ id; item; hash }
    $hashOf = @{}
    foreach ($id in $ids) {
        $root = Item-Dir $id; if (-not $root) { continue }
        $modsRoot = Join-Path $root 'mods'; if (-not (Test-Path -LiteralPath $modsRoot)) { continue }
        foreach ($mi in (Get-ChildItem -LiteralPath $modsRoot -Recurse -Depth 2 -File -Filter 'mod.info' -ErrorAction SilentlyContinue)) {
            $info = Read-ModInfo $mi.FullName
            $mid = $info['id']; $jf = $info['javajarfile']
            if (-not $mid -or -not $jf -or -not $want.ContainsKey($mid)) { continue }
            $jf = $jf.Replace('/', '\').TrimStart('\')
            # The jar can sit next to this mod.info or in a sibling version folder (42, 42.x, common).
            $modDir = $mi.Directory.FullName
            $top = $modDir; while ((Split-Path $top -Parent) -ne $modsRoot -and (Split-Path $top -Parent)) { $top = Split-Path $top -Parent }
            $cands = @((Join-Path $modDir $jf), (Join-Path $top $jf))
            foreach ($d in (Get-ChildItem -LiteralPath $top -Directory -ErrorAction SilentlyContinue)) { $cands += (Join-Path $d.FullName $jf) }
            foreach ($c in ($cands | ForEach-Object { try { [IO.Path]::GetFullPath($_) } catch {} } | Select-Object -Unique)) {
                if (-not $hashOf.ContainsKey($c)) { $hashOf[$c] = $(if (Test-Path -LiteralPath $c -PathType Leaf) { (Get-FileHash -LiteralPath $c -Algorithm SHA256).Hash.ToLower() }) }
                if ($hashOf[$c]) { $jars += @{ id = $mid; item = [int64]$id; hash = $hashOf[$c] } }
            }
        }
    }
    # Our own add-ons in Zomboid\mods have no Workshop number. ZombieBuddy (checked in 2.3.4) looks a decision
    # up by the jar's fingerprint alone, so they get an entry too, without that number, and only when the
    # jar in the mods folder is exactly the one in this download.
    foreach ($lmod in $LOCAL_MODS) {
        if (-not $want.ContainsKey($lmod.id)) { continue }
        $mi = Join-Path $PSScriptRoot "$($lmod.id)\42\mod.info"
        if (-not (Test-Path -LiteralPath $mi)) { continue }
        $jf = (Read-ModInfo $mi)['javajarfile']; if (-not $jf) { continue }
        $jf = $jf.Replace('/', '\').TrimStart('\')
        $ours = Join-Path $PSScriptRoot "$($lmod.id)\42\$jf"
        $theirs = Join-Path $zomboidDir "mods\$($lmod.id)\42\$jf"
        if (-not (Test-Path -LiteralPath $ours -PathType Leaf) -or -not (Test-Path -LiteralPath $theirs -PathType Leaf)) { continue }
        $jh = (Get-FileHash -LiteralPath $theirs -Algorithm SHA256).Hash.ToLower()
        if ($jh -eq (Get-FileHash -LiteralPath $ours -Algorithm SHA256).Hash.ToLower()) { $jars += @{ id = $lmod.id; item = $null; hash = $jh } }
    }
    $data = $null; $leave = $false
    $raw = $(if (Test-Path -LiteralPath $zbApprovals) { [IO.File]::ReadAllText($zbApprovals) })
    if ("$raw".Trim()) {
        try { $data = $raw | ConvertFrom-Json } catch {}
        if ($data -isnot [System.Management.Automation.PSCustomObject]) { Warn "Your ZombieBuddy approvals file couldn't be read, so it wasn't changed. ZombieBuddy will ask in game."; $leave = $true }
        elseif (($data.formatVersion -as [int]) -gt 2) { Warn "Your ZombieBuddy approvals file is in a newer form than this setup knows (format $($data.formatVersion)), so it wasn't changed. ZombieBuddy will ask about each mod in game: choose Yes and tick remember. Tell Trevor."; $leave = $true }
    }
    if (-not $leave) {
        $entries = New-Object System.Collections.ArrayList
        if ($data -and $data.mods) { foreach ($e in @($data.mods)) { [void]$entries.Add($e) } }
        $added = 0; $flipped = 0; $seenHash = @{}
        foreach ($j in $jars) {
            if ($seenHash.ContainsKey($j.hash)) { continue }; $seenHash[$j.hash] = $true
            $old = @($entries | Where-Object { $_.jar_hash -eq $j.hash })
            if ($old.Count -gt 0) {
                foreach ($o in $old) { if ($o.PSObject.Properties['decision'] -and -not $o.decision) { $o.decision = $true; $flipped++ } }
                continue
            }
            $entry = [ordered]@{ id = $j.id }
            if ($j.item) { $entry['workshop_id'] = $j.item }     # our own add-ons have none: the field is left out
            $entry['jar_hash'] = $j.hash; $entry['decision'] = $true; $entry['time'] = (Get-Date).ToUniversalTime().ToString("yyyy-MM-dd'T'HH:mm:ss'Z'")
            [void]$entries.Add([pscustomobject]$entry)
            $added++
        }
        if ($added -eq 0 -and $flipped -eq 0) { Ok "All $($seenHash.Count) Java mod files on the server list were already approved" }
        else {
            Backup-Once $zbApprovals
            $out = $(if ($data) { $data } else { [pscustomobject][ordered]@{ formatVersion = 2 } })
            $out | Add-Member -NotePropertyName mods -NotePropertyValue @($entries.ToArray()) -Force
            $text = $out | ConvertTo-Json -Depth 32
            try { $null = $text | ConvertFrom-Json } catch { Fail "A safety check failed, so the ZombieBuddy approvals were NOT changed. $TELL" }
            [IO.File]::WriteAllText($zbApprovals, $text, $utf8NoBom)
            Ok "Approved $added Java mod file(s) for ZombieBuddy$(if ($flipped) { " (and switched $flipped earlier 'No' answer(s) to Yes)" })"
        }
    }
}

# ---------------------------------------------------------------- 7. settings
Step "Step 7 of 7: game settings" 'settings'
# 7a. main-menu mods: the server's whole list, in the server's order, ZombieBuddy first.
# Body, face and texture mods (Tomb's body, Spongie's customisation, Slop faces) only load when
# the game starts, so they must be ticked here before joining. Ticking the whole list covers them all.
$want = @($serverMods)
$existing = @(); $mapsBlock = "maps`r`n{`r`n}"
if (Test-Path -LiteralPath $modsTxt) {
    $t = [IO.File]::ReadAllText($modsTxt)
    $existing = @([regex]::Matches($t, '(?m)^\s*mod\s*=\s*([^,\r\n]+),') | ForEach-Object { $_.Groups[1].Value.Trim() })
    $mm = [regex]::Match($t, '(?s)maps\s*\{.*?\}'); if ($mm.Success) { $mapsBlock = $mm.Value }
}
$missingMods = @($want | Where-Object { $existing -notcontains $_ })
$zbFirst = ($existing.Count -gt 0 -and $existing[0] -eq 'ZombieBuddy')
if ($isHost) { Ok "Host PC (RVFriendsSPMP.ini found): your main-menu Mods list was left as it is" }
elseif ($missingMods.Count -eq 0 -and $zbFirst) { Ok "Main-menu Mods list already has all $($want.Count) server mods ticked" }
else {
    $final = @($want)
    $body = "VERSION = 1,`r`n`r`nmods`r`n{`r`n" + (($final | ForEach-Object { "    mod = $_," }) -join "`r`n") + "`r`n}`r`n`r`n" + $mapsBlock + "`r`n"
    Backup-Once $modsTxt
    [IO.File]::WriteAllText($modsTxt, $body, $utf8NoBom)
    Ok "Ticked all $($want.Count) server mods in the main-menu Mods list (your earlier list is backed up)"
}

# 7b. Viewpoint: its own inventory screen off, so Interface's opens on Tab
function Set-Prop($file, $key, $value) {
    $lines = @(); if (Test-Path -LiteralPath $file) { $lines = @([IO.File]::ReadAllLines($file)) }
    $found = $false
    for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -match "^$([regex]::Escape($key))=") { if ($lines[$i] -eq "$key=$value") { return $false }; $lines[$i] = "$key=$value"; $found = $true } }
    if (-not $found) { $lines += "$key=$value" }
    Backup-Once $file
    [IO.File]::WriteAllLines($file, [string[]]$lines, $utf8NoBom)
    return $true
}
$c1 = Set-Prop $props 'inventory.screen' 'false'   # may create the file: Viewpoint fills in the rest itself
$c2 = Set-Prop $props 'inventory.vanillaKeys' 'false'
if ($c1 -or $c2) { Ok "Viewpoint's own inventory screen turned off (Interface's opens instead)" } else { Ok "Viewpoint inventory settings already set" }
if (Set-Prop $props 'roofs.perBuilding' 'false') { Ok "Viewpoint Roofs: per-building roofs off (avoids the first-person roof crash)" } else { Ok "Viewpoint roof setting already set" }

# 7c. Viewpoint Interface: Interaction style = Vanilla (Viewpoint 0.1.7's own interaction menu)
$o = @(); if (Test-Path -LiteralPath $modOpts) { $o = @([IO.File]::ReadAllLines($modOpts)) }
if ($o -contains $UI_OPTION) { Ok "Viewpoint Interface interaction style already Vanilla" }
else {
    Backup-Once $modOpts
    $o = @($o | Where-Object { $_ -notlike 'combobox|VPInterface|interactStyle|*' }) + $UI_OPTION
    [IO.File]::WriteAllLines($modOpts, [string[]]$o, $utf8NoBom)
    Ok "Viewpoint Interface interaction style set to Vanilla"
}
# 7d. Nick's Rideable Elevators: floor signs off (they rely on the panel scan switched off in 4c)
if ($o -contains $SIGN_OPTION) { Ok "Elevators floor signs already off" }
else {
    Backup-Once $modOpts
    $o = @($o | Where-Object { $_ -notlike 'tickbox|NicksRideableElevators|floorSign|*' }) + $SIGN_OPTION
    [IO.File]::WriteAllLines($modOpts, [string[]]$o, $utf8NoBom)
    Ok "Elevators floor signs turned off"
}

# ---------------------------------------------------------------- summary
Took
Say ""
$check = $true
try { if (-not (([IO.File]::ReadAllText($json) | ConvertFrom-Json).vmArgs -match '^-agentlib:zbNative')) { $check = $false } } catch { $check = $false }
if (-not $check) { Fail "ProjectZomboid64.json doesn't start ZombieBuddy. $TELL" }
if (-not $allDownloaded -and -not $NoDownload) {
    if ($Gui) { Emit 'DONE' 'partial'; exit 2 }
    Say "=============================================================" 'Yellow'
    Say "  Partly done. Run $RUN_AGAIN again once Steam has" 'Yellow'
    Say "  finished downloading; it only does what's left." 'Yellow'
    Say "=============================================================" 'Yellow'
    exit 2
}
if ($Gui) { Emit 'DONE' 'ok'; exit 0 }
Say "=============================================================" 'Green'
Say "  All set. Now:" 'Green'
Say "=============================================================" 'Green'
Say "  1. Start Project Zomboid with Steam's normal Play button."
Say "     Top-left of the loading screen should say 'ZombieBuddy ... loaded'."
if (-not $approve) {
    Say "  2. Small ZombieBuddy windows ask to allow each Java mod. Click YES and tick remember."
} else {
    Say "  2. The first start takes a few minutes (about 500 mods load). No pop-ups should appear;"
    Say "     if one does (a mod updated since), click YES and tick remember."
}
Say "  3. Join Trevor: Join > Favorites > RV Friends SP Multiplayer (first time: see the READ ME)."
Say ""
Say "  Run $RUN_AGAIN before you play: it picks up Trevor's latest mod list and fixes."
Say ""
exit 0
