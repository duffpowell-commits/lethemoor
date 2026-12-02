#!/usr/bin/env python3
"""Intro-night balance experiment (Dec 2, 2026): build rule variants as patched copies of
scripts/sim/night.gd. Nothing in scripts/sim/ changes; the game never loads these files
(tools/ is excluded from every export). Re-run after any change to night.gd.

  python3 tools/balance_exp/make_variants.py      -> tools/balance_exp/gen/night_<variant>.gd

Variants (both levers apply ONLY on introductory nights: gentle = nights 1-3, half = nights 4-6;
normal nights and Deeper Night are byte-for-byte the current rules):
  base     current rules (control: must match scripts/sim/night.gd exactly in results)
  turnoil  turning in place burns no oil. The turn still ticks: thralls, the bride, dread,
           prints, fire and the bell all move as before. Illegal wall steps stay free (unchanged).
  warn     a thrall's crouch (the lunge tell) lasts TELL_TURNS=2 turns instead of 1, so there is
           one more turn to back off or hook before the lunge. The bride is untouched.
  both     turnoil + warn
"""
import pathlib, re, sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
SRC = ROOT / "scripts/sim/night.gd"
OUT = ROOT / "tools/balance_exp/gen"


def sub(text, old, new, label):
    if text.count(old) != 1:
        sys.exit(f"make_variants: anchor for {label} found {text.count(old)} times; night.gd changed, update the patch")
    return text.replace(old, new)


ITEMS_CODE = """

## ---- EXP survival items (tools/balance_exp only; docs/SURVIVAL_OPTIONS_PROPOSAL.md) ----
var exp_flasks := {}            # EXP A: tile -> oil in the extra intro-night flask
var bottles_left: Array = []    # EXP B: bottles on the floor
var bottles := 0                # EXP B: bottles in hand (max BOTTLE_CARRY)
var cleavers_left: Array = []   # EXP C: cleaver on the floor
var cleaver_wear := 0           # EXP C: uses left in the cleaver in your hand
var exp_counts := {}            # EXP: what got picked up / used tonight (runner reads it)


func _exp_road_at(road: Array, frac: float) -> Vector2i:
	return road[clampi(int(round(frac * (road.size() - 1))), 1, road.size() - 2)]


func _exp_items() -> void:
	if room.bells.is_empty() or seed <= 0:
		return
	var road: Array = room.path_in(room.reachable(hunter, 9999), hunter, room.bells[0])
	if road.size() < 6:
		return
	if EXP_EXTRA_OIL > 0 and (gentle or half):
		exp_flasks[_exp_road_at(road, EXP_OIL_AT)] = EXP_EXTRA_OIL
	if EXP_BOTTLES:
		bottles_left = [_exp_road_at(road, 0.25), _exp_road_at(road, 0.6)]
	if EXP_CLEAVER:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed * 29 + 11
		if rng.randf() < CLEAVER_CHANCE:
			cleavers_left = [_exp_road_at(road, 0.4)]


func _exp_pickup(events: Array) -> void:
	if exp_flasks.has(hunter):
		oil += exp_flasks[hunter]
		exp_flasks.erase(hunter)
		exp_counts["extra_oil"] = exp_counts.get("extra_oil", 0) + 1
		events.append("oil")
	if bottles_left.has(hunter) and bottles < BOTTLE_CARRY:
		bottles_left.erase(hunter)
		bottles += 1
		exp_counts["bottle_found"] = exp_counts.get("bottle_found", 0) + 1
		events.append("bottle_found")
	if cleavers_left.has(hunter):
		cleavers_left.erase(hunter)
		cleaver_wear = CLEAVER_USES
		exp_counts["cleaver_found"] = exp_counts.get("cleaver_found", 0) + 1
		events.append("cleaver_found")


## Where a thrown bottle smashes: the farthest open tile up to BOTTLE_RANGE ahead, short of a wall. null if none.
func throw_target():
	var out = null
	for r in range(1, BOTTLE_RANGE + 1):
		var t: Vector2i = hunter + facing * r
		if room.is_wall(t):
			break
		out = t
	return out


func throw_bottle() -> Array:
	var t = throw_target()
	if over() or bottles <= 0 or t == null:
		return []
	_quiet()
	bottles -= 1
	exp_counts["bottle_thrown"] = exp_counts.get("bottle_thrown", 0) + 1
	make_noise(t, "bottle")
	return _end_turn(["bottle"])


## The thrall the cleaver would hit: directly in front, beside you, standing (not the bride).
func cleave_target() -> int:
	var i := thrall_at(hunter + facing)
	if i < 0 or cleaver_wear <= 0:
		return -1
	var th: Dictionary = thralls[i]
	if th.get("kind", "thrall") != "thrall" or th.get("lying", false) or th.get("gone", false):
		return -1
	return i


func cleave() -> Array:
	var i := cleave_target()
	if over() or i < 0:
		return []
	_quiet()
	var th: Dictionary = thralls[i]
	th.lying = true          # it drops and plays dead: a corpse again, it gets up by the corpse rule
	th.target = null
	th.crouched = false
	th.roused = false
	th.stun = 0
	th.seen = false
	cleaver_wear -= 1
	exp_counts["cleave"] = exp_counts.get("cleave", 0) + 1
	make_noise(hunter, "cleave")
	var events: Array = ["cleave_hit"]
	if cleaver_wear == 0:
		events.append("cleaver_broke")
	return _end_turn(events)
"""


def items(text, extra_oil, bottles, cleaver, oil_at=0.5):
    text = sub(text, 'const NOISE := {"hook_hit": 4,',
               f"const EXP_EXTRA_OIL := {extra_oil}       # EXP A (intro nights only)\nconst EXP_OIL_AT := {oil_at}\n"
               f"const EXP_BOTTLES := {'true' if bottles else 'false'}\nconst EXP_CLEAVER := {'true' if cleaver else 'false'}\n"
               "const BOTTLE_RANGE := 4\nconst BOTTLE_CARRY := 2\nconst CLEAVER_USES := 2\nconst CLEAVER_CHANCE := 0.4\n"
               'const NOISE := {"bottle": 6, "cleave": 5, "hook_hit": 4,', "noise")
    text = sub(text, "\t\tn._chalk_road()\n\treturn n\n", "\t\tn._chalk_road()\n\tn._exp_items()\n\treturn n\n", "start_dealt end")
    text = sub(text, "\tif flasks_left.has(hunter):\n", "\t_exp_pickup(events)\n\tif flasks_left.has(hunter):\n", "pickup")
    text = sub(text, "\t\tfor nz in noises:\n",
               "\t\tfor nz in noises:\n\t\t\tif nz.kind == \"bottle\" and th.get(\"kind\", \"thrall\") == \"stalker\":\n"
               "\t\t\t\tcontinue   # EXP B: the bride answers only to light\n", "hear")
    return text + ITEMS_CODE


def patch(text, name, turnoil, warn, extra_oil=0, bottles=False, cleaver=False, oil_at=0.5):
    text = sub(text, 'load("res://scripts/sim/night.gd").new()',
               f'load("res://tools/balance_exp/gen/night_{name}.gd").new()', "self load")
    text = "## GENERATED by tools/balance_exp/make_variants.py from scripts/sim/night.gd. Do not edit.\n" \
           f"## Variant: {name} (turnoil={turnoil}, warn={warn}; intro nights only)\n" + text
    if turnoil:
        text = sub(text, "var half := false",
                   "var _free_burn := false        # EXP turnoil: this turn was a turn in place on an intro night\nvar half := false",
                   "free_burn var")
        text = sub(text,
                   "\tfacing = Vector2i(-facing.y, facing.x) if side > 0 else Vector2i(facing.y, -facing.x)\n\treturn _end_turn([])",
                   "\tfacing = Vector2i(-facing.y, facing.x) if side > 0 else Vector2i(facing.y, -facing.x)\n"
                   "\t_free_burn = gentle or half   # EXP turnoil\n\treturn _end_turn([])",
                   "turn_by")
        text = sub(text, "\toil = Fog.burn(oil, effective())\n",
                   "\tif not _free_burn:   # EXP turnoil: the world still ticks, the flame doesn't burn\n"
                   "\t\toil = Fog.burn(oil, effective())\n\t_free_burn = false\n",
                   "burn")
    if warn:
        text = sub(text, "const LUNGE_COOLDOWN := 3",
                   "const TELL_TURNS := 2          # EXP warn: intro nights, the crouch lasts this many turns\nconst LUNGE_COOLDOWN := 3",
                   "tell const")
        old = re.search(r"\t\tvar coiled: bool = th\.crouched[^\n]*\n", text).group(0)
        text = sub(text, old,
                   "\t\tvar tell: int = th.get(\"tell\", 0)   # EXP warn\n"
                   "\t\tvar coiled: bool = th.crouched and (tell + 1 >= TELL_TURNS or not (gentle or half))\n"
                   "\t\tth[\"tell\"] = tell + 1 if th.crouched and not coiled else 0\n",
                   "coiled")
    text = items(text, extra_oil, bottles, cleaver, oil_at)
    return text


VARIANTS = [
    # name, turnoil, warn, extra_oil, bottles, cleaver
    ("base", False, False, 0, False, False),
    ("turnoil", True, False, 0, False, False),
    ("warn", False, True, 0, False, False),
    ("both", True, True, 0, False, False),
    ("oil10", False, False, 10, False, False),
    ("oil15", False, False, 15, False, False),
    ("bottles", False, False, 0, True, False),
    ("cleaver", False, False, 0, False, True),
    # post-hoc follow-up (disclosed): the half-way flask was reached on only 37 % of newcomer first nights
    ("oil10early", False, False, 10, False, False, 0.2),
]


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    src = SRC.read_text()
    for name, t, w, o, b, c, *at in VARIANTS:
        (OUT / f"night_{name}.gd").write_text(patch(src, name, t, w, o, b, c, *at))
        print("wrote", OUT / f"night_{name}.gd")


if __name__ == "__main__":
    main()
