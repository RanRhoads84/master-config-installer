#!/usr/bin/env bash
set -euo pipefail

docker build -f Dockerfile.ubuntu -t ubuntu-shelltest . &&
    docker run --rm -it -v "$PWD:/home/builder/csi" ubuntu-shelltest bash
