$gpOptions = Join-Path $hsHome 'Zomboid\options.ini'; $gpView = Join-Path $hsHome 'Zomboid\viewpoint-live.properties'; $gpExe = Join-Path $hsGame 'ProjectZomboid64.exe'
function Test-Sizes($size) { return [regex]::Matches((Read-All $gpOptions), "(?m)^max(Vehicle)?TextureSize=$size\r?$").Count -eq 2 }
$gpBefore = $(if (Test-Path -LiteralPath $gpOptions) { Read-All $gpOptions })
try {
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
} catch { Bad "the check of the page Graphics stopped: $($_.Exception.Message) (line $($_.InvocationInfo.ScriptLineNumber))" }
finally {
    Close-Case
    Remove-Item -LiteralPath $gpView, "$gpOptions.rvfriends-model-textures", "$gpOptions.rvfriends-vehicle-textures" -Force -ErrorAction SilentlyContinue
    if ($null -ne $gpBefore) { Put-File $gpOptions $gpBefore } else { Remove-Item -LiteralPath $gpOptions -Force -ErrorAction SilentlyContinue }
}
