#!/usr/bin/env bash
# Check the archived panel, CRLF handling and failure on incomplete input.
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
raw=data/raw/FP_SNPs.txt
prepared=data/prepared/FP_SNPs_10k_GB38_twoAllelsFormat.tsv
for file in "$raw" "$tmp/crlf.txt"; do
    if [[ "$file" != "$raw" ]]; then sed 's/$/\r/' "$raw" > "$file"; fi
    bash scripts/prepare.sh "$file" "$tmp/result.tsv"
    cmp "$prepared" "$tmp/result.tsv"
done
awk -F '\t' '
NR==1 {if ($0!="#CHROM\tPOS\tID\tallele1\tallele2") exit 1; next}
NF!=5 || $1!~/^chr([1-9]|1[0-9]|2[0-2])$/ || $3!~/^rs[0-9]+$/ {exit 1}
{seen[$1]=1}
END {if (NR!=10001 || length(seen)!=22) exit 1}
' "$tmp/result.tsv"
sed '$d' "$raw" > "$tmp/truncated.txt"
if bash scripts/prepare.sh "$tmp/truncated.txt" "$tmp/result.tsv" 2>"$tmp/error"; then
    echo "Truncated GRAF panel was accepted" >&2
    exit 1
fi
cmp "$prepared" "$tmp/result.tsv"
echo "Verified 10000 autosomal markers on 22 chromosomes, LF/CRLF and truncated input."
