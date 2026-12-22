extends RefCounted
## What carries from one scene to the next in The Same Street Twice, and what the last card sends.
## Lives in memory only: closing the app starts the piece again.

static var chapter := 1
static var mark := {}               # halfway through this night (street_night.gd mark_state)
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
	coin = false
	offered = false
	falls = {1: 0, 4: 0}
	turns = {1: 0, 4: 0}
	secs = {1: 0.0, 4: 0.0}
	scarier = ""
	fun = 0
	again = ""


static func build() -> String:
	return FileAccess.get_file_as_string("res://build.txt").strip_edges() if FileAccess.file_exists("res://build.txt") else "dev"


static func summary() -> String:
	return "Lethemoor street test: scarier night: %s. Fun %d/10. Another night: %s. First night %d min, %d falls. Lamp night %d min, %d falls, open hand %s, coin %s. Build %s, %s %s." % [
		scarier, fun, again, roundi(secs[1] / 60.0), falls[1], roundi(secs[4] / 60.0), falls[4],
		"seen" if offered else "missed", "taken" if coin else "left", build(), OS.get_name(), OS.get_model_name()]
