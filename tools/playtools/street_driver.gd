extends Node
var out := OS.get_environment("OUT")
var n := 0
func _ready():
	DirAccess.make_dir_recursive_absolute(out); process_mode = Node.PROCESS_MODE_ALWAYS; run.call_deferred()
func v(): return get_tree().current_scene
func frames(k):
	for i in k: await get_tree().process_frame
func shot(tag := ""):
	await RenderingServer.frame_post_draw
	n += 1
	var p := "%s/%03d_%s.jpg" % [out, n, tag]
	get_viewport().get_texture().get_image().save_jpg(p, 0.9)
	return p
func texts() -> String:
	var a := []; _t(v(), a); return " | ".join(a)
func _t(nd, a):
	if nd is CanvasItem and not nd.is_visible_in_tree(): return
	if (nd is Label or nd is Button) and nd.text.strip_edges() != "": a.append(("[%s]" % nd.text if nd is Button else nd.text).replace("\n", " / "))
	for c in nd.get_children(): _t(c, a)
func _find(nd, txt):
	if nd is CanvasItem and not nd.is_visible_in_tree(): return null
	if nd is Button and nd.text.replace("\n"," ").to_upper().begins_with(txt.to_upper()): return nd
	for c in nd.get_children():
		var r = _find(c, txt)
		if r != null: return r
	return null
func tap(pos):   # a real finger: touch down and up in window pixels
	for d in [true, false]:
		var e := InputEventScreenTouch.new(); e.index = 0; e.pressed = d; e.position = pos
		Input.parse_input_event(e); await frames(3)
func swipe(d):
	var c := Vector2(get_window().size) * Vector2(0.4, 0.5)
	var e := InputEventScreenTouch.new(); e.index = 0; e.pressed = true; e.position = c; Input.parse_input_event(e); await frames(2)
	for k in 4:
		var m := InputEventScreenDrag.new(); m.index = 0; m.position = c + d * (k + 1) / 4.0; m.relative = d / 4.0; Input.parse_input_event(m); await frames(1)
	e = InputEventScreenTouch.new(); e.index = 0; e.pressed = false; e.position = c + d; Input.parse_input_event(e); await frames(2)
func settle():
	await frames(3)
	var k := 0
	while v() and v().get("busy") and k < 3000:
		await get_tree().process_frame; k += 1
	await frames(3)
func st() -> String:
	if v() and v().get("game") != null:
		var g = v().game
		return "%s T%d %s f%s oil%d dr%d act%d %s :: %s" % [v().name, g.turn, g.hunter, g.facing, g.oil, g.dread, g.act, v().turn_events, v().status_label.text]
	return "%s :: %s" % [v().name if v() else "-", texts().left(700)]
func run():
	await frames(20)
	var i := 0
	var W := 1.0
	while true:
		var p := out + "/cmd_%03d" % i
		while not FileAccess.file_exists(p + ".go"): await frames(3)
		var res := []
		for c in FileAccess.get_file_as_string(p + ".go").strip_edges().split("\n"):
			c = c.strip_edges()
			W = get_window().size.x / 540.0
			if c == "quit": get_tree().quit(); return
			elif c.begins_with("click "):
				var b = _find(v(), c.substr(6))
				if b == null: res.append("NO BUTTON " + c)
				else: await tap(b.get_global_transform_with_canvas() * (b.size / 2.0) * W); await settle(); res.append(c + " > " + st())
			elif c == "tap": await tap(Vector2(270, 300) * W); await frames(5)
			elif c.begins_with("wait "): await get_tree().create_timer(float(c.substr(5))).timeout
			elif c.begins_with("shot"): res.append(await shot(c.substr(5)))
			elif c in ["f","b","l","r"]:
				await swipe({"f": Vector2(0,-1), "b": Vector2(0,1), "l": Vector2(-1,0), "r": Vector2(1,0)}[c] * 130 * W); await settle(); res.append(c + " > " + st())
			elif c.begins_with("to "):
				var q := c.split(" "); var goal := Vector2i(int(q[1]), int(q[2])); var guard := 0
				while v().get("game") != null and v().game.hunter != goal and not v().game.over() and guard < 40:
					guard += 1
					var g = v().game
					var blk := []
					for th in g.thralls:
						if th.waits and not th.gone: blk.append(th.pos)
					var path: Array = g.room.path_in(g.room.reachable(g.hunter, 999, blk), g.hunter, goal)
					if path.size() < 2: res.append("nopath"); break
					var dd: Vector2i = path[1] - g.hunter
					v().act("forward" if dd == g.facing else ("right" if Vector2i(-g.facing.y, g.facing.x) == dd else "left"))
					await settle()
					if v().get("game") == null: break
					var ev: Array = v().turn_events
					if not ev.is_empty() and ev != ["toll"]:
						res.append(st()); await shot("_".join(ev)); break
			elif c.begins_with("tele "):
				var q := c.split(" "); v().game.hunter = Vector2i(int(q[1]), int(q[2])); v().game.facing = Vector2i(int(q[3]), int(q[4])); v().game.fog.update(v().game.lights())
				v()._place_cam(v()._cam_pos(v().game.hunter, v().game.facing), v()._yaw(v().game.facing)); v().turn_events = []; v().last_event = ""; v()._refresh(); await frames(4)
			elif c.begins_with("go "):   # test shortcut
				load("res://scripts/street/street_run.gd").chapter = int(c.substr(3)); get_tree().change_scene_to_file("res://scenes/street.tscn"); await frames(30)
		await frames(4)
		await shot("e%d" % i)
		var f := FileAccess.open(p + ".tmp", FileAccess.WRITE); f.store_string("\n".join(res) + "\n" + st() + "\n"); f.close()
		DirAccess.rename_absolute(p + ".tmp", p + ".done"); i += 1
