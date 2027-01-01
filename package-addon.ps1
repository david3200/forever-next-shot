[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem

$addon = 'ForeverNextShot'
$toc = Get-Content -LiteralPath (Join-Path $PSScriptRoot "$addon.toc")
$versionLine = $toc -match '^## Version:'
if ($versionLine.Count -ne 1 -or $versionLine[0] -notmatch '^## Version:\s*(\d+\.\d+\.\d+)\s*$') {
    throw "Expected one numeric major.minor.patch version in $addon.toc"
}
$version = $Matches[1]
$lua = Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot "$addon.lua")
if (-not $lua.Contains("work.version='FNS $version'")) {
    throw "Lua version does not match $addon.toc ($version)"
}

$files = @("$addon.toc", 'LICENSE', 'Libs/Ace3-LICENSE.txt', 'Libs/README.md')
$files += $toc -notmatch '^\s*(#|$)'
$files += (Get-ChildItem -LiteralPath $PSScriptRoot -File -Filter '*.tga').Name
foreach ($file in $files) {
    if ($file -notmatch '^(Libs/)?[\w.-]+$' -or
        -not (Test-Path -LiteralPath (Join-Path $PSScriptRoot $file) -PathType Leaf)) {
        throw "Invalid or missing package file: $file"
    }
}

$dist = Join-Path $PSScriptRoot 'dist'
New-Item -ItemType Directory -Path $dist -Force | Out-Null
$output = Join-Path $dist "$addon-$version.zip"
$temp = Join-Path $dist ([IO.Path]::GetRandomFileName())
try {
    $zip = [IO.Compression.ZipFile]::Open($temp, 'Create')
    try {
        foreach ($file in $files) {
            $source = Join-Path $PSScriptRoot $file
            [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $source, "$addon/$file") | Out-Null
        }
    } finally {
        $zip.Dispose()
    }
    Move-Item -LiteralPath $temp -Destination $output -Force
    Write-Output "Created $output ($($files.Count) files)"
} finally {
    if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp }
}
