# Copia uma região de dist/regions/<id> para a pasta externa do app no celular (desenvolvimento).
# Na próxima vez que a aba Mapa abrir, o app move os arquivos para o armazenamento privado.
#   powershell -ExecutionPolicy Bypass -File tools\offline_maps\push-region.ps1 -Region bauru [-Device SERIAL]
# O app precisa ter sido aberto uma vez: a pasta files/ tem que ser criada por ele (pelo FUSE, o app não enxerga
# pastas criadas pelo adb). O manifesto vai por último.
param([Parameter(Mandatory = $true)][string]$Region, [string]$Device = '')

$adb = 'C:\DEV\tools\android-sdk\platform-tools\adb.exe'
if (-not (Test-Path $adb)) { $adb = 'adb' }
$dir = Join-Path $PSScriptRoot "..\..\dist\regions\$Region"
if (-not (Test-Path (Join-Path $dir 'map.pmtiles'))) { throw "Não achei $dir\map.pmtiles. Gere a região antes." }

$files = '/sdcard/Android/data/dev.rsmonitor.rs_monitor/files'
$deviceArgs = @()
if ($Device) { $deviceArgs = @('-s', $Device) }
$check = & $adb @deviceArgs shell "[ -d $files ] && echo ok"
if ($check -ne 'ok') { throw 'A pasta do app ainda não existe: abra o RS Monitor uma vez e rode de novo.' }

foreach ($pair in @(@('map.pmtiles', "$Region.pmtiles"), @('routing.tar', "$Region.routing.tar"), @('manifest.json', "$Region.manifest.json"))) {
    $source = Join-Path $dir $pair[0]
    if (Test-Path $source) { & $adb @deviceArgs push $source "$files/$($pair[1])" }
    else { Write-Host "($($pair[0]) não existe, pulando)" }
}
Write-Host "Região '$Region' copiada. Abra (ou reabra) a aba Mapa."
