# The therminal command. Run "therminal help" to see what it does.
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $PSScriptRoot
. "$here\lib\core.ps1"
. "$here\lib\options.ps1"
. "$here\lib\apply.ps1"
. "$here\fonts.ps1"
. "$here\look.ps1"
. "$here\shell\history.ps1"

# The website's address is the line in site.txt that starts with https://
$Site = if ($env:THERMINAL_SITE) { $env:THERMINAL_SITE } else { ([regex]::Match((Read-Text "$here\site.txt"), '(?m)^https://\S+')).Value }
function Open-Page([string]$Page) {
    if (-not $Site) { throw 'This copy of Therminal does not know its website yet. Put the address in cli\site.txt.' }
    $url = "$($Site.TrimEnd('/'))/$Page"
    if (-not $env:THERMINAL_TEST_ROOT) { Start-Process $url }
    Say "Opened $url"
}

function Show-Help {
    Write-Host ''
    Write-Host '  therminal' -ForegroundColor White
    $rows = @(
        @('studio', 'open the studio in your browser'), @('edit', 'open the look you have now in the studio'), @('guide', 'open the guide'), @('list', 'list every theme, yours included'), @("'Tokyo Night'", 'use a theme'), @('--apply <code>', 'use a build from the studio'),
        @('--apply', 'the same, read from your clipboard'), $null,
        @("save 'name'", 'keep everything you see now under a name'), @("'name'", 'bring it back'), @('saved', 'list the looks you saved'), @("delete 'name'", 'delete one of them'), $null,
        @('undo', 'go back one change'), @('redo', 'go forward again'), @('backups', 'list every backup'), @('restore <number>', 'go back to one of them'), @('restore original', 'go back to before Therminal'), $null,
        @('focus on|off', 'hide or show the title bar'), @('suggestions inline|list|off', 'suggestions while you type'), @('menu on|off', 'the command menu on /'), @('history-search on|off', 'the history search on Ctrl+R'), @("add 'name' 'command'", 'add a command to the menu. {url} is a blank to fill in'), @("forget 'name'", 'take a command out of the menu'), @('commands', 'edit the menu as a file'), @('no-effects', 'turn effects off'), @('reset-prompt', 'go back to the normal prompt'), @('shortcuts', 'list the keyboard shortcuts'), $null,
        @('font', 'see the fonts, or use one: therminal font fira code'), @('extras', 'check for the font, Fastfetch and PSReadLine, and install them'), @('log', 'what changed and when'), @('update', 'get the newest version'), @('uninstall', 'remove Therminal')
    )
    foreach ($r in $rows) { if ($r) { Write-Host ('    {0,-30}' -f $r[0]) -ForegroundColor Cyan -NoNewline; Write-Host " $($r[1])" -ForegroundColor Gray } else { Write-Host '' } }
    Write-Host ''
}
function Show-Shortcuts {
    # the keys you chose, or the ones Therminal comes with
    $typing = try { Read-Typing (Get-TherminalPaths) } catch { }; $own = $typing.keys; $keys = [ordered]@{}
    $about = @{ closeTab = 'close the tab'; newTab = 'new tab'; nextTab = 'next tab'; prevTab = 'previous tab'; toggleFocusMode = 'show or hide the title bar' }
    foreach ($p in @($typing.windowKeys.PSObject.Properties)) { if ($p) { $keys[$p.Name] = $p.Value } }; if (-not $keys.Count) { $keys = $script:DefaultKeys }
    $key = { param($n, $d) if ($own.$n) { $own.$n } else { $d } }; $pretty = { param($k) (Get-Culture).TextInfo.ToTitleCase([string]$k) }
    Write-Host ''
    Say 'Window' 'White'
    foreach ($r in @($keys.Keys | ForEach-Object { , @((& $pretty $keys[$_]), $(if ($about[$_]) { $about[$_] } else { ($_ -creplace '([A-Z])', ' $1').ToLower() })) })) { Write-Host ('    {0,-18}' -f $r[0]) -ForegroundColor Cyan -NoNewline; Write-Host $r[1] }
    Write-Host ''
    Say 'Typing' 'White'
    foreach ($r in @((& $key 'accept' 'Right arrow'), 'take the faded suggestion'), @((& $key 'view' 'F2'), 'switch between faded text and a list'), @((& $key 'complete' 'Tab'), 'cycle through completions'), @('Up, Down', 'history that starts with what you typed'), @((& $key 'history' 'Ctrl+R'), 'search your history'), @((& $key 'menu' '/'), 'command menu, on an empty line'), @((& $key 'save' 'Alt+S'), 'save the line you typed to the command menu')) { Write-Host ('    {0,-18}' -f $r[0]) -ForegroundColor Cyan -NoNewline; Write-Host $r[1] }
    Write-Host ''
}

function Test-ScriptsBlocked {
    $policy = Get-ExecutionPolicy
    if ($env:THERMINAL_VIA_CMD) { $policy = @('CurrentUser', 'LocalMachine' | ForEach-Object { Get-ExecutionPolicy -Scope $_ } | Where-Object { $_ -ne 'Undefined' }) + 'Restricted' | Select-Object -First 1 }
    return $policy -in 'Restricted', 'AllSigned'
}

# Makes the open window look like a new tab: a clean screen, the startup screen, the prompt and the
# suggestions. Windows Terminal picks up colors and effects by itself. Text from before stays above,
# you can scroll up to it, and nothing that runs in other tabs is touched.
function Update-Window($Paths) {
    if ([Console]::IsOutputRedirected -or $Host.Name -ne 'ConsoleHost' -or ($env:THERMINAL_TEST_ROOT -and -not $env:THERMINAL_TEST_SCREEN)) { return }
    # a problem here must never look like the change itself failed
    try {
        $prof = Read-Text $Paths.profile; $ours = $prof.Contains($script:Blocks.startup[0])
        $e = [char]27; [Console]::Write("$e[0m$e[2J$e[H")
        $exe = Get-Command fastfetch -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if (-not (Test-ScriptsBlocked) -and $exe) {
            # straight to the screen. Through PowerShell it would lose its colors
            function fastfetch { $more = @{}; if ($args) { $more.ArgumentList = $args }; Start-Process $exe.Source -NoNewWindow -Wait @more }
            if ($ours) { & ([scriptblock]::Create((Get-StartupBody $Paths -OnlyShow))) }
            elseif ($prof -match '(?im)^[^#\r\n]*\bfastfetch\b') {
                # your own line, with the config file it names
                $file = [regex]::Match($prof, '(?im)^[^#\r\n]*\bfastfetch\b[^\r\n]*?\s(?:-c|--config)\s+["'']?([^"''\r\n$]+?\.jsonc?)\b').Groups[1].Value
                if ($file -and (Test-Path -LiteralPath $file)) { fastfetch -c "`"$file`"" } else { fastfetch }
            }
        }
        Update-LivePrompt $Paths
        if (-not $env:THERMINAL_VIA_CMD -and $prof.Contains($script:Blocks.typing[0]) -and (Get-Module PSReadLine).Version -ge [version]'2.2.0') { . "$here\shell\typing.ps1" }
    } catch { }
}
function Update-LivePrompt($Paths) {
    if ($env:THERMINAL_VIA_CMD) { return }
    $m = [regex]::Match((Read-Text $Paths.profile), '(?s)# >>> therminal prompt >>>\r?\n(.*?)\r?\n# <<< therminal prompt <<<')
    if ($m.Success) { $global:TherminalPath = $null; . ([scriptblock]::Create($m.Groups[1].Value)) }
    elseif ("$function:global:prompt" -match 'TherminalPath') { function global:prompt { "PS $($executionContext.SessionState.Path.CurrentLocation)$('>' * ($nestedPromptLevel + 1)) " } }
}
function Show-ProfileHint($Paths) {
    if (Test-ScriptsBlocked) {
        Say 'PowerShell is set to block scripts, so your prompt and startup screen will not load yet. To allow them:' 'Yellow'
        Say 'Set-ExecutionPolicy -Scope CurrentUser RemoteSigned' 'White'
    } elseif ($env:THERMINAL_VIA_CMD) { Say 'Open a new tab to see your prompt.' }
}

function Test-CanAsk { return -not $env:THERMINAL_TEST_ROOT -and [Environment]::UserInteractive -and -not [Console]::IsInputRedirected }
# the command you just ran may be a long one, and PowerShell already put it in your history
function Clear-LongCommands {
    try {
        $Paths = Get-TherminalPaths; if ((Read-Typing $Paths).look.tidy -eq $false) { return }
        $file = if ($env:THERMINAL_TEST_ROOT) { "$env:THERMINAL_TEST_ROOT\history.txt" } elseif (Get-Module PSReadLine) { (Get-PSReadLineOption).HistorySavePath } else { "$env:APPDATA\Microsoft\Windows\PowerShell\PSReadLine\ConsoleHost_history.txt" }
        Clear-TherminalFile $file; Clear-TherminalMemory { param($l) Test-TherminalLong $l }
    } catch { }
}

function Use-Build($Paths, $o, [string]$Reason) {
    if (-not $Reason) { $Reason = if ($o.Contains('SaveAs')) { "Saved and applied '$($o.SaveAs)'" } elseif ($o.Contains('Theme')) { "Applied $($o.Theme)" } else { 'Changed the look' } }
    # a script or a test has nobody to answer, so it never asks
    $canAsk = Test-CanAsk
    if ($canAsk -and ($o.Contains('FastfetchB64') -or $o.Contains('FontFace'))) {
        $config = if ($o.Contains('FastfetchB64')) { $o.FastfetchB64 } elseif ((Read-Text $Paths.profile).Contains($script:Blocks.startup[0])) { Read-Text $Paths.fastfetch }
        $face = if ($o.FontFace) { $o.FontFace } else { [string](Read-Settings $Paths).profiles.defaults.font.face }
        $icons = Get-IconFont $config $face { param($t) (Read-Host "$t (y/n)") -match '^y' }; if ($icons) { $o['FontFace'] = $icons }
    }
    if ($o.FontFace -and $canAsk -and (Confirm-Font $o.FontFace { param($t) (Read-Host "$t (y/n)") -match '^y' })) { $script:FontReady = $o.FontFace }
    $script = Invoke-Apply $Paths $o $Reason
    if ($o.Contains('SaveAs')) { Save-Look $Paths $o.SaveAs }
    if ($script) { Show-ProfileHint $Paths }
    Say "To go back: therminal undo"
}

function Step-Back($Paths) {
    $list = Get-Backups $Paths
    if (-not $list.Count) { Say 'There is nothing left to undo.'; return }
    $last = $list[0]; $why = (Read-Text "$($last.FullName)\backup.json" | ConvertFrom-Json).reason
    $to = Get-NewFolder "$($Paths.data)\redo"
    New-Backup $Paths $why $to | Out-Null
    try { Restore-Backup $last.FullName } catch { Remove-Item -LiteralPath $to -Recurse -Force; throw }
    # the backup moves next to its redo copy, so another undo goes one step further back
    Move-Item -LiteralPath $last.FullName -Destination "$to\undo"
    Write-Log $Paths "Undid: $why"; Update-Window $Paths
    Say "Undid: $why" 'Green'; Say 'Changed your mind? therminal redo'
}
function Step-Forward($Paths) {
    $dir = "$($Paths.data)\redo"
    $list = @(if (Test-Path -LiteralPath $dir) { Get-ChildItem -LiteralPath $dir -Directory | Where-Object { Test-Path -LiteralPath "$($_.FullName)\undo\backup.json" } | Sort-Object Name -Descending })
    if (-not $list.Count) { Say 'There is nothing to redo.'; return }
    $next = $list[0]; $why = (Read-Text "$($next.FullName)\backup.json" | ConvertFrom-Json).reason
    Restore-Backup $next.FullName
    Move-Item -LiteralPath "$($next.FullName)\undo" -Destination (Get-NewFolder "$($Paths.data)\backups")
    Remove-Item -LiteralPath $next.FullName -Recurse -Force
    Write-Log $Paths "Redid: $why"; Update-Window $Paths
    Say "Redid: $why" 'Green'
}
function Restore-Named($Paths, [string]$Which) {
    if (-not $Which) { throw "Say which one: 'therminal restore 1' or 'therminal restore original'. 'therminal backups' lists them." }
    if ($Which -match '^(original|baseline|orig)$') {
        $dir = "$($Paths.data)\original"; if (-not (Test-Path -LiteralPath "$dir\backup.json")) { throw 'There is no backup from before Therminal, because it has not changed anything yet.' }
        $what = 'your setup from before Therminal'
    } else {
        $list = Get-Backups $Paths; $n = 0
        if (-not [int]::TryParse($Which, [ref]$n) -or $n -lt 1 -or $n -gt $list.Count) { throw "There is no backup number $Which. 'therminal backups' lists them." }
        $dir = $list[$n - 1].FullName; $what = "backup from $((Read-Text "$dir\backup.json" | ConvertFrom-Json).created)"
    }
    # restoring is a change too, so it can be undone
    Save-BeforeChange $Paths "Restored $what" | Out-Null
    Restore-Backup $dir; Write-Log $Paths "Restored $what"; Update-Window $Paths
    Say "Restored $what." 'Green'; Say 'To go back: therminal undo'
}

function Invoke-Therminal([object[]]$a) {
    $first = if ($a.Count) { [string]$a[0] } else { '' }
    $rest = @($a | Select-Object -Skip 1)
    switch -Regex ($first) {
        '^$|^(--?h|--help|help|/\?|-\?)$' { Show-Help; return }
        '^(--)?(shortcuts|keys)$' { Show-Shortcuts; return }
        '^(studio|open|builder)$' { Open-Page 'studio'; return }
        '^guide$' { Open-Page 'guide'; return }
        '^(--)?version$' { Say "Therminal $((Read-Text "$here\version.txt").Trim())"; return }
    }
    $Paths = Get-TherminalPaths
    switch -Regex ($first) {
        '^(list|themes)$' {
            Write-Host ''
            foreach ($t in Get-Themes $Paths) {
                $s = Read-Text "$($t.Dir)\scheme.json" | ConvertFrom-Json; $e = [char]27; $dots = ''
                foreach ($k in 'background', 'red', 'yellow', 'green', 'cyan', 'blue', 'purple') { $dots += "$e[48;2;$((Get-Rgb $s.$k) -join ';')m  " }
                Write-Host "  $dots$e[0m  $($t.Name)$(if ($t.Own) { '  (yours)' })"
            }
            Write-Host ''; Say "Use one with: therminal 'Tokyo Night'"; return
        }
        '^(--)?(apply|paste)$' {
            if ($rest.Count -eq 0) {
                $clip = Get-Clipboard -Raw
                if (-not $clip) { throw 'Your clipboard is empty. Copy a command in the studio first.' }
                Use-Build $Paths (Read-CommandText $clip); return
            }
            if ($rest.Count -eq 1 -and [string]$rest[0] -match '^th1_|\s') { Use-Build $Paths (Read-CommandText ([string]$rest[0])); return }
            Use-Build $Paths (Read-Options $rest -Typed); return
        }
        '^--save-original$' {
            # the installer calls this, so there is a way back before the first change
            if (-not $Paths.settings -or -not (Test-Path -LiteralPath $Paths.settings)) { Say 'Windows Terminal was not found. Get it from the Microsoft Store and open it once.' 'Yellow'; return }
            $dir = "$($Paths.data)\original"; if (Test-Path -LiteralPath "$dir\backup.json") { return }
            New-Backup $Paths 'Before Therminal changed anything' $dir | Out-Null
            Say 'Saved a restore point of your current settings' 'Green'; return
        }
        '^edit$' {
            if (-not $Site) { throw 'This copy of Therminal does not know its website yet. Put the address in cli\site.txt.' }
            . "$here\edit.ps1"; Open-Edit $Paths $Site; return
        }
        '^undo$' { Step-Back $Paths; return }
        '^redo$' { Step-Forward $Paths; return }
        '^(backups|history)$' {
            $list = Get-Backups $Paths; Write-Host ''
            if (-not $list.Count) { Say 'No backups yet. One is made before every change.' }
            $n = 1; foreach ($b in $list) { $m = Read-Text "$($b.FullName)\backup.json" | ConvertFrom-Json; Say ('{0,3}  {1}  before: {2}' -f $n, $m.created, $m.reason); $n++ }
            if (Test-Path -LiteralPath "$($Paths.data)\original\backup.json") { Say 'original  how everything was before Therminal' }
            Write-Host ''; Say "Kept in $($Paths.data)\backups"; return
        }
        '^restore$' { Restore-Named $Paths ([string]$rest[0]); return }
        '^focus$' {
            if ([string]$rest[0] -match '^(off|0|no)$') { Use-Build $Paths (Read-Options '-FocusModeOff', '-ShowScrollbar') 'Turned focus mode off' } else { Use-Build $Paths (Read-Options '-FocusModeOn', '-HideScrollbar') 'Turned focus mode on'; Say 'It starts with the next window. Alt+Shift+F shows or hides the title bar.' }
            return
        }
        '^(suggestions|autocomplete)$' {
            $v = switch -Regex ([string]$rest[0]) { '^(inline|on)$' { 'inline' } '^list$' { 'list' } '^off$' { 'off' } default { throw "Use 'therminal suggestions inline', 'list' or 'off'." } }
            Use-Build $Paths (Read-Options '-Suggestions', $v) "Set suggestions to $v"; return
        }
        '^(menu|history-search)$' {
            $v = switch -Regex ([string]$rest[0]) { '^on$' { 'on' } '^off$' { 'off' } default { throw "Use 'therminal $first on' or 'therminal $first off'." } }
            Use-Build $Paths (Read-Options $(if ($first -eq 'menu') { '-CommandMenu' } else { '-HistoryMenu' }), $v) "Turned the $(if ($first -eq 'menu') { 'command menu' } else { 'history search' }) $v"; return
        }
        '^save$' {
            $name = ($rest -join ' ').Trim().Trim("'"); if (-not $name -and (Test-CanAsk)) { $name = "$(Read-Host '  Name for this look')".Trim() }
            if (-not $name) { throw "Give it a name: therminal save 'My look'" }
            try { $name = Read-Value 'Name' 'name' $name } catch { throw "Use a plain name, without \ / : * ? "" < > |. To add a command to your menu: therminal add 'name' 'command'" }
            if ($name -in 'help', 'shortcuts', 'keys', 'studio', 'edit', 'open', 'builder', 'guide', 'version', 'list', 'themes', 'apply', 'paste', 'undo', 'redo', 'backups', 'history', 'restore', 'focus', 'suggestions', 'menu', 'history-search', 'save', 'add', 'forget', 'delete', 'commands', 'reset-prompt', 'log', 'logs', 'extras', 'font', 'fonts', 'update', 'uninstall') { throw "'$name' is already a Therminal command. Pick another name." }
            $there = Test-Path -LiteralPath "$(Get-LookDir $Paths $name)\scheme.json"
            if ($there -and (Test-CanAsk) -and (Read-Host "  You already have '$name'. Replace it with what you see now? (y/n)") -notmatch '^y') { Say 'Nothing was changed.'; return }
            Save-Look $Paths $name; Write-Log $Paths "Saved the look '$name'"
            Say "$(if ($there) { 'Replaced' } else { 'Saved' }) '$name' with everything you see now." 'Green'; Say "Bring it back any time: therminal '$name'"; return
        }
        '^saved$' {
            $own = @(Get-Themes $Paths | Where-Object { $_.Own }); if (-not $own.Count) { Say "Nothing saved yet. Keep what you see now with: therminal save 'My look'"; return }
            foreach ($t in $own) { Say ('  {0,-28}{1}' -f $t.Name, $(if (Test-Path -LiteralPath "$($t.Dir)\look.json") { 'whole look' } else { 'colors and effects' })) }
            Say "Use one with: therminal '$($own[0].Name)'"; return
        }
        '^delete$' {
            $name = ($rest -join ' ').Trim().Trim("'"); $t = Get-Themes $Paths | Where-Object { $_.Own -and $_.Name -ieq $name } | Select-Object -First 1
            if (-not $t) { throw "You have no saved look called '$name'. See yours with: therminal saved" }
            if ((Test-CanAsk) -and (Read-Host "  Delete your look '$($t.Name)'? This cannot be undone. (y/n)") -notmatch '^y') { Say 'Nothing was deleted.'; return }
            Remove-Item -LiteralPath $t.Dir -Recurse -Force; Write-Log $Paths "Deleted the look '$($t.Name)'"; Say "Deleted '$($t.Name)'. Your terminal looks the same until you change it." 'Green'; return
        }
        '^(add|forget)$' {
            $name = "$($rest[0])".Trim(); $text = (@($rest | Select-Object -Skip 1) -join ' ').Trim()
            if (-not $name -or ($first -eq 'add' -and -not $text)) { throw "Use 'therminal $first ''name''$(if ($first -eq 'add') { " ''command''" })'. A command can have blanks, like: yt-dlp -x {url}" }
            $typing = Read-Typing $Paths; $all = @(@($typing.commands) | Where-Object { $_ }); $left = @($all | Where-Object { $_.name -ine $name })
            if ($first -eq 'forget' -and $left.Count -eq $all.Count) { throw "There is no command called '$name' in your menu." }
            if ($first -eq 'add') { $new = @(Read-Commands (ConvertTo-Json @(@{ name = $name; note = $(if ($text.Length -gt 60) { $text.Substring(0, 57) + '...' } else { $text }); insert = $text })))[0]; $new.PSObject.Properties.Remove('from'); $left = @($new) + $left }
            Set-Prop $typing 'commands' $left; $why = "$(if ($first -eq 'add') { 'Added' } else { 'Removed' }) the command '$name'"
            Save-BeforeChange $Paths $why | Out-Null; Write-Text "$($Paths.data)\typing.json" (ConvertTo-Json $typing -Depth 8); Write-Log $Paths $why
            if ($global:TherminalTyping -and -not $env:THERMINAL_VIA_CMD) { $global:TherminalTyping.Config = $typing; $global:TherminalTyping.Menu = $null }
            Say "$why." 'Green'; if (-not (Read-Text $Paths.profile).Contains($script:Blocks.typing[0])) { Say 'The command menu is off. Turn it on with: therminal menu on' 'Yellow' }; return
        }
        '^commands$' {
            $file = "$($Paths.data)\typing.json"
            if (-not (Test-Path -LiteralPath $file)) { Write-Text $file (Read-Text "$here\assets\typing.json") }
            Start-Process notepad.exe -ArgumentList "`"$file`""; Say 'Opened your command list. Save it, then open a new tab.'; return
        }
        '^(no-effects|noshader)$' { Use-Build $Paths (Read-Options '-NoShader') 'Turned effects off'; return }
        '^reset-prompt$' {
            $text = Set-Block (Read-Text $Paths.profile) 'prompt' $null
            Save-BeforeChange $Paths 'Removed the prompt' | Out-Null
            Save-Profile $Paths $text; Write-Log $Paths 'Removed the prompt'; Update-Window $Paths
            Say 'Your prompt is back to normal.' 'Green'; return
        }
        '^(add-schemes|install-all)$' {
            $json = Read-Settings $Paths; $n = @($json.profiles.list | Where-Object { $_ }).Count
            foreach ($t in Get-Themes $Paths) { Set-Scheme $json (Read-Text "$($t.Dir)\scheme.json" | ConvertFrom-Json) }
            $text = ConvertTo-SettingsText $json $n; Save-BeforeChange $Paths 'Added every theme to Windows Terminal' | Out-Null; Write-Text $Paths.settings $text
            Say "Every theme is now in Windows Terminal's own Color schemes list." 'Green'; return
        }
        '^(log|logs)$' { $f = "$($Paths.data)\log.txt"; if (Test-Path -LiteralPath $f) { Get-Content -LiteralPath $f -Tail 30 | ForEach-Object { Say $_ } } else { Say 'Nothing has changed yet.' }; return }
        '^(extras|requirements|deps)$' {
            . "$here\extras.ps1"
            Show-Extras (Get-CallerEdition) { param($t) (Read-Host "  $t (y/n)") -match '^y' } ([string]$rest[0]); return
        }
        '^fonts?$' {
            $name = ($rest -join ' ').Trim("'")
            if (-not $name) {
                foreach ($f in Get-StudioFonts) { Say ('  {0,-22}{1}' -f $f.name, $(if (Test-Font $f.face) { 'ready' } elseif ($f.zip) { "$($f.mb) MB to download" } else { 'comes with Windows' })) }
                Say 'To use one: therminal font fira code'; return
            }
            $f = Find-StudioFont $name; if (-not $f) { throw "There is no font called '$name' here, or more than one fits. See them all with: therminal font" }
            Use-Build $Paths (Read-Options @('-FontFace', $f.face) -Typed) "Changed the font to $($f.name)"; return
        }
        '^update$' { . "$here\setup.ps1"; Update-Therminal; return }
        '^uninstall$' { . "$here\setup.ps1"; Uninstall-Therminal $Paths ($rest -contains '-Yes'); return }
        '^-' { Use-Build $Paths (Read-Options $a -Typed); return }
        default {
            $names = @($a | ForEach-Object { [string]$_ }); $cut = $names.Count
            for ($i = 0; $i -lt $names.Count; $i++) { if ($names[$i] -match '^-') { $cut = $i; break } }
            $name = (@($names | Select-Object -First $cut) -join ' ').Trim("'")
            $o = Read-Options @($a | Select-Object -Skip $cut) -Typed; $t = Find-Theme $Paths $name
            if ($t.Own -and -not $o.Count -and (Test-Path -LiteralPath "$($t.Dir)\look.json")) { Use-Look $Paths $t; return }
            $o['Theme'] = $t.Name
            Use-Build $Paths $o; return
        }
    }
}

try { Invoke-Therminal @($args); $global:LASTEXITCODE = 0; Clear-LongCommands } catch {
    Clear-LongCommands
    Write-Host "  $($_.Exception.Message)" -ForegroundColor Red
    if ($env:THERMINAL_DEBUG) { Write-Host $_.ScriptStackTrace }
    exit 1
}
