$caLogs = Join-Path $hsHome 'Zomboid\Logs'; $caNet = Join-Path $caLogs '2026-12-28_20-00_connections.txt'; $caJava = Join-Path $hsGame 'hs_err_pid42.log'
$caWorkshopBefore = [Environment]::GetEnvironmentVariable('RVF_WORKSHOP'); $caGameExe = Join-Path $hsGame 'ProjectZomboid64.exe'
$caBye = "[28-12-26 21:43:00.000] LOG  : General      f:9> GameThread exited..`r`n"
function Start-FollowedGame($handle) {
    [void](Take-LinkNote 0)
    if (-not (Press-Soon $handle 'Just open the game') -or (Take-LinkNote 30) -notmatch $WANT_LINK_LIKE) { return $false }
    Remove-Item -LiteralPath $gameNote, $caNet, $caJava -Force -ErrorAction SilentlyContinue
    Start-Process -FilePath $caGameExe -WorkingDirectory $hsGame
    Put-File $hsConsole "[28-12-26 20:00:00.000] LOG  : General      f:0> start`r`n[28-12-26 20:01:00.000] LOG  : General      f:1> the world runs`r`n"
    return (Wait-File $gameNote 30)
}
function Get-ShownWindows($procId) { return @(Get-ScreenWindows | Where-Object { $_.ProcId -eq $procId -and $_.Title -like 'RV Friends*' }) }
try {
    $env:RVF_WORKSHOP = 'http://127.0.0.1:9/'
    Remove-Item -LiteralPath $hsIni -Force -ErrorAction SilentlyContinue
    New-Item -ItemType Directory -Path $caLogs -Force | Out-Null
    $win = Start-HostExe
    Check (Start-FollowedGame $win.Handle) 'why a game ended: a friend starts the game from the app'
    Check (Wait-Said $win.Handle 'You''re in. Have fun!' 30) 'the app follows it into the world'
    [void](Get-Process -Id $win.ProcId).CloseMainWindow(); Start-Sleep -Seconds 2
    Check (@(Get-MarkedApps $hsMark).Count -eq 1 -and (Get-ShownWindows $win.ProcId).Count -eq 0) 'closing its window hides it, and it stays with the game'
    Put-File $caJava "#`r`n# A fatal error has been detected by the Java Runtime Environment:`r`n#`r`n# Problematic frame:`r`n# C  [nvoglv64.dll+0xb3f1a2]`r`n#`r`n"
    Stop-StandIn 'ProjectZomboid64' $hsGame
    $card = Wait-AppWindow $hsMark 'RV Friends - Your graphics driver stopped*' 40
    Check ($card.Seen -and $card.ProcId -eq $win.ProcId) ('the game crashes in the graphics driver: the window comes back by itself and says so: ' + (Tell-Window $card))
    Check ((Wait-Said $card.Handle '*nvoglv64.dll*That was at *' 10) -and (Wait-Said $card.Handle 'How sure: certain about the file*' 5)) 'with the file, the time and how sure that is'
    Show-Uia 'the card after a crash' (Test-Uia $card.Handle); Save-Screen 'exe-card-1-driver'
    Check (Press-Soon $card.Handle 'Report for Trevor') 'Report for Trevor is pressed'
    Check (Wait-Said $card.Handle 'What went wrong?' 10) 'and the report page opens'
    Stop-MarkedApps $hsMark

    $win = Start-HostExe
    Check (Start-FollowedGame $win.Handle) 'the game is started once more'
    Put-File $caNet (@('event="RakNet" message="connection-request-accepted"', 'event="force-disconnect" message="connect-mod-required"') -join "`r`n")
    [IO.File]::AppendAllText($hsConsole, "[28-12-26 20:02:00.000] LOG  : Multiplayer  f:0> required mod `"VP3DBase`" not found.`r`n[28-12-26 20:02:00.001] LOG  : Multiplayer  f:0> Disconnecting`r`n")
    [IO.File]::SetLastWriteTimeUtc($caNet, [DateTime]::UtcNow)
    $card = Wait-AppWindow $hsMark 'RV Friends - Trevor''s server has a mod you don''t*' 60
    Check ($card.Seen -and (Wait-Said $card.Handle 'VP3DBase is missing' 5)) ('the server refuses over a mod: the card names it while the game is still open: ' + (Tell-Window $card))
    Show-Uia 'the card after a failed join' (Test-Uia $card.Handle); Save-Screen 'exe-card-2-mod'
    [IO.File]::AppendAllText($caNet, "`r`n" + (@('event="RakNet" message="connection-request-accepted"', 'event="send-packet" message="player-connect"') -join "`r`n"))
    Check ((Wait-AppWindow $hsMark $starting 30).Seen) 'the next try gets in, and the card leaves by itself'
    [void](Get-Process -Id $win.ProcId).CloseMainWindow()
    [IO.File]::AppendAllText($hsConsole, $caBye)
    Stop-StandIn 'ProjectZomboid64' $hsGame
    $until = (Get-Date).AddSeconds(30); while ((Get-Date) -lt $until -and @(Get-MarkedApps $hsMark).Count -gt 0) { Start-Sleep -Milliseconds 500 }
    Check (@(Get-MarkedApps $hsMark).Count -eq 0) 'the game is quit the usual way: the hidden app ends without a word'
} catch { Bad "the check of the card after a crash stopped: $($_.Exception.Message) (line $($_.InvocationInfo.ScriptLineNumber))" }
finally {
    Close-Case
    Remove-Item -LiteralPath $caNet, $caJava -Force -ErrorAction SilentlyContinue
    [Environment]::SetEnvironmentVariable('RVF_WORKSHOP', $caWorkshopBefore)
}
