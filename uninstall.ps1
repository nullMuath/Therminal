# Same as running "therminal uninstall". Your backups are kept.
$cmd = Join-Path $env:USERPROFILE '.therminal\app\bin\therminal.ps1'
if (Test-Path -LiteralPath $cmd) { & $cmd uninstall } else { Write-Host '  Therminal is not installed.' }
