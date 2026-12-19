# Same heists but more beautiful | Windows Steam x64 | installer 1.4, visual layer 1.1
[CmdletBinding()]
param(
    [ValidateSet('Install','Status','Check','UndoLight','RemoveGraphics','Restore','BigLobby','Standard')]
    [string]$Action='Status',
    [string]$GameDir,
    [string]$Cache,

    [switch]$NoLaunch
)
$ErrorActionPreference='Stop'
$root=$PSScriptRoot
. "$root\Foundation\Archive.ps1"
$base="$root\Foundation\BlueHour.ps1"
if (!$GameDir) {
    $steam=(Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue).SteamPath
    $libs=@($steam,"${env:ProgramFiles(x86)}\Steam")
    if ($steam -and (Test-Path -LiteralPath "$steam\steamapps\libraryfolders.vdf")) {
        foreach ($l in [IO.File]::ReadAllLines("$steam\steamapps\libraryfolders.vdf")) {
            if ($l -match '"path"\s+"([^"]+)"') { $libs += $Matches[1].Replace('\\','\') }
        }
    }
    foreach ($lib in $libs) {
        if (!$lib){continue}
        $acf="$lib\steamapps\appmanifest_218620.acf"
        if ((Test-Path -LiteralPath $acf) -and ([IO.File]::ReadAllText($acf) -match '"installdir"\s+"([^"]+)"')){
            $p="$lib\steamapps\common\$($Matches[1])"
            if ([IO.File]::Exists("$p\PAYDAY2.exe")) { $GameDir=$p;break }
        }
    }
}
if (!$GameDir) {throw 'Steam could not find PAYDAY 2. Drag the Steam PAYDAY 2 game folder containing PAYDAY2.exe onto the launcher and try again.'}
$game=(Get-Item -LiteralPath $GameDir).FullName

$light="$root\Light"
. "$light\Midday.ps1"
$marker="$game\CrewPlus\SHMB-Light"
$over="assets\mod_overrides\SHMB Light"
$shader='CrewPlusLook\Shaders'
$items=@($over,"$shader\SHMB.fx","$shader\SHMBContact.fx",'CrewPlusLook\SHMB.ini','CrewPlus\SHMB-Light')
$utf=New-Object Text.UTF8Encoding($false)
$dayHash='304047b6aaf2286dec52b755c56dc52702c7464c2cbb2f3427ca51c2d556640a'
$rows=@(foreach($line in [IO.File]::ReadAllLines("$light\files.txt")) {
    if($line -notmatch '^(28580|38891|28258)\|((units|environments)/[a-zA-Z0-9_/-]+\.(texture|environment))\|([a-f0-9]{64})$'){throw "Invalid selected path $line"}
    [pscustomobject]@{source=$Matches[1]; path=$Matches[2]; hash=$Matches[5]}
})
if ($rows.Count -ne 116 -or @($rows.path|Sort-Object -Unique).Count -ne 116){throw 'Invalid selection.'}
function New-Dir([string]$p){ [void][IO.Directory]::CreateDirectory($p) }
function Place([string]$src,[string]$dst){
    if (Test-Path -LiteralPath $dst){throw "Existing path at $dst"}
    New-Dir ([IO.Path]::GetDirectoryName($dst))
    if ([IO.Directory]::Exists($src)){[IO.Directory]::Move($src,$dst)}else{[IO.File]::Move($src,$dst)}
}
function Assert-Hash([string]$p,[string]$h){
    if(![IO.File]::Exists($p) -or (Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash -ne $h){throw "Unexpected file: $p"}
}
function Test-Ownership {
    $dirs=@(Get-ChildItem -LiteralPath "$game\assets\mod_overrides","$game\mods" -Directory | Where-Object {$_.FullName -ne "$game\$over"})
    foreach ($r in $rows) {
        foreach ($dir in $dirs){
            if([IO.File]::Exists("$($dir.FullName)\$($r.path)") -or [IO.File]::Exists("$($dir.FullName)\assets\$($r.path)")){throw "Texture or environment already supplied by $($dir.Name): $($r.path)"}
        }
    }
}
function Test-Layer([string]$where,[bool]$deep) {
    $state="$where\CrewPlus\SHMB-Light"
    if(![IO.File]::Exists("$state\original.ini")){throw 'Missing ReShade settings backup.'}
    Assert-Hash "$state\original.ini" ([IO.File]::ReadAllText("$state\original.sha256").Trim())
    foreach ($n in 'SHMB.fx','SHMBContact.fx'){Assert-Hash "$where\$shader\$n" (Get-FileHash -LiteralPath "$light\$n").Hash}
    if (![IO.File]::Exists("$where\CrewPlusLook\SHMB.ini")){throw 'Missing SHMB preset.'}
    $list=@(Get-ChildItem -LiteralPath "$where\$over" -File -Recurse -Force)
    if ($list.Count -ne $rows.Count){throw 'Unexpected art file count.'}
    foreach($r in $rows){
        $p="$where\$over\$($r.path)"
        if(![IO.File]::Exists($p)){throw "Missing $p"}
        if($r.source -eq '28580'){Assert-Hash $p $dayHash}
        elseif($deep){Assert-Hash $p $r.hash}
    }
    if ($deep) {Test-Ownership}
    $cfg=[IO.File]::ReadAllText("$where\ReShade.ini")
    if ($cfg -notmatch '(?im)^PresetPath=.*[\\/]SHMB\.ini\s*$'){Write-Warning 'An alternate preset is selected.'}
    Write-Output 'PASS | SHMB 1.4 | 115 textures, x64 midday, two shaders, original settings retained'
}
function Get-Archive($s) {
    if ($s.url -notmatch '^https://storage\.modworkshop\.net/mods/files/' -or $s.file -notmatch '^\d+\.(rar|zip)$') { throw 'Invalid archive URL or name.' }
    Save-SHMBArchive -Package $s -Destination (Join-Path $Cache $s.file) -UseCurl
}
function Install-Layer {
    if([IO.Directory]::Exists($marker)){Test-Layer $game $true;return}
    if (Test-Path -LiteralPath "$game\CrewPlus\SHMB.json"){throw 'Remove the retired Gigapixel preview with its own launcher first.'}
    foreach ($rel in $items){if(Test-Path -LiteralPath "$game\$rel"){throw "Occupied: $rel"}}
    Test-Ownership
    $orig=[IO.File]::ReadAllText("$game\ReShade.ini")
    if ($orig -notmatch '(?im)^PresetPath=\.\\CrewPlusLook\\BlueHour\.ini\r?$' -or $orig -notmatch '(?im)^EffectSearchPaths=.*CrewPlusLook\\Shaders'){throw 'Custom shader configuration detected. Preserved as found.'}
    $id=[guid]::NewGuid().ToString('N').Substring(0,8)
    $tmp="$game\.sl$id"
    $state="$tmp\CrewPlus\SHMB-Light"
    New-Dir $state
    New-Dir "$tmp\$over"
    New-Dir "$tmp\$shader"
    [IO.File]::Copy("$game\ReShade.ini","$state\original.ini")
    [IO.File]::WriteAllText("$state\original.sha256",(Get-FileHash -LiteralPath "$state\original.ini").Hash,$utf)
    [IO.File]::WriteAllText("$tmp\ReShade.ini",$orig.Replace('.\CrewPlusLook\BlueHour.ini','.\CrewPlusLook\SHMB.ini'),$utf)
    [IO.File]::Copy("$light\SHMB.ini","$tmp\CrewPlusLook\SHMB.ini")
    foreach ($n in 'SHMB.fx','SHMBContact.fx'){[IO.File]::Copy("$light\$n","$tmp\$shader\$n")}
    $tools=Get-SHMBExtractors
    foreach($s in ([IO.File]::ReadAllText("$light\sources.json") | ConvertFrom-Json)){
        $arc=Get-Archive $s
        $selected=@($rows | Where-Object {$_.source -eq $s.id})
        $paths=@($selected | ForEach-Object { $s.folder+'/'+$_.path })
        $raw=Expand-SHMBArchive -Archive $arc -Destination "$tmp\$($s.id)" -Paths $paths -Tools $tools -Selective
        foreach($r in $selected){
            $from="$raw\$($s.folder)\$($r.path)"
            $file="$tmp\$over\$($r.path)"
            Assert-Hash $from $r.hash
            Place $from $file
            if ($s.id -eq '28580'){
                Place $file "$tmp\midday32.dat"
                Convert-Midday "$tmp\midday32.dat" $file
            }
        }
    }
    Test-Layer $tmp $true
    if (Get-Process PAYDAY2 -ErrorAction SilentlyContinue){throw 'Close the game before activation.'}
    $done=@()
    try {
        foreach($rel in $items){Place "$tmp\$rel" "$game\$rel";$done+=@($rel)}
        [IO.File]::Replace("$tmp\ReShade.ini","$game\ReShade.ini","$tmp\before.ini")
    } catch {
        foreach($rel in $done){ Place "$game\$rel" "$tmp\$rel" }
        throw
    }
    Test-Layer $game $true
    Write-Output 'READY | SHMB 1.4 | AO is optional and off. Scroll Lock toggles effects.'
}
function Undo-Layer {
    if(![IO.Directory]::Exists($marker)){Write-Output 'SHMB Light already off';return}
    Assert-Hash "$marker\original.ini" ([IO.File]::ReadAllText("$marker\original.sha256").Trim())
    $ret="$game\SHMB-Light-Retired-$([guid]::NewGuid().ToString('N').Substring(0,10))"
    New-Dir $ret
    [IO.File]::Copy("$marker\original.ini","$ret\restore.ini")
    $done=@()
    try {
        foreach($rel in $items){if(Test-Path -LiteralPath "$game\$rel"){Place "$game\$rel" "$ret\$rel";$done+=@($rel)}}
        [IO.File]::Replace("$ret\restore.ini","$game\ReShade.ini","$ret\ReShade.ini")
    } catch {
        foreach($rel in $done){Place "$ret\$rel" "$game\$rel"}
        throw
    }
    Write-Output "RESTORED | Blue Hour 1.0 | 1.1 files archived at $ret"
}
if (!$Cache){$Cache=Join-Path $env:LOCALAPPDATA 'SHMB\Light11'}
$Cache=[IO.Path]::GetFullPath($Cache)
if (![IO.File]::Exists("$game\PAYDAY2.exe")){throw 'Invalid game folder.'}
if($Action -eq 'Status'){
    & $base -Action Status -GameDir $game
    Write-Output "SHMB 1.4 | light layer active = $([IO.Directory]::Exists($marker))"
    return
}
if($Action -eq 'Check'){
    & $base -Action Check -GameDir $game
    if([IO.Directory]::Exists($marker)){Test-Layer $game $true}else{Write-Output 'SHMB Light off'}
    return
}
if(Get-Process PAYDAY2 -ErrorAction SilentlyContinue){throw 'Close PAYDAY 2 first.'}
if ($Action -eq 'Install'){
    & $base -Action Install -GameDir $game
    Install-Layer
    return
}
if ($Action -in 'UndoLight','RemoveGraphics','Restore'){
    Undo-Layer
    if($Action -eq 'UndoLight'){return}
    if($Action -eq 'RemoveGraphics'){& $base -Action RemoveLook -GameDir $game;return}
    & $base -Action Restore -GameDir $game
    return
}
if([IO.Directory]::Exists($marker)){Test-Layer $game $false}
& $base -Action $Action -GameDir $game -NoLaunch:$NoLaunch
