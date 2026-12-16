"""Exercise the CLI against small real .fa and .fai files."""
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

import pysam

SCRIPT = os.getenv("ASSIGNREFALT", str(Path(__file__).resolve().parents[1] / "src/assign_ref_alt.py"))
HEADER = "#CHROM\tPOS\tID\tallele1\tallele2"
ROW = "chr1\t1\trs1\ta\tC"


class AlleleTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.source = self.root / "source file.tsv"
        self.output = self.root / "result.tsv"
        self.log = self.root / "run.log"
        self.rejects = self.root / "missed.tsv"
        for chrom, seq in [("chr1", "ACNG"), ("chrX", "T")]:
            path = self.root / (chrom + ".fa")
            path.write_text(f">{chrom}\n{seq}\n")
            pysam.faidx(str(path))

    def invoke(self, content=None, *options):
        if content is not None:
            self.source.write_bytes(content.encode())
        return subprocess.run(
            [sys.executable, SCRIPT, "-i", self.source, "-o", self.output,
             "--ref-dir", self.root, "--log", self.log, "--rejects", self.rejects, *options],
            text=True, capture_output=True
        )

    def test_endings_bom_order_and_boundaries(self):
        for end in ("\r", "\n", "\r\n"):
            with self.subTest(end=end):
                p = self.invoke(end.join(["\ufeff" + HEADER, ROW, "chrX\t1\tx\tG\tT",
                                          "chr1\t4\ty\tT\tG"]))
                self.assertEqual(p.returncode, 0, p.stderr)
                self.assertEqual(self.output.read_bytes(),
                                 b"#CHROM\tPOS\tID\tREF\tALT\nchr1\t1\trs1\tA\tC\n"
                                 b"chrX\t1\tx\tT\tG\nchr1\t4\ty\tG\tT\n")
                self.assertRegex(self.log.read_text(), r"T\d\d:\d\d:\d\dZ INFO Done")
                self.assertIn("allele2_ref=2", p.stderr)

    def test_mismatch_and_ambiguous_genome(self):
        p = self.invoke(HEADER + "\nchr1\t2\tx\tA\tG\nchr1\t3\ty\tT\tG")
        self.assertEqual(p.returncode, 0, p.stderr)
        self.assertIn("rejected=2", p.stderr)
        self.assertEqual(self.rejects.read_text().splitlines()[1:],
                         ["chr1\t2\tx\tA\tG\tC", "chr1\t3\ty\tT\tG\tN"])
        self.assertEqual(len(self.output.read_text().splitlines()), 1)

    def test_invalid_input_preserves_results(self):
        self.output.write_text("previous")
        self.rejects.write_text("previous rejects")
        for bad in ["bad header", HEADER, *[HEADER + "\n" + ROW + "\n" + row for row in
                    ["chr1", "chr1\t0\tx\tC\tT", "chr1\t5\tx\tA\tG", "chr1\t2\tx\tA\tA",
                     "chr1\t2\tx\tC\tAT", "chr1\t2\tx\tC\tN", "../chr1\t2\tx\tC\tT"]]]:
            with self.subTest(bad=bad):
                p = self.invoke(bad)
                self.assertEqual(p.returncode, 1)
                self.assertIn("ERROR", p.stderr)
                self.assertEqual(self.output.read_text(), "previous")
                self.assertEqual(self.rejects.read_text(), "previous rejects")

    def test_missing_input(self):
        p = self.invoke()
        self.assertEqual(p.returncode, 1)
        self.assertIn(self.source.name, p.stderr)

    def test_missing_index(self):
        (self.root / "chr1.fa.fai").unlink()
        p = self.invoke(HEADER + "\n" + ROW)
        self.assertEqual(p.returncode, 1)
        self.assertIn("chr1.fa.fai", p.stderr)

    def test_protect_input(self):
        content = HEADER + "\n" + ROW
        p = self.invoke(content, "--log", self.source)
        self.assertEqual(p.returncode, 2)
        self.assertEqual(self.source.read_text(), content)

    def test_help(self):
        p = subprocess.run([sys.executable, SCRIPT, "--help"], text=True, capture_output=True)
        self.assertEqual(p.returncode, 0)
        self.assertIn("--ref-dir", p.stdout)
