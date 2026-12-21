# Development & testing

## Recommended workflow

1. Run the installer in dry-run mode first.
2. Use the test harness scripts under `tests/scripts/`.
3. Inspect logs in `tests/test_dry_results/` and `<repo>/modularconfig-install.log`.

## Dry-run

```bash
./install.sh --dry-run
```

Dry-run mode prints commands without executing them. It does not skip interactive prompts — `--dry-run` and `--yes` are independent flags. To run fully non-interactively, combine both:

```bash
./install.sh --dry-run --yes
```

## Non-interactive test runs

Install selected groups without prompts:

```bash
./install.sh --groups "Shell Tools" --yes --dry-run
```

## Package manager matrix tests

These scripts exercise dry-run behavior across supported PMs:

```bash
tests/scripts/test_dry_all_pm.sh
tests/scripts/trace_dry_all_pm.sh
```

- `test_dry_all_pm.sh` runs standard dry-runs.
- `trace_dry_all_pm.sh` runs with `bash -x` for deeper troubleshooting.

## Unit tests

```bash
bats tests/bats/
```

## Container tests

`tests/` has a Dockerfile for each of `arch`, `debian`, `fedora` and `ubuntu` to try a real install. Each image has a `builder` user with passwordless sudo. From the repo root:

```bash
distro=debian
docker build -f "tests/Dockerfile.$distro" -t "$distro-shelltest" tests &&
    docker run --rm -it -v "$PWD:/home/builder/csi" "$distro-shelltest" bash
```

In the container, run the installer from `/home/builder/csi` (the Ubuntu image starts one level up, so `cd csi` first). The repo is mounted read-write, so the installer log lands in your checkout.

## Log locations

- Default installer log: `<repo>/modularconfig-install.log`
- Test artifacts: `tests/test_dry_results/`

## Editing package groups

- Keep group headers in `packages/pkg-list.txt` aligned with the installer menu labels.
- When adding distro-specific package name variants, consider updating the mapping logic in `install.sh`.

## Style

This repo is Bash-first.

- Prefer `#!/usr/bin/env bash`.
- Favor strict mode (`set -euo pipefail` + safe `IFS`) for new scripts.
- Use `lower_snake_case` for functions; uppercase for constants.
