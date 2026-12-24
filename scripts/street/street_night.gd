extends "res://scripts/sim/night.gd"
## THE SAME STREET TWICE (test piece): one set of streets, walked on two nights.
## Pure rules, no nodes, on top of night.gd. Nothing in One Night uses this file.
##   chapter 1: the dark. Chalk at the forks, the drowned come to your light. Turning is oil-free.
##   chapter 4: the lamps are lit. Someone waits under most of them, back to you. They keep to
##              their lamp unless your light is brighter. Chapel Lane has no lamps, and the bride
##              walks in the dark. Every turn costs oil again.
## Both maps have the same walls (test_street_same_walls).

const MAPS := {1: "res://rooms/street_1.txt", 4: "res://rooms/street_4.txt"}
const START := {1: 75, 4: 70}          # oil you set out with
const LANE_Y := 15                     # Chapel Lane: one straight run, no lamps, no side doors
const LANE_DOOR := Vector2i(10, 15)    # chapter 4's halfway mark (chapter 1's is the yard past the lane)
const MARK_OIL := 45                   # never less than this when you start from the mark
const LANE := Vector2i(11, 20)
const MOUTH := Vector2i(21, 15)        # where the lane opens into the next yard
const HALL := Rect2i(22, 14, 3, 3)     # that yard
const BRIDE_BACK := 3                  # she starts this many steps behind you
const BRIDE_HASTE := 3                 # every this many turns she takes a second step
const LAMP_CALM := 6                   # extra dread that drains each turn in a lamp's circle
const DARK_EASE := 2                   # chapter 4: the dark costs this much less dread a turn (you must walk hooded)
const LAMP_SEEN := 12.5                # tiles: a lit lamp in a straight line shows from here
const NO_WAITER := [Vector2i(4, 24), Vector2i(10, 21)]   # the first two lamps are only lamps
const STAND := [Vector2i(21, 15), Vector2i(22, 15), Vector2i(22, 14), Vector2i(22, 16), Vector2i(23, 14), Vector2i(23, 16)]
## Two of them stand out in the street itself at the end, where the closing picture can see them.
const LAST_SIGHT := {Vector2i(25, 4): Vector2i(25, 5), Vector2i(23, 8): Vector2i(23, 5)}
const FOLLOW_EVERY := 3                # behind you in the dark: many feet, not hurrying
const PATIENCE := 4                    # turns they'll stand in your open light before they close in

enum Act {LAMPS, LANE, GATHERED, FARE, FOLLOW}

var chapter := 1
var act: int = Act.LAMPS
var lit_lamps: Array[Vector2i] = []
var coin := false                      # you took what was held out
var fare_offered := false
var lit_turns := 0                     # turns your light has stood open in front of them
var glimpsed := false                  # chapter 1: the white shape down the lane
var bride := -1
var marked := false
var why_blocked := ""
var about := false                     # the view is turning you right round
var turned := false                    # ...and has
var _free := false                     # this turn burns no oil


## Falling past the halfway mark puts you back there, not at the door: the first half of a night only
## frightens once. (mark: what street_run.gd kept, or {} for the whole night)
static func begin(ch: int, text := "", mark := {}) -> RefCounted:
	var n = load("res://scripts/street/street_night.gd").new()
	n.chapter = ch
	n.room = Room.parse(text if text != "" else FileAccess.get_file_as_string(MAPS[ch]))
	n.fog = n.room.make_fog()
	n.hunter = n.room.hunter
	n.oil = START[ch]
	n.half = true            # two tear-frees a night, like the first nights of the main game
	n.met = true
	n.beat_sent = true       # every scare here is placed by hand
	n.flasks_left = n.room.oil_flasks.duplicate()
	n.hooks_left = n.room.hooks.duplicate()
	n.facing = n.open_way(n.hunter)
	for p: Vector2i in n.room.thralls:
		n.thralls.append(_body(p, "thrall"))
	for p: Vector2i in n.room.corpses:
		n.thralls.append(_body(p, "thrall", {lying = true}))
	if not mark.is_empty():
		n.hunter = mark.pos
		n.facing = Vector2i.RIGHT if ch == 4 else mark.facing   # the lane, not the wall across from it
		n.setting = mark.get("setting", Fog.Lantern.NORMAL)
		n.oil = maxi(mark.oil, MARK_OIL)
		n.hook_wear = mark.hook
		n.letters_read = mark.letters.duplicate()
		n.glimpsed = true
		n.marked = true
		if n.hook_wear > 0:
			n.hooks_left.clear()
	if ch == 1:
		n._chalk_road()
	else:
		n.hook_wear = maxi(n.hook_wear, HOOK_WEAR)   # he straightened it for you
		n.lit_lamps = n.room.lamps.duplicate()
		for p: Vector2i in n.lit_lamps:
			if not p in NO_WAITER:
				n.thralls.append(_body(p, "thrall", {waits = true, home = p}))
		n.bride = n.thralls.size()
		n.thralls.append(_body(Vector2i(LANE.x - 2, LANE_Y), "stalker", {gone = true}))
	n.fog.update(n.lights())
	for th in n.thralls:
		th.seen = false
	return n


static func _body(p: Vector2i, kind: String, extra := {}) -> Dictionary:
	var th := {pos = p, target = null, seen = false, last_seen = null, kind = kind, stun = 0, gone = false,
		lunge_cd = 0, lit_for = 0, roused = false, lying = false, crouched = false,
		waits = false, lifted = false, gathered = false, follows = false}
	th.merge(extra, true)
	return th


# ---------------------------------------------------------------- light

func lights() -> Array:
	var out: Array = super.lights()
	for p in lit_lamps:
		if sees_lamp(p):
			out.append({pos = p, setting = Fog.Lantern.NORMAL})
	return out


func sees_lamp(p: Vector2i) -> bool:
	return Vector2(p - hunter).length() <= LAMP_SEEN and fog.has_los(hunter, p)


## In the circle of a lit lamp: the oil keeps, the dread drains.
func in_lamplight() -> bool:
	for p in lit_lamps:
		if maxi(absi(p.x - hunter.x), absi(p.y - hunter.y)) <= 1 and fog.has_los(hunter, p):
			return true
	return false


func open_light() -> bool:
	return effective() != Fog.Lantern.HOODED


## Free, like always. But open your lantern near a lamp and the head under it comes up.
func set_lantern(s: int) -> void:
	super.set_lantern(s)
	for th in thralls:
		if th.waits:
			th.lifted = open_light() and _sees_light(th)


## A letter on your tile, read at NORMAL or brighter: no turn, no oil (Duff's letter rule, Dec 12).
func can_read() -> bool:
	return not over() and open_light() and room.letters.has(hunter) and not letters_read.has(hunter)


func read_letter() -> bool:
	if not can_read():
		return false
	letters_read.append(hunter)
	return true


## Turning round is one turn here, not two: it's how you look behind you, and stopping halfway at
## every sound left you staring at a wall. (fp_view asks for two quarter turns; the second is nothing.)
func turn_by(side: int) -> Array:
	if over() or (about and turned):
		return []
	_free = chapter == 1
	if about:
		turned = true
		facing = -facing
		facing = Vector2i(facing.y, -facing.x)      # super turns the last quarter
		return super.turn_by(1)
	return super.turn_by(side)


func _end_turn(events: Array) -> Array:
	var lit := open_light()
	if _free or in_lamplight():
		oil += Fog.OIL_COST[effective()]      # paid back before it burns: the last drop never goes out for a moment
	_free = false
	var out: Array = super._end_turn(events)
	if over():
		return out
	if chapter == 4 and not lit:
		dread = maxi(0, dread - DARK_EASE)
	if in_lamplight():
		dread = maxi(0, dread - LAMP_CALM)
	_direct(out)
	return out


# ---------------------------------------------------------------- the waiting ones

func awake_positions() -> Array:
	var out: Array = []
	for th in thralls:
		if not th.gone and not th.lying and not th.waits:
			out.append(th.pos)
	return out


## Set aside for a rule or not, a body still fills its tile: nobody walks onto another.
func live_positions(except: int = -1) -> Array:
	var out: Array = super.live_positions(except)
	for i in thralls.size():
		if i != except and thralls[i].get("aside", false):
			out.append(thralls[i].pos)
	return out


func thrall_at(p: Vector2i) -> int:
	for i in thralls.size():
		if thralls[i].pos == p and thralls[i].get("aside", false):
			return i
	return super.thrall_at(p)


func _aside(on: bool) -> void:   # hide the waiting and the gathered from the ordinary rules for a moment
	for th in thralls:
		if on and not th.gone and (th.waits or th.gathered or (th.follows and not open_light()) or th.get("known", false)):
			th.gone = true
			th.aside = true
		elif not on and th.get("aside", false):
			th.gone = false
			th.aside = false


func _horrors(events: Array) -> void:
	_aside(true)
	super._horrors(events)
	_aside(false)
	if bride >= 0 and thralls[bride].seen:
		thralls[bride].known = true      # she frightens you once; after that you only watch her
	for th in thralls:
		if not th.get("waits", false) or th.gone:
			continue
		var now: bool = fog.get_state(th.pos) == Fog.LIT and Vector2(th.pos - hunter).normalized().dot(Vector2(facing)) > 0.85   # on a phone held upright
		if now and not th.seen and not events.has("waiter_seen"):
			events.append("waiter_seen")
		th.seen = now


func _hear(events: Array) -> void:
	if noises.is_empty():
		return
	_aside(true)
	super._hear(events)
	_aside(false)


func _thralls_act(events: Array) -> void:
	var known: bool = bride >= 0 and thralls[bride].get("known", false)
	if known:
		thralls[bride].known = false     # (only _horrors looks past her)
	for th in thralls:
		if not th.waits or th.gone:
			continue
		if open_light() and _sees_light(th):
			if th.get("lift_turns", 0) >= 1:      # you were told once, by the head coming up
				th.waits = false
				th.lifted = false
				th.target = hunter
				if not events.has("waiter_wakes"):
					events.append("waiter_wakes")
				continue
			th.lifted = true
			th.lift_turns = th.get("lift_turns", 0) + 1
			if not events.has("waiter_lifts"):
				events.append("waiter_lifts")
		else:
			th.lifted = false
			th.lift_turns = 0
	_aside(true)
	super._thralls_act(events)
	_aside(false)
	if known:
		thralls[bride].known = true
	if dead:
		return
	for i in thralls.size():
		var th: Dictionary = thralls[i]
		if th.gone or not th.follows or open_light():
			continue
		if th.stun > 0:
			th.stun -= 1
			continue
		if turn % FOLLOW_EVERY != 0:
			continue
		if _dist(th.pos) == 1:
			if not torn_free:
				_tear_free(th, events)
			else:
				killer = "thrall"
				_mark_killer(th)
				_die("Cold hands, out of the dark. The lantern rolls away.")
				events.append("taken")
				return
			continue
		var reach: Dictionary = room.reachable(th.pos, room.size.x * room.size.y, live_positions(i))
		var path: Array = room.path_in(reach, th.pos, hunter)
		if path.size() > 2:
			th.pos = path[1]
			if not events.has("feet"):
				events.append("feet")


## The bride, chapter 4: held by your light and your eyes, both. She never tires of it here.
func _stalker_act(i: int, events: Array) -> void:
	var th: Dictionary = thralls[i]
	if act != Act.LANE and act != Act.GATHERED:
		return
	if th.stun > 0:
		th.stun -= 1
		return
	for s in (2 if turn % BRIDE_HASTE == 0 else 1):
		if watched(th):
			return
		if _dist(th.pos) == 1:
			killer = "stalker"
			_mark_killer(th)
			_die("Lace, and a cold breath at your neck. You never saw her move.")
			events.append("taken")
			return
		var reach: Dictionary = room.reachable(th.pos, room.size.x * room.size.y, live_positions(i))
		var path: Array = room.path_in(reach, th.pos, hunter)
		if path.size() < 2:
			return
		th.pos = path[1]
		if not events.has("stalker_moved"):
			events.append("stalker_moved")
		fog.update(lights())


func step(p: Vector2i) -> Array:
	why_blocked = ""
	if over() or (p - hunter).abs().x + (p - hunter).abs().y != 1 or room.is_wall(p):
		return []
	var at := thrall_at(p)
	if at >= 0 and thralls[at].waits:
		why_blocked = "waiter"
		return []
	if at >= 0 and thralls[at].gathered:
		if act == Act.GATHERED:              # you back into them, or walk into them
			_quiet()
			facing = p - hunter
			_offer()
			return _end_turn(["the_fare"])
		if open_light():
			why_blocked = "fare"
			return []
		_quiet()                             # lantern shut: they let you between them
		thralls[at].pos = hunter
		facing = p - hunter
		hunter = p
		return _end_turn(["between_them"])
	return super.step(p)


func hook() -> Array:
	var at := hook_target() if hook_wear > 0 else -1
	var out: Array = super.hook()
	if at >= 0 and not out.is_empty() and thralls[at].waits:
		thralls[at].waits = false
		thralls[at].target = hunter
	return out


# ---------------------------------------------------------------- the night's shape

func _direct(events: Array) -> void:
	if not marked and (HALL.has_point(hunter) if chapter == 1 else hunter == LANE_DOOR):
		marked = true
		events.append("mark")
	if chapter == 1:
		if not glimpsed and hunter.y == LANE_Y and hunter.x >= LANE.x + 2 and hunter.x <= LANE.x + 5 and facing == Vector2i.RIGHT:
			glimpsed = true
			events.append("glimpse")
		return
	match act:
		Act.LAMPS:
			if hunter.y == LANE_Y and hunter.x >= LANE.x + 1 and hunter.x <= LANE.y:
				var at := Vector2i(hunter.x - BRIDE_BACK, LANE_Y)
				if in_view(at) and open_light():
					return   # never step out of thin air while you watch
				if thrall_at(at) >= 0:
					return   # somebody that woke is standing there: she waits a step
				thralls[bride].pos = at
				thralls[bride].gone = false
				act = Act.LANE
				events.append("silk")
		Act.LANE:
			# you've looked back, and your light is open: every lamp down the street lets go of its own
			if HALL.has_point(hunter):
				if not thralls[bride].gone:       # you ran for the lamp and made it: she stops at the edge of it
					thralls[bride].gone = true
					events.append("silk_stops")
			elif facing == Vector2i.LEFT and hunter.y == LANE_Y and open_light() and hunter.x >= LANE.x + 2 and hunter.x <= LANE.y:
				_gather()
		Act.FARE:
			lit_turns = lit_turns + 1 if open_light() else 0
			if lit_turns >= PATIENCE:
				_follow()
				events.append("they_close")
			elif not HALL.has_point(hunter) and hunter != MOUTH and hunter.x > MOUTH.x:
				_follow()
				events.append("feet")


func _gather() -> void:
	act = Act.GATHERED
	var k := 0
	for th in thralls:
		if th.kind != "thrall" or th.gone or k >= STAND.size():
			continue
		th.waits = false
		th.lifted = false
		th.target = null
		th.crouched = false
		th.gathered = true
		th.pos = STAND[k]
		k += 1


func _offer() -> void:
	act = Act.FARE
	fare_offered = true
	lit_turns = -1               # the turn the hand opens isn't one of theirs
	thralls[bride].gone = true   # she won't come where they are


func mark_state() -> Dictionary:
	return {chapter = chapter, pos = hunter, facing = facing, oil = oil, hook = hook_wear, letters = letters_read.duplicate(), setting = setting}


func can_take_coin() -> bool:
	return act == Act.FARE and not coin and not over()


func take_coin() -> bool:
	if not can_take_coin():
		return false
	coin = true
	return true


func _follow() -> void:
	act = Act.FOLLOW
	for th in thralls:
		if th.gathered:
			th.gathered = false
			th.follows = true
			th.target = hunter
			th.stun = 1


## After the bell: each back under its lamp, facing the glass.
func return_to_lamps() -> void:
	for th in thralls:
		if th.has("home") and th.kind == "thrall":
			th.gone = false
			th.lifted = false
			th.pos = LAST_SIGHT.get(th.home, th.home)
			th.waits = true
			th.follows = false
			th.gathered = false
