#!/usr/bin/env bash
# Convert GRAF 2.4 coordinates to a two-allele TSV. Never infer REF here.
set -euo pipefail
input=${1:-data/raw/FP_SNPs.txt}
output=${2:-data/prepared/FP_SNPs_10k_GB38_twoAllelsFormat.tsv}
tmp=$(mktemp "$output.XXXXXX")
trap 'rm -f "$tmp"' EXIT
awk -F '\t' '
BEGIN { OFS="\t" }
{ sub(/\r$/, "") }
NR==1 {
    if ($0!="rs#\tchromosome\tGB37_position\tGB38_position\tallele1\tallele2") exit 1
    print "#CHROM","POS","ID","allele1","allele2"
    next
}
NF!=6 || $1!~/^[0-9]+$/ || $2!~/^[0-9]+$/ || $2<1 || $2>23 { exit 1 }
$2==23 { x++; next }
$4!~/^[1-9][0-9]*$/ { exit 1 }
{ print "chr"$2,$4,"rs"$1,$5,$6; n++ }
END { if (x!=1000 || n!=10000) exit 1 }
' "$input" > "$tmp" || { echo "Invalid GRAF 2.4 file or unexpected marker counts" >&2; exit 1; }
mv "$tmp" "$output"
