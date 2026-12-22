"""TEMPORARY: rows of easy_human.gd to one markdown table (mean per match)."""
import collections, json, re, sys
G = collections.defaultdict(list)
for line in sys.stdin:
    if line.startswith("E {"):
        r = json.loads(line[2:]); G[re.sub(r",seed=\d+", "", r["arg"])].append(r)
def m(rs, k, ok=lambda v: True):
    v = [r[k] for r in rs if ok(r[k])]
    return sum(v) / len(v) if v else -1
def t(x): return "-" if x < 0 else "%d:%02d" % (x / 900, x / 15 % 60)
print("| player, Easy | won/lost of n | win time (min-max) | built me/Easy (max) | lost me/Easy | bld lost me/Easy | harvested me/Easy | 12:00 bank/army/built/bld | attacked at: bank/built | bank end | peak army | wave 1, waves | base of 7 at (matches) | tanker deaths/bought back, matches ended without one, mean end drought |")
print("|" + " --- |" * 14)
for a in sorted(G):
    R = G[a]; W = [r["tick"] for r in R if r["winner"] == 1]
    print("| %s | %d/%d of %d | %s (%s-%s) | %d / %d (%d) | %d / %d | %.1f / %.1f | %d / %d | %d / %d / %d / %.1f | %s: %d / %d | %d | %d | %s, %.1f | %s (%d) | %.1f / %.1f, %d, %s |" % (
        a, len(W), sum(r["winner"] == 2 for r in R), len(R), t(sum(W) / len(W) if W else -1), t(min(W, default=-1)), t(max(W, default=-1)),
        m(R, "me_built"), m(R, "easy_built"), max(r["easy_built"] for r in R), m(R, "me_lost_units"), m(R, "easy_lost_units"), m(R, "me_lost_buildings"), m(R, "easy_lost_buildings"),
        m(R, "me_harvested"), m(R, "easy_harvested"), m(R, "bank12", lambda v: v >= 0), m(R, "army12", lambda v: v >= 0), m(R, "built12", lambda v: v >= 0), m(R, "bld12", lambda v: v >= 0),
        t(m(R, "hit", lambda v: v > 0)), m(R, "bankhit", lambda v: v >= 0), m(R, "builthit", lambda v: v >= 0), m(R, "bankend"), m(R, "peak"), t(m(R, "wave1", lambda v: v > 0)), m(R, "waves"), t(m(R, "full", lambda v: v > 0)), sum(r["full"] > 0 for r in R), m(R, "deaths"), m(R, "back"), sum(r["stuck"] > 0 for r in R), t(m(R, "stuck", lambda v: v > 0))))
