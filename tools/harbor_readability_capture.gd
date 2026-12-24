extends "res://scripts/fp_view.gd"
## Staged visual QA only; use this script's scene with --capture. No save writes.
func _pick_night() -> int:
	return 3

func _capture() -> void:
	for i in 10:
		await get_tree().process_frame
	hints_on = false
	_begin()
	if modal != null:
		modal.queue_free()
		modal = null
	var prefix := "readability_" + perf.quality_name().to_lower() + "_" + str(get_window().size.x) + "x" + str(get_window().size.y) + "_"
	for kind in ["boat", "door", "pots"]:
		var found := false
		for p: Vector2i in landmarks:
			if landmarks[p] != kind and kind != "boat":
				continue
			for d: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
				if not room.is_wall(p + d) or room.is_wall(p - d):
					continue
				game.hunter = p - d if room.is_wall(p - d * 2) else p - d * 2
				game.facing = d
				game.set_lantern(Fog.Lantern.BRIGHT)
				game.fog.update(game.lights())
				_place_cam(_cam_pos(game.hunter, d), _yaw(d))
				_refresh()
				var fixture: MeshInstance3D = harbor_fixtures[p]
				var previous := fixture.mesh
				if landmarks[p] != kind:
					var staged := Harbor.landmark(kind)
					fixture.mesh = staged.mesh
					staged.free()
				await _shot(prefix + kind)
				fixture.mesh = previous
				found = true
				break
			if found:
				break
		print("LANDMARK ", kind, " captured=", found)
	for setting in [Fog.Lantern.HOODED, Fog.Lantern.NORMAL, Fog.Lantern.BRIGHT]:
		game.set_lantern(setting)
		game.fog.update(game.lights())
		_refresh()
		await _shot(prefix + "lantern_" + str(setting))
	game.oil = 3
	game.fog.update(game.lights())
	_refresh()
	await _shot(prefix + "low_oil")
	_open_menu()
	menu_items["MOVE BUTTONS"].pressed.emit()
	menu_items["MAP"].pressed.emit()
	await _shot(prefix + "menu_access")
	_close_menu()
	await _shot(prefix + "pad_north_up")
	print("READABILITY CAPTURE COMPLETE ", prefix)
	get_tree().quit()
