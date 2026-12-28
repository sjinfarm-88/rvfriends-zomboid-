$guHost = '76561190000000009'
function Get-UserLines($rows) { return (@($rows | ForEach-Object { "[28-12-26 $($_[0]).000] $($_[1])." }) -join "`r`n") + "`r`n" }
function Get-Steps($id, $name, $steps) { return , @($steps | ForEach-Object { , @($_[0], $(if ($_[1] -eq 'gone') { "Connection disconnect index=1 guid=1 id=$id" } else { "$id `"$name`" $($_[1])" })) }) }
function Read-Guests($rows) { return , (Invoke-Inner 'Guests' 'Read' @((Get-UserLines $rows), $guHost)) }
function Tell-Guest($guest) {
    $last = @(Read-Field $guest 'Tries')[-1]
    return "$(Read-Field $guest 'Name'): $(Read-Field $last 'Stage'), failed $($guest.GetType().GetProperty('FailedInARow').GetValue($guest, $null)) of $(@(Read-Field $guest 'Tries').Count)"
}
function Test-Guest($name, $rows, $wants) { $told = @(foreach ($guest in (Read-Guests $rows)) { Tell-Guest $guest }) -join '; '; Check ($told -eq $wants) "  $name`: $told" }
$guSam = '76561190000000003'; $guIn = @(@('20:00:00', 'attempting to join'), @('20:00:00', 'allowed to join'))

Check $true 'who couldn''t join:'
Test-Guest 'in the world' (Get-Steps $guSam 'Sam' ($guIn + @(@('20:02:00', 'attempting to join used queue'), @('20:03:00', 'fully connected (1,1,0)')))) 'Sam: InTheWorld, failed 0 of 1'
Test-Guest 'still loading' (Get-Steps $guSam 'Sam' $guIn) 'Sam: AtTheMods, failed 0 of 1'
Test-Guest 'stopped at the mods' (Get-Steps $guSam 'Sam' ($guIn + , @('20:00:06', 'gone'))) 'Sam: AtTheMods, failed 1 of 1'
Test-Guest 'gone while the mods load' (Get-Steps $guSam 'Sam' ($guIn + , @('20:03:06', 'gone'))) 'Sam: LoadingMods, failed 1 of 1'
Test-Guest 'gone while the world loads' (Get-Steps $guSam 'Sam' ($guIn + @(@('20:02:00', 'attempting to join used queue'), @('20:03:06', 'gone')))) 'Sam: LoadingWorld, failed 1 of 1'
Test-Guest 'left after playing' (Get-Steps $guSam 'Sam' ($guIn + @(@('20:03:00', 'fully connected (1,1,0)'), @('21:03:06', 'gone')))) 'Sam: InTheWorld, failed 0 of 1'
Test-Guest 'twice at the mods, then in' (Get-Steps $guSam 'Sam' ($guIn + @(@('20:00:06', 'gone'), @('20:01:00', 'attempting to join'), @('20:01:00', 'allowed to join'), @('20:01:06', 'gone'), @('20:02:00', 'attempting to join'), @('20:04:00', 'fully connected (1,1,0)')))) 'Sam: InTheWorld, failed 0 of 3'
Test-Guest 'the host is no guest' (Get-Steps $guHost 'Me' $guIn) ''
Test-Guest 'a borrowed game, a name with quotes' @(@('20:00:00', "$guSam(owner=76561190000000004) `"Sam `"the`" man`" attempting to join"), @('20:00:01', "$guSam(owner=76561190000000004) `"Sam `"the`" man`" allowed to join")) 'Sam "the" man: AtTheMods, failed 0 of 1'
Test-Guest 'another game version, then the right one' (@(, @('20:00:00', 'access denied: user "Sam" client version (42.22.0) does not match server version (42.23.0)')) + (Get-Steps $guSam 'Sam' $guIn)) 'Sam: AtTheMods, failed 0 of 2'
foreach ($pair in @(@('client version (42.22.0) does not match server version (42.23.0)', 'Their game is 42.22.0, your server is 42.23.0*'), @('already connected', 'Their last visit*'), @('reason "InvalidUsernamePassword"', 'The password*'), @('something new', 'The server said: something new.'))) {
    $guRefused = (Read-Guests @(, @('20:00:00', "access denied: user `"Sam`" $($pair[0])")))[0]
    Check ((Read-Field @(Read-Field $guRefused 'Tries')[0] 'Refusal') -like $pair[1]) "  turned away: $($pair[0])"
}

Test-Guest 'a role that may skip the queue' (Get-Steps $guSam 'Sam' ($guIn + @(@('20:02:00', 'attempting to join used preferred queue'), @('20:03:06', 'gone')))) 'Sam: LoadingWorld, failed 1 of 1'
$guAlex = (Get-Steps '76561190000000005' 'Alex' $guIn) + (Get-Steps $guSam 'Alex' ($guIn + , @('20:04:00', 'fully connected (1,1,0)')))
Test-Guest 'two with one name, the refusal is for the one who just asked' ($guAlex + (Get-Steps '76561190000000005' 'Alex' (, @('20:05:00', 'attempting to join'))) + , @('20:05:00', 'access denied: user "Alex" already connected')) 'Alex: Asking, failed 2 of 2; Alex: InTheWorld, failed 0 of 1'
Test-Guest 'an old game version of the same name spoils nobody who plays' ($guAlex[2..4] + , @('20:05:00', 'access denied: user "Alex" client version (1) does not match server version (2)')) 'Alex: InTheWorld, failed 0 of 1; Alex: Asking, failed 1 of 1'
Test-Guest 'quotes in a refused name' @(@('20:00:00', "$guSam `"Sam `"The Man`" K`" attempting to join"), @('20:00:00', 'access denied: user "Sam "The Man" K" already connected')) 'Sam "The Man" K: Asking, failed 1 of 1'
Test-Guest 'a second player on the same PC takes nobody''s name' ((Get-Steps $guSam 'Sam' ($guIn + , @('20:04:00', 'fully connected (1,1,0)'))) + (Get-Steps $guSam 'Guest' (, @('20:05:00', 'fully connected (1,1,0)')))) 'Sam: InTheWorld, failed 0 of 1'

$guNow = [DateTime]'2026-12-28T20:02:00'
$guTwice = Read-Guests (Get-Steps $guSam 'Sam' ($guIn + @(@('20:00:06', 'gone'), @('20:01:00', 'attempting to join'), @('20:01:06', 'gone'))))
Check ($null -ne (Invoke-Inner 'GuestSigns' 'Next' @($guTwice, $guNow)) -and $null -eq (Invoke-Inner 'GuestSigns' 'Next' @($guTwice, $guNow.AddMinutes(1)))) '  two failed tries give one sign, and no second one'
Check (-not ((Read-All (Join-Path $env:RVF_BASE 'guest-signs.txt')) -like "*$guSam*")) '  what is remembered of it holds no Steam number'
Remove-Item -LiteralPath (Join-Path $env:RVF_BASE 'guest-signs.txt') -Force
$guWrong = @(@('20:00:00', 'access denied: user "Sam" client version (1) does not match server version (2)'), @('20:00:30', 'access denied: user "Sam" client version (1) does not match server version (2)'))
Check ($null -ne (Invoke-Inner 'GuestSigns' 'Next' @((Read-Guests $guWrong), $guNow)) -and $null -eq (Invoke-Inner 'GuestSigns' 'Next' @($guTwice, $guNow.AddMinutes(1)))) '  refused twice before the server knew the Steam number, then stopped at the mods: still one sign'
Remove-Item -LiteralPath (Join-Path $env:RVF_BASE 'guest-signs.txt') -Force
New-Item -ItemType Directory -Path (Join-Path $env:RVF_BASE 'guest-signs.txt') | Out-Null
Check ($null -eq (Invoke-Inner 'GuestSigns' 'Next' @($guTwice, $guNow))) '  a sign that can''t be remembered isn''t shown'
Remove-Item -LiteralPath (Join-Path $env:RVF_BASE 'guest-signs.txt') -Force
Check ($null -eq (Invoke-Inner 'GuestSigns' 'Next' @($guTwice, $guNow.AddMinutes(20)))) '  a try of 20 minutes ago is no news'

$guOld = @((Get-UserLines (Get-Steps $guSam 'Sam' ($guIn + , @('20:03:00', 'fully connected (1,1,0)')))), (Get-UserLines (Get-Steps '76561190000000005' 'Kim' $guIn)))
$guMethod = @((Get-Inner 'Guests').GetMethods([Reflection.BindingFlags]'Static, Public') | Where-Object { $_.Name -eq 'WithoutInvite' -and $_.GetParameters().Count -eq 3 })[0]
function Get-Uninvited($list) { return (@($guMethod.Invoke($null, @([string]$list, [string[]]$guOld, [string]$guHost)) | ForEach-Object { Read-Field $_ 'Name' }) -join ',') }
Check ((Get-Uninvited '76561190000000004') -eq 'Sam') '  who played before and isn''t on the invite list is named; who never got in is not'
$guOld = @((Get-UserLines (Get-Steps $guSam 'New' ($guIn + , @('20:03:00', 'fully connected (1,1,0)')))), (Get-UserLines (Get-Steps $guSam 'Old' ($guIn + , @('20:03:00', 'fully connected (1,1,0)')))).Replace('28-12-26', '01-12-26'))
Check ((Get-Uninvited '76561190000000004') -eq 'New') '  under the newest name'
Check ((Get-Uninvited "76561190000000004`r`n$guSam") -eq '') '  and with an invite nobody is'
