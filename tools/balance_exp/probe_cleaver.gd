extends SceneTree
## Why do cleaver nights stall? For each stalled newcomer first night, where are the felled bodies.
const Pilot = preload("res://tools/eyes/first_timer.gd")
func _init() -> void:
	var N = load("res://tools/balance_exp/gen/night_cleaver.gd")
	var text := FileAccess.get_file_as_string("res://rooms/one_night.txt")
	var R = load("res://tools/balance_exp/run.gd")
	for s in range(1, 201):
		var g = N.start_dealt(text, s, false, true, false)
		var cleaved := []
		for _i in 300:
			if g.over():
				break
			var ct: int = g.cleave_target()
			var rng := RandomNumberGenerator.new()
			rng.seed = g.seed * 977 + g.turn * 13 + 1
			if ct >= 0 and rng.randf() >= Pilot.FREEZE:
				cleaved.append(ct)
				g.cleave()
				continue
			match Pilot.choose(g):
				"forward": g.step_dir(g.facing)
				"back": g.step_dir(-g.facing)
				"left": g.turn_by(-1)
				"right": g.turn_by(1)
				"hook": g.hook()
				_: g.wait()
		if not g.over() and not cleaved.is_empty():
			var road: Array = g.room.path_in(g.room.reachable(g.hunter, 9999), g.hunter, g.room.bells[0])
			var blocking := cleaved.filter(func(i): return g.thralls[i].lying and road.has(g.thralls[i].pos))
			print("STALL seed=%d at=%s bodies=%s on_road_to_bell=%d dist_to_body=%s" % [s, g.hunter, str(cleaved.map(func(i): return g.thralls[i].pos)), blocking.size(), str(cleaved.map(func(i): return absi(g.thralls[i].pos.x-g.hunter.x)+absi(g.thralls[i].pos.y-g.hunter.y)))])
	quit()
