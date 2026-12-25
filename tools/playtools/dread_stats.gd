extends SceneTree
const Night = preload("res://scripts/sim/night.gd")
const FT = preload("res://tools/eyes/first_timer.gd")
func _init():
	var txt := FileAccess.get_file_as_string("res://rooms/one_night.txt")
	var turns := []; var firsts := []; var silk := []; var wins := 0; var sil_never := 0; var low := 0; var hunted := 0; var hs := []
	for s in range(1, 121):
		var g = Night.start_dealt(txt, s, false, true)
		var first := -1; var sk := 0; var saw := false; var h := 0
		while not g.over() and g.turn < 220:
			var d0: int = g.dread
			var ev: Array = _do(g, FT.choose(g))
			if "horror" in ev: h += 1
			if first < 0 and "horror" in ev: first = g.turn
			if "stalker_moved" in ev: sk += 1
			for th in g.thralls:
				if th.kind == "stalker" and th.seen: saw = true
			var chase: bool = g.thralls.any(func(th): return not th.gone and not th.lying and th.stun == 0 and th.target != null and g._dist(th.pos) <= 3)
			if chase:
				hunted += 1
				if g.dread < d0 or g.dread == 0: low += 1
		turns.append(g.turn); if first > 0: firsts.append(first)
		silk.append(sk); hs.append(h)
		if g.rang: wins += 1
		if sk >= 3 and not saw: sil_never += 1
	turns.sort(); firsts.sort(); silk.sort(); hs.sort()
	print("nights 120 wins ", wins, " median turns ", turns[60], " q ", turns[30], " ", turns[90], " first sight median ", firsts[firsts.size()/2], " silk median ", silk[60], " q3 ", silk[90], " silk>=3 never seen ", sil_never, " sightings median ", hs[60], " hunted turns ", hunted, " dread fell or 0 ", low)
	quit()
func _do(g, k):
	match k:
		"forward": return g.step_dir(g.facing)
		"back": return g.step_dir(-g.facing)
		"left": return g.turn_by(-1)
		"right": return g.turn_by(1)
		"hook": return g.hook()
		"pour": return g.pour()
		"spark": return g.spark()
	return g.wait()
