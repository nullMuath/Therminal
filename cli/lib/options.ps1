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
    Suggestions = 'one off inline list'; Shortcuts = 'switch'; WindowKeys = 'keys'; CommandsB64 = 'b64'
    PromptParts = 'list text path git time took symbol'; PromptShape = 'one plain square round angle blocks powerline pills'; PromptGap = 'text 3'
    PathStyle = 'one full home short folder'; PathWhen = 'one change always'; PathBefore = 'text 12'; PathAfter = 'text 12'; PathFill = 'text 2'
    LinesAbove = 'int 0 5'; LinesBelow = 'int 0 5'; LinesBefore = 'int 0 5'
    GitMark = 'text 4'; TimeStyle = 'one 24 24s 12 date'; GitColor = 'hex'; TimeColor = 'hex'; ErrorColor = 'hex'
}
# Where each typing option is kept in typing.json. An option that is not there uses its default.
$script:TypingMap = [ordered]@{
    CommandMenu = 'menu', 'one on off'; HistoryMenu = 'history', 'one on off'; MenuPrograms = 'includePrograms', 'one on off'
    MenuRows = 'look.rows', 'int 3 20'; HistoryRows = 'look.historyRows', 'int 3 20'; MenuWidth = 'look.width', 'int 10 60'; MenuTitle = 'look.title', 'text 24'; HistoryTitle = 'look.historyTitle', 'text 24'
    MenuPointer = 'look.pointer', 'text 3'; MenuFrame = 'look.frame', 'one none line box'; MenuNotes = 'look.notes', 'one on off'; MenuCount = 'look.count', 'one on off'; MenuSpace = 'look.space', 'int 0 3'
    HistoryOrder = 'look.order', 'one newest often'; HistoryMax = 'look.max', 'int 20 5000'; HistoryLimit = 'look.limit', 'int 0 5000'; TidyHistory = 'look.tidy', 'one on off'
    MenuKey = 'keys.menu', 'chord bare'; HistoryKey = 'keys.history', 'chord'; AcceptKey = 'keys.accept', 'chord'; ViewKey = 'keys.view', 'chord'; SaveKey = 'keys.save', 'chord'; CompleteKey = 'keys.complete', 'chord'; CompleteStyle = 'look.complete', 'one menu cycle'
    TypeCommand = 'colors.command', 'hex'; TypeOption = 'colors.options', 'hex'; TypeText = 'colors.text', 'hex'; TypeString = 'colors.string', 'hex'; TypeNumber = 'colors.number', 'hex'; TypeVariable = 'colors.variable', 'hex'; TypeComment = 'colors.comment', 'hex'; TypeError = 'colors.error', 'hex'
    HintColor = 'colors.hint', 'hex'; MenuColor = 'colors.accent', 'hex'; PickText = 'colors.selectedText', 'hex'; PickBack = 'colors.selectedBack', 'hex'
}
foreach ($k in $script:TypingMap.Keys) { $script:Options[$k] = $script:TypingMap[$k][1] }
# What a window shortcut may do. The name is what the studio sends, the value is what Windows Terminal reads.
$script:WindowActions = [ordered]@{
    closeTab = 'closeTab'; newTab = 'newTab'; nextTab = 'nextTab'; prevTab = 'prevTab'; toggleFocusMode = 'toggleFocusMode'; toggleFullscreen = 'toggleFullscreen'
    duplicateTab = 'duplicateTab'; renameTab = 'openTabRenamer'; reopenClosed = 'restoreLastClosed'; newWindow = 'newWindow'; tabSearch = 'tabSearch'
    splitRight = @{ action = 'splitPane'; split = 'right' }; splitDown = @{ action = 'splitPane'; split = 'down' }; closePane = 'closePane'; zoomPane = 'togglePaneZoom'
    focusLeft = @{ action = 'moveFocus'; direction = 'left' }; focusRight = @{ action = 'moveFocus'; direction = 'right' }; focusUp = @{ action = 'moveFocus'; direction = 'up' }; focusDown = @{ action = 'moveFocus'; direction = 'down' }
    find = 'find'; commandPalette = 'commandPalette'; openSettings = 'openSettings'; clearScreen = @{ action = 'clearBuffer'; clear = 'all' }; scrollToTop = 'scrollToTop'; scrollToBottom = 'scrollToBottom'
    biggerText = @{ action = 'adjustFontSize'; delta = 1 }; smallerText = @{ action = 'adjustFontSize'; delta = -1 }; resetText = 'resetFontSize'; alwaysOnTop = 'toggleAlwaysOnTop'; quake = 'quakeMode'
}
$script:DefaultKeys = [ordered]@{ closeTab = 'ctrl+w'; newTab = 'ctrl+n'; nextTab = 'ctrl+tab'; prevTab = 'ctrl+shift+tab'; toggleFocusMode = 'alt+shift+f' }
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
        'list' {
            $all = $k[1..($k.Count - 1)]; $list = @($v -split '[,\s]+' | Where-Object { $_ } | ForEach-Object { $_.ToLower() } | Select-Object -Unique)
            if (-not $list.Count -or @($list | Where-Object { $_ -notin $all }).Count) { throw "-$Name takes some of these, separated by commas: $($all -join ', ')." }
            return $list -join ','
        }
        # a key for PSReadLine, like Ctrl+r or F2
        'chord' {
            if ($v -notmatch '^((Ctrl|Alt|Shift)\+){0,3}([a-z0-9]|F([1-9]|1[0-9]|2[0-4])|Tab|Enter|Spacebar|Insert|Delete|Home|End|PageUp|PageDown|LeftArrow|RightArrow|UpArrow|DownArrow|[-/;,.\\''\[\]=`?!:])$') { throw "-$Name needs a key like Ctrl+r or F2, not '$v'." }
            $bare = $v.Length -eq 1
            if ($bare -and ($k.Count -lt 2 -or $v -match '^[a-z0-9]$')) { throw "-$Name cannot be '$v' alone, because you need that key for typing. Try Ctrl+$v or Alt+$v." }
            if ($v -match '^Shift\+.$') { throw "-$Name cannot be '$v', because you need it for typing." }
            if ($v -match '^(Ctrl\+[cm]|Enter)$') { throw "-$Name cannot be $v, because PowerShell needs it." }
            return $v
        }
        # window shortcuts, like 'closeTab=ctrl+w newTab=ctrl+n'
        'keys' {
            $map = [ordered]@{}; $taken = @{}
            foreach ($x in @($v -split '\s+' | Where-Object { $_ })) {
                $do, $key = $x -split '=', 2; $key = "$key".ToLower(); $do = $script:WindowActions.Keys | Where-Object { $_ -ieq $do } | Select-Object -First 1
                if (-not $do) { throw "-$Name does not know what to do for '$x'." }
                if ($key -notmatch '^((ctrl|alt|shift|win)\+){0,4}([a-z0-9]|f([1-9]|1[0-9]|2[0-4])|tab|enter|esc|space|backspace|delete|insert|home|end|pgup|pgdn|up|down|left|right|plus|[-=,./;''\[\]\\`])$' -or $key -notmatch '^(f\d|.*(ctrl|alt|win)\+)') { throw "-$Name needs keys like ctrl+w, not '$key'." }
                if ($taken[$key]) { throw "-$Name uses $key twice." }
                $taken[$key] = $true; $map[$do] = $key
            }
            return $map
        }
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
        if (-not $name) { throw "This Therminal does not know the option -$given. If the command comes from the studio, run 'therminal update' first." }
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
    # PowerShell 7 reads 24s as the number 24, so numbers are taken as they were written.
    if ($Ast -is [Management.Automation.Language.StringConstantExpressionAst]) { return $Ast.Value }
    if ($Ast -is [Management.Automation.Language.ConstantExpressionAst]) { return $Ast.Extent.Text }
    throw "'$($Ast.Extent.Text)' is code, not a value, so nothing was run."
}

# A shared startup screen may only show facts and draw our own picture file.
$script:FastfetchModules = 'title', 'separator', 'break', 'colors', 'custom', 'os', 'host', 'kernel', 'uptime', 'packages', 'shell', 'display', 'wm', 'wmtheme', 'theme', 'icons', 'font', 'cursor', 'terminal', 'terminalfont', 'cpu', 'gpu', 'memory', 'swap', 'disk', 'battery', 'localip', 'media', 'locale',
    'datetime', 'board', 'bios', 'chassis', 'brightness', 'sound', 'bluetooth', 'gamepad', 'keyboard', 'mouse', 'processes', 'cpucache', 'physicaldisk', 'physicalmemory', 'wifi', 'editor', 'vulkan', 'opengl', 'tpm', 'poweradapter', 'terminalsize', 'wallpaper', 'player', 'users', 'version'
function Test-FastfetchConfig([string]$Json) {
    if ($Json -match '\\u00([01][0-9a-fA-F]|7[fF]|[89][0-9a-fA-F])|[\x00-\x08\x0b-\x1f\x7f-\x9f]') { throw 'The startup screen contains control characters, so nothing was changed.' }
    try { $c = $Json | ConvertFrom-Json } catch { throw 'The startup screen is damaged. Copy the command again.' }
    foreach ($p in $c.PSObject.Properties.Name) { if ($p -notin '$schema', 'logo', 'display', 'modules') { throw "The startup screen has a setting Therminal does not allow: $p" } }
    if ($c.logo -and ($c.logo.type -notin 'file', 'none' -or ($c.logo.type -eq 'file' -and $c.logo.source -cne '__THERMINAL_ASCII__'))) { throw 'The startup screen points at a file Therminal did not make, so nothing was changed.' }
    foreach ($m in @($c.modules)) {
        $type = if ($m -is [string]) { $m } else { $m.type }
        if ($type -notin $script:FastfetchModules) { throw "The startup screen uses '$type', which Therminal does not allow in shared builds." }
        if ($m -isnot [string]) { foreach ($p in $m.PSObject.Properties.Name) { 
            if ($p -notin 'type', 'format', 'key', 'symbol', 'compactType', 'string', 'keyColor', 'outputColor', 'paddingLeft') { throw "The startup screen has a setting Therminal does not allow: $p" }
            if ($p -in 'keyColor', 'outputColor' -and "$($m.$p)" -notmatch '^#[0-9a-fA-F]{6}$') { throw "The startup screen has a color Therminal cannot read: $($m.$p)" }
            if ("$($m.$p)".Length -gt 400) { throw 'The startup screen has a line that is too long.' }
        } }
    }
    # Hand back what was checked, not the original text: with a doubled key, Fastfetch would
    # read the first one while the checks above only saw the last.
    return ConvertTo-Json $c -Depth 12
}

# The / menu's commands from the studio. They are text for the menu: picking one types it, and only you press Enter.
function Read-Commands([string]$Json) {
    try { $list = @($Json | ConvertFrom-Json | ForEach-Object { $_ }) } catch { throw 'The command list is damaged. Copy the command again.' }
    if ($list.Count -gt 100) { throw 'The command list is too long. It can have up to 100 commands.' }
    return , @(foreach ($x in $list) {
        foreach ($p in $x.PSObject.Properties) { if ($p.Name -notin 'name', 'note', 'insert', 'needs' -or $p.Value -isnot [string] -or (Test-Control $p.Value)) { throw 'The command list has something Therminal does not allow, so nothing was changed.' } }
        if (-not "$($x.name)".Trim() -or -not "$($x.insert)".Trim() -or $x.name.Length -gt 40 -or "$($x.note)".Length -gt 120 -or $x.insert.Length -gt 1000) { throw 'A command in the list has no name, no text, or is too long.' }
        $new = [ordered]@{ name = $x.name.Trim(); note = "$($x.note)"; insert = $x.insert; from = 'studio' }; if ("$($x.needs)" -match '^[\w.-]{1,40}$') { $new.needs = $x.needs }
        [pscustomobject]$new
    })
}
