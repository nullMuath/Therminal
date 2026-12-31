# Loaded from your PowerShell profile: suggestions, history search, the / menu, saved commands and "ls -Top".
# Settings live in %USERPROFILE%\.therminal\data\typing.json ("therminal commands" opens it).
if ($Host.Name -ne 'ConsoleHost' -or [Console]::IsInputRedirected -or [Console]::IsOutputRedirected) { return }
# this one has to happen in your own session, the rest stays in its own scope
if (Test-Path Alias:ls) { Remove-Item Alias:ls -Force -ErrorAction SilentlyContinue }
& {

$global:TherminalTyping = @{ App = Split-Path -Parent $PSScriptRoot; Data = $(if ($env:THERMINAL_TEST_ROOT) { "$env:THERMINAL_TEST_ROOT\data" } else { Join-Path $env:USERPROFILE '.therminal\data' }); Menu = $null }
$therminalFile = if (Test-Path -LiteralPath "$($TherminalTyping.Data)\typing.json") { "$($TherminalTyping.Data)\typing.json" } else { "$($TherminalTyping.App)\assets\typing.json" }
try { $TherminalTyping.Config = [IO.File]::ReadAllText($therminalFile) | ConvertFrom-Json } catch { Write-Host "Therminal: there is a mistake in $therminalFile, so suggestions are off." -ForegroundColor Yellow; return }

# a setting like look.rows, or its default
function global:Get-TherminalSetting([string]$Path, $Default) {
    $v = $TherminalTyping.Config; foreach ($k in $Path.Split('.')) { if ($null -eq $v) { break }; $v = $v.$k }
    if ($null -eq $v -or ("$v" -eq '' -and $Default -isnot [string])) { return $Default }; return $v
}
# colors you picked come before the ones that follow the theme
function global:Get-TherminalPick([string]$Name) { $v = Get-TherminalSetting "colors.$Name" ''; if ($v) { return $v }; return $TherminalTyping.Config.$Name }

function global:Get-TherminalColor([string]$Hex, [int]$Layer = 38) {
    if ($Hex -notmatch '^#([0-9a-fA-F]{2})([0-9a-fA-F]{2})([0-9a-fA-F]{2})$') { return '' }
    return "$([char]27)[$Layer;2;$([Convert]::ToInt32($Matches[1], 16));$([Convert]::ToInt32($Matches[2], 16));$([Convert]::ToInt32($Matches[3], 16))m"
}

# "ls -Top 20" shows the first 20 items. Everything else is passed on to Get-ChildItem untouched.
function global:ls {
    $top = 0; $pass = @(); $i = 0
    while ($i -lt $args.Count) {
        if ("$($args[$i])" -match '^-Top:?$' -and $i + 1 -lt $args.Count) { $top = [int]$args[$i + 1]; $i += 2 } else { $pass += , $args[$i]; $i++ }
    }
    if ($top -le 0) { Get-ChildItem @pass; return }
    $all = @(Get-ChildItem @pass)
    $all | Select-Object -First $top
    if ($all.Count -gt $top -and $MyInvocation.PipelineLength -eq 1) { $all.Count - $top | ForEach-Object { Write-Host "$(Get-TherminalColor (Get-TherminalPick 'hint'))  and $_ more$([char]27)[0m" } }
}

# Tab completion for the therminal command
Register-ArgumentCompleter -CommandName therminal, therminal.ps1, therminal.cmd -Native -ScriptBlock {
    param($word, $ast, $cursor)
    $parts = @($ast.CommandElements | Select-Object -Skip 1 | ForEach-Object { $_.Extent.Text })
    if ($word -and $parts.Count) { $parts = @($parts | Select-Object -SkipLast 1) }
    $w = "$word".Trim("'", '"')
    $themes = { foreach ($d in "$($TherminalTyping.App)\themes", "$($TherminalTyping.Data)\themes") { if (Test-Path -LiteralPath $d) { [IO.Directory]::GetDirectories($d) | ForEach-Object { "'$([IO.Path]::GetFileName($_).Replace("'", "''"))'" } } } }
    $list = if (-not $parts.Count) { @('studio', 'edit', 'guide', 'list', '--apply', 'undo', 'redo', 'backups', 'restore', 'focus', 'suggestions', 'menu', 'history-search', 'save', 'saved', 'delete', 'add', 'forget', 'commands', 'no-effects', 'reset-prompt', 'shortcuts', 'font', 'extras', 'log', 'update', 'uninstall', 'help') + @(& $themes) }
    elseif ($parts[-1] -eq '-Theme') { & $themes }
    elseif ($parts[0] -eq 'restore') { 'original', '1', '2', '3' }
    elseif ($parts[0] -in 'focus', 'menu', 'history-search') { 'on', 'off' }
    elseif ($parts[0] -in 'delete', 'save') { if (Test-Path -LiteralPath "$($TherminalTyping.Data)\themes") { [IO.Directory]::GetDirectories("$($TherminalTyping.Data)\themes") | ForEach-Object { "'$([IO.Path]::GetFileName($_).Replace("'", "''"))'" } } }
    elseif ($parts[0] -eq 'forget') { @($TherminalTyping.Config.commands) | ForEach-Object { "'$(([string]$_.name).Replace("'", "''"))'" } }
    elseif ($parts[0] -eq 'suggestions') { 'inline', 'list', 'off' }
    elseif ($parts[0] -match '^(--)?apply$|^-') { '-Theme', '-SaveAs', '-WithFastfetch', '-Opacity', '-UseAcrylic', '-NoAcrylic', '-FontFace', '-FontSize', '-FontWeight', '-Padding', '-CursorShape', '-Glow', '-Scanlines', '-Curvature', '-Vignette', '-NoShader', '-PromptMode', '-PromptText', '-PromptSymbol', '-PromptColor', '-Suggestions', '-Shortcuts' }
    $list | Where-Object { $_.Trim("'").StartsWith($w, [StringComparison]::OrdinalIgnoreCase) } | ForEach-Object { [Management.Automation.CompletionResult]::new($_, $_.Trim("'"), 'ParameterValue', $_.Trim("'")) }
}
if (Get-Command yt-dlp -CommandType Application -ErrorAction SilentlyContinue) {
    Register-ArgumentCompleter -CommandName yt-dlp -Native -ScriptBlock {
        param($word)
        # pairs, because -f and -F are different options
        $flags = '-x', 'Audio only', '--audio-format', 'mp3, flac, m4a, opus, wav', '--audio-quality', '0 is best, 10 is worst', '--embed-thumbnail', 'Put the cover in the file', '--add-metadata', 'Write title and artist', '--no-playlist', 'Only this video', '--yes-playlist', 'The whole playlist', '-f', 'Pick a format', '-F', 'List formats', '--merge-output-format', 'mp4, mkv, webm', '-o', 'File name', '-P', 'Folder', '--write-subs', 'Subtitles', '--sub-langs', 'Subtitle languages', '-U', 'Update yt-dlp'
        for ($i = 0; $i -lt $flags.Count; $i += 2) { if ($flags[$i].StartsWith($word, [StringComparison]::Ordinal)) { [Management.Automation.CompletionResult]::new($flags[$i], $flags[$i], 'ParameterName', $flags[$i + 1]) } }
    }
}

# Suggestions need PSReadLine 2.2. Windows PowerShell comes with 2.0, so use a newer one if it is installed.
if ((Get-Module PSReadLine).Version -lt [version]'2.2.0') {
    $newer = Get-Module PSReadLine -ListAvailable | Where-Object { $_.Version -ge [version]'2.2.0' } | Sort-Object Version -Descending | Select-Object -First 1
    if ($newer) { try { Remove-Module PSReadLine -Force -ErrorAction SilentlyContinue; Import-Module $newer.Path -Force } catch { } }
}
if (-not (Get-Module PSReadLine)) { return }
$c = $TherminalTyping.Config
# keys an earlier load in this window took go back to what they were
foreach ($k in @($global:TherminalBound)) { if ($k) { try { if ($k.Length -eq 1) { Set-PSReadLineKeyHandler -Chord $k -Function SelfInsert } else { Remove-PSReadLineKeyHandler -Chord $k } } catch { } } }
$global:TherminalBound = @()
function Set-Key([string]$Chord, $Do, [string]$Name, [string]$About) {
    if (-not $Chord) { return }
    try {
        if ($Do -is [scriptblock]) { Set-PSReadLineKeyHandler -Chord $Chord -ScriptBlock $Do -BriefDescription $Name -Description $About } else { Set-PSReadLineKeyHandler -Chord $Chord -Function $Do }
        $global:TherminalBound += $Chord
    } catch { Write-Host "Therminal: PowerShell does not know the key '$Chord'." -ForegroundColor Yellow }
}
Set-PSReadLineKeyHandler -Chord 'Ctrl+r' -Function ReverseSearchHistory

if ((Get-Module PSReadLine).Version -ge [version]'2.2.0') {
    try {
        if ($c.suggestions -eq 'off') { Set-PSReadLineOption -PredictionSource None } else { Set-PSReadLineOption -PredictionSource History -PredictionViewStyle $(if ($c.suggestions -eq 'list') { 'ListView' } else { 'InlineView' }) }
        $sel = (Get-TherminalColor (Get-TherminalPick 'selectedBack') 48) + (Get-TherminalColor (Get-TherminalPick 'selectedText')); $colors = @{}
        if (Get-TherminalPick 'hint') { $colors.InlinePrediction = Get-TherminalColor (Get-TherminalPick 'hint') }
        if (Get-TherminalPick 'accent') { $colors.ListPrediction = Get-TherminalColor (Get-TherminalPick 'accent') }
        if ($sel) { $colors.ListPredictionSelected = $sel }
        if ($colors.Count) { Set-PSReadLineOption -Colors $colors }
        Set-Key (Get-TherminalSetting 'keys.view' 'F2') 'SwitchPredictionView'
        $accept = Get-TherminalSetting 'keys.accept' 'RightArrow'
        if ($accept -ne 'RightArrow') { Set-Key $accept 'AcceptSuggestion' }
    } catch { }
}
# What you type, by kind. Options and operators are dark gray by default, too dark on many themes
$paint = @{}
foreach ($x in @('command', 'Command'), @('options', 'Parameter'), @('options', 'Operator'), @('text', 'Default'), @('text', 'Member'), @('string', 'String'), @('number', 'Number'), @('variable', 'Variable'), @('comment', 'Comment'), @('error', 'Error')) {
    $hex = Get-TherminalPick $x[0]; if ($hex) { $paint[$x[1]] = Get-TherminalColor $hex }
}
if ($paint.Count) { Set-PSReadLineOption -Colors $paint }
Set-PSReadLineOption -HistoryNoDuplicates
Set-Key (Get-TherminalSetting 'keys.complete' 'Tab') $(if ((Get-TherminalSetting 'look.complete' 'menu') -eq 'cycle') { 'TabCompleteNext' } else { 'MenuComplete' })
Set-PSReadLineKeyHandler -Key UpArrow -Function HistorySearchBackward
Set-PSReadLineKeyHandler -Key DownArrow -Function HistorySearchForward

# Long commands stay out of your history: studio builds, and anything longer than your own limit.
. "$PSScriptRoot\history.ps1"
$global:TherminalLong = {
    param([string]$Line)
    $limit = Get-TherminalSetting 'look.limit' 0
    if ($limit -gt 0 -and $Line.Length -gt $limit) { return $true }
    return (Get-TherminalSetting 'look.tidy' $true) -and (Test-TherminalLong $Line)
}
# PowerShell reads the history file right before the first prompt, so clean that first
if (Get-TherminalSetting 'look.tidy' $true) { Clear-TherminalFile (Get-PSReadLineOption).HistorySavePath }
# It also picks up commands from your other windows, without asking the handler below. So look again once after
# this window opens, and once after every command.
function global:Watch-TherminalHistory {
    if ($global:TherminalWatch) { return }; $global:TherminalWatch = $true
    $null = Register-EngineEvent -SourceIdentifier PowerShell.OnIdle -MaxTriggerCount 1 -SupportEvent -Action { $global:TherminalWatch = $false; Clear-TherminalMemory $global:TherminalLong }
}
$global:TherminalWatch = $false
Get-EventSubscriber -Force | Where-Object { $_.SourceIdentifier -eq 'PowerShell.OnIdle' -and "$($_.Action.Command)" -match 'TherminalLong' } | Unregister-Event -Force -ErrorAction SilentlyContinue
Watch-TherminalHistory
if (-not $global:TherminalHistoryHandler) { $global:TherminalHistoryHandler = @{ Was = (Get-PSReadLineOption).AddToHistoryHandler } }
Set-PSReadLineOption -AddToHistoryHandler {
    param([string]$Line)
    Watch-TherminalHistory
    if (& $global:TherminalLong $Line) { return [Microsoft.PowerShell.AddToHistoryOption]::SkipAdding }
    if ($global:TherminalHistoryHandler.Was) { return $global:TherminalHistoryHandler.Was.Invoke($Line) }
    return [Microsoft.PowerShell.AddToHistoryOption]::MemoryAndFile
}

# ---------- menus under the line you type on ----------

# These write through the host: [Console]::Write turns corners and arrows into ? in Windows PowerShell.
# Draws lines below the prompt and leaves the cursor where it was asked to. Frame: none, line or box.
function global:Write-TherminalPanel($At, [object[]]$Lines, [int]$Width, [int]$CursorX) {
    $e = [char]27; $off = "$e[0m"; $edge = Get-TherminalColor (Get-TherminalPick 'hint'); $frame = Get-TherminalSetting 'look.frame' 'none'
    $out = New-Object Text.StringBuilder; [void]$out.Append("$e[$($At.Y);1H$e[J"); $bar = [string][char]0x2500; $inner = $Width
    if ($frame -eq 'box') { [void]$out.Append("$edge$([char]0x256D)$($bar * $inner)$([char]0x256E)$off`r`n") } elseif ($frame -eq 'line') { [void]$out.Append("$edge$($bar * ($inner + 2))$off`r`n") }
    # every line is @(what to print, how many columns that takes)
    $n = 0
    foreach ($l in $Lines) {
        if ($n++) { [void]$out.Append("`r`n") }
        if ($frame -eq 'box') { [void]$out.Append("$edge$([char]0x2502)$off$($l[0])$(' ' * [Math]::Max(0, $inner - $l[1]))$edge$([char]0x2502)$off") } else { [void]$out.Append($l[0]) }
    }
    if ($frame -eq 'box') { [void]$out.Append("`r`n$edge$([char]0x2570)$($bar * $inner)$([char]0x256F)$off") } elseif ($frame -eq 'line') { [void]$out.Append("`r`n$edge$($bar * ($inner + 2))$off") }
    [void]$out.Append("$e[$($At.Y + $At.Row + [int]($frame -ne 'none'));$($CursorX + 1 + [int]($frame -eq 'box'))H")
    $Host.UI.Write($out.ToString())
}
# Makes room first, so nothing scrolls while something is open. Returns where the panel starts.
function global:Open-TherminalPanel([int]$Lines) {
    $e = [char]27; $x = [Console]::CursorLeft; $space = [int](Get-TherminalSetting 'look.space' 1)
    if ((Get-TherminalSetting 'look.frame' 'none') -ne 'none') { $Lines += 2 }
    $up = [Math]::Min([Console]::WindowHeight - 1, $Lines + $space); $Host.UI.Write(("`n" * $up) + "$e[${up}A"); $y = [Console]::CursorTop
    # rows and columns for escape codes start at 1 and count from the top of the window
    return @{ Y = $y - [Console]::WindowTop + 2 + $space; Row = 0; Back = $y - [Console]::WindowTop + 1; X = $x + 1 }
}
function global:Close-TherminalPanel($At) { $e = [char]27; $Host.UI.Write("$e[$($At.Back + 1);1H$e[J$e[$($At.Back);$($At.X)H") }
function global:Get-TherminalFit([string]$Text, [int]$Width) { $Text = $Text -replace '\s+', ' '; if ($Text.Length -gt $Width) { return $Text.Substring(0, [Math]::Max(0, $Width - 3)) + '...' }; return $Text }

# One menu for both history and the command list. $Items: objects with Name, Note and Insert.
# Returns the picked item, or $null. Draws below the line you are typing on and cleans up after itself.
function global:Show-TherminalMenu([object[]]$Items, [string]$Title, [string]$Query, [int]$NameWidth, [int]$Rows, [string]$Same) {
    $off = "$([char]27)[0m"; $accent = Get-TherminalColor (Get-TherminalPick 'accent'); $dim = Get-TherminalColor (Get-TherminalPick 'hint'); $sel = (Get-TherminalColor (Get-TherminalPick 'selectedBack') 48) + (Get-TherminalColor (Get-TherminalPick 'selectedText'))
    $point = [string](Get-TherminalSetting 'look.pointer' ''); $notes = [bool](Get-TherminalSetting 'look.notes' $true); $count = [bool](Get-TherminalSetting 'look.count' $true)
    $Rows = [Math]::Min($Rows, [Math]::Max(3, [Console]::WindowHeight - 6)); $width = [Math]::Max(30, [Console]::WindowWidth - 3); $lead = 2 + [Math]::Max(1, $point.Length)
    if ($NameWidth) { $NameWidth = [Math]::Min($NameWidth, $width - $lead - 8) }
    $at = Open-TherminalPanel ($Rows + 1); $pick = 0; $first = 0; $result = $null
    try {
        while ($true) {
            $q = $Query.Trim()
            $hits = if (-not $q) { @($Items | Where-Object { -not $_.Extra }) } else {
                @($Items | Where-Object { $_.Name.StartsWith($q, [StringComparison]::OrdinalIgnoreCase) }) + @($Items | Where-Object { $_.Name.IndexOf($q, [StringComparison]::OrdinalIgnoreCase) -gt 0 })
            }
            # nothing by name: look in the descriptions
            if (-not $hits.Count) { $hits = @($Items | Where-Object { -not $_.Extra -and "$($_.Note)".IndexOf($q, [StringComparison]::OrdinalIgnoreCase) -ge 0 }) }
            if ($pick -ge $hits.Count) { $pick = [Math]::Max(0, $hits.Count - 1) }
            if ($pick -lt $first) { $first = $pick } elseif ($pick -ge $first + $Rows) { $first = $pick - $Rows + 1 }
            $said = if (-not $hits.Count) { 'nothing matches' } elseif ($count) { "$($pick + 1) of $($hits.Count)" } else { '' }
            $top = Get-TherminalFit "$Title$Query" ($width - 22); $lines = New-Object Collections.Generic.List[object]
            $lines.Add(@("  $accent$top$off  $dim$said$off", ($top.Length + $said.Length + 4)))
            for ($i = $first; $i -lt [Math]::Min($hits.Count, $first + $Rows); $i++) {
                $n = Get-TherminalFit $hits[$i].Name $(if ($NameWidth) { $NameWidth - 1 } else { $width - $lead - 2 }); if ($NameWidth) { $n = $n.PadRight($NameWidth) }
                $note = if ($NameWidth -and $notes) { Get-TherminalFit "$($hits[$i].Note)" ([Math]::Max(6, $width - $NameWidth - $lead - 2)) } else { '' }
                $long = $lead + 1 + $n.Length + $note.Length
                if ($i -eq $pick) { $lines.Add(@("  $sel$($point.PadRight($lead - 2)) $n$note $off", ($long + 1))) } else { $lines.Add(@("$(' ' * ($lead + 1))$n$dim$note$off", $long)) }
            }
            Write-TherminalPanel $at $lines.ToArray() $width (2 + $top.Length)
            $k = [Console]::ReadKey($true)
            if ($k.Key -eq 'Escape' -or $k.KeyChar -eq [char]3) { break }
            elseif ($k.Key -eq 'UpArrow') { if ($hits.Count) { $pick = ($pick - 1 + $hits.Count) % $hits.Count } }
            elseif ($k.Key -eq 'DownArrow') { if ($hits.Count) { $pick = ($pick + 1) % $hits.Count } }
            elseif ($k.Key -eq 'PageUp') { $pick = [Math]::Max(0, $pick - $Rows) }
            elseif ($k.Key -eq 'PageDown') { $pick = [Math]::Max(0, [Math]::Min($hits.Count - 1, $pick + $Rows)) }
            elseif ($k.Key -in 'Enter', 'Tab', 'RightArrow') { if ($hits.Count) { $result = $hits[$pick] }; break }
            elseif ($k.Key -eq 'Backspace') { if (-not $Query) { break }; $Query = $Query.Substring(0, $Query.Length - 1); $pick = 0 }
            # the key that opened the menu, pressed twice, types itself
            elseif ($Same -and "$($k.KeyChar)" -eq $Same -and -not $Query) { $result = [pscustomobject]@{ Insert = $Same; Plain = $true }; break }
            elseif (-not [char]::IsControl($k.KeyChar)) { $Query += $k.KeyChar; $pick = 0 }
        }
    } finally { Close-TherminalPanel $at }
    return $result
}

# ---------- commands with blanks to fill in ----------

# "yt-dlp {url}" has one blank, "{quality=1080|720}" has choices, "{name=me}" has a default.
$global:TherminalBlank = '\{([A-Za-z][\w -]{0,23})(?:=([^{}]*))?\}'
function global:Get-TherminalBlanks([string]$Text) {
    $seen = @{}
    foreach ($m in [regex]::Matches($Text, $global:TherminalBlank)) {
        $n = $m.Groups[1].Value.Trim(); if ($seen[$n]) { continue }; $seen[$n] = $true
        $all = @(if ($m.Groups[2].Success) { $m.Groups[2].Value.Split('|') | ForEach-Object { $_.Trim() } })
        [pscustomobject]@{ Name = $n; Choices = @(if ($all.Count -gt 1) { $all }); Value = $(if ($all.Count) { $all[0] } else { '' }); Fresh = $true }
    }
}
# Puts the values in. A value with spaces or special characters gets quotes, unless the command has them there already.
function global:Join-TherminalBlanks([string]$Text, $Values) {
    $out = New-Object Text.StringBuilder; $at = 0; $in = ''
    foreach ($m in [regex]::Matches($Text, $global:TherminalBlank)) {
        $before = $Text.Substring($at, $m.Index - $at)
        foreach ($ch in $before.ToCharArray()) { if ($in) { if ("$ch" -eq $in) { $in = '' } } elseif ($ch -eq "'" -or $ch -eq '"') { $in = "$ch" } }
        [void]$out.Append($before); $v = [string]$Values[$m.Groups[1].Value.Trim()]
        $v = if ($in -eq "'") { [Management.Automation.Language.CodeGeneration]::EscapeSingleQuotedStringContent($v) } elseif ($in) { $v -replace '([`$"\u201c\u201d\u201e])', '`$1' } elseif ($v -and $v -notmatch '^[\w./\\:~+-][\w./\\:~+=%-]*$') { "'" + [Management.Automation.Language.CodeGeneration]::EscapeSingleQuotedStringContent($v) + "'" } else { $v }
        [void]$out.Append($v); $at = $m.Index + $m.Length
    }
    return $out.Append($Text.Substring($at)).ToString()
}
# Asks for every blank. Returns the finished command, or $null when you press Esc.
function global:Read-TherminalBlanks([string]$Title, [string]$Text, [object[]]$Blanks) {
    $off = "$([char]27)[0m"; $accent = Get-TherminalColor (Get-TherminalPick 'accent'); $dim = Get-TherminalColor (Get-TherminalPick 'hint'); $sel = (Get-TherminalColor (Get-TherminalPick 'selectedBack') 48) + (Get-TherminalColor (Get-TherminalPick 'selectedText'))
    $width = [Math]::Max(30, [Console]::WindowWidth - 3); $names = [Math]::Min(24, ($Blanks | ForEach-Object { $_.Name.Length } | Measure-Object -Maximum).Maximum) + 2; $room = $width - $names - 8
    foreach ($b in $Blanks) {
        # a link you just copied is most likely the one you want
        if (-not $b.Value -and $b.Name -match 'url|link') { try { $clip = "$(Get-Clipboard -Raw -ErrorAction Stop)".Trim(); if ($clip -match '^https?://\S{1,2000}$') { $b.Value = $clip } } catch { } }
    }
    $at = Open-TherminalPanel ($Blanks.Count + 2); $now = 0; $done = $false
    $values = { $h = @{}; foreach ($b in $Blanks) { $h[$b.Name] = $b.Value }; $h }
    try {
        while ($true) {
            if (-not [Console]::KeyAvailable) {
                $lines = New-Object Collections.Generic.List[object]; $help = if ($Blanks[$now].Choices.Count) { 'Up and Down to choose, Enter for next' } elseif ($now -eq $Blanks.Count - 1) { 'Enter to finish, Esc to cancel' } else { 'Enter for next, Esc to cancel' }
                $lines.Add(@("  $accent$(Get-TherminalFit $Title ($width - $help.Length - 6))$off  $dim$help$off", ((Get-TherminalFit $Title ($width - $help.Length - 6)).Length + $help.Length + 4))); $x = 0
                for ($i = 0; $i -lt $Blanks.Count; $i++) {
                    $b = $Blanks[$i]; $v = $b.Value; if ($v.Length -gt $room) { $v = '...' + $v.Substring($v.Length - $room + 3) }
                    $more = if ($b.Choices.Count) { "  $([Math]::Max(0, [array]::IndexOf($b.Choices, $b.Value)) + 1)/$($b.Choices.Count)" } else { '' }
                    $name = (Get-TherminalFit $b.Name ($names - 2)).PadRight($names)
                    if ($i -eq $now) { $x = 4 + $names + $v.Length; $lines.Add(@("    $accent$name$off$(if ($b.Fresh -and $v) { $sel })$v$off$dim$more$off", (4 + $names + $v.Length + $more.Length))) } else { $lines.Add(@("    $dim$name$off$v", (4 + $names + $v.Length))) }
                }
                $all = Get-TherminalFit (Join-TherminalBlanks $Text (& $values)) ($width - 4); $lines.Add(@("  $dim$all$off", ($all.Length + 2)))
                $at.Row = $now + 1; Write-TherminalPanel $at $lines.ToArray() $width $x
            }
            $k = [Console]::ReadKey($true); $b = $Blanks[$now]
            if ($k.Key -eq 'Escape' -or $k.KeyChar -eq [char]3) { break }
            elseif ($k.Key -eq 'Enter' -or ($k.Key -eq 'Tab' -and -not ($k.Modifiers -band [ConsoleModifiers]::Shift))) { if ($now -eq $Blanks.Count - 1) { $done = $true; break }; $now++ }
            elseif ($k.Key -eq 'Tab') { $now = [Math]::Max(0, $now - 1) }
            elseif ($k.Key -in 'UpArrow', 'DownArrow') {
                $step = if ($k.Key -eq 'UpArrow') { -1 } else { 1 }
                if ($b.Choices.Count) { $b.Value = $b.Choices[([array]::IndexOf($b.Choices, $b.Value) + $step + $b.Choices.Count) % $b.Choices.Count]; $b.Fresh = $true } else { $now = [Math]::Max(0, [Math]::Min($Blanks.Count - 1, $now + $step)) }
            }
            elseif ($k.Key -eq 'Backspace') { $b.Value = if ($b.Fresh -or -not $b.Value) { '' } else { $b.Value.Substring(0, $b.Value.Length - 1) }; $b.Fresh = $false }
            elseif ($k.Key -in 'RightArrow', 'End') { $b.Fresh = $false }
            # the first letter you type takes the place of the default
            elseif (-not [char]::IsControl($k.KeyChar)) { if ($b.Fresh) { $b.Value = ''; $b.Fresh = $false }; $b.Value += $k.KeyChar }
        }
    } finally { Close-TherminalPanel $at }
    if ($done) { return Join-TherminalBlanks $Text (& $values) }
}

# The menu may have pushed the screen up, so tell PSReadLine where its line is now.
function global:Reset-TherminalLine([int]$Before) {
    if ([Console]::CursorTop -eq $Before) { return }
    $global:TherminalRedraw = $true
    try { [Microsoft.PowerShell.PSConsoleReadLine]::InvokePrompt($null, [Console]::CursorTop) } finally { $global:TherminalRedraw = $false }
}

if ($c.history -ne $false) { Set-Key (Get-TherminalSetting 'keys.history' 'Ctrl+r') {
    $line = $null; $pos = $null; [Microsoft.PowerShell.PSConsoleReadLine]::GetBufferState([ref]$line, [ref]$pos)
    $file = (Get-PSReadLineOption).HistorySavePath
    if (-not $file -or -not (Test-Path -LiteralPath $file)) { [Microsoft.PowerShell.PSConsoleReadLine]::ReverseSearchHistory(); return }
    $most = Get-TherminalSetting 'look.max' 500; $times = New-Object 'Collections.Generic.Dictionary[string,int]' ([StringComparer]::OrdinalIgnoreCase); $list = New-Object Collections.Generic.List[string]
    $all = @(Get-Content -LiteralPath $file -Tail ([Math]::Max(3000, $most * 4)) -Encoding UTF8); $often = (Get-TherminalSetting 'look.order' 'newest') -eq 'often'
    for ($i = $all.Count - 1; $i -ge 0 -and ($often -or $list.Count -lt $most); $i--) {
        $t = $all[$i].Trim(); if (-not $t -or $t.EndsWith('`')) { continue }
        if ($times.ContainsKey($t)) { $times[$t]++; continue }
        if ($t.Length -gt 160 -and (& $global:TherminalLong $t)) { continue }
        $times[$t] = 1; $list.Add($t)
    }
    # Sort-Object keeps the newest first among equals only in PowerShell 7, so the place in the list counts too
    if ($often) { $n = 0; $list = @($list | ForEach-Object { [pscustomobject]@{ T = $_; C = -$times[$_]; N = $n++ } } | Sort-Object C, N | Select-Object -First $most | ForEach-Object { $_.T }) }
    $items = @($list | ForEach-Object { [pscustomobject]@{ Name = $_; Note = ''; Insert = $_; Extra = $false } })
    $top = [Console]::CursorTop
    $r = Show-TherminalMenu $items (Get-TherminalSetting 'look.historyTitle' 'History: ') $line 0 (Get-TherminalSetting 'look.historyRows' 8)
    Reset-TherminalLine $top
    if ($r) { [Microsoft.PowerShell.PSConsoleReadLine]::Replace(0, $line.Length, $r.Insert) }
} 'TherminalHistory' 'Search your history' }

if ($c.menu -ne $false) {
    $global:TherminalMenuKey = [string](Get-TherminalSetting 'keys.menu' '/')
    Set-Key $global:TherminalMenuKey {
        $line = $null; $pos = $null; [Microsoft.PowerShell.PSConsoleReadLine]::GetBufferState([ref]$line, [ref]$pos)
        $bare = $global:TherminalMenuKey.Length -eq 1
        if ($bare -and $line.Length) { [Microsoft.PowerShell.PSConsoleReadLine]::Insert($global:TherminalMenuKey); return }
        if (-not $TherminalTyping.Menu) {
            $items = New-Object Collections.Generic.List[object]; $seen = New-Object 'Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
            foreach ($x in @($TherminalTyping.Config.commands)) {
                if (-not $x.name -or ($x.needs -and -not (Get-Command $x.needs -ErrorAction SilentlyContinue))) { continue }
                if ($seen.Add([string]$x.name)) { $items.Add([pscustomobject]@{ Name = [string]$x.name; Note = [string]$x.note; Insert = [string]$x.insert; Extra = $false; Own = $true }) }
            }
            # programs on your PATH only show up once you type part of their name
            if ($TherminalTyping.Config.includePrograms -ne $false) {
                foreach ($d in ($env:PATH -split ';' | Where-Object { $_ -and $_ -notmatch '\\Windows(\\|$)' } | Select-Object -Unique)) {
                    try { foreach ($f in [IO.Directory]::EnumerateFiles($d)) { if ([IO.Path]::GetExtension($f) -in '.exe', '.cmd', '.bat', '.ps1') { $n = [IO.Path]::GetFileNameWithoutExtension($f); if ($n.Length -gt 1 -and $seen.Add($n)) { $items.Add([pscustomobject]@{ Name = $n; Note = $d; Insert = "$n "; Extra = $true }) } } } } catch { }
                }
            }
            $TherminalTyping.Menu = $items.ToArray()
        }
        $top = [Console]::CursorTop
        $r = Show-TherminalMenu $TherminalTyping.Menu (Get-TherminalSetting 'look.title' $(if ($bare) { $global:TherminalMenuKey } else { 'Commands: ' })) '' (Get-TherminalSetting 'look.width' 24) (Get-TherminalSetting 'look.rows' 8) $(if ($bare) { $global:TherminalMenuKey })
        $text = if ($r) { $r.Insert }
        if ($r.Own) { $blanks = @(Get-TherminalBlanks $text); if ($blanks.Count) { $text = Read-TherminalBlanks $r.Name $text $blanks } }
        Reset-TherminalLine $top
        if ($text) { [Microsoft.PowerShell.PSConsoleReadLine]::Insert($text) }
    } 'TherminalMenu' 'Command menu'
    # Keeps the line you typed in the menu. Links in it turn into a blank called url.
    Set-Key (Get-TherminalSetting 'keys.save' 'Alt+s') {
        $line = $null; $pos = $null; [Microsoft.PowerShell.PSConsoleReadLine]::GetBufferState([ref]$line, [ref]$pos)
        $line = $line.Trim(); if (-not $line -or $line -match '[\r\n]') { return }
        $n = @{ i = 0 }; $text = [regex]::Replace($line, '(["'']?)https?://[^\s"'']+\1', { param($m) $n.i++; if ($n.i -gt 1) { "{url $($n.i)}" } else { '{url}' } })
        $top = [Console]::CursorTop; $name = $null
        $ask = [pscustomobject]@{ Name = 'name'; Choices = @(); Value = ''; Fresh = $false }
        # the preview under the question shows what will be saved, not what you type
        $got = Read-TherminalBlanks "Save to your menu: $text" '{name}' @($ask); if ($got) { $name = $ask.Value.Trim() }
        if ($name) { try { Save-TherminalCommand $name $text } catch { [Console]::Beep() } }
        Reset-TherminalLine $top
    } 'TherminalSave' 'Save this line to the command menu'
}
function global:Save-TherminalCommand([string]$Name, [string]$Text) {
    $file = "$($TherminalTyping.Data)\typing.json"; $from = if (Test-Path -LiteralPath $file) { $file } else { "$($TherminalTyping.App)\assets\typing.json" }
    $all = [IO.File]::ReadAllText($from) | ConvertFrom-Json; if ($Name.Length -gt 40) { $Name = $Name.Substring(0, 40) }
    $new = [pscustomobject][ordered]@{ name = $Name; note = $(if ($Text.Length -gt 60) { $Text.Substring(0, 57) + '...' } else { $Text }); insert = $Text }
    $all.commands = @($new) + @(@($all.commands) | Where-Object { $_ -and $_.name -ne $Name })
    [void][IO.Directory]::CreateDirectory($TherminalTyping.Data); $tmp = "$file.therminal-tmp"
    [IO.File]::WriteAllText($tmp, (ConvertTo-Json $all -Depth 8), (New-Object Text.UTF8Encoding($false)))
    if (Test-Path -LiteralPath $file) { [IO.File]::Replace($tmp, $file, [NullString]::Value) } else { [IO.File]::Move($tmp, $file) }
    $TherminalTyping.Config = $all; $TherminalTyping.Menu = $null
}
}
