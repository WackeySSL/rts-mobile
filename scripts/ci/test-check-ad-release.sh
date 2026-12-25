#!/usr/bin/env bash
# Offline test of scripts/ci/check-ad-release.sh (plan row ADS1): a release with the Play billing and
# placeholder real-looking units passes; the fake billing, a missing or malformed ad_ids.cfg and
# Google's test units each block and are named; the internal and debug channels pass with exactly
# those stand-ins; usage errors are exit 2; the real tree is readable (0 or 1). Only clearly fake IDs.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."

CHECK="bash scripts/ci/check-ad-release.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
fail() { echo "test-check-ad-release: FAIL $*" >&2; exit 1; }

# expect <label> <exit code> <args...>: runs the check, keeps stdout and stderr in $tmp.
expect() {
  local label="$1" want="$2" got=0
  shift 2
  $CHECK "$@" >"$tmp/out" 2>"$tmp/err" || got=$?
  [ "$got" -eq "$want" ] || fail "$label: exit $got, want $want ($(cat "$tmp/err"))"
}
named() { grep -q "$2" "$tmp/err" || fail "$1: '$2' not reported ($(cat "$tmp/err"))"; }

# Fixture sources. The AdIds fixture holds the three test constants the check reads.
cat >"$tmp/ad_ids.gd" <<'EOF'
const TEST_BANNER: String = "ca-app-pub-3940256099942544/9214589741"
const TEST_INTERSTITIAL: String = "ca-app-pub-3940256099942544/1033173712"
const TEST_REWARDED: String = "ca-app-pub-3940256099942544/5224354917"
EOF
service() { # service <name> <body of _make_billing>
  printf 'extends Node\n\nstatic func _is_admob_mode() -> bool:\n\treturn true\n\n\nstatic func _make_billing() -> BillingBackend:\n%s\n\n\nfunc _init() -> void:\n\tpass\n' "$2" >"$tmp/$1"
}
service fake.gd $'\treturn FakeBilling.new()'
service play.gd $'\tif _is_admob_mode():\n\t\treturn PlayBillingBackend.new()\n\treturn FakeBilling.new()'
service unguarded.gd $'\treturn PlayBillingBackend.new()'
service fake_first.gd $'\tif _is_admob_mode():\n\t\treturn FakeBilling.new()\n\tif _is_admob_mode():\n\t\treturn PlayBillingBackend.new()\n\treturn FakeBilling.new()'
service not_admob.gd $'\tif not _is_admob_mode():\n\t\treturn PlayBillingBackend.new()\n\treturn FakeBilling.new()'
service equals.gd $'\tif true == _is_admob_mode():\n\t\treturn PlayBillingBackend.new()\n\treturn FakeBilling.new()'
service or_false.gd $'\tif false or _is_admob_mode():\n\t\treturn PlayBillingBackend.new()\n\treturn FakeBilling.new()'
service ternary.gd $'\tif _is_admob_mode():\n\t\treturn PlayBillingBackend.new() if false else FakeBilling.new()\n\treturn FakeBilling.new()'
ids() { # ids <name> <banner> <interstitial> <rewarded>
  printf '[units]\nbanner="%s"\ninterstitial="%s"\nrewarded="%s"\n' "$2" "$3" "$4" >"$tmp/$1"
}
P=ca-app-pub-0000000000000000
ids placeholder.cfg "$P/1111111111" "$P/2222222222" "$P/3333333333"
ids test_units.cfg ca-app-pub-3940256099942544/9214589741 ca-app-pub-3940256099942544/1033173712 ca-app-pub-3940256099942544/5224354917
ids test_publisher.cfg "$P/1111111111" ca-app-pub-3940256099942544/0000000000 "$P/3333333333"
ids malformed.cfg "$P/1111111111" "ca-app-pub-123/456" "$P/3333333333"
printf '[units]\nbanner="%s/1111111111"\n' "$P" >"$tmp/missing_keys.cfg"
# Config files Godot's ConfigFile would not read as written.
printf '[units]\nbanner=%s/1111111111\ninterstitial="%s/2222222222"\nrewarded="%s/3333333333"\n' "$P" "$P" "$P" >"$tmp/unquoted.cfg"
printf '[units]\nbanner="%s/1111111111"\nbanner="%s/4444444444"\ninterstitial="%s/2222222222"\nrewarded="%s/3333333333"\n' "$P" "$P" "$P" "$P" >"$tmp/duplicate.cfg"
printf '[Units]\nbanner="%s/1111111111"\ninterstitial="%s/2222222222"\nrewarded="%s/3333333333"\n' "$P" "$P" "$P" >"$tmp/wrong_case.cfg"
printf '[units]\nbanner="%s/1111111111"\ninterstitial="%s/2222222222"\nrewarded="%s/3333333333"\nthis is garbage\n' "$P" "$P" "$P" >"$tmp/garbage.cfg"
printf '; written by the workflow\n[units] ; the ids\nbanner = "%s/1111111111" ; note\ninterstitial="%s/2222222222"\nrewarded="%s/3333333333"\n' "$P" "$P" "$P" >"$tmp/comments.cfg"
mkdir "$tmp/a dir"
cp "$tmp/placeholder.cfg" "$tmp/a dir/ad ids.cfg"
printf 'const TEST_BANNER := "x"\nconst TEST_INTERSTITIAL := "y"\nconst TEST_REWARDED := "z"\n' >"$tmp/ad_ids_inferred.gd"
args() { ARGS=(--ad-service "$tmp/$1" --ad-ids "$tmp/$2" --ad-ids-gd "$tmp/ad_ids.gd" --policy "$tmp/policy.md"); }
printf '# Privacy policy\nGoogle Play Billing. Write to us.\n' >"$tmp/policy.md"
printf 'Google Play Billing. [CONTACT EMAIL TO BE ADDED]\n' >"$tmp/policy_blank.md"
printf 'Write to us.\n' >"$tmp/policy_no_billing.md"

# The release path.
args play.gd placeholder.cfg; expect "play billing and placeholder units" 0 "${ARGS[@]}"
grep -q "cleared for the Play release" "$tmp/out" || fail "cleared: no summary line"
args play.gd placeholder.cfg; expect "explicit release channel" 0 --channel release "${ARGS[@]}"
args fake.gd placeholder.cfg; expect "fake billing blocks" 1 "${ARGS[@]}"
named "fake billing" "BLOCKED AdService._make_billing never returns the Play Billing backend"
args unguarded.gd placeholder.cfg; expect "an unguarded play billing blocks" 1 "${ARGS[@]}"
named "unguarded" "does not read exactly"
args fake_first.gd placeholder.cfg; expect "fake before play blocks" 1 "${ARGS[@]}"
named "fake first" "FakeBilling before the Play Billing"
args play.gd test_units.cfg; expect "Google's test units block" 1 "${ARGS[@]}"
named "test units" "banner is one of Google's test units"
named "test units" "rewarded is one of Google's test units"
if grep -q "3940256099942544" "$tmp/err"; then fail "an ID value was printed"; fi
args play.gd test_publisher.cfg; expect "one test unit blocks" 1 "${ARGS[@]}"
named "test publisher" "interstitial is one of Google's test units"
args play.gd malformed.cfg; expect "a malformed unit blocks" 1 "${ARGS[@]}"
named "malformed" "interstitial is missing or malformed"
args play.gd missing_keys.cfg; expect "missing keys block" 1 "${ARGS[@]}"
named "missing keys" "rewarded is missing or malformed"
args play.gd absent.cfg; expect "no ad_ids.cfg blocks" 1 "${ARGS[@]}"
named "no cfg" "the release build writes it: scripts/release/build-play.sh"
args fake.gd test_units.cfg; expect "both reasons are named" 1 --channel release "${ARGS[@]}"
grep -q "4 reason" "$tmp/err" || fail "both: no count ($(cat "$tmp/err"))"
args fake.gd test_units.cfg; expect "no channel counts as release" 1 "${ARGS[@]}"

for fixture in not_admob equals or_false ternary; do
  args "$fixture.gd" placeholder.cfg; expect "$fixture condition blocks" 1 "${ARGS[@]}"
  named "$fixture" "does not read exactly"
done
for fixture in unquoted duplicate wrong_case garbage; do
  args play.gd "$fixture.cfg"; expect "$fixture config blocks" 1 "${ARGS[@]}"
  case "$fixture" in
    duplicate) named "duplicate" "duplicate key banner" ;;
    garbage) named "garbage" "line 5 is not a comment" ;;
    unquoted) named "unquoted" "line 2 is not a comment" ;;
  esac
done
args play.gd comments.cfg; expect "comments and spacing on valid lines clear" 0 "${ARGS[@]}"
expect "a path with spaces" 0 --ad-service "$tmp/play.gd" --ad-ids "$tmp/a dir/ad ids.cfg" --ad-ids-gd "$tmp/ad_ids.gd" --policy "$tmp/policy.md"
expect "TEST constants refactored to :=" 2 --ad-service "$tmp/play.gd" --ad-ids "$tmp/placeholder.cfg" --ad-ids-gd "$tmp/ad_ids_inferred.gd"
grep -q "found 0 TEST_" "$tmp/err" || fail "refactored constants: not reported ($(cat "$tmp/err"))"

# The privacy policy (row 285); the last --policy counts.
args play.gd placeholder.cfg; expect "a policy with a blank blocks" 1 "${ARGS[@]}" --policy "$tmp/policy_blank.md"
named "policy blank" "still holds a blank"
args play.gd placeholder.cfg; expect "a policy without the billing blocks" 1 "${ARGS[@]}" --policy "$tmp/policy_no_billing.md"
named "policy billing" "does not name Google Play Billing"
args play.gd placeholder.cfg; expect "no policy blocks" 1 "${ARGS[@]}" --policy "$tmp/absent.md"
named "no policy" "policy is missing"

# Internal testing and debug keep the stand-ins and pass.
args fake.gd test_units.cfg; expect "internal with the stand-ins" 0 --channel internal "${ARGS[@]}"
args fake.gd absent.cfg; expect "debug with the stand-ins" 0 --channel debug "${ARGS[@]}"

# Usage and inputs.
expect "unknown channel" 2 --channel beta
expect "unknown argument" 2 --release
expect "--channel without a value" 2 --channel
expect "no AdService" 2 --ad-service "$tmp/absent.gd"
expect "no AdIds" 2 --ad-ids-gd "$tmp/absent.gd"
printf 'extends Node\n' >"$tmp/no_billing.gd"
expect "no _make_billing" 2 --ad-service "$tmp/no_billing.gd" --ad-ids "$tmp/placeholder.cfg"

# The real tree: readable (0 or 1) on the release channel, and the internal channel passes.
got=0
$CHECK >/dev/null 2>"$tmp/err" || got=$?
[ "$got" -eq 0 ] || [ "$got" -eq 1 ] || fail "the real tree: exit $got ($(cat "$tmp/err"))"
expect "the real tree, internal" 0 --channel internal

echo "test-check-ad-release: all cases pass"
