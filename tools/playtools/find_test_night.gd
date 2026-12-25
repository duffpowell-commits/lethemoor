extends SceneTree
const N = preload("res://scripts/sim/night.gd")
func words(g, path) -> String:
	var out := ""
	var f: Vector2i = g.facing
	var n := 0
	for i in range(1, path.size()):
		var d: Vector2i = path[i] - path[i-1]
		if d != f:
			if n: out += "%d forward, " % n
			n = 0
			out += "right, " if d == Vector2i(-f.y, f.x) else ("left, " if d == Vector2i(f.y, -f.x) else "turn round, ")
			f = d
		n += 1
	return out + "%d forward" % n
func _init():
	var text := FileAccess.get_file_as_string("res://rooms/one_night.txt")
	var c := []
	for sd in range(1, 1500):
		var g = N.start_dealt(text, sd, false, true, false)
		var w = g.room.reachable(g.hunter, 9999)
		for p in g.room.letters:
			if w.get(p, 99) <= 14:
				var th := 99
				for t in g.thralls:
					if t.kind == "thrall" and not t.get("lying", false): th = mini(th, w.get(t.pos, 99))
				c.append([w[p] + th, w[p], th, sd, p])
	c.sort()
	for k in c.slice(0, 5):
		var g = N.start_dealt(text, k[3], false, true, false)
		var w = g.room.reachable(g.hunter, 9999)
		print(k, " LETTER: ", words(g, g.room.path_in(w, g.hunter, k[4])), " | HOOK: ", g.hooks_left.map(func(h): return words(g, g.room.path_in(w, g.hunter, h)) if w.get(h, 99) < 12 else "far"), " thralls ", g.thralls.map(func(t): return [t.pos, t.kind, t.get("lying", false)]))
	quit()
