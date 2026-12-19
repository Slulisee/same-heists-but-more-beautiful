# All three stages share one verified download path. Extraction is separate.
function Save-SHMBArchive {
    param($Package,[string]$Destination,[switch]$UseCurl)
    $folder=[IO.Path]::GetDirectoryName($Destination)
    $label=$Package.title
    $url=$Package.url
    $expected=$Package.sha256
    if ($expected -notmatch '^[a-f0-9]{64}$' -or $url -notmatch '^https://(storage\.modworkshop\.net|github\.com|gitlab\.com|drive\.usercontent\.google\.com|reshade\.me)/') { throw "Invalid source for $label." }
    if ([IO.File]::Exists($Destination)) {
        if ((Get-FileHash -LiteralPath $Destination -Algorithm SHA256).Hash -ne $expected) {
            throw "Cached file differs for $label. Move this file aside and try again: $Destination"
        }
        return $Destination
    }
    [void][IO.Directory]::CreateDirectory($folder)
    $xdm="$env:ProgramFiles\XDM\xdm-app.exe"
    for ($attempt=1;$attempt -le 3;$attempt++) {
        $leaf=[guid]::NewGuid().ToString('N')+'.part'
        $part=Join-Path $folder $leaf
        try {
            if ([IO.File]::Exists($xdm)) {
                Write-Host "  XDM | $label"
                & $xdm --headless -o $folder -t http -s 1 -f $leaf $url | Out-Host
                if ($LASTEXITCODE -ne 0) { throw "XDM exit $LASTEXITCODE" }
            } elseif ($UseCurl -and [IO.File]::Exists("$env:SystemRoot\System32\curl.exe")) {
                & "$env:SystemRoot\System32\curl.exe" -fL -o $part $url
                if ($LASTEXITCODE -ne 0) { throw "Windows curl exit $LASTEXITCODE" }
            } else {
                $client=New-Object Net.WebClient
                $client.Headers['User-Agent']='CrewPlus/2.0 Windows'
                try { $client.DownloadFile($url,$part) } finally { $client.Dispose() }
            }
            if ((Get-FileHash -LiteralPath $part -Algorithm SHA256).Hash -ne $expected) {
                throw 'Publisher file differs from the release (SHA-256).'
            }
            [IO.File]::Move($part,$Destination)
            return $Destination
        } catch {
            $why=$_.Exception.Message
            if ($attempt -eq 3 -or $why -match '404|SHA-256') {
                throw "Download failed for $label. $why Source: $($Package.page). Keep the cache. Use an updated SHMB installer if the publisher replaced this file."
            }
            Start-Sleep -Seconds 2
        } finally {
            if ([IO.File]::Exists($part)) { [IO.File]::Delete($part) }
        }
    }
}

# Common archive support for the two graphics layers. Call only after SHA-256 verification.
function Find-SHMBWinRAR {
    foreach ($dir in @($env:ProgramW6432,$env:ProgramFiles,${env:ProgramFiles(x86)},"$env:LOCALAPPDATA\Programs",$env:LOCALAPPDATA)) {
        if ($dir -and [IO.File]::Exists("$dir\WinRAR\WinRAR.exe")) { return "$dir\WinRAR\WinRAR.exe" }
    }
    foreach ($hive in 'HKCU','HKLM') {
        $key=Get-Item -LiteralPath ("{0}:\Software\Microsoft\Windows\CurrentVersion\App Paths\WinRAR.exe" -f $hive) -ErrorAction SilentlyContinue
        if ($key) {
            $path=([string]$key.GetValue('')).Trim('"')
            if ([IO.Path]::GetFileName($path) -eq 'WinRAR.exe' -and [IO.File]::Exists($path)) { return $path }
        }
    }
    Get-Command WinRAR.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty Source
}
function Get-SHMBExtractors {
    $seven="$env:ProgramFiles\7-Zip\7z.exe"
    if (![IO.File]::Exists($seven)) {
        $seven=Get-Command 7z.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty Source
    }
    return @{'WinRAR'=(Find-SHMBWinRAR); 'Windows tar'="$env:SystemRoot\System32\tar.exe"; '7-Zip'=$seven}
}
function Expand-SHMBArchive {
    param([string]$Archive, [string]$Destination, [string[]]$Paths, [hashtable]$Tools, [switch]$Selective)
    if (!$Paths.Count -or [IO.Directory]::Exists($Destination)) { throw "Invalid extraction request for $Archive" }
    [void][IO.Directory]::CreateDirectory($Destination)
    $file=[IO.Path]::GetFileName($Archive)
    $list="$Destination\selected.txt"
    $names=@($Paths | ForEach-Object { $_.Replace('/','\') })
    [IO.File]::WriteAllLines($list,[string[]]$names,(New-Object Text.UTF8Encoding($false)))
    $order=@('Windows tar','WinRAR','7-Zip')
    if ($file -like '*.rar') { $order=@('WinRAR','Windows tar','7-Zip') }
    $failures=@()
    foreach ($tool in $order) {
        $program=$Tools[$tool]
        if (!$program -or ![IO.File]::Exists($program)) { continue }
        # A failed reader must never leave files in the next reader's staging folder.
        $dir="$Destination\$($order.IndexOf($tool))"
        [void][IO.Directory]::CreateDirectory($dir)
        try {
            if ($tool -eq 'WinRAR') {
                Write-Host "  Using WinRAR for $file"
                # Set a dedicated working directory. Quoted absolute arguments handle spaces
                # and apostrophes. WinRAR.exe supports ZIP and 7z as well as native RAR.
                $arguments='x -cfg- -ibck -inul -y -o+ -p- -scfl "'+$Archive+'" "@'+$list+'"'
                $proc=Start-Process -FilePath $program -WorkingDirectory $dir -WindowStyle Hidden -ArgumentList $arguments -PassThru -Wait
                $code=$proc.ExitCode
                $proc.Dispose()
            } elseif ($tool -eq '7-Zip') {
                Write-Host "  Using 7-Zip for $file"
                $opt=@('x','-y','-spd','-scsUTF-8',"-o$dir")
                if ($file -like '*.exe') { $opt+='-tzip' }
                & $program @opt $Archive "@$list" 2>$null | Out-Null
                $code=$LASTEXITCODE
            } else {
                $opt=@('-xf',$Archive,'-C',$dir)
                if ($Selective) {
                    $filter="$Destination\tar.txt"
                    $patterns=@($Paths | ForEach-Object { '*/'+$_.Replace('\','/').Split('/',2)[1] })
                    [IO.File]::WriteAllLines($filter,[string[]]$patterns,[Text.Encoding]::ASCII)
                    $opt+=@('-T',$filter)
                }
                & $program @opt 2>$null | Out-Null
                $code=$LASTEXITCODE
            }
            if ($code -ne 0 -and !($tool -eq '7-Zip' -and $code -eq 1)) { throw "exit $code" }
            foreach ($name in $names) {
                if (![IO.File]::Exists("$dir\$name")) { throw "missing $name" }
            }
            # Callers still verify every selected output against the release's file hashes.
            return $dir
        } catch {
            $failures+=("$tool ($($_.Exception.Message))")
            Write-Host "  $tool could not extract $file. Checking alternatives."
        }
    }
    throw "Cannot unpack $file. $($failures -join ', '). Install or update WinRAR (https://www.rarlab.com/download.htm) or 7-Zip (https://www.7-zip.org/) and rerun 1 - Install.cmd. Verified downloads are kept."
}
