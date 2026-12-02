extends SceneTree
## Intro-night balance experiment runner (Dec 2, 2026). Plays one variant x pilot x night type over
## a fixed seed range and prints one JSON line of metrics. Same seeds for every variant.
##   godot --headless --path . --script tools/balance_exp/run.gd -- <variant> <pilot> <nights> <count> [first=1]
##   variant: base | turnoil | warn | both | live (live = scripts/sim/night.gd itself, the control)
##   pilot:   newcomer (tools/eyes/first_timer.gd, sees only the screen)
##            expert   (tools/balance_bot.gd's whole-map policy, copied below unchanged)
##   nights:  gentle (nights 1-3) | half (nights 4-6) | normal (7+) | deeper
## tools/balance_exp/sweep.sh runs the full grid.

const Fog = preload("res://scripts/sim/fog.gd")
const Pilot = preload("res://tools/eyes/first_timer.gd")
const CAP_NEWCOMER := 300     # first_timer_bot.gd
const CAP_EXPERT := 400       # balance_bot.gd

var m := {}


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var variant: String = a[0]
	var pilot: String = a[1]
	var kind: String = a[2]
	var count := int(a[3])
	var first := int(a[4]) if a.size() > 4 else 1
	var path := "res://scripts/sim/night.gd" if variant == "live" else "res://tools/balance_exp/gen/night_%s.gd" % variant
	var N = load(path)
	var text := FileAccess.get_file_as_string("res://rooms/one_night.txt")
	m = {variant = variant, pilot = pilot, nights = kind, count = count, first = first,
		won = 0, died = 0, stalled = 0, oil_at_bell = [], turns_at_bell = [], grades = {},
		death_turns = [], deaths_by_20 = 0, death_kind = {}, died_dry = 0, cause = {},
		horrors = 0, crouch = 0, lunge = 0, torn_free = 0, hook_hit = 0, panic = 0, recoiled = 0,
		turns_in_place = 0, illegal = 0, met_none = 0, oil_end = [], fingerprint = 0, outcomes = ""}
	for s in range(first, first + count):
		var g = N.start_dealt(text, s, kind == "deeper", kind == "gentle", kind == "half")
		if pilot == "expert":
			_expert_night(g)
		else:
			_newcomer_night(g)
		_tally(g)
	print("EXP ", JSON.stringify(_summary()))
	quit()


func _count(ev: Array) -> void:
	for e in ev:
		if m.has(e) and m[e] is int:
			m[e] += 1
		if e == "horror":
			m.horrors += 1


func _tally(g) -> void:
	m.fingerprint = hash([m.fingerprint, g.turn, g.oil, g.hunter, g.dead, g.rang])
	m.oil_end.append(g.oil)
	if "exp_counts" in g:
		for k in g.exp_counts:
			m["item_" + k] = m.get("item_" + k, 0) + g.exp_counts[k]
	m.outcomes += "W" if g.rang else ("D" if g.dead else "S")   # per seed, for paired comparisons
	if not g.met:
		m.met_none += 1
	if g.rang:
		m.won += 1
		m.oil_at_bell.append(g.oil)
		m.turns_at_bell.append(g.turn)
		m.grades[g.grade()] = m.grades.get(g.grade(), 0) + 1
	elif g.dead:
		m.died += 1
		m.death_turns.append(g.turn)
		if g.turn <= 20:
			m.deaths_by_20 += 1
		if g.oil <= 0:
			m.died_dry += 1
		var k: String = "bride" if g.killer == "stalker" else ("thrall_seen" if g.killer == "thrall" and g.killed_seen \
				else ("thrall_unseen" if g.killer == "thrall" else "other"))
		m.death_kind[k] = m.death_kind.get(k, 0) + 1
		var c: String = g.cause.left(32)
		m.cause[c] = m.cause.get(c, 0) + 1
	else:
		m.stalled += 1


func _pct(arr: Array, q: float):
	if arr.is_empty():
		return null
	var s := arr.duplicate()
	s.sort()
	return s[int(q * (s.size() - 1))]


func _mean(arr: Array):
	if arr.is_empty():
		return null
	var t := 0.0
	for x in arr:
		t += x
	return snappedf(t / arr.size(), 0.1)


func _summary() -> Dictionary:
	var out := m.duplicate()
	out.win_pct = snappedf(100.0 * m.won / m.count, 0.1)
	out.death_pct = snappedf(100.0 * m.died / m.count, 0.1)
	out.oil_at_bell_mean = _mean(m.oil_at_bell)
	out.oil_at_bell_p25 = _pct(m.oil_at_bell, 0.25)
	out.turns_at_bell_mean = _mean(m.turns_at_bell)
	out.death_turn_median = _pct(m.death_turns, 0.5)
	out.death_turn_p25 = _pct(m.death_turns, 0.25)
	out.oil_end_mean = _mean(m.oil_end)
	for k in ["oil_at_bell", "turns_at_bell", "death_turns", "oil_end"]:
		out.erase(k)
	return out


# ---------------------------------------------------------------- survival items (docs/SURVIVAL_OPTIONS_PROPOSAL.md)
var last_throw := {}   # night instance id -> turn of the last bottle thrown


## Cleaver on a standing thrall right in front; a bottle when an unseen-to-it thrall is close and the
## smash lands nearer to it than to you. The newcomer only knows a thrall's place when it's lit or the
## flame gutters (chart rim mark); it still freezes FREEZE of the time. null = no item used this turn.
func _use_items(g, expert: bool):
	if not ("cleaver_wear" in g):
		return null
	var rng := RandomNumberGenerator.new()
	rng.seed = g.seed * 977 + g.turn * 13 + 1
	if g.cleave_target() >= 0:
		if expert or rng.randf() >= Pilot.FREEZE:
			return g.cleave()
		return null
	if g.bottles <= 0 or g.turn - last_throw.get(g.get_instance_id(), -99) < 4:
		return null
	var t = g.throw_target()
	if t == null or _md(t, g.hunter) < 2:
		return null
	var known: Array = []
	for th in g.thralls:
		if th.get("gone", false) or th.get("lying", false) or th.get("kind", "thrall") != "thrall":
			continue
		if expert or g.fog.get_state(th.pos) == Fog.LIT:
			known.append(th)
	if not expert:
		for p in g.flicker_from():   # the flame gutters: something unseen, that way
			var i: int = g.thrall_at(p)
			if i >= 0 and g.thralls[i].get("kind", "thrall") == "thrall":
				known.append(g.thralls[i])
	for th in known:
		var walk: Dictionary = g.room.reachable(th.pos, 6)
		if walk.get(g.hunter, 99) <= 4 and not g._sees_light(th) and walk.has(t) and walk[t] < _md(t, g.hunter):
			last_throw[g.get_instance_id()] = g.turn
			return g.throw_bottle()
	return null


# ---------------------------------------------------------------- newcomer (first_timer_bot.gd loop)
func _newcomer_night(g) -> void:
	for _i in CAP_NEWCOMER:
		if g.over():
			return
		var before: int = g.turn
		var item_ev = _use_items(g, false)
		if item_ev != null:
			_count(item_ev)
			continue
		var act: String = Pilot.choose(g)
		var ev: Array = []
		match act:
			"forward": ev = g.step_dir(g.facing)
			"back": ev = g.step_dir(-g.facing)
			"left":
				ev = g.turn_by(-1)
				m.turns_in_place += 1
			"right":
				ev = g.turn_by(1)
				m.turns_in_place += 1
			"hook": ev = g.hook()
			_: ev = g.wait()
		if g.turn == before and not g.over():
			m.illegal += 1   # e.g. a step into stone: free, as in the game
		_count(ev)


# ---------------------------------------------------------------- expert (tools/balance_bot.gd policy, unchanged)
func _expert_night(g) -> void:
	for _i in CAP_EXPERT:
		if g.over():
			return
		var near: Array = _awake_lit(g)
		var before: int = g.turn
		var item_ev = _use_items(g, true)
		if item_ev != null:
			_count(item_ev)
			continue
		_count(_play_turn(g, near))
		if not g.over() and g.turn == before:
			m.illegal += 1
			_count(g.wait())


func _awake_lit(g) -> Array:
	return g.thralls.filter(func(th): return not th.get("gone", false) and not th.get("lying", false) \
			and g.fog.get_state(th.pos) == Fog.LIT)


func _md(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


func _turn(g, side: int) -> Array:
	m.turns_in_place += 1
	return g.turn_by(side)


func _play_turn(g, near: Array) -> Array:
	var fb = _face_bride(g)
	if fb != null:
		return fb
	if near.any(func(th): return th.get("kind", "thrall") == "thrall" and _md(th.pos, g.hunter) <= 2):
		return _evade(g, near)
	var path := _safe_path(g, near, true)
	if path.size() < 2:
		path = _safe_path(g, near, false)
	if path.size() < 2:
		return g.wait()
	var d: Vector2i = path[1] - g.hunter
	if d == g.facing or d == -g.facing:
		return g.step_dir(d)
	return _turn(g, 1 if d == Vector2i(-g.facing.y, g.facing.x) else -1)


func _face_bride(g):
	if g.oil <= 0:
		return null
	for th in g.thralls:
		if th.get("kind", "thrall") != "stalker" or th.get("gone", false):
			continue
		var heard: bool = not g.in_view(th.pos) and g.room.reachable(th.pos, 2).has(g.hunter)
		if not heard and (g.fog.get_state(th.pos) != Fog.LIT or _md(th.pos, g.hunter) > 4):
			continue
		if not g.in_view(th.pos):
			var d: Vector2i = th.pos - g.hunter
			var want := Vector2i(signi(d.x), 0) if absi(d.x) >= absi(d.y) else Vector2i(0, signi(d.y))
			return _turn(g, 1 if want == Vector2i(-g.facing.y, g.facing.x) else -1)
		if g.watched(th):
			return g.wait()
		return null
	return null


func _evade(g, near: Array) -> Array:
	var ahead: Vector2i = g.hunter + g.facing
	if g.hook_wear > 0 and near.any(func(th): return th.pos == ahead or th.pos == ahead + g.facing):
		return g.hook()
	var best = null
	var best_d := -1
	for d in [g.facing, -g.facing]:
		var n: Vector2i = g.hunter + d
		if g.room.is_wall(n) or g.thrall_at(n) >= 0 or g.burning(n):
			continue
		var mm := 999
		for th in near:
			mm = mini(mm, _md(th.pos, n))
		if mm > best_d:
			best_d = mm
			best = d
	if best == null:
		return g.wait()
	return g.step_dir(best)


func _safe_path(g, near: Array, remembered: bool) -> Array:
	var bad := {}
	for th in g.thralls:
		if th.get("lying", false) and g.fog.get_state(th.pos) != Fog.DARK:
			bad[th.pos] = true
	if remembered:
		for th in g.thralls:
			if th.last_seen != null and not th.get("gone", false) and not th.get("lying", false):
				for d: Vector2i in [Vector2i.ZERO, Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
					bad[th.last_seen + d] = true
	for th in near:
		var r := 2 if th.get("kind", "thrall") == "thrall" else 1
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				if absi(dx) + absi(dy) <= r:
					bad[th.pos + Vector2i(dx, dy)] = true
	var goal: Vector2i = g.room.bells[0]
	var prev := {g.hunter: g.hunter}
	var q: Array[Vector2i] = [g.hunter]
	while not q.is_empty():
		var p: Vector2i = q.pop_front()
		if p == goal:
			var out: Array = [p]
			while p != g.hunter:
				p = prev[p]
				out.push_front(p)
			return out
		for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var n := p + d
			if not prev.has(n) and not g.room.is_wall(n) and (not bad.has(n) or n == goal):
				prev[n] = p
				q.append(n)
	return []
