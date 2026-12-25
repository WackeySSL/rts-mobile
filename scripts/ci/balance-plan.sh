#!/usr/bin/env bash
# The shard table of the balance run (P190, ADR 0031 sections 5 and 6): prints the matrix of
# .github/workflows/balance.yml's `shards` job, or the names of the sets that its `summarise` job
# merges, for the suite in SUITE. tests/project/test_ci_balance_workflow.gd runs this script and pins the table.
# Usage: bash scripts/ci/balance-plan.sh matrix|sets
# Env:   SUITE   balance (default), gate, maps, generated or custom
#        custom only: LEVELS (default normal,normal), SCENARIOS (default cross), MATCHES (default 20),
#        SEED_START (default 1), MAP (kestrel, heron, curlew or all; default kestrel)
#        custom and generated only: TICKS, the cap per match (1 to 54000; default 18000)
# Output: matrix  one line of JSON, {"include":[{set, levels, scenarios, map, seed_start, matches, ticks,
#                 name}, ...]}; ticks is the cap per match, 18000 (20 minutes) in every suite;
#                 a generated row also has landscape and size, and map "" (run-sim-smoke.sh refuses both)
#         sets    the set names, space separated; a set's shard reports are build/balance/<set>-*.json
# Sets:  maps (P554) runs the two later maps, one set each: heron-fords (Heron Fords, map_2) and
#        curlew-crags (Curlew Crags, map_3), Normal against Normal on `cross`, seeds 1-50 (the first
#        seeds of the balance sets, none from 1000 up). The report's median length is per map.
#        generated (P696) is the seed sweep on generated maps: one set per landscape type and size
#        (gen-<type>-<size>: kestrel, heron, curlew x 48, 56, 64), Normal against Normal on `cross`,
#        seeds 1-20, which are map seeds 1-10 each from both seats (run-sim-smoke.sh --landscape). 180
#        matches, dispatch only.
#        Every suite plays 18000 ticks (Michael, 2026-12-22, row 263; the generated one since row 252). The
#        summary still counts the matches that ended by 15:00, for a comparison with the older 13500-tick runs.
#        balance runs the five sets of the table below. gate runs the held-out set, seeds 1001-1100. custom
#        plays one set in shards of at most 25 matches and refuses a seed range that reaches 1000-1100 (1000
#        bounds the balance sets and the gate plays 1001-1100, which stay unplayed, section 6; the rerun's
#        1101-1200 is allowed) or whose last seed has more than 9 digits (run-sim-smoke.sh's limit).
# Exit:  0 ok; 2 bad argument or a value that is not valid
# Bash 3.2 compatible.
set -euo pipefail

usage() {
  echo "usage: bash scripts/ci/balance-plan.sh matrix|sets" >&2
}

mode="${1:-}"
if [ $# -ne 1 ] || { [ "$mode" != "matrix" ] && [ "$mode" != "sets" ]; }; then
  usage
  exit 2
fi

suite="${SUITE:-balance}"
rows=()
sets=()
# The cap per match, 20 minutes: `GATE_TICKS` of tests/smoke/balance_checks.gd, which the gate insists on.
CAP_DEFAULT=18000
cap="$CAP_DEFAULT"

# add SET LEVELS SCENARIOS SEED_START MATCHES [MAP]: one shard; its report is <SET>-<A>-<B>-<SEED_START>.json.
# MAP is kestrel unless given.
add() {
  rows+=("{\"set\":\"$1\",\"levels\":\"$2\",\"scenarios\":\"$3\",\"map\":\"${6:-kestrel}\",\"seed_start\":$4,\"matches\":$5,\"ticks\":$cap,\"name\":\"$1-${2/,/-}-$4\"}")
}

# addgen SET LANDSCAPE SIZE SEED_START MATCHES: one shard of a generated set (P696).
addgen() {
  rows+=("{\"set\":\"$1\",\"levels\":\"normal,normal\",\"scenarios\":\"cross\",\"map\":\"\",\"landscape\":\"$2\",\"size\":$3,\"seed_start\":$4,\"matches\":$5,\"ticks\":$cap,\"name\":\"$1-normal-normal-$4\"}")
}

bad() {
  echo "balance-plan: $1" >&2
  exit 2
}

# TICKS: a custom or generated run's cap; the other suites always play the default, the gate's cap.
cap_of() {
  local ticks="${TICKS:-$CAP_DEFAULT}"
  [[ "$ticks" =~ ^[1-9][0-9]{0,4}$ ]] && [ "$ticks" -le 54000 ] || bad "TICKS must be 1 to 54000"
  cap="$ticks"
}

case "$suite" in
  balance)
    sets=(tuning ladder-easy ladder-hard fossil-mirror renew-mirror baseline)
    for s in 1 26 51 76; do add tuning normal,normal cross "$s" 25; done
    add ladder-easy easy,normal cross 1 10
    add ladder-easy normal,easy cross 1 10
    add ladder-hard hard,normal cross 1 10
    add ladder-hard normal,hard cross 1 10
    add fossil-mirror normal,normal fossil-mirror 1 20
    add renew-mirror normal,normal renew-mirror 1 20
    add baseline easy,dummy cross 1 5
    add baseline dummy,easy cross 1 5
    ;;
  gate)
    sets=(gate)
    for s in 1001 1026 1051 1076; do add gate normal,normal cross "$s" 25; done
    ;;
  maps)
    sets=(kestrel-flats heron-fords curlew-crags highland)
    for s in 2401 2426 2451 2476 2501 2526 2551 2576; do
      add kestrel-flats normal,normal cross "$s" 25 kestrel
      add heron-fords normal,normal cross "$s" 25 heron
      add curlew-crags normal,normal cross "$s" 25 curlew
      add highland normal,normal cross "$s" 25 highland
    done
    ;;
  generated)
    cap_of
    for landscape in kestrel heron curlew; do
      for size in 48 56 64; do
        sets+=("gen-$landscape-$size")
        addgen "gen-$landscape-$size" "$landscape" "$size" 1 20
      done
    done
    ;;
  custom)
    sets=(custom)
    levels="${LEVELS:-normal,normal}"
    scenarios="${SCENARIOS:-cross}"
    matches="${MATCHES:-20}"
    seed_start="${SEED_START:-1}"
    map="${MAP:-kestrel}"
    cap_of
    [[ "$levels" =~ ^(easy|normal|hard|dummy),(easy|normal|hard|dummy)$ ]] ||
      bad "LEVELS must be two of easy, normal, hard, dummy, like normal,hard"
    case "$scenarios" in
      cross | derrick | lumen | fossil-mirror | renew-mirror) ;;
      *) bad "SCENARIOS must be cross, derrick, lumen, fossil-mirror or renew-mirror" ;;
    esac
    case "$map" in
      kestrel | heron | curlew | all) ;;
      *) bad "MAP must be kestrel, heron, curlew or all" ;;
    esac
    [[ "$matches" =~ ^[1-9][0-9]{0,2}$ ]] && [ "$matches" -le 200 ] ||
      bad "MATCHES must be 1 to 200"
    [[ "$seed_start" =~ ^[1-9][0-9]{0,8}$ ]] || bad "SEED_START must be a positive integer of at most 9 digits"
    last=$((seed_start + matches - 1))
    if [ "$seed_start" -le 1100 ] && [ "$last" -ge 1000 ]; then
      bad "seeds $seed_start-$last reach 1000-1100 (the gate plays 1001-1100); a custom run never plays them"
    fi
    [ "$last" -le 999999999 ] || bad "seeds $seed_start-$last pass 9 digits, which run-sim-smoke.sh refuses"
    left="$matches"
    seed="$seed_start"
    while [ "$left" -gt 0 ]; do
      n=25
      [ "$left" -ge "$n" ] || n="$left"
      add custom "$levels" "$scenarios" "$seed" "$n" "$map"
      seed=$((seed + n))
      left=$((left - n))
    done
    ;;
  *) bad "SUITE must be balance, gate, maps, generated or custom" ;;
esac

if [ "$mode" = "sets" ]; then
  echo "${sets[*]}"
else
  joined="$(printf '%s,' "${rows[@]}")"
  echo "{\"include\":[${joined%,}]}"
fi
