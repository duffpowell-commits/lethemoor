extends Node
## throwaway: thralls in One Night against stone and against a black street, plus down and felled
func _ready(): _go.call_deferred()
func _shot(n):
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/tv_%s.png" % n)
func _go():
	var tree := get_tree()
	get_parent().remove_child(self); tree.root.add_child(self); tree.current_scene = null
	var F = load("res://scripts/fp_view.gd")
	F.title_done = true
	tree.change_scene_to_file("res://scenes/fp_room.tscn")
	await tree.create_timer(2.5).timeout
	var s = tree.current_scene
	s.hints_on = false
	if s.modal: s.modal.queue_free(); s.modal = null
	var g = s.game
	# longest straight run from anywhere = a black street behind it
	var best := 0; var at := Vector2i.ZERO; var dir := Vector2i.ZERO
	for y in s.room.size.y:
		for x in s.room.size.x:
			var p := Vector2i(x, y)
			if s.room.is_wall(p): continue
			for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				var n := 0
				while not s.room.is_wall(p + d * (n + 1)): n += 1
				if n > best: best = n; at = p; dir = d
	g.hunter = at; g.facing = dir; g.oil = 60
	for i in g.thralls.size(): g.thralls[i].gone = i > 0
	g.thralls[0].lying = false; g.thralls[0].kind = "thrall"
	s._place_cam(s._cam_pos(at, dir), s._yaw(dir))
	for pic in [["far", 3, 2], ["near", 2, 1], ["close", 1, 1]]:
		g.thralls[0].pos = at + dir * pic[1]
		g.set_lantern(pic[2])
		s._refresh()
		s.thrall_nodes[0].position = s._w(g.thralls[0].pos)
		await tree.create_timer(1.2).timeout
		await _shot(pic[0])
	g.thralls[0].pos = at + dir * 2
	g.thralls[0].felled = true; g.thralls[0].gone = true
	s._refresh(); s.thrall_nodes[0].position = s._w(g.thralls[0].pos)
	await tree.create_timer(3.0).timeout
	await _shot("felled")
	tree.quit()
