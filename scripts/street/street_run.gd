extends RefCounted
## What carries from one scene to the next in The Same Street Twice, and what the last card sends.
## Kept on the phone too, so a call or a closed app doesn't cost you the first night.

static var chapter := 1
static var mark := {}               # halfway through this night (street_night.gd mark_state)
static var dawn := false            # the bell has rung: the room after this night comes next
static var coin := false
static var offered := false          # did they get as far as the open hand
static var falls := {1: 0, 4: 0}     # deaths per night
static var turns := {1: 0, 4: 0}
static var secs := {1: 0.0, 4: 0.0}  # time spent on each night, every try counted
static var scarier := ""
static var fun := 0
static var again := ""


static func reset() -> void:
	chapter = 1
	mark = {}
	dawn = false
	coin = false
	offered = false
	falls = {1: 0, 4: 0}
	turns = {1: 0, 4: 0}
	secs = {1: 0.0, 4: 0.0}
	scarier = ""
	fun = 0
	again = ""


const STREET := "res://scenes/street.tscn"
const DAWN := "res://scenes/street_dawn.tscn"
const FILE := "user://street.cfg"
const KEPT := ["chapter", "mark", "dawn", "coin", "offered", "falls", "turns", "secs"]


static func save() -> void:
	var c := ConfigFile.new()
	var now := {chapter = chapter, mark = mark, dawn = dawn, coin = coin, offered = offered, falls = falls, turns = turns, secs = secs}
	for k in KEPT:
		c.set_value("run", k, now[k])
	c.save(FILE)


## True if there is a walk to go back to: past the first bell, or past the first night's halfway mark.
static func restore() -> bool:
	var c := ConfigFile.new()
	if c.load(FILE) != OK:
		return false
	var ch = c.get_value("run", "chapter", 1)
	var mk = c.get_value("run", "mark", {})
	var dw: bool = c.get_value("run", "dawn", false) == true
	if not ch in [1, 4] or not mk is Dictionary or (ch == 1 and mk.is_empty() and not dw):
		return false
	for k in ["pos", "facing", "oil", "hook", "letters"]:
		if not mk.is_empty() and not mk.has(k):
			return false
	chapter = ch
	mark = mk
	dawn = dw
	coin = c.get_value("run", "coin", false) == true
	offered = c.get_value("run", "offered", false) == true
	for pair in [["falls", falls], ["turns", turns], ["secs", secs]]:
		var got = c.get_value("run", pair[0], {})
		if got is Dictionary and got.has(1) and got.has(4):
			pair[1][1] = got[1]
			pair[1][4] = got[4]
	return true


static func next_scene() -> String:
	return DAWN if dawn else STREET


static func forget() -> void:
	if FileAccess.file_exists(FILE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE))


static func build() -> String:
	return FileAccess.get_file_as_string("res://build.txt").strip_edges() if FileAccess.file_exists("res://build.txt") else "dev"


static func summary() -> String:
	return "Lethemoor street test: scarier night: %s. Fun %d/10. Another night: %s. First night %d min, %d falls. Lamp night %d min, %d falls, open hand %s, coin %s. Build %s, %s %s." % [
		scarier, fun, again, roundi(secs[1] / 60.0), falls[1], roundi(secs[4] / 60.0), falls[4],
		"seen" if offered else "missed", "taken" if coin else "left", build(), OS.get_name(), OS.get_model_name()]
