#!/usr/bin/env python3
"""Turn tools/balance_exp/sweep.sh output into a markdown table. Usage: report.py [jsonl]"""
import json, sys
rows = [json.loads(l) for l in open(sys.argv[1] if len(sys.argv) > 1 else "/tmp/balance_exp.jsonl")]
key = {(r["nights"], r["pilot"], r["variant"]): r for r in rows}
V = list(dict.fromkeys(r["variant"] for r in rows))
print("| nights | pilot | variant | win % | death % | stalled | deaths<=t20 | median death turn | died dry | death kinds | oil at bell (mean/p25) | grades S/A/B/C/D | horrors/night | lunges/night | grabs torn free | turns in place/night | same as base |")
print("|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|")
for n in ["gentle", "half", "normal", "deeper"]:
    for p in ["newcomer", "expert"]:
        b = key[(n, p, "base")]
        for v in V:
            if (n, p, v) not in key:
                continue
            r = key[(n, p, v)]
            c = r["count"]
            g = r["grades"]
            dk = ", ".join(f"{k} {r['death_kind'][k]}" for k in sorted(r["death_kind"]))
            print(f"| {n} | {p} | {v} | {r['win_pct']} | {r['death_pct']} | {r['stalled']} | {r['deaths_by_20']} | {r['death_turn_median']} | {r['died_dry']} | {dk} | "
                  f"{r['oil_at_bell_mean']}/{r['oil_at_bell_p25']} | {'/'.join(str(g.get(x,0)) for x in 'SABCD')} | "
                  f"{r['horrors']/c:.2f} | {r['lunge']/c:.2f} | {r['torn_free']} | {r['turns_in_place']/c:.1f} | {'yes' if r['fingerprint']==b['fingerprint'] else 'no'} |")
