$enLogs = Join-Path $partsHome 'Zomboid\Logs'; $enGame = Join-Path $partsDir 'EndLibrary\steamapps\common\ProjectZomboid'
$enConsole = Join-Path $partsHome 'Zomboid\console.txt'; $enNet = Join-Path $enLogs '2026-12-28_20-00_connections.txt'; $enJava = Join-Path $enGame 'hs_err_pid42.log'
$enCrash = "#`n# A fatal error has been detected by the Java Runtime Environment:`n#`n# Problematic frame:`n# {0}`n#`n"
$enWorld = "[28-12-26 21:42:00.000] ERROR: General f:9> IngameState.updateInternal> Exception thrown`r`n`tjava.lang.NullPointerException at Lua((MOD:BBB (Better Backpack Bottoms))).onClothing(X.lua:55).`r`n[28-12-26 21:42:00.001] LOG  : General f:9> next`r`n"
$enBye = "[28-12-26 21:43:00.000] LOG  : General f:9> GameThread exited..`r`n"
function Get-NetLines($events) { return (@($events | ForEach-Object { $what, $message = $_ -split '=', 2; "[28-12-26 20:01:00.000] event=`"$what`" message=`"$message`" guid=1`r`n" }) -join '') }
function Test-Ending($name, $isOver, $console, $net, $java, $wants) {
    Remove-Item -LiteralPath $enConsole, $enNet, $enJava -Force -ErrorAction SilentlyContinue
    Put-File $enConsole "[28-12-26 20:00:00.000] LOG  : General f:0> start`r`n$console"
    if ($net) { Put-File $enNet (Get-NetLines $net) }
    if ($java) { Put-File $enJava $java }
    $ending = Invoke-Inner 'Ending' 'Of' (Invoke-Inner 'Traces' 'Collect' @([DateTime]::UtcNow.AddMinutes(-1), $enGame, $isOver))
    Check ($ending.ToString() -eq $wants) "  $name`: $ending"
}
New-Item -ItemType Directory -Path $enGame, $enLogs -Force | Out-Null
$enJar = Join-Path $partsDir 'EndLibrary\steamapps\workshop\content\108600\77\mods\Aim\42\media\java\Aim.jar'
New-Item -ItemType Directory -Path (Split-Path $enJar) -Force | Out-Null
$enZip = [IO.Compression.ZipFile]::Open($enJar, 'Create'); [void]$enZip.CreateEntry('some/aim/Ray.class'); $enZip.Dispose()
Put-File (Join-Path $partsDir 'EndLibrary\steamapps\workshop\content\108600\77\mods\Aim\42\mod.info') "name=Better Aim`r`nid=Aim`r`n"

Check $true 'why a game ended:'
Test-Ending 'quit the usual way' $true $enBye $null $null 'Fine'
Test-Ending 'gone without a word' $true '' $null $null 'Unknown'
Test-Ending 'the PC ran out of memory' $true '' $null "#`n# There is insufficient memory for the Java Runtime Environment to continue.`n" 'PcMemoryFull'
Test-Ending 'the game ran out of its own' $true "java.lang.OutOfMemoryError: Java heap space`r`n" $null $null 'GameMemoryFull'
Test-Ending 'the graphics driver' $true '' $null ($enCrash -f 'C  [nvoglv64.dll+0xb3f1a2]') 'GraphicsDriver, file nvoglv64.dll'
Test-Ending 'a crash in a mod''s Java code' $true '' $null ($enCrash -f 'J 12 c2 some.aim.Ray$1.shoot()V (22 bytes) @ 0x1') 'Crashed, mod Better Aim'
Test-Ending 'the world stopped in a mod''s Lua code' $true "$enWorld$enBye" $null $null 'WorldStopped, mod BBB (Better Backpack Bottoms)'
Test-Ending 'the same, but the next world ran fine' $true "$enWorld[28-12-26 21:42:30.000] LOG  : General f:0> STATE: exit zombie.gameStates.GameLoadingState.`r`n$enBye" $null $null 'Fine'
$enDied = "ERROR: General      f:9> Unhandled {0} thrown by thread MainThread.`r`nERROR: General      f:9> GameWindow.uncaughtException> Exception thrown`r`n`t{0}: 'void zombie.iso.IsoWorld.x()' at some.aim.Ray.shoot(Ray.java:5). Message: Unhandled {0} thrown by thread MainThread.`r`n`tStack trace:`r`n`t`t{1}`r`n"
Test-Ending 'an error ends the game, which still says goodbye' $true (($enDied -f 'java.lang.NoSuchMethodError', 'some.aim.Ray.shoot(Ray.java:5)') + $enBye) $null $null 'Crashed, mod Better Aim'
Test-Ending 'the same for its memory' $true (($enDied -f 'java.lang.OutOfMemoryError', 'zombie.iso.IsoWorld.update(IsoWorld.java:5)') + $enBye) $null $null 'GameMemoryFull'
Test-Ending 'a full memory long before the end' $true ("java.lang.OutOfMemoryError: Java heap space`r`n" + ("LOG  : General      f:9> on`r`n" * 600)) $null $null 'Unknown'
$enTick = "`tStack trace:`r`n`t`tzombie.{0}`r`n`t`tzombie.gameStates.IngameState.updateInternal(IngameState.java:2041)`r`n"
foreach ($enCaller in 'audio.FMODAmbientWalls.update(FMODAmbientWalls.java:70)', 'GameWindow.save(GameWindow.java:1174)') {
    Test-Ending "an error under $enCaller stops no world" $true ("ERROR: General f:9> IngameState.updateInternal> Exception thrown`r`n`tjava.lang.NullPointerException`r`n" + ($enTick -f $enCaller) + $enBye) $null $null 'Fine'
}
$enSounds = "ERROR: General f:9> IngameState.updateInternal> Exception thrown`r`n`tjava.lang.NullPointerException`r`n" + ($enTick -f 'audio.FMODAmbientWalls.update(FMODAmbientWalls.java:70)')
$enClock = [Diagnostics.Stopwatch]::StartNew()
Test-Ending 'ten thousand of them' $true (($enSounds * 10000) + $enBye) $null $null 'Fine'
Check ($enClock.Elapsed.TotalSeconds -lt 10) "  and that takes $([math]::Round($enClock.Elapsed.TotalSeconds, 1)) seconds"
Test-Ending 'but one after it does' $true ("ERROR: General f:9> IngameState.updateInternal> Exception thrown`r`n`tjava.lang.NullPointerException`r`n" + ($enTick -f 'audio.FMODAmbientWalls.update(FMODAmbientWalls.java:70)') + $enWorld + $enBye) $null $null 'WorldStopped, mod BBB (Better Backpack Bottoms)'
Test-Ending 'a mod named only in the words of the error' $true ("ERROR: General f:9> IngameState.updateInternal> Exception thrown`r`n`tjava.lang.NullPointerException: Cannot invoke `"some.aim.Ray.shoot()`" because it is null`r`n" + ($enTick -f 'iso.IsoWorld.update(IsoWorld.java:5)') + $enBye) $null $null 'WorldStopped'
$enIn = 'RakNet=connection-request-accepted'
Test-Ending 'a mod is missing' $false "[x] required mod `"VP3DBase`" not found.`r`n[x] Disconnecting`r`n" @($enIn, 'force-disconnect=connect-mod-required') $null 'ModMissing, mod VP3DBase'
Test-Ending 'nobody answers' $false '' @('RakNet=connection-attempt-failed') $null 'NoAnswer'
Test-Ending 'the second try got in' $false '' @('RakNet=connection-attempt-failed', $enIn, 'send-packet=player-connect') $null 'Fine'
Test-Ending 'the character' $false '' @($enIn, 'send-packet=player-connect', 'force-disconnect=Error loading player profile.', 'RakNet=disconnection-notification') $null 'Character, said Error loading player profile.'
$enFull = "[x] ReceiveAccessDenied: The server is full`r`n"; $enClosed = 'RakNet=disconnection-notification'; $enBack = 'force-disconnect=going back to single-player'
Test-Ending 'the server is full' $false $enFull @($enIn, $enClosed) $null 'TurnedAway, said The server is full'
Test-Ending 'the same, then Back is pressed on the message' $false $enFull @($enIn, $enClosed, $enBack) $null 'TurnedAway, said The server is full'
Test-Ending 'full, and the next try is running' $false $enFull @($enIn, $enClosed, $enIn) $null 'Fine'
Test-Ending 'full, and the next try lacks a mod' $false "$enFull[x] required mod `"VP3DBase`" not found.`r`n[x] Disconnecting`r`n" @($enIn, $enClosed, $enIn, 'force-disconnect=connect-mod-required') $null 'ModMissing, mod VP3DBase'
Test-Ending 'full, and the next server only closes' $false $enFull @($enIn, $enClosed, $enIn, $enClosed) $null 'ServerClosed'
Test-Ending 'Back is pressed while joining' $true $enBye @($enIn, 'send-packet=login', $enBack, $enClosed) $null 'Fine'
Test-Ending 'a mod is missing, then the server list asks around' $false "[x] required mod `"VP3DBase`" not found.`r`n[x] Disconnecting`r`n" @($enIn, 'force-disconnect=connect-mod-required', $enClosed, $enIn, 'force-disconnect=receive-ping', $enClosed) $null 'ModMissing, mod VP3DBase'
Test-Ending 'banned before anything else' $false '' @('RakNet=connection-banned') $null 'TurnedAway, said You are banned from this server.'
Test-Ending 'the game itself gives up joining' $false '' @($enIn, 'force-disconnect=lua-force-disconnect') $null 'GameGaveUp'
Test-Ending 'the connection broke in the world' $true $enBye @($enIn, 'send-packet=player-connect', 'RakNet=connection-lost') $null 'ConnectionLost'
Test-Ending 'the host PC''s own server log is not taken for it' $true $enBye @('RakNet=new-incoming-connection', 'RakNet=connection-request-accepted', 'RakNet=connection-lost') $null 'Fine'

$enRecords = @(@('Application Error', 1000, @('ProjectZomboid64.exe', '1', '2', 'nvoglv64.dll'), 'crash nvoglv64.dll'), @('Application Error', 1000, @('another.exe', '1', '2', 'x.dll'), ''),
    @('Application Hang', 1002, @('ProjectZomboid64.exe'), 'hang '), @('Windows Error Reporting', 1001, @('1', '5', 'AppHangB1', 'x', '0', 'ProjectZomboid64.exe'), 'hang '), @('Windows Error Reporting', 1001, @('1'), ''))
$enWrong = @(foreach ($r in $enRecords) { $read = (Get-Inner 'Traces').GetMethod('RecordOf').Invoke($null, @([string]$r[0], [long]$r[1], [string[]]$r[2])); $is = $(if ($read) { "$(Read-Field $read 'Kind') $(Read-Field $read 'Module')" } else { '' }); if ($is -ne $r[3]) { "$($r[0]): $is" } })
Check ($enWrong.Count -eq 0) "  Windows' own records of a crash or a hang count for the game only$(if ($enWrong) { ': ' + ($enWrong -join '; ') })"

$enOld = @(Get-ChildItem -LiteralPath $enLogs -Filter '*_DebugLog.txt'); $enOld | Remove-Item -Force
Check ($null -eq (Invoke-Inner 'NewestGame' 'Newest' @())) '  without a log there is no last game'
$enStarted = (Get-Date).AddMinutes(-70); $enDebug = Join-Path $enLogs "$($enStarted.ToString('yyyy-MM-dd_HH-mm'))_DebugLog.txt"; Put-File $enDebug 'x'
$enLast = Invoke-Inner 'NewestGame' 'Newest' @()
Check ($enLast -and [math]::Abs(((Read-Field $enLast 'StartedUtc') - $enStarted.ToUniversalTime()).TotalMinutes) -lt 1.1) '  the last game and its start are read from the name of its log'
[IO.File]::SetLastWriteTime($enDebug, (Get-Date).AddHours(-13))
Check ($null -eq (Invoke-Inner 'NewestGame' 'Newest' @())) '  a game of more than 12 hours ago is old news'
Remove-Item -LiteralPath $enDebug, $enConsole, $enNet, $enJava -Force -ErrorAction SilentlyContinue
