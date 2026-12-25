extends SceneTree
## Oil caches must be drawn in first person, not only on the chart (fresh-eyes review of #88).
##   LM_NIGHT=5 xvfb-run -a godot --audio-driver Dummy --path . --rendering-driver opengl3 --script tools/cache_view_check.gd
## Seen failing on 6c4484c (flask props were built from room.oil_flasks only), passing after the fix.
func _init():
	var v = load("res://scenes/fp_room.tscn").instantiate()
	get_root().add_child(v)
	for i in 30:
		await process_frame
	if v.game == null:
		v._begin()
		for i in 10:
			await process_frame
	var ok = not v.game.caches.is_empty()
	for q in v.game.caches:
		ok = ok and v.flask_nodes.has(q)
	print("CACHE VIEW ", "PASS" if ok else "FAIL", " caches=", v.game.caches.keys(), " seed=", v.game.seed)
	quit()
