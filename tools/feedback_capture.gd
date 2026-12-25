extends "res://scripts/fp_view.gd"
## Before/after shots for the Dec 2 physical-playtest pass (QA only; nothing ships from tools/).
## Same handmade night (seed 0), same tiles and facings, so a base build and this build compare 1:1.
##   LM_SHOT_TAG=after xvfb-run -a -s "-screen 0 1080x1920x24" godot --audio-driver Dummy --path . \
##     --rendering-driver opengl3 --resolution 540x960 res://tools/feedback_capture.tscn -- --capture
## Shots: docs/renders/feedback247/<tag>_*.png. Lines starting FB are checks.

var tag := "after"


func _fb(name: String) -> void:
	await _shot("feedback247/%s_%s" % [tag, name])


func _pose_at(p: Vector2i, f: Vector2i) -> void:
	game.hunter = p
	game.facing = f
	game.fog.update(game.lights())
	_place_cam(_cam_pos(game.hunter, game.facing), _yaw(game.facing))
	_refresh()
	for i in 6:
		await get_tree().process_frame


func _capture() -> void:
	tag = OS.get_environment("LM_SHOT_TAG") if OS.get_environment("LM_SHOT_TAG") != "" else "after"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs/renders/feedback247"))
	hints_on = false
	_begin()
	for i in 10:
		await get_tree().process_frame
	while modal != null and card_ok != null:
		await _press(card_ok)
		for i in 5:
			await get_tree().process_frame
	# 1. where the night starts: harbor decking underfoot, both hands
	await _pose_at(room.hunter, game.facing)
	await _fb("start")
	# 2. a stone corridor at NORMAL flame (the floor most of the night is spent on)
	await _pose_at(Vector2i(13, 7), Vector2i.UP)
	await _fb("corridor")
	await _pose_at(Vector2i(6, 18), Vector2i.UP)
	await _fb("floor_near")
	# 3. hook in hand: both hands, one character
	game.hook_wear = Night.HOOK_WEAR
	await _pose_at(Vector2i(6, 18), Vector2i.RIGHT)
	await _fb("hands_hook")
	# 4. a thrall two tiles ahead, then crouched (the tell)
	var ti := -1
	for i in game.thralls.size():
		if game.thralls[i].kind == "thrall" and not game.thralls[i].get("lying", false):
			ti = i
			break
	game.thralls[ti].pos = Vector2i(8, 18)
	thrall_nodes[ti].position = _w(game.thralls[ti].pos)
	await _pose_at(Vector2i(6, 18), Vector2i.RIGHT)
	for k in 20:
		await get_tree().process_frame
	await _fb("thrall")
	game.thralls[ti].crouched = true
	for k in 10:
		await get_tree().process_frame
	await _fb("thrall_crouch")
	game.thralls[ti].crouched = false
	# 5. the hook, twice: down, then down for good
	if true:
		game.thralls[ti].pos = Vector2i(7, 18)
		thrall_nodes[ti].position = _w(game.thralls[ti].pos)
		await _pose_at(Vector2i(6, 18), Vector2i.RIGHT)
		act("hook")
		while busy:
			await get_tree().process_frame
		await _fb("hook_down")
		game.thralls[ti].pos = Vector2i(7, 18)
		thrall_nodes[ti].position = _w(game.thralls[ti].pos)
		act("hook")
		while busy:
			await get_tree().process_frame
		for k in 60:
			await get_tree().process_frame
		await _fb("hook_felled")
		print("FB FELLED ", "PASS" if game.thralls[ti].get("felled", false) and thrall_nodes[ti].visible else "FAIL")
	print("FB CAPTURE COMPLETE ", tag)
	get_tree().quit(0)
