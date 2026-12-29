# Reads the options of "therminal --apply".
# Commands come from websites and from other people, so nothing here is ever run as code:
# text is parsed, checked against this list, and turned into plain values.

$script:Options = [ordered]@{
    Theme = 'name'; SaveAs = 'name'; WithFastfetch = 'switch'
    UseAcrylic = 'switch'; NoAcrylic = 'switch'; Opacity = 'int 20 100'; WindowTheme = 'one dark light system'
    TabAcrylicOn = 'switch'; TabAcrylicOff = 'switch'; FocusModeOn = 'switch'; FocusModeOff = 'switch'; HideScrollbar = 'switch'; ShowScrollbar = 'switch'
    CursorShape = 'one filledBox bar underscore emptyBox vintage doubleUnderscore'; FontFace = 'font'; FontSize = 'int 6 36'; Padding = 'int 0 100'
    FontWeight = 'one thin extra-light light semi-light normal medium semi-bold bold extra-bold black extra-black'
    Glow = 'int 0 100'; GlowRadius = 'num 1 6'; Scanlines = 'int 0 100'; ScanlineDensity = 'num 2 6'; Chromatic = 'int 0 100'; Vignette = 'int 0 100'; Curvature = 'int 0 100'
    CyberGrid = 'int 0 100'; EdgeGlow = 'int 0 100'; ScanBeam = 'int 0 100'; Grain = 'int 0 100'; Glitch = 'int 0 100'; FxColor = 'hex'; NoShader = 'switch'
    PromptMode = 'one custom-only custom-folder custom-path two-line-right two-line-center two-line-left default'
    PromptText = 'text 40'; PromptSymbol = 'text 4'; PromptColor = 'hex'; PathColor = 'hex'; SymbolColor = 'hex'; PromptBold = 'switch'; PromptNoBold = 'switch'
    FastfetchB64 = 'b64'; FastfetchAsciiB64 = 'b64'; LogoColors = 'colors'; FastfetchOnStart = 'switch'; NoFastfetchOnStart = 'switch'
    Suggestions = 'one off inline list'; Shortcuts = 'switch'
}
$script:ColorNames = 'background', 'foreground', 'cursorColor', 'selectionBackground', 'black', 'red', 'green', 'yellow', 'blue', 'purple', 'cyan', 'white',
    'brightBlack', 'brightRed', 'brightGreen', 'brightYellow', 'brightBlue', 'brightPurple', 'brightCyan', 'brightWhite'
foreach ($c in $script:ColorNames) { $script:Options[$c.Substring(0, 1).ToUpper() + $c.Substring(1)] = 'hex' }

function Test-Control([string]$Text) { return $Text -match '[\x00-\x1f\x7f-\x9f]' }

function Read-Value([string]$Name, [string]$Kind, $Raw) {
    $v = [string]$Raw; $k = $Kind.Split(' ')
    switch ($k[0]) {
        'name' {
            if (-not $v.Trim() -or $v.Length -gt 60 -or $v -match '[\\/:*?"<>|]' -or $v -match '^\.+$' -or (Test-Control $v)) { throw "-$Name needs a plain name, without \ / : * ? "" < > |" }
            return $v.Trim()
        }
        'font' { if ($v.Length -gt 80 -or (Test-Control $v)) { throw "-$Name does not look like a font name." }; return $v.Trim() }
        'text' { if (Test-Control $v) { throw "-$Name can only contain normal text." }; if ($v.Length -gt [int]$k[1]) { $v = $v.Substring(0, [int]$k[1]) }; return $v }
        'hex' { if ($v -notmatch '^#?[0-9a-fA-F]{6}$') { throw "-$Name needs a color like #5CE6E6, not '$v'." }; return '#' + $v.TrimStart('#').ToUpper() }
        'colors' {
            $list = @($v -split '[,\s]+' | Where-Object { $_ })
            if ($list.Count -lt 1 -or $list.Count -gt 9) { throw "-$Name needs one to nine colors, separated by commas." }
            return , @($list | ForEach-Object { Read-Value $Name 'hex' $_ })
        }
        'one' { foreach ($o in $k[1..($k.Count - 1)]) { if ($o -ieq $v) { return $o } }; throw "-$Name can be: $($k[1..($k.Count - 1)] -join ', ')." }
        'b64' { try { $b = [Convert]::FromBase64String($v) } catch { throw "-$Name is damaged. Copy the command again." }; if ($b.Length -gt 200000) { throw "-$Name is too large." }; return $script:Utf8.GetString($b) }
        default {
            $n = 0.0
            if (-not [double]::TryParse($v, [Globalization.NumberStyles]::Float, $script:Inv, [ref]$n)) { throw "-$Name needs a number, not '$v'." }
            $n = [Math]::Max([double]$k[1], [Math]::Min([double]$k[2], $n))
            if ($k[0] -eq 'int') { return [int][Math]::Round($n) } else { return $n }
        }
    }
}

# $Tokens: a flat list. Flags are strings that start with a dash, values follow them.
# -Typed: the tokens came straight from a command line instead of from Read-CommandText.
function Read-Options([object[]]$Tokens, [switch]$Typed) {
    $out = [ordered]@{}; $i = 0
    while ($i -lt $Tokens.Count) {
        $t = [string]$Tokens[$i]; $i++
        if ($t -notmatch '^-{1,2}([A-Za-z]\w*):?$') { throw "Did not expect '$t' here. Names with spaces need quotes, like -Theme 'Tokyo Night'." }
        $given = $Matches[1]; $name = $script:Options.Keys | Where-Object { $_ -ieq $given } | Select-Object -First 1
        if (-not $name) { throw "Unknown option -$given. Run 'therminal help' to see what exists." }
        $kind = $script:Options[$name]
        if ($kind -eq 'switch') { $out[$name] = $true; continue }
        if ($i -ge $Tokens.Count) { throw "-$name needs a value." }
        $v = $Tokens[$i]; $i++
        # the old Command Prompt does not understand single quotes and splits 'Tokyo Night' in two
        if ($Typed -and $v -is [string] -and $v -match "^'[^']*$") { while ($i -lt $Tokens.Count -and $v -notmatch "'$") { $v = "$v $($Tokens[$i])"; $i++ } }
        if ($Typed -and $v -is [string] -and $v.Length -gt 1 -and $v -match "^'(.*)'$") { $v = $Matches[1] }
        $out[$name] = Read-Value $name $kind $v
    }
    return $out
}

# "th1_..." is the options text, compressed. It is still only text, and goes through Read-CommandText.
function Expand-Code([string]$Code) {
    $b = $Code.Substring(4).Replace('-', '+').Replace('_', '/')
    try {
        $bytes = [Convert]::FromBase64String($b.PadRight($b.Length + (4 - $b.Length % 4) % 4, '='))
        $in = New-Object IO.MemoryStream(, $bytes); $z = New-Object IO.Compression.DeflateStream($in, [IO.Compression.CompressionMode]::Decompress)
        $out = New-Object IO.MemoryStream; $buf = New-Object byte[] 8192
        while (($n = $z.Read($buf, 0, $buf.Length)) -gt 0) { $out.Write($buf, 0, $n); if ($out.Length -gt 1000000) { throw 'too large' } }
        return $script:Utf8.GetString($out.ToArray())
    } catch { throw 'That code is damaged or cut off. Copy the command again from the studio.' }
}

function Read-CommandText([string]$Text) {
    $s = [regex]::Replace($Text.Trim(), '`\r?\n\s*', ' ')
    $s = [regex]::Replace($s, '^(?i)(PS [^>]*>\s*)?therminal(\.cmd|\.ps1)?\s+', '')
    $s = [regex]::Replace($s, '^(?i)(--)?apply\s+', '').Trim()
    if ($s -match '^th1_[\w-]+$') { $s = Expand-Code $s }
    if ($s -notmatch '^-') { throw 'That is not a Therminal command. In the studio, press "Copy command" and try again.' }

    $errs = $null; $toks = $null
    $ast = [Management.Automation.Language.Parser]::ParseInput("x $s", [ref]$toks, [ref]$errs)
    if ($errs) { throw "Could not read that command: $($errs[0].Message)" }
    $st = @($ast.EndBlock.Statements)
    if ($st.Count -ne 1 -or $st[0] -isnot [Management.Automation.Language.PipelineAst] -or $st[0].PipelineElements.Count -ne 1 -or $st[0].PipelineElements[0].Redirections.Count) { throw 'That is more than one command, so nothing was run.' }
    $flat = New-Object Collections.Generic.List[object]
    foreach ($e in @($st[0].PipelineElements[0].CommandElements | Select-Object -Skip 1)) {
        if ($e -is [Management.Automation.Language.CommandParameterAst]) { $flat.Add("-$($e.ParameterName)"); if ($e.Argument) { $flat.Add((Read-Literal $e.Argument)) } } else { $flat.Add((Read-Literal $e)) }
    }
    return Read-Options $flat.ToArray()
}
function Read-Literal($Ast) {
    # ConstantExpressionAst covers numbers and plain strings. Variables and expressions are refused.
    if ($Ast -is [Management.Automation.Language.ConstantExpressionAst]) { return $Ast.Value }
    throw "'$($Ast.Extent.Text)' is code, not a value, so nothing was run."
}

# A shared startup screen may only show facts and draw our own picture file.
$script:FastfetchModules = 'title', 'separator', 'break', 'colors', 'custom', 'os', 'host', 'kernel', 'uptime', 'packages', 'shell', 'display', 'wm', 'wmtheme', 'theme', 'icons', 'font', 'cursor', 'terminal', 'terminalfont', 'cpu', 'gpu', 'memory', 'swap', 'disk', 'battery', 'localip', 'media', 'locale'
function Test-FastfetchConfig([string]$Json) {
    if ($Json -match '\\u00([01][0-9a-fA-F]|7[fF]|[89][0-9a-fA-F])|[\x00-\x08\x0b-\x1f\x7f-\x9f]') { throw 'The startup screen contains control characters, so nothing was changed.' }
    try { $c = $Json | ConvertFrom-Json } catch { throw 'The startup screen is damaged. Copy the command again.' }
    foreach ($p in $c.PSObject.Properties.Name) { if ($p -notin '$schema', 'logo', 'display', 'modules') { throw "The startup screen has a setting Therminal does not allow: $p" } }
    if ($c.logo -and ($c.logo.type -notin 'file', 'none' -or ($c.logo.type -eq 'file' -and $c.logo.source -cne '__THERMINAL_ASCII__'))) { throw 'The startup screen points at a file Therminal did not make, so nothing was changed.' }
    foreach ($m in @($c.modules)) {
        $type = if ($m -is [string]) { $m } else { $m.type }
        if ($type -notin $script:FastfetchModules) { throw "The startup screen uses '$type', which Therminal does not allow in shared builds." }
        if ($m -isnot [string]) { foreach ($p in $m.PSObject.Properties.Name) { if ($p -notin 'type', 'format', 'key', 'symbol', 'compactType') { throw "The startup screen has a setting Therminal does not allow: $p" } } }
    }
    # Hand back what was checked, not the original text: with a doubled key, Fastfetch would
    # read the first one while the checks above only saw the last.
    return ConvertTo-Json $c -Depth 12
}
