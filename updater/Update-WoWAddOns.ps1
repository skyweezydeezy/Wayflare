$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Add-Type -AssemblyName System.IO.Compression.FileSystem

function Assert-GameClosed {
    if (Get-Process -Name 'Wow', 'WowClassic', 'WowClassicT', 'WowForever', 'WowT' -ErrorAction SilentlyContinue) {
        throw 'Close World of Warcraft and run the updater again.'
    }
}

function Get-AddonVersion([string]$Manifest) {
    $match = [regex]::Match($Manifest, '(?m)^## Version: ([0-9]+\.[0-9]+\.[0-9]+)\s*$')
    if (-not $match.Success) { throw 'Invalid addon version in manifest.' }
    return [version]$match.Groups[1].Value
}

function Find-AddOnsFolder {
    $settings = Join-Path $PSScriptRoot 'forever-path.txt'
    if (Test-Path -LiteralPath $settings) {
        $forever = ([IO.File]::ReadAllText($settings)).Trim()
    } else {
        $forever = Join-Path ${env:ProgramFiles(x86)} 'World of Warcraft\_forever_'
        if (-not (Test-Path -LiteralPath $forever -PathType Container)) {
            $forever = (Read-Host 'Enter the full path to your _forever_ folder').Trim().Trim('"')
        }
    }
    if (-not (Test-Path -LiteralPath $forever -PathType Container)) {
        throw 'The _forever_ folder does not exist. Correct forever-path.txt or remove it and retry.'
    }
    $forever = (Resolve-Path -LiteralPath $forever).Path
    if ((Split-Path -Leaf $forever) -ne '_forever_') { throw 'Choose the _forever_ folder itself.' }
    $folder = Join-Path $forever 'Interface\AddOns'
    [IO.Directory]::CreateDirectory($folder) | Out-Null
    if (-not (Test-Path -LiteralPath $settings)) {
        [IO.File]::WriteAllText($settings, $forever)
    }
    return $folder
}

function Update-Addon([string]$Name, [string]$AddOns, [string]$ZipPath) {
    $base = "https://raw.githubusercontent.com/skyweezydeezy/$Name/refs/heads/main"
    $latest = Get-AddonVersion (Invoke-WebRequest -UseBasicParsing -Uri "$base/$Name/$Name.toc").Content
    $target = Join-Path $AddOns $Name
    $toc = Join-Path $target "$Name.toc"
    if (Test-Path -LiteralPath $target) {
        $existing = Get-Item -LiteralPath $target -Force
        if ($existing.Attributes -band [IO.FileAttributes]::ReparsePoint) {
            throw "$Name is linked to another folder. Update that copy directly."
        }
        if (-not (Test-Path -LiteralPath $toc -PathType Leaf)) {
            throw "$Name already exists without an addon manifest. Move that folder aside and retry."
        }
        if ((Get-AddonVersion ([IO.File]::ReadAllText($toc))) -ge $latest) {
            Write-Host "$Name is up to date."
            return
        }
    }
    $stage = Join-Path $AddOns ('.addon-update-' + [guid]::NewGuid())
    $backup = Join-Path $stage 'previous'
    $ready = Join-Path $stage $Name
    [IO.Directory]::CreateDirectory($ready) | Out-Null
    $installed = $false
    try {
        $zip = Join-Path $stage 'addon.zip'
        $download = $ZipPath.Replace('{version}', $latest.ToString())
        Invoke-WebRequest -UseBasicParsing -Uri "$base/$download" -OutFile $zip
        $archive = [IO.Compression.ZipFile]::OpenRead($zip)
        try {
            foreach ($entry in $archive.Entries) {
                if ($entry.FullName -ceq 'README.md' -or $entry.FullName -ceq "$Name/") { continue }
                $pattern = '^' + [regex]::Escape($Name) + '/([A-Za-z0-9_-]+\.[A-Za-z0-9]+)$'
                $member = [regex]::Match($entry.FullName, $pattern)
                if (-not $member.Success) { throw 'Unexpected file in addon archive.' }
                $destination = Join-Path $ready $member.Groups[1].Value
                [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $destination)
            }
        } finally { $archive.Dispose() }
        $newManifest = Join-Path $ready "$Name.toc"
        if ((Get-AddonVersion ([IO.File]::ReadAllText($newManifest))) -ne $latest) {
            throw "$Name changed while downloading. Run the updater again."
        }
        Assert-GameClosed
        if (Test-Path -LiteralPath $target) { [IO.Directory]::Move($target, $backup) }
        try {
            [IO.Directory]::Move($ready, $target)
            $installed = $true
        } catch {
            if (Test-Path -LiteralPath $backup) { [IO.Directory]::Move($backup, $target) }
            throw
        }
        Write-Host "$Name $latest installed."
    } finally {
        if ($installed -or -not (Test-Path -LiteralPath $backup)) {
            Remove-Item -LiteralPath $stage -Recurse -Force
        } else {
            Write-Warning "Previous files are available at $backup"
        }
    }
}

try {
    Assert-GameClosed
    $addons = Find-AddOnsFolder
    $failed = $false
    foreach ($addon in @(
        @{ Name = 'Wayflare'; Zip = 'downloads/Wayflare-{version}.zip' },
        @{ Name = 'RealmPulse'; Zip = 'RealmPulse.zip' }
    )) {
        try { Update-Addon $addon.Name $addons $addon.Zip }
        catch { Write-Host "$($addon.Name) update failed. $($_.Exception.Message)" -ForegroundColor Red; $failed = $true }
    }
    if ($failed) { exit 1 }
} catch {
    Write-Host $_.Exception.Message -ForegroundColor Red
    exit 1
}
