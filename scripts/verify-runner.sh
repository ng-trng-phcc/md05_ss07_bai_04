#!/usr/bin/env bash
set -Eeuo pipefail
cd "$(dirname "$0")/.."
[[ "$(hostname)" == rikkei-ci-runner ]]
sudo -n systemctl is-active docker
stat -c '%F %U:%G %a GID=%g %n' /var/run/docker.sock
sudo -n docker compose config -q
sudo -n docker compose ps
sudo -n docker inspect rikkei-ss07-bai04-runner \
  --format 'Privileged={{.HostConfig.Privileged}} User={{.Config.User}} Groups={{json .HostConfig.GroupAdd}} Mounts={{json .Mounts}}'
host_id=$(sudo -n docker info --format '{{.ID}}')
runner_id=$(sudo -n docker compose exec -T runner docker info --format '{{.ID}}')
[[ "$host_id" == "$runner_id" ]]
printf 'Same Docker daemon verified: %s\n' "$host_id"
sudo -n docker compose exec -T runner bash -ceu '
  whoami
  id
  docker --version
  docker info
  test -w /opt/actions-runner/_work
  stat -c "%U:%G %a %n" /opt/actions-runner/_work
  ./bin/Runner.Listener --version
'
