#!/usr/bin/env bash
# Offline test of publish-dev-release.sh. It runs the real script against a stub gh, curl and sleep
# on PATH, so no token, network or release is touched. ci.yml runs it in android-debug-apk, before
# the release job can run on main. State of the fake repo lives in files under $STUB_STATE.
# The perf profile (P51r, android-perf-release) runs the same cases against its own tag, APK and notes.
# Usage: bash scripts/ci/test-publish-dev-release.sh      Exit: 0 all cases pass, 1 a case failed.
set -euo pipefail
script="$(cd "$(dirname "$0")" && pwd)/publish-dev-release.sh"
root="$(mktemp -d)"
trap 'rm -rf "${root:?}"' EXIT
mkdir "$root/bin" "$root/apk" "$root/state" "$root/empty"
printf 'apk-bytes' >"$root/apk/rts-mobile-debug.apk"
printf 'perf-apk!' >"$root/apk/rts-mobile-perf-release.apk"
printf 'licences' >"$root/apk/THIRD_PARTY_LICENSES.txt"

cat >"$root/bin/gh" <<'STUB'
#!/usr/bin/env bash
# The fake repo: release (its id; absent = none published, as for an untagged draft), assets (lines
# "id name size"), tag (the commit it is on), pre (the release is a pre-release), next-id.
S="$STUB_STATE"
echo "gh $*" >>"$S/log"
new_id() { local n; n="$(cat "$S/next-id" 2>/dev/null || echo 100)"; echo $((n + 1)) >"$S/next-id"; echo "$n"; }
add_assets() { # add_assets FILE...: as gh uploads them, replacing an asset of the same name (--clobber)
  local f n
  for f in "$@"; do
    n="$(basename "$f")"
    awk -v n="$n" '$2 != n' "$S/assets" >"$S/assets.tmp" && mv "$S/assets.tmp" "$S/assets"
    echo "$(new_id) $n $(stat -c %s "$f")" >>"$S/assets"
  done
}
set_tag() { if [ -f "$S/wrong-tag" ]; then cp "$S/wrong-tag" "$S/tag"; else echo "$1" >"$S/tag"; fi; }
not_found() { echo '{"message":"Not Found","status":"404"}'; echo "gh: Not Found (HTTP 404)" >&2; exit 1; }
if [ "$1" = release ]; then
  verb="$2"
  shift 2
  files=()
  while [ $# -gt 0 ]; do
    case "$1" in
      --notes-file) cp "$2" "$S/notes"; shift ;;
      --prerelease) : >"$S/pre" ;;
      --repo | --title | --target) shift ;;
      -*) ;;
      *) [ -f "$1" ] && files+=("$1") ;;
    esac
    shift
  done
  case "$verb" in
    create) [ ! -f "$S/create-fails" ] && [ -f "$S/tag" ] || exit 1
      new_id >"$S/release"; : >"$S/assets"; add_assets "${files[@]}" ;;
    upload) [ ! -f "$S/upload-fails" ] && [ -f "$S/release" ] || exit 1; add_assets "${files[@]}" ;;
    edit) [ -f "$S/release" ] || exit 1 ;;
    *) exit 9 ;;
  esac
  exit 0
fi
[ "$1" = api ] || exit 9
shift
method=GET
if [ "$1" = -X ]; then method="$2"; shift 2; fi
path="$1"
shift
field() { # field NAME: the value of -f/-F NAME=... in the call
  local a
  for a in "$@"; do case "$a" in "$FIELD"=*) echo "${a#*=}" ;; esac; done
}
case "$method $path" in
  "PATCH "*/git/refs/tags/*) [ -f "$S/tag" ] || not_found; set_tag "$(FIELD=sha field "$@")"; exit 0 ;;
  "POST "*/git/refs) [ ! -f "$S/tag" ] || exit 1; set_tag "$(FIELD=sha field "$@")"; exit 0 ;;
  "DELETE "*/releases/assets/*) id="${path##*/}"
    grep -q "^$id " "$S/assets" || not_found
    awk -v i="$id" '$1 != i' "$S/assets" >"$S/assets.tmp" && mv "$S/assets.tmp" "$S/assets"; exit 0 ;;
  "PATCH "*/releases/assets/*) id="${path##*/}"
    grep -q "^$id " "$S/assets" || not_found
    awk -v i="$id" -v n="$(FIELD=name field "$@")" '$1 == i {$2 = n} {print}' "$S/assets" >"$S/assets.tmp" &&
      mv "$S/assets.tmp" "$S/assets"; exit 0 ;;
  "GET "*) ;;
  *) exit 9 ;;
esac
assets_json() {
  awk -v over="$(cat "$S/size" 2>/dev/null)" -v apk="$(cat "$S/apk-name")" '
    { size = ($2 == apk && over != "") ? over : $3
      printf "%s{\"id\":%s,\"name\":\"%s\",\"size\":%s,\"state\":\"uploaded\"}", (NR > 1 ? "," : ""), $1, $2, size }' "$S/assets"
}
case "$path" in
  */releases/tags/*) [ -f "$S/release" ] || not_found
    # draft-after N: GitHub drafts the release in the background after N looks at it (row 221).
    if [ -f "$S/draft-after" ]; then
      looks=$(($(cat "$S/looks" 2>/dev/null || echo 0) + 1)); echo "$looks" >"$S/looks"
      [ "$looks" -le "$(cat "$S/draft-after")" ] || not_found
    fi
    pre=false; [ ! -f "$S/pre" ] || pre=true
    json="{\"id\":$(cat "$S/release"),\"prerelease\":$pre,\"draft\":false,\"assets\":[$(assets_json)]}" ;;
  */releases/*/assets*) [ -f "$S/release" ] || not_found; json="[$(assets_json)]" ;;
  */git/ref/tags/*) [ -f "$S/tag" ] || not_found; json='{}' ;;
  */commits/*) [ -f "$S/tag" ] || not_found; json="{\"sha\":\"$(cat "$S/tag")\"}" ;;
  */compare/*) json="{\"status\":\"$(cat "$S/compare")\"}" ;;
  *) exit 9 ;;
esac
if [ "${1:-}" = --jq ]; then jq -r "$2" <<<"$json"; else echo "$json"; fi
STUB
cat >"$root/bin/curl" <<'STUB'
#!/usr/bin/env bash
while [ $# -gt 0 ]; do [ "$1" = -o ] && out="$2"; shift; done
cat "$STUB_STATE/served" >"$out"
STUB
printf '#!/usr/bin/env bash\nexit 0\n' >"$root/bin/sleep"
chmod +x "$root/bin/gh" "$root/bin/curl" "$root/bin/sleep"

run_sha="$(printf 'b%.0s' {1..40})" # the commit of the run under test
other="$(printf 'a%.0s' {1..40})"   # the commit a live tag is on
failures=0
profile="" # the second argument of the script: empty for dev, perf for the perf profile
apk_name="rts-mobile-debug.apk"
# run_case NAME WANT_RC LOG_REGEX DIR [VAR=value ...]  (the state files are set by the caller)
run_case() {
  local name="$1" want="$2" regex="$3" dir="$4" rc=0
  shift 4
  : >"$root/state/log"
  env -i PATH="$root/bin:$PATH" STUB_STATE="$root/state" GH_TOKEN=x GITHUB_REPOSITORY=o/r \
    GITHUB_SHA="$run_sha" GITHUB_SERVER_URL=https://github.com GITHUB_RUN_ID=1 "$@" \
    bash "$script" "$dir" $profile >"$root/state/out" 2>&1 || rc=$?
  if [ "$rc" = "$want" ] && grep -Eq "$regex" "$root/state/log" "$root/state/out"; then
    echo "ok: $name (exit $rc)"
  else
    echo "FAIL: $name: exit $rc, wanted $want, log or output must match /$regex/"
    cat "$root/state/out" "$root/state/log"
    failures=$((failures + 1))
  fi
}
not_in_log() { # not_in_log REGEX WHY
  if grep -Eq "$1" "$root/state/log"; then echo "FAIL: $2"; failures=$((failures + 1)); fi
}
reset() { # reset [release] [TAG_SHA]: a fake repo with this published release and a tag on this commit
  rm -f "$root/state"/{release,tag,pre,size,wrong-tag,create-fails,upload-fails,notes,next-id,draft-after,looks}
  echo "$apk_name" >"$root/state/apk-name"
  cp "$root/apk/$apk_name" "$root/state/served"
  echo behind >"$root/state/compare"
  : >"$root/state/assets"
  for a in "$@"; do
    if [ "$a" = release ]; then
      echo 7 >"$root/state/release"
      : >"$root/state/pre"
      printf '11 %s 3\n12 THIRD_PARTY_LICENSES.txt 8\n' "$apk_name" >"$root/state/assets"
    else echo "$a" >"$root/state/tag"; fi
  done
}
# in_place: the release kept its id and holds exactly the two new assets; nothing was deleted but assets.
in_place() {
  local want got
  want="$(printf '%s %s\nTHIRD_PARTY_LICENSES.txt 8' "$apk_name" "$(stat -c %s "$root/apk/$apk_name")")"
  got="$(awk '{print $2, $3}' "$root/state/assets" | sort)"
  if [ "$(cat "$root/state/release")" != 7 ] || [ "$got" != "$(sort <<<"$want")" ]; then
    echo "FAIL: $1: release $(cat "$root/state/release") holds: $got"
    failures=$((failures + 1))
  fi
}

reset
run_case "empty argument" 2 'usage' ""
run_case "GH_TOKEN unset" 2 'GH_TOKEN is not set' "$root/apk" GH_TOKEN=
run_case "GITHUB_SHA not a SHA" 2 'full commit SHA' "$root/apk" GITHUB_SHA=main
run_case "KEY_KIND unknown value" 2 'KEY_KIND must be' "$root/apk" KEY_KIND=other
run_case "empty directory" 1 'missing or empty' "$root/empty"

NEVER='release delete|-X DELETE .*refs/tags' # row 221: neither the release nor its tag is ever deleted
reset
run_case "first publish" 0 'api -X POST .*git/refs -f ref=refs/tags/android-dev-latest -f sha=b+' "$root/apk"
grep -Fq 'Package `dk.appcode.rts.dev`, arm64' "$root/state/notes" || { echo "FAIL: first publish: the notes name the wrong package"; failures=$((failures + 1)); }
grep -Fq 'key generated for this run: uninstall the previous rts-mobile build' "$root/state/notes" ||
  { echo "FAIL: first publish: the notes do not say that the key is generated"; failures=$((failures + 1)); }
grep -Eq 'release create android-dev-latest .*--verify-tag' "$root/state/log" ||
  { echo "FAIL: first publish: no release create on the tag"; failures=$((failures + 1)); }
not_in_log "$NEVER" "first publish deleted something"
reset release "$other"
run_case "replace an older release in place" 0 'release upload android-dev-latest .*new-1-rts-mobile-debug\.apk' "$root/apk"
not_in_log "$NEVER|release create" "replace: the release or tag was deleted or recreated"
grep -Eq 'api -X PATCH .*git/refs/tags/android-dev-latest -f sha=b+ -F force=true' "$root/state/log" ||
  { echo "FAIL: replace: the tag was not moved"; failures=$((failures + 1)); }
grep -Eq 'release edit android-dev-latest .*--notes-file .*--draft=false' "$root/state/log" ||
  { echo "FAIL: replace: the notes were not updated"; failures=$((failures + 1)); }
grep -Fq "$run_sha" "$root/state/notes" || { echo "FAIL: replace: the notes do not name the commit"; failures=$((failures + 1)); }
in_place "replace an older release in place"
reset release "$other"
echo "13 new-9-rts-mobile-debug.apk 4" >>"$root/state/assets"
run_case "uploads a failed earlier run left are removed" 0 'api -X DELETE .*releases/assets/13' "$root/apk"
in_place "uploads a failed earlier run left are removed"
reset "$other"
run_case "an untagged draft and a stale tag: move the tag, create" 0 'api -X PATCH .*git/refs/tags/android-dev-latest -f sha=b+' "$root/apk"
grep -Eq 'release create android-dev-latest' "$root/state/log" || { echo "FAIL: stale tag: no release created"; failures=$((failures + 1)); }
not_in_log "$NEVER" "stale tag: something was deleted"
reset release "$run_sha"
echo ahead >"$root/state/compare" # never consulted for the commit of this very run
run_case "re-run of the same commit republishes" 0 'release upload' "$root/apk"
in_place "re-run of the same commit republishes"
reset release "$other"
echo ahead >"$root/state/compare"
run_case "live tag on a newer commit is kept" 0 'keeping it' "$root/apk"
not_in_log 'release (create|upload|edit)|-X ' "the newer release was touched"
reset release "$other"
echo diverged >"$root/state/compare"
run_case "live tag on a diverged commit is replaced" 0 'release upload' "$root/apk"
in_place "live tag on a diverged commit is replaced"

reset
touch "$root/state/create-fails"
run_case "failing create exits 1" 1 'release create' "$root/apk"
reset release "$other"
touch "$root/state/upload-fails"
run_case "failing upload exits 1, the old assets stay" 1 'release upload' "$root/apk"
not_in_log 'releases/assets/1[12]' "failing upload: an old asset was touched"
reset
echo 3 >"$root/state/size"
run_case "uploaded asset with the wrong size exits 1" 1 'not a published pre-release' "$root/apk"
reset
echo "$other" >"$root/state/wrong-tag"
run_case "tag not on the run commit exits 1" 1 'not on' "$root/apk"
reset
printf 'other' >"$root/state/served"
run_case "stable URL serving other bytes exits 1" 1 'serves' "$root/apk"
reset release "$other"
echo 2 >"$root/state/draft-after" # the guard's look and the first check see it, the re-check does not
run_case "a release drafted after its checks exits 1" 1 'not found \(a draft or gone\) 20 s after publishing' "$root/apk"

# P51r: the perf profile publishes android-perf-release, with its own APK name, title and notes.
profile=perf
apk_name="rts-mobile-perf-release.apk"
reset
run_case "perf: first publish" 0 'release create android-perf-release .*rts-mobile-perf-release\.apk .*--title Android perf build \(release template, latest main\)' "$root/apk"
grep -Fq 'release template with the dev menu' "$root/state/notes" || { echo "FAIL: perf: the notes do not name the build"; failures=$((failures + 1)); }
grep -Fq 'key generated for this run. Installs beside the game' "$root/state/notes" &&
  grep -Fq 'uninstall only an older "Treadline perf" first' "$root/state/notes" ||
  { echo "FAIL: perf: the notes do not say what the generated key means for the install"; failures=$((failures + 1)); }
grep -Fq 'Package `dk.appcode.rts.perf`, arm64' "$root/state/notes" || { echo "FAIL: perf: the notes name the wrong package"; failures=$((failures + 1)); }
grep -Fq 'no store key' "$root/state/notes" || { echo "FAIL: perf: the notes do not say that it is no store build"; failures=$((failures + 1)); }
not_in_log 'android-dev-latest' "perf: the dev tag was touched"
reset release "$other"
run_case "perf: replace an older release in place" 0 'api -X PATCH .*git/refs/tags/android-perf-release -f sha=b+ -F force=true' "$root/apk"
not_in_log "$NEVER|release create" "perf: replace: the release or tag was deleted or recreated"
in_place "perf: replace an older release in place"
reset "$other"
run_case "perf: an untagged draft and a stale tag: move the tag, create" 0 'release create android-perf-release' "$root/apk"
not_in_log "$NEVER" "perf: stale tag: something was deleted"
reset release "$other"
echo ahead >"$root/state/compare"
run_case "perf: live tag on a newer commit is kept" 0 'android-perf-release is on newer commit' "$root/apk"
not_in_log 'release (create|upload|edit)|-X ' "perf: the newer release was touched"
reset
run_case "perf: KEY_KIND is ignored, the key is generated" 0 'release create' "$root/apk" KEY_KIND=stable
grep -Fq 'key generated for this run' "$root/state/notes" || { echo "FAIL: perf: KEY_KIND=stable reached the notes"; failures=$((failures + 1)); }
reset
printf 'other' >"$root/state/served"
run_case "perf: stable URL serving other bytes exits 1" 1 'serves' "$root/apk"
mkdir "$root/debug-only"
cp "$root/apk/rts-mobile-debug.apk" "$root/apk/THIRD_PARTY_LICENSES.txt" "$root/debug-only/"
run_case "perf: a folder with only the debug APK" 1 'rts-mobile-perf-release\.apk is missing or empty' "$root/debug-only"
profile=other
run_case "unknown profile" 2 'profile must be dev or perf' "$root/apk"

[ "$failures" = 0 ] || { echo "test-publish-dev-release: $failures case(s) failed" >&2; exit 1; }
echo "test-publish-dev-release: OK"
