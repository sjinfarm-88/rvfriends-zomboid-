$woZomboid = Join-Path $hsHome 'Zomboid'; $woWorld = Join-Path $woZomboid 'Saves\Multiplayer\RVFriendsSPMP'; $woDb = Join-Path $woZomboid 'db\RVFriendsSPMP.db'
$woDesk = Join-Path $hsDir 'World Desk'; $woFolder = Join-Path $woDesk 'worlds'; $woPointer = Join-Path $hsBase 'host-desk-folder.txt'
function Get-HostedTree { return (@(@(Get-ChildItem -LiteralPath $woWorld -Recurse -File) + @(Get-Item -LiteralPath $woDb) | ForEach-Object { "$($_.Name) $(Hash256 $_.FullName)" } | Sort-Object) -join "`n") }
function Get-CopyNotes { return @(Get-ChildItem -LiteralPath $woFolder -Filter '*.json' -ErrorAction SilentlyContinue | Sort-Object Name | ForEach-Object { Read-Json $_.FullName }) }
function Wait-Copies($count, $seconds) { $until = (Get-Date).AddSeconds($seconds); while ((Get-Date) -lt $until -and @(Get-CopyNotes).Count -lt $count) { Start-Sleep -Milliseconds 300 }; return (@(Get-CopyNotes).Count -eq $count) }
function Open-Page($handle, $name) {
    $item = @(Get-PageParts $handle | Where-Object { $_.Current.Name -eq $name -and $_.Current.ControlType.ProgrammaticName -eq 'ControlType.RadioButton' })
    if ($item.Count -ne 1) { return $false }
    $item[0].GetCurrentPattern([System.Windows.Automation.SelectionItemPattern]::Pattern).Select()
    return $true
}
function Put-WorldFile($path, $text, $time) { Put-File $path $text; [IO.File]::SetLastWriteTime($path, $time) }
try {
    New-Item -ItemType Directory -Path $woDesk -Force | Out-Null
    Put-File $woPointer "$woDesk`r`n"
    Put-File $hsIni "PVP=false`r`nWorkshopItems=101`r`n"
    if (@(Get-StandIns | Where-Object { $_.ProcessName -eq 'steam' }).Count -eq 0) { Start-StandInSteam 'login-now'; [void](Wait-File $steamLogin 30) }
    $woThen = (Get-Date).Date.AddDays(-1).AddHours(17).AddMinutes(17)
    Put-WorldFile (Join-Path $woWorld 'players.db') 'yesterday' $woThen
    Put-WorldFile (Join-Path $woWorld 'map\1_1.bin') 'a house' $woThen
    Put-WorldFile $woDb 'accounts' $woThen
    $woYesterday = Get-HostedTree

    $win = Start-HostExe
    Check (Press-Soon $win.Handle 'Play or host') 'world copies: Play or host is pressed'
    Check ((Wait-File $gameNote 60) -and @(Get-CopyNotes).Count -eq 1 -and @(Get-CopyNotes)[0].why -eq 'Before hosting') 'the world was copied before the game started, into the host desk''s folder'
    Put-WorldFile (Join-Path $woWorld 'players.db') 'today' (Get-Date)
    Put-WorldFile (Join-Path $woWorld 'map\2_2.bin') 'a new house' (Get-Date)
    $woToday = Get-HostedTree
    Leave-Goodbye
    Stop-StandIn 'ProjectZomboid64' $hsGame
    Check ((Wait-Copies 2 40) -and @(Get-CopyNotes)[1].why -eq 'After your game') 'the game closed, and the world was copied again by itself'

    $home1 = Wait-AppWindow $hsMark 'RV Friends - Ready to play*' 30
    Check ((Open-Page $home1.Handle 'Your world') -and (Wait-Said $home1.Handle 'Yesterday, 5:17 PM' 30) -and (Wait-Said $home1.Handle '2 copies, *' 5)) 'the page Your world lists both'
    Show-Uia 'the page Your world' (Test-Uia $home1.Handle); Save-Screen 'exe-world-1-list'
    Check (Press-Soon $home1.Handle 'Put back Yesterday, 5:17 PM') 'Put back is pressed beside yesterday'
    $ask = Wait-AppWindow $hsMark 'RV Friends - Go back to yesterday, 5:17 PM*' 20
    Check ($ask.Seen -and (Get-HostedTree) -eq $woToday) ('the app asks first: ' + (Tell-Window $ask))
    Show-Uia 'the question before going back' (Test-Uia $ask.Handle); Save-Screen 'exe-world-2-ask'
    Check (Press-Soon $ask.Handle 'Put it back') 'Put it back is pressed'
    $done = Wait-AppWindow $hsMark 'RV Friends - Your world is back at yesterday, 5:17 PM*' 40
    Check ($done.Seen -and (Get-HostedTree) -eq $woYesterday) ('the world is yesterday''s again: ' + (Tell-Window $done))
    Check (@(Get-CopyNotes).Count -eq 2 -and @(Get-CopyNotes)[1].stays_forever -eq $true) 'and the copy of today''s world stays for good'
    Save-Screen 'exe-world-3-done'

    Check (Press-Soon $done.Handle 'Host now') 'Host now is pressed there'
    Check (Wait-File $gameNote 60) 'and the game starts with it'
    $playing = Wait-AppWindow $hsMark $starting 30
    Check ((Open-Page $playing.Handle 'Your world') -and (Wait-Said $playing.Handle 'The game is open. Quit it first*' 30) -and -not (Press-Button $playing.Handle 'Put back Yesterday, 5:17 PM')) 'while the game is open nothing can be put back'
} catch { Bad "the check of the world copies stopped: $($_.Exception.Message) (line $($_.InvocationInfo.ScriptLineNumber))" }
finally {
    Close-Case
    Remove-Item -LiteralPath $woPointer -Force -ErrorAction SilentlyContinue
}
