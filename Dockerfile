FROM ubuntu:22.04
SHELL ["/bin/bash", "-o", "pipefail", "-c"]
ENV SOFT=/soft

RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    build-essential ca-certificates curl bzip2 cmake pkg-config perl gawk \
    zlib1g-dev libbz2-dev liblzma-dev libcurl4-openssl-dev libssl-dev libncurses-dev \
    python3-dev python3-pip \
    && python3 -m pip install --no-cache-dir setuptools==80.9.0 Cython==3.1.6 \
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
