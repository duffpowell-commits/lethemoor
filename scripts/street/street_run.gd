extends RefCounted
## What carries from one scene to the next in The Same Street Twice, and what the last card sends.
## Kept on the phone too, so a call or a closed app doesn't cost you the first night.

const Store = preload("res://scripts/street/street_store.gd")
const Room = preload("res://scripts/sim/room.gd")

static var chapter := 1
static var mark := {}               # halfway through this night (street_night.gd mark_state)
static var dawn := false            # the bell has rung: the room after this night comes next
static var coin := false
static var offered := false          # did they get as far as the open hand
static var falls := {1: 0, 4: 0}     # deaths per night
static var turns := {1: 0, 4: 0}
static var secs := {1: 0.0, 4: 0.0}  # time spent on each night, every try counted
static var asking := false          # the walk is over and the three questions have begun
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
	asking = false
	scarier = ""
	fun = 0
	again = ""


const STREET := "res://scenes/street.tscn"
const DAWN := "res://scenes/street_dawn.tscn"
static var file := "user://street.cfg"      # tests point this at their own file, never the player's
const KEPT := ["chapter", "mark", "dawn", "coin", "offered", "falls", "turns", "secs", "asking", "scarier", "fun", "again"]


## Write the walk down. In a browser the ticket settles when the browser says it is stored; on a phone it's
## a file, and the ticket comes back settled.
static func save() -> Store.Ticket:
	var c := ConfigFile.new()
	var now := {chapter = chapter, mark = mark, dawn = dawn, coin = coin, offered = offered, falls = falls, turns = turns, secs = secs,
		asking = asking, scarier = scarier, fun = fun, again = again}
	for k in KEPT:
		c.set_value("run", k, now[k])
	if Store.used():
		return _put(c.encode_to_text())
	var t := Store.Ticket.new()
	t.settle(c.save(file) == OK)
	return t


static var unkept := false      # the last thing the browser was asked to keep, or to read, it didn't
static var going_on := false    # the player has been told and chose to play on
static var hands_off := false   # there may be a saved walk we couldn't read: write nothing over it


static var torn := false        # a saved walk was there but made no sense: it's been put aside


static func _put(text: String) -> Store.Ticket:
	var t := Store.Ticket.new()
	if hands_off:
		t.settle(false)
	else:
		t = Store.put(text)
	if t.done:
		_heard(t)
	else:
		t.settled.connect(_heard.bind(t))
	return t


static func _heard(t: Store.Ticket) -> void:
	unkept = not t.ok
	if t.ok:
		going_on = false


static func sure(node: Node, t: Store.Ticket) -> bool:
	return await Store.sure(node, t)


## The bell has rung. Written down at once, before anything is drawn: from here closing the app costs nothing.
static func win(night, spent: float) -> Store.Ticket:
	secs[chapter] += spent
	turns[chapter] = night.turn
	mark = {}
	dawn = true
	coin = night.coin
	offered = offered or night.fare_offered
	return save()


## True if there is a walk to go back to: past the first bell, or past the first night's halfway mark.
static func restore() -> bool:
	return FileAccess.file_exists(file) and _read(FileAccess.get_file_as_string(file))


enum Found {NOTHING, WALK, UNREADABLE}


## The same, wherever this game keeps it. "There is none" and "couldn't look" are different answers: an older
## build's file counts only when the browser has said that it has no record of its own.
static func recall(node: Node) -> Found:
	if not Store.used():
		return Found.WALK if restore() else Found.NOTHING
	hands_off = false
	going_on = false
	torn = false
	var t: Store.Ticket = Store.take()
	if not await sure(node, t):
		hands_off = true
		unkept = true
		return Found.UNREADABLE
	unkept = false
	if t.text == "":
		return Found.WALK if restore() else Found.NOTHING
	if t.text == Store.GONE:
		return Found.NOTHING
	if _read(t.text):
		return Found.WALK
	if _too_early(t.text):
		return Found.NOTHING
	# damaged, or from a build we don't know: saving goes on only once that record is safe beside the new one
	var kept := Store.aside()
	if not await sure(node, kept):
		if kept.text == Store.ELSEWHERE and node.is_inside_tree():
			return await recall(node)     # another tab has saved since we looked: look again
		hands_off = true
		unkept = true
		return Found.UNREADABLE
	torn = true
	return Found.NOTHING


## A sound record of a first night that hasn't got to anything worth going back to.
static func _too_early(text: String) -> bool:
	var c := ConfigFile.new()
	if c.parse(text) != OK:
		return false
	var ch = c.get_value("run", "chapter", 0)
	var mk = c.get_value("run", "mark", 0)
	var dw = c.get_value("run", "dawn", 0)
	return ch is int and ch == 1 and mk is Dictionary and mk.is_empty() and dw is bool and not dw


static func _read(text: String) -> bool:
	var c := ConfigFile.new()
	if c.parse(text) != OK:
		return false
	var ch = c.get_value("run", "chapter", 0)
	var mk = c.get_value("run", "mark", {})
	var dw: bool = _yes(c, "dawn")
	if not ch is int or not ch in [1, 4] or not mk is Dictionary or (ch == 1 and mk.is_empty() and not dw):
		return false
	if not mk.is_empty() and not _good_mark(ch, mk):
		return false
	chapter = ch
	mark = mk
	dawn = dw
	coin = _yes(c, "coin")
	offered = _yes(c, "offered")
	asking = dw and ch == 4 and _yes(c, "asking")
	if asking:
		scarier = str(c.get_value("run", "scarier", ""))
		fun = clampi(c.get_value("run", "fun"), 0, 10) if c.get_value("run", "fun", null) is int else 0
		again = str(c.get_value("run", "again", ""))
	for pair in [["falls", falls], ["turns", turns], ["secs", secs]]:
		var got = c.get_value("run", pair[0], {})
		if got is Dictionary and _number(got.get(1)) and _number(got.get(4)):
			pair[1][1] = got[1]
			pair[1][4] = got[4]
	return true


static func _number(v) -> bool:
	return v is int or v is float


## Halfway through a night: everything the street needs to put you back, and a place you can stand.
static func _good_mark(ch: int, mk: Dictionary) -> bool:
	var pos = mk.get("pos")
	# a mark from the other night, or from none, would be thrown away once the street opens, and saved over
	if not mk.get("chapter") is int or mk.chapter != ch:
		return false
	if not pos is Vector2i or not mk.get("facing") is Vector2i or not mk.get("oil") is int or not mk.get("hook") is int \
			or not mk.get("letters") is Array or not mk.get("setting", 0) is int or not mk.get("setting", 0) in [0, 1, 2]:
		return false
	return mk.facing.length_squared() == 1 and not Room.parse(FileAccess.get_file_as_string("res://rooms/street_%d.txt" % ch)).is_wall(pos)


## A record can hold anything: comparing text with true is an error, not a no.
static func _yes(c: ConfigFile, key: String) -> bool:
	var v = c.get_value("run", key, false)
	return v is bool and v


static func next_scene() -> String:
	return DAWN if dawn else STREET


## In a browser the mark that a walk was given up also hides an older build's file, so the file can stay: if the
## mark can't be stored, nothing has been lost.
static func forget() -> Store.Ticket:
	if Store.used():
		return _put(Store.GONE)
	if FileAccess.file_exists(file):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	var t := Store.Ticket.new()
	t.settle(true)
	return t


static func build() -> String:
	return FileAccess.get_file_as_string("res://build.txt").strip_edges() if FileAccess.file_exists("res://build.txt") else "dev"


static func summary() -> String:
	return "Lethemoor street test: scarier night: %s. Fun %d/10. Another night: %s. First night %d min, %d falls. Lamp night %d min, %d falls, open hand %s, coin %s. Build %s, %s %s." % [
		scarier, fun, again, roundi(secs[1] / 60.0), falls[1], roundi(secs[4] / 60.0), falls[4],
		"seen" if offered else "missed", "taken" if coin else "left", build(), OS.get_name(), OS.get_model_name()]
