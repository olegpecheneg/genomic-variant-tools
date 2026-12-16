"""Cross-check every prepared SNP with samtools faidx and both result tables."""
from collections import defaultdict
from pathlib import Path
import argparse
import subprocess
import tempfile


def rows(path):
    with path.open(encoding="utf-8") as handle:
        next(handle)
        return [line.rstrip("\n").split("\t") for line in handle]


def check(source, matched, unmatched, ref):
    groups = defaultdict(list)
    for chrom, pos, *_ in source:
        groups[chrom].append(f"{chrom}:{pos}-{pos}")
    bases = {}
    with tempfile.TemporaryDirectory() as temp:
        regions = Path(temp) / "regions"
        for chrom, queries in groups.items():
            regions.write_text("\n".join(queries) + "\n")
            lines = subprocess.check_output(
                ["samtools", "faidx", "-r", regions, ref / f"{chrom}.fa"], text=True
            ).splitlines()
            if lines[::2] != [">" + q for q in queries]:
                raise ValueError(f"{chrom}: unexpected faidx coordinates")
            bases.update(zip(queries, lines[1::2]))
    expected, rejected = [], []
    for chrom, pos, ident, a, b in source:
        base = bases[f"{chrom}:{pos}-{pos}"].upper()
        if base in (a, b):
            expected.append([chrom, pos, ident, base, b if base == a else a])
        else:
            rejected.append([chrom, pos, ident, a, b, base])
    if expected != matched or rejected != unmatched:
        raise ValueError("Result tables differ from samtools faidx")
    print(f"Verified {len(source)} positions: {len(expected)} matched, {len(rejected)} unmatched")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--ref-dir", type=Path, default=Path("/ref/GRCh38.d1.vd1_mainChr/sepChrs"))
    parser.add_argument("--results", type=Path, default=Path("data/results"))
    args = parser.parse_args()
    check(rows(Path("data/prepared/FP_SNPs_10k_GB38_twoAllelsFormat.tsv")),
          rows(args.results / "FP_SNPs_10k_GB38_REF_ALT.tsv"),
          rows(args.results / "unmatched.tsv"), args.ref_dir)
