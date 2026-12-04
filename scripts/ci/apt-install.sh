#!/usr/bin/env bash
# Installs Debian packages on a CI runner without hanging a job (B38): one place for every workflow's
# apt-get. Each try runs `apt-get update` and `apt-get install -y --no-install-recommends <pkgs>` with
# apt's own retries and HTTP timeouts, each command capped by `timeout`; up to APT_TRIES tries with a
# growing pause, then a clear failure. The worst case, 3 x 2 x 120 s + 30 s = 12.5 min, stays under
# the steps' timeout-minutes of 15, so the log ends in the give-up message. Two apt-get hangs of 30 and
# 49 minutes on 2026-12-03 led here.
# Usage: bash scripts/ci/apt-install.sh <package>...
# Env:   APT_TRIES (3), APT_TIMEOUT seconds per command (120), APT_BACKOFF seconds (10, times the try),
#        SUDO (sudo; empty as root). Exit: 0 installed, 1 every try failed, 2 no package named.
set -euo pipefail

[ $# -gt 0 ] || { echo "apt-install: name at least one package" >&2; exit 2; }
tries="${APT_TRIES:-3}"
limit="${APT_TIMEOUT:-120}"
backoff="${APT_BACKOFF:-10}"
if [ "$(id -u)" = 0 ]; then sudo_cmd="${SUDO-}"; else sudo_cmd="${SUDO-sudo}"; fi
opts=(-o Acquire::Retries=3 -o Acquire::http::Timeout=30 -o Acquire::https::Timeout=30)

for try in $(seq 1 "$tries"); do
  if timeout "$limit" $sudo_cmd apt-get "${opts[@]}" update &&
    timeout "$limit" $sudo_cmd apt-get "${opts[@]}" install -y --no-install-recommends "$@"; then
    echo "apt-install: installed $* (try $try of $tries)"
    exit 0
  fi
  echo "apt-install: try $try of $tries failed or timed out after ${limit}s" >&2
  [ "$try" -lt "$tries" ] && sleep $((backoff * try))
done
echo "apt-install: giving up on '$*' after $tries tries (apt-get update/install failed or hung)" >&2
exit 1
