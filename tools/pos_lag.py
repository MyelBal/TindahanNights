"""POS analysis: the host's own player path (truth) vs the joiner's drawing of it.
usage: poslag.py host.log join.log host_player_name"""
import sys, bisect
def load(path, who):
    out = []
    for line in open(path, encoding="utf-8", errors="ignore"):
        if line.startswith("POS "):
            p = line.split()
            if p[2] == who:
                out.append((int(p[1]), float(p[3]), float(p[4]), float(p[5]), float(p[6])))
    return out
host = load(sys.argv[1], "1"); join = load(sys.argv[2], "1")
ht = [h[0] for h in host]
# updates seen on the joiner: net_pos changes per second
changes = sum(1 for a, b in zip(join, join[1:]) if (a[3], a[4]) != (b[3], b[4]))
span = (join[-1][0] - join[0][0]) / 1000.0
lags, errs, jerks = [], [], []
for i, (t, x, z, nx, nz) in enumerate(join):
    # the host time when the host was nearest this drawn point, within the last 1.5 s
    lo = bisect.bisect_left(ht, t - 1500); hi = bisect.bisect_right(ht, t)
    best = None
    for k in range(lo, hi):
        d = (host[k][1] - x) ** 2 + (host[k][2] - z) ** 2
        if best is None or d < best[0]:
            best = (d, host[k][0])
    if best and best[0] < 0.01:
        lags.append(t - best[1])
    k = bisect.bisect_right(ht, t) - 1
    if k >= 0:
        errs.append(((host[k][1] - x) ** 2 + (host[k][2] - z) ** 2) ** 0.5)
    if 0 < i < len(join) - 1:
        ax, az = x - join[i-1][1], z - join[i-1][2]
        bx, bz = join[i+1][1] - x, join[i+1][2] - z
        jerks.append(((bx - ax) ** 2 + (bz - az) ** 2) ** 0.5)
def pct(a, q):
    a = sorted(a); return a[int(len(a) * q)] if a else -1
print("net_pos updates/s %.1f | lag ms median %d p90 %d | distance behind m median %.2f p90 %.2f | jerk p90 %.3f max %.3f" % (
    changes / span, pct(lags, .5), pct(lags, .9), pct(errs, .5), pct(errs, .9), pct(jerks, .9), max(jerks)))
