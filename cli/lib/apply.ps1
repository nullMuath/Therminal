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

# The prompt that goes into your profile. __NAMES__ are filled in with checked values.
$script:PromptBody = @'
function global:prompt {
    $ok = $?; $e = [char]27; $off = "$e[0m"
    $text = "$e[__BOLD__38;2;__TEXT_COLOR__m"; $pathColor = "$e[38;2;__PATH_COLOR__m"; $symbolColor = "$e[__BOLD__38;2;__SYMBOL_COLOR__m"
    $gitColor = "$e[38;2;__GIT_COLOR__m"; $timeColor = "$e[38;2;__TIME_COLOR__m"; $errorColor = "$e[__BOLD__38;2;__ERROR_COLOR__m"
    $label = __LABEL__; $symbol = __SYMBOL__; $mode = '__MODE__'; $shape = '__SHAPE__'; $gap = __GAP__
    $full = $ExecutionContext.SessionState.Path.CurrentLocation.ProviderPath
    $short = if ($env:USERPROFILE -and ($full -ieq $env:USERPROFILE -or $full -like "$env:USERPROFILE\*")) { '~' + $full.Substring($env:USERPROFILE.Length) } else { $full }
    $path = switch ('__STYLE__') {
        'folder' { $leaf = if ($short -eq '~') { '~' } else { Split-Path -Leaf $full }; if ($leaf) { $leaf } else { $full } }
        'home' { $short }
        'short' { $x = @($short.Split('\') | Where-Object { $_ }); if ($x.Count -gt 3) { "$($x[0])\$([char]0x2026)\$($x[-1])" } else { $short } }
        default { $full }
    }
    if ($mode -eq 'default') { return "${text}PS $pathColor$path$symbolColor>$off " }

    # one piece of the prompt in the chosen shape: its color, its text, and the color of the piece after it
    $draw = {
        param($c, $t, $next)
        $back = $c.Replace('38;2', '48;2'); $n = [regex]::Match($c, '38;2;(\d+);(\d+);(\d+)').Groups
        $ink = if ([int]$n[1].Value * 0.299 + [int]$n[2].Value * 0.587 + [int]$n[3].Value * 0.114 -gt 140) { '16;17;20' } else { '255;255;255' }; $ink = "$e[38;2;${ink}m"
        switch ($shape) {
            'square' { "${c}[$t]$off" } 'round' { "$c($t)$off" } 'angle' { "$c<$t>$off" } 'blocks' { "$back$ink $t $off" }
            'pills' { "$c$([char]0xE0B6)$back$ink$t$off$c$([char]0xE0B4)$off" }
            'powerline' { "$back$ink $t $off$(if ($next) { $next.Replace('38;2', '48;2') })$c$([char]0xE0B0)$off" }
            default { "$c$t$off" }
        }
    }
    $wide = switch ($shape) { 'plain' { 0 } 'powerline' { 3 } default { 2 } }

    $list = @(foreach ($part in '__PARTS__'.Split(',')) {
        switch ($part) {
            'text' { if ($label) { , @($text, $label) } }
            'path' { if ($mode -in 'custom-folder', 'custom-path') { , @($pathColor, (__BEFORE__ + $path + __AFTER__)) } }
            'git' {
                # read from the .git folder, so it costs nothing. In a worktree .git is a file that says where to look
                $dir = $full; $head = $null
                while ($dir -and -not $head) {
                    $g = [IO.Path]::Combine($dir, '.git')
                    try { if ([IO.File]::Exists($g)) { $g = [IO.Path]::Combine($dir, ([IO.File]::ReadAllText($g) -replace '^gitdir:\s*').Trim()) }; if ([IO.File]::Exists("$g\HEAD")) { $head = [IO.File]::ReadAllText("$g\HEAD").Trim() } } catch { }
                    $dir = [IO.Path]::GetDirectoryName($dir)
                }
                if ($head) { $branch = if ($head -like 'ref: refs/heads/*') { $head.Substring(16) } else { $head.Substring(0, [Math]::Min(7, $head.Length)) }; , @($gitColor, (__MARK__ + ($branch -replace '[\x00-\x1f\x7f-\x9f]'))) }
            }
            'time' { , @($timeColor, (Get-Date).ToString(__CLOCK__, [Globalization.CultureInfo]::InvariantCulture)) }
            'took' {
                $last = Get-History -Count 1
                if ($last) { $s = ($last.EndExecutionTime - $last.StartExecutionTime).TotalSeconds; if ($s -ge 1) { , @($timeColor, $(if ($s -ge 3600) { '{0}h {1}m' -f [Math]::Floor($s / 3600), [Math]::Floor($s % 3600 / 60) } elseif ($s -ge 60) { '{0}m {1}s' -f [Math]::Floor($s / 60), [Math]::Floor($s % 60) } else { '{0}s' -f [Math]::Floor($s) })) } }
            }
            'symbol' { , @($(if ($ok -or -not __SHOW_ERROR__) { $symbolColor } else { $errorColor }), $symbol, $true) }
        }
    })
    $line = ''
    for ($i = 0; $i -lt $list.Count; $i++) {
        $x = $list[$i]; $next = if ($i + 1 -lt $list.Count) { $list[$i + 1] }
        if ($x[2]) { $line += "$($x[0])$($x[1])$off" } else { $line += & $draw $x[0] $x[1] $(if ($next -and -not $next[2]) { $next[0] }) }
        # arrows touch each other, and so do a full path and the symbol after it
        $tight = if ($shape -eq 'powerline') { $next -and -not $next[2] } else { $next -and $next[2] -and $shape -eq 'plain' -and $mode -eq 'custom-path' -and $x[0] -eq $pathColor }
        if ($next -and -not $tight) { $line += $gap }
    }
    $line += ' '
    # a menu that moved the screen asks for the same line again, without what is above it
    if ($global:TherminalRedraw) { return $line }
    $lead = "`n" * __LINES_BEFORE__
    # one empty line between the startup screen and the first prompt
    if ($mode -notlike 'two-line*') { if (-not $global:TherminalStarted) { $global:TherminalStarted = $true; $lead = "`n" * [Math]::Max(1, __LINES_BEFORE__) }; return "$lead$line" }

    # The path goes on its own line, and only when the folder changed or the last one scrolled away.
    $y = 0; $top = 0; $height = 30; $width = 100
    try { $ui = $Host.UI.RawUI; $y = $ui.CursorPosition.Y; $top = $ui.WindowPosition.Y; $height = $ui.WindowSize.Height; if ($ui.WindowSize.Width -ge 20) { $width = $ui.WindowSize.Width } } catch { }
    $row = $global:TherminalPathRow
    if (__ONLY_CHANGED__ -and $global:TherminalPath -ieq $full -and $null -ne $row -and $row -ge $top -and $y -ge $row -and ($y - $row) -lt [Math]::Max(6, $height - 2)) { return "$lead$line" }
    $global:TherminalPath = $full; $global:TherminalPathRow = $y + __LINES_ABOVE__
    $before = __BEFORE__; $after = __AFTER__; $fill = __FILL__; $long = $path.Length + $wide + $before.Length + $after.Length
    $space = [Math]::Max(0, $(if ($mode -eq 'two-line-center') { [Math]::Floor(($width - $long) / 2) } elseif ($mode -eq 'two-line-right') { $width - $long - 2 } else { 0 }))
    $left = ' ' * $space; $right = ''
    if ($fill) {
        if ($space -gt 1) { $left = $pathColor + $fill * ($space - 1) + ' ' }
        $rest = $width - $space - $long - 2; if ($mode -ne 'two-line-right' -and $rest -gt 0) { $right = "$pathColor " + $fill * $rest }
    }
    return ("`n" * __LINES_ABOVE__) + $left + "$pathColor$before" + (& $draw $pathColor $path) + "$pathColor$after$right$off`n" + ("`n" * __LINES_BELOW__) + $line
}
'@
function Get-PromptBody($o, $Scheme) {
    $value = { param($k, $fallback) if ($o.Contains($k)) { $o[$k] } else { $fallback } }
    $color = { param($k, $fallback) (Get-Rgb $(if ($o.Contains($k)) { $o[$k] } elseif ($Scheme.$fallback) { $Scheme.$fallback } else { '#5CE6E6' })) -join ';' }
    $mode = & $value 'PromptMode' 'custom-folder'
    $fill = [ordered]@{
        BOLD = $(if ($o.Contains('PromptNoBold')) { '' } else { '1;' }); MODE = $mode; SHAPE = & $value 'PromptShape' 'plain'; STYLE = & $value 'PathStyle' $(if ($mode -eq 'custom-folder') { 'folder' } else { 'full' })
        TEXT_COLOR = & $color 'PromptColor' 'brightCyan'; PATH_COLOR = & $color 'PathColor' 'brightBlue'; SYMBOL_COLOR = & $color 'SymbolColor' 'brightPurple'
        GIT_COLOR = & $color 'GitColor' 'brightGreen'; TIME_COLOR = & $color 'TimeColor' 'brightYellow'; ERROR_COLOR = & $color 'ErrorColor' 'brightRed'; SHOW_ERROR = $(if ($o.Contains('ErrorColor')) { '$true' } else { '$false' })
        PARTS = & $value 'PromptParts' 'text,path,symbol'; LINES_BEFORE = & $value 'LinesBefore' 0; LINES_ABOVE = & $value 'LinesAbove' 1; LINES_BELOW = & $value 'LinesBelow' 1
        ONLY_CHANGED = $(if ((& $value 'PathWhen' 'change') -eq 'always') { '$false' } else { '$true' }); CLOCK = Get-Quoted $(switch (& $value 'TimeStyle' '24') { '24s' { 'HH:mm:ss' } '12' { 'h:mm tt' } 'date' { 'ddd d MMM HH:mm' } default { 'HH:mm' } })
    }
    # text from the command goes in last and in one go, so it can never be mistaken for a name to fill in
    $texts = @{ LABEL = Get-Quoted (& $value 'PromptText' '').Trim(); SYMBOL = Get-Quoted (& $value 'PromptSymbol' '>'); GAP = Get-Quoted (& $value 'PromptGap' ' '); BEFORE = Get-Quoted (& $value 'PathBefore' ''); AFTER = Get-Quoted (& $value 'PathAfter' ''); FILL = Get-Quoted (& $value 'PathFill' ''); MARK = Get-Quoted (& $value 'GitMark' '') }
    return [regex]::Replace($script:PromptBody, '__([A-Z_]+?)__', { param($m) $k = $m.Groups[1].Value; if ($texts.ContainsKey($k)) { $texts[$k] } else { [string]$fill[$k] } })
}

# A new theme keeps the prompt colors you picked, except the ones nobody could read on the new background.
function Repair-Prompt([string]$Prof, $Scheme) {
    $m = [regex]::Match($Prof, "(?s)$([regex]::Escape($script:Blocks.prompt[0])).*?$([regex]::Escape($script:Blocks.prompt[1]))")
    if (-not $m.Success -or -not $Scheme.background) { return $Prof }
    $new = $m.Value
    foreach ($x in @('text', 'brightCyan'), @('pathColor', 'brightBlue'), @('symbolColor', 'brightPurple'), @('gitColor', 'brightGreen'), @('timeColor', 'brightYellow'), @('errorColor', 'brightRed')) {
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
    foreach ($k in 'output', 'separator') { if ($c.display.color.$k -and (& $faint $c.display.color.$k 2.5)) { Remove-Prop $c.display.color $k; $changed = $true } }
    foreach ($m in @($c.modules)) {
        if ($m -is [string]) { continue }
        foreach ($k in 'keyColor', 'outputColor') { if ($m.$k -and (& $faint $m.$k 2.5)) { Remove-Prop $m $k; $changed = $true } }
        if ($m.type -eq 'custom' -and $m.format -match '^\{#(#[0-9a-fA-F]{6})\}' -and (& $faint $Matches[1] 2.5)) { $m.format = '{#}' + $m.format.Substring($Matches[0].Length); $changed = $true }
    }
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

# Windows Terminal reads the list of fonts once, when it starts. A font that came later gives a warning until it is opened again.
function Get-FontFolders { if ($env:THERMINAL_TEST_ROOT) { return "$env:THERMINAL_TEST_ROOT\fonts" }; return "$env:LOCALAPPDATA\Microsoft\Windows\Fonts", "$env:SystemRoot\Fonts" }
function Get-TerminalStart { return Get-Process WindowsTerminal, WindowsTerminalPreview -ErrorAction SilentlyContinue | ForEach-Object { try { $_.StartTime } catch { } } | Sort-Object | Select-Object -First 1 }
function Test-NewFont([string]$Face) {
    $since = Get-TerminalStart; if (-not $since -or -not $Face) { return $false }
    $files = @(Get-FontFolders | Where-Object { Test-Path -LiteralPath $_ } | ForEach-Object { Get-ChildItem -LiteralPath $_ -File -Filter "$($Face -replace '[\s*?\[\]]', '')-*" -ErrorAction SilentlyContinue })
    return @($files | Where-Object { $_.CreationTime -gt $since }).Count -gt 0
}

function Get-SortedKey($Key) { return (([string]$Key).ToLower().Split('+') | Sort-Object) -join '+' }
# Two commands are the same when they do the same thing, whether written as a word or as an object
function Get-CommandText($Command) {
    if ($Command -is [string]) { return $Command.ToLower() }
    if ($Command -is [Collections.IDictionary]) { $Command = [pscustomobject]$Command }
    if (-not $Command) { return '' }
    return (@($Command.PSObject.Properties | Sort-Object Name | ForEach-Object { "$($_.Name)=$($_.Value)" }) -join ';').ToLower()
}
# $Want: action name -> key. $Was: the ones an earlier build added, which are taken out first.
function Add-Shortcuts($Json, $Want, $Was) {
    # newer versions of Windows Terminal keep keys in a list of their own and point at the action by id
    $byId = @{}; foreach ($x in @($Json.actions)) { if ($x.id) { $byId[$x.id] = $x.command } }
    $text = { param($x) if ($x.command) { Get-CommandText $x.command } elseif ($x.id -and $byId.ContainsKey($x.id)) { Get-CommandText $byId[$x.id] } elseif ($x.id -like 'Terminal.*') { $x.id.Substring(9).ToLower() } else { '' } }
    foreach ($do in @($Was.Keys)) {
        if ($Want[$do] -and (Get-SortedKey $Want[$do]) -eq (Get-SortedKey $Was[$do])) { continue }
        $same = Get-CommandText $script:WindowActions[$do]; $key = Get-SortedKey $Was[$do]
        foreach ($list in 'actions', 'keybindings') {
            if (-not $Json.$list) { continue }
            Set-Prop $Json $list @(@($Json.$list) | Where-Object { $_ -and -not ($_.keys -and @($_.keys).Count -eq 1 -and (Get-SortedKey @($_.keys)[0]) -eq $key -and (& $text $_) -eq $same) })
        }
    }
    $used = @{}
    foreach ($list in $Json.actions, $Json.keybindings) { foreach ($x in @($list)) { if ($x) { foreach ($k in @($x.keys)) { if ($k) { $used[(Get-SortedKey $k)] = $x } } } } }
    $acts = @(@($Json.actions) | Where-Object { $_ }); $kept = @(); $added = [ordered]@{}
    foreach ($do in $Want.Keys) {
        $k = $Want[$do]; $has = $used[(Get-SortedKey $k)]
        if ($has) { if ((& $text $has) -ne (Get-CommandText $script:WindowActions[$do])) { $kept += $k } elseif ($Was[$do]) { $added[$do] = $k }; continue }
        $command = $script:WindowActions[$do]; if ($command -isnot [string]) { $command = [pscustomobject]$command }
        $acts += [pscustomobject]@{ command = $command; keys = $k }; $added[$do] = $k
    }
    Set-Prop $Json 'actions' $acts
    return @{ kept = $kept; added = $added }
}

# "look.rows" in an object: read, write, or with $null take it out
function Get-Deep($Object, [string]$Path) { foreach ($k in $Path.Split('.')) { if ($null -eq $Object) { return $null }; $Object = $Object.$k }; return $Object }
function Set-Deep($Object, [string]$Path, $Value) {
    $k = $Path.Split('.')
    if ($k.Count -eq 2) { if (-not $Object.($k[0])) { if ($null -eq $Value) { return }; Set-Prop $Object $k[0] ([pscustomobject]@{}) }; $Object = $Object.($k[0]) }
    if ($null -eq $Value) { Remove-Prop $Object $k[-1] } else { Set-Prop $Object $k[-1] $Value }
}
# Puts the typing options of a build into typing.json. A whole build from the studio leaves out what is
# at its default, so there everything it does not name goes back to the default.
function Set-TypingOptions($Config, $o, [bool]$Whole) {
    foreach ($k in $script:TypingMap.Keys) {
        $path, $kind = $script:TypingMap[$k]
        if ($o.Contains($k)) { $v = $o[$k]; if ($kind -eq 'one on off') { $v = $v -eq 'on' }; Set-Deep $Config $path $v }
        elseif ($Whole) { if ($path -in 'menu', 'includePrograms') { Set-Prop $Config $path $true } else { Set-Deep $Config $path $null } }
    }
    if (-not $o.Contains('CommandsB64') -and -not $Whole) { return }
    # the studio's list takes the place of its last list and of the ones Therminal came with. Yours stay
    $stock = @((Read-Text "$($script:App)\assets\typing.json" | ConvertFrom-Json).commands)
    $new = if ($o.Contains('CommandsB64')) { Read-Commands $o.CommandsB64 } else { $stock }
    $names = @($new | ForEach-Object { $_.name }); $old = @($stock | ForEach-Object { "$($_.name)|$($_.insert)" })
    $mine = @(@($Config.commands) | Where-Object { $_ -and $_.from -ne 'studio' -and "$($_.name)|$($_.insert)" -notin $old -and $_.name -notin $names })
    Set-Prop $Config 'commands' (@($new) + $mine)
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
        if ($o.FontFace) { if ($script:FontReady -eq $o.FontFace -or (Test-Font $o.FontFace)) { Set-Prop $d.font 'face' $o.FontFace } else { $notes.Add("The font '$($o.FontFace)' is not installed, so your font stays the same. To see the ones Therminal can get: therminal font") } }
    }
    $kept = @()
    $whole = -not @('Theme', 'Suggestions', 'CursorShape', 'Padding', 'WindowTheme' | Where-Object { -not $o.Contains($_) }).Count
    $typing = $null; $typingFile = "$($Paths.data)\typing.json"
    if ((& $has 'Shortcuts', 'WindowKeys') -or ($whole -and (Test-Path -LiteralPath $typingFile))) {
        $typing = Read-Typing $Paths; $was = [ordered]@{}; $want = if ($o.Contains('WindowKeys')) { $o.WindowKeys } elseif ($o.Contains('Shortcuts')) { $script:DefaultKeys } else { @{} }
        foreach ($p in @($typing.windowKeys.PSObject.Properties)) { if ($p -and $script:WindowActions.Contains($p.Name)) { $was[$p.Name] = [string]$p.Value } }
        # keys from before Therminal remembered which ones it added
        if ($o.Contains('WindowKeys') -and -not $typing.windowKeys) { $was = $script:DefaultKeys }
        if ($want.Count -or $was.Count) { $r = Add-Shortcuts $json $want $was; $kept = @($r.kept); Set-Prop $typing 'windowKeys' ([pscustomobject]$r.added); if ($want.Count) { $done.Add('Window shortcuts') } }
    }
    if ($o.Contains('FocusModeOn')) {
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
    if ((Test-Icons $ffText) -and -not (Test-IconFont "$($d.font.face)")) {
        $notes.Add("Your startup screen uses icons, and your terminal's font does not have them. To fix that: therminal font 'JetBrains Mono'")
    }

    # ---- PowerShell profile ----
    $old = Read-Text $Paths.profile; $prof = $old
    if ($o.Contains('NoFastfetchOnStart')) { $prof = Set-Block $prof 'startup' $null }
    if ($o.Contains('FastfetchOnStart')) {
        $rest = Remove-Block $prof 'startup'
        if ($rest -match '(?im)^[^#\r\n]*\bfastfetch\b') { $prof = $rest + "`r`n"; $notes.Add('Your profile already starts fastfetch, so that was left as it is.') } else { $prof = Set-Block $prof 'startup' (Get-StartupBody $Paths) }
    }
    $flags = @(@($script:TypingMap.Keys) + 'CommandsB64' | Where-Object { $o.Contains($_) }); $hadTyping = $prof.Contains($script:Blocks.typing[0])
    if ($flags.Count -or $o.Contains('Suggestions')) {
        if (-not $typing) { $typing = Read-Typing $Paths }
        Set-TypingOptions $typing $o $whole
        if ($o.Contains('Suggestions')) { Set-Prop $typing 'suggestions' $o.Suggestions; $done.Add("Suggestions: $($o.Suggestions)") }
        if ($o.Contains('CommandsB64')) { $done.Add("Commands in the $(if ($typing.keys.menu) { $typing.keys.menu } else { '/' }) menu: $(@($typing.commands).Count)") } elseif ($flags.Count) { $done.Add('Typing') }
        # suggestions, the menu and the history search are separate. The block goes when all three are off
        $menus = $typing.menu -ne $false -or $typing.history -ne $false
        if ($typing.suggestions -ne 'off' -or ($menus -and ($flags.Count -or $hadTyping))) { $prof = Set-Block $prof 'typing' (Get-TypingBody) } else { $prof = Set-Block $prof 'typing' $null }
    } elseif (-not $typing -and $newScheme -and (Test-Path -LiteralPath $typingFile)) { $typing = Read-Typing $Paths }
    if ($typing) { Set-TypingConfig $typing $scheme }
    if (& $has 'PromptMode', 'PromptText', 'PromptSymbol', 'PromptColor', 'PathColor', 'SymbolColor', 'PromptBold', 'PromptNoBold', 'PromptParts', 'PromptShape', 'PromptGap', 'PathStyle', 'PathWhen', 'PathBefore', 'PathAfter', 'PathFill', 'LinesAbove', 'LinesBelow', 'LinesBefore', 'GitMark', 'TimeStyle', 'GitColor', 'TimeColor', 'ErrorColor') { $prof = Set-Block $prof 'prompt' (Get-PromptBody $o $scheme); $done.Add('Prompt') } elseif ($newScheme) { $prof = Repair-Prompt $prof $scheme }
    # the startup block wraps the prompt, so it has to come after it
    $wrap = [regex]::Match($prof, "(?s)$([regex]::Escape($script:Blocks.startup[0]))\r?\n(.*?)\r?\n$([regex]::Escape($script:Blocks.startup[1]))")
    if ($wrap.Success -and $prof.IndexOf($script:Blocks.prompt[0]) -gt $wrap.Index) { $prof = Set-Block $prof 'startup' $wrap.Groups[1].Value }
    if ($ffFix) { $ffText = $ffFix }
    $profChanged = $prof.Trim() -cne $old.Trim()

    # ---- write ----
    $backup = Save-BeforeChange $Paths $Reason
    try {
        if ($fxText) { Write-Text $fxFile $fxText }
        if ($typing) { Write-Text $typingFile (ConvertTo-Json $typing -Depth 8) }
        if ($artText) { Write-Text $Paths.ascii $artText }
        if ($ffText) { Write-Text $Paths.fastfetch $ffText }
        if ($profChanged) { Save-Profile $Paths $prof }
        Write-Text $Paths.settings $settingsText
        if ($o.Contains('SaveAs')) {
            $dir = "$($Paths.data)\themes\$($o.SaveAs)"; $fx = [ordered]@{}
            foreach ($n in $fxOn + 'GlowRadius', 'ScanlineDensity', 'FxColor') { if ($fxText -and $o.Contains($n)) { $fx[$n] = $o[$n] } }
            Write-Text "$dir\scheme.json" (ConvertTo-Json $scheme)
            Write-Text "$dir\theme.json" (ConvertTo-Json ([ordered]@{ mode = $(if ($json.theme -in 'dark', 'light') { $json.theme } else { 'dark' }); useAcrylic = [bool]$d.useAcrylic; opacity = $(if ($d.opacity) { $d.opacity } else { 100 }); fx = $fx; base = $(if ($theme) { $theme.Name } else { '' }) }))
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
    if ($o.FontFace -and $d.font.face -eq $o.FontFace -and (Test-NewFont $o.FontFace)) {
        Say "The font '$($o.FontFace)' is new, and Windows Terminal only looks for fonts when it starts." 'Yellow'
        Say 'If it warns that it cannot find the font, press OK. Then close every Windows Terminal window and open it again.' 'Yellow'
    }
    return $profChanged
}
