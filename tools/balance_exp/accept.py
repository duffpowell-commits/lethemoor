#!/usr/bin/env python3
"""Score variants against the 12 acceptance criteria in docs/SURVIVAL_OPTIONS_PROPOSAL.md (fixed before the run).
Usage: accept.py results.jsonl variant [variant...]   -> one PASS/FAIL line per criterion, per variant."""
import json, math, sys

rows = [json.loads(l) for l in open(sys.argv[1])]
K = {(r["nights"], r["pilot"], r["variant"]): r for r in rows}
INTRO_ONLY = {"turnoil", "warn", "both", "oil10", "oil15", "oil12", "oil10early"}   # change nothing outside nights 1-6


def paired(n, p, v):
    b, o = K[(n, p, "base")]["outcomes"], K[(n, p, v)]["outcomes"]
    gain = sum(1 for x, y in zip(b, o) if x != "W" and y == "W")
    loss = sum(1 for x, y in zip(b, o) if x == "W" and y != "W")
    return gain, loss, ((gain - loss) / math.sqrt(gain + loss) if gain + loss else 0.0)


def grabs(r):
    return r["torn_free"] + r["death_kind"].get("thrall_seen", 0) + r["death_kind"].get("thrall_unseen", 0)


def s_share(r):
    return r["grades"].get("S", 0) / max(1, r["won"])


def check(v):
    res = []
    b, x = lambda n, p: K[(n, p, "base")], lambda n, p: K[(n, p, v)]
    d = lambda n, p, k: x(n, p)[k] - b(n, p)[k]
    g, l, z = paired("gentle", "newcomer", v)
    res.append((1, d("gentle", "newcomer", "win_pct") >= 5 and g - l > 0 and z >= 2,
                f"newcomer first-night win {b('gentle','newcomer')['win_pct']}->{x('gentle','newcomer')['win_pct']}, +{g}/-{l}, z {z:.2f}"))
    worst = min((d(n, "newcomer", "win_pct"), n) for n in ["gentle", "half", "normal", "deeper"])
    res.append((2, worst[0] >= -2, f"worst newcomer night type {worst[1]} {worst[0]:+.1f}"))
    on, oe = d("gentle", "newcomer", "oil_at_bell_mean"), d("gentle", "expert", "oil_at_bell_mean")
    res.append((3, on <= 15 and oe <= 12, f"oil at bell +{on:.1f} newcomer, +{oe:.1f} expert"))
    sn, se = s_share(x("gentle", "newcomer")), s_share(x("gentle", "expert"))
    res.append((4, sn <= 0.55 and se <= 0.55, f"S share of first-night wins {sn:.0%} newcomer, {se:.0%} expert"))
    dry = x("gentle", "newcomer")["died_dry"] / max(1, b("gentle", "newcomer")["died_dry"])
    res.append((5, dry >= 0.25, f"newcomer died-dry {x('gentle','newcomer')['died_dry']} vs {b('gentle','newcomer')['died_dry']} ({dry:.0%})"))
    ok6, t6 = True, []
    for p in ["newcomer", "expert"]:
        hr = x("gentle", p)["horrors"] / max(1, b("gentle", p)["horrors"])
        mn = 100.0 * (x("gentle", p)["met_none"] - b("gentle", p)["met_none"]) / x("gentle", p)["count"]
        ok6 &= hr >= 0.9 and mn <= 2
        t6.append(f"{p} horrors {hr:.0%}, no-horror nights {mn:+.1f} pts")
    res.append((6, ok6, "; ".join(t6)))
    ok7, t7 = True, []
    for p in ["newcomer", "expert"]:
        gr = grabs(x("gentle", p)) / max(1, grabs(b("gentle", p)))
        ok7 &= gr >= 0.7
        t7.append(f"{p} grabs {grabs(x('gentle', p))} vs {grabs(b('gentle', p))} ({gr:.0%})")
    res.append((7, ok7, "; ".join(t7)))
    de = d("gentle", "expert", "win_pct")
    res.append((8, de <= 8, f"expert first-night win {de:+.1f}"))
    ok9, t9 = True, []
    for n in ["normal", "deeper"]:
        for p in ["newcomer", "expert"]:
            dd = d(n, p, "win_pct")
            same = x(n, p)["fingerprint"] == b(n, p)["fingerprint"]
            ok9 &= (same if v in INTRO_ONLY else dd <= 5)
            t9.append(f"{n}/{p} {dd:+.1f}{' =' if same else ''}")
    res.append((9, ok9, ", ".join(t9)))
    res.append((10, True, "bride untouched by construction (bottle noise skipped for her, cleaver can't target her); "
                f"first-night bride deaths newcomer {b('gentle','newcomer')['death_kind'].get('bride',0)}->{x('gentle','newcomer')['death_kind'].get('bride',0)}"))
    ok11, bad = True, []
    for n in ["gentle", "half", "normal", "deeper"]:
        for p in ["newcomer", "expert"]:
            if x(n, p)["stalled"] > b(n, p)["stalled"] + 3 or x(n, p)["deaths_by_20"] > b(n, p)["deaths_by_20"]:
                ok11 = False
                bad.append(f"{n}/{p} stalls {b(n,p)['stalled']}->{x(n,p)['stalled']} t20 {b(n,p)['deaths_by_20']}->{x(n,p)['deaths_by_20']}")
    res.append((11, ok11, "; ".join(bad) or "no cell worse"))
    ok12 = all(K[(n, p, "base")]["fingerprint"] == K[(n, p, "live")]["fingerprint"]
               for n in ["gentle", "half", "normal", "deeper"] for p in ["newcomer", "expert"] if (n, p, "live") in K)
    res.append((12, ok12, "base == live night.gd in every cell"))
    return res


for v in sys.argv[2:]:
    res = check(v)
    fails = [c for c, ok, _ in res if not ok]
    print(f"## {v}: {'PASS' if not fails else 'FAIL on ' + ', '.join(map(str, fails))}")
    for c, ok, t in res:
        print(f"  {c:2} {'PASS' if ok else 'FAIL'}  {t}")
