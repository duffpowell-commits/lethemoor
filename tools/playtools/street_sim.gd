extends SceneTree
const N = preload("res://scripts/street/street_night.gd")
func go(g, k):
	var e
	match k:
		"f": e = g.step_dir(g.facing)
		"b": e = g.step_dir(-g.facing)
		"l": e = g.turn_by(-1)
		"r": e = g.turn_by(1)
		"w": e = g.wait()
	return e
func walk(g, to: Vector2i, log := true):
	var guard := 0
	while g.hunter != to and not g.over() and guard < 60:
		guard += 1
		var path: Array = g.room.path_in(g.room.reachable(g.hunter, 999, g.live_positions()), g.hunter, to)
		if path.size() < 2: path = g.room.path_in(g.room.reachable(g.hunter, 999), g.hunter, to)
		var d: Vector2i = path[1] - g.hunter
		var ev
		if d == g.facing: ev = go(g, "f")
		else: ev = go(g, "r" if Vector2i(-g.facing.y, g.facing.x) == d else "l")
		if log and not ev.is_empty(): print("T", g.turn, " ", g.hunter, " oil", g.oil, " dread", g.dread, " ", ev)
		if g.why_blocked != "": print("BLOCKED ", g.why_blocked, g.hunter); return
func _init():
	var a = N.begin(1); var b = N.begin(4)
	var same := true
	for y in a.room.size.y: for x in a.room.size.x:
		if a.room.is_wall(Vector2i(x,y)) != b.room.is_wall(Vector2i(x,y)): same = false
	print("same ", same, " route ", a.room.path_in(a.room.reachable(a.hunter, 999), a.hunter, a.room.bells[0]).size() - 1)
	print("--- night 4 scripted")
	var g = N.begin(4)
	g.set_lantern(0)
	walk(g, Vector2i(10,20)); walk(g, Vector2i(11,19)); walk(g, Vector2i(11,17))
	g.set_lantern(1); print("lifted ", g.thralls.filter(func(t): return t.lifted).size(), " read ", g.read_letter()); g.set_lantern(0)
	walk(g, Vector2i(10,15)); walk(g, Vector2i(14,15))
	print("act ", g.act, " bride ", g.thralls[g.bride].pos)
	print(go(g,"r"), go(g,"r"), g.facing, g.thralls[g.bride].pos)
	g.set_lantern(1)
	for i in 12:
		if g.over(): break
		var e = go(g, "b"); print("back ", g.hunter, e, " bride ", g.thralls[g.bride].pos, " act ", g.act, " oil ", g.oil)
		if "the_fare" in e: break
	print("coin ", g.take_coin()); g.set_lantern(0)
	walk(g, Vector2i(22,13)); print("act ", g.act); walk(g, Vector2i(22,5)); walk(g, Vector2i(28,5)); print("rang ", g.rang, " turn ", g.turn, " oil ", g.oil)
	quit()
