# Works out every new file first, checks them, takes a backup, and only then writes.

$script:App = Split-Path -Parent $PSScriptRoot
$script:BuiltIn = 'Campbell', 'Campbell Powershell', 'Vintage', 'One Half Dark', 'One Half Light', 'Solarized Dark', 'Solarized Light', 'Tango Dark', 'Tango Light', 'CGA', 'IBM 5153', 'Dark+', 'Ottosson', 'Dimidium'

function Get-Themes($Paths) {
    $list = foreach ($dir in "$($script:App)\themes", "$($Paths.data)\themes") {
        if (Test-Path -LiteralPath $dir) { Get-ChildItem -LiteralPath $dir -Directory | Where-Object { Test-Path -LiteralPath "$($_.FullName)\scheme.json" } | ForEach-Object { [pscustomobject]@{ Name = $_.Name; Dir = $_.FullName; Own = $dir -like "$($Paths.data)*" } } }
    }
    return @($list | Sort-Object Name)
}
function Find-Theme($Paths, [string]$Name) {
    $all = Get-Themes $Paths
    foreach ($t in $all) { if ($t.Name -ieq $Name -and $t.Own) { return $t } }
    foreach ($t in $all) { if ($t.Name -ieq $Name) { return $t } }
    $some = @($all | Where-Object { $_.Name.IndexOf($Name, [StringComparison]::OrdinalIgnoreCase) -ge 0 })
    if ($some.Count -eq 1) { return $some[0] }
    if ($some.Count -gt 1) { throw "'$Name' could be: $(($some | ForEach-Object Name) -join ', '). Use the full name." }
    throw "There is no theme called '$Name'. Run 'therminal list' to see them all."
}

function Read-Settings($Paths) {
    if (-not $Paths.settings) { throw 'Could not find Windows Terminal. If it is installed, open it once so it creates its settings, then try again.' }
    $raw = Read-Text $Paths.settings
    try { $j = if ($raw.Trim()) { ConvertFrom-LooseJson $raw } else { [pscustomobject]@{} } } catch { throw "Windows Terminal's settings have a mistake in them, so nothing was changed: $($_.Exception.Message)  File: $($Paths.settings)" }
    if ($j.profiles -is [array]) { $j.profiles = [pscustomobject]@{ defaults = [pscustomobject]@{}; list = $j.profiles } }
    if (-not $j.profiles) { Set-Prop $j 'profiles' ([pscustomobject]@{ defaults = [pscustomobject]@{}; list = @() }) }
    if (-not $j.profiles.defaults) { Set-Prop $j.profiles 'defaults' ([pscustomobject]@{}) }
    return $j
}

function Set-Scheme($Json, $Scheme) {
    Set-Prop $Json 'schemes' (@(@($Json.schemes) | Where-Object { $_ -and $_.name -ne $Scheme.name }) + @($Scheme))
}

function ConvertTo-SettingsText($Json, $Before) {
    $text = ConvertTo-Json $Json -Depth 40
    $check = $text | ConvertFrom-Json
    if (@($check.profiles.list | Where-Object { $_ }).Count -ne $Before) { throw 'The new settings would lose one of your profiles, so nothing was changed.' }
    return $text
}

function Get-EffectsText($o, [string]$Color) {
    $names = [ordered]@{ Scanlines = 'SCANLINES'; Glow = 'GLOW'; Chromatic = 'CHROMATIC'; Vignette = 'VIGNETTE'; Curvature = 'CURVATURE'; Grain = 'GRAIN'; ScanBeam = 'SCANBEAM'; CyberGrid = 'CYBERGRID'; EdgeGlow = 'EDGEGLOW'; Glitch = 'GLITCH' }
    $text = Read-Text "$($script:App)\shaders\effects.hlsl"
    $put = { param($k, $v) $script:tmpText = $script:tmpText.Replace("__${k}__", ([double]$v).ToString('0.0000', $script:Inv)) }
    $script:tmpText = $text
    foreach ($n in $names.Keys) { & $put $names[$n] $(if ($o.Contains($n)) { $o[$n] / 100 } else { 0 }) }
    & $put 'SCANLINE_STEP' $(if ($o.Contains('ScanlineDensity')) { $o.ScanlineDensity } else { 3 })
    & $put 'GLOW_RADIUS' $(if ($o.Contains('GlowRadius')) { $o.GlowRadius } else { 3 })
    $rgb = Get-Rgb $Color; & $put 'ACCENT_R' ($rgb[0] / 255); & $put 'ACCENT_G' ($rgb[1] / 255); & $put 'ACCENT_B' ($rgb[2] / 255)
    if ($script:tmpText -match '__[A-Z_]+__') { throw 'The effects file is damaged. Reinstall Therminal.' }
    return $script:tmpText
}

function Get-PromptBody($o, $Scheme) {
    $color = { param($k, $fallback) $c = if ($o.Contains($k)) { $o[$k] } elseif ($Scheme.$fallback) { $Scheme.$fallback } else { '#5CE6E6' }; (Get-Rgb $c) -join ';' }
    $bold = if ($o.Contains('PromptNoBold')) { '' } else { '1;' }
    $mode = if ($o.Contains('PromptMode')) { $o.PromptMode } else { 'custom-folder' }
    $label = if ($o.Contains('PromptText')) { $o.PromptText.Trim() } else { '' }
    $symbol = if ($o.Contains('PromptSymbol')) { $o.PromptSymbol } else { '>' }
    # symbols are written as codes, so the profile stays readable in every encoding
    return @"
function global:prompt {
    `$e = [char]27; `$off = "`$e[0m"
    `$text = "`$e[${bold}38;2;$(& $color 'PromptColor' 'brightCyan')m"; `$pathColor = "`$e[38;2;$(& $color 'PathColor' 'brightBlue')m"; `$symbolColor = "`$e[${bold}38;2;$(& $color 'SymbolColor' 'brightPurple')m"
    `$label = $(Get-Quoted $label); `$symbol = $(Get-Quoted $symbol); `$mode = '$mode'
    `$full = `$ExecutionContext.SessionState.Path.CurrentLocation.ProviderPath
    `$leaf = if (`$full -ieq `$env:USERPROFILE) { '~' } else { Split-Path -Leaf `$full }
    if (-not `$leaf) { `$leaf = `$full }
    `$start = if (`$label) { "`$text`$label " } else { '' }
    `$end = "`$symbolColor`$symbol`$off "
    # one empty line between the startup screen and the first prompt
    if (`$mode -notlike 'two-line*' -and -not `$global:TherminalStarted) { `$global:TherminalStarted = `$true; `$start = "`n`$start"; `$text = "`n`$text" }
    if (`$mode -eq 'default') { return "`${text}PS `$pathColor`$full`$symbolColor>`$off " }
    if (`$mode -eq 'custom-only') { return "`$start`$end" }
    if (`$mode -eq 'custom-folder') { return "`$start`$pathColor`$leaf `$end" }
    if (`$mode -eq 'custom-path') { return "`$start`$pathColor`$full`$end" }

    # The path goes on its own line, and only when the folder changed or the last one scrolled away.
    `$y = 0; `$top = 0; `$height = 30; `$width = 100
    try { `$ui = `$Host.UI.RawUI; `$y = `$ui.CursorPosition.Y; `$top = `$ui.WindowPosition.Y; `$height = `$ui.WindowSize.Height; if (`$ui.WindowSize.Width -ge 20) { `$width = `$ui.WindowSize.Width } } catch { }
    `$row = `$global:TherminalPathRow
    if (`$global:TherminalPath -ieq `$full -and `$null -ne `$row -and `$row -ge `$top -and `$y -ge `$row -and (`$y - `$row) -lt [Math]::Max(6, `$height - 2)) { return "`$start`$end" }
    `$global:TherminalPath = `$full; `$global:TherminalPathRow = `$y + 1
    `$space = if (`$mode -eq 'two-line-center') { [Math]::Floor((`$width - `$full.Length) / 2) } elseif (`$mode -eq 'two-line-right') { `$width - `$full.Length - 2 } else { 0 }
    return "`n" + (' ' * [Math]::Max(0, `$space)) + "`$pathColor`$full`$off`n`n`$start`$end"
}
"@
}

# A new theme keeps the prompt colors you picked, except the ones nobody could read on the new background.
function Repair-Prompt([string]$Prof, $Scheme) {
    $m = [regex]::Match($Prof, "(?s)$([regex]::Escape($script:Blocks.prompt[0])).*?$([regex]::Escape($script:Blocks.prompt[1]))")
    if (-not $m.Success -or -not $Scheme.background) { return $Prof }
    $new = $m.Value
    foreach ($x in @('text', 'brightCyan'), @('pathColor', 'brightBlue'), @('symbolColor', 'brightPurple')) {
        $c = [regex]::Match($new, "\`$$($x[0]) = `"\`$e\[(?:1;)?38;2;((\d+);(\d+);(\d+))m`"")
        if (-not $c.Success -or -not $Scheme.($x[1])) { continue }
        $hex = '#' + ((2..4 | ForEach-Object { ([int]$c.Groups[$_].Value).ToString('X2') }) -join '')
        if ((Get-Contrast $hex $Scheme.background) -lt 2.5) { $new = $new.Remove($c.Groups[1].Index, $c.Groups[1].Length).Insert($c.Groups[1].Index, ((Get-Rgb $Scheme.($x[1])) -join ';')) }
    }
    return $Prof.Remove($m.Index, $m.Length).Insert($m.Index, $new)
}
# The same for the startup screen, and only if it is one Therminal made.
function Repair-Fastfetch($Paths, $Scheme, [bool]$Light, $Anchors) {
    if (-not $Scheme.background -or -not (Test-Path -LiteralPath $Paths.fastfetch)) { return $null }
    try { $c = Read-Text $Paths.fastfetch | ConvertFrom-Json } catch { return $null }
    if ($c.logo.source -ne $Paths.ascii.Replace('\', '/')) { return $null }
    $fresh = Get-FastfetchText $Paths $Scheme $Light $Anchors | ConvertFrom-Json; $changed = $false
    $faint = { param($h, $least) $h -match '^#[0-9a-fA-F]{6}$' -and (Get-Contrast $h $Scheme.background) -lt $least }
    if ($c.logo.color -and @($c.logo.color.PSObject.Properties | Where-Object { & $faint $_.Value 1.6 }).Count) { $c.logo.color = $fresh.logo.color; $changed = $true }
    foreach ($k in 'keys', 'title') { if ($c.display.color -and (& $faint $c.display.color.$k 2.5)) { $c.display.color.$k = $fresh.display.color.$k; $changed = $true } }
    if ($changed) { return ConvertTo-Json $c -Depth 12 }
}

# Draws the startup screen, in new tabs and in the window a change was made in
$script:ShowBody = @'
    # with a big font or a narrow window the picture would push the text off the screen, so only the text is shown
    if (& { try {
        $conf = [IO.File]::ReadAllText(__CONFIG__); if ($conf -notmatch '__ART__' -or $conf -match '"position":\s*"top"') { return $false }
        $art = ([IO.File]::ReadAllText(__FILE__) -replace '\$\d', '') -split '\r?\n' | Measure-Object Length -Maximum
        [Console]::WindowWidth -lt $art.Maximum + 42
    } catch { $false } }) { fastfetch --logo none } else { fastfetch }
'@
$script:StartupBody = @'
if ($Host.Name -eq 'ConsoleHost' -and -not [Console]::IsOutputRedirected -and [Environment]::UserInteractive -and (Get-Command fastfetch -CommandType Application -ErrorAction SilentlyContinue)) {
    if ([Console]::CursorTop -le 7) { Clear-Host }
__SHOW__
    # a slow start makes PowerShell print how long your profile took. The first prompt removes that line.
    $global:TherminalPrompt = $function:prompt; $global:TherminalFirst = $true
    function global:prompt {
        if ($global:TherminalFirst) {
            $global:TherminalFirst = $false
            try {
                $from = [Microsoft.PowerShell.ConsoleShell].Assembly; $ui = $Host.UI.RawUI; $y = $ui.CursorPosition.Y - 1
                $name = @($from.GetManifestResourceNames() -like '*ConsoleHostStrings.resources')[0] -replace '\.resources$'
                $said = (New-Object Resources.ResourceManager $name, $from).GetString('SlowProfileLoadingMessage')
                $line = -join ($ui.GetBufferContents((New-Object Management.Automation.Host.Rectangle 0, $y, ($ui.BufferSize.Width - 1), $y)) | ForEach-Object { $_.Character })
                if ($said -and $line.Trim() -match ('^' + [regex]::Escape($said).Replace('\{0}', '\d+') + '$')) { [Console]::Write("$([char]27)[A$([char]27)[2K") }
            } catch { }
            if ("$function:global:prompt" -match 'TherminalFirst') { $function:global:prompt = $global:TherminalPrompt }
        }
        & $global:TherminalPrompt
    }
}
'@
# PowerShell prints "Loading personal and system profiles took ..." under the startup screen when a
# profile needs more than half a second. -NoLogo turns that off before it shows. Profiles that already
# start with options of their own are left alone. There, the startup block removes the line instead.
function Hide-LoadTime($Json, [bool]$Core) {
    foreach ($p in @($Json.profiles.list | Where-Object { $_ })) {
        $cmd = "$($p.commandline)".Trim()
        if ($Core) {
            if (-not $cmd -and $p.source -eq 'Windows.Terminal.PowershellCore' -and $p.name -eq 'PowerShell' -and (Get-Command pwsh.exe -ErrorAction SilentlyContinue)) { $cmd = 'pwsh.exe' }
            if ($cmd -match '^("[^"]*\\pwsh\.exe"|([^"]*\\)?pwsh(\.exe)?)$') { Set-Prop $p 'commandline' "$cmd -NoLogo" }
        } else {
            if (-not $cmd -and -not $p.source -and $p.guid -eq '{61c54bbd-c2c6-5271-96e7-009a87ff44bf}') { $cmd = '%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe' }
            if ($cmd -match '^("[^"]*\\powershell\.exe"|([^"]*\\)?powershell(\.exe)?)$') { Set-Prop $p 'commandline' "$cmd -NoLogo" }
        }
    }
}
function Get-StartupBody($Paths, [switch]$OnlyShow) {
    $body = if ($OnlyShow) { $script:ShowBody } else { $script:StartupBody.Replace('__SHOW__', $script:ShowBody) }
    return $body.Replace('__CONFIG__', (Get-Quoted $Paths.fastfetch)).Replace('__FILE__', (Get-Quoted $Paths.ascii)).Replace('__ART__', [regex]::Escape((Split-Path -Leaf $Paths.ascii)))
}

function Get-FastfetchText($Paths, $Scheme, [bool]$Light, $Anchors) {
    $c = Read-Text "$($script:App)\assets\fastfetch.jsonc" | ConvertFrom-Json
    $a = @($Anchors | Where-Object { $_ }); if (-not $a.Count) { $a = @($Scheme.brightCyan, $Scheme.brightBlue, $Scheme.brightPurple) }
    if ($a.Count -eq 1) { $a = @($a[0], $a[0]) }
    $map = [ordered]@{}
    foreach ($i in 0..8) { $pos = $i / 8 * ($a.Count - 1); $n = [Math]::Min([Math]::Floor($pos), $a.Count - 2); $map["$($i + 1)"] = Get-Mix $a[$n] $a[$n + 1] ($pos - $n) }
    Set-Prop $c.logo 'color' ([pscustomobject]$map)
    Set-Prop $c.display 'color' ([pscustomobject]@{ keys = $(if ($Light) { $Scheme.yellow } else { $Scheme.brightYellow }); title = $(if ($Light) { $Scheme.cyan } else { $Scheme.brightCyan }) })
    return ConvertTo-Json $c -Depth 10
}

# Windows lists Nerd Fonts under a short name (NFM), but Windows Terminal only knows the long one.
function Test-Font([string]$Name) {
    if ($Name -in 'Cascadia Mono', 'Cascadia Code', 'Cascadia Mono PL', 'Cascadia Code PL') { return $true }   # come with Windows Terminal
    Add-Type -AssemblyName System.Drawing
    $f = New-Object Drawing.Text.InstalledFontCollection
    try { $all = @($f.Families | ForEach-Object { $_.Name }) } finally { $f.Dispose() }
    foreach ($n in $Name, ($Name -replace ' Nerd Font Mono$', ' NFM' -replace ' Nerd Font Propo$', ' NFP' -replace ' Nerd Font$', ' NF')) { if ($all -contains $n) { return $true } }
    return $false
}

function Add-Shortcuts($Json) {
    $want = [ordered]@{ 'ctrl+w' = 'closeTab'; 'ctrl+n' = 'newTab'; 'ctrl+tab' = 'nextTab'; 'ctrl+shift+tab' = 'prevTab'; 'alt+shift+f' = 'toggleFocusMode' }
    $sort = { param($k) (([string]$k).ToLower().Split('+') | Sort-Object) -join '+' }
    $used = @{}
    foreach ($list in $Json.actions, $Json.keybindings) { foreach ($x in @($list)) { if ($x) { foreach ($k in @($x.keys)) { if ($k) { $used[(& $sort $k)] = $x } } } } }
    $acts = @(@($Json.actions) | Where-Object { $_ }); $kept = @()
    foreach ($k in $want.Keys) {
        $has = $used[(& $sort $k)]
        if ($has) { $cmd = if ($has.command -is [string]) { $has.command } elseif ($has.command) { $has.command.action } else { $has.id }; if ($cmd -ne $want[$k] -and $cmd -notlike "Terminal.*") { $kept += $k }; continue }
        $acts += [pscustomobject]@{ command = $want[$k]; keys = $k }
    }
    Set-Prop $Json 'actions' $acts
    return $kept
}

function Set-TypingConfig($Config, $Scheme) {
    if (-not $Scheme.foreground) { return }
    Set-Prop $Config 'accent' $Scheme.brightCyan
    Set-Prop $Config 'hint' (Get-Mix $Scheme.foreground $Scheme.background 0.55)
    Set-Prop $Config 'options' (Get-Mix $Scheme.foreground $Scheme.background 0.3)
    Set-Prop $Config 'selectedText' $Scheme.foreground
    Set-Prop $Config 'selectedBack' (Get-Mix $Scheme.background $Scheme.foreground 0.18)
}
function Read-Typing($Paths) {
    $own = "$($Paths.data)\typing.json"
    $file = if (Test-Path -LiteralPath $own) { $own } else { "$($script:App)\assets\typing.json" }
    try { return ConvertFrom-LooseJson (Read-Text $file) } catch { throw "There is a mistake in your command list, so nothing was changed: $own" }
}
function Get-TypingBody { $p = Get-Quoted "$($script:App)\shell\typing.ps1"; return "if (Test-Path -LiteralPath $p) { . $p }" }

function Invoke-Apply($Paths, $o, [string]$Reason) {
    $notes = New-Object Collections.Generic.List[string]; $done = New-Object Collections.Generic.List[string]
    $has = { param([string[]]$n) foreach ($x in $n) { if ($o.Contains($x)) { return $true } }; return $false }

    # ---- Windows Terminal ----
    $json = Read-Settings $Paths; $before = @($json.profiles.list | Where-Object { $_ }).Count; $d = $json.profiles.defaults
    $theme = $null; $info = $null
    if ($o.Contains('Theme')) {
        $theme = Find-Theme $Paths $o.Theme
        $scheme = Read-Text "$($theme.Dir)\scheme.json" | ConvertFrom-Json
        if (Test-Path -LiteralPath "$($theme.Dir)\theme.json") { $info = Read-Text "$($theme.Dir)\theme.json" | ConvertFrom-Json }
    } else {
        $name = if ($d.colorScheme -is [string]) { $d.colorScheme } elseif ($d.colorScheme) { $d.colorScheme.dark } else { 'Campbell' }
        $scheme = @($json.schemes) | Where-Object { $_ -and $_.name -eq $name } | Select-Object -First 1
        if (-not $scheme) { $scheme = Read-Text "$($script:App)\assets\campbell.json" | ConvertFrom-Json }
        $scheme = $scheme | ConvertTo-Json | ConvertFrom-Json
    }
    $colors = @($script:ColorNames | Where-Object { $o.Contains($_) }); $newScheme = $theme -or $colors.Count -or $o.Contains('SaveAs')
    foreach ($c in $colors) { Set-Prop $scheme $c $o[$c] }
    if ($o.Contains('SaveAs')) { $scheme.name = $o.SaveAs } elseif ($colors.Count) { $scheme.name = "$($scheme.name -replace ' \(edited\)$', '') (edited)" }
    if ($scheme.name -in $script:BuiltIn -and -not ($theme -and -not $colors.Count)) { $scheme.name = "$($scheme.name) (edited)" }
    if ($newScheme) {
        Set-Scheme $json $scheme; Set-Prop $d 'colorScheme' $scheme.name; $done.Add("Colors: $($scheme.name)")
        foreach ($p in @($json.profiles.list)) { if ($p -and $p.colorScheme -and -not $p.hidden) { $notes.Add("Your profile '$($p.name)' has its own color scheme and keeps it. Change it under Settings, $($p.name), Appearance.") } }
    }
    if ($info) {
        if (-not (& $has 'WindowTheme')) { Set-Prop $json 'theme' $info.mode }
        if (-not (& $has 'UseAcrylic', 'NoAcrylic')) { Set-Prop $d 'useAcrylic' ([bool]$info.useAcrylic) }
        if (-not (& $has 'Opacity')) { Set-Prop $d 'opacity' ([int]$info.opacity) }
        if ($info.fx -and -not (& $has 'NoShader', 'Glow', 'Scanlines', 'Chromatic', 'Vignette', 'Curvature', 'CyberGrid', 'EdgeGlow', 'ScanBeam', 'Grain', 'Glitch')) {
            foreach ($p in $info.fx.PSObject.Properties) { if ($script:Options.Contains($p.Name)) { $o[$p.Name] = Read-Value $p.Name $script:Options[$p.Name] $p.Value } }
        }
    }
    if ($o.Contains('NoAcrylic')) { Set-Prop $d 'useAcrylic' $false }
    if ($o.Contains('UseAcrylic')) { Set-Prop $d 'useAcrylic' $true }
    if ($o.Contains('Opacity')) { Set-Prop $d 'opacity' $o.Opacity }
    if ($o.Contains('WindowTheme')) { Set-Prop $json 'theme' $o.WindowTheme }
    if ($o.Contains('TabAcrylicOn')) { Set-Prop $json 'useAcrylicInTabRow' $true }
    if ($o.Contains('TabAcrylicOff')) { Set-Prop $json 'useAcrylicInTabRow' $false }
    if ($o.Contains('HideScrollbar')) { Set-Prop $d 'scrollbarState' 'hidden' }
    if ($o.Contains('ShowScrollbar')) { Set-Prop $d 'scrollbarState' 'visible' }
    if ($o.Contains('CursorShape')) { Set-Prop $d 'cursorShape' $o.CursorShape }
    if ($o.Contains('Padding')) { Set-Prop $d 'padding' "$($o.Padding)" }
    if ($o.Contains('FocusModeOn')) { Set-Prop $json 'launchMode' 'focus' }
    if ($o.Contains('FocusModeOff') -and $json.launchMode -in 'focus', 'maximizedFocus') { Set-Prop $json 'launchMode' 'default' }
    if (& $has 'FontFace', 'FontSize', 'FontWeight') {
        if (-not $d.font) { Set-Prop $d 'font' ([pscustomobject]@{}) }
        if ($o.Contains('FontSize')) { Set-Prop $d.font 'size' $o.FontSize }
        if ($o.Contains('FontWeight')) { Set-Prop $d.font 'weight' $o.FontWeight }
        if ($o.FontFace) { if (Test-Font $o.FontFace) { Set-Prop $d.font 'face' $o.FontFace } else { $notes.Add("The font '$($o.FontFace)' is not installed, so your font stays the same. To get the one from the studio: therminal extras font") } }
    }
    $kept = @()
    if ($o.Contains('Shortcuts')) { $kept = @(Add-Shortcuts $json); $done.Add('Window shortcuts') } elseif ($o.Contains('FocusModeOn')) {
        # never hide the title bar without a way to get it back
        $keys = @(@($json.actions) + @($json.keybindings) | Where-Object { $_ -and ($_.command -eq 'toggleFocusMode' -or $_.id -eq 'Terminal.ToggleFocusMode') -and $_.keys })
        if (-not $keys.Count) { Set-Prop $json 'actions' (@(@($json.actions) | Where-Object { $_ }) + @([pscustomobject]@{ command = 'toggleFocusMode'; keys = 'alt+shift+f' })) }
    }
    foreach ($k in $kept) { $notes.Add("$k already does something else in your Windows Terminal, so it was left alone.") }

    $fxOn = @('Glow', 'Scanlines', 'Chromatic', 'Vignette', 'Curvature', 'CyberGrid', 'EdgeGlow', 'ScanBeam', 'Grain', 'Glitch' | Where-Object { $o.Contains($_) -and $o[$_] -gt 0 })
    $fxFile = "$($Paths.data)\effects.hlsl"; $fxText = $null
    if ($fxOn.Count -and -not $o.Contains('NoShader')) {
        $fxText = Get-EffectsText $o $(if ($o.Contains('FxColor')) { $o.FxColor } else { $scheme.brightCyan })
        Set-Prop $d 'experimental.pixelShaderPath' $fxFile; Set-Prop $d 'experimental.retroTerminalEffect' $false; $done.Add("Effects: $(($fxOn | ForEach-Object { ($_ -creplace '(?<!^)([A-Z])', ' $1').ToLower() }) -join ', ')")
    } elseif ($o.Contains('NoShader') -or $fxOn.Count -eq 0 -and (& $has 'Glow', 'Scanlines', 'Chromatic', 'Vignette', 'Curvature', 'CyberGrid', 'EdgeGlow', 'ScanBeam', 'Grain', 'Glitch')) {
        # only take away effects that are ours
        if ($d.'experimental.pixelShaderPath' -like '*therminal*' -or $d.'experimental.pixelShaderPath' -like '*active_fx.hlsl' -or $d.'experimental.pixelShaderPath' -eq $fxFile) { Remove-Prop $d 'experimental.pixelShaderPath' }
        if ($o.Contains('NoShader') -and $d.'experimental.retroTerminalEffect') { Set-Prop $d 'experimental.retroTerminalEffect' $false }
    }
    if ($o.Contains('FastfetchOnStart')) { Hide-LoadTime $json ($Paths.profile -eq $Paths.profile7) }
    $settingsText = ConvertTo-SettingsText $json $before

    # ---- startup screen ----
    $ffText = $null; $artText = $null; $ffFix = $null
    if ($o.Contains('FastfetchB64')) { $ffText = Test-FastfetchConfig $o.FastfetchB64 }
    elseif (& $has 'WithFastfetch', 'LogoColors') { $ffText = Get-FastfetchText $Paths $scheme ($json.theme -eq 'light') $(if ($o.Contains('LogoColors')) { $o.LogoColors } elseif ($info) { $info.logo }) }
    elseif ($newScheme) { $ffFix = Repair-Fastfetch $Paths $scheme ($json.theme -eq 'light') $(if ($info) { $info.logo }) }
    if ($o.Contains('FastfetchAsciiB64')) { $artText = [regex]::Replace($o.FastfetchAsciiB64, '[\x00-\x09\x0b-\x1f\x7f-\x9f]', '') }
    elseif ($ffText -and -not (Test-Path -LiteralPath $Paths.ascii)) { $artText = Read-Text "$($script:App)\assets\ascii.txt" }
    if ($ffText) {
        $ffText = $ffText.Replace('__THERMINAL_ASCII__', $Paths.ascii.Replace('\', '/')); $done.Add('Startup screen')
        if (-not $env:THERMINAL_TEST_ROOT -and -not (Get-Command fastfetch -CommandType Application -ErrorAction SilentlyContinue)) { $notes.Add('Fastfetch is not installed, so the startup screen will not show yet. To get it: therminal extras fastfetch') }
    }

    # icons are special characters that only Nerd Fonts have
    if ($ffText -match '[\ue000-\uf8ff]' -and "$($d.font.face)" -notmatch ' (Nerd Font|NF|NFM|NFP)( |$)') {
        $notes.Add("Your startup screen uses icons, and your terminal's font does not have them. To get one that does: therminal extras font")
        $notes.Add("If you already have it: therminal --apply -FontFace 'JetBrainsMono Nerd Font Mono'")
    }

    # ---- PowerShell profile ----
    $old = Read-Text $Paths.profile; $prof = $old
    if ($o.Contains('NoFastfetchOnStart')) { $prof = Set-Block $prof 'startup' $null }
    if ($o.Contains('FastfetchOnStart')) {
        $rest = Remove-Block $prof 'startup'
        if ($rest -match '(?im)^[^#\r\n]*\bfastfetch\b') { $prof = $rest + "`r`n"; $notes.Add('Your profile already starts fastfetch, so that was left as it is.') } else { $prof = Set-Block $prof 'startup' (Get-StartupBody $Paths) }
    }
    $typing = $null; $typingFile = "$($Paths.data)\typing.json"
    if ($o.Contains('Suggestions')) {
        $typing = Read-Typing $Paths
        if ($o.Suggestions -eq 'off') { $prof = Set-Block $prof 'typing' $null; Set-Prop $typing 'suggestions' 'off'; $done.Add('Suggestions: off') }
        else { Set-Prop $typing 'suggestions' $o.Suggestions; $prof = Set-Block $prof 'typing' (Get-TypingBody); $done.Add("Suggestions: $($o.Suggestions)") }
    } elseif ($newScheme -and (Test-Path -LiteralPath $typingFile)) { $typing = Read-Typing $Paths }
    if ($typing) { Set-TypingConfig $typing $scheme }
    if (& $has 'PromptMode', 'PromptText', 'PromptSymbol', 'PromptColor', 'PathColor', 'SymbolColor', 'PromptBold', 'PromptNoBold') { $prof = Set-Block $prof 'prompt' (Get-PromptBody $o $scheme); $done.Add('Prompt') } elseif ($newScheme) { $prof = Repair-Prompt $prof $scheme }
    # the startup block wraps the prompt, so it has to come after it
    $wrap = [regex]::Match($prof, "(?s)$([regex]::Escape($script:Blocks.startup[0]))\r?\n(.*?)\r?\n$([regex]::Escape($script:Blocks.startup[1]))")
    if ($wrap.Success -and $prof.IndexOf($script:Blocks.prompt[0]) -gt $wrap.Index) { $prof = Set-Block $prof 'startup' $wrap.Groups[1].Value }
    if ($ffFix) { $ffText = $ffFix }
    $profChanged = $prof.Trim() -cne $old.Trim()

    # ---- write ----
    $backup = Save-BeforeChange $Paths $Reason
    try {
        if ($fxText) { Write-Text $fxFile $fxText }
        if ($typing) { Write-Text $typingFile (ConvertTo-Json $typing -Depth 6) }
        if ($artText) { Write-Text $Paths.ascii $artText }
        if ($ffText) { Write-Text $Paths.fastfetch $ffText }
        if ($profChanged) { Save-Profile $Paths $prof }
        Write-Text $Paths.settings $settingsText
        if ($o.Contains('SaveAs')) {
            $dir = "$($Paths.data)\themes\$($o.SaveAs)"; $fx = [ordered]@{}
            foreach ($n in $fxOn + 'GlowRadius', 'ScanlineDensity', 'FxColor') { if ($fxText -and $o.Contains($n)) { $fx[$n] = $o[$n] } }
            Write-Text "$dir\scheme.json" (ConvertTo-Json $scheme)
            Write-Text "$dir\theme.json" (ConvertTo-Json ([ordered]@{ mode = $(if ($json.theme -in 'dark', 'light') { $json.theme } else { 'dark' }); useAcrylic = [bool]$d.useAcrylic; opacity = $(if ($d.opacity) { $d.opacity } else { 100 }); fx = $fx }))
            $done.Add("Saved as '$($o.SaveAs)'. Use it any time with: therminal '$($o.SaveAs)'")
        }
    } catch {
        # a write failed half way: put everything back, drop the backup, and say so
        Restore-Backup $backup; Remove-Item -LiteralPath $backup -Recurse -Force
        throw "$($_.Exception.Message) Everything is as it was."
    }
    Write-Log $Paths $Reason; Update-Window $Paths
    foreach ($x in $done) { Say $x 'Green' }
    if (-not $done.Count) { Say 'Window settings' 'Green' }
    foreach ($x in $notes) { Say $x 'Yellow' }
    return $profChanged
}
