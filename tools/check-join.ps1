$jcDir = Join-Path $hsDir 'join check'; $jcItems = Join-Path $jcDir 'items.json'; $jcPort = Join-Path $jcDir 'port.txt'; $jcRan = Join-Path $jcDir 'setup-ran.txt'
$jcSteamapps = Split-Path (Split-Path $hsGame); $jcNotes = Join-Path $jcSteamapps 'workshop\appworkshop_108600.acf'
$jcInstaller = Join-Path $hsBase 'app\installer'; $jcWorkshopBefore = [Environment]::GetEnvironmentVariable('RVF_WORKSHOP')
function Put-SteamNotes($file, $contentOf) {
    $entries = @(foreach ($id in $contentOf.Keys) { "`t`t`"$id`"`r`n`t`t{`r`n`t`t`t`"size`"`t`t`"5`"`r`n`t`t`t`"timeupdated`"`t`t`"100`"`r`n`t`t`t`"manifest`"`t`t`"$($contentOf[$id])`"`r`n`t`t}`r`n" }) -join ''
    Put-File $file "`"AppWorkshop`"`r`n{`r`n`t`"WorkshopItemsInstalled`"`r`n`t{`r`n$entries`t}`r`n`t`"WorkshopItemDetails`"`r`n`t{`r`n`t}`r`n}`r`n"
}
try {
    New-Item -ItemType Directory -Path $jcDir, $jcInstaller -Force | Out-Null
    foreach ($id in '201', '202', '203') { New-Item -ItemType Directory -Path (Join-Path $jcSteamapps "workshop\content\108600\$id") -Force | Out-Null }
    Remove-Item -LiteralPath $hsIni -Force -ErrorAction SilentlyContinue
    Put-File $jcItems (@{ '201' = @{ title = 'Clip Space'; hcontent_file = '9201'; time_updated = 200; file_size = 4194304 }; '202' = @{ title = 'Guns of Marz'; hcontent_file = '9202'; time_updated = 200 }; '203' = @{ title = 'Texture Fix'; hcontent_file = '9203'; time_updated = 200; file_size = 2097152 }; '204' = @{ title = 'Thicker Walls'; hcontent_file = '9204'; time_updated = 200 } } | ConvertTo-Json)
    Put-File (Join-Path $jcInstaller 'playset-items.txt') "201`n202`n203`n204`n"
    Put-File (Join-Path $jcInstaller 'playset-mods.txt') 'ClipSpace;RVFBody'
    Put-File (Join-Path $hsBase 'app\mods\mods.json') '{"sections":[{"id":"Body","mods":[{"id":"RVFBody","name":"RVF Body","version":"1.9.0","what":"x"},{"id":"RVFNotOnTheServer","name":"Not there","version":"1.0","what":"x"}]}]}'
    Put-File (Join-Path $hsHome 'Zomboid\mods\RVFBody\42\mod.info') "id=RVFBody`r`nmodversion=1.8.0`r`n"
    Put-SteamNotes $jcNotes @{ '201' = '9000'; '202' = '9202'; '204' = '9204' }
    Put-SteamNotes (Join-Path $jcDir 'fixed.acf') @{ '201' = '9201'; '202' = '9202'; '203' = '9203'; '204' = '9204' }
    Put-File (Join-Path $jcInstaller 'RVFriendsAllInOne.ps1') "param([Parameter(ValueFromRemainingArguments = `$true)]`$rest)`r`nSet-Content -LiteralPath '$jcRan' -Value 'ran'`r`nCopy-Item -LiteralPath '$(Join-Path $jcDir 'fixed.acf')' -Destination '$jcNotes' -Force`r`nSet-Content -LiteralPath '$(Join-Path $hsHome 'Zomboid\mods\RVFBody\42\mod.info')' -Value 'id=RVFBody', 'modversion=1.9.0'`r`nNew-Item -ItemType Directory -Path '$(Join-Path $jcSteamapps 'workshop\content\108600\204')' -Force | Out-Null`r`nexit 0`r`n"
    $jcServer = Start-Process -FilePath (Get-Command python.exe).Source -ArgumentList "`"$(Join-Path $PSScriptRoot 'stand_in_workshop.py')`" `"$jcItems`" `"$jcPort`" `"$(Join-Path $jcDir 'asked.txt')`"" -WindowStyle Hidden -PassThru
    $env:RVF_WORKSHOP = "http://127.0.0.1:$(Read-Port $jcPort)/"
    [void](Take-LinkNote 0)

    $win = Start-HostExe
    Check (Press-Button $win.Handle 'Play and join') 'on a friend''s PC with something wrong, Play and join is pressed'
    $cant = Wait-AppWindow $hsMark "RV Friends - You can't join yet*" 40
    Check ($cant.Seen -and (Take-LinkNote 2) -eq '') ('the app stops before it starts the game: ' + (Tell-Window $cant))
    Check ((Wait-Said $cant.Handle '2 mods are missing, 2 MB' 5) -and (Wait-Said $cant.Handle 'Texture Fix, Thicker Walls' 5)) 'it names the mod Steam never got and the one whose folder is gone'
    Check ((Wait-Said $cant.Handle '2 mods are an old version, 4 MB' 5) -and (Wait-Said $cant.Handle 'Clip Space (updated on *), RVF Body' 5)) 'and the old versions, one of the Workshop and one of ours; a mod of ours that is not on the server is left out'
    Show-Uia 'the screen about missing and old mods' (Test-Uia $cant.Handle); Save-Screen 'exe-join-1-cant'
    Check (Press-Button $cant.Handle 'Play anyway') 'Play anyway is pressed'
    Check ((Take-LinkNote 30) -match $WANT_LINK_LIKE) 'and Steam is asked to start the game'
    Stop-MarkedApps $hsMark

    $win = Start-HostExe
    Check ((Press-Button $win.Handle 'Just open the game') -and (Take-LinkNote 30) -match $WANT_LINK_LIKE) 'Just open the game asks nothing about mods, because that friend may not want to join'
    Stop-MarkedApps $hsMark

    $win = Start-HostExe
    [void](Press-Button $win.Handle 'Play and join')
    $cant = Wait-AppWindow $hsMark "RV Friends - You can't join yet*" 40
    Check (Press-Button $cant.Handle 'Get them and play') 'Get them and play is pressed'
    Check ((Take-LinkNote 60) -match $WANT_LINK_LIKE -and (Test-Path -LiteralPath $jcRan)) 'the setup gets them, and then Steam is asked to start the game'
    Stop-MarkedApps $hsMark

    $win = Start-HostExe
    Check (Press-Button $win.Handle 'Play and join') 'with every mod here and current, Play and join is pressed'
    Check ((Take-LinkNote 30) -match $WANT_LINK_LIKE) 'and the game starts without a question'
    Stop-MarkedApps $hsMark

    Put-File (Join-Path $hsBase 'app\mods\mods.json') '{"sections":[{"id":"Body","mods":[{"id":"RVFBody"'
    $win = Start-HostExe
    [void](Press-Button $win.Handle 'Play and join')
    Check ((Take-LinkNote 40) -match $WANT_LINK_LIKE) 'with a list of our mods that was cut off, the comparison fails and the game starts all the same'
    Stop-MarkedApps $hsMark

    Stop-Process -Id $jcServer.Id -Force
    Put-SteamNotes $jcNotes @{ '202' = '9202' }
    $win = Start-HostExe
    [void](Press-Button $win.Handle 'Play and join')
    Check ((Take-LinkNote 40) -match $WANT_LINK_LIKE) 'when the Workshop gives no answer, nobody is held up: the game starts'
} catch { Bad "the check of the mods before joining stopped: $($_.Exception.Message) (line $($_.InvocationInfo.ScriptLineNumber))" }
finally {
    Close-Case
    if ($jcServer) { Stop-Process -Id $jcServer.Id -Force -ErrorAction SilentlyContinue }
    [Environment]::SetEnvironmentVariable('RVF_WORKSHOP', $jcWorkshopBefore)
}
