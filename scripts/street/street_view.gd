extends "res://scripts/fp_view.gd"
## The Same Street Twice, seen: fp_view.gd with the street's rules (street_night.gd), no tip cards,
## shapes at the edge of the light, a bell you can see from down the street, and lit lamps.
## One Night's own scene (scenes/fp_room.tscn) doesn't touch any of this.

const StreetNight = preload("res://scripts/street/street_night.gd")
const Pages = preload("res://scripts/street/street_pages.gd")
const Run = preload("res://scripts/street/street_run.gd")
const Reach = preload("res://scripts/street/reach_arm.gd")
const SmallHead = preload("res://scripts/street/small_head.gd")
const TITLE := "res://scenes/street_title.tscn"
const Notice = preload("res://scripts/street/street_notice.gd")
const DAWN := "res://scenes/street_dawn.tscn"

const SHAPE_FAR := 6.5          # tiles: a standing body in front of you shows as a shape from here
const BELL_FAR := 9.5           # and the bell from here
const COLD := Color(0.45, 0.62, 0.8)
const WARM := Color(1.0, 0.72, 0.36)

var shape_light: OmniLight3D     # cold light behind the nearest shape
var bell_light: OmniLight3D
var bell_wash: OmniLight3D
var lamp_glow := {}              # lamp tile -> [OmniLight3D, flame MeshInstance3D]
var haze := {}                   # thrall index -> Sprite3D
var reach: SkeletonModifier3D
var coin_node: Node3D
var act_button: Button           # READ / TAKE THE COIN
var turn_button: Button
var began := 0.0
var shapes := {}                 # thrall index -> true while it's only a shape
var line_hold := ""              # a street line that stays until the next turn
var ghost: Node3D                # night one: the white shape far down the lane
var overlay: ColorRect
var kept := false                # this win has been written down
var win_ticket                   # ...and this settles when it is stored
var bell_sure := false
var ending := false              # the bell has rung: the closing picture has the screen


func _ready() -> void:
	capture_mode = false
	record = Record.blank()
	_load_hints()
	hints_on = false
	title_done = true
	if Run.mark.get("chapter", 0) != Run.chapter:
		Run.mark = {}
	Run.dawn = false
	game = StreetNight.begin(Run.chapter, "", Run.mark)
	room = game.room
	fog = game.fog
	_build_world()
	_dress_street()
	_build_hud()
	_street_hud()
	perf = Perf.new()
	add_child(perf)
	perf.setup(world_env, light, false)
	perf.set_position_below(TOP_H)
	perf.offset.x = _col_x()
	_place_cam(_cam_pos(game.hunter, game.facing), _yaw(game.facing))
	Sound.hook_night()
	_refresh()
	began = Time.get_ticks_msec() / 1000.0
	Notice.watch(self)
	Run.save()
	_fade_in("NIGHT ONE" if Run.chapter == 1 else "NIGHT FOUR")


func _fade_in(words: String) -> void:
	overlay = ColorRect.new()
	overlay.color = Color(0.008, 0.01, 0.018, 1.0)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(overlay)
	_wing(overlay, overlay.color)
	overlay.color.a = 0.0
	var l := _label(words, 30, UI.AMBER, UI.head())
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_center(l, overlay, _ui_h() * 0.42, UI_W)
	var tw := create_tween()
	tw.tween_interval(1.3)
	tw.tween_property(overlay, "modulate:a", 0.0, 1.1)
	tw.tween_callback(overlay.queue_free)


# ---------------------------------------------------------------- the street

func _dress_street() -> void:
	for i: int in thrall_rigs:
		var body: Node3D = thrall_rigs[i]
		if game.thralls[i].kind == "thrall":
			_soften_head(body)
			_add_haze(i)
	shape_light = _lamp_light(COLD, 2.6, 4.2)
	bell_light = _lamp_light(WARM, 2.6, 3.2)
	bell_wash = _lamp_light(COLD, 0.9, 2.8)
	for l in [shape_light, bell_light, bell_wash]:
		l.visible = false
	if not room.bells.is_empty():
		bell_light.position = _w(room.bells[0]) + Vector3(0.2, 2.5, 0)
		bell_wash.position = _w(room.bells[0]) + Vector3(-1.0, 2.5, 0)
	for p: Vector2i in game.lit_lamps:
		var post: Node3D = harbor_fixtures[p]
		post.position = _w(p) + _post_side(p) * 0.36
		var top := post.position + Vector3(0, 2.2, 0)
		var l := _lamp_light(WARM, 2.4, 4.4)
		l.position = top - _post_side(p) * 0.12
		var fire := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.075
		sm.height = 0.2
		sm.radial_segments = 8
		sm.rings = 4
		fire.mesh = sm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(2.4, 1.7, 0.8)
		m.disable_fog = true
		fire.material_override = m
		fire.position = top
		add_child(fire)
		lamp_glow[p] = [l, fire]


## The hole where a head should be: soft at the rim (a hard black egg reads as a helmet up close), and
## the skull inside drawn in small so it never shows past the edge when the body turns.
func _soften_head(body: Node3D) -> void:
	var veil := body.find_child("Veil", true, false) as MeshInstance3D
	if veil == null:
		return
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode unshaded, shadows_disabled, depth_draw_never;\nvoid fragment() {\n\tALBEDO = vec3(0.0);\n\tALPHA = smoothstep(0.05, 0.85, dot(normalize(NORMAL), normalize(VIEW)));\n}\n"
	var m := ShaderMaterial.new()
	m.shader = sh
	veil.material_override = m
	veil.mesh.radius *= 0.8
	veil.mesh.height *= 0.86
	veil.mesh.radial_segments = 20
	veil.mesh.rings = 12
	body.skeleton.add_child(SmallHead.new())


## A breath of cold haze behind each of them. Their heads are a hole in the night, so against a black
## street they read as headless, not faceless: the haze is what the hole is cut out of. Look only.
func _add_haze(i: int) -> void:
	var g := Gradient.new()
	g.set_color(0, Color(0.30, 0.42, 0.52, 1.0))
	g.set_color(1, Color(0.30, 0.42, 0.52, 0.0))
	var tx := GradientTexture2D.new()
	tx.gradient = g
	tx.fill = GradientTexture2D.FILL_RADIAL
	tx.fill_from = Vector2(0.5, 0.5)
	tx.fill_to = Vector2(1.0, 0.5)
	tx.width = 64
	tx.height = 64
	var sp := Sprite3D.new()
	sp.texture = tx
	sp.pixel_size = 0.036
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	sp.shaded = false
	sp.render_priority = -1
	sp.visible = false
	add_child(sp)
	haze[i] = sp


## The chart knows stone and lamps. It has nothing to say about the ones who only stand there, and it
## keeps its ink inside its own rim (a lit lamp shows a body from twelve tiles off).
func _draw_map() -> void:
	var hid: Array = []
	for th in game.thralls:
		if not th.gone and (th.waits or th.gathered or Vector2(th.pos - game.hunter).length() * MAP_CELL > MAP_R - 8.0):
			hid.append(th)
			th.gone = true
	super._draw_map()
	for th in hid:
		th.gone = false


func _drift_haze(delta: float) -> void:
	for i: int in haze:
		var th: Dictionary = game.thralls[i]
		var on: bool = thrall_nodes[i].visible and not th.gone and not th.lying and (ending or not th.get("waits", false))
		var sp: Sprite3D = haze[i]
		var want: float = (0.42 if shapes.has(i) else 0.24) if on else 0.0
		sp.modulate.a = move_toward(sp.modulate.a if sp.visible else 0.0, want, delta * 1.2)
		sp.visible = sp.modulate.a > 0.01
		var away: Vector3 = thrall_nodes[i].global_position - cam.global_position
		away.y = 0.0
		sp.global_position = thrall_nodes[i].global_position + away.normalized() * 0.45 + Vector3(0, 0.8 if game.down(i) else 1.45, 0)


func _lamp_light(c: Color, e: float, r: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = e
	l.omni_range = r
	l.omni_attenuation = 1.1
	add_child(l)
	return l


## Which side of its tile a lamp stands on: the back of an alcove, else the way the street runs on.
func _post_side(p: Vector2i) -> Vector3:
	for d: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN]:
		if room.is_wall(p + d):
			return Vector3(d.x, 0, d.y)
	return Vector3(1, 0, 0) if p.y == StreetNight.LANE_Y else Vector3(0, 0, -1)


func _refresh_fog() -> void:
	if game.rang and not kept:       # fp_view draws the step first, then swings the bell: this is before both
		kept = true
		win_ticket = Run.win(game, Time.get_ticks_msec() / 1000.0 - began)
	super._refresh_fog()
	shapes = {}
	var far := 0.0
	var behind := Vector3.ZERO
	for i in game.thralls.size():
		var th: Dictionary = game.thralls[i]
		if th.gone:
			continue
		var d := Vector2(th.pos - game.hunter).length()
		if thrall_nodes[i].visible or th.lying or d > SHAPE_FAR or not game.in_view(th.pos) or not fog.has_los(game.hunter, th.pos):
			continue
		# a body in front of you, past the light: a shape, never a face
		shapes[i] = true
		thrall_nodes[i].visible = true
		if thrall_rigs.has(i) and not thrall_rigs[i].player.active:
			thrall_rigs[i].player.active = true
			thrall_rigs[i].player.advance(0.0)
		_show_street(th.pos, 1)
		if far == 0.0 or d < far:
			far = d
			behind = _w(th.pos) + Vector3(game.facing.x, 0, game.facing.y) * 1.1 + Vector3(0, 1.7, 0)
	if shape_light:
		shape_light.visible = far > 0.0
		shape_light.position = behind
	if bell_light and not room.bells.is_empty():
		var b: Vector2i = room.bells[0]
		var see: bool = Vector2(b - game.hunter).length() <= BELL_FAR and fog.has_los(game.hunter, b)
		bell_light.visible = see
		bell_wash.visible = see
		if see and game.in_view(b):
			harbor_fixtures[b].visible = true
			_show_street(b, 1)
	for p: Vector2i in lamp_glow:
		var on: bool = game.sees_lamp(p)
		for n in lamp_glow[p]:
			n.visible = on
	for i: int in thrall_rigs:       # a waiting one looks at the glass, not at you, till its head comes up
		var th: Dictionary = game.thralls[i]
		if thrall_rigs[i].look:
			thrall_rigs[i].look.target = null if th.get("waits", false) and not th.get("lifted", false) else cam


## Stone round `p` drawn as if lit, so a shape stands in a street and not in a void. Look only.
func _show_street(p: Vector2i, r: int) -> void:
	for y in range(p.y - r, p.y + r + 1):
		for x in range(p.x - r, p.x + r + 1):
			var q := Vector2i(x, y)
			if tile_nodes.has(q):
				tile_nodes[q].material_override = _tile_mat(tile_tex[q], tile_base[q], 0.8)


func _drive_rig(i: int, rig: Node3D, th: Dictionary, delta := 0.0) -> void:
	if th.get("waits", false):
		rig.set_state("idle", 0.35)
		if ending:
			_face_cam(i, rig)
		else:
			var s := _post_side(th.pos)
			rig.rotation.y = atan2(s.x, s.z)
		thrall_nodes[i].set_meta("last_pos", thrall_nodes[i].position)
		return
	if th.get("gathered", false):
		rig.set_state("idle", 0.3)
		_face_cam(i, rig)
		thrall_nodes[i].set_meta("last_pos", thrall_nodes[i].position)
		if reach and reach.actor == rig:
			reach.amount = move_toward(reach.amount, 1.0 if game.act == StreetNight.Act.FARE else 0.0, delta * 0.45)
			if coin_node:
				coin_node.visible = reach.amount > 0.5 and not game.coin
		return
	if reach and reach.actor == rig and reach.amount > 0.0:
		rig.player.speed_scale = 1.0
		reach.amount = move_toward(reach.amount, 0.0, delta)
		if coin_node:
			coin_node.visible = false
	super._drive_rig(i, rig, th, delta)


## The idle clip sways right round to one side. Hold it near the moment its shoulders are square to you.
func _square_up(rig: Node3D) -> void:
	var sk: Skeleton3D = rig.skeleton
	var a := sk.find_bone("LeftArm")
	var b := sk.find_bone("RightArm")
	var span: float = rig.player.current_animation_length
	if a < 0 or b < 0 or span <= 0.0:
		return
	_face_cam(thrall_rigs.find_key(rig), rig)
	var best := 0.0
	var best_t := 0.0
	for k in 16:
		rig.player.seek(span * k / 16.0, true)
		var across: Vector3 = sk.global_basis * (sk.get_bone_global_pose(a).origin - sk.get_bone_global_pose(b).origin)
		var square := absf(across.normalized().dot(cam.global_basis.x))
		if square > best:
			best = square
			best_t = span * k / 16.0
	rig.player.seek(best_t, true)
	rig.player.speed_scale = 0.04


## The nearest of them holds something out.
func _open_hand() -> void:
	var best := -1
	for i: int in thrall_rigs:
		var th: Dictionary = game.thralls[i]
		if th.get("gathered", false) and (best < 0 or game._dist(th.pos) < game._dist(game.thralls[best].pos)):
			best = i
	if best < 0:
		return
	var rig: Node3D = thrall_rigs[best]
	reach = Reach.new()
	reach.actor = rig
	_square_up(rig)
	rig.skeleton.add_child(reach)
	coin_node = Node3D.new()
	add_child(coin_node)
	var disc := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 0.027
	cy.bottom_radius = 0.027
	cy.height = 0.009
	cy.radial_segments = 16
	disc.mesh = cy
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#d9b25a")
	m.metallic = 0.7
	m.roughness = 0.35
	m.emission_enabled = true
	m.emission = Color("#6b4a14")
	disc.material_override = m
	coin_node.add_child(disc)
	coin_node.visible = false


func _process(delta: float) -> void:
	super._process(delta)
	_drift_haze(delta)
	if coin_node and coin_node.visible:
		var wrist: Vector3 = reach.wrist
		var up := (Vector3.UP + (cam.global_position - wrist).normalized() * 0.9).normalized()
		coin_node.global_position = wrist + (wrist - reach.elbow).normalized() * 0.075 + up * 0.035
		coin_node.global_basis = Basis(Quaternion(Vector3.UP, up))
	for p: Vector2i in lamp_glow:
		var l: OmniLight3D = lamp_glow[p][0]
		l.light_energy = 2.4 + 0.18 * sin(t * 6.1 + p.x) + 0.1 * sin(t * 13.7 + p.y)


# ---------------------------------------------------------------- hud

func _street_hud() -> void:
	letters_label.get_parent().get_child(letters_label.get_index() - 1).text = "NIGHT ONE" if Run.chapter == 1 else "NIGHT FOUR"
	letters_label.position.x = 146
	act_button = _button("", Vector2.ZERO, Vector2(250, 64), _do_act, hud)
	act_button.add_theme_font_size_override("font_size", 18)
	UI.lit(act_button)
	act_button.visible = false
	turn_button = _button("TURN\nROUND", Vector2.ZERO, Vector2(104, 64), act.bind("about"), hud)
	turn_button.add_theme_font_size_override("font_size", 15)
	_plate_style(turn_button)
	turn_button.add_theme_color_override("font_color", Color("#c9ad78"))
	lantern_buttons[Fog.Lantern.HOODED].text = "SHUT\n0 oil · unseen"
	_refresh_hud()


const SAID := {
	"waiter_seen": "Someone is standing under the lamp, with their back to you.",
	"waiter_lifts": "The head under the lamp comes up.",
	"waiter_wakes": "It leaves the lamp. Yours is brighter.",
	"silk": "Silk, on stone. Behind you.",
	"stalker_moved": "Silk, on stone. Closer.",
	"glimpse": "Something white, a long way down the lane.",
	"the_fare": "They don't reach for you. One of them opens its hand. There's a coin in it.",
	"between_them": "You go between them. Wet sleeves drag across your face.",
	"silk_stops": "The silk stops, just short of the lamplight.",
	"feet": "Feet behind you. A great many, and none of them hurrying.",
	"they_close": "Your light has been open too long. They come.",
	"horror": "Something is standing at the edge of the light.",
}


## The hook never shouts for someone who is only standing there. It still works on them.
func _hook_ready() -> bool:
	var at: int = game.hook_target()
	return super._hook_ready() and not (at >= 0 and (game.thralls[at].get("waits", false) or game.thralls[at].get("gathered", false) or game.thralls[at].kind == "stalker"))


func _refresh_hud() -> void:
	if ending:
		return
	super._refresh_hud()
	if game.rang and not bell_sure:
		status_label.text = "You reach for the rope."
	if act_button == null:
		return
	item_buttons.read.visible = false       # READ THE PAGE does it here
	item_buttons.pour.visible = false
	item_buttons.spark.visible = false
	if item_buttons.hook.visible:
		item_buttons.hook.position = Vector2(12, _ui_h() - _bh() - 12 - ITEM_SIZE.y)
	turn_button.position = Vector2(UI_W - 118, _ui_h() - _bh() - 76)
	turn_button.visible = not game.over()
	act_button.position = Vector2((UI_W - 250) / 2.0 - 4, _ui_h() - _bh() - 76)
	var what := ""
	if game.can_take_coin():
		what = "TAKE THE COIN"
	elif game.can_read():
		what = "READ THE PAGE"
	act_button.text = what
	act_button.visible = what != "" and not busy
	if act_button.visible and item_buttons.hook.visible:
		act_button.position.y -= 92      # clear of the taller hook plate
	var s := _street_line()
	if s != "":
		status_label.text = s


## One line at a time, for the thing that just happened. No cards anywhere.
func _street_line() -> String:
	if game.over():
		return ""
	if game.turn == 0 and game.marked and turn_events.is_empty():
		return "Chapel Lane. There are no lamps in it." if Run.chapter == 4 else "The bell is ahead, and to the left."
	if game.turn == 0 and Run.chapter == 4 and turn_events.is_empty() and game.setting != Fog.Lantern.HOODED:
		return "Every lamp on the street is burning. Find the bell."
	for ev in ["the_fare", "between_them", "they_close", "waiter_wakes", "waiter_lifts", "glimpse", "waiter_seen", "silk", "silk_stops"]:
		if ev in turn_events:
			return SAID[ev]
	if game.why_blocked == "waiter":
		return "You would have to touch it. Go round."
	if game.why_blocked == "fare":
		return "They don't move. Not while your lantern is open."
	for i: int in shapes:
		if game.thralls[i].kind == "thrall" and not game.thralls[i].gathered and not game.thralls[i].waits and last_event in ["", "toll", "thrall_moved"]:
			return "Something is standing at the end of the street." if game._dist(game.thralls[i].pos) > 3 else SAID.horror
	if game.act == StreetNight.Act.GATHERED and game.in_view(StreetNight.MOUTH) and game.facing == Vector2i.RIGHT:
		return "There is nobody under the lamp. They are standing in the way out."
	if game.bride >= 0 and not game.thralls[game.bride].gone and game.watched(game.thralls[game.bride]):
		if game.act == StreetNight.Act.GATHERED and game.hunter.x >= StreetNight.LANE.y - 1:
			return "Wet breath, close behind you. Don't look away."
		return ["You never saw her move. Don't look away.", "Keep your light on her.", "She is nearer than she was."][game.turn % 3] if "stalker_moved" in turn_events else "She is perfectly still. Don't look away."
	if "stalker_moved" in turn_events:
		return SAID.stalker_moved
	if "feet" in turn_events:
		return SAID.feet
	if last_event == "horror":
		return SAID.horror
	if _hook_ready() or _down_ahead() or turn_events.any(func(e): return e in ["crouch", "lunge", "torn_free", "thrall_moved", "recoiled", "rose", "roused"]) or last_event == "blocked_horror":
		return ""              # a page can wait
	if game.can_read():
		return "A page, nailed to the wall. There's light enough to read it."
	if room.letters.has(game.hunter) and not game.letters_read.has(game.hunter):
		return "A page, nailed to the wall. You can't read in the dark."
	if last_event == "letter_dim" or room.letters.has(game.hunter):
		return "Only the nail, and a corner of paper."
	if last_event == "blocked":
		return "A wall. You can't go that way."
	if last_event == "hook_found":
		return "A boathook. Long enough to keep them off you."
	if game.in_lamplight() and last_event in ["", "toll"]:
		return "The lamp is warm. Your oil keeps while you stand in it."
	if game.act == StreetNight.Act.FARE:
		return "They stand and wait. Shut your lantern."
	if game.setting == Fog.Lantern.HOODED and game.oil > 0 and last_event == "":
		return "Your lantern is shut. You walk by what you remember."
	return ""


func _toll_line() -> String:
	return super._toll_line().replace(" The chart marks where.", "")


func _do_act() -> void:
	if busy or _sheet_up() or game.over():
		return
	if game.can_take_coin():
		game.take_coin()
		Sound.hook_sfx("hook_found", -10.0, 1.5)
		line_hold = ""
		_refresh_hud()
		status_label.text = "It is cold, and older than anyone you know. The hand stays open."
	elif game.can_read():
		var tile: Vector2i = game.hunter
		if not game.read_letter().is_empty():
			Sound.hook_sfx("letter")
			_page_at(tile)


func _show_page(_n: int) -> void:     # BRIGHT read it on arrival
	_page_at(game.hunter)


func _page_at(tile: Vector2i) -> void:
	_refresh()
	if modal != null:
		modal.queue_free()
	modal = _sheet(0.7)
	var pg: Dictionary = Pages.page(Run.chapter, tile)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var paper := TextureRect.new()
	paper.texture = load("res://assets/art/letters/%s.png" % pg.paper)
	paper.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	paper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	paper.stretch_mode = TextureRect.STRETCH_SCALE
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(paper)
	var pad := MarginContainer.new()
	for side in ["left", "right"]:
		pad.add_theme_constant_override("margin_" + side, 44)
	pad.add_theme_constant_override("margin_top", 50)
	pad.add_theme_constant_override("margin_bottom", 56)
	card.add_child(pad)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	pad.add_child(box)
	for part in [[pg.head, 21, pg.head_ink, UI.head(), HORIZONTAL_ALIGNMENT_LEFT], [pg.body, 21, pg.ink, UI.italic(), HORIZONTAL_ALIGNMENT_LEFT], [pg.sign, 19, pg.ink, UI.italic(), HORIZONTAL_ALIGNMENT_RIGHT]]:
		var l := _label(part[0], part[1], part[2], part[3])
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
		l.horizontal_alignment = part[4]
		box.add_child(l)
	var w: float = pg.width
	card.custom_minimum_size.x = w
	card.position = Vector2((UI_W - w) / 2.0, TOP_H + 26)
	card.pivot_offset = Vector2(w / 2.0, 300)
	card.rotation_degrees = pg.tilt
	modal.add_child(card)
	var ok := Button.new()
	ok.text = "PUT IT AWAY"
	ok.focus_mode = Control.FOCUS_NONE
	ok.custom_minimum_size = Vector2(300, 62)
	ok.pressed.connect(_close_page)
	modal.add_child(ok)
	card_ok = ok
	await get_tree().process_frame
	if card_ok == ok:
		ok.position = Vector2((UI_W - 300) / 2.0, card.position.y + card.size.y + 24)


func _close_page() -> void:
	super._close_page()
	_refresh()


## Nothing is explained by a card. This is where fp_view asks, once per turn and before a held finger
## walks on, so the street's own moments happen here: walking fast can't skip one.
const BEATS := ["glimpse", "silk", "the_fare", "between_them", "feet", "they_close", "waiter_wakes", "waiter_lifts"]
var beat_turn := -1
var gathered_shown := false


func _teach(_event: String = "") -> void:
	if game.over() or game.turn == beat_turn:
		return
	beat_turn = game.turn
	if turn_events.any(func(e): return e in BEATS):
		hold_kind = ""
		queued = ""
	if "mark" in turn_events:
		Run.mark = game.mark_state()
		Run.save()
	if game.act == StreetNight.Act.GATHERED and not gathered_shown:
		gathered_shown = true
		_snap_bodies()
	if "glimpse" in turn_events:
		_glimpse()
	if "the_fare" in turn_events:
		Sound.hook_sfx("sting_horror", -2.0)
		if reach == null:
			_open_hand()


func _set_lantern(s: int) -> void:
	super._set_lantern(s)
	turn_events = []
	for th in game.thralls:
		if th.get("lifted", false) and fog.get_state(th.pos) == Fog.LIT:
			status_label.text = SAID.waiter_lifts
			Sound.hook_sfx("heard_turn", -6.0)
			return


func act(kind: String) -> void:
	if not busy:
		game.about = kind == "about"
		game.turned = false
	await super.act(kind)
	_refresh_hud()


## They are simply there: nobody sees them cross the street.
func _snap_bodies() -> void:
	for i in thrall_nodes.size():
		thrall_nodes[i].position = _w(game.thralls[i].pos)
		thrall_nodes[i].set_meta("last_pos", thrall_nodes[i].position)
	_refresh_fog()


func _glimpse() -> void:
	ghost = RigHorror.make("rig_bride", 1.1)
	add_child(ghost)
	ghost.position = _w(Vector2i(StreetNight.LANE.y, StreetNight.LANE_Y))
	ghost.rotation.y = atan2(-1.0, 0.0)
	ghost.player.speed_scale = 0.0
	var l := _lamp_light(COLD, 3.2, 3.6)
	l.position = ghost.position + Vector3(-0.9, 1.6, 0)
	_show_street(Vector2i(StreetNight.LANE.y, StreetNight.LANE_Y), 1)
	Sound.hook_sfx("whisper", -6.0, 0.85)
	await get_tree().create_timer(1.5).timeout
	if is_instance_valid(ghost):
		ghost.queue_free()
		l.queue_free()
		Sound.hook_sfx("stalker_silk", -8.0)
		if not game.over():
			_refresh_fog()
			status_label.text = "Then the lane is only a lane."


# ---------------------------------------------------------------- the end of a night

func _swing_bell() -> void:
	# nothing says the bell has rung until the walk is stored, or the player has been told that it isn't
	await Notice.kept(self, win_ticket, Run.save, "This browser didn't save your night.")
	if not is_inside_tree():
		return
	bell_sure = true
	var body: Node3D = harbor_fixtures[room.bells[0]].get_node_or_null("Body")
	if body:
		var tw := create_tween()
		for a in [0.5, -0.4, 0.3, -0.2, 0.1, 0.0]:
			tw.tween_property(body, "rotation:x", a, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	status_label.text = "The bell."
	await get_tree().create_timer(1.7).timeout


func _show_end() -> void:
	if game.rang:
		await _grey_sky()
		get_tree().change_scene_to_file(DAWN)
		return
	Run.falls[Run.chapter] += 1
	Run.secs[Run.chapter] += Time.get_ticks_msec() / 1000.0 - began
	Run.offered = Run.offered or game.fare_offered
	Run.save()
	modal = _sheet(0.9)
	var y := _ui_h() * 0.36
	for part in [["THE DARK TOOK YOU", 32, UI.BLOOD, UI.head()], [game.cause, 23, UI.TEXT, UI.italic()], [_why(), 20, UI.DIM, UI.italic()]]:
		var l := _label(part[0], part[1], part[2], part[3])
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size = Vector2(440, 10)
		_center(l, modal, y, 440)
		y += 74
	var b := Button.new()
	b.text = "WALK IT AGAIN"
	b.focus_mode = Control.FOCUS_NONE
	b.size.y = 70
	UI.lit(b)
	b.pressed.connect(func(): get_tree().reload_current_scene())
	_center(b, modal, y + 40, 320)
	card_ok = b


func _why() -> String:
	if game.killer == "stalker":
		return "She can't move while your light is on her and you are looking."
	if game.act == StreetNight.Act.FOLLOW:
		return "They follow an open lantern faster than a shut one."
	return "They come to your light. Shut it, or keep them at the end of a hook."


## The bell has rung. Grey comes up, and you see the street for a moment as it is.
func _grey_sky() -> void:
	busy = true
	ending = true
	if Run.chapter == 4:
		game.return_to_lamps()
	else:
		for th in game.thralls:
			th.gone = true
	_snap_bodies()
	var away := Vector2i.LEFT        # you turn from the bell and look back down the street
	for d: Vector2i in Harbor.CARDINALS:
		if not room.is_wall(game.hunter + d):
			away = d
	game.facing = away
	var yaw0 := cam.rotation.y
	var at0 := cam.position
	var look := create_tween()
	look.tween_method(func(k: float): _place_cam(at0.lerp(_cam_pos(game.hunter + away, away), k), lerp_angle(yaw0, _yaw(away), k)), 0.0, 1.0, 1.6).set_trans(Tween.TRANS_SINE)
	for y in room.size.y:
		for x in range(game.hunter.x - 8, game.hunter.x + 1):
			if absi(y - game.hunter.y) <= 1:
				_show_street(Vector2i(x, y), 0)
	for i in game.thralls.size():
		if game.thralls[i].waits:
			thrall_nodes[i].visible = true
			if thrall_rigs.has(i):
				thrall_rigs[i].player.active = true
	turn_button.visible = false
	act_button.visible = false
	var veil := ColorRect.new()
	veil.color = Color(0.42, 0.5, 0.54, 0.0)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	hud.add_child(veil)
	_wing(veil, Color(0, 0, 0, 0))
	status_label.text = "The sky goes grey. You heard it carry a long way. No window opens." if Run.chapter == 1 \
			else "The sky goes grey. They have followed you to the bell. None of them comes any closer."
	var tw := create_tween()
	tw.tween_property(world_env, "ambient_light_energy", 1.5, 2.2)
	tw.parallel().tween_property(veil, "color:a", 0.12, 2.2)
	await get_tree().create_timer(5.2).timeout
	var out := create_tween()
	out.tween_property(veil, "color", Color(0.01, 0.012, 0.02, 1.0), 1.0)
	await out.finished


## The pause menu without the main game's Field Guide and hints, and a way back to this piece's title.
func _open_menu() -> void:
	super._open_menu()
	if menu_sheet == null:
		return
	var y := -1.0
	for b in menu_sheet.find_children("*", "Button", true, false):
		if y < 0.0:
			y = b.position.y
		if b.text.begins_with("FIELD GUIDE") or b.text.begins_with("HINTS"):
			b.visible = false
			continue
		if b.text.begins_with("QUIT"):
			for c in b.pressed.get_connections():
				b.pressed.disconnect(c.callable)
			b.pressed.connect(func(): get_tree().change_scene_to_file(TITLE))
		b.position.y = y
		y += b.size.y + 22.0


func _load_hints() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("user://lethemoor.cfg") == OK:
		pad_on = cfg.get_value("controls", "pad", false)
		map_north_up = cfg.get_value("controls", "map_north_up", true)


## The buttons and the map are shared with One Night. Its hints aren't ours: this piece has none, and saving
## that would switch them off there.
func _save_hints() -> void:
	var cfg := ConfigFile.new()
	cfg.load("user://lethemoor.cfg")
	cfg.set_value("controls", "pad", pad_on)
	cfg.set_value("controls", "map_north_up", map_north_up)
	SettingsMigrate.mark(cfg)
	cfg.save("user://lethemoor.cfg")


func _save_record() -> void:
	pass
