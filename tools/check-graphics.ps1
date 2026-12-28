$grHome = Join-Path $partsDir 'graphics test'; $grView = Join-Path $grHome 'viewpoint-live.properties'; $grOptions = Join-Path $grHome 'options.ini'; $grNote = Join-Path $grHome 'graphics-own.json'
New-Item -ItemType Directory -Path $grHome -Force | Out-Null
$grFiles = [Activator]::CreateInstance((Get-Inner 'GraphicsFiles'), @([string]$grHome, [string]$grNote))
function Use-Level($level) { $said = ''; try { [void]$grFiles.Use([Enum]::Parse((Get-Inner 'GraphicsLevel'), $level)) } catch { $said = $_.Exception.GetBaseException().Message }; return $said }
function Test-Fit($name, $gigabytes, $wants) {
    $card = [Activator]::CreateInstance((Get-Inner 'GraphicsCard')); $card.GetType().GetField('Name').SetValue($card, $name); $card.GetType().GetField('Bytes').SetValue($card, [long]($gigabytes * 1GB))
    return $(if ("$((Get-Inner 'Graphics').GetMethod('FitFor').Invoke($null, @($card)))" -ne $wants) { "$name should be $wants" })
}
$grWrong = @(@(@('NVIDIA GeForce GTX 1050 Ti', 4, 'Medium'), @('NVIDIA GeForce GTX 1650', 4, 'Medium'), @('NVIDIA GeForce GTX 1060 6GB', 6, 'Medium'), @('Radeon RX 580 Series', 8, 'Medium'), @('NVIDIA GeForce RTX 2060', 6, 'High'), @('NVIDIA GeForce RTX 3060', 12, 'High'),
    @('NVIDIA GeForce RTX 4060', 8, 'High'), @('NVIDIA GeForce RTX 5090', 32, 'High'), @('NVIDIA GeForce RTX 3050 Laptop GPU', 4, 'Medium'), @('AMD Radeon RX 6600', 8, 'High'), @('AMD Radeon RX 6500 XT', 4, 'Medium'), @('AMD Radeon RX 7900 XTX', 24, 'High'), @('Intel(R) Arc(TM) B580 Graphics', 12, 'High'),
    @('Intel(R) Iris(R) Xe Graphics', 0.1, 'Low'), @('Intel(R) UHD Graphics 770', 8, 'Low'), @('AMD Radeon(TM) Graphics', 2, 'Low'), @('AMD Radeon 780M Graphics', 4, 'Low'), @('AMD Radeon(TM) RX Vega 11 Graphics', 4, 'Low'), @('Radeon RX Vega 64', 8, 'Medium'), @('Intel(R) Arc(TM) Graphics', 8, 'Low'), @('Intel(R) Arc(TM) 140V GPU (16GB)', 16, 'Low'), @('Intel(R) Arc(TM) B390 GPU', 16, 'Low'), @('Intel(R) Arc(TM) A770 Graphics', 16, 'High'), @('Intel(R) Arc(TM) A370M Graphics', 4, 'Medium'), @('NVIDIA GeForce GT 1030', 2, 'Low')) | ForEach-Object { Test-Fit $_[0] $_[1] $_[2] })
Check ($grWrong.Count -eq 0) "graphics: 25 cards get the level that fits them$(if ($grWrong) { ': ' + ($grWrong -join '; ') })"

Check ((Use-Level 'Low') -like '*Start it once*' -and @(Get-ChildItem -LiteralPath $grHome).Count -eq 0) '  before the first start of the game nothing is written'
$grOptionsWas = "version=12`r`nfullScreen=true`r`nmaxTextureSize=4`r`nmaxVehicleTextureSize=4`r`nname=J$([char]0xE9)r$([char]0xF4)me`r`n"
Put-File $grOptions $grOptionsWas
$grViewWas = "#Viewpoint`ngraphics.preset=Default`npack.default.shadow=2048`npackPreset.default=Default`nkey.look=56`n"
Put-File $grView $grViewWas
Check ("$($grFiles.Now())" -eq 'High') '  what the setup leaves counts as High'
Check ((Use-Level 'Low') -eq '' -and "$($grFiles.Now())" -eq 'Low') '  Low is written'
Check ((Read-All $grOptions) -ceq $grOptionsWas.Replace('Size=4', 'Size=2') -and (Read-All $grView) -ceq $grViewWas.Replace('=Default', '=Potato')) '  and changes four lines, everything else stays byte for byte'
Check ((Read-All "$grOptions.rvfriends-model-textures") -eq '4' -and (Test-Path -LiteralPath "$grOptions.rvfriends-vehicle-textures")) '  with the marks that keep the setup from raising the sizes again'
[IO.File]::AppendAllText($grView, "key.new=1`n")
Check ((Use-Level 'Medium') -eq '' -and "$($grFiles.Now())" -eq 'Medium') '  Medium after Low'
$grFiles.PutBack()
Check ((Read-All $grOptions) -ceq $grOptionsWas -and (Read-All $grView) -ceq "${grViewWas}key.new=1`n" -and -not $grFiles.HasOwn) '  one press puts the own settings back, from before the first pick, and keeps what was changed since'

$grByHand = "camera.fov=75`n" + $grViewWas.Replace('=Default', '=Custom').Replace('2048', '777') + "lod.farBlocks=33`nrain.wipers=true`n"
Put-File $grView $grByHand
Check ("$($grFiles.Now())" -eq '') '  settings made by hand are none of the three'
Check ("$($grFiles.OneDown())" -eq 'Low') '  and the lighter level for them is Low'
[void](Use-Level 'Low'); Put-File $grView ((Read-All $grView).Replace('777', '256').Replace('Blocks=33', 'Blocks=8').Replace('fov=75', 'fov=90').Replace('wipers=true', 'wipers=false') + "lod.packRing=0`n"); $grFiles.PutBack()
Check ((Read-All $grView) -ceq $grByHand.Replace('fov=75', 'fov=90').Replace('wipers=true', 'wipers=false')) '  every value a level writes over comes back, and the view angle changed since stays'

foreach ($grStep in @(@('Ultra', 4, 'High'), @('High', 4, 'High'), @('Default', 3, 'Medium'), @('Low', 2, 'Low'), @('Potato', 4, 'Low'), @('Potato', 2, ''))) {
    Put-File $grView "graphics.preset=$($grStep[0])`npackPreset.default=$($grStep[0])`n"; Put-File $grOptions "maxTextureSize=$($grStep[1])`nmaxVehicleTextureSize=2`n"
    Check ("$($grFiles.OneDown())" -eq $grStep[2]) "  after a full memory with Viewpoint's $($grStep[0]) and size $($grStep[1]) the offer is '$($grStep[2])'"
}

$grMarked = "$([char]0xEF)$([char]0xBB)$([char]0xBF)name=$([char]0xD0)$([char]0x96)`r`n$grOptionsWas"; $grBytes = [Text.Encoding]::GetEncoding(28591)
[IO.File]::WriteAllBytes($grOptions, $grBytes.GetBytes($grMarked)); [void](Use-Level 'Low')
Check ($grBytes.GetString([IO.File]::ReadAllBytes($grOptions)) -ceq $grMarked.Replace('Size=4', 'Size=2')) '  a file that starts with a UTF-8 mark keeps it, and its Russian letters'
$grNow = Read-All $grView
foreach ($grBroken in '', '{', 'null', '{"graphics.preset":5}') {
    Put-File $grNote $grBroken; $grSaid = ''; try { $grFiles.PutBack() } catch { $grSaid = "$_" }
    Check ($grSaid -eq '' -and -not $grFiles.HasOwn -and (Read-All $grView) -ceq $grNow) "  a broken note of the own settings ($grBroken) counts as none"
}
Remove-Item -LiteralPath $grNote -Force

Remove-Item -LiteralPath $grView, $grOptions, "$grOptions.rvfriends-model-textures", "$grOptions.rvfriends-vehicle-textures" -Force
Put-File $grOptions "version=12`n"
Check ((Use-Level 'Medium') -eq '' -and (Read-All $grView) -eq "graphics.preset=Low`r`npackPreset.default=Low`r`n" -and (Read-All $grOptions) -ceq "version=12`nmaxTextureSize=3`nmaxVehicleTextureSize=3`n") '  a PC where Viewpoint never ran gets a file with the two lines'
$grFiles.PutBack()
Check ((Read-All $grOptions) -ceq "version=12`n") '  and lines that weren''t there go again'
