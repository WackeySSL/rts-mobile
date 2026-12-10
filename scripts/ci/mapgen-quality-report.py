"""The report of the generator's quality sweep (plan row P696 part b): reads the JSON that
scripts/run-mapgen-quality.sh writes and prints a markdown table per landscape type, one row per
size: maps, fallback maps (the generator's fallback recipe), maps with MapCheck problems, maps
that are not symmetric, kit fallbacks (total, and maps with more than 0, split into ground edges,
ramps and props), the outline misses, the largest cell visits against the preset's budget, and
the most re-rolls. It REPORTS the counts only: there is no 0-gate on fallbacks yet.

Usage: python3 -I scripts/ci/mapgen-quality-report.py REPORT.json [--out FILE.md]
Exit:  0 every map valid and symmetric; 1 an invalid or asymmetric map (listed under the table);
       2 the report is missing or malformed.
"""

import json
import sys

PARTS = ("ground", "ramps", "props")
HEADER = ("size | maps | fallback maps | problems | asymmetric | kit fallbacks (maps >0) | ground | ramps "
          "| props | outline misses | max visits / budget | re-rolls max")


def verdict(report):
    rows, problems = {}, []
    for m in report["maps"]:
        row = rows.setdefault((m["type"], m["size"]), {
            "maps": 0, "fallback": 0, "problems": 0, "asymmetric": 0, "total": 0, "with": 0,
            "parts": dict.fromkeys(PARTS, 0), "misses": 0, "visits": 0, "budget": 0, "rerolls": 0})
        row["maps"] += 1
        row["fallback"] += int(m["fallback"])
        row["misses"] += m["outline_misses"]
        row["visits"] = max(row["visits"], m["visits"])
        row["budget"] = max(row["budget"], m["budget"])
        row["rerolls"] = max(row["rerolls"], m["rerolls"])
        label = "%s %d seed %d" % (m["type"], m["size"], m["seed"])
        if m["problems"] or not m["ok"]:
            row["problems"] += 1
            problems.append("%s: invalid: %s" % (label, (m["problems"] or ["not ok"])[0]))
            continue
        if not m["symmetric"]:
            row["asymmetric"] += 1
            problems.append("%s: not symmetric" % label)
        kit = sum(m["kit"][part] for part in PARTS)
        row["total"] += kit
        row["with"] += int(kit > 0)
        for part in PARTS:
            row["parts"][part] += m["kit"][part]
    return rows, problems


def render(report, rows, problems):
    out = ["MapGen version %d, %d maps." % (report["version"], len(report["maps"])), ""]
    for kind in sorted({k for k, _ in rows}):
        out += ["#### %s" % kind, "", "| " + HEADER.replace(" | ", " | ") + " |",
                "|" + "---|" * (len(HEADER.split(" | "))), ]
        for (k, size), r in sorted(rows.items()):
            if k != kind:
                continue
            out.append("| %d | %d | %d | %d | %d | %d (%d) | %d | %d | %d | %d | %d / %d | %d |" % (
                size, r["maps"], r["fallback"], r["problems"], r["asymmetric"], r["total"], r["with"],
                r["parts"]["ground"], r["parts"]["ramps"], r["parts"]["props"], r["misses"],
                r["visits"], r["budget"], r["rerolls"]))
        out.append("")
    if problems:
        out += ["#### Problems", ""] + ["- " + p for p in problems[:50]]
        if len(problems) > 50:
            out.append("- ... and %d more" % (len(problems) - 50))
        out.append("")
    return "\n".join(out) + "\n"


def main(argv):
    args = argv[1:]
    out = None
    if "--out" in args:
        at = args.index("--out")
        out = args[at + 1] if at + 1 < len(args) else None
        args = args[:at] + args[at + 2:]
    if len(args) != 1 or (out is None and "--out" in argv):
        sys.stderr.write(__doc__)
        return 2
    try:
        with open(args[0], encoding="utf-8") as handle:
            report = json.load(handle)
        rows, problems = verdict(report)
    except (OSError, ValueError, KeyError, TypeError) as error:
        sys.stderr.write("mapgen-quality-report: cannot read %s: %s\n" % (args[0], error))
        return 2
    text = render(report, rows, problems)
    sys.stdout.write(text)
    if out:
        with open(out, "w", encoding="utf-8") as handle:
            handle.write(text)
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
