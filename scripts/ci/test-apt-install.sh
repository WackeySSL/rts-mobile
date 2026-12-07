#!/usr/bin/env bash
# Offline test of scripts/ci/apt-install.sh (B38) against a stub apt-get: the options and package list
# passed through, a retry after a failure, the timeout of a hanging call, the give-up exit and a missing
# package list. ci.yml runs it in the checks job. No network, no root.
# Usage: bash scripts/ci/test-apt-install.sh      Exit: 0 all cases pass, 1 a case failed.
set -euo pipefail
repo="$(cd "$(dirname "$0")/../.." && pwd -P)"
script="$repo/scripts/ci/apt-install.sh"
root="$(mktemp -d)"
trap 'rm -rf "$root"' EXIT
mkdir -p "$root/bin"
# The stub logs each call and takes one line of $root/fail per call while it has any: "ok" passes,
# "slow" passes after 2 s, "hang" sleeps past every cap, anything else fails.
cat >"$root/bin/apt-get" <<'STUB'
#!/usr/bin/env bash
echo "apt-get $*" >>"$STUB_ROOT/log"
if [ -s "$STUB_ROOT/fail" ]; then
  what="$(head -n 1 "$STUB_ROOT/fail")"; sed -i 1d "$STUB_ROOT/fail"
  [ "$what" = ok ] && exit 0
  [ "$what" = slow ] && { sleep 2; exit 0; }
  [ "$what" = hang ] && sleep 30
  exit 1
fi
STUB
chmod +x "$root/bin/apt-get"
export PATH="$root/bin:$PATH" STUB_ROOT="$root" SUDO="" APT_BACKOFF=0 APT_UPDATE_TIMEOUT=1 APT_INSTALL_TIMEOUT=4
fails=0

# run <want exit> <what> [fail lines...] -- <args...>
run() {
  local want="$1" what="$2" got=0
  shift 2
  : >"$root/log"; : >"$root/fail"
  while [ "$1" != -- ]; do echo "$1" >>"$root/fail"; shift; done
  shift
  bash "$script" "$@" >"$root/out" 2>&1 || got=$?
  [ "$got" -eq "$want" ] || { echo "FAIL: $what (exit $got, wanted $want)"; cat "$root/out"; fails=$((fails + 1)); }
}
calls() { grep -c "apt-get" "$root/log" || true; }
check() { "$@" || { echo "FAIL: $what_check"; fails=$((fails + 1)); }; }

run 0 "one clean try" -- binutils ffmpeg
what_check="update then install, options and the packages kept"
check test "$(calls)" = 2
check grep -Fxq "apt-get -o Acquire::Retries=3 -o Acquire::http::Timeout=30 -o Acquire::https::Timeout=30 update" "$root/log"
check grep -Fxq "apt-get -o Acquire::Retries=3 -o Acquire::http::Timeout=30 -o Acquire::https::Timeout=30 install -y --no-install-recommends binutils ffmpeg" "$root/log"

run 0 "a failed update is retried" fail -- binutils
what_check="... three calls: update (fails), update, install"
check test "$(calls)" = 3

run 0 "a hanging install is cut by the timeout and retried" ok hang -- binutils
what_check="... the hang cost at most the timeout and the next try installed"
check test "$(calls)" = 4
check grep -q "installed binutils (try 2 of 3)" "$root/out"

run 0 "an install slower than the update cap but within its own cap passes on try 1" ok slow -- binutils
what_check="... no retry: two calls"
check test "$(calls)" = 2
check grep -q "installed binutils (try 1 of 3)" "$root/out"

run 0 "a hanging update is cut by the short update cap and retried" hang -- binutils
what_check="... the next try updated and installed"
check test "$(calls)" = 3

run 1 "three failed tries give up" fail fail fail -- binutils
what_check="... with a clear message"
check grep -q "giving up on 'binutils' after 3 tries" "$root/out"

mkdir -p "$root/debs" "$root/archives"
touch "$root/debs/ffmpeg_1.deb" "$root/archives/binutils_1.deb"
APT_DEB_CACHE="$root/debs" APT_ARCHIVES="$root/archives" run 0 "cached debs go in first and the archive back after" -- binutils ffmpeg
what_check="... the same install call, the cached deb in the archive, the archive's debs in the cache"
check grep -Fxq "apt-get -o Acquire::Retries=3 -o Acquire::http::Timeout=30 -o Acquire::https::Timeout=30 install -y --no-install-recommends binutils ffmpeg" "$root/log"
check test "$(calls)" = 2
check test -e "$root/archives/ffmpeg_1.deb"
check test -e "$root/debs/binutils_1.deb"

run 2 "no package named" --

[ "$fails" -eq 0 ] && echo "test-apt-install: all cases pass" || exit 1
