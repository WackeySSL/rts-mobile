#!/usr/bin/env bash
# Tests of scripts/release/build-play.sh (row 288, ADR 0040), with a key made here, invented IDs and a repository of
# their own.
#   Without arguments, offline: the build tools, Godot's export and the bundle's checks are stand-ins, on Linux the Mac's
#     uname, ls -e and security too; build-play.sh, release-folder.sh, write-play-config.sh, sign-bundle.sh, git and
#     jarsigner are real. Every refusal, what lands in the private folder, that a run cleans up after success, failure
#     and a kill, and that no ID and no password is in any output, any program's arguments or environment, or the
#     repository.
#   --mac: the real thing on a Mac (the Mac job): the whole internal build with a keychain made for the run, then a
#     release build, which has to be stopped by the release gates.
# Usage: bash scripts/ci/test-build-play.sh [--mac]
# Needs: bash, git, zip, unzip, openssl, a JDK (JAVA_HOME or PATH); --mac: what scripts/mac/setup.sh installs.
# Exit:  0 all passed, 1 a case failed, 2 usage error, 3 tool missing.
set -euo pipefail
repo="$(cd "$(dirname "$0")/../.." && pwd -P)"
cd "$repo"
bin_dir="${JAVA_HOME:+$JAVA_HOME/bin/}"
for tool in git zip unzip openssl "${bin_dir}jarsigner" "${bin_dir}keytool"; do
  command -v "$tool" >/dev/null 2>&1 || {
    echo "test-build-play: $(basename "$tool") is missing (JAVA_HOME='${JAVA_HOME:-}')" >&2
    exit 3
  }
done
mac=0
case "$#:${1:-}" in
  0:) ;;
  1:--mac) mac=1 ;;
  *) echo "usage: bash scripts/ci/test-build-play.sh [--mac]" >&2; exit 2 ;;
esac

umask 077
root="$(mktemp -d)"
root="$(cd "$root" && pwd -P)"
keychain=""
old_keychains=()
cleanup() {
  local rc=$?
  if [ -n "$keychain" ]; then
    security list-keychains -d user -s ${old_keychains[@]+"${old_keychains[@]}"} || true
    security delete-keychain "$keychain" || true
  fi
  rm -rf "${root:?}"
  exit "$rc"
}
trap cleanup EXIT

# Invented IDs, put together at run time so that no tracked text holds one (tests/project/test_ad_id_guard.gd).
pub="$(printf '%s%s' 1234567890 123456)"
openssl rand -hex 16 >"$root/password"
password="$(cat "$root/password")"
[ -z "${GITHUB_ACTIONS:-}" ] || echo "::add-mask::$password"
"${bin_dir}keytool" -genkeypair -keystore "$root/key.p12" -storetype PKCS12 -alias upload -keyalg RSA -keysize 2048 -validity 2 \
  -storepass:file "$root/password" -dname "CN=rts-mobile test" >/dev/null 2>&1
fingerprint="$("${bin_dir}keytool" -J-Duser.language=en -list -v -keystore "$root/key.p12" -storepass:file "$root/password" 2>/dev/null |
  sed -n 's/^[[:space:]]*SHA256: *//p')"
new_folder() { # DIR: a private folder as setup-release-folder.sh leaves it
  rm -rf "$1" && mkdir "$1"
  printf 'ca-app-pub-%s~5555555555\n' "$pub" >"$1/app_id"
  printf '[units]\n\nbanner="ca-app-pub-%s/1111111111"\ninterstitial="ca-app-pub-%s/2222222222"\nrewarded="ca-app-pub-%s/3333333333"\n' \
    "$pub" "$pub" "$pub" >"$1/ad_ids.cfg"
  cp "$root/key.p12" "$1/upload-key.p12"
  echo "$fingerprint" >"$1/upload-cert.sha256"
}

failures=0
rc=0
out=""
check() { # name, wanted exit code, wanted text in the output; the output may hold no ID and no password
  if grep -Fq -e "$pub" -e "$password" <<<"$out"; then
    echo "FAIL: $1 (the output holds an ID or the password; not shown)" >&2
    failures=$((failures + 1))
  elif [ "$rc" = "$2" ] && grep -Fq -- "$3" <<<"$out"; then
    echo "ok: $1"
  else
    echo "FAIL: $1 (wanted exit $2 and '$3', got exit $rc: $(tail -n 4 <<<"$out" | tr '\n' ' '))" >&2
    failures=$((failures + 1))
  fi
}
assert() { if "${@:2}"; then echo "ok: $1"; else echo "FAIL: $1" >&2; failures=$((failures + 1)); fi; }
clean() { # name: no worktree, no run.pid, nothing of the run in the repository
  assert "$1: the run cleaned up" bash -c '[ ! -e "$1/work" ] && [ ! -e "$1/tmp" ] && [ ! -e "$1/run.pid" ] && [ "$(git -C "$2" worktree list | wc -l | tr -d " ")" = 1 ] &&
    [ -z "$(git -C "$2" status --porcelain --ignored | grep -v " build/\| native/\| reports/\| .godot/\| addons/")" ]' _ "$folder" "$tree"
}
finish() {
  if [ "$failures" -ne 0 ]; then
    echo "test-build-play: $failures case(s) failed" >&2
    exit 1
  fi
  echo "test-build-play: all cases passed"
  exit 0
}
folder="$root/home/Release"
mkdir "$root/home"
new_folder "$folder"

# ---------------------------------------------------------------- --mac: nothing is a stand-in but key, IDs and origin
if [ "$mac" = 1 ]; then
  tree="$root/tree"
  git clone -q --no-local "$repo" "$tree"
  git -C "$tree" checkout -q --detach "$(git rev-parse HEAD)"
  git clone -q --bare "$tree" "$root/origin.git"
  git -C "$root/origin.git" update-ref refs/heads/main "$(git rev-parse HEAD)"
  git -C "$tree" remote set-url origin "$root/origin.git"
  while IFS= read -r line; do old_keychains+=("$line"); done < <(security list-keychains -d user | sed 's/^ *"//; s/"$//')
  keychain="$root/test.keychain-db"
  security create-keychain -p test "$keychain"
  security unlock-keychain -p test "$keychain"
  security list-keychains -d user -s "$keychain" ${old_keychains[@]+"${old_keychains[@]}"}
  # -A: no question, since nobody can answer one here. The owner's own item asks (setup-release-folder.sh).
  security add-generic-password -A -s "Treadline upload key" -a upload -w "$password" "$keychain"
  play() { rc=0; (cd "$tree" && TREADLINE_RELEASE_DIR="$folder" /bin/bash scripts/release/build-play.sh "$@") >"$root/out" 2>&1 || rc=$?; out="$(cat "$root/out")"; }
  commits="$(git rev-list --count HEAD)"
  name="treadline-0.6.$commits-${commits}0-internal"
  play --channel internal
  grep -Fq -e "$pub" -e "$password" <<<"$out" || cat "$root/out"
  check "the internal bundle is built, signed and checked on this Mac" 0 "build-play: OK $folder/builds/$name/$name.aab"
  check "check-aab.sh saw the signed bundle" 0 "check-aab: channel internal: the App ID and the ad units are the expected ones"
  assert "jarsigner verifies the bundle in the private folder" \
    bash -c '"$1" -verify "$2" | grep "jar verified" >/dev/null' _ "${bin_dir}jarsigner" "$folder/builds/$name/$name.aab"
  clean "after the internal build"
  play --channel release
  check "a release build is stopped by a gate" 1 "build-play: the "
  clean "after the stopped release build"
  finish
fi

# ---------------------------------------------------------------- offline: a small repository with stand-ins
java_bin="$(dirname "$(command -v "${bin_dir}jarsigner")")"
mkdir "$root/bin"
cat >"$root/bin/security" <<'STUB'
#!/usr/bin/env bash
echo "security $*" >>"$STUB_DIR/seen"
[ -z "${STUB_NO_ITEM:-}" ] || { echo "security: SecKeychainSearchCopyNext: The specified item could not be found in the keychain." >&2; exit 44; }
cat "$STUB_DIR/password"
STUB
if [ "$(uname -s)" != Darwin ]; then
  printf '#!/bin/sh\necho Darwin\n' >"$root/bin/uname"
  # ls -lde: the Mac's access lists. STUB_ACL names a path that has one.
  cat >"$root/bin/ls" <<'STUB'
#!/bin/sh
[ "$1" = -lde ] || exec /bin/ls "$@"
/bin/ls -ld "$2"
[ "${STUB_ACL:-}" != "$2" ] || echo " 0: group:everyone allow read"
STUB
fi
# jarsigner and keytool behind stand-ins that write down what they are told.
for tool in jarsigner keytool; do
  printf '#!/usr/bin/env bash\n{ printf "%%s\\n" "$@"; env; } >>"$STUB_DIR/seen"\nexec "%s" "$@"\n' "$java_bin/$tool" >"$root/bin/$tool"
done
chmod +x "$root/bin/"*

tree="$root/tree"
mkdir -p "$tree/scripts/ci" "$tree/scripts/mac" "$tree/scripts/release" "$tree/native"
cp scripts/ci/host-tools.sh "$tree/scripts/ci/"
cp scripts/release/*.sh "$tree/scripts/release/"
cp project.godot export_presets.cfg "$tree/"
printf 'build/\nnative/bin/\nad_ids.cfg\n' >"$tree/.gitignore"
printf 'android.release.arm64 = "res://native/bin/libsim.release.so"\n' >"$tree/native/sim_kernels.gdextension"
stub() { # PATH; the body comes on stdin. Every stand-in writes down its arguments and its environment.
  { printf '#!/usr/bin/env bash\nset -euo pipefail\n{ echo "%s $*"; env; } >>"$STUB_DIR/seen"\n' "$(basename "$1")"; cat; } >"$tree/$1"
}
stub scripts/mac/setup.sh <<'STUB'
[ -z "${STUB_NO_TOOLS:-}" ] || { echo "mac-setup: JDK 17 is missing" >&2; exit 1; }
echo 'export FROM_SETUP=1'
STUB
stub scripts/build-native.sh <<'STUB'
[ "${FROM_SETUP:-}" = 1 ]
mkdir -p native/bin && echo kernels >native/bin/libsim.release.so
STUB
stub scripts/ci/check-music-licence.sh <<<'exit "${STUB_MUSIC_RC:-0}"'
stub scripts/ci/check-ad-release.sh <<<'exit "${STUB_GATE_RC:-0}"'
stub scripts/ci/check-aab.sh <<<'exit "${STUB_CHECK_RC:-0}"'
stub scripts/export-android.sh <<'STUB'
pwd -P >"$STUB_DIR/export.pwd"
[ -d "$TMPDIR" ] && echo "$TMPDIR" >>"$STUB_DIR/export.pwd"
cp project.godot export_presets.cfg "$STUB_DIR/"
rm -f "$STUB_DIR/ad_ids.cfg"
[ ! -e ad_ids.cfg ] || cp ad_ids.cfg "$STUB_DIR/"
[ -z "${STUB_HANG:-}" ] || { : >"$STUB_DIR/hanging"; exec sleep 60; }
[ -z "${STUB_EXPORT_RC:-}" ] || exit "$STUB_EXPORT_RC"
mkdir -p build/android && echo notices >build/android/THIRD_PARTY_LICENSES.txt
zip -q build/android/rts-mobile-internal.zip project.godot && mv build/android/rts-mobile-internal.zip build/android/rts-mobile-internal.aab
STUB
git init -q -b main "$tree"
git -C "$tree" config user.email t@example.invalid
git -C "$tree" config user.name t
commit() { git -C "$tree" add -A && git -C "$tree" commit -q --allow-empty -m "$1"; }
commit one
commit two
git clone -q --bare "$tree" "$root/origin.git"
git -C "$tree" remote add origin "$root/origin.git"
push() { git -C "$tree" push -q origin HEAD:main; }

environment=(PATH="$root/bin:$PATH" HOME="$root/home" TREADLINE_RELEASE_DIR="$folder" STUB_DIR="$root" GIT_CONFIG_NOSYSTEM=1)
play() { # [VAR=value...] -- [script args]
  local vars=()
  while [ "$1" != -- ]; do vars+=("$1"); shift; done
  shift
  rc=0
  out="$(cd "$tree" && env -i "${environment[@]}" ${vars[@]+"${vars[@]}"} bash scripts/release/build-play.sh "$@" 2>&1)" || rc=$?
}

# The good way.
play -- --channel internal
check "an internal build of the second commit is version 0.6.2 (20)" 0 "build-play: OK $folder/builds/treadline-0.6.2-20-internal/treadline-0.6.2-20-internal.aab"
clean "after an internal build"
assert "it ran in the private folder's worktree" grep -Fxq "$folder/work" "$root/export.pwd"
assert "with its temporary files in the private folder too" grep -Fxq "$folder/tmp" "$root/export.pwd"
assert "with the App ID" grep -Fxq "general/android/app_id=\"$(cat "$folder/app_id")\"" "$root/project.godot"
assert "without the ad units" test ! -e "$root/ad_ids.cfg"
assert "with the version" bash -c 'grep -Fxq "version/code=20" "$1" && grep -Fxq "version/name=\"0.6.2\"" "$1"' _ "$root/export_presets.cfg"
assert "the export was told to leave the bundle unsigned and what to expect" grep -Fxq \
  "export-android.sh --aab --unsigned --channel internal --app-id-file $folder/app_id --version-code 20 --version-name 0.6.2" "$root/seen"
assert "Gradle was told to leave no daemon behind" grep -Eq '^GRADLE_OPTS=.*-Dorg\.gradle\.daemon=false' "$root/seen"
assert "the signed bundle was checked once more" grep -Eq \
  "^check-aab.sh --channel internal --app-id-file $folder/app_id --version-code 20 --version-name 0.6.2 .*\.aab native/bin/libsim.release.so\$" "$root/seen"
built="$folder/builds/treadline-0.6.2-20-internal"
assert "the bundle is signed" bash -c '"$1/jarsigner" -verify "$2" | grep "jar verified" >/dev/null' _ "$java_bin" "$built/treadline-0.6.2-20-internal.aab"
assert "beside it: the notices, the library and the checksum" bash -c 'cd "$1" && [ -s THIRD_PARTY_LICENSES.txt ] && [ -s libsim.release.so ] &&
  [ "$(cut -d" " -f1 SHA256SUMS)" = "$(openssl dgst -sha256 -r ./*.aab | cut -d" " -f1)" ]' _ "$built"
head_commit="$(git -C "$tree" rev-parse HEAD)"
assert "builds.tsv has a head line and this build" bash -c '[ "$(wc -l <"$1" | tr -d " ")" = 2 ] &&
  [ "$(tail -n 1 "$1" | cut -f 2-5,7)" = "$(printf "internal\t20\t0.6.2\t%s\tbuilds/treadline-0.6.2-20-internal/treadline-0.6.2-20-internal.aab" "$2")" ]' _ "$folder/builds.tsv" "$head_commit"
assert "everything in the private folder is closed to others" test -z "$(find "$folder" -perm -040 -o -perm -004)"

play -- --channel internal
check "the same build again is refused" 5 "version code 20 is built already"
play -- --channel release --version 1.0.0
check "a release of the same commit is 21, with its own version name" 0 "treadline-1.0.0-21-release.aab"
assert "the release has the ad units" cmp -s "$root/ad_ids.cfg" "$folder/ad_ids.cfg"
assert "and the export was told so" grep -Fq -- "--channel release --app-id-file $folder/app_id --ad-ids $folder/ad_ids.cfg --version-code 21" "$root/seen"
clean "after a release build"
play -- --channel internal --no-sign
check "--no-sign builds the used code again" 0 "it is not signed: Google Play does not take it"
assert "and leaves no line in builds.tsv" test "$(wc -l <"$folder/builds.tsv" | tr -d ' ')" = 3
assert "and no signature" bash -c '! unzip -Z1 "$1"/*.aab | grep META-INF >/dev/null' _ "$folder/builds/unsigned"
play CLAUDECODE=1 STUB_NO_ITEM=1 -- --channel internal --no-sign
check "a Claude session may run it with --no-sign" 0 "build-play: OK"
play CLAUDECODE=1 -- --channel internal
check "but not sign" 2 "--no-sign only"

# The version codes.
printf 'x\tinternal\t40\t0.6.4\tfeedbeef\tx\tx\n' >>"$folder/builds.tsv"
commit three && push
play -- --channel internal
check "a code below the highest is refused" 5 "version code 30 is not above 40"
commit four && push
play -- --channel internal
check "a code of another commit is refused" 5 "version code 40 was used for another commit (feedbeef)"
commit five && push
play -- --channel internal
check "the next one is taken" 0 "treadline-0.6.5-50-internal.aab"

# Failures on the way: nothing is recorded, everything is cleaned up.
commit six && push
lines="$(wc -l <"$folder/builds.tsv")"
for spec in "STUB_NO_TOOLS=1|this Mac lacks a build tool" "STUB_GATE_RC=1|may not go to the internal channel" "STUB_EXPORT_RC=1|build-play: Treadline 0.6.6 (60)" \
  "STUB_CHECK_RC=1|the signed bundle failed its checks" "STUB_NO_ITEM=1|the bundle was not signed"; do
  play "${spec%%|*}" -- --channel internal
  check "${spec%%|*} stops the build" 1 "${spec#*|}"
  clean "after ${spec%%|*}"
done
assert "none of them is in builds.tsv" test "$(wc -l <"$folder/builds.tsv")" = "$lines"
play STUB_MUSIC_RC=1 -- --channel release
check "music that is not cleared stops a release" 1 "the music is not cleared for a release"
play STUB_MUSIC_RC=1 -- --channel internal --no-sign
check "and is a note for the internal track" 0 "the internal track may go on"

# A run that is stopped, and one that is killed outright.
start() {
  rm -f "$root/hanging"
  (cd "$tree" && exec env -i "${environment[@]}" STUB_HANG=1 bash scripts/release/build-play.sh --channel internal) >"$root/hang.out" 2>&1 &
  runner=$!
  for _ in $(seq 100); do [ ! -e "$root/hanging" ] || break; sleep 0.1; done
  assert "a build is under way, with the IDs in the worktree" grep -Fq "$pub" "$folder/work/project.godot"
}
stop_child() { pkill -P "$runner" 2>/dev/null || true; } # the stand-in's sleep; bash runs its trap once the child is gone
start
play -- --channel internal
check "a second build at the same time is refused" 6 "another build is running"
kill -TERM "$runner"
stop_child
wait "$runner" || rc=$?
assert "a stopped build ends with an error" test "$rc" != 0
clean "after a stopped build"
start
children="$(pgrep -P "$runner" || true)"
kill -KILL "$runner"
[ -z "$children" ] || kill $children 2>/dev/null || true
wait "$runner" 2>/dev/null || true
assert "a killed build leaves its worktree" test -e "$folder/work/project.godot"
play STUB_NO_TOOLS=1 -- --channel internal
check "the next run says that it cleans up" 1 "removing what an earlier, stopped build left behind"
clean "after the run that follows a killed one"

# A worktree that git was still filling when the run was killed is locked.
git -C "$tree" worktree add -q --detach "$folder/work"
git -C "$tree" worktree lock --reason initializing "$folder/work"
play -- --channel internal --no-sign
check "a locked worktree of a killed run does not block the next build" 0 "build-play: OK"
clean "after a locked worktree"

# Ctrl-C twice: the second one comes while the clean-up runs (its rm is slowed down here) and reaches rm too.
printf '#!/bin/bash\ncase "$*" in *Release/work*) : >"$STUB_DIR/removing"; sleep 1 ;; esac\nexec /bin/rm "$@"\n' >"$root/bin/rm"
chmod +x "$root/bin/rm"
[ ! -e "$root/hanging" ] || unlink "$root/hanging"
set -m # a process group of its own, as in a terminal
(cd "$tree" && exec env -i "${environment[@]}" STUB_HANG=1 bash scripts/release/build-play.sh --channel internal) >"$root/hang.out" 2>&1 &
runner=$!
set +m
for _ in $(seq 100); do [ ! -e "$root/hanging" ] || break; sleep 0.1; done
[ ! -e "$root/removing" ] || unlink "$root/removing"
kill -INT -- "-$runner"
for _ in $(seq 100); do [ ! -e "$root/removing" ] || break; sleep 0.1; done
kill -INT -- "-$runner"
rc=0
wait "$runner" || rc=$?
assert "Ctrl-C twice ends the build with an error" test "$rc" != 0
clean "after Ctrl-C twice"
unlink "$root/bin/rm"

# The checkout.
echo x >"$tree/new.txt"
play -- --channel internal
check "a changed checkout is refused" 4 "the checkout has changes"
commit seven
play -- --channel internal
check "a commit that is not on origin/main is refused" 4 "HEAD is not on origin/main"
push
git -C "$tree" checkout -q --detach HEAD~1
play -- --channel internal --no-sign
check "an older commit of main is allowed and said" 0 "HEAD is 1 commit(s) behind origin/main"
git -C "$tree" checkout -q main
git -C "$tree" remote set-url origin "$root/none.git"
play -- --channel internal
check "no origin is refused" 4 "origin/main could not be fetched"
git -C "$tree" remote set-url origin "$root/origin.git"
git clone -q --depth 1 "file://$root/origin.git" "$root/shallow"
full="$tree"
tree="$root/shallow"
play -- --channel internal
check "a shallow checkout is refused" 4 "the checkout is shallow"
tree="$full"

# The private folder.
refused() { # name, wanted text, TREADLINE_RELEASE_DIR
  play TREADLINE_RELEASE_DIR="$3" -- --channel release
  check "$1" 3 "$2"
}
refused "a folder in the repository" "lies in the repository" "$tree/build"
refused "a relative path" "is not an absolute path" "Release"
refused "a path with .." "is not a plain path" "$root/home/../x"
refused "a missing folder" "there is no private folder" "$root/home/none"
for place in Documents Desktop "Library/Mobile Documents/x"; do
  mkdir -p "$root/home/$place"
  refused "a folder in ~/$place" "which may be copied to a cloud" "$root/home/$place/Release"
done
git init -q "$root/home/othergit"
refused "a folder in another git repository" "lies in a git repository" "$root/home/othergit/Release"
refused "a folder that is a git repository itself" "lies in a git repository" "$root/home/othergit"
ln -s "$folder" "$root/home/link"
refused "a symbolic link" "is a symbolic link" "$root/home/link"
chmod 750 "$folder"
refused "a folder that others can open" "has the rights drwxr-x---" "$folder"
chmod 700 "$folder"
for file in app_id ad_ids.cfg upload-key.p12 upload-cert.sha256; do
  chmod 640 "$folder/$file"
  refused "$file that others can read" "$file in the private folder has the rights -rw-r-----" "$folder"
  chmod 600 "$folder/$file"
  mv "$folder/$file" "$root/aside"
  refused "no $file" "$file is missing or empty" "$folder"
  mv "$root/aside" "$folder/$file"
done
if [ -e "$root/bin/ls" ]; then
  play STUB_ACL="$folder" -- --channel internal
  check "a folder with an access list" 3 "has an access list"
  play STUB_ACL="$folder/app_id" -- --channel internal
  check "a file with an access list" 3 "app_id in the private folder has an access list"
fi

# The arguments, bash -x, another system.
for bad in "" "--channel nope" "--channel" "--channel internal --version 1.0" "--nonsense"; do
  read -r -a args <<<"$bad"
  play -- ${args[@]+"${args[@]}"}
  check "usage error: '$bad'" 2 "build-play: "
done
play SHELLOPTS=xtrace -- --channel internal
check "an exported xtrace is refused" 2 "not under bash -x"
rc=0
out="$(cd "$tree" && env -i "${environment[@]}" bash -x scripts/release/build-play.sh --channel internal 2>&1)" || rc=$?
check "bash -x is refused" 2 "not under bash -x"
if [ -e "$root/bin/uname" ]; then
  mv "$root/bin/uname" "$root/aside"
  play -- --channel internal
  check "a Linux host is refused" 2 "for the owner's Mac"
fi

assert "the stand-ins did write down arguments and environments" grep -Fq "FROM_SETUP=1" "$root/seen"
absent() { # FILE...: grep looked and found neither (1); 2 would be a grep that could not look
  local found=0
  grep -rFq -e "$pub" -e "$password" "$@" || found=$?
  [ "$found" = 1 ]
}
assert "no program was told an ID or the password" absent "$root/seen"
assert "the checkout holds none of them" absent "$tree"
for repository in "$tree" "$root/origin.git"; do git -C "$repository" cat-file --batch-all-objects --batch; done >"$root/objects"
assert "nor does a commit, here or at origin" absent "$root/objects"
assert "and the commits were really read" grep -aFq "gl_compatibility" "$root/objects"
finish
