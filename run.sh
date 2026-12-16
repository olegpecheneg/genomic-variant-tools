#!/usr/bin/env bash
# Run from Linux or WSL. Keep downloaded data and generated tables out of Git.
set -euo pipefail
cd "$(dirname "$0")"
native=0
quick=0
for option in "$@"; do
    case "$option" in
        --native) native=1 ;;
        --quick) quick=1 ;;
        -h|--help) echo "Usage: bash run.sh [--quick] [--native]"; exit 0 ;;
        *) echo "Unknown option: $option" >&2; exit 2 ;;
    esac
done

mkdir -p work/results
if (( native )); then
    export ASSIGNREFALT="$PWD/src/assign_ref_alt.py"
    command -v samtools >/dev/null || { echo "samtools is required on PATH" >&2; exit 1; }
    python3 -c 'import pysam'
    python3 -m unittest discover -s tests -v
    bash tests/test_prepare.sh
else
    command -v docker >/dev/null || { echo "Docker unavailable. Check WSL integration or use --native." >&2; exit 1; }
    image=variant-tools:local
    docker build -t "$image" .
    container=(docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp -v "$PWD:/work:ro")
    "${container[@]}" "$image" bash scripts/check.sh
fi
echo "GRAF preparation verified."
if (( quick )); then exit 0; fi

folder=GRCh38.d1.vd1_mainChr/sepChrs
root=${REF_ROOT:-/mnt/data/ref}
if [[ -z ${REF_ROOT:-} && ! -d "$root/$folder" ]]; then root="$PWD/work/ref"; fi
mkdir -p "$root"
root=$(cd "$root" && pwd -P)
ref="$root/$folder"
if [[ ! -d "$ref" ]]; then
    archive=GRCh38.d1.vd1.fa.tar.gz
    if [[ ! -f "$root/$archive" ]]; then
        part="$root/$archive.part"
        for attempt in {1..5}; do
            if [[ -f "$part" && $(stat -c %s "$part") -ge 875292571 ]]; then break; fi
            echo "GDC attempt $attempt/5"
            if curl -fL -C - --connect-timeout 30 --speed-limit 1024 --speed-time 45 \
                -o "$part" https://api.gdc.cancer.gov/data/254f697d-310d-4d7d-a27b-27fbf767a834; then
                break
            fi
            if (( attempt < 5 )); then sleep 5; fi
        done
        if [[ ! -f "$part" || $(stat -c %s "$part") -ne 875292571 ]]; then
            echo "Incomplete download. Run again to resume $part" >&2
            exit 1
        fi
        if ! echo "3ffbcfe2d05d43206f57f81ebb251dc9  $part" | md5sum -c -; then
            echo "Move $part aside before restarting." >&2
            exit 1
        fi
        mv "$part" "$root/$archive"
    fi
    if (( native )); then
        python3 scripts/prepare_reference.py --archive "$root/$archive" --out "$ref"
    else
        "${container[@]}" -v "$root:/ref" "$image" python3 scripts/prepare_reference.py \
            --archive "/ref/$archive" --out "/ref/$folder"
    fi
fi
for file in "$ref"/chr{{1..22},X,Y,M}.fa{,.fai}; do
    [[ -s "$file" ]] || { echo "Missing or empty file: $file" >&2; exit 1; }
done
if (( native )); then
    bash scripts/reproduce.sh "$ref"
else
    "${container[@]}" -v "$ref:/ref/$folder:ro" -v "$PWD/work/results:/results" \
        "$image" bash scripts/reproduce.sh "/ref/$folder" /results
fi
