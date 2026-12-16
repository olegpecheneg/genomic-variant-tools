#!/usr/bin/env python3
"""Assign REF and ALT to biallelic SNPs using indexed chromosome FASTAs."""
import argparse
from contextlib import ExitStack
import logging
from pathlib import Path
import re
import tempfile
import time

import pysam

HEADER = "#CHROM\tPOS\tID\tallele1\tallele2"
DEFAULT_REF = Path("/ref/GRCh38.d1.vd1_mainChr/sepChrs")


def arguments():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("-i", "--input", type=Path, required=True,
                        help="TSV with #CHROM, POS (1-based), ID, allele1, allele2")
    parser.add_argument("-o", "--output", type=Path, required=True,
                        help="TSV of direct matches in REF, ALT order")
    parser.add_argument("--ref-dir", type=Path, default=DEFAULT_REF,
                        help=f"directory of chr*.fa and chr*.fa.fai (default {DEFAULT_REF})")
    parser.add_argument("--log", type=Path, help="UTC log (default OUTPUT.log)")
    parser.add_argument("--rejects", type=Path, help="unmatched records (default OUTPUT.rejects.tsv)")
    args = parser.parse_args()
    args.log = args.log or Path(str(args.output) + ".log")
    args.rejects = args.rejects or Path(str(args.output) + ".rejects.tsv")
    paths = [args.input, args.output, args.rejects, args.log]
    for i, path in enumerate(paths):
        for other in paths[:i]:
            if path.resolve() == other.resolve() or (path.exists() and other.exists()
                                                     and path.samefile(other)):
                parser.error("input, output, rejects and log must be distinct files")
        if i and (path.is_dir() or path.resolve().suffix in {".fa", ".fai"}):
            parser.error(f"unsafe output path: {path}")
    return args


def parse(line, number):
    fields = line.rstrip("\n").split("\t")
    if len(fields) != 5:
        raise ValueError(f"line {number}: expected 5 tab-separated fields")
    chrom, pos, ident, a, b = fields
    if not re.fullmatch(r"chr([1-9]|1[0-9]|2[0-2]|[MXY])", chrom):
        raise ValueError(f"line {number}: unsupported chromosome {chrom!r}")
    if not re.fullmatch("[1-9][0-9]*", pos) or not ident.strip():
        raise ValueError(f"line {number}: expected positive POS and nonempty ID")
    a, b = a.upper(), b.upper()
    if not re.fullmatch("[ACGT]{2}", a + b) or a == b:
        raise ValueError(f"line {number}: expected two different A/C/G/T alleles")
    return chrom, int(pos), ident, a, b


def convert(args, source, output, rejects):
    if source.readline().rstrip("\n") != HEADER:
        raise ValueError(f"line 1: expected header {HEADER!r}")
    print("#CHROM", "POS", "ID", "REF", "ALT", sep="\t", file=output)
    print(HEADER, "genome_base", sep="\t", file=rejects)
    first = second = missed = 0
    references = {}
    with ExitStack() as stack:
        for number, line in enumerate(source, 2):
            chrom, pos, ident, a, b = parse(line, number)
            if chrom not in references:
                path = args.ref_dir / f"{chrom}.fa"
                for required in (path, Path(str(path) + ".fai")):
                    if not required.is_file():
                        raise FileNotFoundError(f"missing reference or index: {required}")
                fasta = stack.enter_context(pysam.FastaFile(str(path)))
                if fasta.references != [chrom]:
                    raise ValueError(f"{path}: expected one FASTA record named {chrom}")
                references[chrom] = fasta
                logging.info("Reading %s from line %d", chrom, number)
            fasta = references[chrom]
            if pos > fasta.get_reference_length(chrom):
                raise ValueError(f"line {number}: {chrom}:{pos} outside reference")
            # FASTA fetch uses a zero-based, half-open interval.
            ref = fasta.fetch(chrom, pos - 1, pos).upper()
            if len(ref) != 1:
                raise ValueError(f"line {number}: cannot read {chrom}:{pos}")
            if ref == a:
                first += 1
                alt = b
            elif ref == b:
                second += 1
                alt = a
            else:
                missed += 1
                print(chrom, pos, ident, a, b, ref, sep="\t", file=rejects)
                logging.warning("No direct match: %s %s:%d %s/%s genome=%s",
                                ident, chrom, pos, a, b, ref)
                continue
            print(chrom, pos, ident, ref, alt, sep="\t", file=output)
    if first + second + missed == 0:
        raise ValueError("input has no data rows")
    return first, second, missed


def main():
    args = arguments()
    logging.Formatter.converter = time.gmtime
    try:
        logging.basicConfig(level=logging.INFO, format="%(asctime)sZ %(levelname)s %(message)s",
                            datefmt="%Y-%m-%dT%H:%M:%S",
                            handlers=[logging.FileHandler(args.log, mode="w", encoding="utf-8"),
                                      logging.StreamHandler()])
        logging.info("Start %s, pysam %s", args.input, pysam.__version__)
        # Stage each file on its destination filesystem until validation finishes.
        with ExitStack() as stack:
            staged = []
            for dest in (args.output, args.rejects):
                folder = stack.enter_context(tempfile.TemporaryDirectory(dir=dest.parent))
                staged.append(Path(folder) / "rows.tsv")
            with (args.input.open(encoding="utf-8-sig", newline=None) as source,
                  staged[0].open("w", encoding="utf-8", newline="") as output,
                  staged[1].open("w", encoding="utf-8", newline="") as rejects):
                first, second, missed = convert(args, source, output, rejects)
            staged[1].replace(args.rejects)
            staged[0].replace(args.output)
        logging.info("Done total=%d allele1_ref=%d allele2_ref=%d written=%d rejected=%d",
                     first + second + missed, first, second, first + second, missed)
    except (OSError, ValueError, OverflowError, KeyError) as error:
        logging.error("%s", error)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
