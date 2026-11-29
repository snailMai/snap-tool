param([Parameter(Mandatory)][string]$PublishDirectory, [Parameter(Mandatory)][string]$Archive)
$ErrorActionPreference = 'Stop'
$source = (Resolve-Path -LiteralPath $PublishDirectory).Path.TrimEnd('\')
$destination = [IO.Path]::GetFullPath($Archive)
$checksum = $destination + '.sha256'
foreach ($outputPath in @($destination, $checksum)) {
    if (Test-Path -LiteralPath $outputPath) { throw "Output already exists: $outputPath" }
}
$root = Split-Path -Parent $PSScriptRoot
$scratch = Join-Path $root '.tmp/release-ocr'
New-Item -ItemType Directory -Force -Path $scratch | Out-Null
$candidate = Join-Path $scratch ([Guid]::NewGuid().ToString('N') + '.zip')
Add-Type -AssemblyName System.IO.Compression.FileSystem
try {
    $zip = [IO.Compression.ZipFile]::Open($candidate, 'Create')
    try {
        foreach ($file in Get-ChildItem -LiteralPath $source -File -Recurse -Force) {
            $relative = $file.FullName.Substring($source.Length + 1).Replace('\','/')
            if ($file.Extension -eq '.pdb') { continue }
            if ($relative -notmatch '^(models/|licenses/)' -and
                $file.Extension -notin '.dll','.exe','.lib','.dat' -and
                $relative -notin 'SnapTool.deps.json','SnapTool.runtimeconfig.json') {
                throw "Unexpected publish file: $relative"
            }
            [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $file.FullName, "SnapTool/$relative")
        }
    }
    finally { $zip.Dispose() }
    & (Join-Path $PSScriptRoot 'test-release-ocr.ps1') -Archive $candidate
    $hash = (Get-FileHash -LiteralPath $candidate -Algorithm SHA256).Hash.ToLowerInvariant()
    $line = $hash + '  ' + [IO.Path]::GetFileName($destination) + [Environment]::NewLine
    [IO.File]::WriteAllText($candidate + '.sha256', $line, [Text.UTF8Encoding]::new($false))
    # Publish the ZIP last so a visible ZIP has its checksum already in place.
    [IO.File]::Move($candidate + '.sha256', $checksum)
    try { [IO.File]::Move($candidate, $destination) }
    catch { [IO.File]::Delete($checksum); throw }
}
finally {
    [IO.File]::Delete($candidate)
    [IO.File]::Delete($candidate + '.sha256')
}
