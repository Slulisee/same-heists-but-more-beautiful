# CrewPlus Blue Hour 1.0, optional graphics for CrewPlus Enhanced 2.0
[CmdletBinding()]
param(
    [ValidateSet('Install','Check','RemoveLook','Restore','Standard','BigLobby','Status')]
    [string]$Action='Check',
    [string]$GameDir,
    [string]$Cache,
    [switch]$NoLaunch
)
$ErrorActionPreference='Stop'
$ProgressPreference='SilentlyContinue'
Set-StrictMode -Version Latest
$here=$PSScriptRoot
. "$here\Archive.ps1"
$base="$here\Core\CrewPlus.ps1"
$look="$here\Look"
$utf8=New-Object Text.UTF8Encoding($false)
$steamPath=(Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue | Select-Object -ExpandProperty SteamPath -ErrorAction SilentlyContinue)
function Find-PaydayFolder {
    $libs=@($steamPath)
    if ($steamPath -and (Test-Path -LiteralPath "$steamPath\steamapps\libraryfolders.vdf")) {
        foreach ($l in [IO.File]::ReadAllLines("$steamPath\steamapps\libraryfolders.vdf")) {
            if ($l -match '"path"\s+"([^"]+)"') { $libs += $Matches[1].Replace('\\','\') }
        }
    }
    foreach ($lib in $libs) {
        if (!$lib) { continue }
        $acf="$lib\steamapps\appmanifest_218620.acf"
        if ((Test-Path -LiteralPath $acf) -and ([IO.File]::ReadAllText($acf) -match '"installdir"\s+"([^"]+)"')) {
            $p="$lib\steamapps\common\$($Matches[1])"
            if ([IO.File]::Exists("$p\PAYDAY2.exe")) { return $p }
        }
    }
    throw 'Steam did not report PAYDAY 2. Run CrewPlus.ps1 with -GameDir and the full game folder.'
}
function New-Folder([string]$Path) { [void][IO.Directory]::CreateDirectory($Path) }
function Move-ItemExact([string]$From,[string]$To) {
    if (Test-Path -LiteralPath $To) { throw "Destination occupied. Nothing overwritten at $To" }
    New-Folder ([IO.Path]::GetDirectoryName($To))
    if ([IO.Directory]::Exists($From)) { [IO.Directory]::Move($From,$To) }
    else { [IO.File]::Move($From,$To) }
}
function Assert-Stopped {
    foreach ($proc in (Get-Process -Name 'PAYDAY2','payday2_win32_release' -ErrorAction SilentlyContinue)) {
        if (!$proc.Path -or [IO.Path]::GetDirectoryName($proc.Path) -eq $game) {
            throw 'Close PAYDAY 2 first, then run this action again.'
        }
    }
}
function Get-Digest([string]$Path) {
    $sha=[Security.Cryptography.SHA256]::Create()
    $stream=[IO.File]::OpenRead([IO.Path]::GetFullPath($Path))
    try { return [BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-','').ToLowerInvariant() }
    finally { $stream.Dispose(); $sha.Dispose() }
}


if (!$GameDir) { $GameDir=Find-PaydayFolder }
$game=(Get-Item -LiteralPath $GameDir).FullName.TrimEnd('\')
if (![IO.File]::Exists("$game\PAYDAY2.exe") -or ![IO.File]::Exists("$game\assets\crates.shipping_manifest") -or ![IO.File]::Exists("$game\steam_api64.dll")) { throw 'Select the 64-bit Steam PAYDAY 2 folder.' }
if (!$Cache) { $Cache=Join-Path $env:LOCALAPPDATA 'CrewPlus\blue-hour-cache' }
$Cache=[IO.Path]::GetFullPath($Cache)
$marker="$game\CrewPlus\BlueHour.json"
$targets=@('assets\mod_overrides\CrewPlus Blue Hour','mods\Less Aliasing','CrewPlusLook','ReShade.ini','dxgi.dll')
$signature='589690208A5E52FB96980C4A6698F50ACD47C49F'
foreach ($name in @('assets','assets\mod_overrides','mods','CrewPlus')+$targets) {
    if ((Test-Path -LiteralPath "$game\$name") -and ((Get-Item -LiteralPath "$game\$name" -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw "Resolve linked path first: $name" }
}
function Get-Source($entry) {
    if ($entry.archive -notmatch '^[a-z0-9]+\.(zip|7z|rar|exe)$' -or $entry.url -notmatch '^https://(storage\.modworkshop\.net|drive\.usercontent\.google\.com|reshade\.me)/') { throw 'Unknown graphics download' }
    $dest=Join-Path $Cache $entry.archive
    Write-Host ('  {0}  [{1} files]' -f $entry.title,$entry.selected)
    Save-SHMBArchive -Package $entry -Destination $dest
}
function Get-Plan {
    $out=@{}
    foreach ($row in [IO.File]::ReadAllLines("$look\files.txt")) {
        $v=$row.Split('|')
        if ($v.Length -ne 4 -or $v[0] -notmatch '^[a-z0-9]+$' -or $v[1] -match '^\W|\.\.|[:\\]' -or $v[2] -match '\.\.|[:\\]' -or $v[2] -notmatch '^(assets/mod_overrides/CrewPlus Blue Hour/|mods/Less Aliasing/|dxgi\.dll$)' -or $v[3] -notmatch '^[0-9a-f]{64}$') { throw 'Invalid graphics file plan.' }
        if (!$out.ContainsKey($v[0])) { $out[$v[0]]=New-Object Collections.ArrayList }
        [void]$out[$v[0]].Add($v)
    }
    return $out
}
function Test-Look([string]$Root,[bool]$Deep) {
    $entries=Get-Plan
    $cnt=0
    foreach ($key in $entries.Keys) {
        foreach ($v in $entries[$key]) {
            $p=Join-Path $Root $v[2]
            if (![IO.File]::Exists($p)) { throw "Missing $p" }
            if (($Deep -or $key -eq 'reshade' -or $key -eq '37442') -and (Get-Digest $p) -ne $v[3]) { throw "Changed $p" }
            $cnt++
        }
    }
    if ((Get-Digest "$Root\CrewPlusLook\Shaders\BlueHour.fx") -ne (Get-Digest "$look\BlueHour.fx") -or (Get-Digest "$Root\assets\mod_overrides\CrewPlus Blue Hour\main.xml") -ne (Get-Digest "$look\main.xml")) { throw 'Changed shader or asset registration.' }
    if (![IO.File]::Exists("$Root\ReShade.ini") -or ![IO.File]::Exists("$Root\CrewPlusLook\BlueHour.ini")) { throw 'Missing shader settings.' }
    Write-Output "PASS | Blue Hour | $cnt source files | standard ReShade x64 and custom preset present"
}
function Install-Look {
    if (Test-Path -LiteralPath $marker) { & $base -Action Check -GameDir $game; Test-Look $game $true; return }
    foreach ($rel in $targets+@('ReShade.log','d3d11.dll','ReShadePreset.ini','ReShade64.dll','reshade-shaders')) {
        if (Test-Path -LiteralPath "$game\$rel") { throw "Graphics files already present. Left intact: $rel" }
    }
    $installed=[IO.File]::Exists("$game\CrewPlus\Enhanced\installed.json")
    if ($installed) { & $base -Action Check -GameDir $game }
    else { & $base -Action Prefetch -GameDir $game }
    $catalog=[IO.File]::ReadAllText("$look\sources.json") | ConvertFrom-Json
    $plan=Get-Plan
    $tools=Get-SHMBExtractors
    if ($catalog.Count -ne $plan.Count) { throw 'Incomplete source list.' }
    $tmp=Join-Path $game ('.bh'+[guid]::NewGuid().ToString('N').Substring(0,7))
    $build="$tmp\b"
    $done=@()
    $clean=$true
    New-Folder $Cache
    [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
    New-Folder $build
    try {
        Write-Host 'Preparing Blue Hour. First graphics download is about 1.07 GiB.'
        # Try the problematic particle RAR first, before downloading the large texture packs.
        foreach ($entry in (@($catalog | Where-Object { $_.id -eq '37435' }) + @($catalog | Where-Object { $_.id -ne '37435' }))) {
            $arc=Get-Source $entry
            $id=$entry.id
            if (!$plan.ContainsKey($id) -or $plan[$id].Count -ne $entry.selected) { throw "Missing entries for $id" }
            $paths=@($plan[$id] | ForEach-Object { $_[1] })
            $raw=Expand-SHMBArchive -Archive $arc -Destination "$tmp\$id" -Paths $paths -Tools $tools
            foreach ($v in $plan[$id]) { Move-ItemExact "$raw\$($v[1])" "$build\$($v[2])" }
        }
        foreach ($f in @("$Cache\reshade.exe","$build\dxgi.dll")) {
            $cert=(Get-AuthenticodeSignature -LiteralPath $f).SignerCertificate
            if (!$cert -or $cert.Thumbprint -ne $signature) { throw 'Unexpected ReShade publisher.' }
        }
        New-Folder "$build\CrewPlusLook\Shaders"
        New-Folder "$build\CrewPlusLook\Textures"
        New-Folder "$build\CrewPlusLook\Cache"
        [IO.File]::Copy("$look\BlueHour.fx","$build\CrewPlusLook\Shaders\BlueHour.fx")
        [IO.File]::Copy("$look\BlueHour.ini","$build\CrewPlusLook\BlueHour.ini")
        [IO.File]::Copy("$look\ReShade.ini","$build\ReShade.ini")
        [IO.File]::Copy("$look\main.xml","$build\assets\mod_overrides\CrewPlus Blue Hour\main.xml")
        Test-Look $build $true
        if (!$installed) { & $base -Action Install -GameDir $game }
        Assert-Stopped
        $data=@{edition='CP-BH-1';exe=(Get-Digest "$game\PAYDAY2.exe");renderer=(Get-Digest "$build\dxgi.dll")} | ConvertTo-Json
        [IO.File]::WriteAllText("$build\marker.json",$data,$utf8)
        $clean=$false
        foreach ($rel in $targets) {
            Move-ItemExact "$build\$rel" "$game\$rel"
            $done+=$rel
        }
        Test-Look $game $false
        Move-ItemExact "$build\marker.json" $marker
        $clean=$true
    } catch {
        foreach ($rel in $done) { Move-ItemExact "$game\$rel" "$build\$rel" }
        $clean=$true
        throw
    } finally {
        if ($clean -and [IO.Directory]::Exists($tmp) -and [IO.Path]::GetDirectoryName($tmp) -eq $game -and [IO.Path]::GetFileName($tmp) -match '^\.bh[a-f0-9]{7}$') { [IO.Directory]::Delete($tmp,$true) }
        elseif (!$clean) { Write-Warning "Recovery files remain in $tmp" }
    }
    Write-Output 'READY | Blue Hour installed | Scroll Lock toggles the shader | Shift+F7 opens ReShade'
}
function Remove-Look {
    if (![IO.File]::Exists($marker)) { throw 'No active Blue Hour installation was found.' }
    $d=[IO.File]::ReadAllText($marker) | ConvertFrom-Json
    if ($d.edition -ne 'CP-BH-1') { throw 'Unrecognized graphics installation.' }
    if ([IO.File]::Exists("$game\dxgi.dll") -and (Get-Digest "$game\dxgi.dll") -ne $d.renderer) { throw 'The ReShade DLL was changed separately. Review it before removing this install.' }
    $archive=Join-Path $game ('Blue-Hour-Retired-'+[guid]::NewGuid().ToString('N').Substring(0,8))
    $done=@()
    try {
        foreach ($rel in $targets+@('ReShade.log')) {
            if (Test-Path -LiteralPath "$game\$rel") {
                Move-ItemExact "$game\$rel" "$archive\$rel"
                $done+=$rel
            }
        }
        Move-ItemExact $marker "$archive\BlueHour.json"
    } catch {
        foreach ($rel in $done) { Move-ItemExact "$archive\$rel" "$game\$rel" }
        throw
    }
    Write-Output 'RESTORED | Blue Hour graphics archived | original CrewPlus gameplay profiles retained'
}
if ($Action -eq 'Status') { & $base -Action Status -GameDir $game; Write-Output "Blue Hour active = $([IO.File]::Exists($marker))"; return }
if ($Action -eq 'Check') {
    & $base -Action Check -GameDir $game
    if ([IO.File]::Exists($marker)) { Test-Look $game $true } else { Write-Output 'Blue Hour graphics are off' }
    return
}
Assert-Stopped
if ($Action -eq 'Install') { Install-Look; return }
if ($Action -eq 'RemoveLook') { Remove-Look; return }
if ($Action -eq 'Restore') {
    if ([IO.File]::Exists($marker)) { Remove-Look }
    & $base -Action Restore -GameDir $game
    return
}
if ([IO.File]::Exists($marker)) { Test-Look $game $false }
& $base -Action $Action -GameDir $game -NoLaunch:$NoLaunch
