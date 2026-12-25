# Lifecycle — isolated guest only

## Preconditions

1. Repository must be PRIVATE; no queued/running jobs from untrusted changes. Confirm GitHub CLI account `ng-trng-phcc` without changing shared auth.
2. Inspect shared guest activity; do not deploy alongside another socket-using assignment without confirmed safe ownership. Preserve `rikkei-staging`.
3. If retained VM is off and not in use, run existing read-only reuse script from SS08: `bash /home/white_ember/DevOps-Lab/md05_ss08_bai_01/scripts/start-vm.sh`. Check physical available RAM before starting, never resize VM here.
4. `ssh rikkei-ci-runner` uses existing `runneradmin` account, guest 10.0.2.15, host loopback port 2228. Adapted deployment location: `/home/runneradmin/ss07-bai-04/`.

## Deploy

Transfer only runner/, scripts/, docker-compose.yml and non-secret .env.example to dedicated guest directory. Do not transfer a PAT, private key, physical Docker socket or GitHub authentication config.

```bash
# Ubuntu guest, directory ~/ss07-bai-04
cp .env.example .env
chmod 600 .env
# Set DOCKER_SOCKET_GID to actual numeric result (initially 988):
stat -c '%F %U:%G %a %g' /var/run/docker.sock
sudo -n systemctl is-active docker
sudo -n docker compose config -q
sudo -n docker compose build runner
```

On workstation, stream a newly acquired one-hour registration token. `set +x`; do not echo it into a terminal, store in Git or Docker environment metadata:

```bash
set -o pipefail
gh api --method POST repos/ng-trng-phcc/md05_ss07_bai_04/actions/runners/registration-token --jq .token \
  | ssh rikkei-ci-runner 'cd ~/ss07-bai-04; bash scripts/register-runner.sh'
```

Entrypoint reads token from stdin, validates repository/name/label/workdir, calls official `config.sh --unattended --url ... --token ... --name ... --labels ... --work _work --disableupdate` (no --replace), copies selected state to protected auth volume, exits. Script starts listener via `docker compose up -d runner`. No token remains in persistent Docker environment. Rebuild/update the pinned runner before reuse when required by GitHub.

## Verify before any push

```bash
# Guest
bash scripts/verify-runner.sh
sudo -n docker compose logs --tail 30 runner
# Workstation; inspect sanitized non-secret fields only
gh api repos/ng-trng-phcc/md05_ss07_bai_04/actions/runners \
  --jq '{total_count,runners:[.runners[]|{id,name,status,busy,labels:[.labels[].name]}]}'
```

Open actual Settings → Actions → Runners. Must show `quickbite-restaurant-ss07-bai04`, Idle, custom label. Container running is not enough. Compare registered runner ID with the actual successful run's `/actions/runs/RUN_ID/jobs` response.

## Idle recreation and persistence

Only while API confirms online, busy:false and no queued/running workflow: write a harmless assignment-specific marker under `_work` outside the checkout; record container ID; `sudo -n docker compose up -d --force-recreate runner`; verify new container ID, marker contents, same volume, restored registration and online Idle. Remove marker. Never recreate mid-job. Auth volume restores registration; workspace volume does not provide authentication.

## Finish, cleanup, then publish

1. Keep listener online for the exact final commit's workflow, not merely an earlier implementation run.
2. Download final run's artifact; validate ZIP/JAR/classes and compare to SHA-256 printed in the **same final run**.
3. Verify no queued/running assignment jobs; runner idle. Obtain a fresh removal token, stream only over stdin:

```bash
set -o pipefail
gh api --method POST repos/ng-trng-phcc/md05_ss07_bai_04/actions/runners/remove-token --jq .token \
  | ssh rikkei-ci-runner 'cd ~/ss07-bai-04; bash scripts/remove-runner.sh'
gh api repos/ng-trng-phcc/md05_ss07_bai_04/actions/runners --jq .total_count
```

4. Script stops listener; official config.sh removes repository registration; fixed auth files erased; `compose down --volumes` removes only this project's work/auth volumes. Verify no assignment containers/volumes, no remaining runner registration or token files. Keep reproducible source/image and VM. No global prune.
5. Audit **all Git revisions**, docs, screenshots and exact 19 Release assets. JAR is published only as the actual CI-downloaded Release asset, not committed to Git. Recheck account/remote main equality, final workflow conclusion and job routing.
6. Publish through supported CLI, not an undocumented API workaround:

```bash
gh repo edit ng-trng-phcc/md05_ss07_bai_04 --visibility public --accept-visibility-change-consequences
```

7. Verify repository, tagged Release and historical successful run without credentials. Record actual cleanup/final run in Release notes and final report, **no additional push after deregistration**. In-repo verification may refer to implementation run to avoid a self-referencing commit cycle.
8. Restore VM's original power state only if not being used by another assignment. At this task's preflight it was already running; do not shut it down to match SS08's older README.

Subsequent push-triggered jobs require a newly registered compatible runner; while none is registered they queue. Restore private/restricted access **before** future registration. Do not leave a socket-enabled persistent runner attached to the public grading repository.
