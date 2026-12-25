#!/usr/bin/env bash
# Tests of the two scripts that turn an export into a bundle for Google Play (row 288, ADR 0040), with a key made here
# and invented IDs.
#   Without arguments, offline: scripts/release/write-play-config.sh on a small tree and scripts/release/sign-bundle.sh
#     on a zip file with the real jarsigner: the good way, every refusal, and no ID or password in any output or in the
#     arguments of a program.
#   --export internal|release: the real thing in this checkout (the android-aab job and the Mac job): writes the
#     invented IDs, exports the bundle unsigned with export-android.sh, signs it and checks it once more. That run
#     proves that Godot leaves the bundle unsigned and that ad_ids.cfg reaches the player's phone. project.godot,
#     export_presets.cfg and ad_ids.cfg are put back on every exit.
# Usage: bash scripts/ci/test-play-bundle.sh [--export internal|release]
# Needs: bash, git, zip, unzip, openssl, a JDK (JAVA_HOME or PATH); --export: what export-android.sh --aab needs.
# Exit:  0 all passed, 1 a case failed, 2 usage error or a tree that is not clean, 3 tool missing.
set -euo pipefail
cd "$(dirname "$0")/../.."
repo="$(pwd -P)"
bin_dir="${JAVA_HOME:+$JAVA_HOME/bin/}"
for tool in git zip unzip openssl "${bin_dir}jarsigner" "${bin_dir}keytool"; do
  command -v "$tool" >/dev/null 2>&1 || {
    echo "test-play-bundle: $(basename "$tool") is missing (JAVA_HOME='${JAVA_HOME:-}')" >&2
    exit 3
  }
done
channel=""
case "$#:${1:-}:${2:-}" in
  0::) ;;
  2:--export:internal | 2:--export:release) channel="$2" ;;
  *)
    echo "usage: bash scripts/ci/test-play-bundle.sh [--export internal|release]" >&2
    exit 2
    ;;
esac

umask 077
root="$(mktemp -d)"
exported=0
cleanup() {
  local rc=$?
  if [ "$exported" = 1 ]; then
    rm -f ad_ids.cfg
    git checkout -q -- project.godot export_presets.cfg || rc=1
  fi
  rm -rf "${root:?}"
  exit "$rc"
}
trap cleanup EXIT

# Invented IDs, put together at run time so that no tracked text holds one (tests/project/test_ad_id_guard.gd).
pub="$(printf '%s%s' 1234567890 123456)"
printf 'ca-app-pub-%s~5555555555\n' "$pub" >"$root/app_id"
printf '[units]\n\nbanner="ca-app-pub-%s/1111111111"\ninterstitial="ca-app-pub-%s/2222222222"\nrewarded="ca-app-pub-%s/3333333333"\n' \
  "$pub" "$pub" "$pub" >"$root/ad_ids.cfg"
openssl rand -hex 16 >"$root/password"
password="$(cat "$root/password")"
[ -z "${GITHUB_ACTIONS:-}" ] || echo "::add-mask::$password"
"${bin_dir}keytool" -genkeypair -keystore "$root/key.p12" -storetype PKCS12 -alias upload -keyalg RSA -keysize 2048 -validity 2 \
  -storepass:file "$root/password" -dname "CN=rts-mobile test" >/dev/null 2>&1
fingerprint="$("${bin_dir}keytool" -J-Duser.language=en -list -v -keystore "$root/key.p12" -storepass:file "$root/password" 2>/dev/null |
  sed -n 's/^[[:space:]]*SHA256: *//p')"
sign() { bash scripts/release/sign-bundle.sh "$1" "$root/key.p12" "${2:-upload}" "${3:-$fingerprint}"; } # password on fd 3

if [ -n "$channel" ]; then
  [ -z "$(git status --porcelain -- project.godot export_presets.cfg)" ] && [ ! -e ad_ids.cfg ] || {
    echo "test-play-bundle: project.godot, export_presets.cfg or ad_ids.cfg is not as committed" >&2
    exit 2
  }
  units=()
  [ "$channel" != release ] || units=(--ad-ids "$root/ad_ids.cfg")
  exported=1
  version=(--version-code 4321 --version-name 0.6.432)
  bash scripts/release/write-play-config.sh --tree . --app-id-file "$root/app_id" ${units[@]+"${units[@]}"} "${version[@]}"
  rc=0
  bash scripts/export-android.sh --aab --unsigned --channel "$channel" --app-id-file "$root/app_id" ${units[@]+"${units[@]}"} "${version[@]}" \
    >"$root/export.log" 2>&1 || rc=$?
  # Judged before it is shown: a value in the log is the failure, so the log then stays unprinted.
  ! grep -Fq "$pub" "$root/export.log" || { echo "test-play-bundle: FAIL the export log holds an ID (log not shown)" >&2; exit 1; }
  cat "$root/export.log"
  [ "$rc" = 0 ] || exit 1
  bundle="$repo/build/android/rts-mobile-internal.aab"
  sign "$bundle" 3< <(printf '%s\n' "$password")
  native="$(sed -n 's|^android\.release\.arm64 = "res://\(.*\)"$|\1|p' native/sim_kernels.gdextension)"
  bash scripts/ci/check-aab.sh --channel "$channel" --app-id-file "$root/app_id" ${units[@]+"${units[@]}"} "${version[@]}" "$bundle" "$native"
  rm -f "$bundle"
  echo "test-play-bundle: OK, the $channel bundle was exported unsigned, then signed and checked"
  exit 0
fi

failures=0
rc=0
out=""
check() { # name, wanted exit code, wanted text in the output; the output may hold no ID and no password
  if [ "$rc" = "$2" ] && grep -Fq -- "$3" <<<"$out" && ! grep -Fq -e "$pub" -e "$password" <<<"$out"; then
    echo "ok: $1"
  else
    echo "FAIL: $1 (wanted exit $2 and '$3', got exit $rc, $(wc -l <<<"$out") lines)" >&2
    failures=$((failures + 1))
  fi
}
assert() { if "${@:2}"; then echo "ok: $1"; else echo "FAIL: $1" >&2; failures=$((failures + 1)); fi; }
run() { rc=0; out="$("$@" 2>&1)" || rc=$?; }

# ---------------------------------------------------------------- write-play-config.sh, on the committed files
tree() { rm -rf "$root/t" && mkdir "$root/t" && cp project.godot export_presets.cfg "$root/t/"; }
config() { bash scripts/release/write-play-config.sh --tree "$root/t" "$@"; }
version=(--version-code 4321 --version-name 0.6.432)
tree
run config --app-id-file "$root/app_id" --ad-ids "$root/ad_ids.cfg" "${version[@]}"
check "the App ID, the units and the version are written" 0 "version 0.6.432 (4321), the App ID and the ad units written"
printf '\n[admob]\n\ngeneral/android/app_id="%s"\n' "$(cat "$root/app_id")" >"$root/want"
assert "project.godot gained the [admob] section and nothing else" \
  bash -c 'cat project.godot "$1" | cmp -s - "$2"' _ "$root/want" "$root/t/project.godot"
assert "ad_ids.cfg is the file, readable by its owner only" \
  bash -c 'cmp -s "$1/ad_ids.cfg" "$1/t/ad_ids.cfg" && [ "$(ls -l "$1/t/ad_ids.cfg" | cut -c1-10)" = "-rw-------" ]' _ "$root"
changed="$(diff export_presets.cfg "$root/t/export_presets.cfg" | grep '^[<>]' | tr '\n' ' ' || true)"
assert "one version line of the presets became two" test "$changed" = '< version/code=1 > version/code=4321 > version/name="0.6.432" '
assert "they stand in the preset Android internal" bash -c \
  'sed -n "/^name=\"Android internal\"/,\$p" "$1" | grep -q -x -F "version/code=4321"' _ "$root/t/export_presets.cfg"
run config --app-id-file "$root/app_id" "${version[@]}"
check "a tree that was written before is refused" 1 "already has an [admob] section"
tree
run config --app-id-file "$root/app_id" "${version[@]}"
check "without --ad-ids only the App ID is written" 0 "the App ID written"
assert "and there is no ad_ids.cfg" test ! -e "$root/t/ad_ids.cfg"
tree
: >"$root/t/ad_ids.cfg"
run config --app-id-file "$root/app_id" "${version[@]}"
check "a leftover ad_ids.cfg is refused" 1 "already has an ad_ids.cfg"
tree
sed '/^version\/code=/d' export_presets.cfg >"$root/t/export_presets.cfg"
run config --app-id-file "$root/app_id" "${version[@]}"
check "a preset without version/code is refused" 1 "no single version/code line"
tree
run config --app-id-file "$root/ad_ids.cfg" "${version[@]}"
check "a file that is not one App ID is refused" 1 "does not hold exactly one AdMob App ID"
run config --app-id-file "$root/none" "${version[@]}"
check "a missing App ID file is refused" 1 "cannot be read"
run config --app-id-file "$root/app_id" --ad-ids "$root/none" "${version[@]}"
check "a missing units file is refused" 1 "the --ad-ids file is missing or empty"
assert "a refusal writes nothing" bash -c 'cmp -s project.godot "$1/project.godot" && cmp -s export_presets.cfg "$1/export_presets.cfg"' _ "$root/t"
sed 's/1234567890/1234567891/' "$root/ad_ids.cfg" >"$root/other_units"
run config --app-id-file "$root/app_id" --ad-ids "$root/other_units" "${version[@]}"
check "units of another account are refused" 1 "belongs to another AdMob account"
run bash -x scripts/release/write-play-config.sh --tree "$root/t" --app-id-file "$root/app_id" --ad-ids "$root/ad_ids.cfg" "${version[@]}"
check "bash -x shows no ID" 0 "the ad units written"
tree
for bad in "0 0.6.1" "01 0.6.1" "1234567890 0.6.1" "x 0.6.1" "5 0.6" "5 0.6.1-rc"; do
  run config --app-id-file "$root/app_id" --version-code "${bad% *}" --version-name "${bad#* }"
  check "version '$bad' is a usage error" 2 "write-play-config: --version-"
done
run config "${version[@]}"
check "no App ID file is a usage error" 2 "--app-id-file"

# ---------------------------------------------------------------- sign-bundle.sh, with the real jarsigner
echo content >"$root/content"
(cd "$root" && zip -q bundle.zip content)
fresh() { cp "$root/bundle.zip" "$root/b.aab"; }
unsigned() { cmp -s "$root/bundle.zip" "$root/b.aab" && [ ! -e "$root/b.aab.signing" ]; }
good() { sign "$root/b.aab" 3< <(printf '%s\n' "$password"); }
fresh
run good
check "a bundle is signed with the password from a pipe" 0 "sign-bundle: OK $root/b.aab, signed by the certificate with SHA-256 $fingerprint"
assert "jarsigner verifies it" bash -c '"$1" -verify "$2" | grep -q "jar verified"' _ "${bin_dir}jarsigner" "$root/b.aab"
run good
check "a second signature is refused" 1 "already signed"
fresh
wrong_password() { sign "$root/b.aab" 3< <(echo not-the-password); }
run wrong_password
check "a wrong password fails" 1 "jarsigner failed"
assert "and leaves the bundle unsigned" unsigned
wrong_alias() { sign "$root/b.aab" other 3< <(printf '%s\n' "$password"); }
run wrong_alias
check "a missing alias fails" 1 "jarsigner failed"
other_cert() { sign "$root/b.aab" upload "$(printf '%064d' 7)" 3< <(printf '%s\n' "$password"); }
run other_cert
check "another certificate than the expected one fails" 1 "is not signed by the upload certificate alone"
assert "and leaves the bundle unsigned too" unsigned
no_password() { sign "$root/b.aab" 3<&-; }
run no_password
check "no password pipe is a usage error" 2 "file descriptor 3"
short_cert() { sign "$root/b.aab" upload AB:CD 3< <(printf '%s\n' "$password"); }
run short_cert
check "a bad fingerprint is a usage error" 2 "is not a SHA-256 fingerprint"
rm "$root/b.aab"
run good
check "a missing bundle fails" 1 "the bundle is missing"
fresh
traced() { bash -x scripts/release/sign-bundle.sh "$root/b.aab" "$root/key.p12" upload "$fingerprint" 3< <(printf '%s\n' "$password"); }
run traced
check "bash -x shows no password" 0 "sign-bundle: OK"
# A stand-in in front of the real tools writes down what every program is told: arguments and environment.
mkdir "$root/spy"
for tool in jarsigner keytool; do
  real="$(command -v "${bin_dir}$tool")"
  printf '#!/usr/bin/env bash\n{ printf "%%s\\n" "$@"; env; } >>"%s"\nexec "%s" "$@"\n' "$root/seen" "$real" >"$root/spy/$tool"
  chmod +x "$root/spy/$tool"
done
fresh
spied() { env -u JAVA_HOME PATH="$root/spy:$PATH" bash scripts/release/sign-bundle.sh "$root/b.aab" "$root/key.p12" upload "$fingerprint" 3< <(printf '%s\n' "$password"); }
run spied
check "the run with the stand-ins signs too" 0 "sign-bundle: OK"
assert "the stand-ins saw jarsigner's arguments" grep -Fxq -- "-storepass:file" "$root/seen"
assert "no program was told the password" bash -c '! grep -Fq "$(cat "$1/password")" "$1/seen"' _ "$root"

if [ "$failures" -ne 0 ]; then
  echo "test-play-bundle: $failures case(s) failed" >&2
  exit 1
fi
echo "test-play-bundle: all cases passed"
