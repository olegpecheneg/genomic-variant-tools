#!/usr/bin/env bash
# Run from the repository root, with the installed command on PATH.
set -euo pipefail
for name in SAMTOOLS BCFTOOLS VCFTOOLS BGZIP TABIX HTSFILE ANNOTTSV REFCACHE LIBDEFLATEGZIP LIBDEFLATEGUNZIP ASSIGNREFALT; do
    test -x "${!name}" || { echo "Missing executable: $name" >&2; exit 1; }
done
samtools --help >/dev/null
"$SAMTOOLS" --version
"$BCFTOOLS" --version
"$VCFTOOLS" --version
"$BCFTOOLS" plugin -l | grep -Fx fill-tags
perl -MVcf -e 1
"$ASSIGNREFALT" --help
python3 -m unittest discover -s tests -v
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
bash scripts/prepare.sh data/raw/FP_SNPs.txt "$tmp/prepared.tsv"
cmp "$tmp/prepared.tsv" data/prepared/FP_SNPs_10k_GB38_twoAllelsFormat.tsv
