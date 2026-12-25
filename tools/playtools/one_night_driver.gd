extends Node
# Playtest driver (scratch, never in the repo). MODE=auto: first_timer pilot. MODE=man: reads commands from a file.
var out := OS.get_environment("OUT")
var mode := OS.get_environment("MODE")
var n := 0
var log_f: FileAccess
var ft
var t0 := 0
func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	log_f = FileAccess.open(out + "/log.txt", FileAccess.WRITE)
	ft = load("res://tools/eyes/first_timer.gd")
	run.call_deferred()
func v(): return get_tree().current_scene
func isroom() -> bool: return v() != null and v().name == "FpRoom"
func frames(k): 
	for i in k: await get_tree().process_frame
func shot(tag := ""):
	await RenderingServer.frame_post_draw
	n += 1
	var p := "%s/%03d%s.jpg" % [out, n, ("_" + tag) if tag != "" else ""]
	get_viewport().get_texture().get_image().save_jpg(p, 0.88)
	return p
func texts() -> String:
	var a := []
	_t(v(), a)
	return " | ".join(a)
func _t(nd: Node, a: Array):
	if nd is CanvasItem and not nd.is_visible_in_tree(): return
	if (nd is Label or nd is Button or nd is RichTextLabel) and nd.text.strip_edges() != "": a.append(("[%s]" % nd.text) if nd is Button else nd.text.replace("\n", " / "))
	for c in nd.get_children(): _t(c, a)
func say(s): 
	log_f.store_line(s); log_f.flush()
func state() -> String:
	var g = v().game
	var hs := []
	for th in g.thralls:
		if th.gone: continue
		var d: Vector2i = th.pos - g.hunter
		if absi(d.x)+absi(d.y) <= 9: hs.append("%s%s%s" % [th.kind.left(1), d, "LIT" if th.seen else ("lying" if th.lying else "")])
	return "T%d oil%d dread%d face%s flick%s ev=%s near=%s" % [g.turn, g.oil, g.dread, g.facing, v().flicker, v().turn_events, hs]
func settle():
	var k := 0
	while isroom() and v().busy and k < 4000:
		await get_tree().process_frame
		k += 1
	await frames(3)
func click(txt: String) -> bool:
	var b = _find(v(), txt)
	if b == null: return false
	b.pressed.emit()
	await frames(4)
	return true
func _find(nd: Node, txt: String):
	if nd is CanvasItem and not nd.is_visible_in_tree(): return null
	if nd is Button and (nd.text.to_upper().begins_with(txt.to_upper()) or nd.name.to_upper().begins_with(txt.to_upper())): return nd
	for c in nd.get_children():
		var r = _find(c, txt)
		if r != null: return r
	return null
func run():
	while not isroom():
		await frames(10)
		if v() != null and v().get_node_or_null("StudioSplash") != null:
			var sp = v().get_node("StudioSplash")
			if sp.has_signal("dismissed") and not sp.finished:
				if n == 0: await shot("splash")
				var e := InputEventMouseButton.new(); e.button_index = 1; e.pressed = true; e.position = Vector2(200,400)
				Input.parse_input_event(e)
				await frames(3)
				e = e.duplicate(); e.pressed = false; Input.parse_input_event(e)
	await frames(10)
	say("ready " + texts())
	await shot("title")
	if mode == "auto": await auto()
	else: await man()
	get_tree().quit()
func dismiss():
	for i in 6:
		if v().modal == null or v().card_ok == null or v().end_screen != null: return
		say("  CARD: " + texts().left(500))
		await shot("card")
		v().card_ok.pressed.emit()
		await frames(5)
func auto():
	var nights := int(OS.get_environment("NIGHTS"))
	await click("BEGIN")
	for k in nights:
		await frames(5)
		await dismiss()
		say("== night seed %d" % v().game.seed)
		var g = v().game
		await shot("start")
		var guard := 0
		while not v().game.over() and guard < 170:
			guard += 1
			var c: String = (load("res://tools/eyes/pilot.gd") if OS.get_environment("PILOT") == "1" else ft).choose(v().game)
			v().act(c)
			await settle()
			if not v().game.over():
				var ev = v().turn_events
				say("%s %s :: %s" % [c, state(), v().status_label.text])
				if guard % 4 == 0 or ev.any(func(x): return x in ["horror","crouch","lunge","torn_free","rose","stalker_moved","panic","toll","flicker","recoiled","hook_hit","roused"]) :
					await shot("t%d_%s" % [v().game.turn, "_".join(ev)])
				await dismiss()
		await frames(30)
		say("END " + state() + " " + texts().left(900))
		await shot("end")
		if k < nights - 1:
			if not await click("ONE MORE"):
				say("no one more button")
				return
			await frames(20)
			while not isroom(): await frames(5)
func man():
	var i := 0
	while true:
		var p := out + "/cmd_%03d" % i
		while not FileAccess.file_exists(p + ".go"): await frames(4)
		var cs := FileAccess.get_file_as_string(p + ".go").strip_edges().split("\n")
		var res := []
		for c in cs:
			c = c.strip_edges()
			if c == "": continue
			if c == "quit": return
			elif c == "shot": pass
			elif c.begins_with("click "): res.append("click " + str(await click(c.substr(6))))
			elif c == "ok":
				if v().card_ok != null: v().card_ok.pressed.emit()
				await frames(5)
			elif c.begins_with("light "): v()._set_lantern(int(c.substr(6)))
			elif c.begins_with("wait "): await get_tree().create_timer(float(c.substr(5))).timeout
			else:
				var t1: int = v().game.turn
				v().act(c)
				await settle()
				res.append("%s :: %s :: %s" % [c, state(), v().status_label.text])
				if v().modal != null or v().game.over(): 
					await frames(20)
					break
		await frames(6)
		var sp = await shot("m")
		var f := FileAccess.open(p + ".tmp", FileAccess.WRITE)
		f.store_string("\n".join(res) + "\n" + sp + "\nTXT " + texts().left(1400))
		f.close()
		say("\n".join(res))
		DirAccess.rename_absolute(p + ".tmp", p + ".done")
		i += 1
