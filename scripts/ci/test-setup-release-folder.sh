#!/usr/bin/env bash
# Tests of scripts/release/setup-release-folder.sh (row 288, ADR 0040), with a password and IDs invented here.
#   Without arguments, offline: the Keychain (security) and, on Linux, the Mac's uname and ls -e are stand-ins; keytool
#     is real. The good way, a second run that changes nothing, every refusal, what is left after one, and that no ID and
#     no password is in any output or any program's arguments or environment.
#   --mac: on a Mac (the Mac job), in a keychain made for the run: security takes the password from its own prompt, and
#     an item that trusts no program is not given out without a person's yes.
# Usage: bash scripts/ci/test-setup-release-folder.sh [--mac]
# Needs: bash, openssl, a JDK (JAVA_HOME or PATH); --mac: expect, which every Mac has.
# Exit:  0 all passed, 1 a case failed, 2 usage error, 3 tool missing.
set -euo pipefail
cd "$(dirname "$0")/../.."
repo="$(pwd -P)"
bin_dir="${JAVA_HOME:+$JAVA_HOME/bin/}"
for tool in openssl "${bin_dir}keytool"; do
  command -v "$tool" >/dev/null 2>&1 || {
    echo "test-setup-release-folder: $(basename "$tool") is missing (JAVA_HOME='${JAVA_HOME:-}')" >&2
    exit 3
  }
done
umask 077
root="$(cd "$(mktemp -d)" && pwd -P)"
keychain=""
old_default=""
cleanup() {
  local rc=$?
  if [ -n "$keychain" ]; then
    [ -z "$old_default" ] || security default-keychain -d user -s "$old_default" || true
    security delete-keychain "$keychain" || true
  fi
  rm -rf "${root:?}"
  exit "$rc"
}
trap cleanup EXIT
failures=0
assert() { if "${@:2}"; then echo "ok: $1"; else echo "FAIL: $1" >&2; failures=$((failures + 1)); fi; }
finish() {
  if [ "$failures" -ne 0 ]; then
    echo "test-setup-release-folder: $failures case(s) failed" >&2
    exit 1
  fi
  echo "test-setup-release-folder: all cases passed"
  exit 0
}
password="$(openssl rand -hex 16)"
[ -z "${GITHUB_ACTIONS:-}" ] || echo "::add-mask::$password"

case "$#:${1:-}" in
  0:) ;;
  1:--mac)
    old_default="$(security default-keychain -d user | sed 's/^ *"//; s/"$//')"
    keychain="$root/test.keychain-db"
    security create-keychain -p test "$keychain"
    security unlock-keychain -p test "$keychain"
    security default-keychain -d user -s "$keychain"
    # The very arguments of the script. expect answers both prompts; it reads the password from the environment.
    rc=0
    TEST_PASSWORD="$password" expect -c '
      set timeout 20
      log_user 0
      spawn security add-generic-password -s "Treadline upload key" -a upload -T "" -w
      expect -re "(?i)password.*:" { send -- "$env(TEST_PASSWORD)\r" } timeout { exit 9 }
      expect -re "(?i)retype.*:" { send -- "$env(TEST_PASSWORD)\r" } timeout { exit 9 }
      expect eof
      exit [lindex [wait] 3]' || rc=$?
    assert "security takes the password from its own prompt" test "$rc" = 0
    assert "the item is there, and finding it needs no yes" security find-generic-password -s "Treadline upload key" -a upload "$keychain"
    security find-generic-password -s "Treadline upload key" -a upload -w "$keychain" >"$root/given" 2>/dev/null &
    reader=$!
    sleep 10
    kill "$reader" 2>/dev/null || true
    wait "$reader" 2>/dev/null || true
    assert "its password is not given out without a yes" test ! -s "$root/given"
    finish
    ;;
  *) echo "usage: bash scripts/ci/test-setup-release-folder.sh [--mac]" >&2; exit 2 ;;
esac

# ---------------------------------------------------------------- offline
pub="$(printf '%s%s' 1234567890 123456)"
other_pub="$(printf '%s%s' 6543210987 654321)"
app="ca-app-pub-$pub~5555555555"
banner="ca-app-pub-$pub/1111111111"
interstitial="ca-app-pub-$pub/2222222222"
rewarded="ca-app-pub-$pub/3333333333"
real_keytool="$(command -v "${bin_dir}keytool")"
mkdir -p "$root/bin" "$root/jdk/bin" "$root/home" "$root/tree/scripts/ci" "$root/tree/scripts/mac"
# The Keychain: one item in the file "item". What a person would type at its prompt is in the file "typed".
cat >"$root/bin/security" <<'STUB'
#!/usr/bin/env bash
{ printf '%s\n' "security $*"; env; } >>"$STUB_DIR/seen"
last="${!#}"
case "$1 $last" in
  "add-generic-password -w") [[ "$*" == *" -T  -w" ]] && cp "$STUB_DIR/typed" "$STUB_DIR/item" ;;
  "find-generic-password -w") [ -z "${STUB_DENY:-}" ] && cat "$STUB_DIR/item" ;;
  find-generic-password*) [ -e "$STUB_DIR/item" ] ;;
  delete-generic-password*) unlink "$STUB_DIR/item" ;;
  *) exit 2 ;;
esac
STUB
printf '#!/usr/bin/env bash\n{ printf "%%s\\n" "$@"; env; } >>"$STUB_DIR/seen"\nexec "%s" "$@"\n' "$real_keytool" >"$root/jdk/bin/keytool"
if [ "$(uname -s)" != Darwin ]; then
  printf '#!/bin/sh\necho Darwin\n' >"$root/bin/uname"
  printf '#!/bin/sh\n[ "$1" = -lde ] || exec /bin/ls "$@"\nexec /bin/ls -ld "$2"\n' >"$root/bin/ls"
fi
chmod +x "$root/bin/"* "$root/jdk/bin/keytool"
cp "$repo/scripts/ci/host-tools.sh" "$root/tree/scripts/ci/"
cp -R "$repo/scripts/release" "$root/tree/scripts/release"
printf '#!/usr/bin/env bash\necho "export JAVA_HOME=%s"\n' "$root/jdk" >"$root/tree/scripts/mac/setup.sh"
script="$root/tree/scripts/release/setup-release-folder.sh"
folder=""
number=0
fresh() { # every case has a folder of its own, not made yet, and an empty Keychain
  number=$((number + 1))
  folder="$root/home/Release$number"
  [ ! -e "$root/item" ] || unlink "$root/item"
  echo "$password" >"$root/typed"
}
rc=0
out=""
setup() { # [VAR=value...] -- LINE...: the lines are what a person types
  local vars=()
  while [ "$1" != -- ]; do vars+=("$1"); shift; done
  shift
  rc=0
  out="$(printf '%s\n' "$@" | env -i PATH="$root/bin:$PATH" HOME="$root/home" STUB_DIR="$root" TREADLINE_RELEASE_DIR="$folder" \
    ${vars[@]+"${vars[@]}"} bash "$script" 2>&1)" || rc=$?
}
check() { # name, wanted exit code, wanted text; the output may hold no ID and no password
  if grep -Fq -e "$pub" -e "$other_pub" -e "$password" <<<"$out"; then
    echo "FAIL: $1 (the output holds an ID or the password; not shown)" >&2
    failures=$((failures + 1))
  elif [ "$rc" = "$2" ] && grep -Fq -- "$3" <<<"$out"; then
    echo "ok: $1"
  else
    echo "FAIL: $1 (wanted exit $2 and '$3', got exit $rc: $(tail -n 4 <<<"$out" | tr '\n' ' '))" >&2
    failures=$((failures + 1))
  fi
}
nothing_kept() { [ ! -e "$root/item" ] && [ "$(find "$folder" | wc -l | tr -d ' ')" = 2 ]; } # the folder and builds/

fresh
setup -- "$password" "$app" "$banner" "$interstitial" "$rewarded"
check "the whole setup" 0 "The folder $folder is ready."
check "it asks for a backup before the first upload" 0 "BEFORE THE FIRST UPLOAD: copy $folder/upload-key.p12"
assert "the App ID is stored" test "$(cat "$folder/app_id")" = "$app"
printf '[units]\n\nbanner="%s"\ninterstitial="%s"\nrewarded="%s"\n' "$banner" "$interstitial" "$rewarded" >"$root/want"
assert "the units are stored as the game reads them" cmp -s "$root/want" "$folder/ad_ids.cfg"
assert "everything in the folder is closed to others" test -z "$(find "$folder" -perm -040 -o -perm -004)"
assert "the folder holds the five entries and no scratch" test "$(cd "$folder" && echo *)" = "ad_ids.cfg app_id builds upload-cert.sha256 upload-key.p12"
found="$("$real_keytool" -J-Duser.language=en -list -v -keystore "$folder/upload-key.p12" -alias upload -storepass:file "$root/typed" 2>/dev/null | sed -n 's/^[[:space:]]*SHA256: *//p')"
assert "the password opens the key, and its fingerprint is stored" test "$(cat "$folder/upload-cert.sha256")" = "$found"
check "the fingerprint is printed" 0 "$found"

cp -R "$folder" "$root/before"
setup --
check "a second run keeps everything" 0 "The upload key is there already and is kept."
assert "not a byte changed" diff -r "$root/before" "$folder"
unlink "$folder/ad_ids.cfg"
setup -- ""
check "the units may wait" 0 "a release build waits for them"
assert "and no half file is written" test ! -e "$folder/ad_ids.cfg"
setup -- "$banner" "$banner"
check "the same unit twice is refused" 1 "the interstitial unit is the same as an earlier one"
setup -- "ca-app-pub-$other_pub/1111111111" "$app" "ca-app-pub-3940256099942544/9214589741"
check "three wrong units end the run" 1 "no valid answer"
check "a unit of another account is named" 1 "that belongs to another AdMob account than the App ID"
check "an App ID for a unit is named" 1 "that is not of the form"
check "Google's test unit is named" 1 "that is one of Google's test IDs"
setup -- "$banner" "$interstitial" "$rewarded"
check "the units come later" 0 "is ready"
assert "and are stored then" cmp -s "$root/want" "$folder/ad_ids.cfg"
mv "$folder/app_id" "$root/aside"
setup -- "ca-app-pub-$other_pub~5555555555"
check "a new App ID of another account than the kept units is refused" 1 "belong to another AdMob account"
cp "$root/aside" "$folder/app_id"
unlink "$root/item"
setup --
check "a key without its Keychain item is named" 1 "its password is not in the Keychain"

fresh
setup -- "$password." "$app"
check "another password than the Keychain's is refused" 1 "the passwords differ"
assert "after it nothing is kept" nothing_kept
fresh
echo short >"$root/typed"
setup -- short
check "a short password is refused" 1 "shorter than 12"
assert "after it nothing is kept" nothing_kept
fresh
setup STUB_DENY=1 -- "$password"
check "a No to the Mac's question ends the run" 1 "could not be read back"
assert "after it nothing is kept" nothing_kept
fresh
cp "$root/typed" "$root/item"
setup -- "$password"
check "an old Keychain item without a key is not overwritten" 1 "put the key's backup back"
assert "and stays" test -e "$root/item"
fresh
mkdir "$folder" && chmod 755 "$folder"
setup -- "$password"
check "an open folder is refused" 3 "has the rights drwxr-xr-x"
fresh
mkdir -p "$folder/work" && echo thesis >"$folder/work/thesis.txt"
setup -- "$password"
check "a folder with files of somebody's own is refused" 3 "holds other files already (work)"
fresh
folder="$root/tree/private"
setup -- "$password"
check "a folder in the repository is refused" 3 "lies in the repository"
fresh
setup CLAUDECODE=1 -- "$password"
check "a Claude session is refused" 2 "not a Claude session"
rc=0
out="$(env -i PATH="$root/bin:$PATH" HOME="$root/home" STUB_DIR="$root" bash -x "$script" 2>&1 </dev/null)" || rc=$?
check "bash -x is refused" 2 "not under bash -x"
assert "the stand-ins did write down arguments" grep -Fxq -- "-storepass:file" "$root/seen"
assert "no program was told an ID or the password" bash -c '! grep -Fq -e "$2" -e "$3" "$1/seen"' _ "$root" "$pub" "$password"
finish
