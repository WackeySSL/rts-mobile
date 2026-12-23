"""TEMPORARY: the H rows of way_clump.gd to one markdown table (means)."""
import collections, json, re, sys
G = collections.defaultdict(list)
for line in sys.stdin:
    if line.startswith("H {"):
        r = json.loads(line[2:]); G[re.sub(r",?seed=\d+,?", "", r["arg"])].append(r)
m = lambda v: sum(v) / len(v) if v else 0
print("| hunt | n | target killed (n) | first hit on it, s | killed at, s (min-max) | hunters alive | foes alive (incl. target) |")
print("|" + " --- |" * 7)
for a in sorted(G):
    R = G[a]; K = [r["kill"] / 15 for r in R if r["kill"]]
    print("| %s | %d | %d | %.1f | %.1f (%.1f-%.1f) | %.1f | %.1f |" % (a, len(R), len(K), m([r["first"] / 15 for r in R if r["first"]]), m(K), min(K, default=0), max(K, default=0), m([r["alive"] for r in R]), m([r["foes"] for r in R])))
