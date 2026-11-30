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
ids() { # ids <name> <banner> <interstitial> <rewarded>
  printf '[units]\nbanner="%s"\ninterstitial="%s"\nrewarded="%s"\n' "$2" "$3" "$4" >"$tmp/$1"
}
P=ca-app-pub-0000000000000000
ids placeholder.cfg "$P/1111111111" "$P/2222222222" "$P/3333333333"
ids test_units.cfg ca-app-pub-3940256099942544/9214589741 ca-app-pub-3940256099942544/1033173712 ca-app-pub-3940256099942544/5224354917
ids test_publisher.cfg "$P/1111111111" ca-app-pub-3940256099942544/0000000000 "$P/3333333333"
ids malformed.cfg "$P/1111111111" "ca-app-pub-123/456" "$P/3333333333"
printf '[units]\nbanner="%s/1111111111"\n' "$P" >"$tmp/missing_keys.cfg"
args() { echo --ad-service "$tmp/$1" --ad-ids "$tmp/$2" --ad-ids-gd "$tmp/ad_ids.gd"; }

# The release path.
expect "play billing and placeholder units" 0 $(args play.gd placeholder.cfg)
grep -q "cleared for the Play release" "$tmp/out" || fail "cleared: no summary line"
expect "explicit release channel" 0 --channel release $(args play.gd placeholder.cfg)
expect "fake billing blocks" 1 $(args fake.gd placeholder.cfg)
named "fake billing" "BLOCKED AdService._make_billing never returns the Play Billing backend"
expect "an unguarded play billing blocks" 1 $(args unguarded.gd placeholder.cfg)
named "unguarded" "not under .if _is_admob_mode"
expect "fake before play blocks" 1 $(args fake_first.gd placeholder.cfg)
named "fake first" "FakeBilling before the Play Billing"
expect "Google's test units block" 1 $(args play.gd test_units.cfg)
named "test units" "banner is one of Google's test units"
named "test units" "rewarded is one of Google's test units"
if grep -q "3940256099942544" "$tmp/err"; then fail "an ID value was printed"; fi
expect "one test unit blocks" 1 $(args play.gd test_publisher.cfg)
named "test publisher" "interstitial is one of Google's test units"
expect "a malformed unit blocks" 1 $(args play.gd malformed.cfg)
named "malformed" "interstitial is missing or malformed"
expect "missing keys block" 1 $(args play.gd missing_keys.cfg)
named "missing keys" "rewarded is missing or malformed"
expect "no ad_ids.cfg blocks" 1 $(args play.gd absent.cfg)
named "no cfg" "write-ad-ids.sh did not run"
expect "both reasons are named" 1 $(args fake.gd test_units.cfg)
grep -q "4 reason" "$tmp/err" || fail "both: no count ($(cat "$tmp/err"))"
expect "no channel counts as release" 1 $(args fake.gd test_units.cfg)

# Internal testing and debug keep the stand-ins and pass.
expect "internal with the stand-ins" 0 --channel internal $(args fake.gd test_units.cfg)
expect "debug with the stand-ins" 0 --channel debug $(args fake.gd absent.cfg)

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
