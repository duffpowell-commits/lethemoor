extends SceneTree
## The Same Street Twice: can closing the game lose something it has already shown you? Runs the real scenes.
##   godot --headless --path . --script tools/street_close_check.gd      -> CLOSE PASS
## 1. Phone: a real file. The win is in it while the step onto the bell is still being drawn.
## 2. Browser: a stand-in for the browser's store that keeps nothing until told to. For each bell, for the way
##    into night four and for each answer: while the save is still on its way the game must not show that it
##    counted, and once the game does show it, the store must hold it.
## 3. A browser that refuses, never answers, or can't be read: the player is told on the screen they're on, and
##    nothing saved before is written over.
## The real browser half (street_store.gd's JavaScript) can't run here. Writes only to its own save file.

const Run = preload("res://scripts/street/street_run.gd")
const Store = preload("res://scripts/street/street_store.gd")
const Notice = preload("res://scripts/street/street_notice.gd")
const TITLE := "res://scenes/street_title.tscn"
const MARK := "[run]\nchapter=1\ndawn=false\nmark={\"chapter\": 1, \"pos\": %s, \"facing\": Vector2i(1, 0), \"oil\": 40, \"hook\": 0, \"letters\": [], \"setting\": 1}\n"
const OWN := "user://street_close_check.cfg"


class SlowBrowser extends RefCounted:
	var stored := ""
	var on_its_way: Array = []
	var refuses := false      # says no to everything, straight away
	var deaf := false         # never answers anything
	var writes := 0

	var says := ""            # refuses, with this reason

	func put(text: String, t) -> void:
		writes += 1
		if says != "":
			t.settle(false, says)
		elif refuses:
			t.settle(false)
		else:
			on_its_way.append([text, t])

	var torn := ""

	var refuse_aside := false

	func aside(t) -> void:
		if refuse_aside:
			t.settle(false)
		else:
			torn = stored
			t.settle(true)

	func take(t) -> void:
		if refuses:
			t.settle(false)
		elif not deaf:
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


## A button on screen by the words on it, whoever put it there.
func button(words: String) -> Button:
	if current_scene == null:
		return null
	for b: Button in current_scene.find_children("*", "Button", true, false):
		if b.text == words and b.is_visible_in_tree() and not b.is_queued_for_deletion() and not b.get_parent().is_queued_for_deletion():
			return b
	return null


func line_up() -> bool:
	for l: Label in current_scene.find_children("*", "Label", true, false):
		if l.text == Notice.LINE and l.is_visible_in_tree():
			return true
	return false


func at_the_title() -> void:
	Run.reset()
	change_scene_to_file(TITLE)
	await frames(2)
	await until(func(): return current_scene != null and current_scene.scene_file_path == TITLE)
	await frames(4)


func at_the_questions() -> Node:
	Run.reset()
	Run.chapter = 4
	Run.dawn = true
	web.refuses = false
	change_scene_to_file(Run.DAWN)
	await frames(2)
	await until(func(): return current_scene != null and current_scene.scene_file_path == Run.DAWN and current_scene.can_tap)
	web.land()
	var q = current_scene
	q.at = q.lines.size() - 1
	q._next()
	await until(func(): return not web.on_its_way.is_empty())
	web.land()
	await until(func(): return q.ask_buttons.has("first"))
	return q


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

	print("LETHEMOOR'S TITLE")
	var hints := ConfigFile.new()
	hints.load("user://lethemoor.cfg")
	hints.set_value("hints", "on", true)
	hints.set_value("hints", "seen", ["move"])
	hints.save("user://lethemoor.cfg")
	preload("res://scripts/fp_view.gd").title_done = false
	change_scene_to_file("res://scenes/fp_room.tscn")
	say(await until(func(): return button("THE SAME STREET TWICE") != null) and button("BEGIN THE NIGHT") != null, "both ways to play are on it")
	button("THE SAME STREET TWICE").pressed.emit()
	say(await until(func(): return button("BEGIN") != null) and current_scene.scene_file_path == TITLE, "the second opens the street's own title")
	button("BEGIN").pressed.emit()
	await until(func(): return current_scene != null and current_scene.scene_file_path == Run.STREET and current_scene.game != null)
	await frames(3)
	current_scene._set_pad(true)
	hints.load("user://lethemoor.cfg")
	say(hints.get_value("hints", "on") == true and hints.get_value("hints", "seen") == ["move"] and hints.get_value("controls", "pad") == true, "changing the buttons there leaves Lethemoor's hints alone")
	await at_the_title()
	await until(func(): return button("BACK") != null)
	button("BACK").pressed.emit()
	say(await until(func(): return button("BEGIN THE NIGHT") != null), "BACK: Lethemoor's title again")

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

	print("BROWSER, a refused save says so on the screen you're on")
	for ch in [1, 4]:
		web.refuses = false
		var v = await at_the_bell(ch)
		web.land()
		web.refuses = true
		v.act("forward")
		say(await until(func(): return button(Notice.AGAIN) != null), "night %d: a card comes up" % ch)
		say(v.status_label.text != "The bell." and line_up(), "night %d: the bell hasn't rung, and the line says it isn't saving" % ch)
		web.refuses = false
		button(Notice.AGAIN).pressed.emit()
		await frames(3)
		web.land()
		say(await until(func(): return is_instance_valid(v) and v.status_label.text == "The bell."), "night %d: try again, it's stored, it swings" % ch)
		var c := after_closing()
		say(c.some and c.chapter == ch and c.scene == Run.DAWN and not line_up(), "night %d: kept, and the line is gone" % ch)
		await until(func(): return current_scene != null and current_scene.scene_file_path == Run.DAWN)
	d = await at_the_questions()
	for why in [[Store.ELSEWHERE, Notice.OTHER_TAB, "another tab has moved on"], [Store.UNSURE, Notice.NO_WORD, "the browser never said how it went"]]:
		web.says = why[0]
		d.ask_buttons["first"].pressed.emit()
		say(await until(func(): return button(Notice.GO_ON) != null) and button(Notice.GO_ON).get_parent().get_child(0).text == why[1], why[2] + ": the card says that")
		web.says = ""
		d = await at_the_questions()
	web.refuses = true
	d.ask_buttons["first"].pressed.emit()
	say(await until(func(): return button(Notice.GO_ON) != null) and d.ask_buttons.has("first"), "answer: a card, and still the same question")
	button(Notice.GO_ON).pressed.emit()
	await frames(3)
	say(await until(func(): return d.ask_buttons.has("7")) and line_up(), "answer: go on, and the line stays up over the questions")
	d.ask_buttons["7"].pressed.emit()
	await frames(3)
	say(await until(func(): return d.ask_buttons.has("yes")) and button(Notice.GO_ON) == null and line_up(), "answer: told once, not at every question")

	print("BROWSER, a place that can't be read is not \"no place\"")
	Run.reset()
	Run.dawn = true                  # what an older build left behind: the first dawn
	Store.stand_in = null
	Run.save()
	Store.stand_in = web
	Run.reset()
	Run.chapter = 4
	Run.dawn = true
	Run.asking = true                # and what the browser really holds: the last questions
	web.refuses = false
	Run.save()
	web.land()
	var held := web.stored
	web.refuses = true
	await at_the_title()
	say(await until(func(): return button("PLAY WITHOUT SAVING") != null) and button("CONTINUE") == null, "no CONTINUE from the older file, a card instead")
	web.refuses = false
	button(Notice.AGAIN).pressed.emit()
	say(await until(func(): return button("CONTINUE") != null) and Run.asking, "try again: CONTINUE, to the newest place")
	web.refuses = true
	await at_the_title()
	await until(func(): return button("PLAY WITHOUT SAVING") != null)
	button("PLAY WITHOUT SAVING").pressed.emit()
	await until(func(): return button("BEGIN") != null)
	web.refuses = false              # storage comes back while they play
	var wrote := web.writes
	button("BEGIN").pressed.emit()
	await until(func(): return current_scene != null and current_scene.scene_file_path == Run.STREET)
	await frames(5)
	Run.save()
	web.land()
	say(web.writes == wrote and web.stored == held and line_up(), "play without saving: the unread place is never written over, and the line says so")
	web.stored = ""
	await at_the_title()
	say(await until(func(): return button("CONTINUE") != null) and Run.chapter == 1 and Run.dawn, "a browser that says it has none: the older file counts")
	web.stored = Store.GONE
	await at_the_title()
	say(await until(func(): return button("BEGIN") != null) and button("CONTINUE") == null, "a walk that was given up stays given up")

	web.stored = MARK % "Vector2i(10, 15)"
	await at_the_title()
	say(await until(func(): return button("CONTINUE") != null) and not Run.torn, "a sound halfway mark: CONTINUE")
	button("CONTINUE").pressed.emit()
	await until(func(): return current_scene != null and current_scene.scene_file_path == Run.STREET and current_scene.game != null)
	web.land()
	say(current_scene.game.hunter == Vector2i(10, 15) and current_scene.game.facing == Vector2i.RIGHT and after_closing().some, "and it opens the street right there, with the mark still kept")
	Run.reset()
	Run.save()
	web.land()
	await at_the_title()
	say(await until(func(): return button("BEGIN") != null) and web.torn == "" and not Run.torn, "a first night barely begun: BEGIN, and nothing called damaged")
	for text in ["not a walk at all", held.replace("chapter=4", "chapter=9"), "[run]\nchapter=4\nmark={\"pos\": 3}\n", "[run]\nchapter=1\nmark=\"x\"\ndawn=\"y\"\n",
			MARK % "Vector2i(0, 0)", (MARK % "Vector2i(10, 15)").replace("\"chapter\": 1, ", ""),
			(MARK % "Vector2i(10, 15)").replace("\"chapter\": 1", "\"chapter\": 4"), MARK % "\"here\""]:
		web.torn = ""
		web.stored = text
		web.refuses = false
		await at_the_title()
		say(await until(func(): return button("BEGIN") != null) and button("CONTINUE") == null and web.torn == text and Run.torn, "a damaged place: kept beside, and the title says so")
	web.stored = "not a walk at all"
	web.torn = ""
	web.refuse_aside = true
	await at_the_title()
	say(await until(func(): return button("PLAY WITHOUT SAVING") != null) and Run.hands_off, "a damaged place that can't be kept beside: a card, and nothing is written over it")
	web.refuse_aside = false

	print("BROWSER, no answer at all")
	Store.give_up = 0.5
	web.deaf = true
	await at_the_title()
	say(await until(func(): return button("PLAY WITHOUT SAVING") != null), "reading: gives up and says so")
	web.deaf = false
	Run.hands_off = false
	var t: Store.Ticket = Run.save()
	say(not await Run.sure(current_scene, t) and Run.unkept, "saving: gives up")
	web.land()
	say(not t.ok and Run.unkept, "a word that comes later changes nothing")
	Store.give_up = 15.0

	print("BROWSER, Begin Again while the browser is thinking")
	web.stored = held
	await at_the_title()
	await until(func(): return button("BEGIN AGAIN") != null)
	var again := button("BEGIN AGAIN")
	var go_back := button("CONTINUE")
	again.pressed.emit()
	await create_timer(0.6).timeout
	say(current_scene.scene_file_path == TITLE and go_back.disabled and again.disabled, "it waits, and neither button can be pressed")
	say(Run.asking and after_closing().chapter == 4, "the old walk is still there until it's cleared")
	web.land()
	say(await until(func(): return current_scene != null and current_scene.scene_file_path == Run.STREET) and Run.chapter == 1 and web.stored == Store.GONE, "cleared: the first night opens")
	web.land()
	web.stored = held
	await at_the_title()
	await until(func(): return button("BEGIN AGAIN") != null)
	web.refuses = true
	button("BEGIN AGAIN").pressed.emit()
	say(await until(func(): return button(Notice.GO_ON) != null) and current_scene.scene_file_path == TITLE, "it can't be cleared: a card, still on the title")
	button(Notice.GO_ON).pressed.emit()
	await until(func(): return current_scene != null and current_scene.scene_file_path == Run.STREET)
	web.refuses = false
	await frames(3)
	Run.save()
	web.land()
	say(web.stored == held and line_up(), "go on: the old walk is left alone, as the card said")
	Run.hands_off = false
	Run.going_on = false
	Run.unkept = false
	Store.stand_in = null
	Run.forget()
	print("CLOSE ", "PASS" if bad == 0 else "FAIL (%d)" % bad)
	quit(0 if bad == 0 else 1)
