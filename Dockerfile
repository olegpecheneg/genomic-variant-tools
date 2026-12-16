ARG UBUNTU_IMAGE=ubuntu:22.04
FROM ${UBUNTU_IMAGE}
SHELL ["/bin/bash", "-o", "pipefail", "-c"]
ENV SOFT=/soft

RUN sed -i 's|security.ubuntu.com|archive.ubuntu.com|g' /etc/apt/sources.list && apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    build-essential diffutils ca-certificates curl bzip2 cmake pkg-config perl gawk \
    zlib1g-dev libbz2-dev liblzma-dev libcurl4-openssl-dev libssl-dev libncurses-dev \
    python3-dev python3-pip python3-venv \
    && python3 -m venv /opt/build-env \
    && /opt/build-env/bin/python -m pip install --no-cache-dir setuptools==80.9.0 Cython==3.1.6 \
    && apt-get clean && rm -rf /var/lib/apt/lists/*

WORKDIR /work

# libdeflate 1.27 (2026-12-01)
RUN mkdir /tmp/build \
    && cd /tmp/build \
    && curl -fsSL --retry 3 https://github.com/ebiggers/libdeflate/releases/download/v1.27/libdeflate-1.27.tar.gz -o source.tar \
    && echo "fd87458fadf2cbac51d66762c81f41ed7c7a2bb42047f3c4e6cb74675bae9c72  source.tar" | sha256sum -c - \
    && tar xf source.tar --strip-components=1 \
    && cmake -S . -B build -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=$SOFT/libdeflate-1.27 -DCMAKE_INSTALL_LIBDIR=lib \
    && cmake --build build --parallel "$(nproc)" \
    && cmake --install build \
    && cd / \
    && rm -rf /tmp/build
ENV PATH=$SOFT/libdeflate-1.27/bin:$PATH \
    LIBDEFLATEGZIP=$SOFT/libdeflate-1.27/bin/libdeflate-gzip \
    LIBDEFLATEGUNZIP=$SOFT/libdeflate-1.27/bin/libdeflate-gunzip \
    LD_LIBRARY_PATH=$SOFT/libdeflate-1.27/lib

# HTSlib 1.25 (2026-10-27)
RUN mkdir /tmp/build \
    && cd /tmp/build \
    && curl -fsSL --retry 3 https://github.com/samtools/htslib/releases/download/1.25/htslib-1.25.tar.bz2 -o source.tar \
    && echo "158c271e4e2986bb2dd11283b640edc10c56695b293df77a109ce99480303730  source.tar" | sha256sum -c - \
    && tar xf source.tar --strip-components=1 \
    && CPPFLAGS="-I$SOFT/libdeflate-1.27/include" LDFLAGS="-L$SOFT/libdeflate-1.27/lib" ./configure --prefix=$SOFT/htslib-1.25 --with-libdeflate \
    && make -j"$(nproc)" \
    && make install \
    && cd / \
    && rm -rf /tmp/build
ENV PATH=$SOFT/htslib-1.25/bin:$PATH \
    BGZIP=$SOFT/htslib-1.25/bin/bgzip \
    TABIX=$SOFT/htslib-1.25/bin/tabix \
    HTSFILE=$SOFT/htslib-1.25/bin/htsfile \
    ANNOTTSV=$SOFT/htslib-1.25/bin/annot-tsv \
    REFCACHE=$SOFT/htslib-1.25/bin/ref-cache \
    LD_LIBRARY_PATH=$SOFT/htslib-1.25/lib:$LD_LIBRARY_PATH \
    HTS_PREFIX=$SOFT/htslib-1.25

# SAMtools 1.25 (2026-10-27)
RUN mkdir /tmp/build \
    && cd /tmp/build \
    && curl -fsSL --retry 3 https://github.com/samtools/samtools/releases/download/1.25/samtools-1.25.tar.bz2 -o source.tar \
    && echo "8bbd2b3cb447953149a74ab0b00e3ec4e88a789a27b8373a31fa6b5b2dee02b1  source.tar" | sha256sum -c - \
    && tar xf source.tar --strip-components=1 \
    && ./configure --prefix=$SOFT/samtools-1.25 --with-htslib=$HTS_PREFIX \
    && make -j"$(nproc)" \
    && make install \
    && cd / \
    && rm -rf /tmp/build
ENV PATH=$SOFT/samtools-1.25/bin:$PATH \
    SAMTOOLS=$SOFT/samtools-1.25/bin/samtools \
    ACE2SAM=$SOFT/samtools-1.25/bin/ace2sam \
    BLAST2SAMPL=$SOFT/samtools-1.25/bin/blast2sam.pl \
    BOWTIE2SAMPL=$SOFT/samtools-1.25/bin/bowtie2sam.pl \
    EXPORT2SAMPL=$SOFT/samtools-1.25/bin/export2sam.pl \
    FASTASANITIZEPL=$SOFT/samtools-1.25/bin/fasta-sanitize.pl \
    INTERPOLATE_SAMPL=$SOFT/samtools-1.25/bin/interpolate_sam.pl \
    MAQ2SAMLONG=$SOFT/samtools-1.25/bin/maq2sam-long \
    MAQ2SAMSHORT=$SOFT/samtools-1.25/bin/maq2sam-short \
    MD5FA=$SOFT/samtools-1.25/bin/md5fa \
    MD5SUMLITE=$SOFT/samtools-1.25/bin/md5sum-lite \
    NOVO2SAMPL=$SOFT/samtools-1.25/bin/novo2sam.pl \
    PLOTAMPLICONSTATS=$SOFT/samtools-1.25/bin/plot-ampliconstats \
    PLOTBAMSTATS=$SOFT/samtools-1.25/bin/plot-bamstats \
    PSL2SAMPL=$SOFT/samtools-1.25/bin/psl2sam.pl \
    SAM2VCFPL=$SOFT/samtools-1.25/bin/sam2vcf.pl \
    SAMTOOLSPL=$SOFT/samtools-1.25/bin/samtools.pl \
    SEQ_CACHE_POPULATEPL=$SOFT/samtools-1.25/bin/seq_cache_populate.pl \
    SEQ_CACHE_POPULATEPY=$SOFT/samtools-1.25/bin/seq_cache_populate.py \
    SOAP2SAMPL=$SOFT/samtools-1.25/bin/soap2sam.pl \
    WGSIM=$SOFT/samtools-1.25/bin/wgsim \
    WGSIM_EVALPL=$SOFT/samtools-1.25/bin/wgsim_eval.pl \
    ZOOM2SAMPL=$SOFT/samtools-1.25/bin/zoom2sam.pl

# BCFtools 1.25 (2026-10-27)
RUN mkdir /tmp/build \
    && cd /tmp/build \
    && curl -fsSL --retry 3 https://github.com/samtools/bcftools/releases/download/1.25/bcftools-1.25.tar.bz2 -o source.tar \
    && echo "f96e583d2315998645bb56756f1c8f230c489512db2655b0f623198ebc8a2d99  source.tar" | sha256sum -c - \
    && tar xf source.tar --strip-components=1 \
    && ./configure --prefix=$SOFT/bcftools-1.25 --with-htslib=$HTS_PREFIX \
    && make -j"$(nproc)" \
    && make install \
    && cd / \
    && rm -rf /tmp/build
ENV PATH=$SOFT/bcftools-1.25/bin:$PATH \
    BCFTOOLS=$SOFT/bcftools-1.25/bin/bcftools \
    COLORCHRSPL=$SOFT/bcftools-1.25/bin/color-chrs.pl \
    GFF2GFF=$SOFT/bcftools-1.25/bin/gff2gff \
    GFF2GFFPY=$SOFT/bcftools-1.25/bin/gff2gff.py \
    GUESSPLOIDYPY=$SOFT/bcftools-1.25/bin/guess-ploidy.py \
    PLOTROHPY=$SOFT/bcftools-1.25/bin/plot-roh.py \
    PLOTVCFSTATS=$SOFT/bcftools-1.25/bin/plot-vcfstats \
    ROHVIZ=$SOFT/bcftools-1.25/bin/roh-viz \
    RUNROHPL=$SOFT/bcftools-1.25/bin/run-roh.pl \
    VCFUTILSPL=$SOFT/bcftools-1.25/bin/vcfutils.pl \
    VRFSVARIANCES=$SOFT/bcftools-1.25/bin/vrfs-variances \
    BCFTOOLS_PLUGINS=$SOFT/bcftools-1.25/libexec/bcftools

# VCFtools 0.1.17 (2025-05-15)
RUN mkdir /tmp/build \
    && cd /tmp/build \
    && curl -fsSL --retry 3 https://github.com/vcftools/vcftools/releases/download/v0.1.17/vcftools-0.1.17.tar.gz -o source.tar \
    && echo "b9e0e1c3e86533178edb35e02c6c4de9764324ea0973bebfbb747018c2d2a42c  source.tar" | sha256sum -c - \
    && tar xf source.tar --strip-components=1 \
    && ./configure --prefix=$SOFT/vcftools-0.1.17 \
    && make -j"$(nproc)" \
    && make install PMDIR=share/perl5 \
    && cd / \
    && rm -rf /tmp/build
ENV PATH=$SOFT/vcftools-0.1.17/bin:$PATH \
    VCFTOOLS=$SOFT/vcftools-0.1.17/bin/vcftools \
    FILLAA=$SOFT/vcftools-0.1.17/bin/fill-aa \
    FILLANAC=$SOFT/vcftools-0.1.17/bin/fill-an-ac \
    FILLFS=$SOFT/vcftools-0.1.17/bin/fill-fs \
    FILLREFMD5=$SOFT/vcftools-0.1.17/bin/fill-ref-md5 \
    VCFANNOTATE=$SOFT/vcftools-0.1.17/bin/vcf-annotate \
    VCFCOMPARE=$SOFT/vcftools-0.1.17/bin/vcf-compare \
    VCFCONCAT=$SOFT/vcftools-0.1.17/bin/vcf-concat \
    VCFCONSENSUS=$SOFT/vcftools-0.1.17/bin/vcf-consensus \
    VCFCONTRAST=$SOFT/vcftools-0.1.17/bin/vcf-contrast \
    VCFCONVERT=$SOFT/vcftools-0.1.17/bin/vcf-convert \
    VCFFIXNEWLINES=$SOFT/vcftools-0.1.17/bin/vcf-fix-newlines \
    VCFFIXPLOIDY=$SOFT/vcftools-0.1.17/bin/vcf-fix-ploidy \
    VCFINDELSTATS=$SOFT/vcftools-0.1.17/bin/vcf-indel-stats \
    VCFISEC=$SOFT/vcftools-0.1.17/bin/vcf-isec \
    VCFMERGE=$SOFT/vcftools-0.1.17/bin/vcf-merge \
    VCFPHASEDJOIN=$SOFT/vcftools-0.1.17/bin/vcf-phased-join \
    VCFQUERY=$SOFT/vcftools-0.1.17/bin/vcf-query \
    VCFSHUFFLECOLS=$SOFT/vcftools-0.1.17/bin/vcf-shuffle-cols \
    VCFSORT=$SOFT/vcftools-0.1.17/bin/vcf-sort \
    VCFSTATS=$SOFT/vcftools-0.1.17/bin/vcf-stats \
    VCFSUBSET=$SOFT/vcftools-0.1.17/bin/vcf-subset \
    VCFTOTAB=$SOFT/vcftools-0.1.17/bin/vcf-to-tab \
    VCFTSTV=$SOFT/vcftools-0.1.17/bin/vcf-tstv \
    VCFVALIDATOR=$SOFT/vcftools-0.1.17/bin/vcf-validator \
    PERL5LIB=$SOFT/vcftools-0.1.17/share/perl5

# pysam 0.24.1 (2026-09-07)
# Extension modules link against earlier modules, so build them in dependency order.
ENV PYTHONPATH=$SOFT/pysam-0.24.1
RUN mkdir /tmp/build \
    && cd /tmp/build \
    && curl -fsSL --retry 3 https://files.pythonhosted.org/packages/01/d0/e9271669f97ce454d1aa97f9ce0d3e84376295f352ad6c5d2c3998e38f66/pysam-0.24.1.tar.gz -o source.tar \
    && echo "90f612afccdb454d2447ecb5229266c6e7f991093deed4ed0a791db01f7fc994  source.tar" | sha256sum -c - \
    && tar xf source.tar --strip-components=1 \
    && HTSLIB_MODE=external HTSLIB_INCLUDE_DIR="$HTS_PREFIX/include" HTSLIB_LIBRARY_DIR="$HTS_PREFIX/lib" \
       CFLAGS="-O1 -g0" /opt/build-env/bin/python setup.py build --build-lib="$PYTHONPATH" \
    && cd / && rm -rf /tmp/build \
    && python3 -c 'import pysam; assert pysam.__version__ == "0.24.1"'

# assign-ref-alt 1.0.0 (2026-12-16)
COPY src/assign_ref_alt.py /soft/assign-ref-alt-1.0.0/bin/assign-ref-alt
ENV PATH=$SOFT/assign-ref-alt-1.0.0/bin:$PATH \
    ASSIGNREFALT=$SOFT/assign-ref-alt-1.0.0/bin/assign-ref-alt
RUN chmod +x "$ASSIGNREFALT" && "$ASSIGNREFALT" --help >/dev/null
CMD ["/bin/bash"]
