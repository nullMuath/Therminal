# Therminal installer
#
#   irm https://raw.githubusercontent.com/nullMuath/therminal/main/install.ps1 | iex
#
# It copies Therminal to %USERPROFILE%\.therminal and adds the therminal command to your PATH.
# Then it saves a restore point of your current settings. It does not change how your terminal
# looks. That only happens when you apply something. No administrator rights needed.
param([switch]$Quiet, [string]$Source, [switch]$Update)

& {
    param($Quiet, $Source, $ScriptRoot, $Update)
    $ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue'
    $say = { param($t, $c = 'Gray') Write-Host "  $t" -ForegroundColor $c }
    # no answer possible, for example in a script, counts as a no
    $ask = { param($t) if ($Quiet) { $false } else { try { (Read-Host "  $t (y/n)") -match '^y' } catch { $false } } }
    $base = if ($env:THERMINAL_INSTALL_DIR) { $env:THERMINAL_INSTALL_DIR } else { Join-Path $env:USERPROFILE '.therminal' }
    $app = Join-Path $base 'app'; $bin = Join-Path $base 'bin'; $tmp = $null

    Write-Host ''
    Write-Host '  Therminal' -ForegroundColor White
    try {
        if ($env:OS -ne 'Windows_NT') { throw 'Therminal only works on Windows.' }

        # 1. files: from a folder next to this script, or from GitHub
        $from = if ($Source) { $Source } elseif ($ScriptRoot -and (Test-Path -LiteralPath "$ScriptRoot\cli\bin\therminal.ps1")) { "$ScriptRoot\cli" } else { $null }
        if (-not $from) {
            & $say 'Downloading'
            [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
            $tmp = Join-Path ([IO.Path]::GetTempPath()) ('therminal-' + [Guid]::NewGuid().ToString('N'))
            New-Item -ItemType Directory -Path $tmp | Out-Null
            # both files are the same. GitHub counts downloads per file, so this keeps installs and updates apart
            $files = if ($env:THERMINAL_DOWNLOADS) { $env:THERMINAL_DOWNLOADS } else { 'https://github.com/nullMuath/Therminal/releases/latest/download' }
            $zip = "$files/$(if ($Update) { 'therminal-update.zip' } else { 'therminal.zip' })"
            Invoke-WebRequest -Uri $zip -OutFile "$tmp\t.zip" -UseBasicParsing
            Expand-Archive -LiteralPath "$tmp\t.zip" -DestinationPath "$tmp\x"
            $from = Get-ChildItem -LiteralPath "$tmp\x" -Directory | ForEach-Object { "$($_.FullName)\cli" } | Where-Object { Test-Path -LiteralPath "$_\bin\therminal.ps1" } | Select-Object -First 1
            if (-not $from) { throw 'The download is incomplete. Try again in a minute.' }
        }

        # 2. swap the new version in, so a failed copy cannot break a working one
        New-Item -ItemType Directory -Path $base -Force | Out-Null
        $new = "$app.new"; $old = "$app.old"
        foreach ($d in $new, $old) { if (Test-Path -LiteralPath $d) { Remove-Item -LiteralPath $d -Recurse -Force } }
        Copy-Item -LiteralPath $from -Destination $new -Recurse
        if (-not (Test-Path -LiteralPath "$new\lib\apply.ps1")) { throw 'Some files did not copy. Nothing was changed.' }
        Get-ChildItem -LiteralPath $new -Recurse -File | Unblock-File
        if (Test-Path -LiteralPath $app) { Move-Item -LiteralPath $app -Destination $old }
        Move-Item -LiteralPath $new -Destination $app
        if (Test-Path -LiteralPath $old) { Remove-Item -LiteralPath $old -Recurse -Force }

        # 3. the therminal command, for PowerShell and for Command Prompt
        New-Item -ItemType Directory -Path $bin -Force | Out-Null
        [IO.File]::WriteAllText("$bin\therminal.ps1", "& `"`$PSScriptRoot\..\app\bin\therminal.ps1`" @args`r`nexit `$LASTEXITCODE`r`n")
        [IO.File]::WriteAllText("$bin\therminal.cmd", "@call `"%~dp0..\app\bin\therminal.cmd`" %*`r`n")
        if (-not $env:THERMINAL_INSTALL_DIR) {
            $user = [Environment]::GetEnvironmentVariable('Path', 'User')
            $parts = @($user -split ';' | Where-Object { $_ })
            if ($parts -notcontains $bin) { [Environment]::SetEnvironmentVariable('Path', (@($bin) + $parts -join ';'), 'User') }
        }
        $added = ($env:PATH -split ';') -notcontains $bin
        if ($added) { $env:PATH = "$bin;$env:PATH" }
        & $say "Installed in $($base.Replace($env:USERPROFILE, '%USERPROFILE%'))" 'Green'
        if ($added) { & $say 'Added the therminal command to your PATH' 'Green' }

        # a way back, saved before anything can change
        if (-not $env:THERMINAL_INSTALL_DIR -or $env:THERMINAL_TEST_ROOT) {
            & "$bin\therminal.cmd" --save-original
            if ($LASTEXITCODE) { & $say 'The restore point could not be saved now. Therminal tries again before its first change.' 'Yellow' }
        }

        # 4. Windows ships with scripts turned off. Your prompt and startup screen are scripts.
        $policy = Get-ExecutionPolicy
        if ($policy -in 'Restricted', 'AllSigned') {
            Write-Host ''
            & $say 'PowerShell on this PC blocks all scripts, including your own profile.' 'Yellow'
            & $say 'Your prompt, startup screen and suggestions need that changed to RemoteSigned,'
            & $say 'which allows your own scripts and still blocks unsigned downloaded ones.'
            if (& $ask 'Change it for your account?') { Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned -Force; & $say 'Changed.' 'Green'; $policy = 'RemoteSigned' }
            else { & $say 'Left as it is. Colors, window settings and effects still work.' }
        }
        # with scripts blocked, PowerShell would pick therminal.ps1 and refuse it, so leave only the .cmd
        if ($policy -in 'Restricted', 'AllSigned') { Remove-Item -LiteralPath "$bin\therminal.ps1" }

        # 5. optional extras
        if (-not $Quiet) {
            # read as text, because this PC may still block script files
            try {
                . ([scriptblock]::Create([IO.File]::ReadAllText("$app\extras.ps1")))
                Show-Extras $PSVersionTable.PSEdition $ask -Short
            } catch { & $say "The add-ons could not be checked: $($_.Exception.Message) Run 'therminal extras' later." 'Yellow' }
        }

        Write-Host ''
        if (-not $Quiet) {
            & $say 'Ready. Open the studio, make something, and paste the command it gives you:'
            & $say 'therminal studio' 'Cyan'
            & $say 'Or try a theme now, and undo it if you do not like it:'
            & $say "therminal 'Tokyo Night'" 'Cyan'
            & $say 'therminal undo' 'Cyan'
            Write-Host ''
        }
        # the site's address lives in site.txt; without one there is nothing to open
        $site = [regex]::Match([IO.File]::ReadAllText("$app\site.txt"), '(?m)^https://\S+').Value.TrimEnd('/')
        if (-not $Quiet -and $site -and (& $ask 'Open the studio in your browser now?')) { Start-Process "$site/studio" }
    } catch {
        Write-Host "  $($_.Exception.Message)" -ForegroundColor Red
        Write-Host '  Therminal was not installed.' -ForegroundColor Red
    } finally {
        if ($tmp -and (Test-Path -LiteralPath $tmp)) { Remove-Item -LiteralPath $tmp -Recurse -Force }
    }
} $Quiet $Source $PSScriptRoot $Update
