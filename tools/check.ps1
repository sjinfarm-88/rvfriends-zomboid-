# Checks run before a change goes out to players; GitHub runs all of them (.github\workflows\check.yml).
# What each switch proves, and where it may run: docs\MAINTAINING.md, "Tests (tools/check.ps1)".
param([string]$Screens = '', [switch]$Starts, [switch]$FirstStart, [string]$StartShots = '', [switch]$Access, [switch]$Helper, [string]$HelperShots = '', [switch]$HostStart, [switch]$HostAgent, [switch]$HostDesk, [switch]$EchoScreens, [string]$Exe = '', [switch]$ExeStart, [switch]$ExeParts)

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
function Read-Port($path) {
    foreach ($wait in 1..300) { if (Read-All $path) { return (Read-All $path) }; Start-Sleep -Milliseconds 200 }
    throw "the program this test talks to had not started after a minute ($path)"
}
$arrivedLast = 0
function Extend-WhileDownloading($until, $seconds) {
    $arrived = [long](Get-Item -LiteralPath ([IO.Path]::Combine("$env:RVF_BASE", 'download.zip')) -ErrorAction SilentlyContinue).Length
    if ($arrived -eq $script:arrivedLast) { return $until }
    $script:arrivedLast = $arrived
    return (Get-Date).AddSeconds($seconds)
}
function Use-BadLine($python, $where, [scriptblock]$run) {
    $proxyKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings'
    $proxyBefore = Get-ItemProperty -LiteralPath $proxyKey
    $portFile = Join-Path ([IO.Path]::GetTempPath()) ('bad line ' + [Guid]::NewGuid().ToString('N') + '.txt')
    $badLine = Start-Process -FilePath $python -ArgumentList ('"' + (Join-Path $PSScriptRoot 'bad_line.py') + '" "' + $portFile + '" ' + $where) -WindowStyle Hidden -PassThru
    try {
        Set-ItemProperty -LiteralPath $proxyKey -Name ProxyServer -Value "127.0.0.1:$(Read-Port $portFile)"
        Set-ItemProperty -LiteralPath $proxyKey -Name ProxyEnable -Value 1 -Type DWord
        return & $run
    } finally {
        Set-ItemProperty -LiteralPath $proxyKey -Name ProxyEnable -Value ([int]$proxyBefore.ProxyEnable) -Type DWord
        if ($null -eq $proxyBefore.ProxyServer) { Remove-ItemProperty -LiteralPath $proxyKey -Name ProxyServer -ErrorAction SilentlyContinue }
        else { Set-ItemProperty -LiteralPath $proxyKey -Name ProxyServer -Value $proxyBefore.ProxyServer }
        Stop-Process -Id $badLine.Id -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath $portFile -Force -ErrorAction SilentlyContinue
    }
}

Write-Host "PowerShell $($PSVersionTable.PSVersion)"
# Plain ASCII: Windows PowerShell 5.1 misreads other characters in a file without a BOM.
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

# Other authors' jars never go in. ZombieBuddy approves a jar by its SHA-256, so each of ours is pinned here.
$OUR_JARS = @{
    'mods\Weapons\RVFTBFreezeFix\42\media\java\RVFTBFreezeFix.jar' = 'd3be5744eb88fddd1705b1d572004eb832de31ea000a8f2b3f260aa8323fc50e'
    'mods\Interface\RVFHeldItemsFix\42\media\java\client\RVFHeldItemsFix.jar' = '2808bbd4725c5096fbc4af0081c8d1b79118e56befc038b8eb38d019da00f359'
    'mods\Weapons\RVFRecoil\42\media\java\client\RVFRecoil.jar' = 'ab6b97911090aa569c83f09376ab13dbb65e6291d9c6e156096529e45a604316'
    'mods\Vehicles\RVFDrivingView\42\media\java\client\RVFDrivingView.jar' = 'ee633a6f886b9e0ba3e9963f3ebcd5cccba07099790b2012d5316f34f26aa21f'
    'mods\Vehicles\RVFRoadworthy\42\media\java\client\RVFRoadworthy.jar' = '54afa6b8c4642cf5273854da36ff3ac500742fe39fc4831d0681d277892d7aa6'
    'mods\Fixes\RVFScriptFiles\42\media\java\RVFScriptFiles.jar' = '2c3f6d51ec68e578ba26c506f343605481ed7539b32d2e1eb1e428b3490e094b'
    'mods\Fixes\RVFCompat\42\media\java\RVFCompat.jar' = 'f86dcb53f0c30152d534949cb44167e91b5f47e13f9f969c1b7a5bc285355d35'
    'mods\Fixes\RVFRoofEaves\42\media\java\client\RVFRoofEaves.jar' = 'ee5851a344bcc30f7d0fbd808ace9f9fed072869aad5e0e81cc1241fa869984c'
    'mods\Vehicles\RVFSeatBelts\42\media\java\RVFSeatBelts.jar' = 'ec008e91f2b2e109eed7b82ecdc6d57a72e8e67ce1f49f43db3209a29581dc48'
    'mods\Interface\RVFUI\42\media\java\client\RVFUI.jar' = 'a7e3448273ffa474e07ec4f8459984653ee33fdd2aba27868c9c103a6ad55c82'
    'mods\Interface\RVFRadial\42\media\java\client\RVFRadial.jar' = '86bf0dc3dea96fcd64056b214953130f1b860038e6408bfafd3854414d89565f'
    'gui\RVFriendsHostAgent.jar' = 'ceb92de7d36a65b6efbfaaf858952d088b4912d3dacc654027c9c32621c09558'
}
foreach ($f in (Get-ChildItem -LiteralPath $root -Recurse -File | Where-Object { $_.Extension -eq '.jar' -and $_.FullName -notmatch '\\\.git\\' })) {
    $rel = $f.FullName.Substring($root.Length + 1)
    if (-not $OUR_JARS.ContainsKey($rel)) { Bad "$rel is a jar that isn't one of ours: other authors' jars must not be in here" }
    elseif ((Hash256 $f.FullName) -ne $OUR_JARS[$rel]) { Bad "$rel has changed: its fingerprint isn't the one written in tools\check.ps1" }
    else { Good "$rel is our own add-on, byte for byte as tested" }
}
foreach ($k in @($OUR_JARS.Keys)) { if (-not (Test-Path -LiteralPath (Join-Path $root $k))) { Bad "$k is missing" } }
if ([IO.File]::ReadAllText((Join-Path $root 'gui\RVFriendsApp.ps1')) -match "(?m)^\`$HOST_AGENT_SHA256\s*=\s*'([0-9a-fA-F]{64})'") {
    Check ($Matches[1].ToLower() -eq $OUR_JARS['gui\RVFriendsHostAgent.jar']) 'the app expects exactly the host add-on that is in gui\ (its fingerprint in gui\RVFriendsApp.ps1)'
} else { Bad 'gui\RVFriendsApp.ps1 no longer names the fingerprint of the host add-on ($HOST_AGENT_SHA256)' }
$listedMods = @(([IO.File]::ReadAllText((Join-Path $root 'installer\playset-mods.txt'))).Trim() -split ';' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
$setupText = [IO.File]::ReadAllText((Join-Path $root 'installer\RVFriendsAllInOne.ps1'))
$ourModDirs = @(Get-ChildItem -LiteralPath (Join-Path $root 'mods') -Directory | ForEach-Object { Get-ChildItem -LiteralPath $_.FullName -Directory })
foreach ($d in $ourModDirs) {
    $mi = Join-Path $d.FullName '42\mod.info'
    if (-not (Test-Path -LiteralPath $mi)) { continue }
    $modId = ("" + (Get-Content -LiteralPath $mi | Where-Object { $_ -like 'id=*' } | Select-Object -First 1) -replace '^id=', '').Trim()
    if ($modId -ne $d.Name) { Bad "mods\$($d.Parent.Name)\$($d.Name): its mod.info says id=$modId, which must be the folder's name" }
    elseif ($listedMods -notcontains $modId) { Bad "our mod $modId is bundled but isn't on the mod list (installer\playset-mods.txt)" }
    elseif ($setupText -notmatch ("id\s*=\s*'" + [regex]::Escape($modId) + "'")) { Bad "our mod $modId is bundled but the setup doesn't install it (`$LOCAL_MODS in installer\RVFriendsAllInOne.ps1)" }
    else { Good "our mod $modId is bundled, on the mod list and installed by the setup" }
}
foreach ($d in $ourModDirs) {
    $mi = Join-Path $d.FullName '42\mod.info'
    if (("" + (Read-All $mi)) -notmatch '(?m)^javaJarFile=') { continue }
    $inInfo = Find-Text $mi '(?m)^modversion=(\S+)'
    $mains = @(Get-ChildItem -LiteralPath (Join-Path $d.FullName '42\src') -Recurse -File -Filter 'Main.java' -ErrorAction SilentlyContinue)
    $inJava = $(if ($mains.Count -eq 1) { Find-Text $mains[0].FullName 'String VERSION = "([^"]+)"' } else { '' })
    if ($inInfo -and $inInfo -ceq $inJava) { Good "$($d.Name) is version $inInfo in its mod.info and in what its jar prints (VERSION in its Main.java)" }
    else { Bad "$($d.Name) is version '$inInfo' in its mod.info but '$inJava' in what its jar prints (VERSION in its Main.java): the two must be the same" }
}
foreach ($list in @(Get-ChildItem -LiteralPath (Join-Path $root 'installer\models') -Filter *.txt -ErrorAction SilentlyContinue)) {
    $mod = $ourModDirs | Where-Object { $_.Name -ceq $list.BaseName }
    if (-not $mod) { Bad "installer\models\$($list.Name) names the big models of a mod that is not in mods\"; continue }
    $twice = @([IO.File]::ReadAllLines($list.FullName) | Where-Object { $_.StartsWith('file ') } | ForEach-Object { $_.Split([char[]]' ', 7)[6] } | Where-Object { Test-Path -LiteralPath (Join-Path $mod.FullName $_) })
    Check (-not $twice.Count) "no big model of $($mod.Name) is in its folder too$(if ($twice.Count) { ": $($twice -join ', ')" })"
}
$agentInJava = Find-Text (Join-Path $root 'hostagent\src\rvfriends\hostagent\HostAgent.java') 'String VERSION = "([^"]+)"'
$agentInJar = Find-Text (Join-Path $root 'hostagent\MANIFEST.MF') '(?m)^Implementation-Version:\s*(\S+)'
if ($agentInJava -and $agentInJava -ceq $agentInJar) { Good "the host add-on is version $agentInJava in its source and in the manifest its jar is built with (hostagent\MANIFEST.MF)" }
else { Bad "the host add-on is version '$agentInJava' in its source (VERSION in HostAgent.java) but '$agentInJar' in hostagent\MANIFEST.MF: the two must be the same" }
$liftsInJar = @([regex]::Matches((Find-Text (Join-Path $root 'mods\Fixes\RVFCompat\42\src\rvfriends\compat\VersionCaps.java') 'MOD_IDS = Set\.of\(([^)]*)\)'), '"([^"]+)"') | ForEach-Object { $_.Groups[1].Value } | Sort-Object)
$liftsInDesk = @([regex]::Matches((Find-Text (Join-Path $root 'gui\RVFriendsHost.ps1') '(?m)^\$DESK_COMPAT_LIFTS\s*=\s*([^#\r\n]*)'), "'([^']+)'") | ForEach-Object { $_.Groups[1].Value } | Sort-Object)
if ($liftsInJar.Count -gt 0 -and ($liftsInJar -join ', ') -ceq ($liftsInDesk -join ', ')) { Good "the host desk expects RVFCompat to load the same $($liftsInJar.Count) mods its jar lets load ($($liftsInJar -join ', '))" }
else { Bad "the host desk (`$DESK_COMPAT_LIFTS in gui\RVFriendsHost.ps1) must name the mods that RVFCompat lets load (MOD_IDS in VersionCaps.java): the desk names '$($liftsInDesk -join ', ')', the jar '$($liftsInJar -join ', ')'" }
$fixesAt = [Array]::IndexOf($listedMods, 'RVFFixes')
foreach ($first in 'SWMG', 'Fletcher', 'LetMeDrive') {
    $at = [Array]::IndexOf($listedMods, $first)
    if ($at -ge 0 -and $at -lt $fixesAt) { Good "on the mod list $first comes before RVFFixes, which wraps a function of it (the game loads the mods' Lua in the list's order)" }
    else { Bad "on the mod list (installer\playset-mods.txt) $first must come before RVFFixes, which wraps a function of it: the game loads the mods' Lua in the list's order" }
}
$scriptsDir = Join-Path $root 'mods\Fixes\RVFFixes\42\media\scripts'
$vanScripts = @(Get-ChildItem -LiteralPath $scriptsDir -Recurse -File -Filter '*.txt' | Where-Object { (Read-All $_.FullName) -match '(?m)^\s*model\s+MZL_' })
if ($vanScripts.Count -eq 0) { Bad 'RVFFixes has no script any more that changes a model of Motorious Zone Interiors (model MZL_... in mods\Fixes\RVFFixes\42\media\scripts): the cargo van''s size fix is gone' }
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
if ($Exe) { $Exe = (Resolve-Path -LiteralPath $Exe).Path }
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
            if ($Exe) { $drawn = (Start-Process -FilePath $Exe -ArgumentList ('-Shot "' + $Screens + '" -Theme ' + $t) -Wait -PassThru).ExitCode }
            else { & $ps -NoProfile -ExecutionPolicy Bypass -File $appFile -Shot $Screens -Theme $t; $drawn = $LASTEXITCODE }
            if ($drawn -eq 0) { Good "every screen draws ($t)" } else { Bad "drawing the screens failed ($t)" }
        }
    } finally {
        [Environment]::SetEnvironmentVariable('RVF_BASE', $shotKeep)
        Remove-Item -LiteralPath $shotBase -Recurse -Force -ErrorAction SilentlyContinue
    }
    if (-not $ownBaseThere) { Check (-not (Test-Path -LiteralPath $ownBase)) "drawing the screens left this PC without the app's own folder, as it was ($ownBase)" }
    if ($EchoScreens) { Write-Pictures $Screens }
}

# ---- windows on screen (used by -Starts, -FirstStart, -Access and -HostStart)
if ($Starts -or $FirstStart -or $Access -or $HostStart -or $ExeStart) {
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
    # Console or Windows Terminal windows that weren't there before: the app must never leave one behind.
    $CONSOLE_KINDS = @{ 'ConsoleWindowClass' = 'a console window'; 'CASCADIA_HOSTING_WINDOW_CLASS' = 'a Windows Terminal window' }
    function Get-NewConsoles($handlesBefore) {
        return @(Get-ScreenWindows | Where-Object { $CONSOLE_KINDS.ContainsKey($_.Class) -and $handlesBefore -notcontains $_.Handle })
    }
    function Tell-Consoles($list) {
        return (@($list | ForEach-Object { $CONSOLE_KINDS[$_.Class] + $(if ($_.Min) { ' in the taskbar' } else { ' on screen' }) + " titled '" + $_.Title + "'" }) -join '; ')
    }
    function Get-MarkedApps($mark) {
        if ($Exe) { return @(Get-CimInstance Win32_Process -Filter "Name = 'RVFriends.exe'" | Where-Object { "$($_.ExecutablePath) $($_.CommandLine)" -like "*$mark*" }) }
        return @(Get-CimInstance Win32_Process -Filter "Name = 'powershell.exe'" | Where-Object { $_.CommandLine -like "*$mark*RVFriendsApp.ps1*" })
    }
    function Stop-MarkedApps($mark) {
        $stopped = @(Get-MarkedApps $mark | ForEach-Object { Get-Process -Id $_.ProcessId -ErrorAction SilentlyContinue })
        foreach ($proc in $stopped) { try { $null = $proc.Handle } catch {}; try { $proc.Kill() } catch {} }
        foreach ($proc in $stopped) { try { [void]$proc.WaitForExit(5000) } catch {} }
    }
    $SHORT_WAIT_SECONDS = 10
    $script:missedInARow = 0
    function Wait-AppWindow($mark, $titleLike, $seconds) {
        $found = @{ Started = $false; Seen = $false; Minimized = $false; Front = $false; Title = ''; ProcId = 0; Handle = [long]0; CutShort = '' }
        if ($script:missedInARow -ge 2 -and $seconds -gt $SHORT_WAIT_SECONDS) {
            $seconds = $SHORT_WAIT_SECONDS
            $found.CutShort = " (waited only $SHORT_WAIT_SECONDS seconds for it, because the two windows before it never showed)"
        }
        $waitUntil = (Get-Date).AddSeconds($seconds)
        while ((Get-Date) -lt $waitUntil) {
            Start-Sleep -Milliseconds 500
            $waitUntil = Extend-WhileDownloading $waitUntil $seconds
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
    # What a screen reader gets: every control Windows reports through UI Automation; the app's own (WPF) only.
    Add-Type -AssemblyName UIAutomationClient
    Add-Type -AssemblyName UIAutomationTypes
    function Get-UiaControls($handle) {
        $uiaTop = [System.Windows.Automation.AutomationElement]::FromHandle([IntPtr]$handle)
        $uiaAll = $uiaTop.FindAll([System.Windows.Automation.TreeScope]::Descendants, [System.Windows.Automation.Condition]::TrueCondition)
        $uiaList = @()
        foreach ($el in $uiaAll) {
            try {
                $cur = $el.Current
                # Not the title bar, and not the folded-away parts of other screens (Windows marks those as off screen).
                if ("$($cur.FrameworkId)" -ne 'WPF' -or $cur.IsOffscreen) { continue }
                $uiaList += [pscustomobject]@{ Element = $el; Kind = ($cur.ControlType.ProgrammaticName -replace '^ControlType\.', ''); Name = "$($cur.Name)".Trim()
                    Id = "$($cur.AutomationId)"; Keys = "$($cur.AccessKey)"; Focusable = [bool]$cur.IsKeyboardFocusable; Enabled = [bool]$cur.IsEnabled; Help = "$($cur.HelpText)".Trim() }
            } catch {}
        }
        return $uiaList
    }
    $UIA_WORDS = @{ Button = 'button'; CheckBox = 'tick box'; RadioButton = 'choice'; Hyperlink = 'link'; Edit = 'text box'; ComboBox = 'drop-down list'; Slider = 'slider'; ProgressBar = 'progress bar'; Image = 'picture' }
    $UIA_KEYBOARD = 'Button', 'CheckBox', 'RadioButton', 'Hyperlink', 'Edit', 'ComboBox', 'Slider'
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
    function Press-Button($handle, $name) {
        $match = @(Get-UiaControls $handle | Where-Object { $_.Kind -eq 'Button' -and $_.Name -eq $name -and $_.Enabled })
        if ($match.Count -eq 0) { return $false }
        $match[0].Element.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke()
        return $true
    }
    function Test-StillDownload($python, $mark, $logFile, [scriptblock]$start) {
        Remove-Item -LiteralPath $logFile -Force -ErrorAction SilentlyContinue
        $ends = Use-BadLine $python 'codeload.github.com 1 3000000 hold' {
            & $start
            $welcome = Wait-AppWindow $mark 'RV Friends - Welcome*' 90
            if ($welcome.Seen -and (Press-Button $welcome.Handle 'Install')) { Wait-AppWindow $mark "RV Friends - We couldn't find Project Zomboid*" 150 } else { $welcome }
        }
        $log = "" + (Read-All $logFile)
        Check ($ends.Title -like "*We couldn't find Project Zomboid*") "a whole download that stops moving after 3 MB starts again and gets through: $(Tell-Window $ends)"
        Check ($log -match "didn't get through \(try 1\): .*[Nn]othing came for 30 seconds" -and $log -match 'the whole download starts \(try 2\)' -and $log -match 'the whole download is here') 'its log says that nothing came for 30 seconds, and that the second try arrived'
        Note "the app's own notes: $($log.Trim())"
    }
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

# ---- -Starts: the window shows however the app is started
if ($Starts) {
    $startDir = Join-Path ([IO.Path]::GetTempPath()) ('rvf start ' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
    $startMark = Split-Path $startDir -Leaf
    New-Item -ItemType Directory -Path (Join-Path $startDir 'copy') -Force | Out-Null
    Copy-Item -LiteralPath $appFile, (Join-Path $root 'gui\rvfriends.ico') -Destination (Join-Path $startDir 'copy')
    $startArgs = '-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + (Join-Path $startDir 'copy\RVFriendsApp.ps1') + '" -Demo ready'
    $startProgram = $ps
    if ($Exe) { $startProgram = Join-Path $startDir 'copy\RVFriends.exe'; Copy-Item -LiteralPath $Exe -Destination $startProgram; $startArgs = '-Demo ready' }
    $startLog = Join-Path $startDir 'base\app-log.txt'
    $startKeep = [Environment]::GetEnvironmentVariable('RVF_BASE')
    try {
        $env:RVF_BASE = (Join-Path $startDir 'base')
        foreach ($way in @(@{ how = 'hidden'; what = 'started hidden, the way the updater starts it' }, @{ how = 'shortcut'; what = 'started from a minimised shortcut, like the desktop shortcut' })) {
            if (Test-Path -LiteralPath $startLog) { Remove-Item -LiteralPath $startLog -Force }
            $thereBefore = @(Get-ScreenWindows | ForEach-Object { $_.Handle })
            if ($way.how -eq 'hidden') { Start-Process -FilePath $startProgram -ArgumentList $startArgs -WindowStyle Hidden -WorkingDirectory $startDir }
            else {
                $lnk = Join-Path $startDir 'RV Friends test.lnk'
                $sc = (New-Object -ComObject WScript.Shell).CreateShortcut($lnk)
                $sc.TargetPath = $startProgram; $sc.Arguments = $startArgs; $sc.WorkingDirectory = $startDir; $sc.WindowStyle = 7; $sc.Save()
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

# ---- -FirstStart: the real first start, from the download (GitHub's test PC only)
if ($FirstStart) {
    if ($env:GITHUB_ACTIONS -ne 'true' -or -not $env:GITHUB_SHA) {
        Bad '-FirstStart double-clicks the real RVFriends.bat, which makes the real desktop and Start menu shortcuts, so it is only for GitHub''s test PC. It was skipped on this PC.'
    } else {
        $fsBase = Join-Path $env:LOCALAPPDATA ('RVFriends test ' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
        $fsMark = Split-Path $fsBase -Leaf
        $fsFrom = $fsBase + ' download'
        $deskLnk = Join-Path ([Environment]::GetFolderPath([Environment+SpecialFolder]::Desktop, [Environment+SpecialFolderOption]::Create)) 'RV Friends Zomboid.lnk'
        $menuLnk = Join-Path ([Environment]::GetFolderPath([Environment+SpecialFolder]::Programs, [Environment+SpecialFolderOption]::Create)) 'RV Friends Zomboid.lnk'
        $fsKeep = @{}
        foreach ($n in 'RVF_BASE', 'RVF_BRANCH') { $fsKeep[$n] = [Environment]::GetEnvironmentVariable($n) }
        function Read-Lnk($path) {
            $l = (New-Object -ComObject WScript.Shell).CreateShortcut($path)
            return @{ Target = "$($l.TargetPath)"; Args = "$($l.Arguments)"; Style = [int]$l.WindowStyle; Icon = "$($l.IconLocation)" }
        }
        function Invoke-Bat($bat, $seconds) {
            $wasThere = @(Get-ScreenWindows | ForEach-Object { $_.Handle })
            $batProc = Start-Process -FilePath $bat -WorkingDirectory (Split-Path $bat -Parent) -PassThru
            $null = $batProc.Handle                 # without this, Windows PowerShell can't tell the exit code afterwards
            Start-Sleep -Milliseconds 1500
            $batWindows = @(Get-NewConsoles $wasThere)
            $ran = @{ Ended = $batProc.WaitForExit($seconds * 1000); Code = $null; Console = $(if ($batWindows.Count -gt 0) { $CONSOLE_KINDS[$batWindows[0].Class] } else { '' }) }
            if ($ran.Ended) { $ran.Code = $batProc.ExitCode } else { & taskkill.exe /PID $batProc.Id /T /F | Out-Null }
            $problems = "" + (Read-All (Join-Path $env:RVF_BASE 'download-problems.txt'))
            foreach ($line in ($problems -split "\r?\n" | Where-Object { $_ })) { Note "download-problems.txt: $line" }
            return $ran
        }
        function Tell-Bat($ran) { return $(if (-not $ran.Ended) { ': it was still open after the time allowed, so it was stopped' } elseif ($ran.Code -ne 0) { ": it ended with error code $($ran.Code)" } else { '' }) }
        function Wait-Served($commit, $file) {
            $address = "https://raw.githubusercontent.com/sjinfarm-88/rvfriends-zomboid-/$commit/$file"
            foreach ($attempt in 1..24) {
                try { [void](Invoke-WebRequest -UseBasicParsing -TimeoutSec 20 -Uri $address); return }
                catch { Note "this PC's own try $attempt to read $address failed: $($_.Exception.Message)" }
                Start-Sleep -Seconds 5
            }
            throw "GitHub does not serve $address"
        }
        function Close-App($procId) {
            $running = Get-Process -Id $procId -ErrorAction SilentlyContinue
            if (-not $running) { return $true }
            [void]$running.CloseMainWindow()
            return $running.WaitForExit(15000)
        }
        try {
            # This change's files, by the exact commit under test (a branch name can lag a few minutes on GitHub).
            $env:RVF_BASE = $fsBase; $env:RVF_BRANCH = $env:GITHUB_SHA
            foreach ($file in 'version.txt', 'updater/Update.ps1', 'gui/RVFriendsApp.ps1', 'gui/rvfriends.ico') { Wait-Served $env:GITHUB_SHA $file }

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

            $wantArgs = '-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + $gotApp + '"'
            foreach ($pair in @(@{ what = 'desktop'; path = $deskLnk }, @{ what = 'Start menu'; path = $menuLnk })) {
                if (-not (Test-Path -LiteralPath $pair.path)) { Bad "the app made no $($pair.what) shortcut"; continue }
                $l = Read-Lnk $pair.path
                Check ($l.Target -like '*\WindowsPowerShell\v1.0\powershell.exe' -and $l.Args -eq $wantArgs -and $l.Style -eq 7 -and $l.Icon -like ($gotIco + ',*')) "the app made its $($pair.what) shortcut: it starts the app file, minimised, with our icon"
                if ($l.Args -ne $wantArgs) { Note "that shortcut's arguments: $($l.Args)" }
            }
            $useLnk = $(if (Test-Path -LiteralPath $deskLnk) { $deskLnk } else { $menuLnk })

            if ($first.Seen -and (Test-Path -LiteralPath $useLnk)) {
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

                Check (Close-App $first.ProcId) 'closing the window ends the app (nothing keeps running afterwards)'
                Stop-MarkedApps $fsMark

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
            # The installed copy is made to differ; this time the files come by the branch's name, as players get main.
            $branchName = $(if ($env:GITHUB_HEAD_REF) { $env:GITHUB_HEAD_REF } else { $env:GITHUB_REF_NAME })
            if ($first.Seen -and $branchName -and (Test-Path -LiteralPath $useLnk)) {
                $env:RVF_BRANCH = $branchName
                foreach ($file in 'version.txt', 'CHANGES.txt') { Wait-Served $branchName $file }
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

            # ---- a line that refuses connections: it fails twice for the bat, twice for the updater, and always for an app that is there
            $python = Get-Command python.exe -ErrorAction SilentlyContinue
            if (-not $python) { Bad 'the starts on a bad line need Python to make the bad line. They were skipped.' }
            else {
                $env:RVF_BASE = Join-Path $fsBase 'bad line'
                $problemsFile = Join-Path $env:RVF_BASE 'download-problems.txt'
                $badUpdate = Join-Path $env:RVF_BASE 'Update.ps1'; $badApp = Join-Path $env:RVF_BASE 'RVFriendsApp.ps1'; $badIco = Join-Path $env:RVF_BASE 'rvfriends.ico'
                function Invoke-OnBadLine($bat, $refusals) {
                    Remove-Item -LiteralPath $problemsFile -Force -ErrorAction SilentlyContinue
                    $clock = [Diagnostics.Stopwatch]::StartNew()
                    $ran = Use-BadLine $python.Source "raw.githubusercontent.com $refusals" { Invoke-Bat $bat 150 }
                    $ran.Seconds = $clock.Elapsed.TotalSeconds
                    $ran.Problems = "" + (Read-All $problemsFile)
                    return $ran
                }
                $ran = Invoke-OnBadLine $theBat 2
                Check ($ran.Ended -and $ran.Code -eq 0 -and (Test-Path -LiteralPath $badApp)) ('a first start on a line that refuses twice: RVFriends.bat still gets the app' + (Tell-Bat $ran))
                Check ($ran.Problems -match 'Update\.ps1, try 1: .*503' -and $ran.Problems -match 'Update\.ps1, try 2: .*503') 'and it writes down why each try failed'
                [void](Wait-AppWindow $fsMark 'RV Friends - Welcome*' 30)
                Stop-MarkedApps $fsMark

                $badLog = Join-Path $env:RVF_BASE 'app-log.txt'
                function Start-AppOnBadLine($refusals, $title) {
                    Remove-Item -LiteralPath $badLog -Force -ErrorAction SilentlyContinue
                    $seen = Use-BadLine $python.Source "raw.githubusercontent.com $refusals" {
                        Start-Process -FilePath $ps -ArgumentList ('-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + $badApp + '"') -WindowStyle Hidden
                        Wait-AppWindow $fsMark $title 60
                    }
                    Stop-MarkedApps $fsMark
                    return @{ Seen = $seen; Tries = [regex]::Matches("" + (Read-All $badLog), 'no version came from GitHub \(try \d\): .*503').Count }
                }
                $asked = Start-AppOnBadLine 2 'RV Friends - Welcome*'
                Check ($asked.Seen.Seen -and $asked.Tries -eq 2) "the app on a line that refuses twice still opens on Welcome, and its log says why both tries failed: $(Tell-Window $asked.Seen), $($asked.Tries) written down"
                $asked = Start-AppOnBadLine 99 'RV Friends - No internet connection*'
                Check ($asked.Seen.Seen -and $asked.Tries -eq 3) "on a line that always refuses it says so after three tries: $(Tell-Window $asked.Seen), $($asked.Tries) written down"
                Test-StillDownload $python.Source $fsMark $badLog { Start-Process -FilePath $ps -ArgumentList ('-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + $badApp + '"') -WindowStyle Hidden }
                Stop-MarkedApps $fsMark
                Remove-Item -LiteralPath (Join-Path $env:RVF_BASE 'app') -Recurse -Force -ErrorAction SilentlyContinue

                Remove-Item -LiteralPath $badApp, $badIco -Force -ErrorAction SilentlyContinue
                $undoBat = Join-Path $root 'RVFriends-Undo.bat'
                $ran = Invoke-OnBadLine $undoBat 2
                Check ($ran.Ended -and $ran.Code -eq 0 -and (Test-Path -LiteralPath $badApp) -and (Test-Path -LiteralPath $badIco)) ('the updater on a line that refuses twice still gets the app file and the icon' + (Tell-Bat $ran))
                Check ($ran.Problems -match 'RVFriendsApp\.ps1, try 1: .*503' -and $ran.Problems -match 'RVFriendsApp\.ps1, try 2: .*503') 'and it writes down why each try failed too'
                Stop-MarkedApps $fsMark

                $ran = Invoke-OnBadLine $undoBat 99
                Check ($ran.Ended -and $ran.Code -eq 0 -and $ran.Seconds -lt 30) "with the app there and GitHub out of reach, Undo opens the copy it has without more tries ($([math]::Round($ran.Seconds)) s)"
                [void](Wait-AppWindow $fsMark 'RV Friends - Undo the setup*' 30)
                Stop-MarkedApps $fsMark
                $env:RVF_BASE = $fsBase
            }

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

# ---- stand-ins for the game's Java side (used by -HostStart and -HostAgent)
# What a program says goes into files ($outFile, "$outFile.err"), never a pipe this script must read in time.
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
function Put-LauncherSettings($path, $classDir, $cacheDir, $more) {
    $lines = @('mainClass=standin/StandInHost', "classpath=$classDir", "vmArg=-Dstandin.cachedir=$cacheDir") + @($more)
    Put-File $path (($lines -join "`r`n") + "`r`n")
}

# ---- -HostStart: Play and Host a game on the host PC, Play on a player's PC (a PC without Steam only)
if ($HostStart) {
    $valveKey  = 'HKCU:\Software\Valve'
    $steamKey  = 'HKCU:\Software\Valve\Steam'
    $activeKey = 'HKCU:\Software\Valve\Steam\ActiveProcess'
    $linkKey   = 'HKCU:\Software\Classes\steam'
    $hsBusy = @(Get-Process -Name 'steam', 'ProjectZomboid64' -ErrorAction SilentlyContinue)
    $hsJdk = "$env:JAVA_HOME"
    if ((Test-Path $steamKey) -or (Test-Path 'Registry::HKEY_CLASSES_ROOT\steam') -or $hsBusy.Count -gt 0) {
        Bad '-HostStart starts a stand-in Steam and a stand-in game, writes stand-in notes into Steam''s corner of the registry and tells Windows to hand steam:// links to a stand-in, so it is only for a PC without Steam (GitHub''s test PC). It was skipped on this PC.'
    } elseif (-not $hsJdk -or @('bin\java.exe', 'bin\javac.exe', 'bin\instrument.dll', 'bin\server\jvm.dll' | Where-Object { -not (Test-Path -LiteralPath (Join-Path $hsJdk $_)) }).Count -gt 0) {
        Bad '-HostStart needs a Java development kit (JAVA_HOME): the stand-in game gets a Java of its own from it, as the real game has one, the app tries the host add-on out on that Java, and the last case hosts with it. It was skipped.'
    } else {
        $hadValve = Test-Path $valveKey
        $hsDir = Join-Path ([RVFTest.Win32]::Long([IO.Path]::GetTempPath())) ('rvf host ' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
        $hsMark  = Split-Path $hsDir -Leaf
        $hsBase  = Join-Path $hsDir 'base'
        $hsHome  = Join-Path $hsDir 'Trevor Example'
        $hsSteam = Join-Path $hsDir 'Program Files (x86)\Steam'
        $hsGame  = Join-Path $hsSteam 'steamapps\common\ProjectZomboid'
        $hsIni   = Join-Path $hsHome 'Zomboid\Server\RVFriendsSPMP.ini'
        $gameNote = Join-Path $hsGame 'stand-in-game.txt'; $serverNote = Join-Path $hsGame 'stand-in-server.txt'
        $steamNote = Join-Path $hsSteam 'stand-in-steam.txt'; $steamLogin = Join-Path $hsSteam 'stand-in-login.txt'
        # A player's Play hands Windows steam://rungameid/108600. A third stand-in is entered for steam:// links and
        # notes what it gets; it stays entered for every case, so a link from the host PC's app would show up too.
        $hsLink = Join-Path $hsDir 'Steam Link'
        $linkExe = Join-Path $hsLink 'steam-link.exe'; $linkNote = Join-Path $hsLink 'stand-in-link.txt'
        $WANT_LINK_LIKE = '^steam://rungameid/108600/?$'
        $madeLinkKey = $false; $linkWorks = $false
        $WANT_OPTIONS = '-agentlib:zbNative=policy=deny-new'
        $hsJre = Join-Path $hsGame 'jre64'
        $hsJarHome = Join-Path $hsBase 'RVFriendsHostAgent.jar'
        $hsJarNew  = Join-Path $hsBase 'app\gui\RVFriendsHostAgent.jar'
        $WANT_READER = '-javaagent:' + $hsJarHome
        $READER_OFF_TEXT = '*Downloaded X of Y*'
        $hsArgs = '-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + (Join-Path $hsDir 'copy\RVFriendsApp.ps1') + '"'
        $hsKeep = @{}
        foreach ($n in 'USERPROFILE', 'RVF_BASE', 'RVF_BRANCH', 'RVF_APP_FEED', '_JAVA_OPTIONS', 'JAVA_TOOL_OPTIONS', 'JDK_JAVA_OPTIONS') { $hsKeep[$n] = [Environment]::GetEnvironmentVariable($n) }
        # Stand-in game: notes its variables, folder and start line, starts a child like the server, then stays open.
        $gameSource = @'
using System;
using System.IO;
using System.Collections;
using System.Diagnostics;
using System.Threading;
using System.Windows.Forms;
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
        string stop = Path.Combine(dir, "stand-in-stop.txt"), window = Path.Combine(dir, "stand-in-window.txt");
        if (File.Exists(window)) { ShowWindow(stop, File.ReadAllLines(window), Path.Combine(dir, "stand-in-server-stop.txt")); return 0; }
        for (int i = 0; i < 900 && !File.Exists(stop); i++) Thread.Sleep(200);
        return 0;
    }
    static void ShowWindow(string stop, string[] how, string serverStop) {
        Form form = new Form { Text = "Stand-in game", BackColor = System.Drawing.Color.FromArgb(38, 44, 40), StartPosition = FormStartPosition.Manual, Left = 20, Top = 20, Width = 980, Height = 660 };
        bool quits = false;
        form.FormClosing += delegate(object sender, FormClosingEventArgs e) {
            if (how[1] == "deaf" && !quits) { e.Cancel = true; return; }
            if (how[1] == "saves") File.AppendAllText(how[0], DateTime.Now.ToString("[dd-MM-yy HH:mm:ss.fff]", System.Globalization.CultureInfo.InvariantCulture) + " LOG  : General      f:0 st:9,001> Saving finish\r\n");
            File.WriteAllText(serverStop, "stop");
        };
        System.Windows.Forms.Timer look = new System.Windows.Forms.Timer { Interval = 200 };
        look.Tick += delegate { if (File.Exists(stop)) { quits = true; form.Close(); } };
        look.Start();
        Application.Run(form);
    }
}
'@
        # Stand-in Steam, like the real one after a forced close: its pid shows beside the OLD account for a while
        # (real: about 0.1 s; here 2.5 s), then 0. Login 16 s later; login-now.txt: at once; never-login.txt: never.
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
        function Start-StandInSteam($how) {
            Remove-Item -LiteralPath $steamNote, $steamLogin, (Join-Path $hsSteam 'login-now.txt'), (Join-Path $hsSteam 'never-login.txt') -Force -ErrorAction SilentlyContinue
            Put-File (Join-Path $hsSteam "$how.txt") 'yes'
            Start-Process -FilePath (Join-Path $hsSteam 'steam.exe') -WorkingDirectory $hsSteam
            [void](Wait-File $steamNote 20)
        }
        # Retries a file operation: a program that has just ended can hold on to its files a moment longer.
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
        # The link the link stand-in was handed since the last look ('' if none in $seconds); the note is removed.
        function Take-LinkNote($seconds) {
            $gotLink = ''
            if (Wait-File $linkNote $seconds) { $gotLink = "$((Read-Note $linkNote).arg1)" }
            Invoke-Soon { if (Test-Path -LiteralPath $linkNote) { Remove-Item -LiteralPath $linkNote -Force } }
            return $gotLink
        }
        function Get-Said($handle, $like) { return @(Get-UiaControls $handle | Where-Object { $_.Kind -eq 'Text' -and $_.Name -like $like }) }
        function Same-Folder($one, $two) { return ([RVFTest.Win32]::Long("$one").TrimEnd('\') -ieq [RVFTest.Win32]::Long("$two").TrimEnd('\')) }
        function Get-Buttons($handle) { return @(Get-UiaControls $handle | Where-Object { $_.Kind -eq 'Button' }) }
        function Has-Button($handle, $name, $enabled) { return (@(Get-Buttons $handle | Where-Object { $_.Name -eq $name -and $_.Enabled -eq $enabled }).Count -eq 1) }
        function Start-HostApp($titleLike) {
            Start-Process -FilePath $ps -ArgumentList $hsArgs -WindowStyle Hidden -WorkingDirectory $hsDir
            return (Wait-AppWindow $hsMark $titleLike 90)
        }
        function Reset-HostCase {
            Stop-MarkedApps $hsMark
            Stop-StandIn 'ProjectZomboid64' $hsGame
            Remove-Item -LiteralPath $gameNote, $serverNote -Force -ErrorAction SilentlyContinue
        }
        # $wantReader: the Java option that must stand in front of a lone "--"; '' means an empty start line.
        # $pcOptions: what this PC itself holds in _JAVA_OPTIONS; the app must leave that as it is.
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
        function Check-ReaderNote($handle, $when, $readerOn) {
            $shown = @(Get-UiaControls $handle | Where-Object { $_.Kind -eq 'Text' -and $_.Name -like $READER_OFF_TEXT }).Count
            $details = @(Get-Buttons $handle | Where-Object { $_.Name -like '*details*' }).Count
            if ($readerOn) { Check ($shown -eq 0) "${when}: the screen has nothing to say about a server that stops while downloading" }
            else { Check ($shown -ge 1 -and $details -ge 1) "${when}: the screen says what to do if the server stops at ""Downloaded X of Y"", and offers the details" }
        }
        # Like the real ProjectZomboid64.json: Java options of its own, and two Windows entries (the newer counts).
        # One option loads the mod loader; a try-out must leave it out (here zbNative.dll is only a text file).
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
        $slowTool = @'
Start-Sleep -Seconds 6
Write-Output 'the stand-in step that takes six seconds ran'
'@
        $hsTests = Join-Path $hsDir 'My Tests'
        $hsTools = Join-Path $hsDir 'Test Tools (x86)'
        function Put-Test($id, $title, $more) {
            $test = [ordered]@{ format = 1; title = $title; what = "Stands in for a real test ($title)."; from = 'The checks on GitHub'; until = (Get-Date).AddDays(5).ToString('yyyy-MM-dd') }
            foreach ($name in @($more.Keys)) { $test[$name] = $more[$name] }
            Put-File (Join-Path $hsTests "$id.json") ($test | ConvertTo-Json -Depth 6)
        }
        function Read-Json($path) { try { return ((Read-All $path) | ConvertFrom-Json) } catch { return $null } }
        function Read-TestNote($id) { return (Read-Json (Join-Path $hsTests "status\$id.json")) }
        function Get-Runners { return @(Get-MarkedApps $hsMark | Where-Object { $_.CommandLine -like '*-TestRunner*' }) }
        function Wait-NoRunner($seconds) {
            $until = (Get-Date).AddSeconds($seconds)
            while ((Get-Date) -lt $until -and @(Get-Runners).Count -gt 0) { Start-Sleep -Milliseconds 500 }
            return (@(Get-Runners).Count -eq 0)
        }
        function Get-Tick($handle, $name) {
            $match = @(Get-UiaControls $handle | Where-Object { $_.Kind -eq 'CheckBox' -and $_.Name -eq $name })
            if ($match.Count -ne 1) { return '' }
            return "$($match[0].Element.GetCurrentPattern([System.Windows.Automation.TogglePattern]::Pattern).Current.ToggleState)"
        }
        # Ticks a box the way a screen reader does (by its name); answers whether it then shows what was wanted.
        function Set-Tick($handle, $name, $on) {
            $match = @(Get-UiaControls $handle | Where-Object { $_.Kind -eq 'CheckBox' -and $_.Name -eq $name -and $_.Enabled })
            if ($match.Count -ne 1) { return $false }
            $toggle = $match[0].Element.GetCurrentPattern([System.Windows.Automation.TogglePattern]::Pattern)
            $want = $(if ($on) { 'On' } else { 'Off' })
            if ("$($toggle.Current.ToggleState)" -ne $want) { $toggle.Toggle(); Start-Sleep -Milliseconds 700 }
            return ("$($toggle.Current.ToggleState)" -eq $want)
        }
        # With tests: $wantJava must follow the reader, $wantServer must follow ZombieBuddy's option ('' for nothing).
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
        function Get-LoggedAt($runnerLog, $text) {
            foreach ($logLine in @("$runnerLog" -split "`r?`n")) {
                if ($logLine.Length -gt 21 -and $logLine.Substring(21).StartsWith($text)) { return [DateTime]::ParseExact($logLine.Substring(0, 19), 's', [Globalization.CultureInfo]::InvariantCulture) }
            }
            return [DateTime]::MaxValue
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
            $holdMilliseconds = 30000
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

            $gameLookedUpNow = [Diagnostics.Process]::GetProcessById($game.Id)
            $handleRead = $gameLookedUpNow.Handle
            $handleRefusedWith = ''
            try { [void]$gameLookedUpNow.get_Handle() } catch { $handleRefusedWith = $_.Exception.Message }
            Check ($handleRefusedWith -and $null -eq $handleRead -and $gameLookedUpNow.StartTime -eq $gameStarted -and $gameLookedUpNow.HasExited -and -not $gameLookedUpNow.WaitForExit(0)) "looked up by its number now, the game is still found, with its start time, exited and its end not signalled. .NET refuses a handle to it, because it has its exit code ($handleRefusedWith), and PowerShell reads that property as nothing instead of raising the error (it read: $(if ($null -eq $handleRead) { 'nothing' } else { $handleRead })), so a helper that starts this late goes on and watches the game by its number"
            $lateSession = '20260101-000100'
            $lateLogs = Join-Path $hsTests "logs\$lateSession"
            $lateHelperLog = Join-Path $lateLogs 'runner.log'
            $latecomerNote = Join-Path $hsTools 'latecomer.txt'
            $latePlanFile = Join-Path $hsDir 'plan-of-a-late-helper.json'
            $lateStepLog = Join-Path $lateLogs 'latecomer-step1.log'
            $lateStep = [ordered]@{ step = 1; when = 'exit'; after_seconds = 0; limit_seconds = 600; has_limit = $false; runs_until_exit = $false; folder = $hsTools; log = $lateStepLog
                line = ('"' + $ps + '" -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' + (Join-Path $hsTools 'note.ps1') + '" "latecomer" "' + $lateSession + '" > "' + $lateStepLog + '" 2>&1 < nul') }
            $lateTest = [ordered]@{ id = 'latecomer'; title = 'A helper that starts late'; sha256 = 'none'; sessions_wanted = 0; carried_game_options = $false; game_java_options = @(); server_java_options = @(); steps = @($lateStep) }
            $latePlan = [ordered]@{ format = 1; session = $lateSession; button = 'Play'; game_pid = $game.Id; game_started = $gameStarted.ToString('s'); game_started_utc = $gameStarted.ToUniversalTime().ToString('s')
                game_dir = $hsGame; zomboid_dir = (Join-Path $hsHome 'Zomboid'); tests_dir = $hsTests; logs_dir = $lateLogs; tests = @($lateTest) }
            Remove-Item -LiteralPath $latecomerNote -Force -ErrorAction SilentlyContinue
            Put-File $latePlanFile ($latePlan | ConvertTo-Json -Depth 6)
            Start-Process -FilePath $ps -ArgumentList ($hsArgs + ' -TestRunner "' + $latePlanFile + '"') -WindowStyle Hidden -WorkingDirectory $hsDir
            $lateHelperSawTheEnd = Wait-Text $lateHelperLog '*the game has ended, * s after it started*' 20
            Start-Sleep -Seconds 2
            $lateHelperSaid = Read-WhileWritten $lateHelperLog
            $lateStepRan = Test-Path -LiteralPath $latecomerNote
            Check ($lateHelperSawTheEnd -and $lateHelperSaid -notlike '*the game had ended already*' -and -not $lateStepRan -and (Read-WhileWritten $holderNote) -ceq 'holding') "a second helper, started while the game is closing down, finds the game all the same, sees that it has ended, and keeps its own step for the end of the game back too (saw the end: $lateHelperSawTheEnd, its step ran: $lateStepRan, its log: $((($lateHelperSaid.Trim()) -split "`r?`n") -join ' / '))"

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
            $lateHelperSaid = Read-WhileWritten $lateHelperLog
            $lateClosedDownAt = $lateHelperSaid.IndexOf('the game closed down completely')
            $lateStepAt = $lateHelperSaid.IndexOf('latecomer step 1 (exit): started')
            $lateClosedDownSeconds = $(if ($lateHelperSaid -match 'the game closed down completely (\d+) s after it was seen to end') { [int]$Matches[1] } else { -1 })
            $latecomerSaid = Read-WhileWritten $latecomerNote
            Check ($lateClosedDownAt -ge 0 -and $lateStepAt -gt $lateClosedDownAt -and $lateClosedDownSeconds -ge 5 -and $latecomerSaid.StartsWith("latecomer|$lateSession|")) "the second helper, too, ran its step only once the game had closed down completely, $lateClosedDownSeconds seconds after it saw the end (it was told: $latecomerSaid)"
            $latecomerNoteOfTest = Read-TestNote 'latecomer'
            Check ($latecomerNoteOfTest.last_session.session -ceq $lateSession -and $latecomerNoteOfTest.last_session.game_pid -eq $game.Id -and @($latecomerNoteOfTest.last_session.steps)[0].result -ceq 'ok' -and $latecomerNoteOfTest.last_session.why_not_counted -ceq 'the game never got as far as the world') "its note names that game and a step that went well, and the session does not count for it, because that helper never saw the world ($($latecomerNoteOfTest.last_session.why_not_counted))"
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
            Remove-Item -LiteralPath $holderNote, $latePlanFile -Force -ErrorAction SilentlyContinue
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
        # The desk on (its folder named next to the app): its two cards, Host a game, the stand-in game's logs kept,
        # a report when the game ends, and that report on the start screen the next time.
        function Check-HostDesk {
            $deskDir = Join-Path $hsDir 'Host Desk'
            $pointer = Join-Path $hsBase 'host-desk-folder.txt'
            $logsDir = Join-Path $hsHome 'Zomboid\Logs'
            $console = Join-Path $hsHome 'Zomboid\console.txt'
            New-Item -ItemType Directory -Path $deskDir, $logsDir -Force | Out-Null
            Put-File $pointer ($deskDir + "`r`n")
            try {
                Remove-Item -LiteralPath $gameNote, $serverNote -Force -ErrorAction SilentlyContinue
                $win = Start-HostApp $offline
                if (-not $win.Seen) { Bad ('the host desk: the app should open on "Couldn''t check for updates": ' + (Tell-Window $win)); return }
                $filled = $false
                foreach ($look in 1..30) {
                    if (@(Get-Said $win.Handle 'Game version not known yet').Count -eq 1) { $filled = $true; break }
                    Start-Sleep -Milliseconds 500
                }
                Check ($filled -and @(Get-Said $win.Handle 'Before you host').Count -eq 1 -and @(Get-Said $win.Handle 'Your last game').Count -eq 1 -and @(Get-Said $win.Handle 'No game report yet').Count -eq 1) 'the host desk: with its folder named, the host PC''s screen has "Before you host", filled in by the checks that run beside the window (this stand-in game has never written down its version), and "Your last game", with no report yet'
                Show-Uia 'the host PC''s screen with the host desk' (Test-Uia $win.Handle); Save-Screen 'host-13-desk'
                Check (Press-Button $win.Handle 'Host a game') 'Host a game is pressed'
                $after = Wait-AppWindow $hsMark $hosting 90
                Check ($after.Seen -and @(Get-Said $after.Handle 'This game gets a report').Count -eq 1) ('the game starts, and the screen says that it gets a report: ' + (Tell-Window $after))
                $session = Get-LastSessionId
                Check ($session -and (Read-WhileWritten (Join-Path $hsBase 'app-log.txt')) -like "*tests: session $session, started with the game: none, and the host desk; their helper is process*") "with no test to run, the helper starts for the desk alone (session $session)"
                $stamp = (Get-Date).ToString('yyyy-MM-dd_HH-mm')
                $clientLog = Join-Path $logsDir "${stamp}_DebugLog.txt"; $serverLog = Join-Path $logsDir "${stamp}_DebugLog-server.txt"
                Put-File $clientLog ("[17-12-26 21:10:01.000] LOG  : Mod          f:0> loading RVFFixes.`r`n[17-12-26 21:10:01.100] LOG  : Mod          f:0> loading RVFCompat.`r`n" +
                    "[17-12-26 21:10:02.000] LOG  : General      f:0> [RVFFixes] 1.5.0 loaded.`r`n[17-12-26 21:10:03.000] ERROR: General      f:12> ImportedSkeleton.collectBoneFrames> bone not found`r`n")
                [IO.File]::WriteAllText($console, "LOG  : General      f:0> a game with the host desk`r`nLOG  : General      f:1> the world runs`r`n")
                Put-File $serverLog ("[17-12-26 21:10:30.000] LOG  : Mod          f:0 st:1,000> loading RVFCompat.`r`n[17-12-26 21:10:30.500] LOG  : General      f:0 st:1,001> [RVFCompat] 1.1.0 loaded.`r`n" +
                    "[17-12-26 21:31:01.000] LOG  : General      f:0 st:9,000> Host user disconnected, stopping the server`r`n[17-12-26 21:31:02.000] LOG  : General      f:0 st:9,001> Saving finish`r`n")
                Start-Sleep -Seconds 3
                [IO.File]::AppendAllText($clientLog, "[17-12-26 21:31:00.000] LOG  : General      f:1500> GameThread exited.`r`n")
                Stop-StandIn 'ProjectZomboid64' $hsGame
                Check (Wait-NoRunner 90) 'the game is quit; the helper keeps the last of its logs, writes the report and ends'
                $gameFolder = Join-Path $deskDir "games\$session"
                $report = Read-Json (Join-Path $gameFolder 'report.json')
                Check ($report -and $report.ending -ceq 'clean' -and $report.button -ceq 'Host a game' -and $report.reached_world -eq $true -and $report.hosted -eq $true -and $report.server_saved -eq $true -and $report.game_log.error_lines -eq 1 -and (@($report.add_ons_that_said_so | ForEach-Object { $_.name }) -join ', ') -ceq 'RVFCompat, RVFFixes') ("the report of that game is in the desk's folder: Host a game, the world reached, a clean ending, the server saved, 1 error, both add-ons said they work (ending: $($report.ending); the helper's log: " + ((Read-WhileWritten (Join-Path $gameFolder 'runner.log')) -replace "`r?`n", ' / ') + ')')
                Check ((Hash256 (Join-Path $gameFolder "logs\${stamp}_DebugLog.txt")) -ceq (Hash256 $clientLog) -and (Hash256 (Join-Path $gameFolder "logs\${stamp}_DebugLog-server.txt")) -ceq (Hash256 $serverLog)) 'and the game''s and the server''s logs are kept next to it, whole'
                Stop-MarkedApps $hsMark
                $again = Start-HostApp $offline
                $shown = $false
                if ($again.Seen) { foreach ($look in 1..20) { if (@(Get-Said $again.Handle 'It ended cleanly').Count -eq 1) { $shown = $true; break }; Start-Sleep -Milliseconds 500 } }
                Check ($shown -and @(Get-Said $again.Handle 'Your last game').Count -eq 1 -and @(Get-Said $again.Handle 'No game report yet').Count -eq 0) ('the next time, the card "Your last game" tells how that game went: ' + (Tell-Window $again))
                if ($again.Seen) {
                    Show-Uia 'the host PC''s screen with the report of the last game' (Test-Uia $again.Handle); Save-Screen 'host-14-desk-last-game'
                    $laterGame = Join-Path $deskDir ('games\' + (Get-Date).AddMinutes(1).ToString('yyyyMMdd-HHmmss'))
                    New-Item -ItemType Directory -Path $laterGame -Force | Out-Null
                    Put-File (Join-Path $laterGame 'report.json') ((Read-All (Join-Path $gameFolder 'report.json')) -replace '"ending":\s*"clean"', '"ending": "still-open"')
                    $refreshed = $false
                    foreach ($look in 1..30) { if (@(Get-Said $again.Handle 'It was still open after 24 hours').Count -eq 1) { $refreshed = $true; break }; Start-Sleep -Milliseconds 500 }
                    Check $refreshed 'a report written while the app is open, as when the app is opened right after a game, shows on the card within seconds'
                }
            } finally {
                Stop-MarkedApps $hsMark
                Stop-StandIn 'ProjectZomboid64' $hsGame
                Remove-Item -LiteralPath $pointer, $gameNote, $serverNote -Force -ErrorAction SilentlyContinue
            }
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
            Copy-Item -LiteralPath $appFile, (Join-Path $root 'gui\RVFriendsHost.ps1'), (Join-Path $root 'gui\rvfriends.ico') -Destination (Join-Path $hsDir 'copy')
            Add-Type -TypeDefinition $gameSource -OutputAssembly (Join-Path $hsGame 'ProjectZomboid64.exe') -OutputType WindowsApplication -ReferencedAssemblies System.Windows.Forms, System.Drawing
            Add-Type -TypeDefinition $steamSource -OutputAssembly (Join-Path $hsSteam 'steam.exe') -OutputType WindowsApplication
            Add-Type -TypeDefinition $linkSource -OutputAssembly $linkExe -OutputType WindowsApplication
            Add-Type -TypeDefinition $exitHolderSource -OutputAssembly $hsExitHolder -OutputType WindowsApplication
            Put-File (Join-Path $hsGame 'ZombieBuddy.jar') 'stand-in for ZombieBuddy.jar'
            Put-File (Join-Path $hsGame 'zbNative.dll') 'stand-in for zbNative.dll'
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
            # Set up before (so it offers Play); RVF_BRANCH names no branch, so it opens on "Couldn't check for updates".
            Put-File (Join-Path $hsBase 'installed.txt') $ver
            Put-File (Join-Path $hsBase 'settings.json') (@{ zoom = 1.0; gameDir = $hsGame; desktopLink = $true } | ConvertTo-Json)
            New-Item -ItemType Directory -Path $hsTests, $hsTools -Force | Out-Null
            Put-File (Join-Path $hsBase 'tests-folder.txt') ($hsTests + "`r`n")
            Put-File (Join-Path $hsGame 'ProjectZomboid64.json') $hsGameSettings
            Put-File (Join-Path $hsTools 'note.ps1') $noteTool
            Put-File (Join-Path $hsTools 'recorder.ps1') $recorderTool
            Put-File (Join-Path $hsTools 'note.bat') $batTool
            Put-File (Join-Path $hsTools 'slow.ps1') $slowTool
            Put-Test 'quiet' 'Quiet log' @{ game_java_options = @('-Xlog:safepoint:file=gclogs/quiet-%p.log') }
            $env:RVF_BASE = $hsBase; $env:USERPROFILE = $hsHome; $env:RVF_BRANCH = 'no-such-branch-for-the-host-test'
            New-Item -Path $steamKey -Force | Out-Null
            Set-ItemProperty -Path $steamKey -Name 'SteamPath' -Value $hsSteam
            $offline = "RV Friends - Couldn't check for updates*"
            $hosting = 'RV Friends - Starting Project Zomboid for hosting*'
            $playing = 'RV Friends - Starting Project Zomboid...*'
            New-Item -Path "$linkKey\shell\open\command" -Force | Out-Null
            $madeLinkKey = $true
            Set-ItemProperty -Path $linkKey -Name '(default)' -Value 'URL:steam (a stand-in, made by a test of RV Friends)'
            Set-ItemProperty -Path $linkKey -Name 'URL Protocol' -Value ''
            Set-ItemProperty -Path "$linkKey\shell\open\command" -Name '(default)' -Value ('"' + $linkExe + '" "%1"')
            $linkTrouble = ''
            try { Start-Process 'steam://rvfriends/test'; $linkTrouble = Take-LinkNote 20; $linkWorks = ($linkTrouble -match '^steam://rvfriends/test/?$') } catch { $linkTrouble = $_.Exception.Message }
            Check $linkWorks "on this test PC, Windows hands a steam:// link to the stand-in for Steam's link program (it got: '$linkTrouble')"

            if ($Exe) { $ExeHost = $true; . (Join-Path $PSScriptRoot 'check-exe.ps1') }
            else {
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
                # Until the cases about tests the tests folder is there and empty, so every case in between also shows that
                # the app then starts the game exactly as before there were tests (Check-GameStart compares to the letter).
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

                # ---- the host PC, Play: the very same start, and never through Steam's link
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

                # ---- tests that start with the game: three that can run (everything a test can have; an option that can't
                #      go with the game's own; one that only writes a log) and four files that must not run
                $hsUntilDay = (Get-Date).AddDays(5).ToString('MMMM d', [Globalization.CultureInfo]::InvariantCulture)
                Put-Test 'check-all' 'Check everything' @{ sessions = 1
                    game_java_options = @('-Drvf.test=one two', '-Xlog:gc:file=gclogs/client-%p.log'); server_java_options = @('-Drvf.server=yes'); folders = @('{game}\gclogs')
                    steps = @(
                        @{ when = 'start'; run = (Join-Path $hsTools 'note.ps1'); args = @('start', '{logs} and {pid}') },
                        @{ when = 'in-world'; after_minutes = 0.05; run = (Join-Path $hsTools 'recorder.ps1'); runs_until_exit = $true },
                        @{ when = 'in-world'; run = (Join-Path $hsTools 'note.bat'); args = @('in the world') },
                        @{ when = 'exit'; after_minutes = 0.25; run = (Join-Path $hsTools 'note.ps1'); args = @('exit', '{session}') },
                        @{ when = 'exit'; run = (Join-Path $hsTools 'slow.ps1') }) }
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
                        # (The stand-in game's child has the same name and ends at once; this waits until one process is left.)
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
                        $startNote = Join-Path $hsTools 'start.txt'
                        if (-not (Wait-File $startNote 45)) { Bad 'the step for the start of the game did not run (its program left no note)' }
                        else {
                            $startSaid = "" + (Read-All $startNote)
                            if ($startSaid -match '\|session=(\d{8}-\d{6})\|') { $hsSession = $Matches[1]; $hsLogs = Join-Path $hsTests "logs\$hsSession" }
                            $startWant = "start|$hsLogs and $hsGamePid|pid=$hsGamePid|test=check-all|session=$hsSession|logs=$hsLogs|game=$hsGame|zomboid=$(Join-Path $hsHome 'Zomboid')|tests=$hsTests"
                            Check ($hsSession -and $startSaid -ceq $startWant) "the step for the start of the game ran: a PowerShell file in a folder with a space and brackets in its name, with both of its arguments whole, the game's process number in place of {pid}, and the variables that tell it the game, the test and this session's folders (it was told: $startSaid)"
                            Check (@(Get-NewConsoles $thereBefore).Count -eq 0) ('and neither the helper nor the step put a console window on screen or in the taskbar' + $(if (@(Get-NewConsoles $thereBefore).Count -gt 0) { ' (' + (Tell-Consoles (Get-NewConsoles $thereBefore)) + ')' } else { '' }))
                        }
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
                        $helperSaid = "" + $(if ($hsLogs) { Read-All (Join-Path $hsLogs 'runner.log') } else { '' })
                        $endSeenAt = Get-LoggedAt $helperSaid 'the game has ended, '
                        $dueAtOnceAt = Get-LoggedAt $helperSaid 'check-all step 5 (exit): started'
                        $dueLaterAt = Get-LoggedAt $helperSaid 'check-all step 4 (exit): started'
                        $dueLaterAfter = ($dueLaterAt - $endSeenAt).TotalSeconds
                        Check ($dueAtOnceAt -lt $dueLaterAt -and $dueLaterAfter -ge 13 -and $dueLaterAfter -le 19) "the two steps for the end of the game run one after another, each at its own time counted from the end: step 5, due at once, first, though it stands after step 4; then step 4, due a quarter of a minute after the end, $dueLaterAfter s after it, and not a quarter of a minute after step 5, which takes six seconds"
                        $allNote = Read-TestNote 'check-all'
                        $stepResults = (@($allNote.last_session.steps | ForEach-Object { "$($_.when)=$($_.result)" }) -join ', ')
                        Check ($allNote.state -ceq 'done' -and $allNote.sessions_counted -eq 1 -and $allNote.last_session.counted -eq $true -and $allNote.last_session.reached_world -eq $true -and $allNote.last_session.game_pid -eq $hsGamePid -and $stepResults -ceq 'start=ok, in-world=ended with the game, in-world=ok, exit=ok, exit=ok') ("the test's note in the tests folder tells its author all of it: the session counts, with one session wanted the test is done, the world was reached, and what became of each step (state $($allNote.state), $($allNote.sessions_counted) counted, $($allNote.last_session.why_not_counted); steps: $stepResults)")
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

                # ---- a game that closes right after a start with a test's Java options: that test is switched off (the app
                #      can't know that it was not the cause), and the next start goes without it
                $win = Start-HostApp $offline
                if (-not $win.Seen) { Bad ('the host PC, the second time with tests: ' + (Tell-Window $win)) }
                else {
                    Check (@(Get-Said $win.Handle 'Quiet log').Count -eq 1 -and @(Get-Said $win.Handle "*It runs with every play session until $hsUntilDay.").Count -eq 1 -and @(Get-Said $win.Handle '*Check everything*').Count -eq 0) 'the next time the screen lists the test that goes on, with its last day, and no longer the one that is finished'
                    Check (Press-Button $win.Handle 'Host a game') 'Host a game is pressed'
                    $after = Wait-AppWindow $hsMark $hosting 90
                    Check ($after.Seen) ('there is no question this time, because it was answered, and the game starts: ' + (Tell-Window $after))
                    Check-TestsStart 'Host a game with the test that goes on' @('-Xlog:safepoint:file=gclogs/quiet-%p.log') ''
                    Stop-StandIn 'ProjectZomboid64' $hsGame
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

                        # ---- "Ask me" unticked: a test that only records starts unasked; one that changes how Java runs still asks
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
                # From here on the tests folder is empty again; "Ask me" stays unticked for the test of the very last case.
                Get-ChildItem -LiteralPath $hsTests -Filter '*.json' -File | Remove-Item -Force
                Put-File (Join-Path $hsBase 'tests-answers.json') '{ "ask": false, "tests": {} }'
                try { Check-HostDesk } catch { Bad "the host desk: the check itself stopped: $($_.Exception.Message) (line $($_.InvocationInfo.ScriptLineNumber))" }

                # ---- Steam is open but nobody is logged in: the app waits, then asks, and never starts on a guess.
                #      Here the game's Java can't load add-ons (no instrument.dll): the app finds that out by trying.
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
                # _JAVA_OPTIONS on this PC holds what Java can't use: the try-out must ignore it, the app must leave it.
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
                        # The same with Play; then Steam's program is found, and Try again goes on with the button that was pressed.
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

                # ---- from the button to a server that gets through: the game is now the stand-in starter, which gives what
                #      stands in front of "--" to its own Java and hosts with the stand-in server (15 downloads if unread)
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
                        Get-ChildItem -LiteralPath $hsTests -Filter '*.json' -File | Remove-Item -Force
                        if ($hostRun.Reader) { Put-Test 'starter-log' 'Starter log' @{ game_java_options = @('-Xlog:gc:file=gclogs/starter-%p.log'); folders = @('{game}\gclogs') } }
                        # The stand-in server has no ZombieBuddy to load: the starter notes what JDK_JAVA_OPTIONS held and drops it.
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
                                    # The stand-in game stays until the reader has written down all it read, so the file is whole now.
                                    $hsKept = "" + (Read-All (Join-Path $hsCache 'coop-server-stderr.txt'))
                                    $hsKeptDownloads = Count-Text $hsKept '(2095) : Install library folder not found'
                                    $hsKeptHeading = $hsKept -match 'reading its error output \(agent \d+\.\d+\.\d+, premain\)'
                                    $hsKeptLength = $hsKept.Length
                                    Check ($hsKeptDownloads -eq 40 -and $hsKeptHeading) ('  and its error messages are kept next to coop-console.txt, under a heading that says the reader came in when the game started (premain)' + $(if ($hsKeptDownloads -ne 40 -or -not $hsKeptHeading) { " (kept: $hsKeptDownloads of 40 downloads in $hsKeptLength characters; that heading is " + $(if ($hsKeptHeading) { 'there' } else { 'NOT there' }) + '; the game said: ' + (@($gameSaid -split "`r?`n" | Where-Object { $_ -match '^(RESULT|GAME (agent|add-on))' }) -join ' | ') + ')' } else { '' }))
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
            # Only what this test put in the registry: neither key was there before (see the check at the top).
            Remove-Item -Path $(if ($hadValve) { $steamKey } else { $valveKey }) -Recurse -Force -ErrorAction SilentlyContinue
            if ($madeLinkKey) { Remove-Item -Path $linkKey -Recurse -Force -ErrorAction SilentlyContinue }
            foreach ($n in $hsKeep.Keys) { [Environment]::SetEnvironmentVariable($n, $hsKeep[$n]) }
            Remove-Item -LiteralPath $hsDir -Recurse -Force -ErrorAction SilentlyContinue
        }
        if ($StartShots -and $EchoScreens -and (Test-Path -LiteralPath $StartShots)) { Write-Pictures $StartShots }
    }
}

# ---- -Access: what a screen reader and the keyboard get on every preview screen
if ($Access) {
    $accDir = Join-Path ([IO.Path]::GetTempPath()) ('rvf access ' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
    $accMark = Split-Path $accDir -Leaf
    New-Item -ItemType Directory -Path (Join-Path $accDir 'copy') -Force | Out-Null
    Copy-Item -LiteralPath $appFile, (Join-Path $root 'gui\RVFriendsHost.ps1'), (Join-Path $root 'gui\rvfriends.ico') -Destination (Join-Path $accDir 'copy')
    $accKeep = [Environment]::GetEnvironmentVariable('RVF_BASE')
    $demoLine = [regex]::Match(("" + (Read-All $appFile)), '(?m)^\$DEMOS\s*=\s*(.+)$').Groups[1].Value
    $demoNames = @([regex]::Matches($demoLine, "'([a-z]+)'") | ForEach-Object { $_.Groups[1].Value })
    if ($Exe) {
        Copy-Item -LiteralPath $Exe -Destination (Join-Path $accDir 'copy')
        Start-Process -FilePath $Exe -ArgumentList ('-ListDemos "' + (Join-Path $accDir 'demos.txt') + '"') -Wait
        $demoNames = @(Get-Content -LiteralPath (Join-Path $accDir 'demos.txt'))
    }
    if ($demoNames.Count -lt 10) { Bad "couldn't read the list of preview screens from the app file (found $($demoNames.Count))" }
    try {
        $env:RVF_BASE = (Join-Path $accDir 'base')
        foreach ($demo in $demoNames) {
            $accArgs = '-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + (Join-Path $accDir 'copy\RVFriendsApp.ps1') + '" -Demo ' + $demo
            if ($Exe) { Start-Process -FilePath (Join-Path $accDir 'copy\RVFriends.exe') -ArgumentList "-Demo $demo" -WorkingDirectory $accDir }
            else { Start-Process -FilePath $ps -ArgumentList $accArgs -WindowStyle Hidden -WorkingDirectory $accDir }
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

# ---- -Helper: the app and the setup helper, start to finish (not on a PC that has Steam)
if ($Helper) {
    $steamHere = [bool](@('HKCU:\Software\Valve\Steam', 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam', 'HKLM:\SOFTWARE\Valve\Steam') | Where-Object { Test-Path $_ })
    if ($steamHere -and $env:GITHUB_ACTIONS -ne 'true') {
        Bad '-Helper runs the real setup helper, so it is only for a PC without Steam (GitHub''s test PC). It was skipped on this PC.'
    } else {
        $ADDON = 'RVFTBFreezeFix'
        $addonHash = $OUR_JARS["mods\Weapons\$ADDON\42\media\java\$ADDON.jar"]
        $tmp = Join-Path ([IO.Path]::GetTempPath()) ('rvf test ' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
        $fakeHome = Join-Path $tmp 'John Smith'
        $fakeLib  = Join-Path $tmp 'Program Files (x86)\Steam [masks]'
        $fakeGame = Join-Path $fakeLib 'steamapps\common\ProjectZomboid'
        $fakeWs   = Join-Path $fakeLib 'steamapps\workshop\content\108600'
        $bareGame = Join-Path $tmp 'game'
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
            if ($Exe) { $p = Start-Process -FilePath $Exe -ArgumentList $a[5..($a.Count - 1)] -PassThru }
            else { $p = Start-Process -FilePath $ps -ArgumentList $a -PassThru -WindowStyle Hidden }
            $until = (Get-Date).AddMinutes(4)
            while (-not $p.WaitForExit(2000)) {
                $until = Extend-WhileDownloading $until 240
                if ((Get-Date) -gt $until) { try { $p.Kill() } catch {}; Bad "${name}: the app did not finish its test run in 4 minutes without a download"; break }
            }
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
        foreach ($n in 'USERPROFILE', 'RVF_BASE', 'RVF_BRANCH', 'RVF_TEST_GAME', 'RVF_TEST_PLAN', 'RVF_TEST_VERSION', 'RVF_FILES') { $keep[$n] = [Environment]::GetEnvironmentVariable($n) }
        try {
            # USERPROFILE is a folder of our own: the setup's Zomboid folder and ZombieBuddy's approvals live under it.
            $env:USERPROFILE = $fakeHome; $env:RVF_BASE = $tmp
            $branch = "$env:GITHUB_SHA"
            if ($branch) { $env:RVF_BRANCH = $branch; Write-Host "        downloading commit $branch like a player would" }
            else { Copy-Item -LiteralPath $root -Destination (Join-Path $tmp 'app') -Recurse }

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

            # ---- an update of a setup that is there: only what changed, the whole download when that can't be had, and a line that is down
            if ($branch) {
                $setup = Join-Path $tmp 'app'
                $filesDir = Join-Path $tmp 'files on GitHub'; $wanted = Join-Path $tmp 'wanted'
                & git -C $root -c core.autocrlf=false archive --format=zip -o "$wanted.zip" HEAD
                [IO.Compression.ZipFile]::ExtractToDirectory("$wanted.zip", $wanted)
                & python (Join-Path $root 'tools\changed_files.py') $filesDir --repo $root | Out-Null
                $listed = @(Get-ChildItem -LiteralPath $filesDir -Recurse -Filter "$ver.txt")
                Check ($LASTEXITCODE -eq 0 -and $listed.Count -eq 1) 'the list of this version''s files and their contents were made'
                function Read-Setup($folder) {
                    $start = $folder.Length + 1
                    return (@(Get-ChildItem -LiteralPath $folder -Recurse -File | ForEach-Object { "$(Hash256 $_.FullName) $($_.FullName.Substring($start))" } | Sort-Object) -join "`n")
                }
                $wantedSetup = Read-Setup $wanted
                function Make-Older {
                    Remove-Item -LiteralPath (Join-Path $setup 'mods\Interface') -Recurse -Force
                    Put-File (Join-Path $setup 'version.txt') '2026.1.1.1'
                    Put-File (Join-Path $setup 'gone since.txt') 'an older version had this file'
                }
                $portFile = Join-Path $tmp 'files port.txt'; $sentFile = Join-Path $tmp 'files port.sent'
                function Start-Site($bytesBeforeItBreaks) {
                    Remove-Item -LiteralPath $portFile, $sentFile -Force -ErrorAction SilentlyContinue
                    $with = '"' + (Join-Path $root 'tools\test_changed_files.py') + '" --serve "' + $filesDir + '" "' + $portFile + '" ' + $bytesBeforeItBreaks
                    $started = Start-Process -FilePath (Get-Command python.exe).Source -ArgumentList $with -WindowStyle Hidden -PassThru
                    $env:RVF_FILES = "http://127.0.0.1:$(Read-Port $portFile)"
                    return $started
                }
                function Stop-Site($running) { Start-Sleep -Milliseconds 500; Stop-Process -Id $running.Id -Force -ErrorAction SilentlyContinue; return [long]("0" + (Read-All $sentFile)) }
                $env:RVF_TEST_VERSION = $ver
                $site = $null
                try {
                    $appLog = Join-Path $tmp 'app-log.txt'
                    Make-Older
                    $site = Start-Site 0
                    $res = Invoke-App 'changes' 'download' $bareGame; $all += $res.Details
                    $sent = Stop-Site $site
                    $whole = (Get-Item -LiteralPath "$wanted.zip").Length
                    Check ($sent -gt 0 -and $sent -lt $whole / 5) "$([math]::Round($sent / 1MB, 1)) MB came instead of $([math]::Round($whole / 1MB, 1))"
                    Check ((Read-All $appLog) -like '*update: downloaded only what changed: *') 'an update of a setup that is there fetches only what changed'
                    Check ((Read-Setup $setup) -ceq $wantedSetup) 'and ends with exactly the files of the whole download'
                    Check (-not (Test-Path -LiteralPath (Join-Path $tmp 'download')) -and -not (Test-Path -LiteralPath (Join-Path $tmp 'app.old'))) 'and leaves nothing of the download behind'

                    $goodList = [IO.File]::ReadAllBytes($listed[0].FullName)
                    Put-File $listed[0].FullName "rvfriends-files 2`n"
                    Make-Older
                    $site = Start-Site 0
                    $res = Invoke-App 'changeswhole' 'download' $bareGame; $all += $res.Details
                    Check ((Read-All $appLog) -like '*update: could not get only what changed (code 1)*') 'with a list this setup can''t read, the app says so in its log'
                    Check ((Read-Setup $setup) -ceq $wantedSetup) 'and takes the whole download instead'

                    [IO.File]::WriteAllBytes($listed[0].FullName, $goodList)
                    [void](Stop-Site $site)
                    Make-Older
                    $olderSetup = Read-Setup $setup
                    $site = Start-Site ($goodList.Length + 1500000)
                    $res = Invoke-App 'changesbroken' 'download' $bareGame
                    [void](Stop-Site $site)
                    Expect-Line $res 1 "run1|Couldn't get the update|*" 'when the line breaks halfway the app says it couldn''t get the update'
                    $env:RVF_BRANCH = 'no-such-branch'; $env:RVF_TEST_VERSION = $null
                    $res = Invoke-App 'changesoffline' 'download' $bareGame
                    Expect-Line $res 1 "run1|Couldn't get the update|*" 'and again when Try again is pressed with nothing in reach'
                    Check ((Read-Setup $setup) -ceq $olderSetup) 'both leave the setup as it was'
                    $env:RVF_BRANCH = $branch; $env:RVF_TEST_VERSION = $ver
                    $site = Start-Site 0
                    $res = Invoke-App 'changesresumed' 'download' $bareGame; $all += $res.Details
                    $sentNow = Stop-Site $site
                    Check ((Read-Setup $setup) -ceq $wantedSetup) 'with the line back the update arrives'
                    Check ($sentNow -gt 0 -and $sentNow -lt $sent - 1000000) "and goes on where it stopped: $([math]::Round($sentNow / 1MB, 1)) MB came this time"
                    Check ((@(("" + (Read-All $appLog)) -split "\r?\n" | Where-Object { $_ -like '*update: *' })[-1]) -like '*update: downloaded only what changed: *') 'without the whole download'

                    Make-Older
                    $inUse = [IO.File]::Open((Join-Path $setup 'version.txt'), 'Open', 'Read', 'ReadWrite')
                    $site = Start-Site 0
                    try { $res = Invoke-App 'changesheld' 'download' $bareGame } finally { $inUse.Dispose(); [void](Stop-Site $site) }
                    Expect-Line $res 1 "run1|Couldn't get the update|*" 'when another program holds a file of the setup the app says it couldn''t get the update'
                    Check ((Read-Setup $setup) -ceq $olderSetup) 'and leaves the setup as it was'
                    $site = Start-Site 0
                    $res = Invoke-App 'changesfreed' 'download' $bareGame; $all += $res.Details
                    $sentNow = Stop-Site $site
                    Check ((Read-Setup $setup) -ceq $wantedSetup -and $sentNow -lt $goodList.Length + 100000) "with the file free the update goes in without downloading it again: $([math]::Round($sentNow / 1MB, 1)) MB came this time"
                } finally {
                    if ($site) { Stop-Process -Id $site.Id -Force -ErrorAction SilentlyContinue }
                    $env:RVF_BRANCH = $branch
                    foreach ($n in 'RVF_FILES', 'RVF_TEST_VERSION') { [Environment]::SetEnvironmentVariable($n, $keep[$n]) }
                    Remove-Item -LiteralPath $setup -Recurse -Force -ErrorAction SilentlyContinue
                    [IO.Directory]::Move($wanted, $setup)
                }
            }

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
            Put-File $nreOurs 'the copy an older setup put here'
            Put-File ($nreOurs + '.rvfriends-created') 'Created by RVFriends all-in-one setup.'
            Put-File ($nreOurs + '.pre-rvfriends-backup') 'an even older copy'

            $res = Invoke-App 'nogamefile' 'setup' $fakeGame; $all += $res.Details
            Expect-Line $res 1 'run1|Something went wrong|*|A game file is missing (ProjectZomboid64.json). In Steam,*' 'a missing game file: the app shows the problem and how to fix it'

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
            $gameOptsFile = Join-Path $fakeHome 'Zomboid\options.ini'; $vehTexMark = $gameOptsFile + '.rvfriends-vehicle-textures'; $itemTexMark = $gameOptsFile + '.rvfriends-model-textures'
            Put-File $gameOptsFile "version=1`r`nmaxTextureSize=1`r`nmaxVehicleTextureSize=2`r`nfps=60`r`n"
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
            $ourMods = @(Get-ChildItem -LiteralPath (Join-Path $tmp 'app\mods') -Directory | ForEach-Object { Get-ChildItem -LiteralPath $_.FullName -Directory })
            $inRepo = $ourModDirs
            $notWhole = @($ourMods | Where-Object { (Files-Of (Join-Path $zmods $_.Name)) -ne (Files-Of $_.FullName) -or -not (Test-Path -LiteralPath (Join-Path $zmods "$($_.Name)\common")) -or -not (Test-Path -LiteralPath (Join-Path $zmods ($_.Name + '.rvfriends-created'))) })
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
            $held = @($am | Where-Object { $_.id -eq 'RVFHeldItemsFix' })
            $heldHash = $OUR_JARS['mods\Interface\RVFHeldItemsFix\42\media\java\client\RVFHeldItemsFix.jar']
            Check ($held.Count -eq 1 -and $held[0].jar_hash -eq $heldHash -and $held[0].decision -eq $true -and @($held[0].PSObject.Properties | Where-Object { $_.Name -eq 'workshop_id' }).Count -eq 0) 'ZombieBuddy has the Held Items Fix approved, by its exact fingerprint, with no Workshop number'
            $recoilJar = Join-Path $zmods 'RVFRecoil\42\media\java\client\RVFRecoil.jar'
            $recoilHash = $OUR_JARS['mods\Weapons\RVFRecoil\42\media\java\client\RVFRecoil.jar']
            Check ((Test-Path -LiteralPath $recoilJar) -and (Hash256 $recoilJar) -eq $recoilHash -and [Array]::IndexOf($ticked, 'RVFRecoil') -gt [Array]::IndexOf($ticked, 'ProjectViewpointADS') -and [Array]::IndexOf($ticked, 'ProjectViewpointADS') -ge 0) 'Steady Recoil is in Zomboid\mods, byte for byte, and ticked after Recoil & ADS'
            $recoil = @($am | Where-Object { $_.id -eq 'RVFRecoil' })
            Check ($recoil.Count -eq 1 -and $recoil[0].jar_hash -eq $recoilHash -and $recoil[0].decision -eq $true -and @($recoil[0].PSObject.Properties | Where-Object { $_.Name -eq 'workshop_id' }).Count -eq 0) 'ZombieBuddy has Steady Recoil approved, by its exact fingerprint, with no Workshop number'
            $drivingJar = Join-Path $zmods 'RVFDrivingView\42\media\java\client\RVFDrivingView.jar'
            $drivingHash = $OUR_JARS['mods\Vehicles\RVFDrivingView\42\media\java\client\RVFDrivingView.jar']
            Check ((Test-Path -LiteralPath $drivingJar) -and (Hash256 $drivingJar) -eq $drivingHash -and [Array]::IndexOf($ticked, 'RVFDrivingView') -gt [Array]::IndexOf($ticked, 'Viewpoint') -and [Array]::IndexOf($ticked, 'Viewpoint') -ge 0) 'Driving View is in Zomboid\mods, byte for byte, and ticked after Viewpoint'
            $driving = @($am | Where-Object { $_.id -eq 'RVFDrivingView' })
            Check ($driving.Count -eq 1 -and $driving[0].jar_hash -eq $drivingHash -and $driving[0].decision -eq $true -and @($driving[0].PSObject.Properties | Where-Object { $_.Name -eq 'workshop_id' }).Count -eq 0) 'ZombieBuddy has Driving View approved, by its exact fingerprint, with no Workshop number'
            Check (@($am | Where-Object { $_.jar_hash -eq $zbHash -and $_.id -eq 'ZombieBuddy' }).Count -eq 1) 'ZombieBuddy''s own file, which its two mod.info files both name as ../libs/ZombieBuddy.jar, is approved once'
            $scriptFilesHash = $OUR_JARS['mods\Fixes\RVFScriptFiles\42\media\java\RVFScriptFiles.jar']
            $scriptFiles = @($am | Where-Object { $_.id -eq 'RVFScriptFiles' })
            Check ($scriptFiles.Count -eq 1 -and $scriptFiles[0].jar_hash -eq $scriptFilesHash -and $scriptFiles[0].decision -eq $true -and @($scriptFiles[0].PSObject.Properties | Where-Object { $_.Name -eq 'workshop_id' }).Count -eq 0) 'ZombieBuddy has Script Files approved, by its exact fingerprint, with no Workshop number'
            $compatHash = $OUR_JARS['mods\Fixes\RVFCompat\42\media\java\RVFCompat.jar']
            $compat = @($am | Where-Object { $_.id -eq 'RVFCompat' })
            Check ($compat.Count -eq 1 -and $compat[0].jar_hash -eq $compatHash -and $compat[0].decision -eq $true -and @($compat[0].PSObject.Properties | Where-Object { $_.Name -eq 'workshop_id' }).Count -eq 0) 'ZombieBuddy has the 42.23 Compat add-on approved, by its exact fingerprint, with no Workshop number'
            $rvfuiHash = $OUR_JARS['mods\Interface\RVFUI\42\media\java\client\RVFUI.jar']
            $rvfui = @($am | Where-Object { $_.id -eq 'RVFUI' })
            Check ($rvfui.Count -eq 1 -and $rvfui[0].jar_hash -eq $rvfuiHash -and $rvfui[0].decision -eq $true -and @($rvfui[0].PSObject.Properties | Where-Object { $_.Name -eq 'workshop_id' }).Count -eq 0) 'ZombieBuddy has RVF UI''s map part approved, by its exact fingerprint, with no Workshop number'
            $radialHash = $OUR_JARS['mods\Interface\RVFRadial\42\media\java\client\RVFRadial.jar']
            $radial = @($am | Where-Object { $_.id -eq 'RVFRadial' })
            Check ($radial.Count -eq 1 -and $radial[0].jar_hash -eq $radialHash -and $radial[0].decision -eq $true -and @($radial[0].PSObject.Properties | Where-Object { $_.Name -eq 'workshop_id' }).Count -eq 0) 'ZombieBuddy has RVF Radial''s typing part approved, by its exact fingerprint, with no Workshop number'
            $roadworthyHash = $OUR_JARS['mods\Vehicles\RVFRoadworthy\42\media\java\client\RVFRoadworthy.jar']
            $roadworthy = @($am | Where-Object { $_.id -eq 'RVFRoadworthy' })
            Check ($roadworthy.Count -eq 1 -and $roadworthy[0].jar_hash -eq $roadworthyHash -and $roadworthy[0].decision -eq $true -and @($roadworthy[0].PSObject.Properties | Where-Object { $_.Name -eq 'workshop_id' }).Count -eq 0) 'ZombieBuddy has RVF Roadworthy''s brakes approved, by its exact fingerprint, with no Workshop number'
            $eavesHash = $OUR_JARS['mods\Fixes\RVFRoofEaves\42\media\java\client\RVFRoofEaves.jar']
            $eaves = @($am | Where-Object { $_.id -eq 'RVFRoofEaves' })
            Check ($eaves.Count -eq 1 -and $eaves[0].jar_hash -eq $eavesHash -and $eaves[0].decision -eq $true -and @($eaves[0].PSObject.Properties | Where-Object { $_.Name -eq 'workshop_id' }).Count -eq 0) 'ZombieBuddy has RVF Roof Eaves approved, by its exact fingerprint, with no Workshop number'
            $beltsHash = $OUR_JARS['mods\Vehicles\RVFSeatBelts\42\media\java\RVFSeatBelts.jar']
            $belts = @($am | Where-Object { $_.id -eq 'RVFSeatBelts' })
            Check ($belts.Count -eq 1 -and $belts[0].jar_hash -eq $beltsHash -and $belts[0].decision -eq $true -and @($belts[0].PSObject.Properties | Where-Object { $_.Name -eq 'workshop_id' }).Count -eq 0) 'ZombieBuddy has RVF Seat Belts approved, by its exact fingerprint, with no Workshop number'
            Check ($am.Count -eq 15) "the second run added nothing twice ($($am.Count) approvals, 15 expected)"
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
            Check ((Read-All $gameOptsFile) -eq "version=1`r`nmaxTextureSize=4`r`nmaxVehicleTextureSize=4`r`nfps=60`r`n" -and (Read-All $vehTexMark) -eq '2' -and (Read-All $itemTexMark) -eq '1' -and $res.Details -like '*Character and item texture size raised from 256 px to 2048 px*' -and $res.Details -like '*Vehicle texture size raised from 512 px to 2048 px*') 'the game''s texture sizes are raised to 2048 px, from 512 for vehicles and 256 for everything else, the rest of options.ini is as it was, and the old sizes are noted for undo'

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
            Check (-not (Test-Path -LiteralPath $nreOurs) -and -not (Test-Path -LiteralPath ($nreOurs + '.rvfriends-created')) -and -not (Test-Path -LiteralPath ($nreOurs + '.pre-rvfriends-backup')) -and (Test-Path -LiteralPath (Join-Path $nreLua 'NRE_Scan.lua'))) 'the elevators fix lives in RVFFixes now: the copy an older setup put into Nick''s Rideable Elevators is gone, and that mod''s own files are not touched'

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

            if ($branch) {
                $heavy = 'RVFWiperMenu'
                $heavyDir = Join-Path $zmods $heavy; $plainFiles = Files-Of $heavyDir
                $heavyList = Join-Path $setup "installer\models\$heavy.txt"
                $heavyFolder = Join-Path $tmp "big models\$heavy"; $heavyWanted = Join-Path $tmp 'mod with models'
                New-Item -ItemType Directory -Path (Split-Path $heavyList -Parent), (Join-Path $heavyFolder '42\media\models_X') -Force | Out-Null
                $random = New-Object Random 5
                function Put-Model($name) { $bytes = New-Object byte[] 100000; $random.NextBytes($bytes); [IO.File]::WriteAllBytes((Join-Path $heavyFolder "42\media\models_X\$name"), $bytes) }
                function Publish-Models($number) {
                    $made = & python (Join-Path $root 'tools\model_files.py') $filesDir $heavyFolder --number $number --repository someone/models
                    Copy-Item -LiteralPath "$made" -Destination $heavyList -Force
                    Remove-Item -LiteralPath $heavyWanted -Recurse -Force -ErrorAction SilentlyContinue
                    Copy-Item -LiteralPath (Join-Path $setup "mods\Vehicles\$heavy") -Destination $heavyWanted -Recurse
                    Copy-Item -LiteralPath (Join-Path $heavyFolder '42') -Destination $heavyWanted -Recurse -Force
                }
                $site = $null
                try {
                    foreach ($n in 1..30) { Put-Model "big $n.x" }
                    Publish-Models 1
                    $site = Start-Site 1000000
                    $res = Invoke-App 'modelsbroken' 'setup' $fakeGame; $all += $res.Details
                    [void](Stop-Site $site)
                    Expect-Line $res 1 "run1|Steam isn't ready yet|steam||*The connection broke before all models of $heavy had arrived*" 'when the line breaks while our big models come, the setup finishes the rest and says so'
                    $site = Start-Site 0
                    $res = Invoke-App 'models' 'setup' $fakeGame; $all += $res.Details
                    $sent = Stop-Site $site
                    Check ((Files-Of $heavyDir) -eq (Files-Of $heavyWanted)) 'the next setup puts them into the mod in Zomboid\mods, byte for byte'
                    Check ($sent -gt 0 -and $sent -lt 2300000) "and goes on where it stopped: $sent of 3000000 bytes came this time"
                    $res = Invoke-App 'modelsagain' 'setup' $fakeGame; $all += $res.Details
                    Check ($res.Details -like "*$heavy has all its models (new: 0 files*" -and $res.Details -like "*$heavy mod already up to date*") 'a setup after that needs no connection for them'
                    Put-Model 'big 7.x'; Remove-Item -LiteralPath (Join-Path $heavyFolder '42\media\models_X\big 9.x')
                    Publish-Models 2
                    $site = Start-Site 0
                    $res = Invoke-App 'modelsnewer' 'setup' $fakeGame; $all += $res.Details
                    $sent = Stop-Site $site
                    Check ((Files-Of $heavyDir) -eq (Files-Of $heavyWanted)) 'a newer set replaces the changed model and takes the dropped one out'
                    Remove-Item -LiteralPath $heavyList
                    $res = Invoke-App 'modelsgone' 'setup' $fakeGame; $all += $res.Details
                    Check ((Files-Of $heavyDir) -eq $plainFiles -and -not (Test-Path -LiteralPath (Join-Path $tmp 'models'))) 'and a version without big models leaves none behind'
                } finally {
                    if ($site) { Stop-Process -Id $site.Id -Force -ErrorAction SilentlyContinue }
                    [Environment]::SetEnvironmentVariable('RVF_FILES', $keep['RVF_FILES'])
                }
            }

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
            Check ((Read-All $gameOptsFile) -eq "version=1`r`nmaxTextureSize=1`r`nmaxVehicleTextureSize=2`r`nfps=60`r`n" -and -not (Test-Path -LiteralPath $vehTexMark) -and -not (Test-Path -LiteralPath $itemTexMark)) 'undo put the texture sizes back to 512 px for vehicles and 256 px for everything else'
            Put-File $gameOptsFile "version=1`r`nmaxTextureSize=4`r`nmaxVehicleTextureSize=2`r`n"
            Check ((Hash256 $tbJar) -eq $tbHash -and (Hash256 $uiJar) -eq $uiHash) 'undo left True Ballistics and Interface alone'
            Check ((Read-Pic $maskPng) -eq $picNewer -and -not (Test-Path -LiteralPath ($maskPng + '.pre-vp017-backup'))) 'undo put the clothing mask picture back'
            Check (-not (Test-Path -LiteralPath $nreOurs) -and -not (Test-Path -LiteralPath ($nreOurs + '.rvfriends-created'))) 'undo took our Lua file out of Nick''s Rideable Elevators'

            $answerFile = Join-Path $tmp 'approve-java.txt'
            Put-File $answerFile 'no'
            $apprOwn = '{"formatVersion":2,"mods":[{"id":"ViewpointTrueBallistics","workshop_id":3838190887,"jar_hash":"' + $tbHash + '","decision":true,"time":"2026-12-01T10:00:00Z"},{"id":"RVFRecoil","jar_hash":"' + $recoilHash + '","decision":false,"time":"2026-12-01T10:00:05Z"}]}'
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
            Expect-Line $res 1 "run1|Steam isn't ready yet|steam||*You chose to approve the server's mods yourself, and 12 of its 14 Java mod files have no answer yet.*" 'a No to "Approve the server''s mods for me", with a Yes for one mod and a No for another already in ZombieBuddy''s own file: the player is told that the game will still ask about 10 of the 12'
            Expect-Line $res 1 "run1|*ZombieBuddy remembers a No for 1 of the server's Java mod files*" 'and that ZombieBuddy remembers a No for one of them'
            Check ((Read-All $apprFile) -eq $apprOwn -and -not (Test-Path -LiteralPath ($apprFile + '.pre-rvfriends-backup')) -and -not (Test-Path -LiteralPath ($apprFile + '.rvfriends-created')) -and $res.Details -notlike '*Approved * Java mod file*') 'after that No the setup left ZombieBuddy''s approvals exactly as they were'
            Check ([IO.File]::ReadAllBytes($heldPng)[24] -eq 8 -and (Read-Pic ($heldPng + '.pre-vp017-backup')) -eq $picOlder) 'the mask picture that was held open before is saved again now, with its backup'
            Check ((Read-Zip $uiJar 'vpui/VP.class') -eq $classAfter -and (Read-Zip $uiJar 'vpui/Other.class') -eq 'another class of the mod' -and $res.Details -like '*Viewpoint - Interface: fix applied to your copy*') 'the Interface fix, tried on a small jar with a patch made for it on the spot: once the jar is free the class in it is the fixed one, and the jar''s other class is as it was'
            Check ((Test-Path -LiteralPath ($uiJar + '.pre-rvfriends-backup')) -and (Hash256 ($uiJar + '.pre-rvfriends-backup')) -eq $uiHash -and -not (Test-Path -LiteralPath ($uiJar + '.rvfriends-new'))) 'the jar as it was before is kept beside it, and no half-made file is left'
            $uiFixed = Hash256 $uiJar
            $apprAllYes = '{"formatVersion":2,"mods":[' + ((@($tbHash, $recoilHash, $addonHash, $heldHash, $drivingHash, $scriptFilesHash, $compatHash, $rvfuiHash, $radialHash, $eavesHash, $beltsHash, $roadworthyHash, $uiFixed, (Hash256 $zbJar)) | ForEach-Object { '{"id":"answered in the game","jar_hash":"' + $_ + '","decision":true,"time":"2026-12-01T10:00:00Z"}' }) -join ',') + ']}'
            Put-File $apprFile $apprAllYes
            Check ((Read-All $vehTexMark) -eq '2' -and ("" + (Read-All $gameOptsFile)) -like '*maxTextureSize=4*maxVehicleTextureSize=4*' -and $res.Details -like '*Character and item texture size already 2048 px*') 'a setup after undo raises the vehicle texture size again, and keeps the 2048 px a player has for everything else'
            Put-File $gameOptsFile "version=1`r`nmaxTextureSize=2`r`nmaxVehicleTextureSize=3`r`n"
            $res = Invoke-App 'approvedbyhand' 'setup' $fakeGame; $all += $res.Details
            Check ((@($res.Lines) -join ' ') -notlike '*You chose to approve*' -and $res.Details -like '*all 14 Java mod files on the server list have your Yes*' -and (Read-All $apprFile) -eq $apprAllYes) 'once the player has said Yes to all 14 in the game, the note about approving them is gone, and the approvals are still exactly the player''s own'
            Check ((Read-All $gameOptsFile) -eq "version=1`r`nmaxTextureSize=2`r`nmaxVehicleTextureSize=3`r`n" -and $res.Details -like '*Vehicle texture size left as it is*' -and $res.Details -like '*Character and item texture size left as it is*') 'texture sizes the player lowered in the game stay as they set them'
            Put-File $answerFile 'yes'

            $res = Invoke-App 'undonogame' 'undo' (Join-Path $tmp 'no game here'); $all += $res.Details
            Expect-Line $res 1 "run1|Everything was put back|||Project Zomboid wasn't found on this PC*" 'undo after the game was removed from the PC: it ends on "Everything was put back", with a note about the game''s own files'
            Check (@($ourMods | Where-Object { Test-Path -LiteralPath (Join-Path $zmods $_) }).Count -eq 0 -and (Read-All $modsFile) -eq $modsBefore -and -not (Test-Path -LiteralPath ($modsFile + '.pre-rvfriends-backup'))) 'undo without the game: our mods and the main-menu mod list in the user folder were put back all the same'
            Check ((Read-All (Join-Path $retired '42\mod.info')) -eq $retiredInfo) 'undo left the player''s own folder of the mod that came off the list alone as well'
            Check (("" + (Read-All $jsonFile)) -like '*zbNative*' -and (Test-Path -LiteralPath ($jsonFile + '.pre-rvfriends-backup'))) 'undo without the game: the launch files in the game folder it could not find stayed as they were'
            Check (-not (Test-Path -LiteralPath $optsFile) -and -not (Test-Path -LiteralPath ($optsFile + '.rvfriends-created')) -and (Read-All $propsFile) -eq $propsOwn) 'undo removed a ModOptions.ini that held nothing but the setup''s two settings, and left the Viewpoint settings it had not changed'
            Check ((Read-All $gameOptsFile) -eq "version=1`r`nmaxTextureSize=2`r`nmaxVehicleTextureSize=3`r`n" -and -not (Test-Path -LiteralPath $vehTexMark) -and -not (Test-Path -LiteralPath $itemTexMark)) 'undo keeps the texture sizes the player picked'

            $hostIni = Join-Path $fakeHome 'Zomboid\Server\RVFriendsSPMP.ini'
            Put-File $hostIni "Mods=ZombieBuddy`r`n"
            $ownMod = Join-Path $zmods 'RVFFixes'; $newMod = Join-Path $zmods 'RVFCareers'
            foreach ($gone in $ownMod, ($ownMod + '.rvfriends-created'), $newMod, ($newMod + '.rvfriends-created'), ($propsFile + '.rvfriends-created'), $retired) {
                if (Test-Path -LiteralPath $gone) { Remove-Item -LiteralPath $gone -Recurse -Force }
            }
            Copy-Item -LiteralPath (Join-Path $tmp 'app\mods\Fixes\RVFFixes') -Destination $ownMod -Recurse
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
            (Get-Item -LiteralPath $gameOptsFile).IsReadOnly = $true
            $res = Invoke-App 'hostsetup' 'setup' $fakeGame; $all += $res.Details
            Check ((Read-All $gameOptsFile) -eq "version=1`r`nmaxTextureSize=2`r`nmaxVehicleTextureSize=3`r`n" -and -not (Test-Path -LiteralPath $itemTexMark) -and $res.Details -like "*Vehicle texture size couldn't be raised*Character and item texture size couldn't be raised*") 'options.ini that may not be written to: the setup goes on, says so, and tries again the next time'
            (Get-Item -LiteralPath $gameOptsFile).IsReadOnly = $false
            Put-File $itemTexMark '1'
            Put-File $gameOptsFile "version=1`r`nmaxTextureSize=4`r`nmaxVehicleTextureSize=3`r`n"
            (Get-Item -LiteralPath $gameOptsFile).IsReadOnly = $true
            Check ((Read-All ($tbJar + '.pre-rvfriends-backup')) -eq 'what an older setup saved' -and $res.Details -like "*True Ballistics: its file couldn't be read, so it was left as it is*") 'a True Ballistics file that can''t be read as a jar: the original an older setup saved beside it is kept, and the setup says so'
            Expect-Line $res 1 "run1|Steam isn't ready yet|steam||*Your ZombieBuddy approvals file is in a newer form than this setup knows (format 3)*" 'an approvals file in a form newer than the setup knows: the screen says that it wasn''t changed'
            Check ((Read-All $apprFile) -eq $apprNewer -and -not (Test-Path -LiteralPath ($apprFile + '.pre-rvfriends-backup'))) 'that approvals file is exactly as it was'
            Check ((Hash256 $uiJar) -eq $uiFixed -and $res.Details -like '*Viewpoint - Interface: fix already in place*') 'a later setup finds the Interface fix in place and leaves the jar as it is'
            $topMB = [Math]::Max(6144, $memMB)
            Check ((Read-All $jsonFile) -eq (Game-Json '-agentlib:zbNative', '-Djava.awt.headless=true', "-Xms${topMB}m", "-Xmx${topMB}m", '-Dzomboid.steam=1')) "a launch file whose starting memory is above its maximum (-Xms8192m with -Xmx6144m, which Java refuses to start with): the starting memory is lowered to the maximum, $topMB MB"
            Expect-Line $res 1 "run1|Steam isn't ready yet|steam||*" 'the host PC (the one with Server\RVFriendsSPMP.ini): the setup runs'
            Check ((Read-All $ownFile) -eq $ownText -and -not (Test-Path -LiteralPath ($ownMod + '.rvfriends-created')) -and $res.Details -like '*RVFFixes is already in your mods folder (host PC: left as it is)*') 'the host PC: its own copy of one of our mods was left exactly as it was'
            Check ((Test-Path -LiteralPath (Join-Path $newMod '42\mod.info')) -and (Test-Path -LiteralPath ($newMod + '.rvfriends-created'))) 'the host PC: a mod of ours that it doesn''t have yet is installed'
            Check ((Read-All $modsFile) -eq $hostList -and $res.Details -like '*your main-menu Mods list was left as it is*') 'the host PC: its main-menu mod list was left exactly as it was'
            $hostProps = "" + (Read-All $propsFile)
            Check ($hostProps -like '*inventory.screen=false*' -and $hostProps -like '*shadows.size=4096*') 'the host PC: the Viewpoint settings the setup needs are set, and the others kept'
            $res = Invoke-App 'hostundo' 'undo' $fakeGame; $all += $res.Details
            Expect-Line $res 1 'run1|Everything was put back|*' 'the host PC: undo ends on "Everything was put back"'
            Check ((Read-All $itemTexMark) -eq '1' -and $res.Details -like "*Character and item texture size couldn't be put back*") 'undo goes on past an options.ini it may not write to, says so, and keeps the old size noted'
            (Get-Item -LiteralPath $gameOptsFile).IsReadOnly = $false
            Remove-Item -LiteralPath $itemTexMark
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
                $res = Use-BadLine (Get-Command python.exe).Source 'codeload.github.com 2 5000000' { Invoke-App 'undo-nofiles' 'undo' $fakeGame }; $all += $res.Details
                Expect-Line $res 1 'run1|Everything was put back|*' 'undo on a PC that no longer has the setup files: the app fetches them and ends on "Everything was put back"'
                Check ($res.Details -like '*Downloaded version*' -and $res.Details -notlike '*Step 1 of 7*' -and (Test-Path -LiteralPath (Join-Path $tmp 'app\installer\RVFriendsAllInOne.ps1'))) 'that run downloaded the setup files and then ran the undo, not a setup'
                Check ([regex]::Matches($res.Details, 'The whole download didn''t get through').Count -eq 2) 'on a line that cut the first two downloads after 5 MB'
            }

            Check ($all -notmatch 'Unexpected error|App error') 'no unexpected error in any run'
            if ($HelperShots -and $EchoScreens -and (Test-Path -LiteralPath $HelperShots)) { Write-Pictures $HelperShots }
        } finally {
            foreach ($n in $keep.Keys) { [Environment]::SetEnvironmentVariable($n, $keep[$n]) }
            Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}
# ---- -HostAgent: the host add-on reads the hosted server's error messages (needs JAVA_HOME)
if ($HostAgent) {
    $haJdk = "$env:JAVA_HOME"
    $haTools = @{}
    foreach ($n in 'java', 'javac', 'jar', 'jcmd') { $haTools[$n] = $(if ($haJdk) { Join-Path $haJdk "bin\$n.exe" } else { '' }) }
    if (-not $haJdk -or @($haTools.Values | Where-Object { -not (Test-Path -LiteralPath $_) }).Count -gt 0 -or -not (Test-Path -LiteralPath (Join-Path $haJdk 'bin\server\jvm.dll'))) {
        Bad '-HostAgent needs a Java development kit: JAVA_HOME must name a folder that has bin\java, javac, jar and jcmd. It was skipped.'
    } else {
        $haDir = Join-Path ([IO.Path]::GetTempPath()) ('rvf agent ' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
        $haMark = Split-Path $haDir -Leaf
        $haBuilt = Join-Path $haDir 'built'; $haStand = Join-Path $haDir 'stand-in'
        New-Item -ItemType Directory -Path $haDir, (Join-Path $haBuilt 'classes'), (Join-Path $haDir 'app folder') -Force | Out-Null
        $haSource = Join-Path $root 'hostagent'
        $haShipped = Join-Path $root 'gui\RVFriendsHostAgent.jar'
        $haFresh = Join-Path $haBuilt 'RVFriendsHostAgent.jar'
        $haSpaced = Join-Path $haDir 'app folder\RVFriendsHostAgent.jar'
        $haLauncher = Join-Path $haDir 'StandInLauncher.exe'
        $haLoose = Join-Path $env:PUBLIC ('rvf-agent-' + [Guid]::NewGuid().ToString('N').Substring(0, 8) + '.jar')     # a path without a space, for jcmd
        $haOther = Join-Path $env:PUBLIC ('RvfOther' + [Guid]::NewGuid().ToString('N').Substring(0, 8) + '.java')
        $haOtherJava = $null
        $haKeep = @{}
        foreach ($n in '_JAVA_OPTIONS', 'JAVA_TOOL_OPTIONS', 'JDK_JAVA_OPTIONS') { $haKeep[$n] = [Environment]::GetEnvironmentVariable($n) }
        $HA_START_HOSTING = 1530; $HA_START_PLAIN = 566
        function New-HaCache($runName) {
            $cache = Join-Path $haDir $runName
            New-Item -ItemType Directory -Path $cache -Force | Out-Null
            return $cache
        }
        function Get-HaHostArgs($runName, $downloads, $startBytes, $waitSec, $times, $waitFor, $agentJar) {
            $cache = New-HaCache $runName
            return ($(if ($agentJar) { '"-javaagent:' + $agentJar + '" ' } else { '' }) + '-cp "' + $haStand + '" "-Dstandin.cachedir=' + $cache + '" standin.StandInHost ' + "$downloads $startBytes $waitSec $times" + $(if ($waitFor) { ' 0 "' + $waitFor + '"' } else { '' }))
        }
        # $how: java (add-on as a Java option), variable (in _JAVA_OPTIONS, which the server takes over too),
        # starter (stand-in starter, add-on in front of "--": what Host a game does), starter-variable (variable only)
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
            Write-Host 'The host agent: the hosted server must not stop on its own unread error messages'
            Note ('Java kit: ' + $haJdk)

            $code = Run-Tool $haTools.javac ('--release 17 -Xlint:all -d "' + (Join-Path $haBuilt 'classes') + '" "' + (Join-Path $haSource 'src\rvfriends\hostagent\HostAgent.java') + '"') (Join-Path $haDir 'javac-agent.txt') 180
            $said = ("" + (Read-All (Join-Path $haDir 'javac-agent.txt')) + (Read-All (Join-Path $haDir 'javac-agent.txt.err'))).Trim()
            Check ($code -eq 0 -and $said -notmatch 'warning') ('the add-on compiles from its source (hostagent\src) with no warning' + $(if ($said) { ': ' + $said } else { '' }))
            $code = Run-Tool $haTools.jar ('--create --file "' + $haFresh + '" --manifest "' + (Join-Path $haSource 'MANIFEST.MF') + '" -C "' + (Join-Path $haBuilt 'classes') + '" .') (Join-Path $haDir 'jar.txt') 120
            Check ($code -eq 0 -and (Test-Path -LiteralPath $haFresh)) 'a fresh jar was built from that source'
            $trouble = Build-HostStandIns $haJdk $haStand $haLauncher $haDir
            Check (-not $trouble) ('the stand-in game and server compile, and the stand-in for ProjectZomboid64.exe was built' + $(if ($trouble) { ': ' + $trouble } else { '' }))
            Copy-Item -LiteralPath $haShipped -Destination $haSpaced -Force

            # ---- without the add-on the server stops where the arithmetic says: the pipe holds 4120 bytes, a download
            #      writes 2 lines of 82: 1530+30x82=3990, 4072 fits, 4154 not (16th); 566+43x82=4092, 4174 not (22nd)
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

            foreach ($jarRun in @(@{ Name = 'shipped'; Jar = $haShipped; Says = 'the jar in gui\' }, @{ Name = 'fresh'; Jar = $haFresh; Says = 'the jar built fresh from the source' })) {
                $with = Run-HaHost $jarRun.Name 40 $HA_START_HOSTING 30 1 $jarRun.Jar 'java'
                $null = Check-HaKept $jarRun.Name $with 'premain' "with $($jarRun.Says), given to the game's Java as an option,"
            }

            $twice = Run-HaHost 'twice' 40 $HA_START_HOSTING 30 2 $haShipped 'java'
            Check ($twice -match 'RESULT 1 finished last=status@Done' -and $twice -match 'RESULT 2 finished last=status@Done') 'hosting twice in the same game: both servers get through'
            Check ((Count-Text (Read-All (Join-Path $haDir 'twice\coop-server-stderr.txt')) 'reading its error output') -eq 2) '  and each server''s messages are kept under its own heading'

            # ---- the add-on in a variable: the server takes the game's variables over, and must leave the add-on idle
            $viaVariable = Run-HaHost 'variable' 40 $HA_START_HOSTING 30 1 $haShipped 'variable'
            $kept = Check-HaKept 'variable' $viaVariable 'premain' 'given in a variable (java.exe reads _JAVA_OPTIONS), which the server takes over from the game,'
            Check ((Count-Text $kept 'Picked up _JAVA_OPTIONS: -javaagent:') -eq 1) '  the server was handed the add-on too (Java''s own line about the variable is among its error messages), and left it idle'

            # ---- a game started the way the real one is: ProjectZomboid64.exe starts Java inside its own process, with
            #      its settings file's options and then those in front of a lone "--"; the stand-in starter does the same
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
            # The add-on in _JAVA_OPTIONS only: shows whether Java still reads the variable after the starter's delete.
            $starterVariable = Run-HaHost 'starter-variable' 40 $HA_START_HOSTING 8 1 $haSpaced 'starter-variable'
            Check ($starterVariable -match 'LAUNCHER set _JAVA_OPTIONS=') 'handed the add-on in the variable _JAVA_OPTIONS instead, the stand-in starter deletes that variable before it starts Java, as the real starter does'
            $javaSawIt = (("" + (Read-All (Join-Path $haDir 'starter-variable-out.txt.err'))) -match 'Picked up _JAVA_OPTIONS') -or ($starterVariable -match 'GAME agent-threads=1')
            if ($javaSawIt) { Note 'on this PC, Java in that process read the variable all the same (it keeps its own copy of the variables from before the starter deleted this one). Whether the real game''s Java does that too has not been tried, so the Host a game button does not count on it.' }
            else { Check ((Get-StoppedAt $starterVariable) -eq 15 -and $starterVariable -match 'GAME agent-threads=0') "  and Java then starts without the add-on: the server stops after 15 downloads (got $(Get-StoppedAt $starterVariable)). A variable is no way to hand the add-on to the game" }

            # ---- loaded with jcmd into a running game before Host is pressed (how it first ran on the host PC)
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

            # ---- loaded into a game whose server is already stuck: the server is let go at once. (On the host PC Steam
            #      then ended it for standing still over 15 s, so the add-on must be in before Host: it is no rescue.)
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
# ---- -HostDesk: the host desk's checks before hosting and its report of a game, against stand-in mod folders and logs
if ($HostDesk) {
    $hdDir = [IO.Path]::Combine([IO.Path]::GetTempPath(), 'rvf desk ' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
    try {
        . ([IO.Path]::Combine($root, 'gui', 'RVFriendsHost.ps1'))
        $hdHome = [IO.Path]::Combine($hdDir, 'home', 'Zomboid')
        $hdLib = [IO.Path]::Combine($hdDir, 'Steam Library', 'steamapps')
        $hdGame = [IO.Path]::Combine($hdLib, 'common', 'ProjectZomboid')
        $hdContent = [IO.Path]::Combine($hdLib, 'workshop', 'content', '108600')
        $hdReview = Join-Path $hdDir 'pz-review'
        $hdDesk = Join-Path $hdDir 'Host Desk'
        New-Item -ItemType Directory -Path $hdDesk -Force | Out-Null
        function Put-DeskFile([string[]]$parts, $lines) { Put-File ([IO.Path]::Combine([string[]](@($hdDir) + $parts))) ((@($lines) -join "`r`n") + "`r`n") }
        function Get-Rows($checks) { return @($checks.Rows | ForEach-Object { "[$($_.Glyph)] $($_.Text) | $($_.Sub)" }) }
        function Find-Row($rows, $like) { return @($rows | Where-Object { $_ -clike $like }).Count -eq 1 }
        function Get-DeskRequest($list) {
            return @{ ZomboidDir = $hdHome; GameDir = $hdGame; ServerFile = [IO.Path]::Combine($hdHome, 'Server', "$list.ini"); ReviewDir = $hdReview; DeskDir = $hdDesk }
        }

        # One Workshop item each; the game reads mod.info from the newest version folder it may use, else from common.
        $standIns = [ordered]@{
            '100' = @{ Good = @{ '42' = 'id=Good', 'versionMin=42.13' } }
            '101' = @{ Capped = @{ '42' = 'id=Capped', 'versionMax=42.22' } }
            '102' = @{ ViewpointVisualFixes = @{ '42' = 'id=ViewpointVisualFixes', 'versionMin=42.21', 'versionMax=42.22', 'require=\Good' } }
            '103' = @{ NeedsCapped = @{ '42' = 'id=NeedsCapped', 'require=\Capped,\Good' } }
            '104' = @{ NewName = @{ common = 'id=NewName', 'renamedFromId=OldName' } }
            '105' = @{ Dup = @{ '42' = 'id=Dup' } }
            '106' = @{ Dup = @{ '42' = 'id=Dup', 'versionMax=42.22.0' } }
            '108' = @{ BadVer = @{ '42' = 'id=BadVer', 'versionMin=42.16.+' } }
            '109' = @{ Future = @{ '42' = 'id=Future', 'versionMin=42.24' } }
            '110' = @{ Layers = @{ '42' = 'id=Layers', 'versionMax=42.20'; '42.13' = 'id=Layers', 'versionMax=42.22'; '42.23' = 'id=Layers', 'versionMin=42.23'; '42.30' = 'id=Layers', 'versionMin=42.30' } }
            '111' = @{ LetMeDrive = @{ '42' = 'id=LetMeDrive' } }
        }
        foreach ($item in $standIns.Keys) {
            foreach ($modName in $standIns[$item].Keys) {
                foreach ($folder in $standIns[$item][$modName].Keys) { Put-DeskFile @('Steam Library', 'steamapps', 'workshop', 'content', '108600', $item, 'mods', $modName, $folder, 'mod.info') (@("name=$modName stand-in") + $standIns[$item][$modName][$folder]) }
            }
        }
        Put-DeskFile @('Steam Library', 'steamapps', 'workshop', 'content', '108600', '111', 'mods', 'LetMeDrive', '42', 'media', 'lua', 'shared', 'LetMeDrive.lua') 'LetMeDrive.Scheduler = {}', 'function S.budget(state, config, paused, inGame, lastFrameMs, arrivals)', '  if arrivalGate then return 0 end', '  return config.maxBudgetMs', 'end'
        Put-DeskFile @('Steam Library', 'steamapps', 'workshop', 'content', '108600', '101', 'mods', 'Capped', '42', 'media', 'java', 'Capped.jar') 'stand-in for a jar'
        Put-DeskFile @('home', 'Zomboid', 'mods', 'RVFCompat', '42', 'mod.info') 'name=RV Friends Compat', 'id=RVFCompat'
        Put-DeskFile @('home', 'Zomboid', 'mods', 'RVFFixes', '42', 'mod.info') 'name=RV Friends Fixes', 'id=RVFFixes'
        Put-DeskFile @('home', 'Zomboid', 'Server', 'RVFriendsSPMP.ini') 'Public=false', 'Mods=Good;Capped;ViewpointVisualFixes;NeedsCapped;OldName;Dup;Ghost;BadVer;Future;Layers;LetMeDrive;RVFCompat;RVFFixes', 'WorkshopItems=100;101;102;103;104;105;106;107;108;109;110;111'
        Put-DeskFile @('home', 'Zomboid', 'Server', 'RVFriendsFine.ini') 'Mods=Layers;LetMeDrive;RVFFixes', 'WorkshopItems=110;111'
        Put-DeskFile @('home', 'Zomboid', 'version.txt') '42.23.0'
        Put-DeskFile @('Steam Library', 'steamapps', 'common', 'ProjectZomboid', 'projectzomboid.jar') 'stand-in for the game'
        $hdJar = Join-Path $hdGame 'projectzomboid.jar'
        $hdVersion = Join-Path $hdHome 'version.txt'
        (Get-Item -LiteralPath $hdJar).LastWriteTime = (Get-Date).AddDays(-3)
        (Get-Item -LiteralPath $hdVersion).LastWriteTime = (Get-Date).AddDays(-2)
        $now = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
        $installedLines = @(); $detailLines = @()
        foreach ($item in $standIns.Keys) {
            $updated = $(if ($item -eq '101' -or $item -eq '111') { $now - 3600 } else { $now - 10 * 86400 })
            $latest = $(if ($item -eq '100') { $updated + 500 } else { $updated })
            $installedLines += "`t`t""$item""", "`t`t{", "`t`t`t""size""`t`t""10""", "`t`t`t""timeupdated""`t`t""$updated""", "`t`t}"
            $detailLines += "`t`t""$item""", "`t`t{", "`t`t`t""timeupdated""`t`t""$updated""", "`t`t`t""latest_timeupdated""`t`t""$latest""", "`t`t}"
        }
        Put-DeskFile @('Steam Library', 'steamapps', 'workshop', 'appworkshop_108600.acf') (@('"AppWorkshop"', '{', "`t""appid""`t`t""108600""", "`t""NeedsUpdate""`t`t""0""", "`t""NeedsDownload""`t`t""0""",
            "`t""WorkshopItemsInstalled""", "`t{") + $installedLines + @("`t}", "`t""WorkshopItemDetails""", "`t{") + $detailLines + @("`t}", '}'))
        Put-DeskFile @('pz-review', 'reports', 'RVFriendsSPMP-2026-12-14', 'review.md') '# Mod review: RVFriendsSPMP', '', 'Date 2026-12-14. Game 42.22.2. List read from the server settings.'
        (Get-Item -LiteralPath ([IO.Path]::Combine($hdReview, 'reports', 'RVFriendsSPMP-2026-12-14', 'review.md'))).LastWriteTime = (Get-Date).AddDays(-4)
        Put-DeskFile @('pz-review', 'reports', 'RVFriendsFine-2026-12-17', 'review.md') '# Mod review: RVFriendsFine', '', 'Date 2026-12-17. Game 42.23.0.'
        (Get-Item -LiteralPath ([IO.Path]::Combine($hdReview, 'reports', 'RVFriendsFine-2026-12-17', 'review.md'))).LastWriteTime = (Get-Date).AddMinutes(-10)
        $anchors = @{ anchors = @(
            @{ fix = 'RVFFixes'; file = 'media/lua/shared/RVFFixes_LetMeDrive.lua'; target = 'LetMeDrive'; needs = @('function S\.budget\(state, config, paused, inGame, lastFrameMs, arrivals\)', 'LetMeDrive\.Scheduler\s*=', 'maxBudgetMs', 'arrivalGate'); why = 'stand-in' },
            @{ fix = 'RVFTickTrims'; file = 'media/lua/shared/RVFTickTrims.lua'; target = 'Good'; needs = @('not on the list, so never looked for'); why = 'stand-in' },
            @{ fix = 'RVFFixes'; file = 'media/scripts/RVFFixes_Good.txt'; target = 'Good'; in = 'scripts'; needs = @('module Base'); why = 'stand-in' },
            @{ fix = 'RVFFixes'; file = 'media/lua/client/RVFFixes_Capped.lua'; target = 'Capped'; needs = @('Capped\.hook'); why = 'stand-in' }) }
        Put-DeskFile @('pz-review', 'rules', 'known-problems.json') ($anchors | ConvertTo-Json -Depth 5)

        # ---- before hosting, on a list with something of every kind wrong
        $checks = Get-DeskChecks (Get-DeskRequest 'RVFriendsSPMP')
        $rows = Get-Rows $checks
        Note ('the checks said: ' + ($rows -join ' // '))
        Check (Find-Row $rows '`[ok`] Game 42.23.0 | Unchanged since your last start (*).') 'the game''s version, and that Steam has not updated the game since its last start (the game file is older than the version the game wrote down)'
        Check (Find-Row $rows '`[warn`] Steam still has 1 mod on your list to download | *') 'a Workshop item whose newer version Steam has not downloaded yet'
        Check (Find-Row $rows '`[warn`] 1 Workshop item on your list is not on disk | Item 107. *') 'a Workshop item on the list that is not on disk'
        Check (Find-Row $rows '`[warn`] 1 mod on your list can''t be found | Ghost: *') 'a mod id on the list that no mod on disk has'
        Check (Find-Row $rows ('`[warn`] The game skips 4 mods on your list | Capped: it says it stops at 42.22; NeedsCapped: it needs Capped, which the game skips or doesn''t have; ' +
            'BadVer: its versionMin "42.16.+" is not a version the game can read; Future: it needs game 42.24 or newer.')) 'the four mods the game skips, each with its reason, by the game''s own rules: versionMax 42.22 stops before 42.23, a mod is skipped with one it needs, "42.16.+" is no version, and versionMin above the game'
        Check (Find-Row $rows '`[warn`] Two copies of 1 mod are on disk, and one of them doesn''t fit | Dup (the copy in item 106: it says it stops at 42.22.0). *') 'two Workshop items with the same mod id, one of them stopped at 42.22.0 (the case of 12-15)'
        Check (Find-Row $rows '`[info`] RVFCompat loads 1 mod all the same | ViewpointVisualFixes (it says it stops at 42.22). *') 'a mod stopped at 42.22 that RVFCompat lets load, as it is on the list'
        Check (Find-Row $rows '`[info`] 1 mod on your list was renamed, and the game follows | OldName (now NewName)') 'a mod whose author renamed it, and that names its old id (renamedFromId)'
        Check (@($rows | Where-Object { $_ -clike '*Layers*' -or $_ -clike '*Good*:*' }).Count -eq 0) 'nothing about the mods that fit: one with version folders (42.23 is read, not 42, 42.13 or 42.30) and one with a versionMin below the game'
        Check (Find-Row $rows '`[warn`] The mod review is due | Last run *. 2 mods on your list changed since then (1 with Java files). It judged game 42.22.2; the game is 42.23.0 now.') 'the mod review is due: two items changed since it ran (one with a jar), and it judged another version of the game'
        Check (Find-Row $rows '`[warn`] 2 hooks of our fixes no longer fit | Capped (for RVFFixes_Capped.lua), Good (for RVFFixes_Good.txt). A mod they lean on changed.') 'our fixes'' hooks were checked again because the game changed, in Lua and in scripts, and only for our mods on the list: two are gone'
        Check ((@($checks.Skipped) -join ', ') -ceq 'BadVer, Capped, Future, Ghost, NeedsCapped' -and @($checks.Asks).Count -eq 6) "what the game skips is noted for the next start, and Copy this for Claude has an ask for each kind of trouble (skipped: $(@($checks.Skipped) -join ', '); asks: $(@($checks.Asks).Count))"
        $copyText = Get-DeskChecksText $checks
        Check ($copyText -clike 'RV Friends host desk, before hosting (*):*- (needs a look) The game skips 4 mods on your list.*Ask: On game 42.23.0 the game skips these mods of RVFriendsSPMP: Capped (it says it stops at 42.22);*') 'Copy this for Claude gives every row and every ask as text'

        $job = Start-DeskCheck ([IO.Path]::Combine($root, 'gui', 'RVFriendsHost.ps1')) (Get-DeskRequest 'RVFriendsSPMP')
        $jobClock = [Diagnostics.Stopwatch]::StartNew()
        while (-not $job.Handle.IsCompleted -and $jobClock.Elapsed.TotalSeconds -lt 60) { Start-Sleep -Milliseconds 100 }
        $inBackground = Receive-DeskCheck $job
        Check (((Get-Rows $inBackground) -join "`n") -ceq ($rows -join "`n")) "the same checks, run beside the window as the app runs them, give the same rows ($([int]$jobClock.Elapsed.TotalMilliseconds) ms)"

        Save-DeskSkipped $hdDesk $checks.Skipped
        $again = Get-DeskChecks (Get-DeskRequest 'RVFriendsSPMP')
        Check ((Find-Row (Get-Rows $again) '`[info`] The game skips 4 mods on your list | * The same as at your last game.') -and @($again.Asks | Where-Object { $_ -clike '*skips these mods*' }).Count -eq 0) 'the next time, the same skipped mods are a note, not a warning, and are not asked about again'
        Save-DeskSkipped $hdDesk @('BadVer', 'Capped', 'Ghost', 'NeedsCapped')
        $newOne = Get-DeskChecks (Get-DeskRequest 'RVFriendsSPMP')
        Check ((Find-Row (Get-Rows $newOne) '`[warn`] The game skips 4 mods on your list | *Future: it needs game 42.24 or newer (new).') -and @($newOne.Asks | Where-Object { $_ -clike '*skips these mods*' }).Count -eq 1) 'a mod skipped since the last game is marked new, and asked about'

        # ---- a list where all is well
        $fine = Get-DeskChecks (Get-DeskRequest 'RVFriendsFine')
        $fineRows = Get-Rows $fine
        $fineWant = '[ok] Game 42.23.0 | Unchanged since your last start (*).', '[ok] Steam has nothing waiting to download | For the mods on your server list.', '[ok] All 2 Workshop items on your list are on disk | ',
            '[ok] No mod on your list is skipped by the game | All 3 read the way 42.23.0 reads them.', '[ok] The mod review is up to date | Last run *; nothing on your list changed since.',
            '[ok] Our fixes'' hooks still fit | None of the mods they lean on changed since the review.'
        $fineSame = ($fineRows.Count -eq $fineWant.Count)
        for ($at = 0; $fineSame -and $at -lt $fineWant.Count; $at++) { $fineSame = ($fineRows[$at] -clike $fineWant[$at].Replace('[', '`[').Replace(']', '`]')) }
        Check ($fineSame -and @($fine.Asks).Count -eq 0) ('a list where all is well gets six good rows and nothing to ask: ' + ($fineRows -join ' // '))

        $rulesFile = [IO.Path]::Combine($hdReview, 'rules', 'known-problems.json')
        $rulesKept = [IO.File]::ReadAllText($rulesFile)
        Put-DeskFile @('pz-review', 'rules', 'known-problems.json') (@{ anchors = @(@{ fix = 'RVFriendsFixes'; file = 'media/lua/shared/x.lua'; target = 'LetMeDrive'; needs = @('arrivalGate'); why = 'stand-in' }) } | ConvertTo-Json -Depth 5)
        $oldNames = Get-DeskChecks (Get-DeskRequest 'RVFriendsFine')
        Check ((Find-Row (Get-Rows $oldNames) '`[warn`] No hook of our fixes could be checked | The one rule names RVFriendsFixes, which is not on your list.') -and @($oldNames.Asks | Where-Object { $_ -clike '*Rename them in the rules.' }).Count -eq 1) 'rules that name none of our mods on the list (the old names of 12-20): a warning and an ask, not a quiet good row'
        Put-DeskFile @('app', 'tools', 'hook-rules.json') (@{ anchors = @(@{ fix = 'RVFFixes'; file = 'media/lua/shared/RVFFixes_LetMeDriveServer.lua'; target = 'LetMeDrive'; needs = @('no such hook'); why = 'stand-in' }) } | ConvertTo-Json -Depth 5)
        $fromApp = Get-DeskRequest 'RVFriendsFine'
        $fromApp.HookRules = [IO.Path]::Combine($hdDir, 'app', 'tools', 'hook-rules.json')
        (Get-Item -LiteralPath $hdJar).LastWriteTime = (Get-Date).AddMinutes(-5)
        $appRows = Get-Rows (Get-DeskChecks $fromApp)
        (Get-Item -LiteralPath $hdJar).LastWriteTime = (Get-Date).AddDays(-3)
        Check (Find-Row $appRows '`[warn`] 1 hook of our fixes no longer fits | LetMeDrive (for RVFFixes_LetMeDriveServer.lua). *') ('the rules kept in the app (tools\hook-rules.json) are checked beside the review''s own: ' + ($appRows -join ' // '))
        Put-File $rulesFile $rulesKept

        $ownMod = [IO.Path]::Combine($hdHome, 'mods', 'RVFFixes', '42', 'mod.info')
        $ownKept = [IO.File]::ReadAllText($ownMod)
        Put-DeskFile @('app', 'mods', 'Fixes', 'RVFFixes', '42', 'mod.info') 'name=RV Friends Fixes', 'id=RVFFixes', 'modversion=1.10.0'
        Put-DeskFile @('home', 'Zomboid', 'mods', 'RVFFixes', '42', 'mod.info') 'name=RV Friends Fixes', 'id=RVFFixes', 'modversion=1.9.1'
        Put-DeskFile @('home', 'Zomboid', 'mods', 'RVFFixes', '42', 'mod.info.pre-rvf-backup') 'kept'
        $withDownload = Get-DeskRequest 'RVFriendsFine'
        $withDownload.ModsDir = [IO.Path]::Combine($hdDir, 'app', 'mods')
        $olderCopy = Get-DeskChecks $withDownload
        Check ((Find-Row (Get-Rows $olderCopy) '`[warn`] 1 mod of ours on this PC differs from the download | RVFFixes (1.9.1 here, 1.10.0 in the download, 1 file differs). The setup leaves the host''s own copies as they are.') -and @($olderCopy.Asks | Where-Object { $_ -clike '*RVFFixes (1.9.1 here, 1.10.0 in the download, 1 file differs): 42/mod.info. Install the download''s copies*' }).Count -eq 1) ('the host''s own copy of a mod of ours that is older than the download: a warning naming both versions and the file, and an ask (' + ((Get-Rows $olderCopy) -join ' // ') + ')')
        Put-DeskFile @('home', 'Zomboid', 'mods', 'RVFFixes', '42', 'mod.info') 'name=RV Friends Fixes', 'id=RVFFixes', 'modversion=1.10.0'
        Check (Find-Row (Get-Rows (Get-DeskChecks $withDownload)) '`[ok`] Our mods match the download | All 1 of ours on your list are the same as in the app''s copy.') 'the same copy as the download, a backup beside it left out: a good row'
        Put-DeskFile @('app', 'installer', 'playset-mods.txt') 'Layers;RVFFixes'
        Put-DeskFile @('app', 'installer', 'playset-items.txt') '110'
        $forgotten = Get-DeskChecks $withDownload
        Check ((Find-Row (Get-Rows $forgotten) '`[warn`] Your server has 1 mod your friends don''t get | LetMeDrive. They are turned away until the friends'' list has it too.') -and @($forgotten.Asks | Where-Object { $_ -clike '*mods LetMeDrive; Workshop items 111. *' }).Count -eq 1) ('a mod on the server''s list that is not on the list friends download is named before hosting: ' + ((Get-Rows $forgotten) -join ' // '))
        Put-DeskFile @('app', 'installer', 'playset-mods.txt') 'Layers;LetMeDrive;RVFFixes;OnlyFriends'
        Put-DeskFile @('app', 'installer', 'playset-items.txt') '111', '110'
        Check (Find-Row (Get-Rows (Get-DeskChecks $withDownload)) '`[ok`] Your friends get every mod on your list | ') 'with both lists in step (in any order, and with one more on the friends'' side): a good row'
        Put-File $ownMod $ownKept
        Remove-Item -LiteralPath ($ownMod + '.pre-rvf-backup') -Force

        # ---- Steam updated the game after its last start; then a game that has never written its version
        (Get-Item -LiteralPath $hdJar).LastWriteTime = (Get-Date).AddMinutes(-5)
        $updatedRows = Get-Rows (Get-DeskChecks (Get-DeskRequest 'RVFriendsFine'))
        Check ((Find-Row $updatedRows '`[warn`] Steam updated the game after your last start | Updated *. Your last start (*) had 42.23.0, and the checks below still go by it.') -and (Find-Row $updatedRows '`[warn`] The mod review is due | Last run *. Steam updated the game since then.') -and
            (Find-Row $updatedRows '`[ok`] Our fixes'' hooks still fit | The game changed since the review, so all 4 hooks, in 1 mod, were checked again.')) ('a game file newer than the last start means Steam updated the game: the review is due, and every hook into a mod on the list is checked again (' + ($updatedRows -join ' // ') + ')')
        Remove-Item -LiteralPath $hdVersion -Force
        $unknownRows = Get-Rows (Get-DeskChecks (Get-DeskRequest 'RVFriendsFine'))
        Check ($unknownRows.Count -eq 3 -and (Find-Row $unknownRows '`[info`] Game version not known yet | *')) ('without the version the game writes at its start, the mods are not judged (' + ($unknownRows -join ' // ') + ')')

        # ---- where the desk's folder is named (host-desk-folder.txt next to the app)
        $hdApp = Join-Path $hdDir 'app base'
        New-Item -ItemType Directory -Path $hdApp -Force | Out-Null
        $noPointer = Get-DeskDir $hdApp
        Put-File (Join-Path $hdApp 'host-desk-folder.txt') ("`r`n" + $hdDesk + "\`r`n")
        $named = Get-DeskDir $hdApp
        Put-File (Join-Path $hdApp 'host-desk-folder.txt') 'Host Desk'
        $relative = Get-DeskDir $hdApp
        Put-File (Join-Path $hdApp 'host-desk-folder.txt') (Join-Path $hdDir 'not there')
        $missing = Get-DeskDir $hdApp
        Check ($noPointer -eq '' -and $named -ceq $hdDesk -and $relative -eq '' -and $missing -eq '') "the desk is on only when the file next to the app names a folder that is there, by its full path (none: '$noPointer'; named: '$named'; a relative name: '$relative'; a folder that is not there: '$missing')"
        Put-File (Join-Path $hdDesk 'desk.json') (@{ review_folder = $hdReview + '\'; speed_check_file = (Join-Path $hdDir 'Speed-check.txt') } | ConvertTo-Json)
        $settings = Read-DeskSettings $hdDesk
        Check ($settings.ReviewDir -ceq $hdReview -and $settings.SpeedCheckFile -ceq (Join-Path $hdDir 'Speed-check.txt')) 'desk.json names the mod review''s folder and the speed check''s file'

        # ---- the game's logs, kept while the game runs: the game empties a log past 10,000 KB and writes it again
        $hdLogs = Join-Path $hdHome 'Logs'
        New-Item -ItemType Directory -Path $hdLogs -Force | Out-Null
        $before = Join-Path $hdLogs '2026-12-01_20-00_DebugLog.txt'
        Put-File $before '[01-12-26 20:00:00.000] LOG  : General      f:0> a game of before'
        (Get-Item -LiteralPath $before).LastWriteTimeUtc = [DateTime]::UtcNow.AddHours(-3)
        $oldGame = [IO.Path]::Combine($hdDesk, 'games', '20200101-000000')
        Put-File (Join-Path $oldGame 'report.json') '{ "format": 1 }'
        Put-File ([IO.Path]::Combine($oldGame, 'logs', 'old_DebugLog.txt')) 'old'
        $startedAt = (Get-Date).AddSeconds(-2)
        $session = $startedAt.ToString('yyyyMMdd-HHmmss')
        $keeper = New-DeskKeeper $hdDesk $session $hdHome $startedAt.ToUniversalTime()
        $utf8 = New-Object Text.UTF8Encoding $false
        $partOne = $utf8.GetBytes((@(
            '[17-12-26 21:10:00.000] LOG  : General      f:0> version=42.23.0',
            '[17-12-26 21:10:01.000] LOG  : Mod          f:0> loading RVFFixes.',
            '[17-12-26 21:10:01.100] LOG  : Mod          f:0> loading RVFCompat.',
            '[17-12-26 21:10:01.200] LOG  : Mod          f:0> loading RVFriendsSilent.',
            '[17-12-26 21:10:01.300] WARN : Mod          f:0> Mod at ZomboidFileSystem.loadModAndRequired> required mod "PZVoxelStudioViewpoint" not found.',
            '[17-12-26 21:10:02.000] LOG  : General      f:0> [RVFFixes] 1.5.0 loaded: player 76561198000000001 at 203.0.113.7:16261.',
            '[17-12-26 21:10:02.500] LOG  : General      f:0> [RVFriends] Host agent 1.0.0: reading the hosted server''s error output (process 4242)',
            '[17-12-26 21:10:03.000] ERROR: General      f:12> ImportedSkeleton.collectBoneFrames> bone not found') -join "`r`n") + "`r`n")
        $partTwo = $utf8.GetBytes((@(
            '[17-12-26 21:20:00.000] ERROR: General      f:900> ImportedSkeleton.collectBoneFrames> bone not found',
            '[17-12-26 21:20:01.000] ERROR: Lua          f:901> LuaManager.getFunctionObject> no such function',
            '[17-12-26 21:31:00.000] LOG  : General      f:1500> GameThread exited.') -join "`r`n") + "`r`n")
        $clientLog = Join-Path $hdLogs ($startedAt.ToString('yyyy-MM-dd_HH-mm') + '_DebugLog.txt')
        $serverLog = Join-Path $hdLogs ($startedAt.ToString('yyyy-MM-dd_HH-mm') + '_DebugLog-server.txt')
        $writing = [IO.File]::Open($clientLog, 'Create', 'Write', 'ReadWrite')
        try {
            $writing.Write($partOne, 0, 300); $writing.Flush()
            Step-DeskKeeper $keeper -Now
            $writing.Write($partOne, 300, $partOne.Length - 300); $writing.Flush()
            Step-DeskKeeper $keeper -Now
            $writing.SetLength(0); $writing.Write($partTwo, 0, $partTwo.Length); $writing.Flush()
            Step-DeskKeeper $keeper -Now
        } finally { $writing.Dispose() }
        Put-File $serverLog ((@(
            '[17-12-26 21:10:30.000] LOG  : Mod          f:0 st:1,000> loading PZVoxelStudioViewpoint.',
            '[17-12-26 21:10:30.100] LOG  : Mod          f:0 st:1,000> loading RVFFixes.',
            '[17-12-26 21:10:30.200] LOG  : Mod          f:0 st:1,000> loading RVFCompat.',
            '[17-12-26 21:10:30.300] WARN : Mod          f:0 st:1,000> Mod at ZomboidFileSystem.loadModAndRequired> required mod "BadOld" not found.',
            '[17-12-26 21:10:31.000] LOG  : General      f:0 st:1,001> [RVFCompat] loading ViewpointVisualFixes on 42.23.0 although it says it stops at 42.22',
            '[17-12-26 21:15:00.000] ERROR: Network      f:0 st:5,000> GameServer.receivePacket> a stand-in error',
            '[17-12-26 21:31:01.000] LOG  : General      f:0 st:9,000> Host user disconnected, stopping the server',
            '[17-12-26 21:31:02.000] LOG  : General      f:0 st:9,001> Saving finish') -join "`r`n") + "`r`n")
        Put-File (Join-Path $hdHome 'console.txt') 'LOG  : General      f:1> the world runs'
        Close-DeskKeeper $keeper $hdGame $false
        $mark = $utf8.GetBytes("`r`n$DESK_EMPTIED_MARK`r`n")
        $wantKept = New-Object byte[] ($partOne.Length + $mark.Length + $partTwo.Length)
        [Array]::Copy($partOne, 0, $wantKept, 0, $partOne.Length); [Array]::Copy($mark, 0, $wantKept, $partOne.Length, $mark.Length); [Array]::Copy($partTwo, 0, $wantKept, $partOne.Length + $mark.Length, $partTwo.Length)
        $keptClient = [IO.File]::ReadAllBytes((Join-Path $keeper.KeptDir ([IO.Path]::GetFileName($clientLog))))
        Check ([Convert]::ToBase64String($keptClient) -ceq [Convert]::ToBase64String($wantKept)) 'the kept copy of the game''s log has all of it: what the game wrote before it emptied the log, a line that says so, and what it wrote after'
        Check ((Hash256 (Join-Path $keeper.KeptDir ([IO.Path]::GetFileName($serverLog)))) -ceq (Hash256 $serverLog) -and (Test-Path -LiteralPath (Join-Path $keeper.KeptDir 'console.txt')) -and -not (Test-Path -LiteralPath (Join-Path $keeper.KeptDir ([IO.Path]::GetFileName($before))))) 'the server''s log and console.txt are kept too, and the log of a game before this one is not'
        Check ($keeper.ServerWaited -eq 0) 'with no server of this game left running, nothing is waited for'

        # ---- the report, once the game has ended
        $endedAt = Get-Date
        $speedStart = (Get-Date).AddMinutes(-1)
        Put-File (Join-Path $hdDir 'Speed-check.txt') ((@(
            'LATEST SESSION, SINGLE PLAYER', '  Mon 7 Dec 2026, 8:00 PM to 9:00 PM (60 min)', '  RESULT: AS USUAL', '',
            'LATEST SESSION, HOSTED, YOUR GAME', ('  ' + $speedStart.ToString('ddd d MMM yyyy, h:mm tt', [Globalization.CultureInfo]::InvariantCulture) + ' to ' + $endedAt.ToString('h:mm tt', [Globalization.CultureInfo]::InvariantCulture)),
            '  RESULT: SLOWER THAN USUAL (mod scripts per update (ms) 23% worse)') -join "`r`n") + "`r`n")
        $game = @{ Session = $session; Button = 'Host a game'; Started = $startedAt; Ended = $endedAt; GameSeconds = 1301; ReachedWorld = $true; WorldAfterSeconds = 142; WorldSeconds = 1159
                   StillOpen = $false; GameDir = $hdGame; CountedFor = @('speed-check'); NotCountedFor = @() }
        [void](Save-DeskReport $keeper $game)
        $last = Get-DeskLastReport $hdDesk
        $report = $last.Report
        Check ((Split-Path (Split-Path $last.File -Parent) -Leaf) -ceq $session -and (Split-Path $last.File -Leaf) -ceq 'report.json' -and (Get-DeskLastReportFile $hdDesk) -ceq $last.File) 'the start screen finds this game''s report as the last one'
        Check ($report.ending -ceq 'clean' -and $report.hosted -eq $true -and $report.server_saved -eq $true -and $report.server_stopped_as_host_left -eq $true -and $report.button -ceq 'Host a game') "the report: the game ended cleanly (its log has the game's goodbye line), it hosted, and its server saved and stopped as the host left (ending: $($report.ending))"
        Check ($report.mods_loaded.game -eq 3 -and $report.mods_loaded.server -eq 3 -and (@($report.game_lacks_server_mods) -join ', ') -ceq 'PZVoxelStudioViewpoint' -and (@($report.skipped_by_game) -join ', ') -ceq 'BadOld, PZVoxelStudioViewpoint') "the mods: 3 loaded by each, the one the game could not use but its server loads (the 12-15 case), and every skipped one (lacking: $(@($report.game_lacks_server_mods) -join ', '); skipped: $(@($report.skipped_by_game) -join ', '))"
        $fixesSaid = "$(@($report.add_ons_that_said_so | Where-Object { $_.name -ceq 'RVFFixes' })[0].said)"
        Check ((@($report.add_ons_loaded) -join ', ') -ceq 'RVFCompat, RVFFixes, RVFriendsSilent' -and (@($report.add_ons_silent) -join ', ') -ceq 'RVFriendsSilent' -and $fixesSaid -ceq '1.5.0 loaded: player <steam id> at <address>' -and $report.host_agent_said -clike 'Host agent 1.0.0: *') "our add-ons: which loaded, what each said first, with a Steam id and an address taken out, and the one that said nothing (RVFFixes said: $fixesSaid)"
        Check ($report.game_log.error_lines -eq 3 -and "$(@($report.game_log.most_errors)[0].source)" -ceq 'ImportedSkeleton.collectBoneFrames' -and @($report.game_log.most_errors)[0].lines -eq 2 -and $report.server_log.error_lines -eq 1 -and (Get-DeskTimeText $report.game_log.last_line_at) -ceq '2026-12-17T21:31:00') "the errors in both logs, counted over every part of a log, by where they came from (game: $($report.game_log.error_lines), server: $($report.server_log.error_lines))"
        $partsOf = @{}; foreach ($part in @($report.log_parts)) { $partsOf["$($part.file)"] = [int]$part.parts }
        Check ($partsOf.Count -eq 2 -and $partsOf[[IO.Path]::GetFileName($clientLog)] -eq 2 -and $partsOf[[IO.Path]::GetFileName($serverLog)] -eq 1) 'and how many parts each log had: two for the game''s, which the game emptied once'
        Check (@($report.speed_check).Count -eq 1 -and "$(@($report.speed_check)[0].session)" -ceq 'HOSTED, YOUR GAME' -and (@($report.tests_counted) -join ', ') -ceq 'speed-check') 'the speed check''s verdict on this game (and not on an older one), and the tests this game counted for'
        Check (-not (Test-Path -LiteralPath (Join-Path $oldGame 'logs')) -and (Test-Path -LiteralPath (Join-Path $oldGame 'report.json'))) 'the kept logs of a game more than 30 days ago are let go; its report stays'
        $gameRows = @(Get-DeskGameRows $report | ForEach-Object { "[$($_.Glyph)] $($_.Text) | $($_.Sub)" })
        Note ('the card "Your last game" said: ' + ($gameRows -join ' // '))
        $gameWant = '[info] *, with Host a game: 21 min | In the world after 2 min, for 19 min.', '[ok] It ended cleanly | *', '[warn] Your game could not use 1 mod that your server loads | PZVoxelStudioViewpoint. *',
            '[ok] Your server saved before it stopped | It stopped when your game left it, as a hosted server does.', '[info] Errors logged: 3 by your game, 1 by your server | Most in your game: ImportedSkeleton.collectBoneFrames (2), LuaManager.getFunctionObject (1).',
            '[info] The game skipped 2 mods it could not use | BadOld, PZVoxelStudioViewpoint.', '[warn] 1 add-on of ours loaded but said nothing | Silent: RVFriendsSilent. 2 others said they were working.', '[warn] Speed check | hosted, your game: slower than usual'
        $gameSame = ($gameRows.Count -eq $gameWant.Count)
        for ($at = 0; $gameSame -and $at -lt $gameWant.Count; $at++) { $gameSame = ($gameRows[$at] -clike $gameWant[$at].Replace('[', '`[').Replace(']', '`]')) }
        Check $gameSame 'the card "Your last game" says all of that in eight rows, read back from the report file'
        $reportText = "" + (Read-All (Join-Path $keeper.GameFolder 'report.txt'))
        Check ($reportText -clike 'RV Friends host desk: the game started * with Host a game (session *)*- Mods loaded: 3 by your game, 3 by your server.*- The game emptied * 1 time; the kept copy has every part.*Full report: *report.json*' -and $reportText -cnotlike '*Please find out why*' -and $reportText -cnotlike '*76561198000000001*') 'report.txt, the text Copy the report for Claude gives, has it all, without the Steam id, and asks nothing about a clean ending'

        # ---- a game that ends without its goodbye line
        $suddenAt = (Get-Date).AddMinutes(1)
        $suddenKeeper = New-DeskKeeper $hdDesk $suddenAt.ToString('yyyyMMdd-HHmmss') $hdHome ([DateTime]::UtcNow)
        Start-Sleep -Milliseconds 50
        Put-File (Join-Path $hdLogs ($suddenAt.ToString('yyyy-MM-dd_HH-mm') + '_DebugLog.txt')) '[17-12-26 22:31:12.811] LOG  : General      f:417> the last line'
        Close-DeskKeeper $suddenKeeper $hdGame $false
        [void](Save-DeskReport $suddenKeeper @{ Session = $suddenAt.ToString('yyyyMMdd-HHmmss'); Button = 'Play'; Started = $suddenAt; Ended = $suddenAt.AddSeconds(90); GameSeconds = 90; ReachedWorld = $false; WorldAfterSeconds = 0; WorldSeconds = 0
                                                StillOpen = $false; GameDir = $hdGame; CountedFor = @(); NotCountedFor = @() })
        $suddenReport = (Get-DeskLastReport $hdDesk).Report
        $suddenRows = @(Get-DeskGameRows $suddenReport | ForEach-Object { "[$($_.Glyph)] $($_.Text) | $($_.Sub)" })
        $suddenText = "" + (Read-All (Join-Path $suddenKeeper.GameFolder 'report.txt'))
        Check ($suddenReport.ending -ceq 'sudden' -and (Find-Row $suddenRows '`[warn`] It ended suddenly | The game''s log stops at 10:31:12 PM without its goodbye line, and Windows recorded no crash. Java left no crash file.') -and $suddenText -clike '*Please find out why this game ended the way it did.*') ('a game whose log stops without the goodbye line ended suddenly, and Copy the report for Claude asks why (' + ($suddenRows -join ' // ') + ')')

        $demo = Get-DeskDemo
        $demoText = (Get-DeskReportText $demo.Report '') -join "`n"
        Check (@($demo.Checks.Rows).Count -eq 7 -and @(Get-DeskGameRows $demo.Report).Count -ge 6 -and $demoText -clike '*- Mods loaded: 537 by your game, 538 by your server.*') 'the preview screen''s made-up desk has every field the cards and the copied text read'
    } catch {
        Bad "the host desk test stopped: $($_.Exception.Message) (line $($_.InvocationInfo.ScriptLineNumber))"
    } finally {
        Remove-Item -LiteralPath $hdDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}

if ($ExeParts -or $ExeStart) { . (Join-Path $PSScriptRoot 'check-exe.ps1') }

if ($fail) { Write-Host "$fail check(s) failed." -ForegroundColor Red; exit 1 }
Write-Host 'All checks passed.' -ForegroundColor Green
exit 0
