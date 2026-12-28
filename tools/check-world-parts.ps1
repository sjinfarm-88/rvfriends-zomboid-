function Get-WorldTree($zomboid) {
    $files = @(Get-ChildItem -LiteralPath (Join-Path $zomboid 'Saves\Multiplayer\W') -Recurse -File -ErrorAction SilentlyContinue) + @(Get-ChildItem -Path (Join-Path $zomboid 'db\W.db*') -File)
    return (@($files | ForEach-Object { $_.FullName.Substring($zomboid.Length) + ' ' + (Hash256 $_.FullName) } | Sort-Object) -join "`n")
}
function Put-Dated($path, $text, $time) { Put-File $path $text; [IO.File]::SetLastWriteTime($path, $time) }
function New-Copies($zomboid, $folder) { return [Activator]::CreateInstance((Get-Inner 'WorldCopies'), @([string]$zomboid, 'W', [string]$folder)) }
function New-Copy($name, $savedAt, $megabytes, $staysForever) {
    $copy = [Activator]::CreateInstance((Get-Inner 'WorldCopy'))
    foreach ($pair in @{ File = $name; SavedAt = $savedAt; Bytes = [long]$megabytes * 1MB; StaysForever = [bool]$staysForever }.GetEnumerator()) { $copy.GetType().GetField($pair.Key).SetValue($copy, $pair.Value) }
    return $copy
}

$wdHome = Join-Path $partsDir 'world test'; $wdZomboid = Join-Path $wdHome 'Zomboid'; $wdWorld = Join-Path $wdZomboid 'Saves\Multiplayer\W'; $wdDb = Join-Path $wdZomboid 'db'
$wdWork = Join-Path $wdZomboid 'rvfriends-put-back'; $wdFolder = Join-Path $wdHome 'worlds'
$wdDay = [DateTime]'2026-12-13T22:23:11'
Put-Dated (Join-Path $wdWorld 'map\1_1.bin') 'one' $wdDay.AddDays(-3)
Put-Dated (Join-Path $wdWorld 'players.db') 'me' $wdDay
Put-Dated (Join-Path $wdDb 'W.db') 'accounts' $wdDay
Put-Dated (Join-Path $wdDb 'WX.db') 'another server' $wdDay
Put-Dated (Join-Path $wdZomboid 'Server\W.ini') 'Mods=A' $wdDay
$wdCopies = New-Copies $wdZomboid $wdFolder
$wdFirst = Get-WorldTree $wdZomboid
$wdOne = $wdCopies.Keep('After your game')
Check ($wdOne.Files -eq 2 -and $wdOne.SavedAt -eq [DateTime]'2026-12-13T22:23:10' -and -not (Get-ChildItem -LiteralPath $wdFolder -Filter '*.new')) 'world copies: a copy carries the time of the last save'
Check ($wdCopies.Keep('again').File -eq $wdOne.File -and $wdCopies.All().Count -eq 1) '  nothing changed since, so there is no second one'
Put-Dated (Join-Path $wdWorld 'map\1_1.bin') 'two' $wdDay.AddDays(2)
Put-Dated (Join-Path $wdWorld 'map\2_2.bin') 'new' $wdDay.AddDays(2)
Put-Dated (Join-Path $wdDb 'W.db') 'more accounts' $wdDay.AddDays(2)
Put-Dated (Join-Path $wdDb 'W.db-journal') 'half a change' $wdDay.AddDays(2)
Put-Dated (Join-Path $wdZomboid 'Server\W.ini') 'Mods=A;B' $wdDay.AddDays(2)
$wdToday = Get-WorldTree $wdZomboid
$wdKept = $wdCopies.PutBack($wdOne)
Check ((Get-WorldTree $wdZomboid) -eq $wdFirst) '  going back gives the world and its accounts as they were, without anything that came later'
Check ((Read-All (Join-Path $wdZomboid 'Server\W.ini')) -eq 'Mods=A;B' -and (Read-All (Join-Path $wdDb 'WX.db')) -eq 'another server') '  the settings and the other servers stay as they are'
Check ($wdKept.StaysForever -and $wdCopies.All().Count -eq 2 -and -not (Test-Path -LiteralPath $wdWork)) '  the world from before was copied first, and that copy stays for good'
[void]$wdCopies.PutBack(@($wdCopies.All() | Where-Object { $_.StaysForever })[0])
Check ((Get-WorldTree $wdZomboid) -eq $wdToday) '  and going back from going back gives it again, every file the same'

$wdBytes = [IO.File]::ReadAllBytes($wdOne.File); $wdMiddle = [int]($wdBytes.Length / 2); $wdBytes[$wdMiddle] = $wdBytes[$wdMiddle] -bxor 255; [IO.File]::WriteAllBytes($wdOne.File, $wdBytes)
$wdSaid = ''; try { [void]$wdCopies.PutBack($wdOne) } catch { $wdSaid = $_.Exception.GetBaseException().Message }
Check ($wdSaid -like '*damaged*' -and (Get-WorldTree $wdZomboid) -eq $wdToday) "  a damaged copy is refused and the world stays: $wdSaid"

$wdLock = [IO.File]::Open((Join-Path $wdWorld 'players.db'), 'Open', 'Read', 'Read')
try { $wdSaid = ''; $wdOther = New-Copies $wdZomboid (Join-Path $wdHome 'other worlds'); $wdGood = $wdOther.Keep('x'); [IO.File]::SetLastWriteTime((Join-Path $wdWorld 'map\1_1.bin'), $wdDay.AddDays(3)); try { [void]$wdOther.PutBack($wdGood) } catch { $wdSaid = $_.Exception.GetBaseException().Message } }
finally { $wdLock.Dispose() }
if ($env:OS -eq 'Windows_NT') { Check ($wdSaid -ne '' -and -not $wdOther.IsHalfway -and (Get-WorldTree $wdZomboid) -eq $wdToday) "  while a program holds a file of the world, going back is refused and the world stays: $wdSaid" }

foreach ($wdPoint in 1, 2, 3, 4) {
    New-Item -ItemType Directory -Path (Join-Path $wdWork 'old\db') -Force | Out-Null
    Put-File (Join-Path $wdWork 'swapping.txt') 'x'
    if ($wdPoint -ge 2) { Move-Item -LiteralPath $wdWorld -Destination (Join-Path $wdWork 'old\world') }
    if ($wdPoint -ge 3) { Move-Item -LiteralPath (Join-Path $wdDb 'W.db') -Destination (Join-Path $wdWork 'old\db\W.db') }
    if ($wdPoint -eq 4) {
        Move-Item -LiteralPath (Join-Path $wdDb 'W.db-journal') -Destination (Join-Path $wdWork 'old\db\W.db-journal')
        Put-File (Join-Path $wdWork 'accounts-are-out.txt') ''
        Put-File (Join-Path $wdWorld 'players.db') 'half'; Put-File (Join-Path $wdDb 'W.db') 'half'; Put-File (Join-Path $wdDb 'W.db-wal') 'half'
    }
    $wdCopies.Recover()
    Check ((Get-WorldTree $wdZomboid) -eq $wdToday -and -not $wdCopies.IsHalfway) "  the PC went off in the middle of it (place $wdPoint of 4): the world from before is in place again"
    Remove-Item -LiteralPath $wdWork -Recurse -Force
}

$wdNow = [DateTime]'2026-12-28T20:00:00'
$wdMany = @(foreach ($day in 0..99) { foreach ($hour in 1, 5) { New-Copy "$day-$hour" $wdNow.AddDays(-$day).AddHours(-$hour) 30 $false } }) + @(New-Copy 'for good' $wdNow.AddDays(-300) 30 $true)
$wdList = [Activator]::CreateInstance([Collections.Generic.List`1].MakeGenericType((Get-Inner 'WorldCopy'))); foreach ($copy in $wdMany) { $wdList.Add($copy) }
function Get-Staying($mostMegabytes) { $gone = @((Invoke-Inner 'WorldCopies' 'ToClear' @($wdList, $wdNow, [long]($mostMegabytes * 1MB))) | ForEach-Object { $_.File }); return @($wdMany | Where-Object { $gone -notcontains $_.File } | ForEach-Object { $_.File }) }
$wdStay = Get-Staying 2048
Check ($wdStay.Count -eq 24 -and @('0-1', '0-5', '1-1', '1-5', '2-1', '13-1', 'for good' | Where-Object { $wdStay -notcontains $_ }).Count -eq 0) "  of 201 copies stay the newest 5, one a day for two weeks, one a week for two months and those for good ($($wdStay -join ' '))"
Check (((Get-Staying 100) -join ' ') -eq '0-1 0-5 for good') '  with room for three, the oldest go first'
Check ((Get-Staying 1) -contains '0-1') '  and the newest always stays'

$wdGame = Join-Path $wdHome 'game'; $wdZip = Join-Path $wdGame 'backups\startup\backup_1.zip'
New-Item -ItemType Directory -Path (Split-Path $wdZip) -Force | Out-Null
$wdMade = [IO.Compression.ZipFile]::Open($wdZip, 'Create')
foreach ($pair in @(@('Saves/Multiplayer/W/players.db', 'me'), @('Saves/Multiplayer/W/map/1_1.bin', 'one'), @('Saves/Multiplayer/Other/players.db', 'not ours'), @('db/W.db', 'accounts'), @('db/Other.db', 'not ours'), @('Server/W.ini', 'Mods=A'))) {
    $entry = $wdMade.CreateEntry($pair[0]); $entry.LastWriteTime = $wdDay; $writer = New-Object IO.StreamWriter($entry.Open()); $writer.Write($pair[1]); $writer.Dispose()
}
$wdMade.Dispose()
$wdTaken = New-Copies $wdGame (Join-Path $wdHome 'taken')
Check ($wdTaken.TakeOverGameCopies() -eq 1 -and $wdTaken.TakeOverGameCopies() -eq 0) '  a copy the game had made itself is taken into the list, once'
[void]$wdTaken.PutBack($wdTaken.All()[0])
Check ((Get-WorldTree $wdGame) -eq $wdFirst) '  and it can be put back like the others'
