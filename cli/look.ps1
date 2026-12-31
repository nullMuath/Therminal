# "therminal save" keeps everything you see: colors, font, window, effects, prompt, startup screen and typing colors.
# Your saved commands, shortcuts and profiles are not part of a look, so using one never changes them.
$LookKeys = 'useAcrylic', 'opacity', 'cursorShape', 'padding', 'font', 'scrollbarState', 'intenseTextStyle', 'experimental.retroTerminalEffect'
$LookRoot = 'theme', 'useAcrylicInTabRow', 'launchMode'
$LookTyping = 'suggestions', 'look', 'colors'

function Get-Block([string]$Text, [string]$Name) {
    $m = [regex]::Match($Text, "(?s)$([regex]::Escape($script:Blocks[$Name][0]))\r?\n(.*?)\r?\n$([regex]::Escape($script:Blocks[$Name][1]))")
    if ($m.Success) { return $m.Groups[1].Value }
    return $null
}
function Get-NowScheme($Json) {
    $n = $Json.profiles.defaults.colorScheme; if ($n -and $n -isnot [string]) { $n = $n.dark }; if (-not $n) { $n = 'Campbell' }
    $s = @($Json.schemes) | Where-Object { $_ -and $_.name -eq $n } | Select-Object -First 1
    if (-not $s) { $s = Read-Text "$($script:App)\assets\campbell.json" | ConvertFrom-Json }
    return $s | ConvertTo-Json | ConvertFrom-Json
}
function Get-LookDir($Paths, [string]$Name) { return "$($Paths.data)\themes\$Name" }

function Save-Look($Paths, [string]$Name) {
    $json = Read-Settings $Paths; $d = $json.profiles.defaults; $prof = Read-Text $Paths.profile
    $pick = { param($from, $keys) $x = [ordered]@{}; foreach ($k in $keys) { if ($from.PSObject.Properties[$k]) { $x[$k] = $from.$k } }; $x }
    $typing = Read-Typing $Paths; $fx = "$($Paths.data)\effects.hlsl"; $starts = $null -ne (Get-Block $prof 'startup') -or $prof -match '(?im)^[^#\r\n]*\bfastfetch\b'
    $look = [ordered]@{
        defaults = & $pick $d $LookKeys; root = & $pick $json $LookRoot; typing = & $pick $typing $LookTyping
        effects = $(if ($d.'experimental.pixelShaderPath' -eq $fx) { Read-Text $fx } else { '' })
        prompt = [string](Get-Block $prof 'prompt'); startup = [bool]$starts
        fastfetch = $(if ($starts) { Read-Text $Paths.fastfetch } else { '' }); ascii = $(if ($starts) { Read-Text $Paths.ascii } else { '' })
    }
    $scheme = Get-NowScheme $json; $scheme.name = $Name; $dir = Get-LookDir $Paths $Name
    Write-Text "$dir\scheme.json" (ConvertTo-Json $scheme)
    # the part a plain theme has, for when you use this one together with other options
    if (-not (Test-Path -LiteralPath "$dir\theme.json")) { Write-Text "$dir\theme.json" (ConvertTo-Json ([ordered]@{ mode = $(if ($json.theme -in 'dark', 'light') { $json.theme } else { 'dark' }); useAcrylic = [bool]$d.useAcrylic; opacity = $(if ($d.opacity) { $d.opacity } else { 100 }) })) }
    Write-Text "$dir\look.json" (ConvertTo-Json $look -Depth 20)
}

function Use-Look($Paths, $Theme) {
    try { $look = Read-Text "$($Theme.Dir)\look.json" | ConvertFrom-Json; $scheme = Read-Text "$($Theme.Dir)\scheme.json" | ConvertFrom-Json } catch { throw "The saved look '$($Theme.Name)' is damaged, so nothing was changed." }
    $json = Read-Settings $Paths; $before = @($json.profiles.list | Where-Object { $_ }).Count; $d = $json.profiles.defaults; $notes = @()
    foreach ($x in @($d, $look.defaults, $LookKeys), @($json, $look.root, $LookRoot)) {
        foreach ($k in $x[2]) { if ($x[1].PSObject.Properties[$k]) { if ($k -ne 'font' -or -not $x[1].font.face -or (Test-Font $x[1].font.face)) { Set-Prop $x[0] $k $x[1].$k } else { $notes += "The font '$($x[1].font.face)' is not installed, so your font stays the same." } } else { Remove-Prop $x[0] $k } }
    }
    Set-Scheme $json $scheme; Set-Prop $d 'colorScheme' $scheme.name
    $fx = "$($Paths.data)\effects.hlsl"
    if ($look.effects) { Set-Prop $d 'experimental.pixelShaderPath' $fx } elseif ($d.'experimental.pixelShaderPath' -eq $fx) { Remove-Prop $d 'experimental.pixelShaderPath' }
    if ($look.startup) { Hide-LoadTime $json ($Paths.profile -eq $Paths.profile7) }
    $text = ConvertTo-SettingsText $json $before

    $typing = Read-Typing $Paths
    foreach ($k in $LookTyping) { if ($look.typing.PSObject.Properties[$k]) { Set-Prop $typing $k $look.typing.$k } else { Remove-Prop $typing $k } }
    Set-TypingConfig $typing $scheme
    $old = Read-Text $Paths.profile; $prof = Set-Block (Remove-Block $old 'startup') 'prompt' $(if ($look.prompt) { $look.prompt })
    # the same rule as when a build is applied: on for suggestions, and it stays when a menu needs it
    if ($typing.suggestions -and $typing.suggestions -ne 'off') { $prof = Set-Block $prof 'typing' (Get-TypingBody) } elseif ($typing.menu -eq $false -and $typing.history -eq $false) { $prof = Set-Block $prof 'typing' $null }
    if ($look.startup -and $prof -notmatch '(?im)^[^#\r\n]*\bfastfetch\b') { $prof = Set-Block $prof 'startup' (Get-StartupBody $Paths) }

    $backup = Save-BeforeChange $Paths "Applied $($Theme.Name)"
    try {
        if ($look.effects) { Write-Text $fx $look.effects }
        Write-Text "$($Paths.data)\typing.json" (ConvertTo-Json $typing -Depth 8)
        if ($look.ascii) { Write-Text $Paths.ascii $look.ascii }
        if ($look.fastfetch) { Write-Text $Paths.fastfetch $look.fastfetch }
        if ($prof.Trim() -cne $old.Trim()) { Save-Profile $Paths $prof }
        Write-Text $Paths.settings $text
    } catch { Restore-Backup $backup; Remove-Item -LiteralPath $backup -Recurse -Force; throw "$($_.Exception.Message) Everything is as it was." }
    Write-Log $Paths "Applied $($Theme.Name)"; Update-Window $Paths
    Say "Your look '$($Theme.Name)' is back." 'Green'; foreach ($n in $notes) { Say $n 'Yellow' }; Say 'To go back: therminal undo'
}
