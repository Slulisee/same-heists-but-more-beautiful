# CrewPlus Enhanced 2.0 | PAYDAY 2 Windows x64, Steam, Update 250
[CmdletBinding()]
param(
    [ValidateSet('Install','Check','Standard','BigLobby','Restore','Status','UndoEnhancements','Prefetch')]
    [string]$Action='Check',
    [string]$GameDir,
    [string]$Cache,
    [switch]$NoLaunch
)
$ErrorActionPreference='Stop'
$ProgressPreference='SilentlyContinue'
Set-StrictMode -Version Latest
. "$PSScriptRoot\..\Archive.ps1"
Add-Type -AssemblyName System.IO.Compression.FileSystem
$utf8=New-Object Text.UTF8Encoding($false)
$items=@('mods','assets\mod_overrides','WSOCK32.dll','WSOCK32.dll.sig','sigcache_PAYDAY2.db')
$big='Biglobby-3-1.0.2'
$hud='VanillaHUD Plus'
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
function Get-Archive($pkg) {
    if ($pkg.url -notmatch '^https://(storage\.modworkshop\.net|github\.com|gitlab\.com)/') { throw 'Unexpected download host.' }
    $key=$pkg.key
    if ($key -in '31915','23732') { $key+='-'+$pkg.version }
    if ($key -notmatch '^[a-zA-Z0-9._-]+$') { throw 'Unexpected cache key.' }
    Save-SHMBArchive -Package $pkg -Destination (Join-Path $Cache ($key+'.zip'))
}
function Edit-Once([string]$File,[string]$Find,[string]$Replace) {
    $s=[IO.File]::ReadAllText($File)
    if ([regex]::Matches($s,[regex]::Escape($Find)).Count -ne 1) { throw "Unexpected source in $File" }
    [IO.File]::WriteAllText($File,$s.Replace($Find,$Replace),$utf8)
}
function Get-Profile {
    if ((Test-Path -LiteralPath "$game\mods\$big") -and (Test-Path -LiteralPath "$state\$hud") -and !(Test-Path -LiteralPath "$game\mods\$hud")) { return 'BigLobby' }
    if ((Test-Path -LiteralPath "$game\mods\$hud") -and (Test-Path -LiteralPath "$state\$big") -and !(Test-Path -LiteralPath "$game\mods\$big")) { return 'Standard' }
    throw 'Incomplete profile. Check the mods and CrewPlus folders before using Restore.'
}
function Test-Pack {
    $profile=Get-Profile
    $b="$state\$big"
    $v="$game\mods\$hud"
    if ($profile -eq 'BigLobby') { $b="$game\mods\$big"; $v="$state\$hud" }
    $files=@("$game\WSOCK32.dll","$game\WSOCK32.dll.sig","$game\mods\base\base.lua","$game\mods\base\wren\base.wren",
        "$game\mods\BeardLib\main.xml","$game\mods\Better Assault Indicator\supermod.xml","$game\mods\Unique Loot 2\supermod.xml",
        "$game\assets\mod_overrides\Visual Fixes & Tweaks\main.xml","$v\mod.txt","$b\mod.txt","$b\supermod.xml","$b\biglobby_tweak.xml","$b\hooks.xml")
    foreach ($f in $files) { if (![IO.File]::Exists($f)) { throw "Missing $f" } }
    $lock=Get-Content -Raw -LiteralPath "$PSScriptRoot\checks.json" | ConvertFrom-Json
    if ((Get-Digest "$game\WSOCK32.dll") -ne $lock.loader -or (Get-Digest "$game\WSOCK32.dll.sig") -ne $lock.signature) { throw 'SuperBLT differs from the tested version.' }
    if ((Get-Digest "$game\mods\The Fixes\supermod.xml") -notin @($lock.fixes,$lock.legacyFixes) -or (Get-Digest "$v\lua\MenuTweaks.lua") -ne $lock.hud) { throw 'An Update 250 compatibility edit is missing or changed.' }
    if ((Get-Digest "$game\assets\mod_overrides\Visual Fixes & Tweaks\main.xml") -ne $lock.visual) { throw 'The visual fixes manifest changed.' }
    if ((Get-Digest "$b\biglobby_tweak.xml") -ne $lock.network -or (Get-Digest "$b\lua\_custom\biglobby_globals.lua") -ne $lock.globals) { throw 'The BigLobby release changed.' }
    $settings=Get-Content -LiteralPath "$game\mods\saves\big_lobby_new.json" -Raw | ConvertFrom-Json
    if ($settings.lobby_size -lt 5) { Write-Warning 'BigLobby is set to four or fewer slots. Check Options > Mod Options > BigLobby.' }
    Write-Output "PASS | $profile | BigLobby preset $($settings.lobby_size) slots | bot limit $($settings.num_bots) | loader, network, menu patches and mod entries verified"
}
function Install-Pack {
    if (Test-Path -LiteralPath $state) {
        if (!(Test-Path -LiteralPath "$state\installed.json")) { throw "A folder already exists at $state. Inspect it before continuing." }
        Test-Pack
        Write-Host 'Already installed. Use a Play launcher to switch modes.'
        return
    }
    if (Test-Path -LiteralPath "$game\IPHLPAPI.dll") { throw 'Legacy IPHLPAPI.dll detected. Resolve the legacy mod loader before installing.' }
    if (!$Cache) { $script:Cache=Join-Path $env:LOCALAPPDATA 'CrewPlus\cache-1' }
    $script:Cache=[IO.Path]::GetFullPath($Cache)
    New-Folder $Cache
    [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
    $catalog=Get-Content -Raw -LiteralPath "$PSScriptRoot\sources.json" | ConvertFrom-Json
    $tmp=Join-Path $game ('.cp'+[guid]::NewGuid().ToString('N').Substring(0,7))
    $build="$tmp\b"
    Write-Host "Preparing PAYDAY 2 in $game"
    Write-Host 'Fetching and verifying nine archives (344 MiB on a new install).'
    New-Folder "$build\mods\saves"
    New-Folder "$build\assets"
    New-Folder "$build\CrewPlus\Original"
    $old=@()
    $new=@()
    $canClean=$true
    try {
        foreach ($pkg in $catalog) {
            $arc=Get-Archive $pkg
            $dest="$build\mods"
            if ($pkg.key -eq 'loader') { $dest="$tmp\d" }
            if ($pkg.key -eq '37161') { $dest="$tmp\v" }
            if ($pkg.key -eq 'vhpin') { $dest="$build\CrewPlus" }
            [IO.Compression.ZipFile]::ExtractToDirectory($arc,$dest)
        }
        Move-ItemExact "$tmp\v" "$build\assets\mod_overrides"
        foreach ($name in @('WSOCK32.dll','WSOCK32.dll.sig')) { Move-ItemExact "$tmp\d\$name" "$build\$name" }
        # The Fixes 33.2 removed the redundant daily hook upstream.
        $fixesFile="$build\mods\The Fixes\supermod.xml"
        $releaseChecks=Get-Content -Raw -LiteralPath "$PSScriptRoot\checks.json" | ConvertFrom-Json
        if ((Get-Digest $fixesFile) -ne $releaseChecks.fixes) { throw 'Unexpected The Fixes 33.2 manifest.' }
        Edit-Once "$build\CrewPlus\$hud\lua\MenuTweaks.lua" 'pairs(w_data.mini_icons) do' 'pairs(w_data.mini_icons or {}) do'
        Edit-Once "$build\assets\mod_overrides\Visual Fixes & Tweaks\main.xml" '<hook file="playerstandard.lua" source_file="lib/units/beings/player/states/playerstandard"/>' '<!-- CrewPlus: inactive sight fix had three callbacks with no function. -->'
        Edit-Once "$build\mods\$big\lua\_custom\biglobby_globals.lua" 'if protocol == nil or protocol == "STEAM" then' 'if rawget(_G, "IS_STEAM_MM") or protocol == nil or protocol == "STEAM" then'
        foreach ($file in @('big_lobby_new.json','VanillaHUD_v3.json','The Fixes.txt')) {
            $s=[IO.File]::ReadAllText("$PSScriptRoot\$file")
            $null=ConvertFrom-Json $s
            [IO.File]::WriteAllText("$build\mods\saves\$file",$s,$utf8)
        }
        Assert-Stopped
        $canClean=$false
        foreach ($name in $items) {
            if (Test-Path -LiteralPath "$game\$name") {
                Move-ItemExact "$game\$name" "$build\CrewPlus\Original\$name"
                $old+=$name
            }
        }
        $record=@{edition='CP-250-1'; original=$old; executable=(Get-Digest "$game\PAYDAY2.exe")} | ConvertTo-Json
        [IO.File]::WriteAllText("$build\CrewPlus\installed.json",$record,$utf8)
        foreach ($name in @('mods','assets\mod_overrides','WSOCK32.dll.sig','WSOCK32.dll','CrewPlus')) {
            Move-ItemExact "$build\$name" "$game\$name"
            $new+=$name
        }
        Test-Pack
        $canClean=$true
    } catch {
        [array]::Reverse($new)
        foreach ($name in $new) { Move-ItemExact "$game\$name" "$build\$name" }
        foreach ($name in $old) { Move-ItemExact "$build\CrewPlus\Original\$name" "$game\$name" }
        $canClean=$true
        throw
    } finally {
        if ([IO.Path]::GetDirectoryName($tmp) -eq $game -and ([IO.Path]::GetFileName($tmp) -match '^\.cp[a-f0-9]{7}$') -and [IO.Directory]::Exists($tmp)) {
            if ($canClean) { [IO.Directory]::Delete($tmp,$true) }
            else { Write-Warning "Recovery folder retained at $tmp" }
        }
    }
    Write-Host 'Base installation complete.'
}

function Restore-Pack {
    $record=Get-Content -Raw -LiteralPath "$state\installed.json" | ConvertFrom-Json
    if ($record.edition -ne 'CP-250-1') { throw 'Unrecognized backup.' }
    foreach ($name in $record.original) {
        if ($name -notin $items -or !(Test-Path -LiteralPath "$state\Original\$name")) { throw "Original backup not found for $name" }
    }
    $archive=Join-Path $game ('CrewPlus-Retired-'+[guid]::NewGuid().ToString('N').Substring(0,8))
    $moved=@()
    $restored=@()
    try {
        foreach ($name in $items) {
            if (Test-Path -LiteralPath "$game\$name") {
                Move-ItemExact "$game\$name" "$archive\$name"
                $moved+=$name
            }
        }
        foreach ($name in $record.original) {
            Move-ItemExact "$state\Original\$name" "$game\$name"
            $restored+=$name
        }
        Move-ItemExact $state "$archive\Profile"
    } catch {
        foreach ($name in $restored) { Move-ItemExact "$game\$name" "$state\Original\$name" }
        foreach ($name in $moved) { Move-ItemExact "$archive\$name" "$game\$name" }
        throw
    }
    Write-Output 'RESTORED | prior loader and mod folders restored | pack archived outside active mod paths'
}
function Set-Profile([string]$Target) {
    $current=Get-Profile
    if ($Target -eq $current) { return }
    $off=$big
    $on=$hud
    if ($Target -eq 'BigLobby') { $off=$hud; $on=$big }
    Move-ItemExact "$game\mods\$off" "$state\$off"
    try { Move-ItemExact "$state\$on" "$game\mods\$on" }
    catch { Move-ItemExact "$state\$off" "$game\mods\$off"; throw }
}
function Get-Additions {
    $list=Get-Content -Raw -LiteralPath "$PSScriptRoot\additions.json" | ConvertFrom-Json
    if ($list.Count -ne 6) { throw 'Incomplete Enhanced manifest.' }
    foreach ($pkg in $list) {
        if ($pkg.folder -notmatch '^[A-Za-z0-9][A-Za-z0-9 _.-]+$' -or $pkg.key -notmatch '^\d+$') { throw 'Unexpected Enhanced path.' }
    }
    return $list
}
function Get-EnhancedPaths {
    foreach ($pkg in (Get-Additions)) { $pkg.folder }
    foreach ($file in @('QuickChat','AdvancedCrosshair.txt','interaction_indicator.ini','ehi.json','sti.json','VanillaHUD_v3.json','intanims_data.txt','ACH Addons')) { "saves\$file" }
}
function Test-Enhancements([string]$Root,[switch]$Installed) {
    foreach ($pkg in (Get-Additions)) {
        $p=Join-Path $Root $pkg.folder
        $entry=Get-Digest "$p\$($pkg.entry)"
        $code=Get-Digest "$p\$($pkg.code)"
        if ($entry -eq $pkg.entryHash -and $code -eq $pkg.codeHash) { continue }
        if ($Installed -and $pkg.key -eq '31915') {
            $known=Get-Content -Raw -LiteralPath "$PSScriptRoot\checks.json" | ConvertFrom-Json
            if ($entry -eq $known.legacyEhiEntry -and $code -eq $known.legacyEhiCode) { continue }
        }
        throw "Changed Enhanced mod: $($pkg.title)"
    }
    foreach ($key in @('QuickChat\settings.json','QuickChat\bindings_pc.json','ehi.json','sti.json','VanillaHUD_v3.json','AdvancedCrosshair.txt')) {
        $null=ConvertFrom-Json ([IO.File]::ReadAllText("$Root\saves\$key"))
    }
    foreach ($key in @('QuickChat\layouts\crewplus.ini','interaction_indicator.ini')) {
        if (![IO.File]::Exists("$Root\saves\$key")) { throw "Missing $key" }
    }
}
function Test-Active {
    Test-Pack
    if (![IO.File]::Exists("$state\Enhanced\installed.json")) { throw 'Run 1 - Install.cmd to install CrewPlus Enhanced.' }
    Test-Enhancements "$game\mods" -Installed
    Write-Output 'PASS | Enhanced 2.0 | six additional mods, presets and crew wheel verified'
}
function Install-Enhanced {
    if (Test-Path -LiteralPath "$state\Enhanced") { Test-Active; return }
    $existing=Test-Path -LiteralPath $state
    if ($existing) {
        $record=Get-Content -LiteralPath "$state\installed.json" -Raw | ConvertFrom-Json
        if ($record.edition -ne 'CP-250-1') { throw 'Unrecognized CrewPlus setup.' }
        Test-Pack
    }
    if (!$Cache) { $script:Cache=Join-Path $env:LOCALAPPDATA 'CrewPlus\cache-1' }
    $script:Cache=[IO.Path]::GetFullPath($Cache)
    New-Folder $Cache
    [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
    $tmp=Join-Path $game ('.ce'+[guid]::NewGuid().ToString('N').Substring(0,7))
    $build="$tmp\b"
    $backup="$tmp\prior"
    $targets=@(Get-EnhancedPaths)
    $old=@()
    $new=@()
    $canClean=$true
    $baseInstalled=$false
    $marked=$false
    New-Folder "$build\saves"
    New-Folder "$backup\Original"
    try {
        Write-Host 'Checking six gameplay downloads (2 MiB).'
        foreach ($pkg in (Get-Additions)) {
            $arc=Get-Archive $pkg
            [IO.Compression.ZipFile]::ExtractToDirectory($arc,$build)
        }
        foreach ($dir in @('QuickChat','AdvancedCrosshair.txt','interaction_indicator.ini','ehi.json','sti.json','VanillaHUD_v3.json')) {
            Copy-Item -LiteralPath "$PSScriptRoot\Presets\$dir" -Destination "$build\saves\$dir" -Recurse
        }
        Test-Enhancements $build
        if (!$existing) { Install-Pack; $baseInstalled=$true }
        Assert-Stopped
        $canClean=$false
        foreach ($rel in $targets) {
            if (Test-Path -LiteralPath "$game\mods\$rel") {
                Move-ItemExact "$game\mods\$rel" "$backup\Original\$rel"
                $old+=$rel
            }
            if (Test-Path -LiteralPath "$build\$rel") {
                Move-ItemExact "$build\$rel" "$game\mods\$rel"
                $new+=$rel
            }
        }
        $record=@{edition='CP-250-2';original=$old} | ConvertTo-Json
        [IO.File]::WriteAllText("$backup\installed.json",$record,$utf8)
        Move-ItemExact $backup "$state\Enhanced"
        $marked=$true
        Test-Active
        $canClean=$true
    } catch {
        if ($marked) { Move-ItemExact "$state\Enhanced" $backup }
        foreach ($rel in $new) { Move-ItemExact "$game\mods\$rel" "$build\$rel" }
        foreach ($rel in $old) { Move-ItemExact "$backup\Original\$rel" "$game\mods\$rel" }
        if ($baseInstalled) { Restore-Pack }
        $canClean=$true
        throw
    } finally {
        if ([IO.Path]::GetDirectoryName($tmp) -eq $game -and ([IO.Path]::GetFileName($tmp) -match '^\.ce[a-f0-9]{7}$') -and [IO.Directory]::Exists($tmp)) {
            if ($canClean) { [IO.Directory]::Delete($tmp,$true) }
            else { Write-Warning "Recovery folder retained at $tmp" }
        }
    }
    Write-Host 'Ready. Start with 2 - Play BigLobby.cmd for six or 3 - Play Standard.cmd for four.'
}
function Undo-Enhancements {
    $record=Get-Content -LiteralPath "$state\Enhanced\installed.json" -Raw | ConvertFrom-Json
    $targets=@(Get-EnhancedPaths)
    if ($record.edition -ne 'CP-250-2') { throw 'Unrecognized Enhanced backup.' }
    foreach ($rel in $record.original) {
        if ($rel -notin $targets -or !(Test-Path -LiteralPath "$state\Enhanced\Original\$rel")) { throw "Missing backup for $rel" }
    }
    $park=Join-Path $game ('CrewPlus-Enhanced-Retired-'+[guid]::NewGuid().ToString('N').Substring(0,8))
    $moved=@()
    $back=@()
    try {
        foreach ($rel in $targets) {
            if (Test-Path -LiteralPath "$game\mods\$rel") {
                Move-ItemExact "$game\mods\$rel" "$park\mods\$rel"
                $moved+=$rel
            }
        }
        foreach ($rel in $record.original) {
            Move-ItemExact "$state\Enhanced\Original\$rel" "$game\mods\$rel"
            $back+=$rel
        }
        Move-ItemExact "$state\Enhanced" "$park\Record"
    } catch {
        foreach ($rel in $back) { Move-ItemExact "$game\mods\$rel" "$state\Enhanced\Original\$rel" }
        foreach ($rel in $moved) { Move-ItemExact "$park\mods\$rel" "$game\mods\$rel" }
        throw
    }
    Write-Output 'RESTORED | CrewPlus 1.0 | Enhanced files archived and previous settings restored'
    Test-Pack
}

if (!$GameDir) { $GameDir=Find-PaydayFolder }
$game=(Get-Item -LiteralPath $GameDir).FullName.TrimEnd('\')
if (![IO.File]::Exists("$game\PAYDAY2.exe") -or ![IO.File]::Exists("$game\assets\crates.shipping_manifest") -or ![IO.File]::Exists("$game\steam_api64.dll")) {
    throw 'Select the 64-bit Steam PAYDAY 2 folder.'
}
$state=Join-Path $game 'CrewPlus'
foreach ($name in @('assets','CrewPlus','mods','mods\saves','CrewPlus\Enhanced','assets\mod_overrides')) {
    if ((Test-Path -LiteralPath "$game\$name") -and ((Get-Item -LiteralPath "$game\$name" -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw "Resolve linked folder first: $name"
    }
}
if ($Action -eq 'Status') {
    $present=@($items | Where-Object { Test-Path -LiteralPath "$game\$_" })
    $mode='unmanaged'
    if (Test-Path -LiteralPath "$state\installed.json") { $mode=Get-Profile }
    Write-Output "STATUS | $mode | mod paths $($present.Count) | PAYDAY2.exe SHA256 $(Get-Digest "$game\PAYDAY2.exe")"
    return
}
if ($Action -eq 'Check') { Test-Active; return }
Assert-Stopped
if ($Action -eq 'Prefetch') {
    # Probe replacement downloads first so a removed file fails before the large graphics downloads.
    if (!$Cache) { $Cache=Join-Path $env:LOCALAPPDATA 'CrewPlus\cache-1' }
    $Cache=[IO.Path]::GetFullPath($Cache)
    [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
    $first=@(Get-Additions | Where-Object { $_.key -eq '31915' })
    if (!(Test-Path -LiteralPath $state)) {
        $baseList=Get-Content -Raw -LiteralPath "$PSScriptRoot\sources.json" | ConvertFrom-Json
        $first+=@($baseList | Where-Object { $_.key -eq '23732' })
    }
    Write-Host 'Checking updated gameplay downloads before graphics.'
    foreach ($pkg in $first) { $null=Get-Archive $pkg }
    return
}
if ($Action -eq 'Install') { Install-Enhanced; return }
if (!(Test-Path -LiteralPath "$state\installed.json")) { throw 'Run 1 - Install.cmd first.' }
if ($Action -eq 'Restore') { Restore-Pack; return }
if ($Action -eq 'UndoEnhancements') { Undo-Enhancements; return }
if (Test-Path -LiteralPath "$state\Enhanced\installed.json") {
    Test-Active | Out-Null
    Set-Profile $Action
    Test-Active
} else {
    Test-Pack | Out-Null
    Set-Profile $Action
    Test-Pack
}
if (!$NoLaunch) {
    $launchArgs=@('-applaunch','218620')
    if ($Action -eq 'BigLobby') { $launchArgs+='-steamMM' }
    if (!$steamPath -or ![IO.File]::Exists("$steamPath\steam.exe")) { throw 'Start Steam and try again.' }
    Start-Process -FilePath "$steamPath\steam.exe" -ArgumentList $launchArgs
}
