$gpOptions = Join-Path $hsHome 'Zomboid\options.ini'; $gpView = Join-Path $hsHome 'Zomboid\viewpoint-live.properties'; $gpExe = Join-Path $hsGame 'ProjectZomboid64.exe'
function Test-Sizes($size) { return [regex]::Matches((Read-All $gpOptions), "(?m)^max(Vehicle)?TextureSize=$size\r?$").Count -eq 2 }
$gpSetup = Join-Path $hsBase 'app\installer\RVFriendsAllInOne.ps1'; $gpSetupWas = [IO.File]::ReadAllBytes($gpSetup)
$gpBefore = $(if (Test-Path -LiteralPath $gpOptions) { Read-All $gpOptions })
try {
    Put-File $gpSetup "param([Parameter(ValueFromRemainingArguments = `$true)]`$rest)`r`nif (Get-Process -Name 'ProjectZomboid64' -ErrorAction SilentlyContinue) { exit 4 }`r`nexit 0`r`n"
    Remove-Item -LiteralPath $gpView -Force -ErrorAction SilentlyContinue
    Put-File $gpOptions "maxTextureSize=4`r`nmaxVehicleTextureSize=4`r`n"
    $win = Start-HostExe
    Check ((Open-Page $win.Handle 'Graphics') -and (Wait-Said $win.Handle 'How should the game look?' 10)) 'the page Graphics opens'
    Show-Uia 'the page Graphics' (Test-Uia $win.Handle); Save-Screen 'exe-graphics-1-page'
    Check ((Press-Soon $win.Handle 'Use Low') -and (Wait-Said $win.Handle 'The game uses Low from its next start.' 10)) 'Use Low is pressed, and the page says so'
    Check ((Test-Sizes 2) -and (Read-All $gpView) -match '(?m)^graphics\.preset=Potato\r?$') 'and both files say Low'
    Start-Process -FilePath $gpExe -WorkingDirectory $hsGame; Start-Sleep -Seconds 2
    Check ((Press-Soon $win.Handle 'Use Medium') -and (Wait-Said $win.Handle 'Quit the game first*' 10) -and (Test-Sizes 2)) 'while the game runs it changes nothing and says why'
    Stop-StandIn 'ProjectZomboid64' $hsGame
    Check ((Press-Soon $win.Handle 'Put my own settings back') -and (Wait-Said $win.Handle 'Your own settings are back.' 10) -and (Test-Sizes 4)) 'one press puts the own settings back'
    Save-Screen 'exe-graphics-2-back'
    Check ((Press-Soon $win.Handle 'Use Low') -and (Wait-Said $win.Handle 'The game uses Low*' 10) -and (Test-Sizes 2)) 'Low once more'
    Start-Process -FilePath $gpExe -WorkingDirectory $hsGame; Start-Sleep -Seconds 2
    Check ((Open-Page $win.Handle 'Settings') -and (Press-Soon $win.Handle 'Undo') -and (Press-Soon $win.Handle 'Undo the setup') -and (Wait-Said $win.Handle 'Close Project Zomboid first' 90) -and (Test-Sizes 2)) 'Undo waits while the game runs, and nothing is put back yet, because the game saves its options when it closes'
    Save-Screen 'exe-graphics-3-undo-waits'
    Stop-StandIn 'ProjectZomboid64' $hsGame
    $gpUntil = (Get-Date).AddSeconds(30); while (-not (Test-Sizes 4) -and (Get-Date) -lt $gpUntil) { Start-Sleep -Milliseconds 300 }
    Check ((Test-Sizes 4) -and (Read-All $gpView) -match '(?m)^graphics\.preset=Default\r?$') 'once it is closed, Undo puts the own graphics settings back'
    Check ((Wait-Said $win.Handle 'Everything was put back' 120) -and (Test-Sizes 4)) 'and goes on to its end'
    Save-Screen 'exe-graphics-4-undone'
} catch { Bad "the check of the page Graphics stopped: $($_.Exception.Message) (line $($_.InvocationInfo.ScriptLineNumber))" }
finally {
    Close-Case
    [IO.File]::WriteAllBytes($gpSetup, $gpSetupWas)
    Remove-Item -LiteralPath $gpView, "$gpOptions.rvfriends-model-textures", "$gpOptions.rvfriends-vehicle-textures" -Force -ErrorAction SilentlyContinue
    if ($null -ne $gpBefore) { Put-File $gpOptions $gpBefore } else { Remove-Item -LiteralPath $gpOptions -Force -ErrorAction SilentlyContinue }
}
