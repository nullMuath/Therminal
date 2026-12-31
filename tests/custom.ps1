# Tests what you can change yourself: the prompt, the line you type on, saved commands, shortcuts and fonts.
#   powershell -NoProfile -ExecutionPolicy Bypass -File tests\custom.ps1
#   pwsh -NoProfile -File tests\custom.ps1
# It works in throwaway folders and never touches your own settings or fonts.
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$work = Join-Path ([IO.Path]::GetTempPath()) ("therminal-test-" + [Guid]::NewGuid().ToString('N'))
$script:pass = 0; $script:fail = 0
function Check([string]$What, [bool]$Ok, [string]$More = '') { if ($Ok) { $script:pass++ } else { $script:fail++; Write-Host "FAIL  $What  $More" -ForegroundColor Red } }
$utf8 = New-Object Text.UTF8Encoding($false); $old = $env:THERMINAL_TEST_ROOT; $oldSite = $env:THERMINAL_SITE
$stock = '{ "actions": [ { "command": "find", "keys": "ctrl+shift+f" } ], "profiles": { "list": [ { "name": "Windows PowerShell" } ] }, "schemes": [], "themes": [] }'
function New-Root { $r = Join-Path $work ([Guid]::NewGuid().ToString('N')); New-Item -ItemType Directory $r -Force | Out-Null; $env:THERMINAL_TEST_ROOT = $r; [IO.File]::WriteAllText("$r\settings.json", $stock, $utf8); return $r }
function Run { $o = & "$repo\cli\bin\therminal.ps1" @args 6>&1 2>&1 | Out-String; $script:code = $LASTEXITCODE; return $o }
function Read-Json([string]$File) { return [IO.File]::ReadAllText($File) | ConvertFrom-Json }
function Get-B64([string]$Text) { return [Convert]::ToBase64String($utf8.GetBytes($Text)) }
# runs the prompt that was written, in a clean PowerShell. $Before runs first, so it can fail a command or move folder.
function Show-Prompt([string]$Root, [string]$Before = '') {
    $block = [regex]::Match([IO.File]::ReadAllText("$Root\profile.ps1"), '(?s)# >>> therminal prompt >>>\r?\n(.*?)# <<< therminal prompt').Groups[1].Value
    $ps = [PowerShell]::Create(); [void]$ps.AddScript("$block`n$Before`nprompt")
    try { $script:raw = "$($ps.Invoke() | Select-Object -Last 1)"; $script:errors = $ps.Streams.Error.Count } finally { $ps.Dispose() }
    return [regex]::Replace($script:raw, "$([char]27)\[[\d;]*m", '')
}

try {
    # --- the prompt ---
    $all = @('-PromptText', 'moe', '-PromptSymbol', '>', '-PromptColor', '#11AA22', '-PathColor', '#3344FF', '-SymbolColor', '#FF8800')
    foreach ($shape in 'plain', 'square', 'round', 'angle', 'blocks', 'powerline', 'pills') {
        $r = New-Root; $o = Run --apply -PromptMode custom-folder @all -PromptShape $shape -PromptParts 'text,path,time,symbol'
        $p = Show-Prompt $r "Set-Location `$env:WINDIR"
        Check "prompt shape $shape" ($code -eq 0 -and -not $errors -and $p -match 'moe' -and $p -match (Split-Path $env:WINDIR -Leaf) -and $p -match '\d\d:\d\d' -and $p.TrimEnd().EndsWith('>')) "$errors $p $o"
    }
    $r = New-Root; $o = Run --apply -PromptMode custom-folder @all -PromptParts 'symbol,text'; $p = Show-Prompt $r
    Check 'prompt parts keep your order' ($code -eq 0 -and $p.IndexOf('>') -ge 0 -and $p.IndexOf('>') -lt $p.IndexOf('moe')) $p
    foreach ($s in @('24', '\d\d:\d\d'), @('24s', '\d\d:\d\d:\d\d'), @('12', '\d{1,2}:\d\d\s?[AP]M'), @('date', '\d')) {
        $r = New-Root; $o = Run --apply -PromptMode custom-only @all -PromptParts 'time,symbol' -TimeStyle $s[0]; $p = Show-Prompt $r; Check "clock style $($s[0])" ($code -eq 0 -and -not $errors -and $p -match $s[1]) $p
    }
    $r = New-Root; $ms = New-Object IO.MemoryStream; $z = New-Object IO.Compression.DeflateStream($ms, [IO.Compression.CompressionMode]::Compress, $true); $b = $utf8.GetBytes('-PromptMode custom-only -PromptParts ''time,symbol'' -TimeStyle 24s'); $z.Write($b, 0, $b.Length); $z.Dispose()
    $o = Run --apply ('th1_' + [Convert]::ToBase64String($ms.ToArray()).TrimEnd('=').Replace('+', '-').Replace('/', '_')); $p = Show-Prompt $r; Check 'seconds in a pasted command' ($code -eq 0 -and $p -match '\d\d:\d\d:\d\d') "$p $o"

    # --- therminal edit ---
    $env:THERMINAL_SITE = 'http://localhost'
    function Get-Edit([string]$Root) {
        if ([IO.File]::ReadAllText("$Root\data\edit.html") -notmatch 'http://localhost/studio#edit=th1_([\w-]+)') { return '' }
        $b = $Matches[1].Replace('-', '+').Replace('_', '/'); $in = New-Object IO.MemoryStream(, [Convert]::FromBase64String($b.PadRight($b.Length + (4 - $b.Length % 4) % 4, '=')))
        $z = New-Object IO.Compression.DeflateStream($in, [IO.Compression.CompressionMode]::Decompress); $x = New-Object IO.StreamReader($z, $utf8); try { return $x.ReadToEnd() } finally { $x.Dispose() }
    }
    $r = New-Root; $o = Run edit; $e = Get-Edit $r
    Check 'edit on a new PC' ($code -eq 0 -and $e -match "-Theme 'Campbell'" -and $e -match '-NoShader' -and $e -notmatch 'PromptMode|Fastfetch' -and $e -match '-Suggestions off') "$e $o"
    $r = New-Root; $null = Run --apply -Theme Nord -PromptMode custom-only -PromptText "it's" -PromptSymbol '$x' -Glow 30; $was = [IO.File]::ReadAllText("$r\settings.json"); $o = Run edit; $e = Get-Edit $r
    Check 'edit shows the look you have' ($code -eq 0 -and $e -match "-Theme 'Nord'" -and $e -match "-PromptText 'it''s'" -and $e.Contains("-PromptSymbol '`$x'") -and $e -match "-Glow '30'") "$e $o"
    Check 'and changes nothing' ([IO.File]::ReadAllText("$r\settings.json") -ceq $was)
    $null = Run --apply -Theme Dracula; $null = Run undo; $null = Run edit; Check 'edit after an undo' ((Get-Edit $r) -match "-Theme 'Nord'")
    $j = Read-Json "$r\settings.json"; $j.profiles.defaults.opacity = 61; $j.profiles.defaults.'experimental.pixelShaderPath' = 'C:\mine.hlsl'; [IO.File]::WriteAllText("$r\settings.json", (ConvertTo-Json $j -Depth 20), $utf8)
    New-Item -ItemType Directory "$r\fastfetch" -Force | Out-Null; [IO.File]::WriteAllText("$r\fastfetch\config.jsonc", '{ "modules": [ { "type": "command", "text": "calc" } ] }', $utf8); [IO.File]::AppendAllText("$r\profile.ps1", "`nfastfetch`n", $utf8)
    $o = Run edit; $e = Get-Edit $r
    Check 'edit sees what you changed by hand' ($code -eq 0 -and $e -match "-Opacity '61'") "$e $o"
    Check 'edit says what is not from Therminal' ($e -match '-NoShader' -and $e -notmatch 'FastfetchB64' -and $o -match 'effects do not come' -and $o -match 'startup screen does not come') $o
    $null = Run save 'my look'; $null = Run 'my look'; $o = Run edit; Check 'edit keeps the name of your look' ((Get-Edit $r) -match "-SaveAs 'my look'") $o

    foreach ($n in 0, 1, 3) {
        $r = New-Root; $o = Run --apply -PromptMode two-line-left @all -LinesAbove $n -LinesBelow $n; $p = (Show-Prompt $r "Set-Location `$env:WINDIR") -replace "`r", ''
        $at = $p.IndexOf($env:WINDIR, [StringComparison]::OrdinalIgnoreCase); $above = [regex]::Matches($p.Substring(0, [Math]::Max(0, $at)), "`n").Count; $below = [regex]::Matches($p.Substring([Math]::Max(0, $at)), "`n").Count
        Check "$n empty lines around the path" ($at -ge 0 -and $above -eq $n -and $below -eq $n + 1) "$above above, $below below"
    }
    $r = New-Root; $o = Run --apply -PromptMode two-line-left @all -PathBefore '<< ' -PathAfter ' >>'; $p = Show-Prompt $r "Set-Location `$env:WINDIR"; Check 'text around the path' ($p -match [regex]::Escape("<< $env:WINDIR >>")) $p
    $r = New-Root; $o = Run --apply -PromptMode custom-only @all -ErrorColor '#AB1234'
    $p = Show-Prompt $r; $calm = $raw -match '171;18;52'; $p = Show-Prompt $r 'Get-Item C:\no-such-thing-here -ErrorAction SilentlyContinue'; Check 'the symbol changes color after an error' (-not $calm -and $raw -match '171;18;52') $raw
    if (Get-Command git -ErrorAction SilentlyContinue) {
        $g = "$work\repo"; New-Item -ItemType Directory $g -Force | Out-Null; & git -C $g init -q; & git -C $g symbolic-ref HEAD refs/heads/side-quest
        $r = New-Root; $o = Run --apply -PromptMode custom-only @all -PromptParts 'text,git,symbol' -GitMark 'on'; $p = Show-Prompt $r "Set-Location '$g'"; Check 'the branch shows in a repository' ($p -match 'on\s*side-quest') $p
        $p = Show-Prompt $r "Set-Location '$env:WINDIR'"; Check 'and not outside of one' ($p -notmatch 'side-quest' -and -not $errors) $p
    }
    $r = New-Root; $o = Run --apply -PromptMode custom-only -PromptText "it's `$(calc) ``n" -PathBefore '$(calc)' -PromptSymbol "'"; $p = Show-Prompt $r; Check 'text in the prompt is only text' ($code -eq 0 -and $p.Contains('$(calc)') -and -not $errors) $p

    # --- saved commands ---
    $r = New-Root; $o = Run --apply -CommandMenu on
    $o = Run add 'yt song' 'yt-dlp -x --audio-format mp3 {url}'; $t = Read-Json "$r\data\typing.json"; Check 'add puts a command first' ($code -eq 0 -and $t.commands[0].name -eq 'yt song' -and $t.commands[0].insert -eq 'yt-dlp -x --audio-format mp3 {url}') $o
    $n = @($t.commands).Count; $o = Run add 'yt song' 'yt-dlp -x {url}'; $t = Read-Json "$r\data\typing.json"; Check 'adding it again replaces it' (@($t.commands).Count -eq $n -and $t.commands[0].insert -eq 'yt-dlp -x {url}') $o
    $o = Run undo; Check 'undo brings the old one back' ((Read-Json "$r\data\typing.json").commands[0].insert -match 'mp3') $o
    $o = Run forget 'YT song'; Check 'forget removes it' ($code -eq 0 -and 'yt song' -notin (Read-Json "$r\data\typing.json").commands.name) $o
    $o = Run forget 'nothing'; Check 'forget says when there is none' ($code -eq 1 -and $o -match 'no command called') $o
    $o = Run add 'only a name'; Check 'add needs a command' ($code -eq 1) $o
    foreach ($m in @('menu', 'menu'), @('history-search', 'history')) { foreach ($v in 'off', 'on') { $o = Run $m[0] $v; Check "$($m[0]) $v" ($code -eq 0 -and [string](Read-Json "$r\data\typing.json").($m[1]) -match $(if ($v -eq 'on') { 'on|True' } else { 'off|False' })) $o } }
    $list = '[{"name":"clip","note":"cut a video","insert":"yt-dlp -f {quality=1080|720} {url}"},{"name":"hi","note":"","insert":"echo hi"}]'
    $r = New-Root; $o = Run --apply -CommandMenu on -CommandsB64 (Get-B64 $list); $t = Read-Json "$r\data\typing.json"; Check 'a build brings its commands' ($code -eq 0 -and (@($t.commands.name) -join ',') -eq 'clip,hi') $o
    foreach ($bad in '{"a":1', '[{"name":"x","insert":"a\nb"}]', '[{"name":"x","insert":"a\u001b[31m"}]', '[{"name":"x"}]') { $r = New-Root; $o = Run --apply -CommandsB64 (Get-B64 $bad); Check "refuses commands like $bad" ($code -eq 1 -and -not (Test-Path "$r\data\typing.json")) $o }

    # --- saving the whole look ---
    $r = New-Root; $o = Run --apply -Theme Nord -FontFace 'Cascadia Mono' -FontSize 13 -Padding 22 -Glow 30 -PromptMode custom-only -PromptText first -WithFastfetch -FastfetchOnStart -Suggestions inline -MenuFrame box
    $files = 'settings.json', 'profile.ps1', 'data\effects.hlsl', 'fastfetch\config.jsonc', 'fastfetch\ascii.txt'; $show = { param($r) foreach ($f in $files) { if (Test-Path "$r\$f") { [IO.File]::ReadAllText("$r\$f").Replace('My look', 'Nord') } else { "no $f" } } }
    $was = (& $show $r) -join "`n---`n"; $o = Run save My look; Check 'save keeps your look' ($code -eq 0 -and $o -match "Saved 'My look'" -and (Test-Path "$r\data\themes\My look\look.json")) $o
    Check 'and changes nothing' (((& $show $r) -join "`n---`n") -ceq $was)
    $o = Run add mine 'echo hi'; $o = Run --apply -Theme Dracula -FontFace Consolas -FontSize 9 -NoShader -PromptMode default -NoFastfetchOnStart -Suggestions list -MenuFrame none -FastfetchAsciiB64 (Get-B64 'other')
    $other = (& $show $r) -join "`n---`n"; $o = Run 'My look'; $j = Read-Json "$r\settings.json"; $d = $j.profiles.defaults; $t = Read-Json "$r\data\typing.json"; $p = [IO.File]::ReadAllText("$r\profile.ps1")
    Check 'and the whole look comes back' ($code -eq 0 -and $d.colorScheme -eq 'My look' -and $d.font.face -eq 'Cascadia Mono' -and $d.font.size -eq 13 -and "$($d.padding)" -eq '22' -and $d.'experimental.pixelShaderPath' -and $p -match 'first' -and $p -match 'therminal startup' -and $t.suggestions -eq 'inline' -and $t.look.frame -eq 'box' -and [IO.File]::ReadAllText("$r\fastfetch\ascii.txt") -ne 'other') $o
    Check 'your saved commands stay' ($t.commands[0].name -eq 'mine')
    $o = Run undo; Check 'undo works on it too' (((& $show $r) -join "`n---`n") -ceq $other) $o
    $o = Run saved; Check 'saved lists it' ($o -match 'My look\s+whole look') $o
    foreach ($bad in 'undo', '..', 'a/b', '') { $o = Run save $bad; Check "refuses the name '$bad'" ($code -eq 1) $o }
    $o = Run delete Nord; Check 'delete never touches the themes that come with it' ($code -eq 1 -and (Test-Path "$repo\cli\themes\Nord")) $o
    $o = Run delete my look; Check 'delete removes yours' ($code -eq 0 -and -not (Test-Path "$r\data\themes\My look")) $o
    $o = Run --apply -Theme Nord -SaveAs 'From web' -PromptMode custom-only -PromptText fromstudio; $o = Run --apply -Theme Dracula -PromptText else; $o = Run 'From web'; Check 'a named build from the studio comes back whole' ($code -eq 0 -and [IO.File]::ReadAllText("$r\profile.ps1") -match 'fromstudio') $o

    # --- long studio commands leave the history ---
    $long = "therminal --apply -Theme 'Nord' " + ('x' * 400); $r = New-Root; $h = "$r\history.txt"
    $rest = @('git status', "echo $('y' * 400)", 'therminal undo', 'echo a `', ('therminal ' + 'z' * 300), "echo $([char]0xe9)"); [IO.File]::WriteAllText($h, (@($long) + $rest[0..2] + $long + $rest[3..5] -join "`r`n") + "`r`n", $utf8)
    $o = Run list; Check 'only the long studio commands go' ([IO.File]::ReadAllText($h) -ceq (($rest -join "`r`n") + "`r`n")) ([IO.File]::ReadAllText($h).Length)
    Check 'and no extra file is left' (@(Get-ChildItem $r -Filter 'history*').Count -eq 1)
    [IO.File]::WriteAllText($h, "$long`r`n", $utf8); $o = Run --apply -TidyHistory off; Check 'unless you turn that off' ([IO.File]::ReadAllText($h) -ceq "$long`r`n") $o

    # --- shortcuts ---
    $r = New-Root; $o = Run --apply -WindowKeys 'newTab=ctrl+t splitRight=alt+d'; $j = Read-Json "$r\settings.json"
    Check 'your window shortcuts' ($code -eq 0 -and @($j.actions).Count -eq 3 -and ($j.actions | Where-Object { $_.keys -eq 'ctrl+t' }).command -eq 'newTab' -and ($j.actions | Where-Object { $_.keys -eq 'alt+d' }).command.split -eq 'right') "$o $($j.actions | ConvertTo-Json -Compress)"
    $o = Run --apply -WindowKeys 'newTab=ctrl+y'; $j = Read-Json "$r\settings.json"; Check 'new ones take the place of the old ones' (@($j.actions | Where-Object { $_.keys -in 'ctrl+t', 'alt+d' }).Count -eq 0 -and @($j.actions | Where-Object { $_.keys -eq 'ctrl+y' }).Count -eq 1 -and @($j.actions | Where-Object { $_.command -eq 'find' }).Count -eq 1) ($j.actions | ConvertTo-Json -Compress)
    foreach ($bad in 'newTab=calc', 'run=ctrl+t', 'newTab') { $o = Run --apply -WindowKeys $bad; Check "refuses the shortcut $bad" ($code -eq 1) $o }
    $o = Run --apply -HistoryKey 'Ctrl+h' -MenuKey '/' -SaveKey 'Alt+k'; $t = Read-Json "$r\data\typing.json"; Check 'keys for the line you type on' ($code -eq 0 -and $t.keys.history -eq 'Ctrl+h' -and $t.keys.save -eq 'Alt+k') $o
    foreach ($bad in 'a', 'Shift+a', 'Ctrl+', 'calc') { $o = Run --apply -MenuKey $bad; Check "refuses the key $bad" ($code -eq 1) $o }
    $whole = @('-Theme', 'Nord', '-Suggestions', 'inline', '-CursorShape', 'bar', '-Padding', '8', '-WindowTheme', 'dark')
    $o = Run --apply @whole -MenuFrame box -MenuRows 5; $t = Read-Json "$r\data\typing.json"; Check 'a whole build starts from the standard typing' ($code -eq 0 -and $t.look.frame -eq 'box' -and $t.look.rows -eq 5 -and $t.keys.history -ne 'Ctrl+h') "$o $($t.keys | ConvertTo-Json -Compress)"
    $o = Run --apply -TypeCommand '#00FF00'; $t = Read-Json "$r\data\typing.json"; Check 'one option keeps the rest' ($t.look.frame -eq 'box' -and $t.colors.command -eq '#00FF00') $o

    # --- fonts, from a folder on this PC instead of the internet ---
    . "$repo\cli\lib\core.ps1"; . "$repo\cli\lib\options.ps1"; . "$repo\cli\lib\apply.ps1"; . "$repo\cli\fonts.ps1"
    $fonts = Get-StudioFonts; Check 'every font says where it is from' (-not @($fonts | Where-Object { $_.zip -and ($_.sha256 -notmatch '^[0-9a-f]{64}$' -or -not $_.mb -or $_.face -notmatch ' Nerd Font Mono$') }).Count -and $fonts.Count -ge 25) "$($fonts.Count)"
    foreach ($x in @('fira code', 'Fira Code'), @('HackNerdFontMono', 'Hack'), @('monaspace', 'Monaspace Neon')) { Check "finds the font $($x[0])" ((Find-StudioFont $x[0]).name -eq $x[1]) }
    foreach ($x in 'mono', 'papyrus', '') { Check "no guess for '$x'" (-not (Find-StudioFont $x)) }
    Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
    $src = "$work\nf"; New-Item -ItemType Directory $src -Force | Out-Null; $z = [IO.Compression.ZipFile]::Open("$src\Hack.zip", 'Create')
    foreach ($n in 'HackNerdFontMono-Regular.ttf', 'HackNerdFontMono-Bold.ttf', 'HackNerdFont-Regular.ttf', '../../HackNerdFontMono-Evil.ttf', 'HackNerdFontMono-Run.exe', 'LICENSE.md') { $w = $z.CreateEntry($n).Open(); $w.Write([byte[]](1, 2, 3), 0, 3); $w.Close() }; $z.Dispose()
    $env:THERMINAL_FONTS = 'file:///' + $src.Replace('\', '/'); $yes = { param($t) $script:asked = $t; $true }; $no = { param($t) $script:asked = $t; $false }
    # icons need a font that has them
    $own = '{"display":{"key":{"type":"icon"}},"modules":["os"]}'; $sent = "{`"modules`":[{`"type`":`"os`",`"key`":`"$([char]0xe70f)`"}]}"; $words = '{"display":{"key":{"type":"string"}},"modules":["os","icons"]}'
    function Test-Font($n) { $n -like 'Hack*' }
    foreach ($c in $own, $sent) { Check 'icons with a font that has none' ((Get-IconFont $c 'Consolas' $yes) -eq 'Hack Nerd Font Mono' -and $asked -match 'Consolas cannot show them. Use Hack') "$asked" }
    Check 'the same font with icons comes first' ((Get-IconFont $own 'Fira Code' $yes) -eq 'FiraCode Nerd Font Mono')
    Check 'a no keeps your font' (-not (Get-IconFont $own 'Consolas' $no))
    $asked = ''; Check 'nothing to ask when it is fine' (-not (Get-IconFont $words 'Consolas' $yes) -and -not (Get-IconFont $own 'JetBrainsMono NFM' $yes) -and -not $asked)
    $r = New-Root; $o = Run --apply -FastfetchB64 (Get-B64 $own); Check 'and a script gets a note about it' ($code -eq 0 -and $o -match 'icons') $o
    function Test-Font { $false }
    $hack = Find-StudioFont 'Hack'; $r = New-Root
    $o = Confirm-Font $hack.face $no 6>&1; Check 'a no downloads nothing' ($asked -match 'Hack.*19 MB' -and $o -contains $false -and -not (Test-Path "$r\fonts")) "$asked $o"
    $o = Confirm-Font $hack.face $yes 6>&1; Check 'a changed file is thrown away' ($o -contains $false -and "$o" -match 'not the one we expected' -and -not (Test-Path "$r\fonts")) "$o"
    $sum = (Get-FileHash "$src\Hack.zip" -Algorithm SHA256).Hash; function Get-StudioFonts { [pscustomobject]@{ name = 'Hack'; face = 'Hack Nerd Font Mono'; zip = 'Hack'; mb = 19; sha256 = $sum } }
    $o = Confirm-Font $hack.face $yes 6>&1; $got = @(Get-ChildItem "$r\fonts" -Recurse -File | ForEach-Object { $_.Name } | Sort-Object) -join ' '
    Check 'a yes installs only that font' ($o -contains $true -and $got -eq 'HackNerdFontMono-Bold.ttf HackNerdFontMono-Evil.ttf HackNerdFontMono-Regular.ttf' -and -not (Get-ChildItem $work -Recurse -Filter '*Evil*' | Where-Object { $_.DirectoryName -ne "$r\fonts" })) "$got $o"
    $asked = ''; $o = Confirm-Font 'Comic Sans MS' $yes 6>&1; Check 'fonts it does not know are never downloaded' ($o -contains $false -and -not $asked)
    $env:THERMINAL_FONTS = 'file:///' + "$work/nowhere".Replace('\', '/'); $o = Confirm-Font $hack.face $yes 6>&1; Check 'no internet leaves your font alone' ($o -contains $false -and "$o" -match 'could not be downloaded') "$o"
    # a font that came after Windows Terminal was opened needs a restart, and the steps for it come last
    function Get-TerminalStart { (Get-Date).AddHours(-1) }
    $r = New-Root; $script:FontReady = $null; $env:THERMINAL_FONTS = 'file:///' + $src.Replace('\', '/'); $o = Confirm-Font $hack.face $yes 6>&1; Check 'a new font is noticed' (Test-NewFont $hack.face) "$o"
    Check 'other fonts are not' (-not (Test-NewFont 'Fira Code Nerd Font Mono') -and -not (Test-NewFont '') -and -not (Test-NewFont '*'))
    function Test-Font { $true }; function Update-Window { }
    $o = Invoke-Apply (Get-TherminalPaths) ([ordered]@{ FontFace = $hack.face }) 'x' 6>&1 | Out-String; Check 'it says how to see the new font' ($o -match 'close every Windows Terminal window') $o
    Get-ChildItem "$r\fonts" | ForEach-Object { $_.CreationTime = (Get-Date).AddDays(-1) }
    $o = Invoke-Apply (Get-TherminalPaths) ([ordered]@{ FontFace = $hack.face }) 'x' 6>&1 | Out-String; Check 'and stays quiet when the font was there before' ($o -notmatch 'close every') $o
    function Get-TerminalStart { }; Check 'nothing to restart when it is not open' (-not (Test-NewFont $hack.face))
    foreach ($f in 'Get-TerminalStart', 'Update-Window') { Remove-Item "function:$f" }
    foreach ($f in 'Test-Font', 'Get-StudioFonts') { Remove-Item "function:$f" }
    $r = New-Root; $o = Run font; Check 'the list of fonts' ($code -eq 0 -and $o -match 'Fira Code' -and $o -match 'Consolas') $o
    $o = Run font consolas; Check 'use a font by name' ($code -eq 0 -and (Read-Json "$r\settings.json").profiles.defaults.font.face -eq 'Consolas') $o
    $o = Run font papyrus; Check 'an unknown font' ($code -eq 1) $o
} finally {
    $env:THERMINAL_SITE = $oldSite; $env:THERMINAL_TEST_ROOT = $old; $env:THERMINAL_FONTS = $null
    if (Test-Path -LiteralPath $work) { Remove-Item -LiteralPath $work -Recurse -Force }
}
Write-Host "PowerShell $($PSVersionTable.PSVersion): $($script:pass) passed, $($script:fail) failed"
if ($script:fail) { exit 1 }
