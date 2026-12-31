# The fonts in the studio. The ones Windows does not have come from one fixed release of Nerd Fonts, for this user only.
# Nothing is downloaded without a yes, and a file that is not exactly the one we know is thrown away.
$FontRelease = 'https://github.com/ryanoasis/nerd-fonts/releases/download/v3.5.1'

function Get-StudioFonts { return @((Read-Text "$PSScriptRoot\assets\fonts.json" | ConvertFrom-Json) | ForEach-Object { $_ }) }
function Find-StudioFont([string]$Name) {
    $want = $Name -replace '[\s_-]', ''
    $all = @(Get-StudioFonts); $hit = @($all | Where-Object { ($_.name -replace '\s', '') -eq $want -or ($_.face -replace '\s', '') -eq $want })
    if (-not $hit.Count -and $want) { $hit = @($all | Where-Object { ($_.name -replace '\s', '').ToLower().Contains($want.ToLower()) }) }
    if ($hit.Count -eq 1) { return $hit[0] }
    return $null
}

function Get-FileFrom([string]$Url, [string]$To) {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    $w = New-Object Net.WebClient
    try { $w.DownloadFile($Url, $To) } finally { $w.Dispose() }
}

function Install-StudioFont($Font) {
    $test = $env:THERMINAL_TEST_ROOT
    $dir = if ($test) { "$test\fonts" } else { "$env:LOCALAPPDATA\Microsoft\Windows\Fonts" }
    $tmp = Join-Path ([IO.Path]::GetTempPath()) ('therminal-font-' + [Guid]::NewGuid().ToString('N')); New-Item -ItemType Directory $tmp | Out-Null
    try {
        Write-Host "  Getting $($Font.name), $($Font.mb) MB. This can take a minute." -ForegroundColor Gray
        $from = if ($env:THERMINAL_FONTS) { $env:THERMINAL_FONTS } else { $FontRelease }
        try { Get-FileFrom "$from/$($Font.zip).zip" "$tmp\f.zip" } catch { throw "The font could not be downloaded: $($_.Exception.GetBaseException().Message)" }
        $file = [IO.File]::OpenRead("$tmp\f.zip"); $sha = [Security.Cryptography.SHA256]::Create()
        try { $got = [BitConverter]::ToString($sha.ComputeHash($file)).Replace('-', '') } finally { $file.Close(); $sha.Dispose() }
        if ($got -ne $Font.sha256) { throw 'The font that arrived is not the one we expected, so it was thrown away.' }

        Add-Type -AssemblyName System.IO.Compression.FileSystem, System.Drawing
        if (-not $test -and -not ('Therminal.Gdi' -as [type])) { Add-Type -Namespace Therminal -Name Gdi -MemberDefinition '[DllImport("gdi32.dll", CharSet = CharSet.Unicode)] public static extern int AddFontResource(string file);' }
        New-Item -ItemType Directory $dir -Force | Out-Null
        $start = ($Font.face -replace '\s', '') + '-'; $n = 0
        $zip = [IO.Compression.ZipFile]::OpenRead("$tmp\f.zip")
        try {
            foreach ($e in $zip.Entries) {
                # only the plain file name is used, so nothing can land outside the folder
                if (-not $e.Name.StartsWith($start, [StringComparison]::OrdinalIgnoreCase) -or $e.Name -notmatch '^[\w-]+\.(ttf|otf)$') { continue }
                $to = "$dir\$($e.Name)"
                if (-not (Test-Path -LiteralPath $to)) { [IO.Compression.ZipFileExtensions]::ExtractToFile($e, $to) }
                if (-not $test) {
                    New-ItemProperty 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts' -Name "$([IO.Path]::GetFileNameWithoutExtension($e.Name)) (TrueType)" -Value $to -PropertyType String -Force | Out-Null
                    [void][Therminal.Gdi]::AddFontResource($to)
                }
                $n++
            }
        } finally { $zip.Dispose() }
        if (-not $n) { throw 'The download has no files for this font.' }
    } finally { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }
}

function Test-IconFont([string]$Face) { return $Face -match ' (Nerd Font|NF|NFM|NFP)( |$)' }
# Icons are special characters that only Nerd Fonts have. Fastfetch can also add its own, and then the file only says so.
function Test-Icons([string]$Config) { return $Config -match '[\ue000-\uf8ff]' -or $Config -match '"type"\s*:\s*"(icon|both)(-\d)?"' }
# Offers a font with icons when the startup screen has them and the font does not. Gives back the font to use, or nothing.
function Get-IconFont([string]$Config, [string]$Face, $Ask) {
    if ((Test-IconFont $Face) -or -not (Test-Icons $Config)) { return $null }
    $all = @(Get-StudioFonts | Where-Object { $_.icons }); $like = Find-StudioFont $Face
    # the same font with icons when there is one, or else the first one you already have
    $pick = @($all | Where-Object { $like -and $_.name -eq $like.name }) + @($all | Where-Object { Test-Font $_.face }) + $all | Select-Object -First 1
    if (-not (& $Ask "Your startup screen has icons, and $(if ($Face) { $Face } else { 'your font' }) cannot show them. Use $($pick.name) instead?")) { return $null }
    return $pick.face
}

# Makes sure the font a look asks for is here. $Ask gets the question and answers $true or $false.
# Says $true when the font can be used now.
function Confirm-Font([string]$Face, $Ask) {
    if (Test-Font $Face) { return $true }
    $font = Find-StudioFont $Face
    if (-not $font -or -not $font.zip -or $font.face -ne $Face) { return $false }
    if (-not (& $Ask "This look uses the font $($font.name), which is not on this PC. Download it from Nerd Fonts ($($font.mb) MB)?")) { return $false }
    try { Install-StudioFont $font } catch { Write-Host "  $($_.Exception.Message) Your font stays the same." -ForegroundColor Yellow; return $false }
    Write-Host "  $($font.name) is installed. If it does not show yet, close every Windows Terminal window and open it again." -ForegroundColor Green
    return $true
}
