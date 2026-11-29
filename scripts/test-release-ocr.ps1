param([Parameter(Mandatory)][string]$Archive)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$scratch = [IO.Path]::GetFullPath((Join-Path $root '.tmp/release-ocr'))
$target = Join-Path $scratch ([Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $target -Force | Out-Null
try {
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [IO.Compression.ZipFile]::ExtractToDirectory((Resolve-Path -LiteralPath $Archive).Path, $target)
    $exe = Get-Item -LiteralPath (Join-Path $target 'SnapTool/SnapTool.exe')
    if ([version]$exe.VersionInfo.FileVersion -lt [version]'1.5.6.0') { throw 'Archive predates the OCR self-check.' }
    $process = Start-Process -FilePath $exe.FullName -WorkingDirectory $exe.DirectoryName -ArgumentList '--check-release-ocr' -PassThru -WindowStyle Hidden
    if (-not $process.WaitForExit(120000)) { $process.Kill(); $process.WaitForExit(); throw 'OCR check timed out.' }
    if ($process.ExitCode -ne 0) { throw "Packaged OCR check failed (exit $($process.ExitCode): 1=text mismatch, 2=native dependency, 3=initialization or recognition)." }
    Write-Output 'PASS packaged OCR recognized the expected Chinese and English text.'
}
finally {
    if ([IO.Path]::GetDirectoryName([IO.Path]::GetFullPath($target)) -eq $scratch) { Remove-Item -LiteralPath $target -Recurse -Force }
}
