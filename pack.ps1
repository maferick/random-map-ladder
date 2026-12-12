Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$source = $PSScriptRoot
$dist = Join-Path $source 'dist'
$target = Join-Path $dist 'RandomMapLadder.op'

New-Item -ItemType Directory -Force $dist | Out-Null
if (Test-Path $target) {
    Remove-Item -Force $target
}

$files = @(Get-Item (Join-Path $source 'info.toml'), (Join-Path $source 'LICENSE'))
$files += Get-ChildItem -Recurse -File (Join-Path $source 'src')

$zip = [System.IO.Compression.ZipFile]::Open($target, 'Create')
try {
    foreach ($file in $files) {
        $name = $file.FullName.Substring($source.Length + 1).Replace('\', '/')
        [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $file.FullName, $name) | Out-Null
    }
} finally {
    $zip.Dispose()
}

Write-Host "packed $($files.Count) files -> $target"
