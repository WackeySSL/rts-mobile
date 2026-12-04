"""The verdict of the AI on generated maps (plan row P697): reads the report JSON that
scripts/run-ai-generated.sh writes and prints a markdown table, one row per landscape type and
size (and the `authored` control): matches, maps refused, matches that passed the rules by the
bar, the median and the latest tick a match met every rule (information: when the bar would be
met) and how many never did, matches that ended (information only), and the AI's stall answers
(attacks and scouts, both players). Each match's broken rules
(`problems`, worked out by tests/ai/support/generated_ai_rules.gd) are listed under the table.
A refused map is no AI failure; a type with any refused map at size 56 is (the generator promises
no fallback there).

Usage: python3 -I scripts/ci/ai-generated-report.py REPORT.json [--out FILE.md]
Exit:  0 every played match passed and size 56 refused nothing; 1 a problem (listed);
       2 the report is missing or malformed.
"""

import json
import sys

STRICT_SIZE = 56
# tests/ai/support/generated_ai_rules.gd's BAR_TICK: 7500 since the authored control (run 47206361945:
# median 6180-6390, latest 6375-6585), lead 2026-12-03.
BAR_TICK = 7500


def verdict(report):
    rows, problems = {}, []
    for match in report["matches"]:
        key = (match["type"], match["size"])
        row = rows.setdefault(key, {"matches": 0, "refused": 0, "passed": 0, "ended": 0,
                                    "stall_attacks": 0, "stall_scouts": 0, "pass": [], "never": 0})
        row["matches"] += 1
        if match["refused"]:
            row["refused"] += 1
            continue
        if not match["problems"]:
            row["passed"] += 1
        if match["pass_tick"] >= 0:
            row["pass"].append(match["pass_tick"])
        else:
            row["never"] += 1
        if match.get("end") in ("victory", "draw"):
            row["ended"] += 1
        for player in match["players"]:
            row["stall_attacks"] += player["stall_attacks"]
            row["stall_scouts"] += player["stall_scouts"]
        for problem in match["problems"]:
            problems.append("%s %d seed %d: %s" % (match["type"], match["size"], match["seed"], problem))
    for (kind, size), row in rows.items():
        if size == STRICT_SIZE and row["refused"]:
            problems.append("%s %d: %d maps refused (the generator promises none at size %d)"
                            % (kind, size, row["refused"], STRICT_SIZE))
    lines = ["| Type | Size | Matches | Refused | Passed | Pass tick median | Pass tick latest | Never"
             " | Ended | Stall attacks | Stall scouts |",
             "| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |"]
    for (kind, size), row in sorted(rows.items()):
        ticks = sorted(row["pass"])
        median = str(ticks[len(ticks) // 2]) if ticks else "-"
        latest = str(ticks[-1]) if ticks else "-"
        lines.append("| %s | %d | %d | %d | %d | %s | %s | %d | %d | %d | %d |" % (
            kind, size, row["matches"], row["refused"], row["passed"], median, latest,
            row["never"], row["ended"], row["stall_attacks"], row["stall_scouts"]))
    lines.extend(trip_table(report))
    lines.append("")
    lines.append("Commit `%s`, %s sim, %d ticks a match (Normal against Normal); the rules are"
                 " judged at tick %d." % (report["commit"], report["impl"], report["ticks"], BAR_TICK))
    lines.append("")
    if problems:
        lines.append("**Problems:**")
        lines.extend("- " + problem for problem in problems)
    else:
        lines.append("Every played match passed: both sides expanded, sent a wave and met.")
    return "\n".join(lines) + "\n", 1 if problems else 0


def spread(values):
    """Median and range of `values` as "median (min-max)", or "-" when empty."""
    if not values:
        return "-"
    values = sorted(values)
    return "%s (%s-%s)" % (values[len(values) // 2], values[0], values[-1])


def trip_table(report):
    """P697c (a), information only: per type and size, each player's first refinery trip (dock
    to the nearest own ore cell, straight in tiles and walked in tiles), how many docks face away
    from that cell, and the credits harvested by tick 4500. Empty when no match carries them."""
    rows = {}
    for match in report["matches"]:
        if match["refused"]:
            continue
        for player in match["players"]:
            if "trip_tenths" not in player:
                continue
            row = rows.setdefault((match["type"], match["size"]),
                                  {"straight": [], "route": [], "away": 0, "sides": 0, "harvest": []})
            if player["trip_tenths"] >= 0:
                row["straight"].append(player["trip_tenths"] / 10.0)
                row["sides"] += 1
                row["away"] += 1 if player["dock_away"] == 1 else 0
            if player["trip_route"] >= 0:
                row["route"].append(player["trip_route"] / 10.0)
            if player["harvested_4500"] >= 0:
                row["harvest"].append(player["harvested_4500"])
    if not rows:
        return []
    lines = ["", "| Type | Size | Dock to ore (tiles) | Walk (tiles) | Docks facing away | Harvested by"
             " t4500 |", "| --- | --- | --- | --- | --- | --- |"]
    for (kind, size), row in sorted(rows.items()):
        lines.append("| %s | %d | %s | %s | %d of %d | %s |" % (
            kind, size, spread(row["straight"]), spread(row["route"]), row["away"], row["sides"],
            spread(row["harvest"])))
    return lines


def main(argv):
    out = None
    if len(argv) == 4 and argv[2] == "--out":
        out = argv[3]
    elif len(argv) != 2:
        print("usage: ai-generated-report.py REPORT.json [--out FILE.md]", file=sys.stderr)
        return 2
    try:
        with open(argv[1], encoding="utf-8") as handle:
            text, code = verdict(json.load(handle))
    except (OSError, ValueError, KeyError, TypeError) as error:
        print("ai-generated-report: cannot read %s: %r" % (argv[1], error), file=sys.stderr)
        return 2
    sys.stdout.write(text)
    if out:
        with open(out, "w", encoding="utf-8") as handle:
            handle.write(text)
    return code


if __name__ == "__main__":
    sys.exit(main(sys.argv))
