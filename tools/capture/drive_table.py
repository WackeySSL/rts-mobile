"""TEMPORARY: the D rows of crush_drive.gd."""
import collections, json, re, statistics, sys
G = collections.defaultdict(list)
for l in sys.stdin:
    if l.startswith("D {"):
        r = json.loads(l[2:]); G[re.sub(r",?seed=\d+", "", r["arg"])].append(r)
print("| drive | n | crushed of 12: median | worst | none in | vehicles all dead in |\n| --- | --- | --- | --- | --- | --- |")
for a in sorted(G):
    k = [r["kills"] for r in G[a]]
    print("| %s | %d | %g | %d | %d | %d |" % (a, len(k), statistics.median(k), max(k), k.count(0), sum(r["dead"] > 0 for r in G[a])))
