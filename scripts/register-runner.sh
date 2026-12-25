#!/usr/bin/env bash
# ISOLATED UBUNTU VM ONLY. Short-lived token arrives on stdin, never Docker env.
set -Eeuo pipefail
set +x
cd "$(dirname "$0")/.."
[[ "$(hostname)" == rikkei-ci-runner ]]
[[ -S /var/run/docker.sock ]]
sudo -n docker compose config -q
sudo -n docker compose run --rm --no-deps -T runner register
sudo -n docker compose up -d runner
