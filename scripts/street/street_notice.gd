extends CanvasLayer
## What the player is told when a browser won't keep the walk. Two things:
##  - a card on whatever screen they're on, when something they just did couldn't be stored. Nothing moves on
##    until they choose: try again, or go on knowing it isn't saved.
##  - a line under the top bar, on every screen of this piece, for as long as saving isn't working.

const UI = preload("res://scripts/ui_style.gd")
const Run = preload("res://scripts/street/street_run.gd")
const AGAIN := "TRY AGAIN"
const GO_ON := "GO ON WITHOUT SAVING"
const OTHER_TAB := "This walk has gone further in another tab. Play on there, or go on here without saving."
const NO_WORD := "This browser hasn't said whether that was saved."
const LINE := "Not saving in this browser. Play it in one sitting."

signal chosen(again: bool)

var line: Label


## Every scene of the piece calls this once.
static func watch(scene: Node) -> void:
	var n = load("res://scripts/street/street_notice.gd").new()
	n.name = "SaveLine"
	n.layer = 60
	scene.add_child(n)
	n._line()


func _line() -> void:
	line = Label.new()
	line.text = LINE
	line.add_theme_font_override("font", UI.body())
	line.add_theme_font_size_override("font_size", 17)
	line.add_theme_color_override("font_color", UI.AMBER)
	line.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03, 0.95))
	line.add_theme_constant_override("outline_size", 8)
	line.position = Vector2(16, 80)
	line.size.x = 320
	line.autowrap_mode = TextServer.AUTOWRAP_WORD
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.visible = false
	add_child(line)


func _process(_delta: float) -> void:
	if line:
		line.visible = Run.unkept


## Wait until `t` is stored. If it can't be, say so on this screen and let the player choose; `again` makes a
## new try. True if it's stored, false if they went on without. Once they have, they aren't asked again until
## a save works, but the line stays up.
static func kept(scene: Node, t: Run.Store.Ticket, again: Callable, words := "This browser didn't save that.") -> bool:
	while true:
		if await Run.sure(scene, t):
			return true
		if not scene.is_inside_tree() or Run.going_on:
			return false
		if not await ask(scene, {Run.Store.ELSEWHERE: OTHER_TAB, Run.Store.UNSURE: NO_WORD}.get(t.text, words)):
			Run.going_on = true
			return false
		if not scene.is_inside_tree():
			return false
		t = again.call()
	return false


## The card. True for TRY AGAIN.
static func ask(scene: Node, words: String, go_on := GO_ON) -> bool:
	var n = load("res://scripts/street/street_notice.gd").new()
	n.name = "SaveCard"
	n.layer = 90
	scene.add_child(n)
	n._card(words, go_on)
	var again: bool = await n.chosen
	n.queue_free()
	return again


func _card(words: String, go_on: String) -> void:
	var dark := ColorRect.new()
	dark.color = Color(0.01, 0.012, 0.02, 0.94)
	dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dark.theme = UI.theme()
	add_child(dark)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 440
	box.add_theme_constant_override("separation", 16)
	dark.add_child(box)
	var l := Label.new()
	l.text = words
	l.add_theme_font_override("font", UI.body())
	l.add_theme_font_size_override("font_size", 25)
	l.add_theme_color_override("font_color", UI.TEXT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	box.add_child(l)
	for o in [[AGAIN, true], [go_on, false]]:
		var b := Button.new()
		b.text = o[0]
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(440, 72)
		b.add_theme_font_size_override("font_size", 19)
		if o[1]:
			UI.lit(b)
		b.pressed.connect(func(): chosen.emit(o[1]))
		box.add_child(b)
	await get_tree().process_frame
	box.position = (get_viewport().get_visible_rect().size - box.size) / 2.0
