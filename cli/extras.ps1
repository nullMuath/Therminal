# The free add-ons behind the full look: a Nerd Font, Fastfetch and PSReadLine.
# Loaded by "therminal extras" and by the installer. Nothing is installed without a yes.

function Get-FontNames {
    Add-Type -AssemblyName System.Drawing
    $f = New-Object Drawing.Text.InstalledFontCollection
    try { return @($f.Families | ForEach-Object { $_.Name }) } finally { $f.Dispose() }
}
function Get-Extras([string]$Edition) {
    return @(
        [pscustomobject]@{ Key = 'font'; Name = 'JetBrainsMono Nerd Font'; Why = 'the font in the pictures, with icons'
            Have = @(Get-FontNames | Where-Object { $_ -match ' (Nerd Font|NF|NFM|NFP)( |$)' }).Count -gt 0
            By = 'winget install DEVCOM.JetBrainsMonoNerdFont'; Page = 'https://www.nerdfonts.com/font-downloads' }
        [pscustomobject]@{ Key = 'fastfetch'; Name = 'Fastfetch'; Why = 'draws the startup screen'
            Have = [bool](Get-Command fastfetch -ErrorAction SilentlyContinue)
            By = 'winget install Fastfetch-cli.Fastfetch'; Page = 'https://github.com/fastfetch-cli/fastfetch/releases' }
        # PowerShell 7 comes with a new enough one
        [pscustomobject]@{ Key = 'psreadline'; Name = 'PSReadLine 2.2'; Why = 'suggestions while you type'
            Have = $Edition -eq 'Core' -or @(Get-Module PSReadLine -ListAvailable | Where-Object { $_.Version -ge [version]'2.2.0' }).Count -gt 0
            By = 'Install-Module PSReadLine -Scope CurrentUser -Force -SkipPublisherCheck'; Page = '' }
    )
}

function Install-Extra($Extra) {
    Write-Host "  Installing $($Extra.Name)" -ForegroundColor Gray
    if ($Extra.Key -eq 'psreadline') {
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        Install-PackageProvider NuGet -MinimumVersion 2.8.5.201 -Scope CurrentUser -Force | Out-Null
        Install-Module PSReadLine -Scope CurrentUser -Force -SkipPublisherCheck -AllowClobber
        return
    }
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) { throw "winget is not on this PC. Get it from $($Extra.Page)" }
    winget install --id $Extra.By.Split(' ')[-1] -e --source winget --accept-source-agreements --accept-package-agreements | Out-Host
    if ($LASTEXITCODE) { throw "winget could not install it. Try again later, or get it from $($Extra.Page)" }
}

# $Only: one add-on by name. $Short: say nothing when everything is already here.
function Show-Extras([string]$Edition, $Ask, [string]$Only, [switch]$Short) {
    $all = @(Get-Extras $Edition)
    if ($Only) { $all = @($all | Where-Object { $_.Key -eq $Only }); if (-not $all.Count) { throw "Use 'therminal extras', or add one name: font, fastfetch or psreadline." } }
    $missing = @($all | Where-Object { -not $_.Have })
    if ($Short -and -not $missing.Count) { return }

    Write-Host ''
    Write-Host '  Free add-ons for the full look' -ForegroundColor White
    foreach ($x in $all) {
        if ($x.Have) { Write-Host '    ready    ' -ForegroundColor Green -NoNewline } else { Write-Host '    missing  ' -ForegroundColor Yellow -NoNewline }
        Write-Host ('{0,-25}{1}' -f $x.Name, $x.Why) -ForegroundColor Gray
    }
    if (-not $missing.Count) { Write-Host '  You have everything.' -ForegroundColor Green; return }

    $question = if ($missing.Count -eq 1) { "Install $($missing[0].Name) now?" } else { "Install the $($missing.Count) missing ones now?" }
    if (-not (& $Ask $question)) { Write-Host '  Skipped. Colors, window settings and effects work without them. Run therminal extras any time.' -ForegroundColor Gray; return }
    if (@($missing | Where-Object { $_.Key -eq 'font' }).Count) { Write-Host '  Windows may ask for permission to add the font.' -ForegroundColor Gray }
    $good = @()
    foreach ($x in $missing) {
        try { Install-Extra $x; $good += $x.Key; Write-Host "  $($x.Name) is installed." -ForegroundColor Green }
        catch { Write-Host "  $($x.Name): $($_.Exception.Message)" -ForegroundColor Yellow }
    }
    if ($good) { Write-Host '  Close Windows Terminal and open it again, so it can see what is new.' -ForegroundColor Gray }
    if ($good -contains 'font') {
        Write-Host '  Then use the font with this command, or pick it in the studio:' -ForegroundColor Gray
        Write-Host "  therminal --apply -FontFace 'JetBrainsMono Nerd Font Mono'" -ForegroundColor Cyan
    }
}
