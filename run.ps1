[CmdletBinding()]
param([switch]$Quick, [switch]$SkipBuild)
$ErrorActionPreference = 'Stop'
$image = 'variant-tools:local'

function Invoke-DockerChecked {
    & docker @args
    if ($LASTEXITCODE -ne 0) { throw "Docker exited with code $LASTEXITCODE" }
}

Push-Location $PSScriptRoot
try {
    if (-not $SkipBuild) { Invoke-DockerChecked build -t $image . }
    $repo = "type=bind,source=$PSScriptRoot,target=/work"
    Invoke-DockerChecked run --rm --mount "$repo,readonly" $image bash scripts/check.sh
    if ($Quick) { return }

    $work = Join-Path $PSScriptRoot 'work'
    New-Item -ItemType Directory -Force -Path $work | Out-Null
    $archive = Join-Path $work 'GRCh38.d1.vd1.fa.tar.gz'
    $folder = 'GRCh38.d1.vd1_mainChr/sepChrs'
    $ref = Join-Path $work $folder
    if (-not (Test-Path -LiteralPath $ref -PathType Container)) {
        if (-not (Test-Path -LiteralPath $archive)) {
            $url = 'https://api.gdc.cancer.gov/data/254f697d-310d-4d7d-a27b-27fbf767a834'
            $part = "$archive.part"
            $expected = 875292571
            for ($attempt = 1; $attempt -le 5; $attempt++) {
                $size = 0
                if (Test-Path -LiteralPath $part) { $size = (Get-Item -LiteralPath $part).Length }
                if ($size -ge $expected) { break }
                Write-Host "GDC attempt $attempt/5, starting at byte $size"
                & curl.exe -fL -C - --connect-timeout 30 --speed-limit 1024 --speed-time 45 -o $part $url
                if ($LASTEXITCODE -eq 0) { break }
                if ($attempt -lt 5) { Start-Sleep -Seconds 5 }
            }
            if (!(Test-Path -LiteralPath $part) -or (Get-Item -LiteralPath $part).Length -ne $expected) {
                throw "Incomplete download. Run again to resume $part"
            }
            if ((Get-FileHash -LiteralPath $part -Algorithm MD5).Hash -ne '3ffbcfe2d05d43206f57f81ebb251dc9') {
                throw "GDC checksum mismatch. Move $part aside before restarting."
            }
            Move-Item -LiteralPath "$archive.part" -Destination $archive
        }
        Invoke-DockerChecked run --rm --mount $repo $image python3 scripts/prepare_reference.py --archive work/GRCh38.d1.vd1.fa.tar.gz --out "work/$folder"
    }
    foreach ($chrom in (@(1..22) + @('X','Y','M'))) {
        foreach ($suffix in @('fa','fa.fai')) {
            $path = Join-Path $ref "chr$chrom.$suffix"
            if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Missing $path" }
        }
    }
    $mount = "type=bind,source=$ref,target=/ref/$folder,readonly"
    Invoke-DockerChecked run --rm --mount $repo --mount $mount $image bash scripts/reproduce.sh
    Write-Host "Results: $work/results"
}
finally {
    Pop-Location
}
