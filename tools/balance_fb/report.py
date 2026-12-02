#!/usr/bin/env python3
"""Table from sweep.sh output: python3 tools/balance_fb/report.py results.jsonl [variant ...]"""
import json, sys
rows = [json.loads(l) for l in open(sys.argv[1])]
order = sys.argv[2:] or ["base", "old", "turnfree", "hook", "caches", "live", "start75"]
base = {(r["nights"], r["pilot"]): r for r in rows if r["variant"] == "base"}
print("| nights | pilot | variant | win % | death % | stalled | died dry | thrall unseen/seen, bride | oil at bell mean/p25 | grades S/A/B/C/D | hook hits | felled | taken by a thrall you'd hooked | caches found | turns in place | paired won/lost vs base |")
print("|" + "---|" * 16)
for n in ["gentle", "half", "normal", "deeper"]:
    for p in ["newcomer", "expert"]:
        for v in order:
            r = next((x for x in rows if x["nights"] == n and x["pilot"] == p and x["variant"] == v), None)
            if not r:
                continue
            b = base[(n, p)]["outcomes"]
            won = sum(1 for a, c in zip(b, r["outcomes"]) if a != "W" and c == "W")
            lost = sum(1 for a, c in zip(b, r["outcomes"]) if a == "W" and c != "W")
            dk = r["death_kind"]
            g = r["grades"]
            print(f"| {n} | {p} | {v} | {r['win_pct']} | {r['death_pct']} | {r['stalled']} | {r['died_dry']} | "
                  f"{dk.get('thrall_unseen',0)}/{dk.get('thrall_seen',0)}, {dk.get('bride',0)} | {r['oil_at_bell_mean']}/{r['oil_at_bell_p25']} | "
                  f"{'/'.join(str(g.get(k,0)) for k in 'SABCD')} | {r['hook_hit']} | {r['felled']} | {r['recover_kill']} | {r['caches_found']} | {r['turns_in_place']} | {won}/{lost} |")
