# Abre o simulador de central do Android Auto (Desktop Head Unit) ligado ao celular por USB.
# Antes, no celular: Android Auto > ⋮ > Iniciar servidor da unidade principal
# (e desconecte do carro: o Android Auto só projeta para uma central por vez).
#   powershell -ExecutionPolicy Bypass -File tools\run-dhu.ps1
$auto = 'C:\DEV\tools\android-sdk\extras\google\auto'
adb forward tcp:5277 tcp:5277 | Out-Null
Set-Location $auto
& .\desktop-head-unit.exe --config config\default_720p.ini
