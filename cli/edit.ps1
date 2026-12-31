# "therminal edit": reads the look you have right now and opens it in the studio.
# It reads the files themselves, so it is also right after an undo, or after you changed something by hand.
# The result is the same kind of code the studio makes. It goes after the # of the address, which browsers never send to the website.

function ConvertFrom-Quoted([string]$Text) { return [regex]::Replace($Text, "(['\u2018\u2019\u201a\u201b])\1", '$1') }

# The names in the prompt template tell where each value sits in your profile.
function Read-PromptBlock([string]$Block) {
    $found = @{}
    foreach ($line in $script:PromptBody -split '\r?\n') {
        if ($line -cnotmatch '__[A-Z_]+?__') { continue }
        $names = New-Object Collections.Generic.List[string]; $pattern = ''; $at = 0
        foreach ($m in [regex]::Matches($line, '__([A-Z_]+?)__')) {
            $k = $m.Groups[1].Value; $names.Add($k)
            $pattern += [regex]::Escape($line.Substring($at, $m.Index - $at)); $at = $m.Index + $m.Length
            $pattern += $(if ($k -in 'LABEL', 'SYMBOL', 'GAP', 'BEFORE', 'AFTER', 'FILL', 'MARK', 'CLOCK') { "'((?:[^']|'')*)'" } elseif ($k -eq 'BOLD') { '((?:1;)?)' } else { '([\w,;$-]*?)' })
        }
        $m = [regex]::Match($Block, "(?m)^$pattern$([regex]::Escape($line.Substring($at)))\r?$")
        if ($m.Success) { for ($i = 0; $i -lt $names.Count; $i++) { if (-not $found.ContainsKey($names[$i])) { $found[$names[$i]] = $m.Groups[$i + 1].Value } } }
    }
    return $found
}

# Everything you see now, as the options of "therminal --apply". $Notes gets what could not be read.
function Get-NowText($Paths, $Notes) {
    $out = New-Object Collections.Generic.List[string]
    $add = { param($name, $v) if ($null -ne $v -and "$v" -ne '') { try { $v = Read-Value $name $script:Options[$name] ([Convert]::ToString($v, $script:Inv)) } catch { return }; $out.Add("-$name $(Get-Quoted ([Convert]::ToString($v, $script:Inv)))") } }
    $json = Read-Settings $Paths; $d = $json.profiles.defaults; $scheme = Get-NowScheme $json; $name = "$($scheme.name)"
    $base = $name -replace ' \(edited\)$', ''; $own = Get-LookDir $Paths $name
    if (Test-Path -LiteralPath "$own\scheme.json") {
        & $add 'SaveAs' $name
        try { $from = "$((Read-Text "$own\theme.json" | ConvertFrom-Json).base)"; if ($from) { $base = $from } } catch { }
    }
    & $add 'Theme' $base
    foreach ($c in $script:ColorNames) { & $add "$($c.Substring(0, 1).ToUpper())$($c.Substring(1))" $scheme.$c }
    $out.Add($(if ($d.useAcrylic) { '-UseAcrylic' } else { '-NoAcrylic' })); & $add 'Opacity' $(if ($null -ne $d.opacity) { $d.opacity } else { 100 })
    $mode = $json.theme; if ($mode -and $mode -isnot [string]) { $mode = $mode.dark }
    & $add 'WindowTheme' $(if ($mode -eq 'light') { 'light' } else { 'dark' })
    $out.Add($(if ($json.useAcrylicInTabRow) { '-TabAcrylicOn' } else { '-TabAcrylicOff' })); $out.Add($(if ($json.launchMode -in 'focus', 'maximizedFocus') { '-FocusModeOn' } else { '-FocusModeOff' }))
    $out.Add($(if ($d.scrollbarState -eq 'hidden') { '-HideScrollbar' } else { '-ShowScrollbar' }))
    & $add 'CursorShape' $(if ($d.cursorShape) { $d.cursorShape } else { 'bar' }); & $add 'Padding' $(if ("$($d.padding)" -match '^\s*(\d+)') { $Matches[1] } else { 8 })
    $face = if ($d.font.face) { $d.font.face } else { $d.fontFace }; $size = if ($d.font.size) { $d.font.size } elseif ($d.fontSize) { $d.fontSize } else { 12 }
    & $add 'FontFace' $face; & $add 'FontSize' $size; & $add 'FontWeight' $(if ($d.font.weight) { $d.font.weight } else { 'normal' })

    # ---- effects ----
    $fx = "$($Paths.data)\effects.hlsl"; $any = $false
    if ($d.'experimental.pixelShaderPath' -eq $fx -and (Test-Path -LiteralPath $fx)) {
        $text = Read-Text $fx; $read = { param($n) $m = [regex]::Match($text, "(?m)^static const float\s+FX_$n\s*=\s*([\d.]+);"); if ($m.Success) { [double]::Parse($m.Groups[1].Value, $script:Inv) } else { 0 } }
        foreach ($n in 'Glow', 'Scanlines', 'Chromatic', 'Vignette', 'Curvature', 'CyberGrid', 'EdgeGlow', 'ScanBeam', 'Grain', 'Glitch') { $v = & $read $n.ToUpper(); if ($v -gt 0) { & $add $n ($v * 100); $any = $true } }
        if ($any) {
            & $add 'GlowRadius' (& $read 'GLOW_RADIUS'); & $add 'ScanlineDensity' (& $read 'SCANLINE_STEP')
            $m = [regex]::Match($text, 'FX_ACCENT_COLOR\s*=\s*float3\(([\d.]+), ([\d.]+), ([\d.]+)\)')
            if ($m.Success) { & $add 'FxColor' ('#' + ((1..3 | ForEach-Object { ([int][Math]::Round([double]::Parse($m.Groups[$_].Value, $script:Inv) * 255)).ToString('X2') }) -join '')) }
        }
    } elseif ($d.'experimental.pixelShaderPath') { $Notes.Add('Your window effects do not come from Therminal, so the studio shows none.') }
    if (-not $any) { $out.Add('-NoShader') }

    # ---- prompt ----
    $prof = Read-Text $Paths.profile; $block = Get-Block $prof 'prompt'
    if ($block) {
        $p = Read-PromptBlock $block; $q = { param($k) if ($p.ContainsKey($k)) { ConvertFrom-Quoted $p[$k] } }
        $rgb = { param($k) if ("$($p[$k])" -match '^(\d+);(\d+);(\d+)$') { '#' + ((1..3 | ForEach-Object { ([int]$Matches[$_]).ToString('X2') }) -join '') } }
        if ($p.ContainsKey('MODE') -and $p.ContainsKey('LABEL')) {
            & $add 'PromptMode' $p.MODE
            # these may be empty on purpose
            foreach ($x in @('PromptText', 'LABEL'), @('PromptSymbol', 'SYMBOL'), @('PromptGap', 'GAP'), @('PathBefore', 'BEFORE'), @('PathAfter', 'AFTER'), @('PathFill', 'FILL'), @('GitMark', 'MARK')) { if ($p.ContainsKey($x[1])) { $out.Add("-$($x[0]) $(Get-Quoted (& $q $x[1]))") } }
            $out.Add($(if ($p.BOLD) { '-PromptBold' } else { '-PromptNoBold' }))
            foreach ($x in @('PromptColor', 'TEXT_COLOR'), @('PathColor', 'PATH_COLOR'), @('SymbolColor', 'SYMBOL_COLOR'), @('GitColor', 'GIT_COLOR'), @('TimeColor', 'TIME_COLOR')) { & $add $x[0] (& $rgb $x[1]) }
            if ($p.SHOW_ERROR -eq '$true') { & $add 'ErrorColor' (& $rgb 'ERROR_COLOR') }
            & $add 'PromptParts' $p.PARTS; & $add 'PromptShape' $p.SHAPE
            # the studio has a name of its own for "what fits the layout"
            if ($p.STYLE -and $p.STYLE -ne $(if ($p.MODE -eq 'custom-folder') { 'folder' } else { 'full' })) { & $add 'PathStyle' $p.STYLE }
            & $add 'PathWhen' $(if ($p.ONLY_CHANGED -eq '$false') { 'always' } else { 'change' })
            & $add 'LinesAbove' $p.LINES_ABOVE; & $add 'LinesBelow' $p.LINES_BELOW; & $add 'LinesBefore' $p.LINES_BEFORE
            & $add 'TimeStyle' $(switch -CaseSensitive (& $q 'CLOCK') { 'HH:mm:ss' { '24s' } 'h:mm tt' { '12' } 'ddd d MMM HH:mm' { 'date' } default { '24' } })
        } else { $Notes.Add('Your prompt was made by an older Therminal, so the studio shows it as off.') }
    }

    # ---- startup screen ----
    $starts = $null -ne (Get-Block $prof 'startup') -or $prof -match '(?im)^[^#\r\n]*\bfastfetch\b'
    if (Test-Path -LiteralPath $Paths.fastfetch) {
        try {
            $config = ConvertTo-Json (Read-Text $Paths.fastfetch | ConvertFrom-Json) -Depth 12 -Compress; $config = $config.Replace($Paths.ascii.Replace('\', '/'), '__THERMINAL_ASCII__'); $null = Test-FastfetchConfig $config
            $b64 = { param($t) [Convert]::ToBase64String($script:Utf8.GetBytes($t)) }
            $out.Add("-FastfetchB64 $(Get-Quoted (& $b64 $config))")
            if ($config.Contains('__THERMINAL_ASCII__') -and (Test-Path -LiteralPath $Paths.ascii)) { $out.Add("-FastfetchAsciiB64 $(Get-Quoted (& $b64 (Read-Text $Paths.ascii)))") }
            $out.Add($(if ($starts) { '-FastfetchOnStart' } else { '-NoFastfetchOnStart' }))
        } catch { if ($starts) { $Notes.Add('Your startup screen does not come from Therminal. The studio leaves it out, and it stays as it is until you add one there.') } }
    }

    # ---- typing ----
    # window shortcuts belong to Windows Terminal, so they also work with the rest off
    $typing = Read-Typing $Paths
    if (Test-Path -LiteralPath "$($Paths.data)\typing.json") {
        $keys = @($typing.windowKeys.PSObject.Properties | Where-Object { $_ -and $script:WindowActions.Contains($_.Name) } | ForEach-Object { "$($_.Name)=$($_.Value)" })
        if ($keys.Count) { $out.Add("-WindowKeys $(Get-Quoted ($keys -join ' '))") }
    }
    if (Get-Block $prof 'typing') {
        & $add 'Suggestions' $(if ($typing.suggestions) { $typing.suggestions } else { 'inline' })
        foreach ($k in $script:TypingMap.Keys) {
            $path, $kind = $script:TypingMap[$k]; $v = Get-Deep $typing $path; if ($null -eq $v) { continue }
            if ($kind -eq 'one on off') { & $add $k $(if ($v) { 'on' } else { 'off' }) } elseif ($kind -like 'text*') { $out.Add("-$k $(Get-Quoted "$v")") } else { & $add $k $v }
        }
        $say = { param($list) ConvertTo-Json @($list | Where-Object { $_ } | ForEach-Object { $x = [ordered]@{ name = "$($_.name)"; note = "$($_.note)"; insert = "$($_.insert)" }; if ($_.needs) { $x.needs = "$($_.needs)" }; [pscustomobject]$x }) -Compress }
        $mine = & $say $typing.commands; if ($mine -and $mine -cne (& $say (Read-Text "$($script:App)\assets\typing.json" | ConvertFrom-Json).commands)) { $out.Add("-CommandsB64 $(Get-Quoted ([Convert]::ToBase64String($script:Utf8.GetBytes($mine))))") }
    } else { $out.Add('-Suggestions off'); $out.Add('-CommandMenu off'); $out.Add('-HistoryMenu off') }
    return $out -join ' '
}

function ConvertTo-Code([string]$Text) {
    $bytes = $script:Utf8.GetBytes($Text); $to = New-Object IO.MemoryStream; $z = New-Object IO.Compression.DeflateStream($to, [IO.Compression.CompressionMode]::Compress, $true)
    $z.Write($bytes, 0, $bytes.Length); $z.Dispose()
    return 'th1_' + [Convert]::ToBase64String($to.ToArray()).TrimEnd('=').Replace('+', '-').Replace('/', '_')
}

# .html files may belong to an editor, so this asks for the program that opens web links
function Open-InBrowser([string]$Page) {
    try {
        $id = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\Shell\Associations\UrlAssociations\https\UserChoice' -ErrorAction Stop).ProgId
        $line = (Get-ItemProperty "Registry::HKEY_CLASSES_ROOT\$id\shell\open\command" -ErrorAction Stop).'(default)'
        $exe = [Environment]::ExpandEnvironmentVariables($(if ($line -match '^\s*"([^"]+)"') { $Matches[1] } else { ($line -split '\s')[0] }))
        if ($exe -like '*.exe' -and (Test-Path -LiteralPath $exe)) { Start-Process $exe -ArgumentList "`"$(([Uri]$Page).AbsoluteUri)`""; return }
    } catch { }
    Start-Process $Page
}

function Open-Edit($Paths, [string]$Site) {
    $notes = New-Object Collections.Generic.List[string]; $url = "$($Site.TrimEnd('/'))/studio#edit=$(ConvertTo-Code (Get-NowText $Paths $notes))"
    # Windows cuts long addresses short, and a look with a picture is long. A small page of our own sends the browser on.
    $page = "$($Paths.data)\edit.html"
    Write-Text $page "<!doctype html><meta charset=`"utf-8`"><title>Therminal</title><script>location.replace('$url')</script><p>Opening your look in the studio.</p>"
    if (-not $env:THERMINAL_TEST_ROOT) { Open-InBrowser $page }
    Say 'Opened your current look in the studio.' 'Green'; foreach ($n in $notes) { Say $n 'Yellow' }
    Say 'Change what you like, press Copy command, and paste it here.'
}
