#!/usr/bin/env bash
set -Eeuo pipefail
set +x
umask 077
cd /opt/actions-runner

readonly state_files=(.runner .credentials .credentials_rsaparams .env .path)
restore_state() {
  for file in "${state_files[@]}"; do
    if [[ -f "/runner-auth/$file" ]]; then
      cp -- "/runner-auth/$file" "$file"
    fi
  done
}
save_state() {
  for file in "${state_files[@]}"; do
    if [[ -f "$file" ]]; then
      install -m 0600 "$file" "/runner-auth/$file"
    fi
  done
}

case "${1:-run}" in
  register)
    : "${REPO_URL:?}" "${RUNNER_NAME:?}" "${RUNNER_LABELS:?}"
    [[ "$REPO_URL" == https://github.com/ng-trng-phcc/md05_ss07_bai_04 ]]
    [[ "$RUNNER_NAME" == quickbite-restaurant-ss07-bai04 ]]
    [[ "$RUNNER_LABELS" == quickbite-restaurant-ci ]]
    [[ "${RUNNER_WORKDIR:-_work}" == _work ]]
    if [[ -f /runner-auth/.runner ]]; then
      echo 'Refusing to overwrite an existing registration.' >&2
      exit 78
    fi
    IFS= read -r token
    [[ -n "$token" ]]
    ./config.sh --unattended --url "$REPO_URL" --token "$token" \
      --name "$RUNNER_NAME" --labels "$RUNNER_LABELS" \
      --work _work --disableupdate
    unset token
    save_state
    ;;
  remove)
    restore_state
    IFS= read -r token
    [[ -n "$token" && -f .runner ]]
    ./config.sh remove --token "$token"
    unset token
    for file in "${state_files[@]}"; do
      rm -f -- "/runner-auth/$file" "$file"
    done
    ;;
  run)
    restore_state
    [[ -f .runner && -f .credentials ]]
    ./run.sh &
    child=$!
    stop_runner() { kill -TERM "$child"; }
    trap stop_runner TERM INT
    set +e
    wait "$child"
    result=$?
    if kill -0 "$child" 2>/dev/null; then
      wait "$child"
      result=$?
    fi
    set -e
    save_state
    exit "$result"
    ;;
  *) echo 'Usage: runner-entrypoint [register|run|remove]' >&2; exit 64 ;;
esac
