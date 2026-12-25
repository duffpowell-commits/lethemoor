extends Node
var out := "/tmp/play/stage/"
func v(): return get_tree().current_scene
func frames(k):
	for i in k: await get_tree().process_frame
func _ready(): run.call_deferred()
func corridor(L: int) -> Array:
	var r = v().room
	for y in r.size.y: for x in r.size.x:
		for d: Vector2i in [Vector2i(1,0), Vector2i(0,1), Vector2i(-1,0), Vector2i(0,-1)]:
			var ok := true
			for k in L:
				var p: Vector2i = Vector2i(x,y) + d*k
				if r.is_wall(p) or r.bells.has(p): ok = false; break
			if ok: return [Vector2i(x,y), d]
	return []
func shot(n):
	await frames(4); await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + n + ".png")
func lit(ps, k := 1.0):
	for p in ps:
		if v().tile_nodes.has(p): v().tile_nodes[p].material_override = v()._tile_mat(v().tile_tex[p], v().tile_base[p], k)
func hide_all():
	for i in v().thrall_nodes.size(): v().thrall_nodes[i].visible = false
	for d in [v().chalk_nodes, v().flask_nodes, v().hook_nodes, v().print_nodes]:
		for k in d: d[k].visible = false
func face(node, dir: Vector2i):
	node.rotation.y = atan2(float(dir.x), float(dir.y))
func omni(pos, col, e, r):
	var l := OmniLight3D.new(); l.light_color = col; l.light_energy = e; l.omni_range = r; l.shadow_enabled = true; l.position = pos; v().add_child(l); return l
func rig(who, h, pos, dir, st, sp := 0.0, dread := true):
	var R = load("res://scripts/rig_horror.gd")
	var b = R.make(who, h)
	v().add_child(b); b.position = pos; face(b, dir)
	if dread and b.has_method("dread") or true: 
		if dread: R.dread(b)
	for c in b.skeleton.get_children():
		if c.get("veil") != null: c.local = c.local.scaled_local(Vector3(0.8,0.86,0.8))
	b.set_state(st); b.player.speed_scale = 1.0
	if b.look: b.look.target = null
	b.player.advance(sp)
	return b
func put(at, f, setting := 1):
	var g = v().game
	g.hunter = at; g.facing = f; g.setting = setting
	g.fog.update(g.lights())
	v()._place_cam(v()._cam_pos(at, f), v()._yaw(f)); v()._refresh(); hide_all()
func w(p): return v()._w(p)
func run():
	DirAccess.make_dir_recursive_absolute(out)
	while v() == null or v().name != "FpRoom": await frames(5)
	await frames(10)
	if v().title_begin: v().title_begin.pressed.emit()
	await frames(5)
	for i in 5:
		if v().modal and v().card_ok: v().card_ok.pressed.emit()
		await frames(3)
	v().set_process(true)
	var which := OS.get_environment("STAGE")
	await Callable(self, which).call()
	get_tree().quit()
func hud(txt, oil, dread):
	if v().vm_glow and not v().vm_glow.has_meta("fx"):
		v().vm_glow.set_meta("fx", 1)
		var im := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y in 64: for x in 64:
			var q: float = clampf(1.0 - Vector2(x-31.5, y-31.5).length()/31.0, 0.0, 1.0)
			im.set_pixel(x, y, Color(1.0*q*q, 0.62*q*q, 0.24*q*q, q*q))
		var m: StandardMaterial3D = v().vm_glow.material_override.duplicate()
		m.albedo_texture = ImageTexture.create_from_image(im); m.albedo_color = Color(0.9,0.8,0.65)
		v().vm_glow.material_override = m
	v().game.oil = oil; v().game.dread = dread; v()._refresh_hud(); v().status_label.text = txt
	if v().has_node("x"): pass
	for b in [v().oil_bar, v().dread_bar]: b.queue_redraw()
func firstsight():
	var c = corridor(8); var a: Vector2i = c[0]; var d: Vector2i = c[1]
	put(a, d); 
	var ps := []
	for k in 5: for s in range(-1,2): ps.append(a + d*k + Vector2i(d.y, d.x)*s)
	lit(ps)
	rig("rig_nightmare", 1.86, w(a + d*3) + Vector3(0,0,0), -d, "idle", 0.9)
	var back = w(a + d*4) + Vector3(0, 1.9, 0)
	omni(back, Color(0.45,0.62,0.75), 1.1, 3.2)
	hud("Something is standing at the edge of the light.", 71, 13)
	await frames(20); hud("Something is standing at the edge of the light.", 71, 13); await shot("firstsight")
func queue():
	var c = corridor(9); var a: Vector2i = c[0]; var d: Vector2i = c[1]
	put(a, d, 1)
	var ps := []
	for k in 10: for s in range(-1,2): ps.append(a + d*k + Vector2i(d.y, d.x)*s)
	lit(ps)
	var who := ["rig_dockwoman","rig_nightmare","rig_hooded"]
	var side := Vector3(-d.y, 0, d.x)
	for k in range(0, 14):
		var off: float = 0.31 if k % 2 == 0 else -0.31
		var b = rig(who[(k*2+k/3) % 3], [1.55,1.7,1.62][k%3], w(a) + Vector3(d.x,0,d.y)*(1.9 + (k/2)*0.95 + (k%2)*0.4) + side*off, -d, "idle", 0.37*k)
		b.rotation.y += -0.5*signf(off) * (1 if d.x != 0 else 1)
	omni(w(a+d*8)+Vector3(0,2.0,0), Color(0.5,0.66,0.8), 1.6, 5.5)
	omni(w(a+d*4)+Vector3(0,2.5,0), Color(0.45,0.6,0.75), 0.7, 3.5)
	await frames(20); hud("You stop. They stop. No hand is raised.", 38, 0); await shot("queue")
func lamps():
	var c = corridor(8); var a: Vector2i = c[0]; var d: Vector2i = c[1]
	put(a, d, 0)
	var H = load("res://scripts/harbor_geometry.gd")
	var ps := []
	for k in range(2,8): for s in range(-1,2): ps.append(a + d*k + Vector2i(d.y, d.x)*s)
	lit(ps)
	var side := Vector3(-d.y, 0, d.x)
	for q in [[4, 1.0],[7,0.6]]:
		var post := MeshInstance3D.new(); post.mesh = H.lamp_mesh(); v().add_child(post); post.position = w(a+d*q[0]) + side*(-0.33)
		var top: float = post.mesh.get_aabb().end.y
		omni(post.position + Vector3(0, top-0.25, 0), Color(1.0,0.72,0.36), 5.0*q[1], 5.0)
		var g := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.07; sm.height=0.16; g.mesh = sm
		var m := StandardMaterial3D.new(); m.shading_mode = 0; m.albedo_color = Color(2.2,1.6,0.8); g.material_override = m; v().add_child(g); g.position = post.position + Vector3(0, top-0.25, 0)
	rig("rig_dockwoman", 1.62, w(a+d*3) + side*0.16 + Vector3(d.x,0,d.y)*0.25, d, "idle", 0.4)
	rig("rig_hooded", 1.76, w(a+d*7) + side*0.15, d, "idle", 1.1)
	await frames(20); hud("The lamps are lit. You did not light them.", 52, 24); await shot("lamps")
func bell():
	var g = v().game; var b: Vector2i = g.room.bells[0]
	var best: Array = []
	for d: Vector2i in [Vector2i(1,0), Vector2i(0,1), Vector2i(-1,0), Vector2i(0,-1)]:
		var k := 1
		while not g.room.is_wall(b - d*k): k += 1
		if best.is_empty() or k-1 > best[1]: best = [d, k-1]
	var n: int = mini(best[1], 4); var at: Vector2i = b - best[0]*n
	print("bell dist ", n, " run ", best[1])
	put(at, best[0]); hud("The bell tolls, ahead of you.", 48, 6); await frames(15); hud("The bell tolls, ahead of you.", 48, 6); await shot("bell_before")
	var node = v().harbor_fixtures[b]; node.visible = true
	lit([b, b+best[0], b-best[0]] , 0.55)
	var H = load("res://scripts/harbor_geometry.gd")
	omni(w(b)+Vector3(0,2.55,0) + Vector3(best[0].x,0,best[0].y)*0.25, Color(1.0,0.74,0.4), 3.0, 3.2)
	omni(w(b)-Vector3(best[0].x,0,best[0].y)*1.0+Vector3(0,2.6,0), Color(0.45,0.62,0.8), 0.9, 2.6)
	await frames(10); hud("The bell tolls, ahead of you. It is still swinging.", 48, 6); await shot("bell_after")
