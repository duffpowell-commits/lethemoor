extends "res://scripts/fp_view.gd"
## Build-217 candidate acceptance captures (QA only; no save writes, nothing ships from tools/).
## Run with --capture at any phone size, e.g.
##   LM_PERF_QUALITY=HIGH xvfb-run -a -s "-screen 0 1080x1920x24" godot --audio-driver Dummy --path . \
##     --rendering-driver opengl3 --resolution 540x960 res://tools/acceptance_capture.tscn -- --capture
## Shots go to docs/renders/accept_<quality>_<w>x<h>_*.png; lines starting ACCEPT are the checks.
## 1. Title: build stamp + quiet Report-a-bug link fit on screen, overlap nothing, link >= 44 px tall.
## 2. Letter gleam: shown at NORMAL on an unread seen page, hidden when hooded / read.
## 3. POUR/SPARK: a first-time (hints on, nothing seen) walk until POUR shows, then pour + spark,
##    logging which card is up each time a tool appears (does the OIL SLICK note explain it in time?).

var prefix := ""
var fails := 0


func _ok(name: String, cond: bool, detail: String = "") -> void:
	print("ACCEPT ", name, " ", "PASS" if cond else "FAIL", ("  " + detail) if detail != "" else "")
	if not cond:
		fails += 1


func _rect(c: Control) -> Rect2:
	return c.get_global_rect()


func _capture() -> void:
	for i in 10:
		await get_tree().process_frame
	prefix = "accept_" + perf.quality_name().to_lower() + "_" + str(get_window().size.x) + "x" + str(get_window().size.y) + "_"
	await _title_checks()
	if OS.get_environment("LM_ACCEPT_TITLE_ONLY") == "1":   # quick re-shoot of the title only
		print("ACCEPT CAPTURE ", "COMPLETE" if fails == 0 else "FAILED %d" % fails, " ", prefix)
		get_tree().quit(0 if fails == 0 else 1)
		return
	hints_on = true
	seen = {}
	_begin()
	for i in 10:
		await get_tree().process_frame
	if card_ok != null:
		print("ACCEPT INFO goal card GOT IT rect ", _rect(card_ok))
	while modal != null and card_ok != null:   # the fresh-save notes: put them away the way a player would
		await _press(card_ok)
		for i in 5:
			await get_tree().process_frame
	_open_menu()
	_ok("PAUSE HAS REPORT", menu_items.has("REPORT A BUG") and menu_items["REPORT A BUG"].is_visible_in_tree())
	await _shot(prefix + "pause")
	_close_menu()
	await _pour_spark_checks()   # a real opening first; the letter staging then moves you
	await _letter_checks()
	print("ACCEPT CAPTURE ", "COMPLETE" if fails == 0 else "FAILED %d" % fails, " ", prefix)
	get_tree().quit(0 if fails == 0 else 1)


func _title_checks() -> void:
	await _shot(prefix + "title")
	var screen := get_viewport().get_visible_rect()
	var link := _rect(title_report)
	var tag := _rect(title_build)
	_ok("TITLE BUILD TAG", title_build.text != "" and screen.encloses(tag), "'%s' %s" % [title_build.text, tag])
	_ok("TITLE LINK TARGET", screen.encloses(link) and link.size.y >= 44 and link.size.x >= 120, str(link))
	var others: Array = []
	for c in modal.get_children():
		if c is Control and c != title_report and c != title_build and c.visible and not (c is TextureRect) and not (c is ColorRect):
			others.append(c)
	var clash := ""
	for c: Control in others:
		var r := _rect(c)
		if r.size.x <= 0 or r.size.y <= 0:
			continue
		if r.intersects(link.grow(-1)) or r.intersects(tag.grow(-1)):
			clash += " " + str(c.get("text") if c.get("text") != null else c.name)
	_ok("TITLE NO OVERLAP", clash == "", clash)
	# the link really opens the report sheet on a tap, and closes cleanly
	await _press(title_report)
	_ok("TITLE LINK OPENS REPORT", report_sheet != null)
	if report_sheet:
		await _shot(prefix + "title_report")
		report_sheet.queue_free()
		report_sheet = null


func _letter_checks() -> void:
	# nearest letter, seen from up to 3 tiles back along the floor in front of its page
	var best := Vector2i(-1, -1)
	var from := Vector2i.ZERO
	var dir := Vector2i.ZERO
	for np: Vector2i in room.letters:
		var wall_dir := Vector2i.ZERO
		for d in [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]:
			if room.is_wall(np + d):
				wall_dir = d
				break
		for back in [2, 1]:   # NORMAL lights 2 tiles; a never-seen tile stays dark (fog is the rule)
			var ok := true
			for k in range(1, back + 1):
				if room.is_wall(np - wall_dir * k):
					ok = false
			if ok:
				if best.x < 0 or back > (from - best).length():
					best = np
					from = np - wall_dir * back
					dir = wall_dir
				break
	if best.x < 0:
		_ok("LETTER STAGED", false)
		return
	game.hunter = from
	game.facing = dir
	game.dead = false
	game.escaped = false
	game.rang = false
	if modal != null:
		modal.queue_free()
		modal = null
		card_ok = null
	for th in game.thralls:   # staging: nothing in the way of the look
		th.gone = true
	for setting in [Fog.Lantern.HOODED, Fog.Lantern.NORMAL, Fog.Lantern.BRIGHT]:
		game.set_lantern(setting)
		game.fog.update(game.lights())
		_place_cam(_cam_pos(game.hunter, dir), _yaw(dir))
		_refresh()
		await get_tree().process_frame
		var g: MeshInstance3D = letter_gleams[best]
		var names := {Fog.Lantern.HOODED: "hooded", Fog.Lantern.NORMAL: "normal", Fog.Lantern.BRIGHT: "bright"}
		await _shot(prefix + "letter_" + names[setting])
		var lit_ok: bool = game.fog.get_state(best) != Fog.DARK
		if setting == Fog.Lantern.HOODED:
			_ok("LETTER GLEAM HOODED HIDDEN", not g.visible)
		elif setting == Fog.Lantern.NORMAL:
			_ok("LETTER GLEAM NORMAL SHOWN", lit_ok and g.visible and (g.material_override as StandardMaterial3D).albedo_color.a > 0.1, "dist=%d a=%.2f" % [(best - from).length(), (g.material_override as StandardMaterial3D).albedo_color.a])
	# reading it (rules unchanged: still BRIGHT + standing on it) puts the gleam out
	game.letters_read.append(best)
	game.set_lantern(Fog.Lantern.NORMAL)
	_refresh()
	await get_tree().process_frame
	_ok("LETTER GLEAM GONE WHEN READ", not letter_gleams[best].visible)
	game.letters_read.erase(best)
	game.set_lantern(Fog.Lantern.NORMAL)
	_refresh()


func _card_id() -> String:
	if modal == null or card_ok == null:
		return ""
	for c in modal.find_children("*", "Label", true, false):
		if (c as Label).text.length() > 3 and c.text != "FIELD NOTE":
			return c.text
	return "?"


func _pour_spark_checks() -> void:
	# a fresh night's opening, the way a newcomer plays it: first_timer pilot, hints on, every card
	# read (GOT IT pressed). Stop when POUR first shows.
	var pilot = load("res://tools/eyes/first_timer.gd")
	var pour_turn := -1
	var card_when_pour := ""
	var slick_turn := -1
	for i in 80:
		if game.over():
			break
		if modal != null and card_ok != null:
			var cid := _card_id()
			if cid == "OIL SLICK" and slick_turn < 0:
				slick_turn = game.turn
				await _shot(prefix + "slick_card")
			await _press(card_ok)
			continue
		if item_buttons.pour.visible and pour_turn < 0:
			pour_turn = game.turn
			card_when_pour = _card_id()
			await _shot(prefix + "pour_appears")
			break
		await act(pilot.choose(game))
		for k in 5:
			await get_tree().process_frame
		if item_buttons.pour.visible and pour_turn < 0:
			pour_turn = game.turn
			card_when_pour = _card_id()
			await _shot(prefix + "pour_appears")
			if modal != null and card_ok != null:
				if _card_id() == "OIL SLICK" and slick_turn < 0:
					slick_turn = game.turn
			break
	print("ACCEPT INFO pour_turn=", pour_turn, " card_at_pour='", card_when_pour, "' slick_card_turn=", slick_turn, " over=", game.over())
	# let any queued cards show; note where OIL SLICK lands relative to POUR
	for i in 6:
		if modal != null and card_ok != null:
			var cid := _card_id()
			print("ACCEPT INFO card after pour shown: '", cid, "' turn ", game.turn)
			if cid == "OIL SLICK" and slick_turn < 0:
				slick_turn = game.turn
				await _shot(prefix + "slick_card")
			await _press(card_ok)
	_ok("POUR EXPLAINED SAME TURN", pour_turn < 0 or slick_turn == pour_turn, "pour %d slick card %d" % [pour_turn, slick_turn])
	if pour_turn < 0 or game.over():
		print("ACCEPT INFO night ended before POUR could be exercised")
		return
	# make sure there's floor ahead to pour on, then POUR (real tap) and look for SPARK + its text
	for k in 4:
		if not room.is_wall(game.hunter + game.facing):
			break
		await act("right")
	var oil0: int = game.oil
	await _press(item_buttons.pour)
	if modal != null and card_ok != null:
		print("ACCEPT INFO card after first POUR: '", _card_id(), "'")
		if _card_id() == "OIL SLICK" and slick_turn < 0:
			slick_turn = game.turn
		await _shot(prefix + "after_pour_card")
		await _press(card_ok)
	await _shot(prefix + "after_pour")
	_ok("POUR COSTS 3", oil0 - game.oil >= 3, "oil %d -> %d" % [oil0, game.oil])
	_ok("SPARK SHOWN AFTER POUR", item_buttons.spark.visible)
	var sp := _rect(item_buttons.spark)
	var po := _rect(item_buttons.pour)
	_ok("SPARK/POUR ON SCREEN, APART", get_viewport().get_visible_rect().encloses(sp) and not sp.intersects(po), "spark %s pour %s" % [sp, po])
	_ok("SPARK LABEL", "SPARK" in item_buttons.spark.text and "1 oil" in item_buttons.spark.text, item_buttons.spark.text.replace("\n", " / "))
	_ok("POUR LABEL", "POUR" in item_buttons.pour.text and "3 oil" in item_buttons.pour.text, item_buttons.pour.text.replace("\n", " / "))
	if not game.over():
		await act("back")
		await _press(item_buttons.spark)
		if modal != null and card_ok != null:
			print("ACCEPT INFO card after SPARK: '", _card_id(), "'")
			await _press(card_ok)
		await _shot(prefix + "after_spark")
