# Roda o RS Monitor no aparelho Android conectado (hot reload: r, restart: R, sair: q).
#   powershell -ExecutionPolicy Bypass -File tools\run-android.ps1 [-Device SERIAL]
param([string]$Device = '')

$env:JAVA_HOME = 'C:\DEV\tools\utilitarios\jdk-21'
# O Gradle (JDK 17+) falha com "Unable to establish loopback connection" usando o TEMP com nome curto (LUIZ~1.LIM).
New-Item -ItemType Directory -Force C:\DEV\cache\tmp | Out-Null
$env:TEMP = 'C:\DEV\cache\tmp'
$env:TMP = 'C:\DEV\cache\tmp'
$env:JAVA_TOOL_OPTIONS = '-Djdk.net.unixdomain.tmpdir=C:\DEV\cache\tmp -Djava.io.tmpdir=C:\DEV\cache\tmp'

Set-Location (Join-Path $PSScriptRoot '..\app')
$flutter = 'C:\DEV\tools\flutter\default\bin\flutter.bat'
if ($Device) { & $flutter run -d $Device } else { & $flutter run }
