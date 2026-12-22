extends SceneTree
## The Same Street Twice: can closing the game lose something it has already shown you? Runs the real scenes.
##   godot --headless --path . --script tools/street_close_check.gd      -> CLOSE PASS
## 1. Phone: a real file. The win is in it while the step onto the bell is still being drawn.
## 2. Browser: a stand-in for the browser's store that keeps nothing until told to. For each bell, for the way
##    into night four and for each answer: while the save is still on its way the game must not show that it
##    counted, and once the game does show it, the store must hold it.
## The real browser half (street_store.gd's JavaScript) can't run here. Writes only to its own save file.

const Run = preload("res://scripts/street/street_run.gd")
const Store = preload("res://scripts/street/street_store.gd")
const OWN := "user://street_close_check.cfg"


class SlowBrowser extends RefCounted:
	var stored := ""
	var on_its_way: Array = []

	func put(text: String, t) -> void:
		on_its_way.append([text, t])

	func take(t) -> void:
		t.settle(true, stored)

	func land() -> void:
		while not on_its_way.is_empty():
			var p: Array = on_its_way.pop_front()
			stored = p[0]
			p[1].settle(true)


var script_vars: GDScript = Run
var web: SlowBrowser
var bad := 0


func _initialize() -> void:
	_go.call_deferred()


func say(ok: bool, what: String) -> void:
	print("  ", "ok   " if ok else "WRONG", " ", what)
	bad += 0 if ok else 1


func frames(n: int) -> void:
	for i in n:
		await process_frame


func until(cond: Callable, secs := 12.0) -> bool:
	var from := Time.get_ticks_msec()
	while not cond.call():
		if Time.get_ticks_msec() - from > secs * 1000.0:
			return false
		await process_frame
	return true


## What Continue would open if the page were closed this instant.
func after_closing() -> Dictionary:
	var was := {chapter = Run.chapter, mark = Run.mark, dawn = Run.dawn, coin = Run.coin, offered = Run.offered, asking = Run.asking,
		scarier = Run.scarier, fun = Run.fun, again = Run.again, falls = Run.falls.duplicate(), turns = Run.turns.duplicate(), secs = Run.secs.duplicate()}
	Run.reset()
	var some: bool = web.stored != "" and web.stored != Store.GONE and Run._read(web.stored)
	var got := {some = some, scene = Run.next_scene(), chapter = Run.chapter, scarier = Run.scarier, fun = Run.fun, again = Run.again}
	for k in was:
		script_vars.set(k, was[k])
	return got


func at_the_bell(ch: int) -> Node:
	Run.reset()
	Run.chapter = ch
	change_scene_to_file(Run.STREET)
	await until(func(): return current_scene != null and current_scene.scene_file_path == Run.STREET and current_scene.get("game") != null)
	await frames(2)
	var v = current_scene
	v.game.hunter = Vector2i(27, 5)
	v.game.facing = Vector2i.RIGHT
	for t in v.game.thralls:
		t.gone = true
	return v


func _go() -> void:
	Run.file = OWN
	print("PHONE")
	for ch in [1, 4]:
		Run.forget()
		var v = await at_the_bell(ch)
		v.act("forward")               # runs up to the first frame of the step, no further
		var mid: bool = v.busy and v.game.rang
		Run.reset()
		say(mid and Run.restore() and Run.chapter == ch and Run.next_scene() == Run.DAWN, "night %d: stored while the step is still being drawn" % ch)
	Run.forget()

	print("BROWSER")
	web = SlowBrowser.new()
	Store.stand_in = web
	for ch in [1, 4]:
		web.stored = ""
		var v = await at_the_bell(ch)
		web.land()
		var before := after_closing()
		v.act("forward")
		await create_timer(2.5).timeout       # far longer than the step; the save is still on its way
		say(v.game.rang and v.status_label.text != "The bell.", "night %d: the bell waits (shows \"%s\")" % [ch, v.status_label.text])
		say(after_closing() == before, "night %d: closing now goes back to what was on screen" % ch)
		web.land()
		say(await until(func(): return is_instance_valid(v) and v.status_label.text == "The bell."), "night %d: then it swings" % ch)
		var c := after_closing()
		say(c.some and c.chapter == ch and c.scene == Run.DAWN, "night %d: and closing now keeps it" % ch)
		await until(func(): return current_scene != null and current_scene.scene_file_path == Run.DAWN)

	print("BROWSER, dawn to night four")
	Run.reset()
	Run.dawn = true
	change_scene_to_file(Run.DAWN)
	await until(func(): return current_scene != null and current_scene.scene_file_path == Run.DAWN and current_scene.can_tap)
	web.land()
	current_scene.at = current_scene.lines.size() - 1
	current_scene._next()
	await create_timer(2.0).timeout
	say(current_scene.scene_file_path == Run.DAWN, "the second night doesn't open yet")
	web.land()
	say(await until(func(): return current_scene != null and current_scene.scene_file_path == Run.STREET), "then it does")
	var n := after_closing()
	say(n.some and n.chapter == 4 and n.scene == Run.STREET, "and closing now comes back to night four")

	print("BROWSER, the three questions")
	Run.reset()
	Run.chapter = 4
	Run.dawn = true
	change_scene_to_file(Run.DAWN)
	await until(func(): return current_scene != null and current_scene.scene_file_path == Run.DAWN and current_scene.can_tap)
	web.land()
	var d = current_scene
	d.at = d.lines.size() - 1
	d._next()
	await create_timer(1.5).timeout
	say(d.ask_buttons.is_empty(), "no question yet")
	web.land()
	say(await until(func(): return d.ask_buttons.has("lamps")), "first question")
	for step in [["lamps", "7", "scarier", "lamps"], ["7", "yes", "fun", 7], ["yes", "COPY THEM", "again", "yes"]]:
		var was_closed := after_closing()
		var asked: Dictionary = d.ask_buttons
		d.ask_buttons[step[0]].pressed.emit()
		await create_timer(0.8).timeout
		say(is_same(d.ask_buttons, asked) and not d.ask_buttons.has(step[1]) and d.ask_buttons[step[0]].disabled, "%s: same question, buttons off, while it's on its way" % step[0])
		say(after_closing() == was_closed, "%s: closing now asks it again, as shown" % step[0])
		web.land()
		say(await until(func(): return d.ask_buttons.has(step[1])), "%s: then the next one" % step[0])
		say(after_closing()[step[2]] == step[3], "%s: and closing now keeps the answer" % step[0])

	print("BROWSER, a store that refuses")
	var t := Store.Ticket.new()
	t.settle(false)
	await Run.sure(d, t)
	say(Run.unkept, "the player is told")
	Store.stand_in = null
	Run.forget()
	print("CLOSE ", "PASS" if bad == 0 else "FAIL (%d)" % bad)
	quit(0 if bad == 0 else 1)
