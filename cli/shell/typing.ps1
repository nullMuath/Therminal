# Loaded from your PowerShell profile: suggestions, history search, the / menu and "ls -Top".
# Settings live in %USERPROFILE%\.therminal\data\typing.json ("therminal commands" opens it).
if ($Host.Name -ne 'ConsoleHost' -or [Console]::IsInputRedirected -or [Console]::IsOutputRedirected) { return }
# this one has to happen in your own session, the rest stays in its own scope
if (Test-Path Alias:ls) { Remove-Item Alias:ls -Force -ErrorAction SilentlyContinue }
& {

$global:TherminalTyping = @{ App = Split-Path -Parent $PSScriptRoot; Data = $(if ($env:THERMINAL_TEST_ROOT) { "$env:THERMINAL_TEST_ROOT\data" } else { Join-Path $env:USERPROFILE '.therminal\data' }); Menu = $null }
$therminalFile = if (Test-Path -LiteralPath "$($TherminalTyping.Data)\typing.json") { "$($TherminalTyping.Data)\typing.json" } else { "$($TherminalTyping.App)\assets\typing.json" }
try { $TherminalTyping.Config = [IO.File]::ReadAllText($therminalFile) | ConvertFrom-Json } catch { Write-Host "Therminal: there is a mistake in $therminalFile, so suggestions are off." -ForegroundColor Yellow; return }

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
    if ($all.Count -gt $top -and $MyInvocation.PipelineLength -eq 1) { $all.Count - $top | ForEach-Object { Write-Host "$(Get-TherminalColor $TherminalTyping.Config.hint)  and $_ more$([char]27)[0m" } }
}

# Tab completion for the therminal command
Register-ArgumentCompleter -CommandName therminal, therminal.ps1, therminal.cmd -Native -ScriptBlock {
    param($word, $ast, $cursor)
    $parts = @($ast.CommandElements | Select-Object -Skip 1 | ForEach-Object { $_.Extent.Text })
    if ($word -and $parts.Count) { $parts = @($parts | Select-Object -SkipLast 1) }
    $w = "$word".Trim("'", '"')
    $themes = { foreach ($d in "$($TherminalTyping.App)\themes", "$($TherminalTyping.Data)\themes") { if (Test-Path -LiteralPath $d) { [IO.Directory]::GetDirectories($d) | ForEach-Object { "'$([IO.Path]::GetFileName($_).Replace("'", "''"))'" } } } }
    $list = if (-not $parts.Count) { @('studio', 'guide', 'list', '--apply', 'undo', 'redo', 'backups', 'restore', 'focus', 'suggestions', 'commands', 'no-effects', 'reset-prompt', 'shortcuts', 'extras', 'log', 'update', 'uninstall', 'help') + @(& $themes) }
    elseif ($parts[-1] -eq '-Theme') { & $themes }
    elseif ($parts[0] -eq 'restore') { 'original', '1', '2', '3' }
    elseif ($parts[0] -eq 'focus') { 'on', 'off' }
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
if ((Get-Module PSReadLine).Version -ge [version]'2.2.0') {
    try {
        Set-PSReadLineOption -PredictionSource History -PredictionViewStyle $(if ($c.suggestions -eq 'list') { 'ListView' } else { 'InlineView' })
        $sel = (Get-TherminalColor $c.selectedBack 48) + (Get-TherminalColor $c.selectedText); $colors = @{}
        if ($c.hint) { $colors.InlinePrediction = Get-TherminalColor $c.hint }
        if ($c.accent) { $colors.ListPrediction = Get-TherminalColor $c.accent }
        if ($sel) { $colors.ListPredictionSelected = $sel }
        if ($colors.Count) { Set-PSReadLineOption -Colors $colors }
        Set-PSReadLineKeyHandler -Key F2 -Function SwitchPredictionView
    } catch { }
}
# command options and operators are dark gray by default, too dark on many themes
if ($c.options) { $soft = Get-TherminalColor $c.options; Set-PSReadLineOption -Colors @{ Parameter = $soft; Operator = $soft } }
Set-PSReadLineOption -HistoryNoDuplicates
Set-PSReadLineKeyHandler -Key Tab -Function MenuComplete
Set-PSReadLineKeyHandler -Key UpArrow -Function HistorySearchBackward
Set-PSReadLineKeyHandler -Key DownArrow -Function HistorySearchForward

# One menu for both history and the / list. $Items: objects with Name, Note and Insert.
# Returns the picked item, or $null. Draws below the line you are typing on and cleans up after itself.
function global:Show-TherminalMenu([object[]]$Items, [string]$Title, [string]$Query, [int]$NameWidth) {
    $e = [char]27; $off = "$e[0m"; $cfg = $TherminalTyping.Config
    $accent = Get-TherminalColor $cfg.accent; $dim = Get-TherminalColor $cfg.hint; $sel = (Get-TherminalColor $cfg.selectedBack 48) + (Get-TherminalColor $cfg.selectedText)
    $rows = [Math]::Min(8, [Math]::Max(3, [Console]::WindowHeight - 5)); $width = [Math]::Max(30, [Console]::WindowWidth - 3)
    $fit = { param([string]$t, [int]$n) $t = $t -replace '\s+', ' '; if ($t.Length -gt $n) { $t.Substring(0, $n - 3) + '...' } else { $t } }
    $x = [Console]::CursorLeft; $up = $rows + 2
    # make room first, so nothing scrolls while the menu is open
    [Console]::Write(("`n" * $up) + "$e[${up}A"); $y = [Console]::CursorTop
    $pick = 0; $first = 0; $result = $null
    try {
        while ($true) {
            $q = $Query.Trim()
            $hits = if (-not $q) { @($Items | Where-Object { -not $_.Extra }) } else {
                @($Items | Where-Object { $_.Name.StartsWith($q, [StringComparison]::OrdinalIgnoreCase) }) + @($Items | Where-Object { $_.Name.IndexOf($q, [StringComparison]::OrdinalIgnoreCase) -gt 0 })
            }
            # nothing by name: look in the descriptions
            if (-not $hits.Count) { $hits = @($Items | Where-Object { -not $_.Extra -and "$($_.Note)".IndexOf($q, [StringComparison]::OrdinalIgnoreCase) -ge 0 }) }
            if ($pick -ge $hits.Count) { $pick = [Math]::Max(0, $hits.Count - 1) }
            if ($pick -lt $first) { $first = $pick } elseif ($pick -ge $first + $rows) { $first = $pick - $rows + 1 }
            $out = New-Object Text.StringBuilder
            [void]$out.Append("$e[$($y + 2);1H$e[J  $accent$(& $fit "$Title$Query" ($width - 4))$off  $dim$(if ($hits.Count) { "$($pick + 1) of $($hits.Count)" } else { 'nothing matches' })$off")
            for ($i = $first; $i -lt [Math]::Min($hits.Count, $first + $rows); $i++) {
                $n = & $fit $hits[$i].Name $(if ($NameWidth) { $NameWidth - 1 } else { $width - 4 }); if ($NameWidth) { $n = $n.PadRight($NameWidth) }
                $note = if ($NameWidth) { & $fit "$($hits[$i].Note)" ([Math]::Max(10, $width - $NameWidth - 4)) } else { '' }
                if ($i -eq $pick) { [void]$out.Append("`r`n  $sel  $n$note $off") } else { [void]$out.Append("`r`n    $n$dim$note$off") }
            }
            [void]$out.Append("$e[$($y + 2);$([Math]::Min($width, 3 + $Title.Length + $Query.Length))H")
            [Console]::Write($out.ToString())
            $k = [Console]::ReadKey($true)
            if ($k.Key -eq 'Escape' -or $k.KeyChar -eq [char]3) { break }
            elseif ($k.Key -eq 'UpArrow') { if ($hits.Count) { $pick = ($pick - 1 + $hits.Count) % $hits.Count } }
            elseif ($k.Key -eq 'DownArrow') { if ($hits.Count) { $pick = ($pick + 1) % $hits.Count } }
            elseif ($k.Key -in 'Enter', 'Tab', 'RightArrow') { if ($hits.Count) { $result = $hits[$pick] }; break }
            elseif ($k.Key -eq 'Backspace') { if (-not $Query) { break }; $Query = $Query.Substring(0, $Query.Length - 1); $pick = 0 }
            elseif ($k.KeyChar -eq '/' -and -not $Query -and $Title -eq '/') { $result = [pscustomobject]@{ Insert = '/' }; break }
            elseif (-not [char]::IsControl($k.KeyChar)) { $Query += $k.KeyChar; $pick = 0 }
        }
    } finally { [Console]::Write("$e[$($y + 2);1H$e[J$e[$($y + 1);$($x + 1)H") }
    return $result
}
# The menu may have pushed the screen up, so tell PSReadLine where its line is now.
function global:Reset-TherminalLine([int]$Before) {
    if ([Console]::CursorTop -ne $Before) { [Microsoft.PowerShell.PSConsoleReadLine]::InvokePrompt($null, [Console]::CursorTop) }
}

Set-PSReadLineKeyHandler -Chord 'Ctrl+r' -BriefDescription TherminalHistory -Description 'Search your history' -ScriptBlock {
    $line = $null; $pos = $null; [Microsoft.PowerShell.PSConsoleReadLine]::GetBufferState([ref]$line, [ref]$pos)
    $file = (Get-PSReadLineOption).HistorySavePath
    if (-not $file -or -not (Test-Path -LiteralPath $file)) { [Microsoft.PowerShell.PSConsoleReadLine]::ReverseSearchHistory(); return }
    $seen = New-Object 'Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase); $items = New-Object Collections.Generic.List[object]
    $all = @(Get-Content -LiteralPath $file -Tail 3000 -Encoding UTF8)
    for ($i = $all.Count - 1; $i -ge 0 -and $items.Count -lt 500; $i--) { $t = $all[$i].Trim(); if ($t -and -not $t.EndsWith('`') -and $seen.Add($t)) { $items.Add([pscustomobject]@{ Name = $t; Note = ''; Insert = $t; Extra = $false }) } }
    $top = [Console]::CursorTop
    $r = Show-TherminalMenu $items.ToArray() 'History: ' $line 0
    Reset-TherminalLine $top
    if ($r) { [Microsoft.PowerShell.PSConsoleReadLine]::Replace(0, $line.Length, $r.Insert) }
}

if ($c.menu -ne $false) {
    Set-PSReadLineKeyHandler -Chord '/' -BriefDescription TherminalMenu -Description 'Command menu on an empty line' -ScriptBlock {
        $line = $null; $pos = $null; [Microsoft.PowerShell.PSConsoleReadLine]::GetBufferState([ref]$line, [ref]$pos)
        if ($line.Length) { [Microsoft.PowerShell.PSConsoleReadLine]::Insert('/'); return }
        if (-not $TherminalTyping.Menu) {
            $items = New-Object Collections.Generic.List[object]; $seen = New-Object 'Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
            foreach ($x in @($TherminalTyping.Config.commands)) {
                if (-not $x.name -or ($x.needs -and -not (Get-Command $x.needs -ErrorAction SilentlyContinue))) { continue }
                if ($seen.Add([string]$x.name)) { $items.Add([pscustomobject]@{ Name = [string]$x.name; Note = [string]$x.note; Insert = [string]$x.insert; Extra = $false }) }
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
        $r = Show-TherminalMenu $TherminalTyping.Menu '/' '' 24
        Reset-TherminalLine $top
        if ($r) { [Microsoft.PowerShell.PSConsoleReadLine]::Insert($r.Insert) }
    }
}
}
