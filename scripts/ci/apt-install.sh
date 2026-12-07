#!/usr/bin/env bash
# Installs Debian packages on a CI runner without hanging a job (B38): one place for every workflow's
# apt-get. Each try runs `apt-get update` and `apt-get install -y --no-install-recommends <pkgs>` with
# apt's own retries and HTTP timeouts (a stalled download fails in 30 s), each command capped by
# `timeout`: update short (the hangs seen sat in update), install long (a slow mirror still moving must
# finish). Up to APT_TRIES tries with a growing pause, then a clear failure. apt keeps its partial and
# archive cache between tries (no `apt-get clean`), so a slow download carries over. The worst case,
# 3 x (120 + 420) s + 30 s = 27.5 min, stays under the steps' timeout-minutes of 30, so the log ends in
# the give-up message. Two apt-get hangs of 30 and 49 minutes on 2026-12-04 led here.
# Usage: bash scripts/ci/apt-install.sh <package>...
# Env:   APT_TRIES (3), APT_UPDATE_TIMEOUT (120) and APT_INSTALL_TIMEOUT (420) seconds per command,
#        APT_BACKOFF seconds (10, times the try), SUDO (sudo; empty as root). APT_DEB_CACHE (B39): a dir
#        of .deb files (CI keeps it with actions/cache) put into APT_ARCHIVES (/var/cache/apt/archives)
#        before the first try, and refilled from it after an install, so a cache hit downloads nothing.
# Exit:  0 installed, 1 every try failed, 2 no package named.
set -euo pipefail

[ $# -gt 0 ] || { echo "apt-install: name at least one package" >&2; exit 2; }
tries="${APT_TRIES:-3}"
update_cap="${APT_UPDATE_TIMEOUT:-120}"
install_cap="${APT_INSTALL_TIMEOUT:-420}"
backoff="${APT_BACKOFF:-10}"
if [ "$(id -u)" = 0 ]; then sudo_cmd="${SUDO-}"; else sudo_cmd="${SUDO-sudo}"; fi
deb_cache="${APT_DEB_CACHE:-}"
archives="${APT_ARCHIVES:-/var/cache/apt/archives}"
if [ -n "$deb_cache" ] && compgen -G "$deb_cache/*.deb" >/dev/null; then
  $sudo_cmd cp "$deb_cache"/*.deb "$archives"/
  echo "apt-install: $(find "$deb_cache" -name '*.deb' | wc -l) cached .deb files in $archives"
fi
opts=(-o Acquire::Retries=3 -o Acquire::http::Timeout=30 -o Acquire::https::Timeout=30)

for try in $(seq 1 "$tries"); do
  if timeout "$update_cap" $sudo_cmd apt-get "${opts[@]}" update &&
    timeout "$install_cap" $sudo_cmd apt-get "${opts[@]}" install -y --no-install-recommends "$@"; then
    echo "apt-install: installed $* (try $try of $tries)"
    if [ -n "$deb_cache" ]; then mkdir -p "$deb_cache" && cp "$archives"/*.deb "$deb_cache"/ 2>/dev/null || true; fi
    exit 0
  fi
  echo "apt-install: try $try of $tries failed or timed out (update ${update_cap}s, install ${install_cap}s)" >&2
  [ "$try" -lt "$tries" ] && sleep $((backoff * try))
done
echo "apt-install: giving up on '$*' after $tries tries (apt-get update/install failed or hung)" >&2
exit 1
