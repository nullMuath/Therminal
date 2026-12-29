# Updating and removing Therminal. Loaded by the therminal command.

function Update-Therminal {
    $url = if ($env:THERMINAL_INSTALL_URL) { $env:THERMINAL_INSTALL_URL } else { 'https://raw.githubusercontent.com/nullMuath/therminal/main/install.ps1' }
    Say "Getting the newest version from $url"
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    $text = Invoke-RestMethod -Uri $url -UseBasicParsing
    & ([scriptblock]::Create($text)) -Quiet
}

function Uninstall-Therminal($Paths, [bool]$Yes) {
    $base = Split-Path -Parent $Paths.data
    Say 'This removes the therminal command, its lines in your PowerShell profile, and its effects.'
    Say 'Your colors and fonts stay as they are now. Your backups stay too.'
    Say "To go back to how everything looked before Therminal, run 'therminal restore original' first."
    if (-not $Yes -and (Read-Host '  Remove Therminal? (y/n)') -notmatch '^y') { Say 'Nothing was removed.'; return }

    Save-BeforeChange $Paths 'Uninstalled Therminal' | Out-Null
    foreach ($file in @($Paths.profile5, $Paths.profile7 | Select-Object -Unique)) {
        $old = Read-Text $file; if (-not $old) { continue }
        $new = $old; foreach ($b in 'prompt', 'startup', 'typing') { $new = Set-Block $new $b $null }
        if ($new.Trim() -cne $old.Trim()) { $p = $Paths.Clone(); $p.profile = $file; Save-Profile $p $new; Say "Cleaned $file" }
    }
    if ($Paths.settings) {
        $json = Read-Settings $Paths; $n = @($json.profiles.list | Where-Object { $_ }).Count
        if ($json.profiles.defaults.'experimental.pixelShaderPath' -eq "$($Paths.data)\effects.hlsl") { Remove-Prop $json.profiles.defaults 'experimental.pixelShaderPath'; Write-Text $Paths.settings (ConvertTo-SettingsText $json $n); Say 'Turned effects off' }
    }
    if (-not $env:THERMINAL_TEST_ROOT) {
        $bin = Join-Path $base 'bin'
        $user = [Environment]::GetEnvironmentVariable('Path', 'User')
        $left = @($user -split ';' | Where-Object { $_ -and $_.TrimEnd('\') -ine $bin }) -join ';'
        if ($left -ne $user) { [Environment]::SetEnvironmentVariable('Path', $left, 'User') }
        # only ever delete the two folders the installer made
        foreach ($d in $bin, (Join-Path $base 'app')) { if (Test-Path -LiteralPath $d) { Remove-Item -LiteralPath $d -Recurse -Force } }
    }
    Say 'Therminal is removed.' 'Green'; Say "Your backups are still in $($Paths.data)"
}
