extends Node3D
## The room between the two nights, and the last card. One table, one lamp, one window.
## The ferryman is never drawn here: his own model isn't in this repo, so he sits back out of the light.
## Tap to go on. Nothing in here can hurt you.

const UI = preload("res://scripts/ui_style.gd")
const Run = preload("res://scripts/street/street_run.gd")
const Sound = preload("res://scripts/audio.gd")
const Hands = preload("res://scripts/hands.gd")
const Notice = preload("res://scripts/street/street_notice.gd")
const STREET := "res://scenes/street.tscn"
const TITLE := "res://scenes/street_title.tscn"
const UI_W := 540.0

## [words, what the room does]
const AFTER_ONE := [
	["The door is open before you reach it. It's warm inside.", ""],
	["“There you are,” the ferryman says. He moves a cup so you can put your lantern down.", ""],
	["“You rang it. I heard. I expect they all did.”", ""],
	["He unscrews the cap and fills your lantern, slowly. He doesn't spill any.", "fill"],
	["He lays your boathook across his knee and straightens it.", ""],
	["“There's one in Chapel Lane who doesn't care to be looked away from,” he says. “Light holds her, so long as you're looking. It's the dark she walks in.”", ""],
	["“Sleep. I'll wake you.”", ""],
	["THREE NIGHTS LATER", "later"],
	["The ferryman calls you to the window. Down the whole length of the quay, every lamp is burning.", ""],
	["“No one has tended those since the storm,” he says.", ""],
	["He fills your lantern right to the brim. “Keep it shut when you can. You've walked it before. You know the way.”", "fill"],
]
const AFTER_FOUR := {
	"coin": [
		["The room is warm. He has set out one cup.", ""],
		["You put the coin on the table.", "coin"],
		["The ferryman looks at it for a long time. He doesn't pick it up.", ""],
		["“That's old money,” he says. “Put it back where you found it.”", ""],
	],
	"hand": [
		["The room is warm. He has set out one cup.", ""],
		["There's a wet mark on your sleeve, in the shape of an open hand.", ""],
		["The ferryman looks at it for a long time.", ""],
		["“It'll dry,” he says.", ""],
	],
	"none": [
		["The room is warm. He has set out one cup.", ""],
		["“Which way did you come?” the ferryman asks. You tell him. By the lane.", ""],
		["He looks at the table for a long time.", ""],
		["“Then they let you by,” he says.", ""],
	],
}
const LAST := [
	["It's the first time he hasn't looked at you.", ""],
	["I walked all night among the patient, and took comfort that it was not me they waited for.", "journal"],
]

var lines: Array = []
var at := -1
var can_tap := false
var t := 0.0
var lamp: OmniLight3D
var flame: MeshInstance3D
var coin: MeshInstance3D
var halo: Sprite3D
var own: OmniLight3D
var fullness := 0.12           # your lantern's flame, 0..1
var quay: Node3D               # the lit lamps, seen through the window
var pane: StandardMaterial3D
var layer: CanvasLayer
var col: Control
var panel: ColorRect
var words: Label
var more: Label
var black: ColorRect
var fill_glow := 0.0
var asking := false
var filled := false


func _ready() -> void:
	_room()
	_hud()
	Notice.watch(self)
	Run.dawn = true
	Run.save()
	if Run.chapter == 1:
		lines = AFTER_ONE
	else:
		lines = AFTER_FOUR["coin" if Run.coin else ("hand" if Run.offered else "none")] + LAST
	Sound.hook_sfx("fire_loop", -80.0)
	var tw := create_tween()
	tw.tween_property(black, "color:a", 0.0, 1.4)
	await tw.finished
	if Run.asking:
		_ask()
	else:
		_next()


# ---------------------------------------------------------------- the room

func _mat(tex: String, c: Color, uv := Vector3.ONE, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	if tex != "":
		m.albedo_texture = load("res://assets/art/%s.png" % tex)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.albedo_color = c
	m.uv1_scale = uv
	m.roughness = rough
	m.metallic_specular = 0.25
	return m


func _box(size: Vector3, pos: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = m
	mi.position = pos
	add_child(mi)
	return mi


func _quad(size: Vector2, pos: Vector3, rot: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	mi.mesh = q
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	add_child(mi)
	return mi


## A thing turned on a lathe from (radius, height) points.
func _turned(profile: Array, m: Material, pos: Vector3) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 22
	for k in profile.size() - 1:
		for j in N:
			var a0 := TAU * j / N
			var a1 := TAU * (j + 1) / N
			var p: Array = []
			for q in [[profile[k], a0], [profile[k], a1], [profile[k + 1], a1], [profile[k], a0], [profile[k + 1], a1], [profile[k + 1], a0]]:
				p.append(Vector3(cos(q[1]) * q[0].x, q[0].y, sin(q[1]) * q[0].x))
			for v in p:
				st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.position = pos
	add_child(mi)
	return mi


func _room() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.006, 0.007, 0.01)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#26364a")
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_bloom = 0.06
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var cam := Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.fov = 52.0
	cam.position = Vector3(0, 1.42, 1.5)
	cam.rotation = Vector3(-0.3, 0.06, 0)
	add_child(cam)

	var wood := _mat("harbor_crate_wood", Color(0.62, 0.5, 0.4), Vector3(2, 2, 1), 0.7)
	_box(Vector3(1.7, 0.06, 1.05), Vector3(0, 0.76, 0), wood)
	for x in [-0.76, 0.76]:
		for z in [-0.44, 0.44]:
			_box(Vector3(0.07, 0.74, 0.07), Vector3(x, 0.37, z), wood)
	_quad(Vector2(6, 6), Vector3(0, 0, 0), Vector3(-PI / 2, 0, 0), _mat("harbor_crate_wood", Color(0.3, 0.25, 0.22), Vector3(5, 5, 1)))
	var paper := _mat("wall_paper", Color(0.5, 0.47, 0.42), Vector3(3, 2, 1))
	_quad(Vector2(6, 3.2), Vector3(0, 1.6, -2.1), Vector3.ZERO, paper)
	_quad(Vector2(6, 3.2), Vector3(-2.0, 1.6, 0), Vector3(0, PI / 2, 0), paper)
	_quad(Vector2(6, 3.2), Vector3(2.0, 1.6, 0), Vector3(0, -PI / 2, 0), paper)
	# his chair, pushed back a little from the light
	var dark := _mat("harbor_crate_wood", Color(0.34, 0.27, 0.22), Vector3(1, 1, 1))
	_box(Vector3(0.46, 0.05, 0.44), Vector3(0.1, 0.46, -0.98), dark)
	for x in [-0.1, 0.3]:
		_box(Vector3(0.05, 0.62, 0.05), Vector3(x, 0.78, -1.19), dark)
	for y in [0.74, 0.9, 1.05]:
		_box(Vector3(0.42, 0.05, 0.03), Vector3(0.1, y, -1.19), dark)

	# the window
	pane = StandardMaterial3D.new()
	pane.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pane.albedo_color = Color(0.3, 0.38, 0.42)
	_quad(Vector2(0.86, 1.0), Vector3(-0.78, 1.72, -2.08), Vector3.ZERO, pane)
	for x in [-1.22, -0.78, -0.34]:
		_box(Vector3(0.05, 1.08, 0.05), Vector3(x, 1.72, -2.05), dark)
	for y in [1.2, 1.72, 2.24]:
		_box(Vector3(0.94, 0.05, 0.05), Vector3(-0.78, y, -2.05), dark)
	quay = Node3D.new()
	add_child(quay)
	var fire := StandardMaterial3D.new()
	fire.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fire.albedo_color = Color(2.2, 1.5, 0.7)
	for k in 6:
		var far := 1.0 / (1.0 + k * 0.55)
		var dot := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.034 * far
		s.height = 0.085 * far
		dot.mesh = s
		dot.material_override = fire
		dot.position = Vector3(-1.13 + 0.62 * (1.0 - far), 1.45 + 0.2 * (1.0 - far), -2.04)
		quay.add_child(dot)
	quay.visible = false
	var day := OmniLight3D.new()
	day.light_color = Color(0.5, 0.62, 0.7)
	day.light_energy = 0.9
	day.omni_range = 3.0
	day.position = Vector3(-0.78, 1.7, -1.5)
	add_child(day)

	# the lamp hung over the table
	lamp = OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.72, 0.4)
	lamp.light_energy = 1.9
	lamp.omni_range = 4.2
	lamp.shadow_enabled = true
	lamp.position = Vector3(0.12, 1.74, -0.35)
	add_child(lamp)

	var tin := _mat("", Color(0.42, 0.44, 0.46), Vector3.ONE, 0.45)
	var cup := [Vector2(0.0, 0.004), Vector2(0.036, 0.0), Vector2(0.042, 0.01), Vector2(0.046, 0.085), Vector2(0.043, 0.085), Vector2(0.038, 0.012), Vector2(0.0, 0.012)]
	_turned(cup, tin, Vector3(0.2, 0.79, -0.28))
	if Run.chapter == 1:
		_turned(cup, tin, Vector3(-0.34, 0.79, 0.2))
	# your lantern
	if ResourceLoader.exists("res://assets/models/fp_lantern.glb"):
		var lan: Node3D = (load("res://assets/models/fp_lantern.glb") as PackedScene).instantiate()
		add_child(lan)
		var box := AABB()
		var first := true
		for m in lan.find_children("*", "MeshInstance3D", true, false):
			var b: AABB = m.global_transform * m.get_aabb()
			box = b if first else box.merge(b)
			first = false
		var k := 0.34 / maxf(box.size.y, 0.001)
		lan.scale = Vector3.ONE * k
		lan.position = Vector3(-0.08, 0.79 - box.position.y * k, 0.1)
		lan.rotation.y = 0.5
	flame = MeshInstance3D.new()
	var fm := SphereMesh.new()
	fm.radius = 0.016
	fm.height = 0.05
	flame.mesh = fm
	flame.material_override = fire
	flame.position = Vector3(-0.08, 0.93, 0.1)
	add_child(flame)
	# its light: you set it down nearly dry, and it comes up as he fills it
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.72, 0.34, 0.95))
	g.set_color(1, Color(1.0, 0.45, 0.12, 0.0))
	g.add_point(0.22, Color(1.0, 0.6, 0.22, 0.5))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	halo = Sprite3D.new()
	halo.texture = gt
	halo.pixel_size = 0.0036
	halo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	halo.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	halo.no_depth_test = true
	halo.shaded = false
	halo.position = flame.position
	add_child(halo)
	own = OmniLight3D.new()
	own.light_color = Color(1.0, 0.62, 0.28)
	own.omni_range = 1.3
	own.position = flame.position + Vector3(0, 0.05, 0.12)
	add_child(own)

	# the lamp over the table: a tin shade on a chain
	var shade := _turned([Vector2(0.03, 0.15), Vector2(0.05, 0.13), Vector2(0.2, 0.0), Vector2(0.19, 0.0), Vector2(0.045, 0.115)], tin, Vector3(0.12, 1.86, -0.35))
	shade.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
	_box(Vector3(0.008, 1.0, 0.008), Vector3(0.12, 2.5, -0.35), dark)
	var bulb := MeshInstance3D.new()
	var bm := SphereMesh.new()
	bm.radius = 0.035
	bm.height = 0.09
	bulb.mesh = bm
	bulb.material_override = fire
	bulb.position = Vector3(0.12, 1.86, -0.35)
	add_child(bulb)

	var gold := _mat("", Color("#d9b25a"), Vector3.ONE, 0.35)
	gold.metallic = 0.7
	gold.emission_enabled = true
	gold.emission = Color("#5a3d10")
	coin = _turned([Vector2(0, 0.008), Vector2(0.034, 0.008), Vector2(0.036, 0.004), Vector2(0.034, 0.0), Vector2(0, 0.0)], gold, Vector3(0.22, 0.79, 0.16))
	coin.visible = false


func _process(delta: float) -> void:
	t += delta
	fill_glow = maxf(0.0, fill_glow - delta * 0.4)
	lamp.light_energy = 1.9 + 0.07 * sin(t * 5.3) + 0.05 * sin(t * 11.0) + 0.5 * fill_glow
	fullness = move_toward(fullness, 1.0 if filled else 0.12, delta * 0.35)
	halo.modulate.a = fullness * (0.9 + 0.1 * sin(t * 7.0))
	own.light_energy = 1.1 * fullness * (0.92 + 0.08 * sin(t * 8.3))
	flame.scale = Vector3.ONE * (1.0 + fill_glow * 0.8 + 0.06 * sin(t * 9.0))
	if more:
		more.modulate.a = 0.7 + 0.3 * sin(t * 2.4) if can_tap and not asking else 0.0


# ---------------------------------------------------------------- the words

func _hud() -> void:
	layer = CanvasLayer.new()
	add_child(layer)
	col = Control.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.theme = UI.theme()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(col)
	panel = ColorRect.new()
	panel.color = Color(0.02, 0.026, 0.04, 0.93)
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_top = -236
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(panel)
	var rule := ColorRect.new()
	rule.color = UI.BRASS_DIM
	rule.set_anchors_preset(Control.PRESET_TOP_WIDE)
	rule.offset_bottom = 1
	panel.add_child(rule)
	words = _label("", 25, UI.TEXT, UI.body())
	words.set_anchors_preset(Control.PRESET_FULL_RECT)
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	words.offset_left = 30
	words.offset_right = -30
	words.offset_top = 14
	words.offset_bottom = -46
	panel.add_child(words)
	more = _label("TAP TO GO ON", 14, UI.DIM, UI.head())
	more.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	more.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	more.offset_top = -40
	panel.add_child(more)
	black = ColorRect.new()
	black.color = Color(0.008, 0.01, 0.018, 1.0)
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(black)


func _label(text: String, size: int, color: Color, font: Font) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_override("font", font)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	return l


func _unhandled_input(event: InputEvent) -> void:
	var tap: bool = (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
			or (event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ENTER, KEY_SPACE])
	if tap and can_tap and not asking:
		_next()


func _next() -> void:
	can_tap = false
	at += 1
	if at >= lines.size():
		if Run.chapter == 1:
			Run.chapter = 4
			Run.dawn = false
			var t = Run.save()
			await _dark(1.0)
			await Notice.kept(self, t, Run.save, "This browser didn't save your place.")       # the second night opens once it's stored that you got to it
			if not is_inside_tree():
				return
			get_tree().change_scene_to_file(STREET)
		else:
			_ask()
		return
	var line: Array = lines[at]
	match line[1]:
		"later":
			await _dark(1.0)
			quay.visible = true
			filled = false
			pane.albedo_color = Color(0.03, 0.045, 0.07)
			words.text = ""
			var l := _label(line[0], 28, UI.AMBER, UI.head())
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.set_anchors_preset(Control.PRESET_CENTER)
			l.custom_minimum_size.x = 480
			l.position = Vector2(-240, -20)
			black.add_child(l)
			await get_tree().create_timer(1.6).timeout
			l.queue_free()
			var tw := create_tween()
			tw.tween_property(black, "color:a", 0.0, 1.2)
			await tw.finished
			_next()
			return
		"fill":
			fill_glow = 1.0
			filled = true
			Sound.hook_sfx("pour", -12.0, 1.2)
		"coin":
			coin.visible = true
			Sound.hook_sfx("hook_found", -10.0, 1.6)
		"journal":
			words.add_theme_font_override("font", UI.italic())
			words.add_theme_color_override("font_color", Color("#cbb68c"))
	words.text = line[0]
	words.modulate.a = 0.0
	var fade := create_tween()
	fade.tween_property(words, "modulate:a", 1.0, 0.45)
	await get_tree().create_timer(0.5).timeout
	can_tap = true


func _dark(secs: float) -> void:
	var tw := create_tween()
	tw.tween_property(black, "color:a", 1.0, secs)
	await tw.finished


# ---------------------------------------------------------------- three questions

var ask_box: VBoxContainer
var ask_buttons := {}


func _ask() -> void:
	asking = true
	await _dark(0.8)
	panel.visible = false
	ask_box = VBoxContainer.new()
	ask_box.add_theme_constant_override("separation", 16)
	ask_box.theme = UI.theme()
	ask_box.set_anchors_preset(Control.PRESET_CENTER)
	ask_box.custom_minimum_size.x = 460
	layer.add_child(ask_box)
	Run.asking = true
	await _answered()


## The first question that has no answer yet. Each answer is kept, so closing the app loses none of them.
func _ask_next() -> void:
	if Run.scarier == "":
		_question("Which night scared you more?", [["THE FIRST NIGHT", "first"], ["THE NIGHT THE LAMPS WERE LIT", "lamps"], ["NEITHER", "neither"]], func(v): Run.scarier = v; _answered())
	elif Run.fun == 0:
		var nums := []
		for i in range(1, 11):
			nums.append([str(i), str(i)])
		_question("How good was it?  1 is dull, 10 is great.", nums, func(n): Run.fun = int(n); _answered())
	elif Run.again == "":
		_question("Would you walk another night?", [["YES", "yes"], ["NO", "no"]], func(a): Run.again = a; _log_answers(); _answered())
	else:
		_thanks()


## The next question is what tells you that your answer counted, so it waits until the answer is stored.
func _answered() -> void:
	for b in ask_buttons.values():
		b.disabled = true
	await Notice.kept(self, Run.save(), Run.save, "This browser didn't save that answer." if Run.scarier != "" else "This browser didn't save your place.")
	if is_inside_tree():
		_ask_next()


func _log_answers() -> void:
	var cfg := ConfigFile.new()      # a copy stays on the phone
	cfg.load("user://lethemoor.cfg")
	var all: Array = cfg.get_value("street", "answers", [])
	all.append(Run.summary())
	cfg.set_value("street", "answers", all)
	cfg.save("user://lethemoor.cfg")


func _question(q: String, opts: Array, cb: Callable) -> void:
	for c in ask_box.get_children():
		c.queue_free()
	ask_buttons = {}
	var l := _label(q, 27, UI.TEXT, UI.body())
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ask_box.add_child(l)
	var holder: Container = ask_box
	if opts.size() > 4:
		holder = GridContainer.new()
		holder.columns = 5
		holder.add_theme_constant_override("h_separation", 8)
		holder.add_theme_constant_override("v_separation", 8)
		ask_box.add_child(holder)
	for o in opts:
		var b := Button.new()
		b.text = o[0]
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(85 if opts.size() > 4 else 460, 72)
		b.add_theme_font_size_override("font_size", 19)
		b.pressed.connect(cb.bind(o[1]))
		holder.add_child(b)
		ask_buttons[o[1]] = b
	_centre()


func _centre() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return
	ask_box.size.y = 0
	await get_tree().process_frame
	if not is_inside_tree():
		return
	ask_box.position = (get_viewport().get_visible_rect().size - ask_box.size) / 2.0


func _thanks() -> void:
	for c in ask_box.get_children():
		c.queue_free()
	ask_buttons = {}
	var l := _label("Thank you. Send your answers to Duff.", 27, UI.TEXT, UI.body())
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ask_box.add_child(l)
	var note := _label("They say which night, your score, how long each took and what phone this is. Nothing is sent until you send it.", 17, UI.DIM, UI.italic())
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for o in [["TEXT THEM", func():
				OS.shell_open("sms:?&body=" + Run.summary().uri_encode())
				note.text = "Pick Duff in your messages, then send."],
			["COPY THEM", func():
				DisplayServer.clipboard_set(Run.summary())
				note.text = "Copied. Paste it in a message to Duff."],
			["BACK TO THE START", func():
				for x in ask_buttons.values():
					x.disabled = true
				await Notice.kept(self, Run.forget(), Run.forget, "This browser didn't clear this walk.")
				if not is_inside_tree():
					return
				Run.reset()
				get_tree().change_scene_to_file(TITLE)]]:
		var b := Button.new()
		b.text = o[0]
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(460, 72)
		b.add_theme_font_size_override("font_size", 19)
		b.pressed.connect(o[1])
		ask_box.add_child(b)
		ask_buttons[o[0]] = b
	ask_box.add_child(note)
	_centre()
