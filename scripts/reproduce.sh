#!/usr/bin/env bash
# Use a fresh output directory so the original tables remain available for comparison.
set -euo pipefail
ref=${1:-/ref/GRCh38.d1.vd1_mainChr/sepChrs}
out=${2:-work/results}
mkdir -p "$out"
bash scripts/prepare.sh data/raw/FP_SNPs.txt "$out/input.tsv"
cmp "$out/input.tsv" data/prepared/FP_SNPs_10k_GB38_twoAllelsFormat.tsv
"$ASSIGNREFALT" --input "$out/input.tsv" --ref-dir "$ref" \
    --output "$out/FP_SNPs_10k_GB38_REF_ALT.tsv" --rejects "$out/unmatched.tsv" --log "$out/run.log"
python3 scripts/verify.py --ref-dir "$ref" --results "$out"
for file in FP_SNPs_10k_GB38_REF_ALT.tsv unmatched.tsv; do
    cmp "$out/$file" "data/results/$file"
done
echo "Both output tables match the committed files."
