#!/usr/bin/env bash
# ISOLATED UBUNTU VM ONLY. Check GitHub for no active/queued jobs FIRST.
# Removal token arrives on stdin; removes ONLY this assignment's volumes.
set -Eeuo pipefail
set +x
cd "$(dirname "$0")/.."
[[ "$(hostname)" == rikkei-ci-runner ]]
sudo -n docker compose stop runner
sudo -n docker compose run --rm --no-deps -T runner remove
sudo -n docker compose down --volumes
