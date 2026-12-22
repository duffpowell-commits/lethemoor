extends SceneTree
## The Same Street Twice: is a win on the phone from the instant the bell rings? Loads the real scene,
## steps onto the bell the way a swipe does, and reads the save while the step is still being drawn.
##   godot --headless --path . --script tools/street_bell_check.gd      -> BELL KEPT PASS
## Writes to its own save file, never the player's.

const Run = preload("res://scripts/street/street_run.gd")
const OWN := "user://street_bell_check.cfg"


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	Run.file = OWN
	var ok := true
	for ch in [1, 4]:
		Run.forget()
		Run.reset()
		Run.chapter = ch
		var v = (load(Run.STREET) as PackedScene).instantiate()
		root.add_child(v)
		current_scene = v
		await process_frame
		v.game.hunter = Vector2i(27, 5)
		v.game.facing = Vector2i.RIGHT
		for t in v.game.thralls:
			t.gone = true
		v.act("forward")               # runs up to the first frame of the step, no further
		var still: bool = v.busy and v.game.rang and v.is_inside_tree()
		Run.reset()                    # the app is closed right here
		var back: bool = Run.restore() and Run.chapter == ch and Run.next_scene() == Run.DAWN
		print("BELL night %d: mid-step %s, kept %s" % [ch, still, back])
		ok = ok and still and back
		v.queue_free()
		await process_frame
		await process_frame
	Run.forget()
	print("BELL KEPT ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
