"""TEMPORARY: rows of way_clump.gd to one markdown table (means)."""
import collections, json, re, sys
G = collections.defaultdict(list)
for line in sys.stdin:
    if line.startswith("C {"):
        r = json.loads(line[2:]); G[re.sub(r",?seed=\d+,?", "", r["arg"])].append(r)
m = lambda v: sum(v) / len(v) if v else 0
print("| clump from | n | factory killed (n) | time to kill, s (min-max) | damage in 30 s | damage at the kill | fired in 30 s % | fired by the kill % | alive at the kill, of 30 | alive at 30 s | firing per 3 s window, first 10, % |")
print("|" + " --- |" * 11)
for a in sorted(G):
    R = G[a]; K = [r["kill"] / 15 for r in R if r["kill"]]
    print("| %s | %d | %d | %.1f (%.1f-%.1f) | %d | %d | %.0f | %.0f | %.1f | %.1f | %s |" % (a, len(R), len(K), m(K), min(K, default=0), max(K, default=0), m([r["dmg30"] for r in R if r["dmg30"]]), m([r["dmgkill"] for r in R]), m([r.get("fired30", 0) for r in R if "fired30" in r]), m([r["fired"] for r in R]), m([r["alive"] for r in R]), m([r.get("alive30", 0) for r in R]), " ".join("%.0f" % m([r["w%d" % w] for r in R if "w%d" % w in r]) for w in range(10))))
