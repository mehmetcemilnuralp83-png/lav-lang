param(
    [Parameter(Mandatory = $true)][string]$Fasm,
    [Parameter(Mandatory = $true)][string]$Iscc
)
$ErrorActionPreference = 'Stop'
$fasmYolu = (Resolve-Path -LiteralPath $Fasm).Path
$isccYolu = (Resolve-Path -LiteralPath $Iscc).Path
$fasmInclude = Join-Path (Split-Path -Parent $fasmYolu) 'INCLUDE'
if (-not (Test-Path -LiteralPath (Join-Path $fasmInclude 'WIN64A.INC') -PathType Leaf)) { throw 'FASM INCLUDE\WIN64A.INC bulunamadi.' }
$kok = $PSScriptRoot
if (-not $kok) { $kok = (Get-Location).Path }
$eskiInclude = $env:INCLUDE
Push-Location -LiteralPath $kok
$dagitim = Join-Path $kok 'dagitim'
$araExe = Join-Path $dagitim 'lav.exe'
$araExeBizim = $false
try {
    $null = New-Item -Path $dagitim -ItemType Directory -Force
    if (Test-Path -LiteralPath $araExe) { throw "Paketleme gecici cikti yolu zaten var: $araExe" }
    $araExeBizim = $true
    $env:INCLUDE = $fasmInclude
    & $fasmYolu lav.asm $araExe
    if ($LASTEXITCODE -ne 0) { throw "FASM hata kodu: $LASTEXITCODE" }
    $env:INCLUDE = $eskiInclude
    & $isccYolu kurulum.iss
    if ($LASTEXITCODE -ne 0) { throw "ISCC hata kodu: $LASTEXITCODE" }
    $surumMetni = Select-String -LiteralPath 'kurulum.iss' -Pattern '^#define AppVersion "([0-9.]+)"$'
    $surum = $surumMetni.Matches[0].Groups[1].Value
    $kurucu = Join-Path $dagitim "Lav-$surum-Windows-x64-Kurulum.exe"
    $zip = Join-Path $dagitim "Lav-$surum-GitHub-Kaynak.zip"
    $dosyalar = '.gitignore','README.md','BASLA.txt','KURULUM.txt','lav.asm','web.inc','site.lav','ornek.lav','kurulum.iss','paketle.ps1','test.sh','test-web.ps1','test-kurulum.ps1'
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip }
    $arsiv = [IO.Compression.ZipFile]::Open($zip, 'Create')
    try {
        foreach ($dosya in $dosyalar) {
            $yol = Join-Path $kok $dosya
            $null = [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($arsiv, $yol, $dosya, 'Optimal')
        }
    } finally { $arsiv.Dispose() }
    $ozet = foreach ($dosya in $kurucu,$zip) {
        $sha = (Get-FileHash -LiteralPath $dosya -Algorithm SHA256).Hash.ToLowerInvariant()
        "$sha  $([IO.Path]::GetFileName($dosya))"
    }
    [IO.File]::WriteAllText((Join-Path $dagitim 'SHA256SUMS.txt'), (($ozet -join "`n") + "`n"), [Text.Encoding]::ASCII)
    Get-Item -LiteralPath $kurucu,$zip,(Join-Path $dagitim 'SHA256SUMS.txt') | Select-Object Name,Length
} finally {
    if ($araExeBizim -and (Test-Path -LiteralPath $araExe)) { Remove-Item -LiteralPath $araExe }
    $env:INCLUDE = $eskiInclude
    Pop-Location
}