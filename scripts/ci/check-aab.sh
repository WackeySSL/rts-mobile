#!/usr/bin/env bash
# The checks of the Play bundle that export-android.sh --aab exports (P410c, ADR 0040 section 4), on file paths only:
# export-android.sh runs it after the export, test-aab.sh runs it on stubs. Every failing check is reported, then the
# exit is 1.
# Usage: bash scripts/ci/check-aab.sh [--unsigned] [--channel internal|release --app-id-file FILE [--ad-ids FILE]]
#                                     [--version-code N] [--version-name S] BUNDLE.aab NATIVE_LIBRARY
#   NATIVE_LIBRARY is the library CI built (the android.release.arm64 entry of native/sim_kernels.gdextension): the
#   bundle must pack exactly its bytes. The manifest is read with bundletool 1.18.3 (the bundle's is proto format),
#   fetched by version and checked against a SHA-256, also when it is already in place. The permissions the plugins
#   merge are printed, not judged (to confirm in the first CI run). No ID value is
#   ever printed, only what is wrong with it. consent_test_device.cfg (debug only) may be in no bundle.
#   Without --channel (CI): the App ID must be Google's test ID (ADR 0039 section 9), and no ca-app-pub ID of another
#   publisher may be in the manifest or the asset entries (P420's rule).
#   --channel internal (row 288): the App ID must be the one of FILE (one line), and every ad unit Google's.
#   --channel release: the same App ID rule, and the bundle must pack the --ad-ids file byte for byte as ad_ids.cfg.
#   Any other ID than Google's and the expected ones fails in both channels.
#   --version-code N, --version-name S: the manifest must carry exactly these.
#   --unsigned: the bundle must carry no signature yet (build-play.sh signs it afterwards); otherwise jarsigner must
#   verify it.
# Env:   BUNDLETOOL_DIR (default ~/.cache/rts-mobile), BUNDLETOOL_BASE_URL (default the GitHub release; a file:// URL
#        for the offline test), JAVA_HOME (else java and jarsigner on PATH), READELF and NM as for check-android-elf.sh.
# Exit:  0 ok, 1 a check failed or bundletool could not be fetched or verified, 2 usage error, 3 tool missing.
# Success prints "check-aab: OK <bundle>".
{ set +x; } 2>/dev/null # a trace would show the IDs of --app-id-file and --ad-ids
set -euo pipefail

die() {
  local code="$1"
  shift
  echo "check-aab: $*" >&2
  exit "$code"
}

usage() { die 2 "${1:+$1; }usage: bash scripts/ci/check-aab.sh [--unsigned] [--channel internal|release --app-id-file FILE [--ad-ids FILE]] [--version-code N] [--version-name S] BUNDLE.aab NATIVE_LIBRARY"; }
unsigned=0
channel="test"
app_id_file=""
ad_ids_file=""
version_code=""
version_name=""
while [ $# -gt 0 ]; do
  case "$1" in
    --unsigned)
      unsigned=1
      shift
      ;;
    --channel | --app-id-file | --ad-ids | --version-code | --version-name)
      [ $# -ge 2 ] && [ -n "$2" ] || usage "$1 needs a value"
      case "$1" in
        --channel) channel="$2" ;;
        --app-id-file) app_id_file="$2" ;;
        --ad-ids) ad_ids_file="$2" ;;
        --version-code) version_code="$2" ;;
        --version-name) version_name="$2" ;;
      esac
      shift 2
      ;;
    -*) usage "unknown argument '$1'" ;;
    *) break ;;
  esac
done
[ $# -eq 2 ] || usage
case "$channel" in
  test) [ -z "$app_id_file$ad_ids_file" ] || usage "--app-id-file and --ad-ids need --channel" ;;
  internal) [ -n "$app_id_file" ] && [ -z "$ad_ids_file" ] || usage "--channel internal takes --app-id-file and no --ad-ids" ;;
  release) [ -n "$app_id_file" ] && [ -n "$ad_ids_file" ] || usage "--channel release needs --app-id-file and --ad-ids" ;;
  *) usage "unknown channel '$channel'" ;;
esac
# Paths are resolved before the cd, so a relative path means what the caller meant.
aab="$(readlink -f -- "$1")"
native="$(readlink -f -- "$2")"
[ -z "$app_id_file" ] || app_id_file="$(readlink -f -- "$app_id_file")"
[ -z "$ad_ids_file" ] || ad_ids_file="$(readlink -f -- "$ad_ids_file")"
cd "$(dirname "${BASH_SOURCE[0]}")/../.."
# shellcheck source=scripts/ci/host-tools.sh
. scripts/ci/host-tools.sh
READELF="${READELF:-$(host_readelf)}"

BT_VERSION="1.18.3"
BT_SHA256="a099cfa1543f55593bc2ed16a70a7c67fe54b1747bb7301f37fdfd6d91028e29"
BT_URL="${BUNDLETOOL_BASE_URL:-https://github.com/google/bundletool/releases/download/${BT_VERSION}}/bundletool-all-${BT_VERSION}.jar"
BT_JAR="${BUNDLETOOL_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}/rts-mobile}/bundletool-all-${BT_VERSION}.jar"
PACKAGE="dk.appcode.rts"
TEST_APP_ID="ca-app-pub-3940256099942544~3347511713"
TEST_PUBLISHER="3940256099942544"
ABI_DIR="base/lib/arm64-v8a"

bin_dir="${JAVA_HOME:+$JAVA_HOME/bin/}"
for tool in unzip sha256sum "$READELF" "${bin_dir}java" "${bin_dir}jarsigner"; do
  command -v "$tool" >/dev/null 2>&1 || die 3 "$(basename "$tool") is missing (JAVA_HOME='${JAVA_HOME:-}')"
done
[ -s "$aab" ] || die 1 "$aab is missing or empty"
[ -s "$native" ] || die 1 "the library CI built ($native) is missing or empty"

# The IDs this bundle may hold, besides those of Google's test publisher. They are compared by the shell itself, so
# that none of them is ever an argument of another program.
expected_app_id="$TEST_APP_ID"
expected_units=""
if [ "$channel" != test ]; then
  expected_app_id="$(cat "$app_id_file" 2>/dev/null)" || die 1 "the App ID file cannot be read"
  [[ "$expected_app_id" =~ ^ca-app-pub-[0-9]{16}~[0-9]{10}$ ]] || die 1 "the App ID file does not hold exactly one AdMob App ID"
  [[ "$expected_app_id" != "ca-app-pub-$TEST_PUBLISHER~"* ]] || die 1 "the App ID file holds an App ID of Google's test publisher"
fi
if [ "$channel" = release ]; then
  [ -s "$ad_ids_file" ] || die 1 "the --ad-ids file is missing or empty"
  expected_units="$(grep -o 'ca-app-pub-[0-9]\{16\}/[0-9]\{10\}' "$ad_ids_file" || true)"
  [ -n "$expected_units" ] || die 1 "the --ad-ids file holds no ad unit"
fi

tmp=""
trap 'rm -rf "${tmp:-}"' EXIT
tmp="$(mktemp -d)"

jar_ok() { [ -s "$BT_JAR" ] && [ "$(sha256sum <"$BT_JAR" | cut -d' ' -f1)" = "$BT_SHA256" ]; }
if ! jar_ok; then
  command -v curl >/dev/null 2>&1 || die 3 "curl is missing (bundletool has to be downloaded)"
  mkdir -p "$(dirname "$BT_JAR")"
  curl -fsSL --retry 5 --retry-delay 5 --retry-all-errors -o "$tmp/bt.jar" "$BT_URL" || die 1 "download of $BT_URL failed"
  actual="$(sha256sum <"$tmp/bt.jar" | cut -d' ' -f1)"
  [ "$actual" = "$BT_SHA256" ] || die 1 "SHA-256 mismatch for bundletool $BT_VERSION (pinned $BT_SHA256, got $actual)"
  mv "$tmp/bt.jar" "$BT_JAR"
fi

problems=""
problem() { problems="${problems}check-aab: FAIL $1"$'\n'; }

listing="$(unzip -Z1 "$aab")" || die 1 "$aab is not a zip file"
if [ "$unsigned" = 1 ]; then
  signature="$(grep -i -E '^META-INF/[^/]+\.(SF|RSA|DSA|EC)$' <<<"$listing" || true)"
  [ -z "$signature" ] || problem "the bundle is already signed ($(head -n 2 <<<"$signature" | tr '\n' ' '))"
else
  # jarsigner exits 0 for an unverifiable bundle too, with a warning, so the verdict line is required as well.
  verify="$("${bin_dir}jarsigner" -verify "$aab" 2>&1)" || problem "jarsigner -verify failed: $(tail -n 1 <<<"$verify")"
  grep -q 'jar verified' <<<"$verify" || problem "jarsigner -verify does not say 'jar verified': $(tail -n 1 <<<"$verify")"
fi
# Godot 4.7.2's Gradle AAB puts the project files in the install-time asset pack, assetPackInstallTime/assets/
# (seen in PR #481's android-aab run); base/assets/ is accepted too. Any pack's assets/ folder counts for the
# "no tests" and "no ad ID" scans, and the run prints the first entries.
assets="$(grep -E '^[^/]+/assets/' <<<"$listing" || true)"
echo "check-aab: asset entries ($(grep -c . <<<"$assets" || true)), first ones:"
head -n 8 <<<"$assets"
[ -n "$assets" ] || problem "the bundle has no */assets/ entry (the checks of the project files would prove nothing)"
native_name="$(basename "$native")"
for name in "$ABI_DIR/libgodot_android.so" "$ABI_DIR/$native_name" "$ABI_DIR/libc++_shared.so"; do
  grep -Fxq -- "$name" <<<"$listing" || problem "the bundle lacks $name (its lib/ entries: $(grep '^base/lib/' <<<"$listing" | tr '\n' ' '))"
done
grep -Eq '^(base|assetPackInstallTime)/assets/scenes/main\.tscn\.remap$' <<<"$listing" || problem "the bundle lacks assets/scenes/main.tscn.remap in base/ or assetPackInstallTime/"
other_abis="$(grep '^base/lib/' <<<"$listing" | grep -v "^$ABI_DIR/" || true)"
[ -z "$other_abis" ] || problem "the bundle holds libraries for other ABIs (arm64-v8a only): $(head -n 3 <<<"$other_abis" | tr '\n' ' ')"
test_files="$(grep -E '^[^/]+/assets/(tests|addons/gdUnit4)/' <<<"$listing" || true)"
[ -z "$test_files" ] || problem "the bundle holds test files: $(head -n 3 <<<"$test_files" | tr '\n' ' ')"
# The Play build leaves the developer routes out (B31: preset "Android internal" excludes scenes/dev/*; the build is
# release, so no dev route can open).
dev_files="$(grep -E '^[^/]+/assets/scenes/dev/' <<<"$listing" || true)"
[ -z "$dev_files" ] || problem "the bundle holds developer scenes: $(head -n 3 <<<"$dev_files" | tr '\n' ' ')"
# B32: nor the developer data (the frozen arena defs) and the scenarios built on it.
dev_data="$(grep -E '^[^/]+/assets/data/(dev/|scenarios/(controls_test|dev_|perf_|walls_sandbox))' <<<"$listing" || true)"
[ -z "$dev_data" ] || problem "the bundle holds developer data: $(head -n 3 <<<"$dev_data" | tr '\n' ' ')"
# The consent debug geography's test device is a developer's own (AdIds.TEST_DEVICE_PATH).
! grep -Eq '^[^/]+/assets/consent_test_device\.cfg$' <<<"$listing" || problem "the bundle holds consent_test_device.cfg (debug only)"
# The OFL.txt of every font folder travels in the bundle (the preset's include_filter, P118b).
fonts_list="$(bash scripts/ci/font-notice.sh --list)" || die 1 "a font licence text is missing (scripts/ci/font-notice.sh says which)"
while IFS= read -r ofl; do
  grep -Fxq -e "base/assets/$ofl" -e "assetPackInstallTime/assets/$ofl" <<<"$listing" || problem "the bundle lacks the font licence assets/$ofl"
done <<<"$fonts_list"

mkdir -p "$tmp/lib"
unzip -q "$aab" "$ABI_DIR/*" -d "$tmp/lib" 2>/dev/null || true
if [ -s "$tmp/lib/$ABI_DIR/$native_name" ]; then
  # Gradle strips debug symbols from the packed copy (stripDebugSymbols), so the bytes differ from the build; the
  # code does not. Compare the .text section (GNU readelf reads an aarch64 ELF on any host; a Mac takes the NDK's llvm-readelf).
  # An empty dump (no .text, not an ELF, readelf failed) would compare equal to another empty one, so it fails.
  text_sha() {
    local dump
    dump="$("$READELF" -W -x .text "$1" 2>/dev/null)" || dump=""
    [ -n "$dump" ] && sha256sum <<<"$dump" | cut -d' ' -f1
  }
  packed_text="$(text_sha "$tmp/lib/$ABI_DIR/$native_name")" || packed_text=""
  built_text="$(text_sha "$native")" || built_text=""
  if [ -z "$packed_text" ] || [ -z "$built_text" ]; then
    problem "readelf read no .text from the bundle's $native_name or from the built $native"
  elif [ "$packed_text" != "$built_text" ]; then
    problem "the bundle's $native_name is not the library CI built ($native): .text sha256 $packed_text, built $built_text"
  fi
  if [ -s "$tmp/lib/$ABI_DIR/libc++_shared.so" ]; then
    bash scripts/ci/check-android-elf.sh check "$tmp/lib/$ABI_DIR/$native_name" "$tmp/lib/$ABI_DIR/libc++_shared.so" ||
      problem "the packed $native_name fails the ELF checks above"
  fi
fi
libs=()
while IFS= read -r lib; do libs+=("$lib"); done < <(find "$tmp/lib/$ABI_DIR" -name '*.so' 2>/dev/null | LC_ALL=C sort)
if [ "${#libs[@]}" -gt 0 ]; then
  bash scripts/ci/check-android-elf.sh align "${libs[@]}" || problem "a library of the bundle is not 16 KB aligned (see above)"
fi

manifest="$("${bin_dir}java" -jar "$BT_JAR" dump manifest --bundle="$aab" 2>&1)" || {
  head -n 20 <<<"$manifest" >&2
  die 1 "bundletool dump manifest failed"
}
# One line, so that the attribute order and the line breaks of bundletool's output do not matter.
flat="$(tr '\n' ' ' <<<"$manifest" | tr -s ' ')"
grep -Eq "<manifest[^>]* package=\"${PACKAGE//./\\.}\"" <<<"$flat" || problem "the manifest package is not $PACKAGE"
manifest_tag="$(grep -Eo '<manifest[^>]*>' <<<"$flat" | head -n 1 || true)"
[ -z "$version_code" ] || [[ "$manifest_tag" == *" android:versionCode=\"$version_code\""* ]] || problem "the manifest versionCode is not $version_code"
[ -z "$version_name" ] || [[ "$manifest_tag" == *" android:versionName=\"$version_name\""* ]] || problem "the manifest versionName is not $version_name"
! grep -Eq 'android:debuggable="true"' <<<"$flat" || problem "the manifest is debuggable"
for permission in VIBRATE INTERNET; do
  grep -Eq "<uses-permission[^>]* android:name=\"android\.permission\.${permission}\"" <<<"$flat" || problem "the manifest lacks the $permission permission"
done
grep -Eq 'android:screenOrientation="(fullUser|13)"' <<<"$flat" ||
  problem "the manifest screenOrientation is not fullUser (13): $(grep -Eo 'android:screenOrientation="[^"]*"' <<<"$flat" | head -n 1)"
app_id_tag="$(grep -Eo '<meta-data[^>]*com\.google\.android\.gms\.ads\.APPLICATION_ID[^>]*>' <<<"$flat" | head -n 1 || true)"
wanted="Google's test App ID"
[ "$channel" = test ] || wanted="the App ID of the --app-id-file"
[[ "$app_id_tag" == *"android:value=\"$expected_app_id\""* ]] ||
  problem "the manifest meta-data com.google.android.gms.ads.APPLICATION_ID is not $wanted (found: $([ -n "$app_id_tag" ] && echo "another value" || echo none))"
echo "check-aab: manifest permissions: $(grep -Eo '<uses-permission[^>]*android:name="[^"]*"' <<<"$flat" | sed 's/.*android:name="//; s/"$//' | tr '\n' ' ')"

# The ad IDs: the manifest and every asset entry are searched (a pack entry may be compressed, so unzip -p reads it; in
# the C locale, where no byte of a binary file can end a line's match). Google's test publisher is always allowed: its
# units stand in the scripts. The App ID also stands in the packed project settings (project.binary).
ids="$(export LC_ALL=C
{
  printf '%s\n' "$flat"
  unzip -p "$aab" '*/assets/*' 2>/dev/null || true
} | grep -a -o -E 'ca-app-pub-[0-9]{16}([~/][0-9]{10})?' | sort -u || true)"
other_units=0
other_ids=0
while IFS= read -r id; do
  case "$id" in
    "" | "ca-app-pub-$TEST_PUBLISHER"*) ;;
    "$expected_app_id") ;;
    */*) case $'\n'"$expected_units"$'\n' in *$'\n'"$id"$'\n'*) ;; *) other_units=$((other_units + 1)) ;; esac ;;
    *) other_ids=$((other_ids + 1)) ;;
  esac
done <<<"$ids"
allowed="Google's test ones"
[ "$channel" != release ] || allowed="Google's test ones and the --ad-ids file's"
[ "$other_units" = 0 ] || problem "the bundle holds $other_units ad unit(s) other than $allowed"
[ "$other_ids" = 0 ] || problem "the bundle holds $other_ids ad ID(s) of a publisher that is not expected"
if [ "$channel" = release ]; then
  # Without this file the game falls back to Google's test units and earns nothing, without a word (AdIds.load_units).
  packed="$(grep -E '^(base|assetPackInstallTime)/assets/ad_ids\.cfg$' <<<"$listing" || true)"
  if [ "$(grep -c . <<<"$packed" || true)" != 1 ]; then
    problem "the bundle does not hold exactly one assets/ad_ids.cfg (the preset's include_filter names it): the game would show Google's test ads"
  elif ! unzip -p "$aab" "$packed" | cmp -s - "$ad_ids_file"; then
    problem "the bundle's ad_ids.cfg is not the --ad-ids file"
  fi
fi

if [ -n "$problems" ]; then
  printf '%s' "$problems" >&2
  exit 1
fi
[ "$channel" = test ] || echo "check-aab: channel $channel: the App ID and the ad units are the expected ones"
echo "check-aab: OK $aab ($(wc -c <"$aab" | tr -d ' ') bytes, sha256 $(sha256sum <"$aab" | cut -d' ' -f1), bundletool $BT_VERSION)"
