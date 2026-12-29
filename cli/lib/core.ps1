# Therminal core: paths, safe file writes, backups and JSON helpers.
# Keep this file plain ASCII so Windows PowerShell 5.1 reads it the same way PowerShell 7 does.

$script:Utf8 = New-Object System.Text.UTF8Encoding($false)
$script:Utf8Bom = New-Object System.Text.UTF8Encoding($true)
$script:Inv = [Globalization.CultureInfo]::InvariantCulture

function Say([string]$Text, [string]$Color = 'Gray') { Write-Host "  $Text" -ForegroundColor $Color }

# ---------- where things live ----------

# Started through therminal.cmd we are always Windows PowerShell, so look at who called us.
function Get-CallerEdition {
    if (-not $env:THERMINAL_VIA_CMD) { return $PSVersionTable.PSEdition }
    try {
        $id = $PID
        for ($i = 0; $i -lt 4; $i++) {
            $id = (Get-CimInstance Win32_Process -Filter "ProcessId=$id").ParentProcessId
            $name = (Get-Process -Id $id -ErrorAction Stop).ProcessName
            if ($name -eq 'pwsh') { return 'Core' }
            if ($name -eq 'powershell') { return 'Desktop' }
        }
    } catch { }
    return 'Desktop'
}

function Get-TherminalPaths {
    # THERMINAL_TEST_ROOT keeps test runs away from real settings
    if ($env:THERMINAL_TEST_ROOT) {
        $r = $env:THERMINAL_TEST_ROOT
        return @{ settings = "$r\settings.json"; profile = "$r\profile.ps1"; profile5 = "$r\profile.ps1"; profile7 = "$r\profile7.ps1"; fastfetch = "$r\fastfetch\config.jsonc"; ascii = "$r\fastfetch\ascii.txt"; data = "$r\data" }
    }
    $data = Join-Path $env:USERPROFILE '.therminal\data'
    $docs = [Environment]::GetFolderPath('MyDocuments')
    $name = 'Microsoft.PowerShell_profile.ps1'
    $five = Join-Path $docs "WindowsPowerShell\$name"; $seven = Join-Path $docs "PowerShell\$name"
    $ff = Join-Path $env:USERPROFILE '.config\fastfetch'
    return @{
        settings  = Find-TerminalSettings
        profile   = if ((Get-CallerEdition) -eq 'Core') { $seven } else { $five }
        profile5  = $five
        profile7  = $seven
        fastfetch = Join-Path $ff 'config.jsonc'
        ascii     = Join-Path $ff 'ascii.txt'
        data      = $data
    }
}

function Find-TerminalSettings {
    $store = Join-Path $env:LOCALAPPDATA 'Packages'
    $places = @(
        "$store\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json",
        "$env:LOCALAPPDATA\Microsoft\Windows Terminal\settings.json",
        "$store\Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe\LocalState\settings.json"
    )
    foreach ($p in $places) { if (Test-Path -LiteralPath $p) { return $p } }
    return $null
}

# ---------- reading and writing ----------

function Read-Text([string]$Path) {
    if (-not $Path -or -not (Test-Path -LiteralPath $Path)) { return '' }
    $bytes = [IO.File]::ReadAllBytes($Path)
    if ($bytes.Length -ge 2 -and (($bytes[0] -eq 0xFF -and $bytes[1] -eq 0xFE) -or ($bytes[0] -eq 0xFE -and $bytes[1] -eq 0xFF))) { return [IO.File]::ReadAllText($Path) }
    try { return (New-Object Text.UTF8Encoding($false, $true)).GetString($bytes).TrimStart([char]0xFEFF) }
    catch { return [Text.Encoding]::Default.GetString($bytes) }
}

# Fills a file in place. Windows refuses to create over a hidden file, so one that exists is emptied
# and filled again, which also keeps its attributes and links.
function Write-Bytes([string]$Path, [byte[]]$Bytes) {
    $mode = if (Test-Path -LiteralPath $Path) { [IO.FileMode]::Open } else { [IO.FileMode]::CreateNew }
    $f = New-Object IO.FileStream($Path, $mode, [IO.FileAccess]::Write, [IO.FileShare]::Read)
    try { $f.SetLength(0); $f.Write($Bytes, 0, $Bytes.Length) } finally { $f.Dispose() }
}

# Writes next to the target first, then swaps, so a crash never leaves half a file.
function Write-Text([string]$Path, [string]$Text, [switch]$Bom) {
    $dir = Split-Path -Parent $Path
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $enc = if ($Bom) { $script:Utf8Bom } else { $script:Utf8 }
    # follow links, so dotfile setups keep their link
    $real = $Path
    $item = Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
    if ($item -and $item.LinkType -eq 'SymbolicLink') { $t = @($item.Target)[0]; $real = if ([IO.Path]::IsPathRooted($t)) { $t } else { Join-Path $dir $t } }
    $tmp = "$real.therminal-tmp"
    try {
        [IO.File]::WriteAllText($tmp, $Text, $enc)
        if ([IO.File]::ReadAllText($tmp) -cne $Text) { throw "Could not write $Path correctly. Nothing was changed." }
        if (-not (Test-Path -LiteralPath $real)) { [IO.File]::Move($tmp, $real) }
        else { try { [IO.File]::Replace($tmp, $real, [NullString]::Value) } catch { Write-Bytes $real ([IO.File]::ReadAllBytes($tmp)) } }
    } finally {
        if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Force }
    }
}

# Windows Terminal allows comments and trailing commas in its settings. PowerShell 5.1 does not.
function Remove-JsonExtras([string]$Raw) {
    $strings = '"(?:[^"\\]|\\.)*"'
    $clean = [regex]::Replace($Raw, "$strings|//[^\r\n]*|/\*[\s\S]*?\*/", { param($m) if ($m.Value[0] -eq '"') { $m.Value } else { '' } })
    return [regex]::Replace($clean, "$strings|,(?=\s*[}\]])", { param($m) if ($m.Value[0] -eq '"') { $m.Value } else { '' } })
}
function ConvertFrom-LooseJson([string]$Raw) { return (Remove-JsonExtras $Raw) | ConvertFrom-Json }

function Set-Prop($Object, [string]$Name, $Value) {
    if ($Object.PSObject.Properties[$Name]) { $Object.$Name = $Value } else { $Object | Add-Member -NotePropertyName $Name -NotePropertyValue $Value }
}
function Remove-Prop($Object, [string]$Name) { if ($Object.PSObject.Properties[$Name]) { $Object.PSObject.Properties.Remove($Name) } }

# ---------- colors ----------

function Get-Rgb([string]$Hex) { $h = $Hex.TrimStart('#'); return @(0, 2, 4 | ForEach-Object { [Convert]::ToInt32($h.Substring($_, 2), 16) }) }
function Get-Light([string]$Hex) {
    $v = foreach ($c in (Get-Rgb $Hex)) { $c = $c / 255; if ($c -le 0.03928) { $c / 12.92 } else { [Math]::Pow(($c + 0.055) / 1.055, 2.4) } }
    return 0.2126 * $v[0] + 0.7152 * $v[1] + 0.0722 * $v[2]
}
# how well one color can be read on another, from 1 (not at all) to 21
function Get-Contrast([string]$A, [string]$B) { $x = Get-Light $A; $y = Get-Light $B; return ([Math]::Max($x, $y) + 0.05) / ([Math]::Min($x, $y) + 0.05) }
function Get-Mix([string]$A, [string]$B, [double]$T) {
    $x = Get-Rgb $A; $y = Get-Rgb $B
    return '#' + ((0..2 | ForEach-Object { ([int][Math]::Round($x[$_] + ($y[$_] - $x[$_]) * $T)).ToString('X2') }) -join '')
}

# ---------- backups ----------

# Every change starts here. Each file is copied, and files that do not exist yet are remembered
# as missing, so going back can remove them again.
function New-Backup($Paths, [string]$Reason, [string]$Folder) {
    New-Item -ItemType Directory -Path $Folder -Force | Out-Null
    $items = @(foreach ($id in 'settings', 'profile5', 'profile7', 'fastfetch', 'ascii', 'shader', 'typing') {
        $from = switch ($id) { 'shader' { "$($Paths.data)\effects.hlsl" } 'typing' { "$($Paths.data)\typing.json" } default { $Paths[$id] } }
        if (-not $from) { continue }
        $there = Test-Path -LiteralPath $from
        if ($there) { Copy-Item -LiteralPath $from -Destination (Join-Path $Folder $id) -Force }
        [ordered]@{ id = $id; path = $from; existed = $there }
    })
    $meta = [ordered]@{ created = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss'); reason = $Reason; items = $items }
    Write-Text (Join-Path $Folder 'backup.json') (ConvertTo-Json $meta -Depth 5)
    return $Folder
}

function Get-NewFolder([string]$Parent) {
    $base = Join-Path $Parent (Get-Date).ToString('yyyy-MM-dd_HH-mm-ss'); $path = $base; $n = 2
    while (Test-Path -LiteralPath $path) { $path = '{0}_{1:00}' -f $base, $n; $n++ }
    return $path
}

function Save-BeforeChange($Paths, [string]$Reason) {
    $original = Join-Path $Paths.data 'original'
    if (-not (Test-Path -LiteralPath "$original\backup.json")) { New-Backup $Paths 'Before Therminal changed anything' $original | Out-Null }
    $redo = Join-Path $Paths.data 'redo'
    if (Test-Path -LiteralPath $redo) { Remove-Item -LiteralPath $redo -Recurse -Force }
    return New-Backup $Paths $Reason (Get-NewFolder (Join-Path $Paths.data 'backups'))
}

function Get-Backups($Paths) {
    $dir = Join-Path $Paths.data 'backups'
    if (-not (Test-Path -LiteralPath $dir)) { return @() }
    return @(Get-ChildItem -LiteralPath $dir -Directory | Where-Object { Test-Path -LiteralPath "$($_.FullName)\backup.json" } | Sort-Object Name -Descending)
}

# $null stands for a file that is not there
function Test-SameBytes($A, $B) {
    if ($null -eq $A -or $null -eq $B) { return ($null -eq $A -and $null -eq $B) }
    return [Linq.Enumerable]::SequenceEqual([byte[]]$A, [byte[]]$B)
}
function Set-FileBytes([string]$Path, $Bytes) {
    if ($null -eq $Bytes) { if (Test-Path -LiteralPath $Path) { Remove-Item -LiteralPath $Path -Force }; return }
    $dir = Split-Path -Parent $Path
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    Write-Bytes $Path $Bytes
}

function Restore-Backup([string]$Folder) {
    $meta = Read-Text (Join-Path $Folder 'backup.json') | ConvertFrom-Json
    # check everything first, so a damaged backup changes nothing
    foreach ($i in $meta.items) {
        $copy = Join-Path $Folder $i.id
        if ($i.existed -and -not (Test-Path -LiteralPath $copy)) { throw "This backup is missing its copy of $($i.path). Nothing was changed." }
    }
    # all files or none: when one cannot be written, the ones before it go back to how they were
    $was = New-Object Collections.Generic.List[object]
    foreach ($i in $meta.items) {
        $now = $null; if (Test-Path -LiteralPath $i.path) { $now = [IO.File]::ReadAllBytes($i.path) }
        $want = $null; if ($i.existed) { $want = [IO.File]::ReadAllBytes((Join-Path $Folder $i.id)) }
        if (Test-SameBytes $now $want) { continue }
        $was.Insert(0, @{ path = $i.path; bytes = $now })
        try { Set-FileBytes $i.path $want } catch {
            $why = $_.Exception.GetBaseException().Message
            foreach ($x in $was) { try { Set-FileBytes $x.path $x.bytes } catch { } }
            throw "Could not write $($i.path). Nothing was changed. $why"
        }
    }
}

function Write-Log($Paths, [string]$Text) {
    try {
        New-Item -ItemType Directory -Path $Paths.data -Force | Out-Null
        [IO.File]::AppendAllText("$($Paths.data)\log.txt", "$((Get-Date).ToString('yyyy-MM-dd HH:mm'))  $Text`r`n", $script:Utf8)
    } catch { }
}

# ---------- the PowerShell profile ----------

$script:Blocks = @{
    prompt = @('# >>> therminal prompt >>>', '# <<< therminal prompt <<<')
    startup = @('# >>> therminal startup >>>', '# <<< therminal startup <<<')
    typing = @('# >>> therminal typing >>>', '# <<< therminal typing <<<')
}
# names used by early versions, still cleaned up
$script:OldBlocks = @{
    prompt = @('# >>> TERMINAL-THEME-PROMPT >>>', '# <<< TERMINAL-THEME-PROMPT <<<')
    typing = @('# >>> THERMINAL-AUTOCOMPLETE >>>', '# <<< THERMINAL-AUTOCOMPLETE <<<')
}

function Remove-Block([string]$Text, [string]$Name) {
    foreach ($set in $script:Blocks, $script:OldBlocks) {
        if (-not $set[$Name]) { continue }
        $a = [regex]::Escape($set[$Name][0]); $b = [regex]::Escape($set[$Name][1])
        $Text = [regex]::Replace($Text, "(?s)(\r?\n)*$a.*?$b[ \t]*(\r?\n)?", "`r`n")
    }
    return $Text.Trim("`r", "`n")
}
# $Body = $null removes the block
function Set-Block([string]$Text, [string]$Name, $Body) {
    $rest = Remove-Block $Text $Name
    if ($null -eq $Body) { if ($rest) { return "$rest`r`n" } else { return '' } }
    $block = "$($script:Blocks[$Name][0])`r`n$Body`r`n$($script:Blocks[$Name][1])`r`n"
    if ($rest) { return "$rest`r`n`r`n$block" } else { return $block }
}
function Save-Profile($Paths, [string]$Text) {
    $errs = $null; $tokens = $null
    [Management.Automation.Language.Parser]::ParseInput($Text, [ref]$tokens, [ref]$errs) | Out-Null
    if ($errs) {
        $was = $null; $old = Read-Text $Paths.profile
        [Management.Automation.Language.Parser]::ParseInput($old, [ref]$tokens, [ref]$was) | Out-Null
        if (-not $was) { throw "The new PowerShell profile would not be valid ($($errs[0].Message)). Nothing was changed." }
        throw "Your PowerShell profile already has an error on line $($was[0].Extent.StartLineNumber): $($was[0].Message). Fix that first: $($Paths.profile)"
    }
    if ($Text) { Write-Text $Paths.profile $Text -Bom } elseif (Test-Path -LiteralPath $Paths.profile) { Write-Text $Paths.profile '' }
}
# One quoted value inside a script. This also doubles the curly quotes PowerShell accepts as quotes.
function Get-Quoted([string]$Value) { return "'" + [Management.Automation.Language.CodeGeneration]::EscapeSingleQuotedStringContent($Value) + "'" }
