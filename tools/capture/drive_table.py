"""TEMPORARY: the D rows of crush_drive.gd."""
import collections, json, re, statistics as st, sys
G = collections.defaultdict(list)
for l in sys.stdin:
    if l.startswith("D {"):
        r = json.loads(l[2:]); G[re.sub(r",?seed=\d+", "", r["arg"])].append(r)
print("| drive | n | crushed of 12, median (worst) | shot | seconds from first to last crush | seconds in all | vehicles lost | hp left % | credits lost: vehicles / squads |\n|" + " --- |" * 9)
m = lambda R, k: sum(r[k] for r in R) / len(R)
for a, R in G.items():
    k = [r["crushed"] for r in R]
    print("| %s | %d | %g (%d) | %.1f | %.1f | %.1f | %.2f | %.0f | %.0f / %.0f |" % (a, len(R), st.median(k), max(k), m(R, "shot"), sum(r["last"] - r["first"] for r in R) / len(R) / 15, m(R, "ticks") / 15, m(R, "lost"), m(R, "hp"), m(R, "cost_v"), m(R, "cost_s")))
