param([Parameter(Mandatory)][string]$PublishDirectory, [Parameter(Mandatory)][string]$Archive)
$ErrorActionPreference = 'Stop'
$source = (Resolve-Path -LiteralPath $PublishDirectory).Path.TrimEnd('\')
$destination = [IO.Path]::GetFullPath($Archive)
if (Test-Path -LiteralPath $destination) { throw "Archive already exists: $destination" }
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
    [IO.File]::Move($candidate, $destination)
}
finally { if (Test-Path -LiteralPath $candidate) { Remove-Item -LiteralPath $candidate } }
