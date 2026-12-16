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
