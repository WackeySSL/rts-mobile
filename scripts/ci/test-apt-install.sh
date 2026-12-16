#!/usr/bin/env bash
# Offline test of scripts/ci/apt-install.sh (B38) against a stub apt-get: the options and package list
# passed through, a failed or hanging update that falls through to the install, a retry after a failed
# install, the timeout of a hanging call, the give-up exit and a missing package list. ci.yml runs it in the checks job. No network, no root.
# Usage: bash scripts/ci/test-apt-install.sh      Exit: 0 all cases pass, 1 a case failed.
set -euo pipefail
repo="$(cd "$(dirname "$0")/../.." && pwd -P)"
script="$repo/scripts/ci/apt-install.sh"
root="$(mktemp -d)"
trap 'rm -rf "$root"' EXIT
mkdir -p "$root/bin"
# The stub logs each call and takes one line of $root/fail per call while it has any: "ok" passes,
# "slow" passes after 2 s, "hang" sleeps past every cap, "unsigned" prints apt's error for a source that
# is no longer signed and fails, anything else fails.
cat >"$root/bin/apt-get" <<'STUB'
#!/usr/bin/env bash
echo "apt-get $*" >>"$STUB_ROOT/log"
if [ -s "$STUB_ROOT/fail" ]; then
  what="$(head -n 1 "$STUB_ROOT/fail")"; sed -i 1d "$STUB_ROOT/fail"
  [ "$what" = ok ] && exit 0
  [ "$what" = slow ] && { sleep 2; exit 0; }
  [ "$what" = hang ] && sleep 30
  [ "$what" = unsigned ] && {
    echo "Err:7 https://packages.microsoft.com/ubuntu/24.04/prod noble InRelease"
    echo "E: The repository 'https://packages.microsoft.com/ubuntu/24.04/prod noble InRelease' is no longer signed."
    exit 100
  }
  exit 1
fi
STUB
chmod +x "$root/bin/apt-get"
mkdir -p "$root/sources"
export PATH="$root/bin:$PATH" STUB_ROOT="$root" SUDO="" APT_BACKOFF=0 APT_UPDATE_TIMEOUT=1 APT_INSTALL_TIMEOUT=4
export APT_SOURCES_DIR="$root/sources"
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

run 0 "a failed update falls through to the install, which passes on try 1" fail -- binutils
what_check="... two calls, a warning and no retry"
check test "$(calls)" = 2
check grep -q "warning: apt-get update failed (exit 1) on try 1 of 3" "$root/out"
check grep -q "installed binutils (try 1 of 3)" "$root/out"

run 0 "an unsigned source fails the update; the install still passes" unsigned -- binutils
what_check="... the warning names the failing source"
check test "$(calls)" = 2
check grep -q "warning: apt-get update failed (exit 100) on try 1 of 3.*first error: Err:7 https://packages.microsoft.com/" "$root/out"
check grep -q "installed binutils (try 1 of 3)" "$root/out"

run 1 "an update and an install that fail on every try retry, then give up" unsigned fail unsigned fail unsigned fail -- binutils
what_check="... six calls, a warning a try and the give-up message"
check test "$(calls)" = 6
check test "$(grep -c "warning: apt-get update failed" "$root/out")" = 3
check grep -q "giving up on 'binutils' after 3 tries" "$root/out"

run 0 "a failed update and a failed install, then a clean try" fail fail -- binutils
what_check="... four calls, installed on try 2"
check test "$(calls)" = 4
check grep -q "installed binutils (try 2 of 3)" "$root/out"

run 0 "a hanging install is cut by the timeout and retried" ok hang -- binutils
what_check="... the hang cost at most the timeout and the next try installed"
check test "$(calls)" = 4
check grep -q "installed binutils (try 2 of 3)" "$root/out"

run 0 "an install slower than the update cap but within its own cap passes on try 1" ok slow -- binutils
what_check="... no retry: two calls"
check test "$(calls)" = 2
check grep -q "installed binutils (try 1 of 3)" "$root/out"

run 0 "a hanging update is cut by the short update cap and falls through to the install" hang -- binutils
what_check="... two calls, a timed-out warning, installed on try 1"
check test "$(calls)" = 2
check grep -q "warning: apt-get update timed out after 1s on try 1 of 3" "$root/out"
check grep -q "installed binutils (try 1 of 3)" "$root/out"

run 1 "three failed tries give up" ok fail ok fail ok fail -- binutils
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

echo "deb https://packages.microsoft.com/ubuntu/24.04/prod noble main" >"$root/sources/microsoft-prod.list"
run 0 "the Microsoft source is moved aside before the update" -- binutils
what_check="... apt-drop-unsigned ran first"
check test -e "$root/sources/microsoft-prod.list.disabled"
check grep -q "apt-drop-unsigned: moved" "$root/out"

run 2 "no package named" --

[ "$fails" -eq 0 ] && echo "test-apt-install: all cases pass" || exit 1
