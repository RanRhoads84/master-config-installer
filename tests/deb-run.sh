#!/usr/bin/env bash
set -euo pipefail

docker build -f Dockerfile.debian -t debian-shelltest . &&
    docker run --rm -it -v "$PWD:/home/builder/csi" debian-shelltest bash
