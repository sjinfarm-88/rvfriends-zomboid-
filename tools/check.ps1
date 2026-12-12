# Checks run before a change goes out to players. GitHub runs this on a Windows test PC for every push
# (.github\workflows\check.yml); it also runs on your own PC:  powershell -File tools\check.ps1
#   1. every script parses in this PowerShell, and is plain ASCII (Windows PowerShell 5.1 misreads
#      other characters in files without a BOM),
#   2. version.txt and the top entry of CHANGES.txt agree,
#   3. the download zip holds the current RVFriends.bat,
#   4. -Screens <folder>: the app draws every screen in light, dark and contrast colours (pictures saved),
#   5. -Helper: the setup helper reports to the app properly on a PC without Steam or the game:
#      first run must end on "couldn't find Project Zomboid", second (with a pretend game folder) on a
#      clear problem screen. Uses a temporary folder; touches nothing of a real setup, but it does write
#      the RVFriendsFixes mod into Zomboid\mods, so only use -Helper on a test PC.
#   -EchoScreens also prints small copies of the pictures into the output as text (for reading a test
#   run's pictures from its log when the picture download isn't reachable).
param([string]$Screens = '', [switch]$Helper, [switch]$EchoScreens)

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$fail = 0
function Good($m) { Write-Host "  ok    $m" -ForegroundColor Green }
function Bad($m)  { Write-Host "  FAIL  $m" -ForegroundColor Red; $script:fail++ }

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

$ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$appFile = Join-Path $root 'gui\RVFriendsApp.ps1'
if ($Screens) {
    foreach ($t in 'light', 'dark', 'contrast') {
        & $ps -NoProfile -ExecutionPolicy Bypass -File $appFile -Shot $Screens -Theme $t
        if ($LASTEXITCODE -eq 0) { Good "every screen draws ($t)" } else { Bad "drawing the screens failed ($t)" }
    }
}
if ($Screens -and $EchoScreens) {
    Add-Type -AssemblyName System.Drawing
    $jpg = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' }
    $q = New-Object System.Drawing.Imaging.EncoderParameters(1)
    $q.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter([System.Drawing.Imaging.Encoder]::Quality, [long]82)
    foreach ($png in (Get-ChildItem -LiteralPath $Screens -Filter *.png)) {
        $src = [System.Drawing.Image]::FromFile($png.FullName)
        $bmp = New-Object System.Drawing.Bitmap([int]($src.Width / 2), [int]($src.Height / 2))
        $g = [System.Drawing.Graphics]::FromImage($bmp); $g.InterpolationMode = 'HighQualityBicubic'
        $g.DrawImage($src, 0, 0, $bmp.Width, $bmp.Height); $g.Dispose(); $src.Dispose()
        $ms = New-Object IO.MemoryStream; $bmp.Save($ms, $jpg, $q); $bmp.Dispose()
        $b64 = [Convert]::ToBase64String($ms.ToArray())
        for ($i = 0; $i -lt $b64.Length; $i += 3000) { Write-Host ("@@IMG|{0}|{1}" -f $png.BaseName, $b64.Substring($i, [math]::Min(3000, $b64.Length - $i))) }
    }
}
if ($Helper) {
    $tmp = Join-Path ([IO.Path]::GetTempPath()) ('rvf-test-' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
    New-Item -ItemType Directory -Path $tmp, (Join-Path $tmp 'game') -Force | Out-Null
    # On GitHub's test PC the app first downloads this branch the way a player's app would; elsewhere it
    # uses a copy of this folder.
    $branch = $(if ($env:GITHUB_HEAD_REF) { $env:GITHUB_HEAD_REF } elseif ($env:GITHUB_REF_NAME) { $env:GITHUB_REF_NAME } else { '' })
    if ($branch) { $env:RVF_BRANCH = $branch; $env:RVF_TEST_DOWNLOAD = '1'; Write-Host "        downloading branch $branch like a player would" }
    else { Copy-Item -LiteralPath $root -Destination (Join-Path $tmp 'app') -Recurse }
    [IO.File]::WriteAllText((Join-Path $tmp 'game\ProjectZomboid64.exe'), 'not a real game')
    $env:RVF_BASE = $tmp; $env:RVF_TEST_GAME = (Join-Path $tmp 'game')
    $out = Join-Path $tmp 'result.txt'
    $a = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $appFile, '-AutoTest', $out)
    if ($Screens) { $a += @('-Shot', $Screens) }
    $p = Start-Process -FilePath $ps -ArgumentList $a -PassThru -WindowStyle Hidden
    if (-not $p.WaitForExit(240000)) { try { $p.Kill() } catch {}; Bad 'the app did not finish its test run in 4 minutes' }
    $env:RVF_BASE = $null; $env:RVF_TEST_GAME = $null; $env:RVF_BRANCH = $null; $env:RVF_TEST_DOWNLOAD = $null
    if ($branch) {
        $got = ''; $vf = Join-Path $tmp 'app\version.txt'
        if (Test-Path -LiteralPath $vf) { $got = ([IO.File]::ReadAllText($vf)).Trim() }
        if ($got -eq $ver) { Good "the app downloaded and unpacked version $got from GitHub" } else { Bad "download test: expected version $ver in the app folder, found '$got'" }
    }
    $lines = @(); if (Test-Path -LiteralPath $out) { $lines = @(Get-Content -LiteralPath $out) }
    $lines | ForEach-Object { Write-Host "        $_" }
    if (Test-Path -LiteralPath ($out + '.details.txt')) { Get-Content -LiteralPath ($out + '.details.txt') | ForEach-Object { Write-Host "        | $_" } }
    if ($lines.Count -ge 1 -and $lines[0] -like "run1|We couldn't find Project Zomboid|game-folder|*") { Good 'no game: the app asks for the game folder' } else { Bad 'no game: expected the "couldn''t find Project Zomboid" screen' }
    if ($lines.Count -ge 2 -and $lines[1] -like 'run2|Something went wrong||?*') { Good 'pretend game: the app shows the problem and its reason' } else { Bad 'pretend game: expected the problem screen with a reason' }
}
if ($fail) { Write-Host "$fail check(s) failed." -ForegroundColor Red; exit 1 }
Write-Host 'All checks passed.' -ForegroundColor Green
exit 0
