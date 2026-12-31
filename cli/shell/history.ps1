# A build from the studio is one very long command. PowerShell remembers it, and then typing "therminal"
# suggests all of it and fills the screen. This takes those commands, and only those, out of your history.
# Turn it off with: therminal --apply -TidyHistory off

# Out of the file every PowerShell window shares, so no new window ever learns them
function global:Clear-TherminalFile([string]$File) {
    try {
        if (-not $File -or -not [IO.File]::Exists($File)) { return }
        $was = New-Object IO.FileInfo $File; $size = $was.Length; $time = $was.LastWriteTimeUtc
        $code = New-Object Text.UTF8Encoding($false, $true); $text = $code.GetString([IO.File]::ReadAllBytes($File))
        # a line after one that ends in ` belongs to a longer command, so it stays
        $new = [regex]::Replace($text, '(?m)(?<!`\r?\n)^[ \t]*therminal(\.cmd|\.ps1)?[ \t][^\r\n]{150,}(\r?\n|\z)', '')
        if ($new.Length -eq $text.Length) { return }
        $tmp = "$File.therminal"; [IO.File]::WriteAllText($tmp, $new, $code)
        # another window may have saved a command in the meantime. Then the next time is early enough
        $now = New-Object IO.FileInfo $File
        if ($now.Length -eq $size -and $now.LastWriteTimeUtc -eq $time) { [IO.File]::Replace($tmp, $File, [NullString]::Value) } else { [IO.File]::Delete($tmp) }
    } catch { if ($tmp) { try { [IO.File]::Delete($tmp) } catch { } } }
}
# Out of this window's memory. $Test says which commands go
function global:Clear-TherminalMemory([scriptblock]$Test) {
    try {
        $t = 'Microsoft.PowerShell.PSConsoleReadLine' -as [type]; if (-not $t) { return }
        $f = [Reflection.BindingFlags]'NonPublic,Static,Instance'
        $me = $t.GetField('_singleton', $f).GetValue($null); $h = $t.GetField('_history', $f).GetValue($me); $at = $t.GetField('_currentHistoryIndex', $f)
        # not while you are looking through your history
        if (-not $h -or $at.GetValue($me) -ne $h.Count) { return }
        $all = $h.ToArray(); $keep = @(foreach ($x in $all) { if ($x.CommandLine.Length -lt 20 -or -not (& $Test $x.CommandLine)) { $x } })
        if ($keep.Count -ne $all.Count) { $h.Clear(); foreach ($x in $keep) { $h.Enqueue($x) }; $at.SetValue($me, $h.Count) }
    } catch { }
}
function global:Test-TherminalLong([string]$Line) { return $Line.Length -gt 160 -and $Line -match '^\s*therminal(\.cmd|\.ps1)?\s' }
