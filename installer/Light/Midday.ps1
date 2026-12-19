# Conversion for the single, pinned Kuziz midday ScriptData asset.
# Pointer-sized vector descriptors grow from four to eight bytes per field.
# Table keys and values are still packed 32-bit type/index pairs.
function Convert-Midday([string]$Source,[string]$Target) {
    if ((Get-FileHash -LiteralPath $Source).Hash -ne 'a8c543bf10f91e1dfff698a006fa607d76527af5155f84bbc0f05415e485b6c7'){throw 'Unknown midday file.'}
    $src=[IO.File]::ReadAllBytes($Source)
    $dst=New-Object byte[] 6004
    function Expand-Fields([int]$a,[int]$b,[int]$count,[int]$stride,[int]$pos,[int]$bias) {
        for ($i=0;$i -lt $count;$i++) {
            $v=[BitConverter]::ToUInt32($src,($a + 4*$i))
            if (($i % $stride) -eq $pos -and $v -ne 0) { $v=[uint32]($v+$bias) }
            [BitConverter]::GetBytes([uint32]$v).CopyTo($dst,($b + 8*$i))
        }
    }
    Expand-Fields 0 0 26 4 -1 0
    foreach($q in @(@(3,208),@(7,312),@(11,2312),@(23,2472))) {
        [BitConverter]::GetBytes([uint32]$q[1]).CopyTo($dst,($q[0]*8))
    }
    [Array]::Copy($src,104,$dst,208,104)
    Expand-Fields 208 312 126 2 1 608
    [Array]::Copy($src,712,$dst,1320,1148)
    Expand-Fields 1860 2472 285 5 3 1752
    [Array]::Copy($src,3000,$dst,4752,1252)
    if ($dst.Length -ne 6004 -or [BitConverter]::ToUInt64($dst,200) -ne 134217728){throw 'Midday conversion error.'}
    # Four zero bytes before the table pool give its descriptors 8-byte alignment.
    # Retain sky, fog, cubemap and the original vectors. Tune only four scalars.
    foreach($q in @(@(5,5.55),@(9,0.190),@(13,0.348),@(18,0.590))) {
        [BitConverter]::GetBytes([single]$q[1]).CopyTo($dst,(208 + 4*$q[0]))
    }
    [IO.File]::WriteAllBytes($Target,$dst)
}

