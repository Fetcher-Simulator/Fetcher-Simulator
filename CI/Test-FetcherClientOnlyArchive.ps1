[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string] $ArchivePath
)

$ErrorActionPreference = "Stop"
Set-StrictMode -Version Latest

function Assert-True {
    param(
        [Parameter(Mandatory = $true)][bool] $Condition,
        [Parameter(Mandatory = $true)][string] $Message
    )
    if (-not $Condition) {
        throw $Message
    }
}

function ConvertTo-SafeRelativePath {
    param([Parameter(Mandatory = $true)][string] $Path)

    $normalized = $Path.Replace("\", "/")
    if ([string]::IsNullOrWhiteSpace($normalized) -or
        $normalized.StartsWith("/", [StringComparison]::Ordinal) -or
        [IO.Path]::IsPathRooted($Path) -or
        $normalized.Contains(":")) {
        throw "Archive contains an absolute or invalid path: $Path"
    }
    $segments = @($normalized.Split("/", [StringSplitOptions]::RemoveEmptyEntries))
    if ($segments.Count -eq 0) {
        throw "Archive contains an invalid path: $Path"
    }
    foreach ($segment in $segments) {
        if ($segment -eq "." -or $segment -eq "..") {
            throw "Archive path escapes its root: $Path"
        }
    }
    return ($segments -join "/")
}

function Test-ProtectedPath {
    param(
        [Parameter(Mandatory = $true)][string] $RelativePath,
        [Parameter(Mandatory = $true)] $Policy
    )

    $path = $RelativePath.Replace("\", "/").TrimStart("/").ToLowerInvariant()
    if (@($Policy.exactPaths | ForEach-Object { ([string]$_).Replace("\", "/").TrimStart("/").ToLowerInvariant() }) -contains $path) {
        return $true
    }
    foreach ($prefix in @($Policy.prefixes)) {
        $normalizedPrefix = ([string]$prefix).Replace("\", "/").TrimStart("/").ToLowerInvariant()
        if ($path.StartsWith($normalizedPrefix, [StringComparison]::OrdinalIgnoreCase)) {
            return $true
        }
    }
    foreach ($suffix in @($Policy.suffixes)) {
        if ($path.EndsWith(([string]$suffix).ToLowerInvariant(), [StringComparison]::OrdinalIgnoreCase)) {
            return $true
        }
    }
    return $false
}

function Expand-SafeArchive {
    param(
        [Parameter(Mandatory = $true)][string] $Path,
        [Parameter(Mandatory = $true)][string] $Destination
    )

    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $destinationRoot = [IO.Path]::GetFullPath($Destination).TrimEnd("\", "/")
    New-Item -ItemType Directory -Force -Path $destinationRoot | Out-Null
    $destinationPrefix = $destinationRoot + [IO.Path]::DirectorySeparatorChar
    $zip = [IO.Compression.ZipFile]::OpenRead($Path)
    try {
        $seenPaths = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
        $fileCount = 0
        foreach ($entry in $zip.Entries) {
            if ([string]::IsNullOrWhiteSpace($entry.FullName)) {
                continue
            }
            $trimmedPath = $entry.FullName.TrimEnd("/", "\")
            if ([string]::IsNullOrWhiteSpace($trimmedPath)) {
                continue
            }
            $relativePath = ConvertTo-SafeRelativePath -Path $trimmedPath
            if (-not $seenPaths.Add($relativePath)) {
                throw "Archive contains a duplicate path: $relativePath"
            }
            $target = [IO.Path]::GetFullPath((Join-Path $destinationRoot $relativePath.Replace("/", "\")))
            if (-not $target.StartsWith($destinationPrefix, [StringComparison]::OrdinalIgnoreCase)) {
                throw "Archive path escapes its extraction root: $relativePath"
            }
            if ([string]::IsNullOrEmpty($entry.Name)) {
                New-Item -ItemType Directory -Force -Path $target | Out-Null
                continue
            }
            New-Item -ItemType Directory -Force -Path (Split-Path -Parent $target) | Out-Null
            $inputStream = $entry.Open()
            try {
                $outputStream = [IO.File]::Open($target, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None)
                try {
                    $inputStream.CopyTo($outputStream)
                }
                finally {
                    $outputStream.Dispose()
                }
            }
            finally {
                $inputStream.Dispose()
            }
            $fileCount++
        }
        Assert-True -Condition ($fileCount -gt 0) -Message "Vehicles release archive contains no files."
    }
    finally {
        $zip.Dispose()
    }
}

$resolvedArchive = (Resolve-Path -LiteralPath $ArchivePath).Path
$workRoot = Join-Path ([IO.Path]::GetTempPath()) ("fetcher-vehicles-archive-test-" + [Guid]::NewGuid().ToString("N"))
$extractRoot = Join-Path $workRoot "client"
try {
    New-Item -ItemType Directory -Force -Path $workRoot | Out-Null
    Expand-SafeArchive -Path $resolvedArchive -Destination $extractRoot

    foreach ($name in @("openmw.exe", "fetcher-client-files.json", "VEHICLE_TEST_README.txt")) {
        Assert-True -Condition (Test-Path -LiteralPath (Join-Path $extractRoot $name) -PathType Leaf) -Message "Missing client file: $name"
    }
    foreach ($name in @("FetcherLauncher.exe", "fetcher-tester-tools.json", "ui/index.html", "Setup-Fetcher-Updater.bat", "Update-Fetcher-Simulator.ps1", "Update-Fetcher-Simulator.bat")) {
        Assert-True -Condition (-not (Test-Path -LiteralPath (Join-Path $extractRoot $name))) -Message "Retired launcher payload: $name"
    }
    $inventory = Get-Content -LiteralPath (Join-Path $extractRoot "fetcher-client-files.json") -Raw | ConvertFrom-Json
    Assert-True -Condition ([int]$inventory.schemaVersion -eq 1 -and [string]$inventory.clientCommit -match "^[0-9a-fA-F]{40}$") -Message "Invalid client inventory"
    $seen = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
    foreach ($record in @($inventory.files)) {
        $relative = ConvertTo-SafeRelativePath -Path ([string]$record.path)
        Assert-True -Condition ($seen.Add($relative)) -Message "Duplicate inventory path: $relative"
        $path = Join-Path $extractRoot $relative
        Assert-True -Condition (Test-Path -LiteralPath $path -PathType Leaf) -Message "Missing inventory file: $relative"
        Assert-True -Condition ((Get-Item -LiteralPath $path).Length -eq [int64]$record.size) -Message "Size mismatch: $relative"
        Assert-True -Condition ((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -eq [string]$record.sha256) -Message "Hash mismatch: $relative"
    }
    Assert-True -Condition ($seen.Contains("openmw.exe")) -Message "Client executable is not managed"
    Write-Host "Fetcher client-only archive tests passed."
}
finally {
    if (Test-Path -LiteralPath $workRoot -PathType Container) {
        Remove-Item -LiteralPath $workRoot -Recurse -Force
    }
}
