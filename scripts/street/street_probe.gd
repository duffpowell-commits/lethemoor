extends Node
## Lets tools/web_close_check.mjs see and steer the browser build. Only there with ?probe=1 in the address, and
## never on a phone. It says what is on screen (window.lmShown) and can set the walk down one step before a
## bell, or at the end of the last dawn (window.lmGo). The step, the taps and the saves are the game's own.

const Run = preload("res://scripts/street/street_run.gd")

var said := ""
var going := false


static func attach(tree: SceneTree) -> void:
	if not OS.has_feature("web") or tree.root.has_node("StreetProbe"):
		return
	if JavaScriptBridge.eval("new URLSearchParams(location.search).get('probe') === '1'", true) != true:
		return
	var p = load("res://scripts/street/street_probe.gd").new()
	p.name = "StreetProbe"
	tree.root.add_child.call_deferred(p)


func _process(_delta: float) -> void:
	var now := JSON.stringify(look())
	if now != said:
		said = now
		JavaScriptBridge.eval("window.lmShown = " + now, true)
	if not going:
		var where = JavaScriptBridge.eval("(function(){ var g = window.lmGo || ''; window.lmGo = ''; return g; })()", true)
		if where is String and where != "":
			go(where)


## What the player can see right now.
func look() -> Dictionary:
	var s := get_tree().current_scene
	if s == null or going:
		return {scene = ""}
	var d := {scene = s.scene_file_path.get_file().get_basename(), chapter = Run.chapter, buttons = {}}
	if s.get("game") != null and s.get("status_label") != null:
		d.at = [s.game.hunter.x, s.game.hunter.y]
		d.status = s.status_label.text
		d.busy = s.busy
	if s.get("can_tap") != null:
		d.words = s.words.text
		d.can_tap = s.can_tap
	var whole := get_viewport().get_visible_rect().size
	for b: Button in s.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.disabled:
			var c: Vector2 = b.get_global_transform_with_canvas() * (b.size / 2.0) / whole
			d.buttons[b.text] = [c.x, c.y]
	return d


func go(where: String) -> void:
	going = true
	Run.reset()
	Run.chapter = 1 if where == "bell1" else 4
	var scene: String = Run.STREET
	if where == "questions":
		Run.dawn = true
		scene = Run.DAWN
	get_tree().change_scene_to_file(scene)
	while get_tree().current_scene == null or get_tree().current_scene.scene_file_path != scene:
		await get_tree().process_frame
	await get_tree().process_frame
	var s := get_tree().current_scene
	if where == "questions":
		while not s.can_tap:
			await get_tree().process_frame
		s.at = s.lines.size() - 1
	else:
		s.game.hunter = Vector2i(27, 5)
		s.game.facing = Vector2i.RIGHT
		for t in s.game.thralls:
			t.gone = true
		s._place_cam(s._cam_pos(s.game.hunter, s.game.facing), s._yaw(s.game.facing))
		s._refresh()
	going = false
