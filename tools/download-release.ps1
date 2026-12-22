# Download the flashing files from your private pad2-artifacts release and
# verify their sha256 checksums (read-only; never runs fastboot).
#
# Usage:
#   .\tools\download-release.ps1 -Repo <owner>/<private-repo> [-Tag pad2-artifacts] [-Out ./pad2-files] [-RunId <id>]
#
# The release's split rootfs (rootfs.img.zst.part-*) is downloaded, verified,
# reassembled and (if zstd is installed) decompressed to rootfs.img.
# -RunId is a fallback for older releases without rootfs parts.
param(
    [Parameter(Mandatory = $true)][string]$Repo,
    [string]$Tag = "pad2-artifacts",
    [string]$Out = "./pad2-files",
    [string]$RunId = ""
)

$ErrorActionPreference = "Stop"

function Fail([string]$msg) {
    Write-Error $msg
    exit 1
}

if (-not (Get-Command gh -ErrorAction SilentlyContinue)) { Fail "GitHub CLI (gh) is required" }
New-Item -ItemType Directory -Force -Path $Out | Out-Null

Write-Host "== downloading release $Tag from $Repo =="
& gh release download $Tag --repo $Repo --dir $Out --clobber `
    --pattern "pad2-uefi-shelf-avb.img" `
    --pattern "sda-gpt-primary-new.img" `
    --pattern "sda-gpt-backup-new.img" `
    --pattern "esp-native-dbg.img.xz" `
    --pattern "esp-layout.json" `
    --pattern "SHA256SUMS" `
    --pattern "SHA256SUMS.native" `
    --pattern "rootfs.img.zst.part-*" `
    --pattern "rootfs.img.zst.parts.txt" `
    --pattern "rootfs.img.zst.sha256"
if ($LASTEXITCODE -ne 0) { Fail "failed to download files from release $Tag of $Repo (does it exist? are files uploaded?)" }

function Verify-Manifest([string]$manifestPath) {
    if (-not (Test-Path $manifestPath)) { Fail "manifest not found: $manifestPath" }
    $checked = 0
    foreach ($line in Get-Content $manifestPath) {
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        $parts = $line -split '\s+'
        if ($parts.Count -lt 2) { continue }
        $hash = $parts[0].ToLower()
        $name = Split-Path -Leaf $parts[1]
        $file = Join-Path $Out $name
        if (Test-Path -LiteralPath $file) {
            $got = (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash.ToLower()
            if ($got -ne $hash) { Fail "$name`: sha256 mismatch" }
            Write-Host "  [OK]   $name"
            $checked++
        }
    }
    if ($checked -eq 0) { Fail "no downloaded files matched $manifestPath" }
}

Write-Host "== verifying sha256 =="
Verify-Manifest (Join-Path $Out "SHA256SUMS")
Verify-Manifest (Join-Path $Out "SHA256SUMS.native")

$xzs = Join-Path $Out "esp-native-dbg.img.xz"
if (Test-Path -LiteralPath $xzs) {
    if (Get-Command xz -ErrorAction SilentlyContinue) {
        & xz -dkf $xzs
        if ($LASTEXITCODE -ne 0) { Fail "xz failed to decompress $xzs" }
        Write-Host "== decompressed: $(Join-Path $Out 'esp-native-dbg.img') =="
    } else {
        Write-Warning "xz not found - decompress manually: xz -d $xzs"
    }
}

$partFiles = @(Get-ChildItem -LiteralPath $Out -Filter "rootfs.img.zst.part-*" -File -ErrorAction SilentlyContinue | Sort-Object Name)
$haveRootfsParts = $partFiles.Count -gt 0
if ($haveRootfsParts) {
    Write-Host "== verifying and reassembling rootfs parts =="
    if (-not (Test-Path -LiteralPath (Join-Path $Out "rootfs.img.zst.sha256"))) { Fail "rootfs.img.zst.sha256 not found" }
    $zstOut = Join-Path $Out "rootfs.img.zst"
    $outFs = [System.IO.File]::Create($zstOut)
    try {
        foreach ($part in $partFiles) {
            $inFs = [System.IO.File]::OpenRead($part.FullName)
            try { $inFs.CopyTo($outFs) } finally { $inFs.Dispose() }
        }
    } finally { $outFs.Dispose() }
    $expected = ((Get-Content -LiteralPath (Join-Path $Out "rootfs.img.zst.sha256") -TotalCount 1) -split "\s+")[0].ToLower()
    $got = (Get-FileHash -LiteralPath $zstOut -Algorithm SHA256).Hash.ToLower()
    if ($got -ne $expected) { Fail "rootfs.img.zst: sha256 mismatch" }
    Write-Host "  [OK]   rootfs.img.zst"
    $rootfs = Join-Path $Out "rootfs.img"
    if (Get-Command zstd -ErrorAction SilentlyContinue) {
        & zstd -d -f $zstOut -o $rootfs
        if ($LASTEXITCODE -ne 0) { Fail "zstd failed to decompress rootfs.img.zst" }
        Write-Host "== decompressed: $rootfs =="
    } else {
        Write-Warning "zstd not found - decompress manually: zstd -d $zstOut -o $rootfs"
    }
}

if ($RunId -ne "" -and -not $haveRootfsParts) {
    if (-not (Get-Command zstd -ErrorAction SilentlyContinue)) { Fail "zstd is required for -RunId" }
    $artifactDir = Join-Path $Out "artifact"
    Remove-Item -Recurse -Force -ErrorAction SilentlyContinue $artifactDir
    Write-Host "== downloading build artifact pad2-kali-arm64-$RunId =="
    & gh run download $RunId --repo $Repo --name "pad2-kali-arm64-$RunId" --dir $artifactDir
    if ($LASTEXITCODE -ne 0) { Fail "failed to download artifact pad2-kali-arm64-$RunId" }
    $zst = Get-ChildItem -LiteralPath $artifactDir -Recurse -Filter "rootfs.img.zst" | Select-Object -First 1
    if (-not $zst) { Fail "rootfs.img.zst not found in artifact pad2-kali-arm64-$RunId" }
    $rootfs = Join-Path $Out "rootfs.img"
    & zstd -d -f $zst.FullName -o $rootfs
    if ($LASTEXITCODE -ne 0) { Fail "zstd failed to decompress rootfs.img.zst" }
    Get-Item $rootfs | Select-Object FullName, Length | Format-Table -AutoSize
}

Write-Host ""
Write-Host "Done. Files are in: $Out"
Get-ChildItem -LiteralPath $Out | Select-Object Name, Length | Format-Table -AutoSize
Write-Host "Next: verify the [OK] lines and follow docs/FULL.en.md (or docs/FULL.ru.md) for flashing."
