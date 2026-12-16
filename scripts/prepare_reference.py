"""Extract and index only primary chromosomes from the GDC GRCh38.d1.vd1 archive."""
import argparse
import hashlib
from pathlib import Path
import tarfile
import tempfile

import pysam

MD5 = "3ffbcfe2d05d43206f57f81ebb251dc9"
MAIN = {f"chr{x}" for x in [*range(1, 23), "M", "X", "Y"]}


def extract(stream, folder):
    seen = set()
    target = None
    try:
        for line in stream:
            if line.startswith(b">"):
                if target:
                    target.close()
                    target = None
                name = line[1:].split()[0].decode("ascii")
                if name in MAIN:
                    target = (folder / (name + ".fa")).open("xb")
                    seen.add(name)
                    print(f"Extracting {name} ({len(seen)}/{len(MAIN)})", flush=True)
            if target:
                target.write(line)
    finally:
        if target:
            target.close()
    if seen != MAIN:
        raise ValueError(f"Missing chromosomes: {sorted(MAIN - seen)}")
    for i, path in enumerate(sorted(folder.glob("*.fa")), 1):
        print(f"Indexing {path.name} ({i}/{len(MAIN)})", flush=True)
        pysam.faidx(str(path))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--archive", required=True, type=Path)
    parser.add_argument("--out", required=True, type=Path)
    args = parser.parse_args()
    print(f"Checking MD5 of {args.archive}", flush=True)
    digest = hashlib.md5()
    with args.archive.open("rb") as source:
        for block in iter(lambda: source.read(2**20), b""):
            digest.update(block)
    if digest.hexdigest() != MD5:
        parser.error("GDC archive checksum mismatch")
    args.out.parent.mkdir(parents=True, exist_ok=True)
    if args.out.exists():
        parser.error(f"{args.out} already exists. Choose a new directory.")
    with tempfile.TemporaryDirectory(dir=args.out.parent) as temp:
        folder = Path(temp) / "sepChrs"
        folder.mkdir()
        with tarfile.open(args.archive, "r|gz") as archive:
            for member in archive:
                if member.isfile() and Path(member.name).name == "GRCh38.d1.vd1.fa":
                    with archive.extractfile(member) as stream:
                        extract(stream, folder)
                    break
            else:
                parser.error("GRCh38.d1.vd1.fa not found")
        folder.rename(args.out)
    print(f"Indexed {len(MAIN)} chromosomes in {args.out}")


if __name__ == "__main__":
    main()
