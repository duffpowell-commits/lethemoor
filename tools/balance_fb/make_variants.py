#!/usr/bin/env python3
"""Physical-playtest balance pass (Dec 2, 2026): rule variants as patched copies of scripts/sim/night.gd.
The game never loads these (tools/ is excluded from every export). Re-run after any change to night.gd.

  python3 tools/balance_fb/make_variants.py   -> tools/balance_fb/gen/night_<variant>.gd

base     build 247's night.gd (git cf6145d), the control
old      the live file with every new lever set back to build 247's values (must match base: parity check)
turnfree turning in place burns no oil (only)
hook     hook 6 hits, 3-turn knockdown, second hit fells (only)
caches   two 12-oil caches in dead ends off the road, lantern cap 100 (only)
live     scripts/sim/night.gd as committed (all three) -- run.gd loads it directly
stun3    live with a 3-turn knockdown (one action less; tried, see docs/FEEDBACK_PASS_247.md)
start75  live + START_OIL 75 (Duff's literal ask: 50 -> 75 on the Deeper night he played; DEEP_OIL 65)
"""
import pathlib, re, subprocess, sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
SRC = (ROOT / "scripts/sim/night.gd").read_text()
OUT = ROOT / "tools/balance_fb/gen"
OUT.mkdir(exist_ok=True)


def const(text, name, value):
    pat = re.compile(r"^(const %s := )([^\s#]+)" % name, re.M)
    if len(pat.findall(text)) != 1:
        sys.exit(f"make_variants: const {name} not found once")
    return pat.sub(lambda m: m.group(1) + value, text)


def patch(**kv):
    t = SRC
    for k, v in kv.items():
        t = const(t, k, v)
    return t


OLD_HOOK = dict(HOOK_WEAR="3", HOOK_STUN="2", HOOK_FELL="99")
OLD_OIL = dict(TURN_BURNS="true", CACHES="0", OIL_CAP="9999")
V = {
    "base": subprocess.run(["git", "show", "cf6145d:scripts/sim/night.gd"], cwd=ROOT, capture_output=True, text=True, check=True).stdout,
    "old": patch(**OLD_HOOK, **OLD_OIL),
    "turnfree": patch(**OLD_HOOK, CACHES="0", OIL_CAP="9999"),
    "hook": patch(**OLD_OIL),
    "caches": patch(**OLD_HOOK, TURN_BURNS="true"),
    "start75": patch(START_OIL="75", DEEP_OIL="65"),
    "stun3": patch(HOOK_STUN="3"),
    
}
for name, text in V.items():
    selfload = 'load("res://scripts/sim/night.gd")'
    if text.count(selfload) != 1:
        sys.exit("make_variants: night.gd's self-load changed")
    text = text.replace(selfload, f'load("res://tools/balance_fb/gen/night_{name}.gd")')
    (OUT / f"night_{name}.gd").write_text(text)
    print("wrote", name)
