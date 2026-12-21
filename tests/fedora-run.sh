#!/usr/bin/env bash
set -euo pipefail

docker build -f Dockerfile.fedora -t fedora-shelltest . &&
    docker run --rm -it -v "$PWD:/home/builder/csi" fedora-shelltest bash
