"""The verdict of a mission bot run (plan row P718): reads the report JSON that
scripts/run-mission-bots.sh writes and prints a markdown table, one row per mission: runs, wins,
losses, stalls, the shortest and longest win (m:ss) and the par time. A run that is not a win
(a loss, a stall at the cap, or a mission with no bot) and a mission whose two implementations
disagree on a seed are listed under the table as problems.

Usage: python3 -I scripts/ci/mission-report.py REPORT.json [--out FILE.md]
Exit:  0 every run won and the implementations agree; 1 a problem (the table says which);
       2 the report is missing or malformed.
"""

import json
import sys


def clock(ticks, rate):
    seconds = ticks // rate
    return "%d:%02d" % (seconds // 60, seconds % 60)


def verdict(report):
    rate = report["tick_rate"]
    rows, problems, seen = {}, [], {}
    for run in report["runs"]:
        mission, end = run["mission"], run["end"]
        row = rows.setdefault(mission, {"runs": 0, "win": [], "loss": 0, "stall": 0, "par": run["par"]})
        row["runs"] += 1
        if end == "win":
            row["win"].append(run["ticks"])
        elif end in ("loss", "stall"):
            row[end] += 1
        if end != "win":
            where = "" if end == "no bot" else " on seed %d (%s, %s)" % (
                run["seed"], run["impl"], clock(run["ticks"], rate))
            problems.append("%s: %s%s" % (mission, end, where))
        if "seed" in run:
            outcome = (end, run["ticks"])
            first = seen.setdefault((mission, run["seed"]), outcome)
            if first != outcome:
                problems.append("%s: the implementations disagree on seed %d: %s against %s"
                                % (mission, run["seed"], first, outcome))
    lines = ["| Mission | Runs | Won | Lost | Stalls | Shortest win | Longest win | Par |",
             "| --- | --- | --- | --- | --- | --- | --- | --- |"]
    for mission, row in rows.items():
        wins = row["win"]
        short = clock(min(wins), rate) if wins else "-"
        long = clock(max(wins), rate) if wins else "-"
        par = clock(row["par"], rate) if row["par"] > 0 else "-"
        lines.append("| %s | %d | %d | %d | %d | %s | %s | %s |" % (
            mission, row["runs"], len(wins), row["loss"], row["stall"], short, long, par))
    lines.append("")
    lines.append("Commit `%s`, cap %s." % (report["commit"], clock(report["ticks"], rate)))
    lines.append("")
    if problems:
        lines.append("**Problems:**")
        lines.extend("- " + problem for problem in problems)
    else:
        lines.append("Every run won, and the implementations agree.")
    return "\n".join(lines) + "\n", 1 if problems else 0


def main(argv):
    out = None
    if len(argv) == 4 and argv[2] == "--out":
        out = argv[3]
    elif len(argv) != 2:
        print("usage: mission-report.py REPORT.json [--out FILE.md]", file=sys.stderr)
        return 2
    try:
        with open(argv[1], encoding="utf-8") as handle:
            text, code = verdict(json.load(handle))
    except (OSError, ValueError, KeyError, TypeError) as error:
        print("mission-report: cannot read %s: %r" % (argv[1], error), file=sys.stderr)
        return 2
    sys.stdout.write(text)
    if out:
        with open(out, "w", encoding="utf-8") as handle:
            handle.write(text)
    return code


if __name__ == "__main__":
    sys.exit(main(sys.argv))
