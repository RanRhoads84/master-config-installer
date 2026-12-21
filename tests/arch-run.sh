#!/usr/bin/env bash
set -euo pipefail

docker build -f Dockerfile.arch -t arch-shelltest . &&
    docker run --rm -it -v "$PWD:/home/builder/csi" arch-shelltest bash
