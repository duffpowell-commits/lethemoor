extends Control
## The first screen of The Same Street Twice. One button.
const UI = preload("res://scripts/ui_style.gd")
const Run = preload("res://scripts/street/street_run.gd")
const Notice = preload("res://scripts/street/street_notice.gd")
var begin: Button


func _ready() -> void:
	Run.reset()
	theme = UI.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = UI.INK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var art := TextureRect.new()
	art.texture = load("res://assets/art/title_keyart.png")
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.modulate = Color(0.55, 0.53, 0.56)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(art)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.custom_minimum_size.x = 480
	box.add_theme_constant_override("separation", 14)
	add_child(box)
	for part in [["LETHEMOOR", 54, UI.AMBER, UI.head()], ["THE SAME STREET TWICE", 22, UI.TEXT, UI.head()],
			["Two nights on one street.\nBest in the dark, with the sound on.", 21, UI.DIM, UI.italic()]]:
		var l := Label.new()
		l.text = part[0]
		l.add_theme_font_size_override("font_size", part[1])
		l.add_theme_color_override("font_color", part[2])
		l.add_theme_font_override("font", part[3])
		l.add_theme_constant_override("outline_size", 10)
		l.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03, 0.85))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
		box.add_child(l)
	var back := _button("BACK", false, _back)
	back.custom_minimum_size = Vector2(200, 54)
	back.add_theme_font_size_override("font_size", 18)
	add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_KEEP_SIZE)
	back.offset_top = -118
	back.offset_bottom = -64
	var gap := Control.new()
	gap.custom_minimum_size.y = 120
	box.add_child(gap)
	await get_tree().process_frame
	box.position = (get_viewport_rect().size - box.size) / 2.0
	# in a browser this takes a moment: no button until we know
	var found: int = await Run.recall(self)
	while is_inside_tree() and found == Run.Found.UNREADABLE:
		if not await Notice.ask(self, "This browser won't open your saved place. Try again, or play without saving. Nothing saved before is changed.", "PLAY WITHOUT SAVING"):
			Run.going_on = true
			break
		if is_inside_tree():
			found = await Run.recall(self)
	if not is_inside_tree():
		return
	var kept := found == Run.Found.WALK
	if Run.torn:
		var sorry := Label.new()
		sorry.text = "Your saved place was damaged and won't open. This starts a new walk."
		sorry.add_theme_font_size_override("font_size", 19)
		sorry.add_theme_color_override("font_color", UI.AMBER)
		sorry.add_theme_font_override("font", UI.body())
		sorry.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sorry.autowrap_mode = TextServer.AUTOWRAP_WORD
		box.add_child(sorry)
	if kept:
		begin = _button("CONTINUE", true, func():
			_still()
			_go())
		box.add_child(begin)
	var fresh := _button("BEGIN AGAIN" if kept else "BEGIN", not kept, _begin_again if kept else _begin)
	box.add_child(fresh)
	if not kept:
		begin = fresh
	Notice.watch(self)
	var foot := Label.new()
	foot.text = Run.build()
	foot.add_theme_font_size_override("font_size", 13)
	foot.add_theme_color_override("font_color", UI.DIM)
	foot.add_theme_font_override("font", UI.head())
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	foot.offset_top = -44
	add_child(foot)
	await get_tree().process_frame
	if is_inside_tree():
		box.position = (get_viewport_rect().size - box.size) / 2.0


var choices: Array[Button] = []


## One choice at a time: while the browser is thinking, no second button can be pressed.
func _still() -> void:
	for b in choices:
		b.disabled = true


func _begin() -> void:
	_still()
	Run.reset()
	_go()


## The old walk stays, here and in the browser, until the browser has said that it's gone.
func _begin_again() -> void:
	_still()
	if not await Notice.kept(self, Run.forget(), Run.forget, "This browser didn't clear your old walk. Go on, and it may still be here next time."):
		Run.hands_off = true          # it's still there: this walk isn't written over it
	if is_inside_tree():
		Run.reset()
		_go()


func _go() -> void:
	if is_inside_tree():
		get_tree().change_scene_to_file(Run.next_scene())


## To Lethemoor's own title.
func _back() -> void:
	if is_inside_tree():
		preload("res://scripts/fp_view.gd").title_done = false
		get_tree().change_scene_to_file("res://scenes/fp_room.tscn")


func _button(words: String, main: bool, cb: Callable) -> Button:
	var b := Button.new()
	b.text = words
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(340, 78)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", 24)
	if main:
		UI.lit(b)
	b.pressed.connect(cb)
	choices.append(b)
	return b


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back()
