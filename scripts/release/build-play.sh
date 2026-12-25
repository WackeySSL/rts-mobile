#!/usr/bin/env bash
# Build Treadline for Google Play on the owner's Mac (row 288, ADR 0040). The upload key, the AdMob App ID, the ad units
# and the finished bundles stay in a private folder outside the repository (scripts/release/release-folder.sh names its
# files, setup-release-folder.sh makes it). Nothing is uploaded: the bundle goes into Play Console by hand.
# Usage: bash scripts/release/build-play.sh --channel internal|release [--version X.Y.Z] [--no-sign]
#   internal   the internal test track: the real App ID, Google's test ad units.
#   release    the real App ID and the real ad units; check-ad-release.sh and check-music-licence.sh must clear it.
#   --version  the version name (default 0.6.<commits>). The version code is 10 x the commits up to HEAD, plus 1 for the
#              release channel, so the history must be whole, also after a move of the repository.
#   --no-sign  builds and checks, but does not touch the key: the unsigned bundle is only for checks, Play refuses it.
#              It is not in builds.tsv. This is the one way a Claude session may run this script.
# The build runs in a git worktree inside the private folder, and only there are the IDs written. An EXIT trap removes
# it; what a killed run left is removed by the next run.
# At the signing the Mac asks whether "security" may use the password: choose Allow, never Always Allow.
# Exit:  0 built, 1 a check or the build failed, 2 usage error or not a Mac, 3 the private folder is not right,
#        4 the checkout may not be released (changed, shallow, or not on origin/main), 5 the version code is used up,
#        6 another run is going on. Bash 3.2 compatible.
case "$-" in
  *x*)
    { set +x; } 2>/dev/null
    echo "build-play: not under bash -x: a trace would show what this script reads" >&2
    exit 2
    ;;
esac
set -euo pipefail
umask 077
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)"
cd "$ROOT"
# shellcheck source=scripts/ci/host-tools.sh
. scripts/ci/host-tools.sh
# shellcheck source=scripts/release/release-folder.sh
. scripts/release/release-folder.sh

die() {
  local code="$1"
  shift
  echo "build-play: $*" >&2
  exit "$code"
}
say() { echo "build-play: $*"; }

channel=""
version=""
sign=1
while [ $# -gt 0 ]; do
  case "$1" in
    --channel | --version)
      [ $# -ge 2 ] && [ -n "$2" ] || die 2 "$1 needs a value"
      if [ "$1" = --channel ]; then channel="$2"; else version="$2"; fi
      shift 2
      ;;
    --no-sign)
      sign=0
      shift
      ;;
    *) die 2 "unknown argument '$1' (usage: bash scripts/release/build-play.sh --channel internal|release [--version X.Y.Z] [--no-sign])" ;;
  esac
done
case "$channel" in
  internal) digit=0 ;;
  release) digit=1 ;;
  *) die 2 "--channel must be internal or release" ;;
esac
[ -z "$version" ] || [[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die 2 "--version must be X.Y.Z"
[ "$HOST_OS" = Darwin ] || die 2 "this script is for the owner's Mac"
[ "$sign" = 0 ] || [ -z "${CLAUDECODE:-}" ] || die 2 "a Claude session builds with --no-sign only; the signed build is started by a person"

# (1) The private folder.
problem="$(place_problem "$RELEASE_DIR" "$ROOT")"
[ -z "$problem" ] || die 3 "the private folder $RELEASE_DIR $problem"
[ -d "$RELEASE_DIR" ] || die 3 "there is no private folder $RELEASE_DIR (bash scripts/release/setup-release-folder.sh makes it)"
problem="$(private_problem "$RELEASE_DIR" drwx------)"
[ -z "$problem" ] || die 3 "the private folder $problem"
files=(app_id)
[ "$channel" != release ] || files+=(ad_ids.cfg)
[ "$sign" = 0 ] || files+=(upload-key.p12 upload-cert.sha256)
for file in "${files[@]}"; do
  [ -s "$RELEASE_DIR/$file" ] || die 3 "$file is missing or empty in the private folder"
done
for file in app_id ad_ids.cfg upload-key.p12 upload-cert.sha256 builds.tsv; do
  [ -e "$RELEASE_DIR/$file" ] || continue
  problem="$(private_problem "$RELEASE_DIR/$file" -rw-------)"
  [ -z "$problem" ] || die 3 "$file in the private folder $problem"
done

# (2) One run at a time; what a killed run left goes away.
work="$RELEASE_DIR/work"
pid_file="$RELEASE_DIR/run.pid"
if [ -e "$pid_file" ]; then
  other="$(cat "$pid_file")"
  if [[ "$other" =~ ^[0-9]+$ ]] && kill -0 "$other" 2>/dev/null; then
    die 6 "another build is running (process $other); if that is not a build, delete $pid_file"
  fi
  rm -f "$pid_file"
fi
(set -o noclobber && echo "$$" >"$pid_file") 2>/dev/null || die 6 "another build started at the same moment"
remove_work() {
  # A run killed while git filled the worktree leaves it locked, and prune keeps a locked one.
  git -C "$ROOT" worktree unlock "$work" 2>/dev/null || true
  rm -rf "${RELEASE_DIR:?}/work" "${RELEASE_DIR:?}/tmp" && git -C "$ROOT" worktree prune
}
cleanup() {
  local rc=$?
  trap - EXIT
  trap '' HUP INT TERM # a second Ctrl-C must not stop the clean-up; rm and git inherit this
  remove_work || { echo "build-play: could not remove $work; delete it by hand, it holds the ad IDs" >&2; rc=1; }
  rm -f "$pid_file"
  exit "$rc"
}
trap cleanup EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM
[ ! -e "$work" ] || say "removing what an earlier, stopped build left behind"
remove_work

# (3) The checkout: exactly a commit of origin/main, with its whole history.
[ -z "$(git status --porcelain)" ] || die 4 "the checkout has changes; commit or undo them first (git status)"
[ "$(git rev-parse --is-shallow-repository)" = false ] || die 4 "the checkout is shallow, so the commits cannot be counted (git fetch --unshallow)"
git fetch -q origin main || die 4 "origin/main could not be fetched"
main="$(git rev-parse FETCH_HEAD)"
commit="$(git rev-parse HEAD)"
git merge-base --is-ancestor "$commit" "$main" || die 4 "HEAD is not on origin/main (git checkout main && git pull)"
commits="$(git rev-list --count "$commit")"
[ "$commit" = "$main" ] || say "note: HEAD is $(git rev-list --count "$commit..$main") commit(s) behind origin/main"
code=$((10 * commits + digit))
version="${version:-0.6.$commits}"
name="treadline-$version-$code-$channel"

# (4) Google Play takes every version code once, and only rising ones.
table="$RELEASE_DIR/builds.tsv"
if [ "$sign" = 1 ] && [ -s "$table" ]; then
  highest="$(awk -F '\t' 'NR > 1 && $3 + 0 > m { m = $3 + 0 } END { print m + 0 }' "$table")"
  same="$(awk -F '\t' -v c="$code" 'NR > 1 && $3 == c { print $5 }' "$table" | tail -n 1)"
  [ -z "$same" ] || [ "$same" = "$commit" ] || die 5 "version code $code was used for another commit (${same:0:12}): has the history been rewritten?"
  [ -z "$same" ] || die 5 "version code $code is built already, see $RELEASE_DIR/builds"
  [ "$code" -gt "$highest" ] || die 5 "version code $code is not above $highest, the highest in builds.tsv"
fi

say "Treadline $version ($code), channel $channel, commit ${commit:0:12}$([ "$sign" = 1 ] || echo ", not signed")"
if [ "$channel" = release ]; then
  bash scripts/ci/check-music-licence.sh || die 1 "the music is not cleared for a release (see above)"
else
  bash scripts/ci/check-music-licence.sh || say "note: the music is not cleared for a release; the internal track may go on"
fi

# (5) The build, in its own worktree.
env_lines="$(bash scripts/mac/setup.sh --env)" || die 1 "this Mac lacks a build tool (bash scripts/mac/setup.sh says which)"
eval "$env_lines"
export SCONS_CACHE="${SCONS_CACHE:-$HOME/.cache/rts-mobile-scons}" # the kernels need not be compiled anew each time
export GRADLE_OPTS="${GRADLE_OPTS:-} -Dorg.gradle.daemon=false" # no Gradle process may outlive the worktree it built in
git worktree add -q --detach "$work" "$commit"
cd "$work"
mkdir "$RELEASE_DIR/tmp"
export TMPDIR="$RELEASE_DIR/tmp" # export-android.sh keeps copies of project.godot there while it runs
bash scripts/build-native.sh --platform android --arch arm64 --target template_release
units=()
[ "$channel" != release ] || units=(--ad-ids "$RELEASE_DIR/ad_ids.cfg")
expected=(--channel "$channel" --app-id-file "$RELEASE_DIR/app_id" ${units[@]+"${units[@]}"} --version-code "$code" --version-name "$version")
bash scripts/release/write-play-config.sh --tree "$work" --app-id-file "$RELEASE_DIR/app_id" ${units[@]+"${units[@]}"} \
  --version-code "$code" --version-name "$version"
bash scripts/ci/check-ad-release.sh --channel "$channel" || die 1 "the build may not go to the $channel channel (see above)"
bash scripts/export-android.sh --aab --unsigned "${expected[@]}"
bundle="$work/build/android/rts-mobile-internal.aab"
native="$(sed -n 's|^android\.release\.arm64 = "res://\(.*\)"$|\1|p' native/sim_kernels.gdextension)"

# (6) The signature. The password goes from the Keychain straight into jarsigner.
if [ "$sign" = 1 ]; then
  say "the Mac now asks for the upload key's password: choose Allow, never Always Allow"
  bash scripts/release/sign-bundle.sh "$bundle" "$RELEASE_DIR/upload-key.p12" "$KEY_ALIAS" "$(cat "$RELEASE_DIR/upload-cert.sha256")" \
    3< <(security find-generic-password -s "$KEYCHAIN_SERVICE" -a "$KEY_ALIAS" -w) || die 1 "the bundle was not signed"
  bash scripts/ci/check-aab.sh "${expected[@]}" "$bundle" "$native" || die 1 "the signed bundle failed its checks"
  target="$RELEASE_DIR/builds/$name"
else
  target="$RELEASE_DIR/builds/unsigned"
fi

# (7) Into the private folder: the bundle, its checksum, the licence notices and the library with its symbols.
rm -rf "$target.new"
mkdir -p "$target.new"
mv "$bundle" "$target.new/$name.aab"
cp build/android/THIRD_PARTY_LICENSES.txt "$target.new/"
cp "$native" "$target.new/"
sum="$(sha256sum <"$target.new/$name.aab" | cut -d' ' -f1)"
echo "$sum  $name.aab" >"$target.new/SHA256SUMS"
rm -rf "$target"
mv "$target.new" "$target"
if [ "$sign" = 1 ]; then
  [ -s "$table" ] || printf 'built (UTC)\tchannel\tversion code\tversion name\tcommit\tSHA-256\tfile\n' >"$table"
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$channel" "$code" "$version" "$commit" "$sum" "builds/$name/$name.aab" >>"$table"
fi
say "SHA-256 $sum"
say "OK $target/$name.aab"
[ "$sign" = 1 ] || say "it is not signed: Google Play does not take it"
