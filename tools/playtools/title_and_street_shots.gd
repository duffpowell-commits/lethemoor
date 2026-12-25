extends Node
## throwaway: the title, then both street nights, to look at. args: w h deeper
func _ready():
	var a := OS.get_cmdline_user_args()
	_go.call_deferred(a[0], a.size() > 1)
func _shot(n):
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/%s.png" % n)
func _go(tag, deeper):
	var tree := get_tree()
	get_parent().remove_child(self); tree.root.add_child(self); tree.current_scene = null
	if deeper:
		var c := ConfigFile.new(); c.set_value("record","data",{"nights":2,"rung":1,"best":"B","best_deep":"","unlocked":["deeper"]}); c.save("user://lethemoor.cfg")
	tree.change_scene_to_file("res://scenes/fp_room.tscn")
	await tree.create_timer(3.0).timeout
	await _shot(tag + "_title")
	if deeper:
		tree.quit(); return
	var Run = load("res://scripts/street/street_run.gd")
	for ch in [1, 4]:
		Run.reset(); Run.chapter = ch
		tree.change_scene_to_file("res://scenes/street_night.tscn" if ResourceLoader.exists("res://scenes/street_night.tscn") else Run.STREET)
		await tree.create_timer(6.0).timeout
		var s = tree.current_scene
		if ch == 1:
			s.game.hook_wear = 6
			s.game.chalk[s.game.hunter] = s.game.facing
			s.game.thralls[0].pos = s.game.hunter + s.game.facing * 2
			s._refresh()
		else:
			s.game.hunter = s.room.letters[0]
			s._place_cam(s._cam_pos(s.game.hunter, s.game.facing), s._yaw(s.game.facing))
			s._refresh()
		await tree.create_timer(1.0).timeout
		await _shot(tag + "_night%d" % ch)
	tree.quit()
