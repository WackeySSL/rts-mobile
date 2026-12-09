"""The verdict of the AI on generated maps (plan row P697): reads the report JSON that
scripts/run-ai-generated.sh writes and prints a markdown table, one row per landscape type and
size (and the `authored` control): matches, maps refused, matches that passed the rules by the
bar, the median and the latest tick a match met every rule (information: when the bar would be
met) and how many never did, matches that ended (information only), the AI's stall answers
(attacks and scouts, both players) and the dock walk (P697g-0, information only): the median over
the row's sides of each side's `dock_walk`, the ground walk from its refineries' unload points to
their nearest ore at the bar (10 a tile; sides with none, -1, are left out; "-" when no side has
one). Each match's broken rules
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
# Its WAVE_BAR_GENERATED: a generated map's first wave is judged at the all-in (row 93, Michael
# 2026-12-09, option 1), and its first kill by the match end (the lead, the same day); the authored
# control keeps BAR_TICK for both.
WAVE_BAR_GENERATED = 8115


def verdict(report):
    rows, problems = {}, []
    for match in report["matches"]:
        key = (match["type"], match["size"])
        row = rows.setdefault(key, {"matches": 0, "refused": 0, "passed": 0, "ended": 0,
                                    "stall_attacks": 0, "stall_scouts": 0, "pass": [], "never": 0,
                                    "walks": []})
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
            if player.get("dock_walk", -1) >= 0:
                row["walks"].append(player["dock_walk"])
        for problem in match["problems"]:
            problems.append("%s %d seed %d: %s" % (match["type"], match["size"], match["seed"], problem))
    for (kind, size), row in rows.items():
        if size == STRICT_SIZE and row["refused"]:
            problems.append("%s %d: %d maps refused (the generator promises none at size %d)"
                            % (kind, size, row["refused"], STRICT_SIZE))
    lines = ["| Type | Size | Matches | Refused | Passed | Pass tick median | Pass tick latest | Never"
             " | Ended | Stall attacks | Stall scouts | Dock walk |",
             "| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |"]
    for (kind, size), row in sorted(rows.items()):
        ticks = sorted(row["pass"])
        median = str(ticks[len(ticks) // 2]) if ticks else "-"
        latest = str(ticks[-1]) if ticks else "-"
        walks = sorted(row["walks"])
        walk = str(walks[(len(walks) - 1) // 2]) if walks else "-"
        lines.append("| %s | %d | %d | %d | %d | %s | %s | %d | %d | %d | %d | %s |" % (
            kind, size, row["matches"], row["refused"], row["passed"], median, latest,
            row["never"], row["ended"], row["stall_attacks"], row["stall_scouts"], walk))
    lines.append("")
    lines.append("Commit `%s`, %s sim, %d ticks a match (Normal against Normal); the rules are"
                 " judged at tick %d, a generated map's first wave at tick %d (the all-in) and its"
                 " first kill by the match end." % (report["commit"], report["impl"], report["ticks"],
                                                    BAR_TICK, WAVE_BAR_GENERATED))
    lines.append("")
    if problems:
        lines.append("**Problems:**")
        lines.extend("- " + problem for problem in problems)
    else:
        lines.append("Every played match passed: both sides expanded, sent a wave and met.")
    return "\n".join(lines) + "\n", 1 if problems else 0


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
