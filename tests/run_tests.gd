extends SceneTree
## Headless rule tests. Run before every push:
##   godot --headless --path . --script tests/run_tests.gd
## Exits with code 1 if any test fails.

const Fog = preload("res://scripts/sim/fog.gd")
const Room = preload("res://scripts/sim/room.gd")
const Night = preload("res://scripts/sim/night.gd")
const SettingsMigrate = preload("res://scripts/settings_migrate.gd")

var failures := 0
var passed := 0


func _init() -> void:
	for m in get_method_list():
		if m.name.begins_with("test_"):
			var before := failures
			call(m.name)
			if failures == before:
				passed += 1
			else:
				print("FAIL ", m.name)
	print("%d passed, %d failed" % [passed, failures])
	quit(1 if failures > 0 else 0)


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		print("  assertion failed: ", msg)


func open_room(w := 9, h := 9) -> RefCounted:
	return Fog.create(w, h)


func test_everything_starts_dark() -> void:
	var f = open_room()
	check(f.get_state(Vector2i(4, 4)) == Fog.DARK, "fresh grid is dark")


func test_radius_per_setting() -> void:
	var f = open_room()
	var c := Vector2i(4, 4)
	check(f.lit_by(c, Fog.Lantern.HOODED).size() == 1, "hooded lights only your own tile")
	check(Vector2i(6, 4) in f.lit_by(c, Fog.Lantern.NORMAL), "normal reaches 2 tiles")
	check(not (Vector2i(7, 4) in f.lit_by(c, Fog.Lantern.NORMAL)), "normal stops at 2")
	check(Vector2i(8, 4) in f.lit_by(c, Fog.Lantern.BRIGHT), "bright reaches 4")
	check(Vector2i(5, 6) in f.lit_by(c, Fog.Lantern.NORMAL), "radius is round, not a diamond")
	check(not (Vector2i(6, 6) in f.lit_by(c, Fog.Lantern.NORMAL)), "and not a square")


func test_walls_block_light() -> void:
	var f = open_room()
	f.walls[f.idx(Vector2i(5, 4))] = 1
	var lit = f.lit_by(Vector2i(4, 4), Fog.Lantern.BRIGHT)
	check(Vector2i(5, 4) in lit, "you see the wall itself")
	check(not (Vector2i(6, 4) in lit), "but not behind it")
	check(not (Vector2i(8, 4) in lit), "or far behind it")


func test_lit_fades_to_remembered() -> void:
	var f = open_room()
	f.update([{pos = Vector2i(1, 1), setting = Fog.Lantern.NORMAL}])
	check(f.get_state(Vector2i(2, 1)) == Fog.LIT, "lit while the lantern is there")
	f.update([{pos = Vector2i(7, 7), setting = Fog.Lantern.NORMAL}])
	check(f.get_state(Vector2i(2, 1)) == Fog.REMEMBERED, "remembered after you leave")
	check(f.get_state(Vector2i(7, 6)) == Fog.LIT, "new spot lit")
	check(f.get_state(Vector2i(4, 1)) == Fog.DARK, "never-seen stays dark")


func test_oil_burn() -> void:
	check(Fog.burn(5, Fog.Lantern.BRIGHT) == 3, "bright burns 2")
	check(Fog.burn(5, Fog.Lantern.NORMAL) == 4, "normal burns 1")
	check(Fog.burn(5, Fog.Lantern.HOODED) == 5, "hooded burns nothing")
	check(Fog.burn(1, Fog.Lantern.BRIGHT) == 0, "oil never goes negative")


func test_flicker_only_for_unlit_nearby() -> void:
	var f = open_room()
	var me := Vector2i(4, 4)
	f.update([{pos = me, setting = Fog.Lantern.NORMAL}])
	check(not f.flickers(me, [Vector2i(5, 4)]), "a lit enemy doesn't flicker (you can see it)")
	check(f.flickers(me, [Vector2i(7, 4)]), "unlit enemy 3 tiles away flickers")
	check(not f.flickers(me, [Vector2i(8, 8)]), "far enemy doesn't")


func test_room_parses() -> void:
	var r = Room.parse(FileAccess.get_file_as_string("res://rooms/quay_01.txt"))
	check(r.size == Vector2i(11, 14), "quay_01 is 11x14, got %s" % r.size)
	check(r.hunter != Vector2i(-1, -1), "has a hunter start")
	check(r.thralls.size() == 3, "has 3 thralls")
	check(r.exits.size() == 1, "has an exit")
	var f = r.make_fog()
	check(f.is_wall(Vector2i(0, 0)), "corner is wall")
	check(not f.is_wall(r.hunter), "hunter stands on floor")


func test_reach_and_path() -> void:
	var r = Room.parse("#####\n#H..#\n#.#.#\n#..T#\n#####")
	var reach: Dictionary = r.reachable(r.hunter, 4, r.thralls)
	check(reach.has(Vector2i(3, 2)), "can reach round the pillar")
	check(not reach.has(Vector2i(2, 2)), "can't stand in a wall")
	check(not reach.has(r.thralls[0]), "can't walk into a seen thrall")
	check(not r.reachable(r.hunter, 1).has(Vector2i(2, 1) + Vector2i(1, 0)), "2 steps away is out of a 1-step reach")
	var p: Array = r.path_in(reach, r.hunter, Vector2i(3, 2))
	check(p.size() == 4, "path to (3,2) is 4 tiles incl. both ends, got %d" % p.size())
	check(p[0] == r.hunter and p[-1] == Vector2i(3, 2), "path starts at the hunter and ends at the target")
	for i in range(1, p.size()):
		check((p[i] - p[i - 1]).abs().x + (p[i] - p[i - 1]).abs().y == 1, "every step is one tile, 4-way")
	check(r.path_in(reach, r.hunter, Vector2i(2, 2)).is_empty(), "no path into a wall")


# ---------------------------------------------------------------- M1b: turns, dread, thralls

const CORRIDOR := "###########\n#H.......T#\n###########"


func test_one_step_per_turn() -> void:
	var n = Night.start("#####\n#H..#\n#####")
	check(not n.can_step(Vector2i(3, 1)), "can't jump two tiles")
	check(not n.can_step(Vector2i(1, 0)), "can't step into a wall")
	check(n.step(Vector2i(2, 1)).size() >= 0 and n.hunter == Vector2i(2, 1), "one tile moves you")
	check(n.turn == 1, "a step is a turn")
	check(n.oil == Night.START_OIL - 1, "normal burns 1 oil per step, got %d" % n.oil)


func test_bright_burns_two_hooded_none() -> void:
	var n = Night.start("######\n#H...#\n######")
	n.set_lantern(Fog.Lantern.BRIGHT)
	n.step(Vector2i(2, 1))
	check(n.oil == Night.START_OIL - 2, "bright burns 2")
	n.set_lantern(Fog.Lantern.HOODED)
	n.step(Vector2i(3, 1))
	check(n.oil == Night.START_OIL - 2, "hooded burns nothing")


func test_dread_rises_in_dark_falls_in_light() -> void:
	var n = Night.start("#####\n#H..#\n#####")
	n.set_lantern(Fog.Lantern.HOODED)
	n.wait()
	n.wait()
	check(n.dread == Night.DREAD_DARK * 2, "two dark turns add dread, got %d" % n.dread)
	n.set_lantern(Fog.Lantern.NORMAL)
	n.wait()
	check(n.dread == Night.DREAD_DARK * 2 + Night.DREAD_LIT, "a lit turn takes some back")


func test_no_oil_means_dark() -> void:
	var n = Night.start("#####\n#H..#\n#####")
	n.oil = 1
	var ev: Array = n.wait()
	check(n.oil == 0 and ev.has("out_of_oil"), "last drop burns, and you're told")
	check(n.effective() == Fog.Lantern.HOODED, "no oil = hooded, whatever the button says")
	n.wait()
	check(n.dread == Night.DREAD_DARK, "and the dark feeds dread (dread never goes below 0), got %d" % n.dread)


func test_panic_spills_oil() -> void:
	var n = Night.start("#####\n#H..#\n#####")
	n.set_lantern(Fog.Lantern.HOODED)
	n.dread = Night.DREAD_MAX - 1
	var ev: Array = n.wait()
	check(ev.has("panic"), "hitting max dread panics")
	check(n.oil == Night.START_OIL - Night.PANIC_OIL, "panic spills oil")
	check(n.dread == Night.PANIC_RESET, "and dread drops back")


func test_thrall_walks_to_the_light() -> void:
	var n = Night.start(CORRIDOR)   # thrall 8 tiles off, normal notices at 5
	n.wait()
	check(n.thralls[0].pos == Vector2i(9, 1), "normal light 8 tiles off: unnoticed")
	n.set_lantern(Fog.Lantern.BRIGHT)
	n.wait()
	check(n.thralls[0].pos == Vector2i(8, 1), "bright: it sees you and comes")


func test_hooding_loses_it() -> void:
	var n = Night.start(CORRIDOR)
	n.set_lantern(Fog.Lantern.BRIGHT)
	n.wait()                       # it saw you at (1,1): target set
	n.set_lantern(Fog.Lantern.HOODED)
	n.step(Vector2i(2, 1))
	n.step(Vector2i(1, 1))
	check(n.thralls[0].target == Vector2i(1, 1) or n.thralls[0].target == null, "it only knows where it last saw you")
	var n2 = Night.start("#########\n#H......#\n#.#####.#\n#.......#\n######T##\n#########")
	n2.set_lantern(Fog.Lantern.HOODED)
	for i in 3:
		n2.wait()
	check(n2.thralls[0].pos == Vector2i(6, 4), "hooded and far: it never notices")


func test_adjacent_thrall_takes_you() -> void:
	var n = Night.start("######\n#H.T.#\n######")
	n.torn_free = true   # already torn free once tonight: this one keeps you
	n.set_lantern(Fog.Lantern.HOODED)
	var ev: Array = n.wait()
	check(not n.dead, "two tiles off and hooded: still alive (it noticed nothing)")
	n.set_lantern(Fog.Lantern.NORMAL)
	ev = n.wait()
	check(ev.has("crouch"), "lit, two off: it crouches")
	ev = n.wait()
	check(n.thralls[0].pos == Vector2i(2, 1), "then it closes in")
	ev = n.wait()
	check(n.dead and ev.has("taken"), "next to you on its turn: you die")
	check(n.step(Vector2i(1, 1)).is_empty(), "the dead don't walk")


func test_walking_into_unseen_thrall() -> void:
	var f = Night.start("#####\n#HT.#\n#####")
	f.set_lantern(Fog.Lantern.HOODED)
	var fe: Array = f.step(Vector2i(2, 1))
	check(not f.dead and "torn_free" in fe and f.hunter == Vector2i(1, 1) and f.thralls[0].pos == Vector2i(3, 1),
			"the first time tonight: its hands are on you, you wrench free and it staggers back")
	var n = Night.start("#####\n#HT.#\n#####")
	n.torn_free = true
	n.set_lantern(Fog.Lantern.HOODED)
	check(n.can_step(Vector2i(2, 1)), "you can't see it, so you can step there")
	var ev: Array = n.step(Vector2i(2, 1))
	check(n.dead and ev.has("grabbed"), "and it has you")
	var m = Night.start("#####\n#HT.#\n#####")
	check(not m.can_step(Vector2i(2, 1)), "lit, you see it and can't walk into it")


func test_horror_spikes_dread_once() -> void:
	var n = Night.start("##########\n#H.......#\n##########")
	n.thralls.append({pos = Vector2i(5, 1), target = null, seen = false, last_seen = null})
	n.set_lantern(Fog.Lantern.BRIGHT)
	var ev: Array = n.wait()
	check(ev.has("horror"), "a thrall stepping into your light is a horror")
	var d: int = n.dread
	n.set_lantern(Fog.Lantern.NORMAL)
	n.step(Vector2i(2, 1))
	check(n.dread <= d + Night.DREAD_HORROR, "dread doesn't spike every turn for the same sighting")


func test_reaching_exit_escapes() -> void:
	var n = Night.start("#####\n#H.E#\n#####")
	n.step(Vector2i(2, 1))
	var ev: Array = n.step(Vector2i(3, 1))
	check(n.escaped and ev.has("escaped"), "the exit ends the night")


# ---------------------------------------------------------------- first-person test: facing


func test_turning_costs_a_turn() -> void:
	var n = Night.start("#####\n#...#\n#.H.#\n#...#\n#####")
	check(n.facing == Vector2i.UP, "you start facing up the map")
	n.turn_by(1)
	check(n.facing == Vector2i.RIGHT, "turn right: up -> right")
	check(n.turn == 1 and n.oil == Night.START_OIL, "a turn is a turn, but turning your head burns no oil (Dec 2)")
	n.turn_by(-1)
	n.turn_by(-1)
	check(n.facing == Vector2i.LEFT, "two lefts from right -> left")
	for i in 4:
		n.turn_by(1)
	check(n.facing == Vector2i.LEFT, "four rights: back where you were")


func test_back_step_keeps_facing() -> void:
	var n = Night.start("#####\n#...#\n#.H.#\n#...#\n#####")
	n.step_dir(-n.facing)
	check(n.hunter == Vector2i(2, 3) and n.facing == Vector2i.UP, "backing up keeps your eyes forward")
	n.step_dir(Vector2i.RIGHT)
	check(n.facing == Vector2i.RIGHT, "walking sideways turns you that way")


func test_last_seen_marker_goes_stale() -> void:
	var n = Night.start(CORRIDOR)
	check(n.thralls[0].last_seen == null, "never seen: no marker")
	n.set_lantern(Fog.Lantern.BRIGHT)
	for i in 10:   # it notices and shambles closer until it's in the light
		n.wait()
		if n.thralls[0].last_seen != null:
			break
	check(n.thralls[0].last_seen == n.thralls[0].pos, "in your light: the marker is where it is")
	var seen_at: Vector2i = n.thralls[0].last_seen
	n.set_lantern(Fog.Lantern.HOODED)
	n.step(Vector2i(2, 1))
	check(n.thralls[0].last_seen == seen_at, "out of the light: the marker stays where you saw it")


func test_ringing_the_bell_wins_with_grade() -> void:
	var n = Night.start("####\n#HB#\n####")
	n.step(Vector2i(2, 1))
	check(n.escaped and n.rang, "stepping on the bell rings it and ends the night")
	check(n.points() == n.oil, "no letters: points = oil left")
	check(n.grade() == Night.UNMET_CAP and n.capped(), "nothing faced tonight: the grade stops at B")
	n.met = true
	check(n.grade() == "S" if n.oil >= 35 else true, "grade from points")


func test_every_night_gets_a_scare() -> void:
	var text := FileAccess.get_file_as_string("res://rooms/one_night.txt")
	var n = Night.start_dealt(text, 21, false, true)
	n.set_lantern(Fog.Lantern.HOODED)
	var ev: Array = []
	for i in Night.BEAT_TURN:
		ev += n.wait()
	check(n.met or ("scent" in ev and n.beat_sent), "by BEAT_TURN, with nothing met, a thrall catches your scent")
	if "scent" in ev:
		var th = n.thralls.filter(func(t): return t.target == n.hunter and t.get("kind", "thrall") == "thrall")
		check(not th.is_empty(), "and it's coming for you")


func test_scent_retries_when_no_safe_spawn() -> void:
	var n = Night.start("###############\n#H..........T.#\n###############")
	n.turn = Night.BEAT_TURN
	var ev: Array = []
	# Temporarily block every candidate with a burning slick.
	for x in range(7, 11):
		n.slicks[Vector2i(x, 1)] = 3
	n._beat(ev)
	check(not n.beat_sent and not ev.has("scent"), "no safe spot does not spend scent beat")
	n.slicks.clear()
	n.turn += 1
	n._beat(ev)
	check(n.beat_sent and ev.has("scent"), "later safe spot triggers scent")
	var count := ev.count("scent")
	n._beat(ev)
	check(ev.count("scent") == count, "successful beat only fires once")


func test_letter_needs_bright() -> void:
	var n = Night.start("#####\n#HNN#\n#...#\n#####")
	var ev: Array = n.step(Vector2i(2, 1))
	check("letter_dim" in ev and n.letters_read.is_empty(), "normal light can't read a letter")
	n.set_lantern(Fog.Lantern.BRIGHT)
	ev = n.step(Vector2i(3, 1))
	check("letter" in ev and n.letters_read.size() == 1, "bright light reads it")
	check(n.points() == n.oil + Night.LETTER_POINTS, "a letter adds to the score")


func test_oil_flask_pickup_once() -> void:
	var n = Night.start("#####\n#HO.#\n#####")
	var before: int = n.oil
	var ev: Array = n.step(Vector2i(2, 1))
	check("oil" in ev and n.oil == before - 1 + Night.FLASK_OIL, "flask adds oil (after the step's burn)")
	n.step(Vector2i(3, 1))
	n.step(Vector2i(2, 1))
	check(n.flasks_left.is_empty(), "a flask is picked up only once")


func test_one_night_map_is_winnable() -> void:
	var r = Room.parse(FileAccess.get_file_as_string("res://rooms/one_night.txt"))
	var reach: Dictionary = r.reachable(r.hunter, 999)
	check(r.bells.size() == 1 and reach.has(r.bells[0]), "the bell can be reached")
	for p in r.letters + r.oil_flasks:
		check(reach.has(p), "every letter and flask can be reached")
	for t in r.thralls:
		check((t - r.hunter).length() > 5.5, "no thrall notices you on turn 0")


const HALL := "#########\n#H.....S#\n#########"


func test_stalker_frozen_while_watched() -> void:
	var n = Night.start(HALL)
	n.facing = Vector2i.UP      # start looking at the wall: turn right to face her
	n.set_lantern(Fog.Lantern.BRIGHT)
	var at: Vector2i = n.thralls[0].pos
	check(n.thralls[0].kind == "stalker", "S parses as a stalker")
	n.turn_by(1)   # she is 6 away, outside BRIGHT radius 4: unlit, so she comes
	check(n.facing == Vector2i.RIGHT, "now facing down the hall")
	check(n.thralls[0].pos.x <= at.x - 1, "unlit: she moves")
	for i in 4:
		n.wait()
	check(not n.dead, "lit and looked at: she can't reach you")
	check(n.watched(n.thralls[0]), "she stands frozen in the light, in view")


func test_stalker_gets_you_when_you_look_away() -> void:
	var n = Night.start(HALL)
	n.facing = Vector2i.UP
	n.set_lantern(Fog.Lantern.BRIGHT)
	n.turn_by(1)
	for i in 4:
		n.wait()
	n.turn_by(-1)   # look away (up the wall): with your back to her she closes a step a turn
	for i in 6:
		if not n.dead:
			n.wait()
	check(n.dead, "looking away lets her close the gap")


func test_in_view_cone() -> void:
	var n = Night.start(HALL)
	n.facing = Vector2i.RIGHT
	check(n.in_view(n.hunter + Vector2i(3, 0)), "straight ahead is in view")
	check(n.in_view(n.hunter + Vector2i(3, 1)), "a little off to the side is in view")
	check(not n.in_view(n.hunter + Vector2i(0, 1)), "beside you is not")
	check(not n.in_view(n.hunter + Vector2i(-2, 0)), "behind you is not")


func test_start_facing_open_corridor() -> void:
	var g = Night.start(FileAccess.get_file_as_string("res://rooms/one_night.txt"))
	var ahead: Vector2i = g.hunter + g.facing
	check(not g.room.is_wall(ahead), "start facing a wall")
	check(g.facing == Vector2i.RIGHT, "one_night starts looking down the long corridor east")


func test_danger_notes_most_pressing_first() -> void:
	# one field note a turn (the view), so when several danger notes are due the most pressing wins
	check(Lessons.most_urgent(["horror", "behind", "lunge"]) == "lunge", "IT LUNGED beats BEHIND YOU and THRALLS")
	check(Lessons.most_urgent(["horror", "behind"]) == "behind", "BEHIND YOU beats THRALLS")
	check(Lessons.most_urgent(["flicker", "horror"]) == "horror", "THRALLS beats THE FLAME GUTTERS")
	check(Lessons.most_urgent(["hook", "oil"]) == "", "calm notes are never picked as danger notes")
	for id: String in Lessons.URGENT:
		check(Lessons.CARDS.has(id) and id in Lessons.ORDER, "danger note %s is a real card" % id)
	var g = Night.start("#####\n#H..#\n#####")
	var seen := {"goal": true}
	check(Lessons.urgent_due(g, seen, ["lunge"]).front() == "lunge", "a lunge this turn: IT LUNGED is first in line")
	check(not "lunge" in Lessons.urgent_due(g, {"goal": true, "lunge": true}, ["lunge"]), "a seen note is never due again")


func test_held_danger_note_dropped_when_no_longer_true() -> void:
	# a danger note held for a later turn (one card a turn) is shown only if it still applies:
	# BEHIND YOU a turn after you turned to face it would be wrong (review of 88ae63a)
	var b = Night.start("########\n#..H...#\n########\n")
	b.facing = Vector2i.RIGHT
	b.thralls.append({"pos": Vector2i(1, 1), "kind": "thrall", "target": null, "last_seen": null})
	check(Lessons.still_due("behind", b), "held BEHIND YOU still applies while it's at your back")
	b.facing = Vector2i.LEFT
	check(not Lessons.still_due("behind", b), "held BEHIND YOU is dropped once you face it")
	check(Lessons.still_due("lunge", b) and Lessons.still_due("torn", b) and Lessons.still_due("panic", b) \
			and Lessons.still_due("rose", b), "event notes (it happened) are kept and shown late")
	check(not Lessons.still_due("down", b), "held IT'S DOWN is dropped when nothing is down (it's back up)")
	b.thralls[0].pos = b.hunter + Vector2i.LEFT
	b.thralls[0]["stun"] = 2
	b.set_lantern(Fog.Lantern.HOODED)   # shoved past while hooded: it's beside you but not lit
	check(not Lessons._now("down", b, ""), "set-up: hooded, the downed one beside you isn't lit")
	check(Lessons.still_due("down", b), "held IT'S DOWN stays while the one you shoved past is still down beside you")
	check(Lessons.CARDS.stalker[1].contains("face her") and Lessons.CARDS.stalker[1].contains("Three turns") \
			and Night.STALKER_RECOIL == 3, "the bride's note says what test_held_light_drives_the_bride_off proves")


func test_bride_note_advice_works() -> void:
	# THE BRIDE says: face her and hold her lit three turns; right at your back, don't turn: hood,
	# walk on three steps, go BRIGHT, turn round and hold her. Play both, early and once she hunts blind.
	for start_turn in [0, Night.STALKER_WAKES + 1]:
		# she's lit, in front-ish: turn to face (here already facing) and hold her
		var g = Night.start("###############\n#.............#\n#.......H.S...#\n#.............#\n###############")
		g.facing = Vector2i.RIGHT
		g.turn = start_turn
		var ev: Array = []
		var recoiled := false
		for i in Night.STALKER_RECOIL + 1:
			ev = g.wait()
			recoiled = recoiled or "recoiled" in ev
		check(recoiled and not g.dead, "turn %d: held in your light, she's driven off" % start_turn)
		# right at your back: turning now is death (the hole the note closes)
		var t = Night.start("###############\n#.............#\n#.....SH......#\n#.............#\n###############")
		t.facing = Vector2i.RIGHT
		t.turn = start_turn
		t.turn_by(1)
		check(t.dead, "turn %d: she's at your back and you turn: taken (so the note must not say 'turn' here)" % start_turn)
		# the note's move: hood, walk on three, BRIGHT, turn round (two turns), hold
		var b = Night.start("###############\n#.............#\n#.....SH......#\n#.............#\n###############")
		b.facing = Vector2i.RIGHT
		b.turn = start_turn
		b.set_lantern(Fog.Lantern.HOODED)
		for i in 3:
			b.step_dir(b.facing)
		b.set_lantern(Fog.Lantern.BRIGHT)
		b.turn_by(1)
		b.turn_by(1)
		recoiled = false
		for i in Night.STALKER_RECOIL + 1:
			ev = b.wait()
			recoiled = recoiled or "recoiled" in ev
		check(not b.dead, "turn %d: hood, walk on, BRIGHT, turn round: you live" % start_turn)
		check(recoiled, "turn %d: and held in the light she's driven off" % start_turn)


func test_lunge_note_advice_works() -> void:
	# IT LUNGED says: in front of you, step back; behind you, walk on; beside you, step either way.
	# Play each and check you really moved away (a refused step costs nothing, so "not caught" alone proves nothing).
	for case in [["in front", "#############\n#.....H.T...#\n#############", Vector2i.RIGHT, "back"],
			["behind", "#############\n#...T.H.....#\n#############", Vector2i.RIGHT, "on"],
			["beside", "###########\n#.........#\n#..H......#\n#.........#\n#..T......#\n###########", Vector2i.RIGHT, "side"]]:
		var g = Night.start(case[1])
		g.facing = case[2]
		var ev: Array = g.wait()
		ev = g.wait()
		check("lunge" in ev, "set-up (%s): it lunged" % case[0])
		var th: Dictionary = g.thralls[0]
		for i in 4:
			var before: Vector2i = g.hunter
			var gap0: int = absi(th.pos.x - g.hunter.x) + absi(th.pos.y - g.hunter.y)
			match case[3]:
				"back": ev = g.step_dir(-g.facing)
				"on": ev = g.step_dir(g.facing)
				"side": ev = g.step_dir(g.facing)   # it's below you, you face right: a step to either side
			check(g.hunter != before, "%s, turn %d: the advised step is open and you took it" % [case[0], i])
			check(not ("torn_free" in ev or "grabbed" in ev or "taken" in ev) and not g.dead, "%s, turn %d: not caught" % [case[0], i])
			var gap1: int = absi(th.pos.x - g.hunter.x) + absi(th.pos.y - g.hunter.y)
			check(gap1 >= 2, "%s, turn %d: it's not beside you after your step (gap %d -> %d)" % [case[0], i, gap0, gap1])
		# and the wrong move really is wrong: step toward it (refused while lit) or stand still gets you grabbed
		var w = Night.start(case[1])
		w.facing = case[2]
		w.wait()
		w.wait()
		var caught := false
		for i in 3:
			var e2: Array = w.wait()
			if "torn_free" in e2 or "grabbed" in e2 or "taken" in e2 or w.dead:
				caught = true
				break
		check(caught, "%s: standing still after the lunge gets you caught" % case[0])


func test_lessons_teach_in_order() -> void:
	var Lessons = load("res://scripts/lessons.gd")
	var g = Night.start(FileAccess.get_file_as_string("res://rooms/one_night.txt"))
	var seen := {}
	check(Lessons.due(g, seen) == "goal", "the first card is the goal")
	seen["goal"] = true
	check(Lessons.due(g, seen) == "", "nothing else on turn 0")
	g.set_lantern(Fog.Lantern.HOODED)
	check(Lessons.due(g, seen) == "hood", "hooding explains hooding")
	seen["hood"] = true
	check(Lessons.due(g, seen, "panic") == "panic", "panic event gets its card")
	var b = Night.start("########\n#..H...#\n########\n")
	b.facing = Vector2i.RIGHT
	b.thralls.append({"pos": Vector2i(1, 1), "kind": "thrall", "target": null, "last_seen": null})
	check(Lessons.due(b, {"goal": true}) == "behind", "a horror at your back gets the spin-round card")
	b.facing = Vector2i.LEFT
	check(Lessons.due(b, {"goal": true}) != "behind", "looking at it: no behind card")
	check(Lessons.CARDS.goal[1].length() < 260, "the first card stays short enough to read on a phone")
	for id in Lessons.ORDER:
		check(Lessons.CARDS.has(id), "every lesson has a card: " + id)


# ---------------------------------------------------------------- boathook + oil slick

const HOOK_HALL := "#########\n#HK...T.#\n#########"


func test_boathook_pickup_and_reach() -> void:
	var n = Night.start(HOOK_HALL)
	n.facing = Vector2i.RIGHT
	check(n.hook().is_empty(), "no hook in hand: can't swing, no turn spent")
	check(n.turn == 0, "a refused swing costs nothing")
	var ev: Array = n.step(Vector2i(2, 1))
	check("hook_found" in ev and n.hook_wear == Night.HOOK_WEAR, "walk over the boathook to take it")
	n.step(Vector2i(3, 1))
	var th: Dictionary = n.thralls[0]
	th.pos = Vector2i(5, 1)   # 2 tiles ahead: in reach
	ev = n.hook()
	check("hook_hit" in ev, "the hook reaches 2 tiles")
	check(th.pos == Vector2i(6, 1), "a hit shoves it back a tile")
	check(n.hook_wear == Night.HOOK_WEAR - 1, "a hit bends the hook")
	th.pos = Vector2i(6, 1)
	ev = n.hook()
	check("hook_miss" in ev and n.hook_wear == Night.HOOK_WEAR - 1, "3 tiles is out of reach: a miss doesn't bend it")


func test_hook_target_matches_the_swing() -> void:
	var n = Night.start(HOOK_HALL)
	n.facing = Vector2i.RIGHT
	n.step(Vector2i(2, 1))
	n.step(Vector2i(3, 1))
	var th: Dictionary = n.thralls[0]
	th.pos = Vector2i(5, 1)
	check(n.hook_target() == 0, "2 ahead: HOOK IT glows")
	th.pos = Vector2i(6, 1)
	check(n.hook_target() == -1, "3 ahead: out of reach, no glow")
	n.facing = Vector2i.LEFT
	th.pos = Vector2i(2, 1)
	check(n.hook_target() == 0, "the glow follows the way you face")
	n.facing = Vector2i.RIGHT
	check(n.hook_target() == -1, "behind you doesn't count")


func test_boathook_saves_you_when_adjacent() -> void:
	var n = Night.start("########\n#H.....#\n########")
	n.thralls.append({pos = Vector2i(2, 1), target = null, seen = true, last_seen = null, kind = "thrall", stun = 0, gone = false})
	n.hook_wear = Night.HOOK_WEAR
	n.facing = Vector2i.RIGHT
	n.hook()
	check(not n.dead, "hooked, knocked back and stunned: it can't grab you this turn")
	check(n.thralls[0].pos == Vector2i(3, 1), "knocked back to 2 tiles")
	n.wait()
	check(not n.dead, "still stunned on the next turn")


func test_boathook_breaks_after_wear() -> void:
	var n = Night.start("#######\n#H....#\n#######")
	n.thralls.append({pos = Vector2i(2, 1), target = null, seen = true, last_seen = null, kind = "thrall", stun = 0, gone = false})
	n.hook_wear = Night.HOOK_WEAR
	n.facing = Vector2i.RIGHT
	var ev: Array = []
	for i in Night.HOOK_WEAR:
		for th in n.thralls:
			th.pos = Vector2i(9, 9)   # out of the way (felled ones are gone)
		n.thralls.append({pos = Vector2i(2, 1), target = null, seen = true, last_seen = null, kind = "thrall", stun = 0, gone = false})
		ev = n.hook()
	check("hook_broke" in ev and n.hook_wear == 0, "it bends useless after HOOK_WEAR hits")
	check(n.hook().is_empty(), "a broken hook can't swing")


func test_boathook_stuns_the_stalker() -> void:
	var n = Night.start("#########\n#H......#\n#########")
	n.thralls.append({pos = Vector2i(3, 1), target = Vector2i(1, 1), seen = false, last_seen = null, kind = "stalker", stun = 0, gone = false})
	n.hook_wear = Night.HOOK_WEAR
	n.facing = Vector2i.RIGHT
	n.set_lantern(Fog.Lantern.HOODED)   # dark: she'd normally come 2 steps
	n.hook()
	check(n.thralls[0].pos == Vector2i(4, 1), "hooked in the dark: shoved back")
	n.turn_by(1)
	check(not n.dead and n.thralls[0].pos == Vector2i(4, 1), "stunned: she can't move even with your back turned")


func test_pour_costs_oil_and_soaks_ahead() -> void:
	var n = Night.start("#######\n#H....#\n#######")
	n.facing = Vector2i.RIGHT
	var before: int = n.oil
	var ev: Array = n.pour()
	check("poured" in ev, "pour works on open floor")
	check(n.slicks.get(Vector2i(2, 1), -1) == 0, "the tile ahead is soaked, not burning")
	check(n.oil == before - Night.SLICK_OIL - 1, "pour costs SLICK_OIL plus the turn's burn")
	check(n.pour().is_empty(), "can't pour twice on the same tile")
	n.facing = Vector2i.LEFT
	check(n.pour().is_empty(), "can't pour onto a wall")


func test_slick_trap_burns_a_thrall() -> void:
	var n = Night.start("##########\n#H.......#\n##########")
	n.facing = Vector2i.RIGHT
	n.pour()                      # soak (2,1)
	n.step(Vector2i(2, 1))        # walk over it (soaked oil doesn't hurt)
	n.pour()                      # soak (3,1): a two-tile slick
	n.step_dir(Vector2i.LEFT)     # back off, facing it
	check(n.facing == Vector2i.RIGHT and n.hunter == Vector2i(1, 1), "backed off with eyes on the oil")
	n.thralls.append({pos = Vector2i(3, 1), target = null, seen = false, last_seen = null, kind = "thrall", stun = 0, gone = false})
	check(n.sparkable().size() >= 1, "lit and in view: the oil can be sparked")
	var before: int = n.oil
	var ev: Array = n.spark()
	check("ignite" in ev and "burned" in ev, "spark: whatever stands in it burns")
	check(n.thralls[0].gone, "the thrall is gone")
	check(n.burning(Vector2i(2, 1)) and n.burning(Vector2i(3, 1)), "fire runs along the soaked tiles")
	check(n.oil == before - Night.SPARK_OIL - 1, "spark costs SPARK_OIL plus the turn's burn")
	check(not n.can_step(Vector2i(2, 1)), "you can't walk into fire")
	check(n.thrall_at(Vector2i(3, 1)) == -1, "a burned thrall blocks nothing")
	for i in Night.FIRE_TURNS:
		n.wait()
	check(n.slicks.is_empty(), "the fire burns out after FIRE_TURNS")
	check(n.can_step(Vector2i(2, 1)), "and the way is open again")


func test_fire_kills_what_walks_into_it() -> void:
	var n = Night.start("##########\n#H.......#\n##########")
	n.facing = Vector2i.RIGHT
	n.pour()
	n.spark()
	check(n.burning(Vector2i(2, 1)), "fire on the tile ahead")
	n.thralls.append({pos = Vector2i(4, 1), target = Vector2i(1, 1), seen = false, last_seen = null, kind = "stalker", stun = 0, gone = false})
	n.set_lantern(Fog.Lantern.HOODED)
	check(n.watched(n.thralls[0]), "the fire lights her and you're looking: she's frozen")
	n.facing = Vector2i.LEFT     # look away: she comes, straight through the fire
	for i in 2:
		if not n.thralls[0].gone:
			n.wait()
	check(n.thralls[0].gone and not n.dead, "the bride walked through fire to reach you and burned")


func test_spark_needs_light_and_eyes() -> void:
	var n = Night.start("#######\n#H....#\n#######")
	n.facing = Vector2i.RIGHT
	n.pour()
	n.turn_by(1)
	check(n.spark().is_empty(), "can't spark oil you aren't looking at")
	n.turn_by(-1)
	n.set_lantern(Fog.Lantern.HOODED)
	check(n.spark().is_empty(), "hooded: no flame to throw")


func test_spark_under_your_own_feet_kills_you() -> void:
	var n = Night.start("#######\n#H....#\n#######")
	n.facing = Vector2i.RIGHT
	n.pour()                    # (2,1)
	n.step(Vector2i(2, 1))
	n.pour()                    # (3,1), touching the slick you stand in
	n.spark()
	check(n.dead, "fire runs back along the oil to your boots")


func test_one_night_has_a_boathook() -> void:
	var r = Room.parse(FileAccess.get_file_as_string("res://rooms/one_night.txt"))
	check(r.hooks.size() == 1 and r.reachable(r.hunter, 999).has(r.hooks[0]), "One Night has one reachable boathook")

# ---------------------------------------------------------------- sound (scripts/audio.gd)

const Audio = preload("res://scripts/audio.gd")


func test_audio_cues_follow_the_sim() -> void:
	check(Audio.cues("forward", [], true) == ["step"], "a quiet step is a footstep, not a bump")
	check(Audio.cues("forward", [], false) == ["bump"], "an unspent step is a wall bump")
	check(Audio.cues("left", [], true) == ["turn"], "turning rustles")
	check(Audio.cues("wait", [], true) == [], "waiting is silent")
	check(Audio.cues("forward", ["grabbed"], false) == ["death"], "walking into the dark kills, no bump")
	check(Audio.cues("forward", ["escaped", "rang"], true) == ["step", "bell"], "the bell, no dawn")
	check("sting" not in str(Audio.cues("forward", ["oil"], true)), "oil is not a stinger")
	check(Audio.cues("wait", ["horror", "taken"], true) == ["horror", "death"], "horror then death")
	check(Audio.cues("hook", ["hook_hit"], true) == ["hook_swing", "hook_hit"], "swing, then the hit")
	check(Audio.cues("hook", [], false) == [], "no hook in hand: no swing")
	check(Audio.cues("spark", ["burned"], true) == ["spark", "burned"], "the slick goes up, it burns")
	check(Audio.cues("spark", ["burned_self"], true) == ["spark", "death"], "you burn with it")
	check(Audio.cues("wait", ["toll"], true) == ["toll"], "the bell tolls by itself")
	check(Audio.cues("forward", ["escaped", "rang", "toll"], true) == ["step", "bell"], "ringing it drowns the toll")
	check(Audio.cues("wait", ["toll", "taken"], true) == ["death"], "no toll over your own death")


func test_audio_every_cue_has_a_clip() -> void:
	var names := ["amb_moor", "flame_loop", "heartbeat", "turn", "bump", "oil", "letter", "letter_dim",
		"sting_horror", "sting_dread", "panic", "out_of_oil", "bell", "death", "night_start", "ui_click",
		"lantern_hood", "lantern_normal", "lantern_bright", "stalker_silk", "whisper",
		"hook_swing", "hook_hit", "hook_broke", "hook_found", "pour", "ignite", "burn_shriek", "heard_turn", "fire_loop", "breath_behind", "harbor_undertone"]
	for i in 4:
		names.append("step_%d" % i)
	for i in 3:
		names.append("shuffle_%d" % i)
	for n in names:
		check(ResourceLoader.exists("res://assets/audio/%s.ogg" % n), "clip missing: " + n)
	var src := FileAccess.get_file_as_string("res://assets/audio/SOURCES.md")
	for n in names:
		check(src.contains(n + ".ogg"), "SOURCES.md doesn't list " + n)


func test_breath_behind_you() -> void:
	var g = Night.start("########\n#..H...#\n########\n")
	g.facing = Vector2i.RIGHT
	g.thralls.append({"pos": Vector2i(1, 1), "kind": "thrall", "target": null})
	check(Audio.behind(g) == [0], "two tiles behind, out of view: you hear it breathe")
	g.facing = Vector2i.LEFT
	check(Audio.behind(g) == [], "looking at it: no breath")
	g.facing = Vector2i.RIGHT
	g.thralls[0].pos = Vector2i(6, 1)
	check(Audio.behind(g) == [], "three tiles ahead: too far, and in view")
	g.facing = Vector2i.LEFT
	g.thralls[0].pos = Vector2i(5, 1)
	check(Audio.behind(g) == [0], "two tiles behind the other way")
	g.thralls[0].lying = true
	check(Audio.behind(g) == [], "playing dead: no breath")
	check(Audio.cues("about", [], true) == ["turn_about"], "spinning round rustles twice")


func test_silent_bell_before_the_stalker_moves() -> void:
	var g = Night.start("#######\n#H....#\n#.....#\n#....S#\n#######\n")
	g.facing = Vector2i.RIGHT
	g.set_lantern(Fog.Lantern.BRIGHT)
	var st: Dictionary = g.thralls[0]
	if g.watched(st):
		check(not Audio.stalker_free(g), "watched in the light: she can't move, no silence")
	g.facing = Vector2i.LEFT
	check(not g.watched(st), "turned away")
	check(Audio.stalker_free(g) == (st.target != null or g._sees_light(st)), "silence = she's free to come")
	g.thralls[0].target = g.hunter
	check(Audio.stalker_free(g), "hunting and unwatched: the bed goes quiet")
func test_every_letter_has_a_page_that_fits_a_phone() -> void:
	var Letters = load("res://scripts/letters.gd")
	var r = Room.parse(FileAccess.get_file_as_string("res://rooms/one_night.txt"))
	check(Letters.PAGES.size() >= r.letters.size(), "One Night has a written page for every letter on the map")
	for pg: Dictionary in Letters.PAGES:
		check(pg.head != "" and pg.body != "" and pg.sign != "", "page has a heading, body and signature")
		check(pg.body.split(" ", false).size() <= 80, "page body fits a phone (<= 80 words): " + pg.head)
		check(not ("AI" in pg.body.split(" ")), "no out-of-world text")
	check(Letters.page(99) == Letters.PAGES[-1], "reading past the last page repeats the last")
	check(Letters.page(0) == Letters.PAGES[0], "first letter read is always page one")

# ---------------------------------------------------------------- noise

func test_walking_is_silent() -> void:
	var n = Night.start("##########\n#H.......#\n##########")
	n.thralls.append({pos = Vector2i(5, 1), target = null, seen = false, last_seen = null, kind = "thrall", stun = 0, gone = false})
	n.set_lantern(Fog.Lantern.HOODED)
	n.facing = Vector2i.UP
	n.step(Vector2i(2, 1))
	n.turn_by(1)
	n.wait()
	check(n.noises.is_empty() and n.heard_by.is_empty(), "steps, turns and waits make no sound")
	check(n.thralls[0].target == null, "so nothing comes")


func test_hook_swing_is_heard_round_corners() -> void:
	# the thrall is round a corner, 3 tiles of walking away
	var n = Night.start("#######\n#H..#.#\n###...#\n#######")
	n.thralls.append({pos = Vector2i(3, 2), target = null, seen = false, last_seen = null, kind = "thrall", stun = 0, gone = false})
	n.hook_wear = Night.HOOK_WEAR
	n.set_lantern(Fog.Lantern.HOODED)
	n.facing = Vector2i.UP
	var ev: Array = n.hook()       # swing at the wall: a miss, level 3
	check("hook_miss" in ev and "heard" in ev, "the clatter is heard")
	check(n.heard_by == [0] and n.thralls[0].target == n.hunter, "it heads for where the sound was")


func test_quiet_pour_not_heard_far() -> void:
	var n = Night.start("##########\n#H.......#\n##########")
	n.thralls.append({pos = Vector2i(6, 1), target = null, seen = false, last_seen = null, kind = "thrall", stun = 0, gone = false})
	n.set_lantern(Fog.Lantern.HOODED)
	n.facing = Vector2i.RIGHT
	var ev: Array = n.pour()
	check(n.noises.size() == 1 and n.noises[0].kind == "pour", "pouring makes a sound")
	check(not "heard" in ev and n.thralls[0].target == null, "but 5 tiles off it isn't heard (level 2)")


func test_fire_lures_them_in() -> void:
	var n = Night.start("##########\n#H.......#\n##########")
	n.facing = Vector2i.RIGHT
	n.pour()
	n.step(Vector2i(2, 1))
	n.pour()                      # (3,1)
	n.step_dir(Vector2i.LEFT)
	n.thralls.append({pos = Vector2i(4, 1), target = null, seen = false, last_seen = null, kind = "thrall", stun = 0, gone = false})
	n.set_lantern(Fog.Lantern.NORMAL)
	n.spark()
	check(n.thralls[0].target != null, "the fire's crackle (3 tiles) draws it")
	n.set_lantern(Fog.Lantern.HOODED)   # hide: only the fire calls it
	for i in 3:
		if not n.dead:
			n.wait()
	check(n.thralls[0].gone and not n.dead, "it walked into the fire and burned")


func test_light_beats_noise() -> void:
	var n = Night.start("##########\n#H.......#\n##########")
	n.thralls.append({pos = Vector2i(4, 1), target = null, seen = false, last_seen = null, kind = "thrall", stun = 0, gone = false})
	n.hook_wear = Night.HOOK_WEAR
	n.facing = Vector2i.LEFT
	n.set_lantern(Fog.Lantern.NORMAL)
	n.make_noise(Vector2i(7, 1), "hook_hit")
	n._hear([])
	check(n.thralls[0].target == Vector2i(7, 1), "a sound alone sends it to the sound")
	n.wait()
	check(n.thralls[0].target == n.hunter, "but once it sees your lantern it comes for you")


# ---- every night is dealt fresh (Nov 19): same walls, things moved a little, from a seed ----

func _night_layout(g) -> Array:
	return [g.room.thralls.duplicate(), g.room.stalkers.duplicate(), g.room.corpses.duplicate(), g.room.oil_flasks.duplicate(), g.room.letters.duplicate()]


func test_seed_zero_is_the_handmade_night() -> void:
	var text := FileAccess.get_file_as_string("res://rooms/one_night.txt")
	check(_night_layout(Night.start(text, 0)) == _night_layout(Night.start(text)), "seed 0 keeps the map as drawn (tests and captures rely on it)")


func test_same_seed_same_night_and_seeds_differ() -> void:
	var text := FileAccess.get_file_as_string("res://rooms/one_night.txt")
	check(_night_layout(Night.start(text, 41)) == _night_layout(Night.start(text, 41)), "a seed always deals the same night")
	var seen := {}
	for s in range(1, 21):
		seen[str(_night_layout(Night.start(text, s)))] = true
	check(seen.size() >= 15, "20 seeds give at least 15 different nights (got %d)" % seen.size())


func test_dealt_nights_stay_fair() -> void:
	var text := FileAccess.get_file_as_string("res://rooms/one_night.txt")
	var base = Night.start(text, 0)
	for s in range(1, 301):
		var g = Night.start(text, s)
		var r = g.room
		var from_start: Dictionary = r.reachable(r.hunter, r.size.x * r.size.y)
		var route: Array = r.path_in(from_start, r.hunter, r.bells[0])
		check(r.thralls.size() == base.room.thralls.size() and r.stalkers.size() == base.room.stalkers.size() and r.corpses.size() == base.room.corpses.size() \
				and r.oil_flasks.size() == base.room.oil_flasks.size() and r.letters.size() == base.room.letters.size(),
				"seed %d keeps every count" % s)
		var used := {r.hunter: true, r.bells[0]: true}
		for k in r.hooks:
			used[k] = true
		for p in r.thralls + r.stalkers + r.corpses + r.oil_flasks + r.letters:
			check(not r.is_wall(p), "seed %d: %s is on floor" % [s, p])
			check(not used.has(p), "seed %d: %s is shared or sits on the start, bell or hook" % [s, p])
			used[p] = true
		for p in r.corpses:
			check(r.dead_end(p), "seed %d: the body at %s lies in a dead end, not across a corridor" % [s, p])
		for p in r.thralls + r.stalkers + r.corpses:
			check(from_start.get(p, 0) >= Room.SAFE_START, "seed %d: horror at %s is too close to the start" % [s, p])
		for p in r.stalkers:
			check(not p in route, "seed %d: the Stalker at %s blocks the straight road to the bell" % [s, p])
		for p in r.letters:
			var beside := false
			for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				beside = beside or r.is_wall(p + d)
			check(beside, "seed %d: letter at %s has a wall to hang on" % [s, p])
		check(g.thralls.size() == r.thralls.size() + r.stalkers.size() + r.corpses.size() and g.flasks_left.size() == r.oil_flasks.size(),
				"seed %d: the night uses the dealt layout" % s)
		if failures > 0:
			return


# ---------------------------------------------------------------- "all four" (Nov 25: Duff's play-test fixes)

func test_bell_tolls_and_the_map_learns_it() -> void:
	var g = Night.start("#######\n#H...B#\n#######")
	g.facing = Vector2i.UP
	check(not g.bell_heard, "before the first turn nobody knows where it hangs")
	var ev: Array = g.wait()
	check("toll" in ev and g.bell_heard, "turn 1: the bell tolls by itself and the map knows it")
	var tolls := 0
	for i in Night.BELL_EVERY * 2:
		if "toll" in g.wait():
			tolls += 1
	check(tolls == 2, "then once every BELL_EVERY turns (%d)" % tolls)


func test_bride_hunts_blind_after_she_wakes() -> void:
	var g = Night.start("###################\n#H...............S#\n###################")
	g.facing = Vector2i.UP
	g.set_lantern(Fog.Lantern.HOODED)   # she can't see you: before she wakes she stays put
	var at: Vector2i = g.thralls[0].pos
	for i in 5:
		g.wait()
	check(g.thralls[0].pos == at, "asleep: she doesn't know where you are")
	g.turn = Night.STALKER_WAKES
	for i in Night.STALKER_HUNT_EVERY * 3:
		g.wait()
	check(g.thralls[0].pos.x < at.x, "awake: she comes for you in the dark")
	var close := false
	for i in 60:
		g.wait()
	close = g.room.reachable(g.thralls[0].pos, Night.STALKER_SHADOW).has(g.hunter)
	check(close and not g.dead, "blind she stops at the edge, STALKER_SHADOW tiles off, and waits for your light")
	check(Audio.stalker_free(g), "hunting and near: the bed goes quiet")


func test_held_light_drives_the_bride_off() -> void:
	var g = Night.start("###########\n#H..S.....#\n###########")
	g.facing = Vector2i.RIGHT
	g.set_lantern(Fog.Lantern.BRIGHT)
	var ev: Array = []
	for i in Night.STALKER_RECOIL:
		ev = g.wait()
	check("recoiled" in ev, "held in the light STALKER_RECOIL turns, she can't bear it")
	check(g.room.reachable(g.hunter, Night.STALKER_SHADOW).has(g.thralls[0].pos) == false and not g.dead,
			"she's gone into the dark, past STALKER_SHADOW")
	check(not g.thralls[0].pos in g.room.bells and g.thralls[0].get("recoiled_on", -1) == g.turn, "never onto the bell; the view knows she vanished this turn")


func test_dealt_nights_put_a_thrall_near_the_start() -> void:
	var text := FileAccess.get_file_as_string("res://rooms/one_night.txt")
	var hits := 0
	for s in range(1, 101):
		var r = Night.start_dealt(text, s).room
		var from_start: Dictionary = r.reachable(r.hunter, r.size.x * r.size.y)
		var route: Array = r.path_in(from_start, r.hunter, r.bells[0])
		for p: Vector2i in r.thralls:
			var on_road := p in route
			var d: int = from_start.get(p, 999)
			if d >= Room.EARLY.x and d <= Room.EARLY.y and not on_road:
				hits += 1
				break
	check(hits >= 80, "most dealt nights have a thrall EARLY steps in, off the road (%d/100)" % hits)


# ---------------------------------------------------------------- thralls, made worse (Nov 19)

const LONG := "###########\n#H........#\n###########"


func _thrall_at(n, p: Vector2i, extra := {}) -> Dictionary:
	var th := {pos = p, target = null, seen = false, last_seen = null, kind = "thrall", stun = 0, gone = false}
	th.merge(extra, true)
	n.thralls.append(th)
	return th


func test_thrall_lunges_from_two_tiles() -> void:
	var n = Night.start(LONG)
	n.facing = Vector2i.RIGHT
	var th := _thrall_at(n, Vector2i(3, 1))
	var ev: Array = n.wait()
	check("crouch" in ev and th.pos == Vector2i(3, 1), "two tiles off, it sees the light: first it crouches (the tell)")
	n.turn = 2          # its next turn would be an off (shambling) turn: the lunge ignores that
	ev = n.wait()
	check("lunge" in ev and th.pos == Vector2i(2, 1), "still there: it lunges a tile")
	check(not n.dead, "a lunge closes the gap; the grab comes on its next turn")
	n.step_dir(Vector2i.LEFT)   # back into the wall: no turn spent
	var before: int = n.oil
	ev = n.wait()
	check(not n.dead and "torn_free" in ev, "stand there after a lunge and it grabs: the first time tonight, you tear free")
	check(before - n.oil >= Night.GRAB_OIL and th.stun > 0 and th.pos == Vector2i(3, 1), \
			"it costs GRAB_OIL, and the thing staggers back a tile and is down")
	for i in 12:
		n.wait()
		if n.dead:
			break
	check(n.dead, "stand there and it comes again: the second grab keeps you")


func test_first_grab_tears_free_once() -> void:
	var n = Night.start("#######\n#H....#\n#######")
	n.facing = Vector2i.RIGHT
	var th := _thrall_at(n, Vector2i(2, 1), {target = Vector2i(1, 1)})
	var oil0: int = n.oil
	var ev: Array = n.wait()
	check(not n.dead and "torn_free" in ev and n.torn_free, "next to you on its turn, the first time: you tear free")
	check(oil0 - n.oil >= Night.GRAB_OIL, "the lantern slops GRAB_OIL")
	check(th.pos == Vector2i(3, 1) and th.stun == Night.GRAB_STUN and th.target == null, "it staggers back a tile, is down and has lost you")
	th.stun = 0
	th.lunge_cd = 0
	th.pos = Vector2i(2, 1)
	ev = n.wait()
	check(n.dead and "taken" in ev, "the second time it has you")


func test_first_nights_tear_free_twice() -> void:
	var n = Night.start("#######\n#H....#\n#######")
	n.gentle = true
	n.facing = Vector2i.RIGHT
	var th := _thrall_at(n, Vector2i(2, 1), {target = Vector2i(1, 1)})
	n.wait()
	check(not n.dead and n.tears == 1 and not n.torn_free, "first night: the first grab leaves one escape")
	th.stun = 0
	th.lunge_cd = 0
	th.pos = Vector2i(2, 1)
	th.target = Vector2i(1, 1)
	n.wait()
	check(not n.dead and n.tears == 2 and n.torn_free, "the second grab: torn free again, none left")
	th.stun = 0
	th.lunge_cd = 0
	th.pos = Vector2i(2, 1)
	n.wait()
	check(n.dead, "the third keeps you")


func test_nights_four_to_six_are_half_eased() -> void:
	check(Record.easing({nights = 0}) == 2 and Record.easing({nights = 2}) == 2, "nights 1-3: first nights")
	check(Record.easing({nights = 3}) == 1 and Record.easing({nights = 5}) == 1, "nights 4-6: half eased")
	check(Record.easing({nights = 6}) == 0, "night 7 on: the full night")
	var n = Night.start("#######\n#H....#\n#######")
	n.half = true
	n.facing = Vector2i.RIGHT
	var th := _thrall_at(n, Vector2i(2, 1), {target = Vector2i(1, 1)})
	n.wait()
	check(not n.dead and n.tears == 1 and not n.torn_free, "half-eased night: the first grab leaves one escape too")


func test_shove_past_a_downed_thrall() -> void:
	var n = Night.start("#######\n#H....#\n#######")
	n.facing = Vector2i.RIGHT
	n.torn_free = true
	var th := _thrall_at(n, Vector2i(2, 1))
	th.stun = 2
	var ev: Array = n.step_dir(Vector2i.RIGHT)
	check("shoved_past" in ev and n.hunter == Vector2i(2, 1) and th.pos == Vector2i(1, 1) and not n.dead, "a downed thrall: you shove past and it's behind you")
	var m = Night.start("#######\n#H....#\n#######")
	m.facing = Vector2i.RIGHT
	var up := _thrall_at(m, Vector2i(2, 1))
	m.fog.update(m.lights())
	check(not m.can_step(Vector2i(2, 1)) and up.stun == 0, "one that's standing, in your light: you can't walk into it")


func test_first_nights_chalk_the_way_and_give_oil() -> void:
	var text := FileAccess.get_file_as_string("res://rooms/one_night.txt")
	var g = Night.start_dealt(text, 11, false, true)
	var h = Night.start_dealt(text, 11, false, false)
	check(g.oil == h.oil + Night.GENTLE_OIL and g.wakes() == Night.GENTLE_WAKES, "first nights: more oil, the bride wakes later")
	check(not g.chalk.is_empty() and h.chalk.is_empty(), "first nights are chalked, later ones aren't")
	var bell: Vector2i = g.room.bells[0]
	var dist: Dictionary = g.room.reachable(bell, 9999)
	var ok := true
	for p: Vector2i in g.chalk:
		ok = ok and dist.has(p + g.chalk[p]) and dist[p + g.chalk[p]] == dist[p] - 1
	check(ok, "every chalk arrow points one step nearer the bell")
	var d = Night.start_dealt(text, 11, true, true)
	check(d.chalk.is_empty() and not d.gentle, "a Deeper Night is never gentle")


func test_death_card_says_why() -> void:
	var n = Night.start("#######\n#.H...#\n#######")
	n.facing = Vector2i.RIGHT
	n.torn_free = true
	var th := _thrall_at(n, Vector2i(1, 1), {target = Vector2i(2, 1)})
	n.set_lantern(Fog.Lantern.NORMAL)
	n.wait()
	check(n.dead and n.killed_from == Vector2i.LEFT, "it took you from behind")
	var why: Array = Lessons.death(n)
	check(why[0] == "BEHIND YOU, OUT OF THE DARK" and why[1].contains("red mark"), "the card names the side and points at the red mark")
	var rec := Record.blank()
	check(Record.next_goal(rec).contains("DEEPER NIGHT"), "first goal: ring the bell once")
	Record.add_night(rec, true, "C", false)
	check(Record.next_goal(rec).contains("grade B"), "then a keepsake")


func test_heard_names_what_moved() -> void:
	var n = Night.start("#############\n#......H....#\n#############")
	n.facing = Vector2i.RIGHT
	var th := _thrall_at(n, Vector2i(1, 1))
	var before: Array = n.positions()
	th.pos = Vector2i(2, 1)   # 5 tiles behind: past QUIET_NEAR, within earshot
	check(Audio.heard(n, before) == ["thrall", Vector2i(2, 1)], "a thrall shuffled behind you, out of sight: the subtitle says so")
	before = n.positions()
	check(Audio.heard(n, before).is_empty(), "nothing moved: nothing to say")


func test_lunge_rests_and_backing_off_works() -> void:
	var n = Night.start("###########\n#.....H...#\n###########")
	n.facing = Vector2i.RIGHT
	var th := _thrall_at(n, Vector2i(8, 1))
	n.wait()
	n.wait()
	check(th.pos == Vector2i(7, 1) and th.lunge_cd == Night.LUNGE_COOLDOWN, "it crouched, lunged, and must rest")
	for i in 3:
		n.step_dir(Vector2i.LEFT)   # back away, facing it
	check(not n.dead, "backing off while it rests gets you clear")


func test_long_look_rouses_a_thrall() -> void:
	var n = Night.start("##############\n#H...........#\n##############")
	n.facing = Vector2i.RIGHT
	n.set_lantern(Fog.Lantern.BRIGHT)
	var th := _thrall_at(n, Vector2i(5, 1))
	var roused := false
	for i in 2:
		roused = roused or "roused" in n.wait()
	check(roused and th.roused, "held in the light two turns running, it stirs")
	n.set_lantern(Fog.Lantern.HOODED)
	var a: Vector2i = th.pos
	n.wait()
	check(th.pos != a or n.dead, "roused: it moves on what would be a shambling turn")


func test_corpse_plays_dead_until_you_pass() -> void:
	var n = Night.start("##########\n#H.......#\n##########")
	n.facing = Vector2i.RIGHT
	var th := _thrall_at(n, Vector2i(4, 1), {lying = true})
	n.step_dir(Vector2i.RIGHT)          # (2,1): it's ahead, in view: it stays down
	check(th.lying, "looked at, it plays dead")
	check(n.awake_positions().is_empty(), "a lying corpse doesn't make the flame gutter")
	n.turn_by(1)                         # look away, 2 tiles from it
	check(not th.lying and th.target != null, "look away while close and it gets up")
	n.turn_by(-1)
	check(not n.dead, "getting up costs it a turn")


func test_tripping_on_a_corpse_in_the_dark() -> void:
	var n = Night.start("#######\n#H....#\n#######")
	n.facing = Vector2i.RIGHT
	n.set_lantern(Fog.Lantern.HOODED)
	var th := _thrall_at(n, Vector2i(2, 1), {lying = true})
	var ev: Array = n.step_dir(Vector2i.RIGHT)
	check("rose" in ev and n.hunter == Vector2i(1, 1) and not n.dead, "you trip on it: you don't move, it wakes, you live")
	check(not th.lying, "it's up")


func test_thralls_leave_wet_prints_that_dry() -> void:
	var n = Night.start(LONG)
	n.facing = Vector2i.RIGHT
	n.set_lantern(Fog.Lantern.BRIGHT)
	var th := _thrall_at(n, Vector2i(8, 1))
	var from: Vector2i = th.pos
	for i in 2:
		n.wait()
	check(n.prints.has(from), "where it stepped from is wet")
	n.prints[from] = 1
	n.set_lantern(Fog.Lantern.HOODED)
	n.wait()
	check(not n.prints.has(from), "prints dry out")


func test_close_thralls_go_silent() -> void:
	var n = Night.start(LONG)
	var near := _thrall_at(n, Vector2i(3, 1))
	var far := _thrall_at(n, Vector2i(8, 1))
	check(n.silent(near) and not n.silent(far), "within 3 tiles a thrall makes no sound")


func test_a_crouch_always_ends_in_a_lunge() -> void:
	var n = Night.start(LONG)
	n.facing = Vector2i.LEFT     # backing away = stepping right, eyes on it
	n.hunter = Vector2i(3, 1)
	var th := _thrall_at(n, Vector2i(1, 1))
	check("crouch" in n.wait(), "it crouches")
	var ev: Array = n.step_dir(Vector2i.RIGHT)
	check("lunge" in ev and th.pos == Vector2i(2, 1) and th.lunge_cd == Night.LUNGE_COOLDOWN and not n.dead,
		"you backed off a tile: it still lurches after you, then must rest (no standoff)")
	# the review standoff: step in, it crouches; step out, step in... it must not just crouch forever
	var m = Night.start("##############\n#............#\n##############")
	m.hunter = Vector2i(6, 1)
	m.facing = Vector2i.LEFT
	var t2 := _thrall_at(m, Vector2i(4, 1))
	var lunged := false
	for i in 4:
		var e: Array = m.step_dir(Vector2i.RIGHT) if i % 2 == 0 else m.step_dir(Vector2i.LEFT)
		lunged = lunged or "lunge" in e
	check(lunged, "stepping in and out of reach: within 2 turns of the crouch it lunges")
	# a crouch that ends some other way (it lost you) doesn't hide a lunge for later
	var q = Night.start(LONG)
	q.facing = Vector2i.RIGHT
	var t3 := _thrall_at(q, Vector2i(3, 1))
	check("crouch" in q.wait(), "it crouches")
	q.set_lantern(Fog.Lantern.HOODED)    # it can't see you now
	t3.target = null                     # and it has lost you
	var e2: Array = q.wait()
	check(not "lunge" in e2 and not t3.crouched and t3.pos == Vector2i(3, 1), "it lost you: the crouch is gone, no lunge")
	q.set_lantern(Fog.Lantern.NORMAL)
	e2 = q.wait()
	check("crouch" in e2 and not "lunge" in e2, "seen again: a fresh tell first, never a lunge out of nowhere")


func test_corpse_never_rises_through_a_wall() -> void:
	var n = Night.start("#######\n#H#...#\n#.#...#\n#######")
	n.facing = Vector2i.DOWN
	var th := _thrall_at(n, Vector2i(3, 1), {lying = true})   # 2 tiles away, a wall between
	n.wait()
	check(th.lying, "a wall between you: it stays down")


func test_hook_breaks_a_crouch() -> void:
	var n = Night.start(LONG)
	n.facing = Vector2i.RIGHT
	n.hook_wear = 3
	var th := _thrall_at(n, Vector2i(3, 1))
	n.wait()
	check(th.crouched, "it crouches")
	n.hook()
	check(not th.crouched, "the hook knocks it out of the crouch")


func test_killer_is_recorded() -> void:
	var n = Night.start("#####\n#HT.#\n#####")
	n.torn_free = true
	n.set_lantern(Fog.Lantern.HOODED)
	n.step(Vector2i(2, 1))
	check(n.dead and n.killer == "thrall", "walked into a thrall in the dark: the thrall took you")


# Why (Nov 23 review): the open-app update poll re-offered the same build after LATER.
func test_updater_later_holds() -> void:
	var U = load("res://scripts/updater.gd")
	check(U.should_offer(5, 4, 0), "newer build offered")
	check(not U.should_offer(5, 4, 5), "LATER holds for that build")
	check(U.should_offer(6, 4, 5), "a build newer than the one put off is offered")
	check(not U.should_offer(9, 0, 0), "editor build (0) never offered")


# ---------------------------------------------------------------- new walls every night (Nov 25)

const Ward = preload("res://scripts/sim/ward.gd")
const Record = preload("res://scripts/sim/record.gd")
const Lessons = preload("res://scripts/lessons.gd")


func test_every_dealt_night_has_its_own_walls() -> void:
	var text := FileAccess.get_file_as_string("res://rooms/one_night.txt")
	var t = Room.parse(text)
	var t_from: Dictionary = t.reachable(t.hunter, 999)
	var a: String = Ward.carve(text, 5)
	check(a == Ward.carve(text, 5), "same night number, same ward (reported nights replay)")
	check(a != Ward.carve(text, 6), "another night, other walls")
	check(Night.start_dealt(text, 0).room.rows == t.rows, "night 0 keeps the handmade walls (capture, tests)")
	for s in range(1, 41):
		var r = Room.parse(Ward.carve(text, s))
		check(r.size == t.size, "same size")
		check(r.thralls.size() == t.thralls.size() - Ward.SPARE_THRALLS and r.stalkers.size() == t.stalkers.size() \
				and r.corpses.size() == t.corpses.size() and r.letters.size() == t.letters.size() \
				and r.oil_flasks.size() == t.oil_flasks.size() and r.hooks.size() == t.hooks.size() \
				and r.bells.size() == 1, "night %d: everything the handmade night has" % s)
		var from: Dictionary = r.reachable(r.hunter, 999)
		var all: Array = r.thralls + r.stalkers + r.corpses + r.letters + r.oil_flasks + r.hooks + r.bells
		check(all.all(func(p): return from.has(p)), "night %d: every thing can be walked to" % s)
		var walk: int = from.get(r.bells[0], -1)
		check(absi(walk - t_from[t.bells[0]] - Ward.BELL_EXTRA) <= Ward.BELL_SLACK, "night %d: the bell is as far a walk as tuned (%d)" % [s, walk])
		for p: Vector2i in r.thralls + r.stalkers + r.corpses:
			check(from[p] >= Ward.HORROR_NEAR, "night %d: no horror drawn near the start" % s)
		# you meet them: some horrors stand a short WALK off the road, not just near it as the crow flies
		var road: Dictionary = Ward._road_walk(r, r.path_in(from, r.hunter, r.bells[0]))
		var close: int = (r.thralls + r.stalkers).filter(func(p): return road.get(p, 99) <= 6).size()
		check(close >= 2, "night %d: at least two horrors a short walk off the road (%d)" % [s, close])


func test_deeper_night_is_harder() -> void:
	var text := FileAccess.get_file_as_string("res://rooms/one_night.txt")
	var easy = Night.start_dealt(text, 3)
	var deep = Night.start_dealt(text, 3, true)
	check(easy.room.rows == deep.room.rows, "same ward")
	check(deep.oil == Night.DEEP_OIL and easy.oil == Night.START_OIL, "you set out with less oil")
	check(deep.flask_oil() < easy.flask_oil(), "thinner flasks")
	check(deep.wakes() < easy.wakes(), "the bride wakes sooner")


func test_first_nights_are_gentler() -> void:
	var text := FileAccess.get_file_as_string("res://rooms/one_night.txt")
	var t = Room.parse(text)
	for s in [3, 41, 2026]:
		var n = Night.start_dealt(text, s)
		var g = Night.start_dealt(text, s, false, true)
		check(g.gentle and not n.gentle, "night %d: the gentle one says so" % s)
		var same := true
		for y in n.room.size.y:
			for x in n.room.size.x:
				same = same and n.room.is_wall(Vector2i(x, y)) == g.room.is_wall(Vector2i(x, y))
		check(same, "night %d: the same walls, so a reported night replays" % s)
		check(g.room.thralls.size() == t.thralls.size() - Ward.SPARE_THRALLS - Night.GENTLE_SPARE, "night %d: a thrall fewer on a first night" % s)
		var d = Night.start_dealt(text, s, true, true)
		check(not d.gentle and d.room.thralls.size() == n.room.thralls.size(), "night %d: never gentler on a Deeper Night" % s)
	var rec := Record.blank()
	for i in Record.GENTLE_NIGHTS:
		check(Record.gentle(rec), "night %d is still a first night" % (i + 1))
		Record.add_night(rec, false, "", false)
	check(not Record.gentle(rec), "after %d nights, the full ward" % Record.GENTLE_NIGHTS)


func test_the_record_unlocks_things() -> void:
	var rec := Record.blank()
	check(Record.add_night(rec, false, "", false).is_empty(), "dying unlocks nothing")
	check(rec.nights == 1 and rec.rung == 0, "but the night counts")
	var got := Record.add_night(rec, true, "C", false)
	check(got == [Record.DEEPER], "the first bell unlocks Deeper Night, a C nothing more: %s" % str(got))
	got = Record.add_night(rec, true, "A", true)
	check(got == ["keep1"], "an A earns I and II, but one keepsake a night: %s" % str(got))
	check(rec.best == "C" and rec.best_deep == "A", "best grade kept per mode")
	check(Record.add_night(rec, true, "S", false) == ["keep2"], "the next good night finds the next")
	check(Record.add_night(rec, true, "S", false).is_empty(), "the last only on a Deeper Night")
	check(Record.add_night(rec, true, "S", true) == ["keep3"], "an S on a Deeper Night finds the last")
	check(Record.add_night(rec, true, "S", true).is_empty(), "nothing twice")
	check(rec.best == "S" and rec.best_deep == "S" and rec.rung == 6, "record counts")
	var fresh := Record.blank()
	check(Record.add_night(fresh, true, "S", true) == [Record.DEEPER, "keep1"], "a perfect first night: Deeper Night and one keepsake, not all")
	check(Record.lock_text(Record.KEEPSAKES[2]).contains("Deeper"), "the guide says where the last one is")
	check(Record.news([]) == "", "nothing new, nothing said")
	check(Record.news(["deeper", "keep1"]).contains("DEEPER") and Record.news(["deeper", "keep1"]).contains("BLACK WAX"), "one line names them")
	check(Record.news(["deeper", "keep1", "keep2", "keep3"]).contains("3 KEEPSAKES"), "many keepsakes, counted")


# Why (review of build 183): "Something is near" scared you but never said from where. The chart's
# rim now marks the way of each unseen thing making the flame gutter.
func test_flicker_says_which_way() -> void:
	var n = Night.start("#########\n#H......#\n#.#######\n#.#######\n#########")
	n.set_lantern(Fog.Lantern.HOODED)
	var th := _thrall_at(n, Vector2i(3, 1))
	n.fog.update(n.lights())
	check(n.flickers() and n.flicker_from() == [Vector2i(3, 1)], "unseen and near: the flame gutters, and we know which one")
	th.pos = Vector2i(7, 1)
	check(not n.flickers() and n.flicker_from().is_empty(), "too far: no flicker, no mark")


func test_hook_presentation_keyframes() -> void:
	var View = preload("res://scripts/fp_view.gd")
	var rest: Array = View.hook_pose(0.0)
	var windup: Array = View.hook_pose(0.045)
	var contact: Array = View.hook_pose(0.10)
	check(rest == View.hook_pose(View.HOOK_ANIM_TIME), "hook settles exactly to rest")
	check(windup[1].z > 0.0 and contact[1].z < 0.0, "clearly opposed windup and sweep poses")
	check(contact[0].is_equal_approx(View.hook_pose(0.135)[0]) and contact[1].is_equal_approx(View.hook_pose(0.135)[1]), "brief presentation-only contact hold")
	check(contact[0].z < windup[0].z, "hook moves across the foreground")


func test_seeded_atmosphere_is_cosmetic_and_repeatable() -> void:
	var View = preload("res://scripts/fp_view.gd")
	var tile := Vector2i(2, 1)
	check(View.wet_floor_for(tile, 0), "seed zero preserves original wet tile layout")
	check(not View.wet_floor_for(tile, 1), "seed changes cosmetic texture selection")
	check(View.wet_floor_for(tile, 11), "repeatable wet tile selection")
	check(View.dawn_detail(1) == View.dawn_detail(1), "same seed, same dawn")
	check(View.dawn_detail(1) != View.dawn_detail(2), "different dawn detail")


func test_landmark_memory_gates() -> void:
	var View = preload("res://scripts/fp_view.gd")
	var tile := Vector2i(1, 1)
	check(View.can_shift_landmark(3, tile, 5, 13, 7, false), "eligible unseen return visit")
	check(not View.can_shift_landmark(0, tile, 5, 13, 7, false), "capture baseline unchanged")
	check(not View.can_shift_landmark(6, tile, 5, 13, 7, false), "not every seed permits a shift")
	check(not View.can_shift_landmark(3, tile, -1, 13, 7, false), "must see landmark first")
	check(not View.can_shift_landmark(3, tile, 5, 12, 7, false), "no immediate change")
	check(not View.can_shift_landmark(3, tile, 5, 13, 6, false), "player must be away")
	check(not View.can_shift_landmark(3, tile, 5, 13, 7, true), "never changes within view")


func test_rare_atmosphere_schedule() -> void:
	var path := "res://scripts/atmosphere.gd"
	check(FileAccess.file_exists(path), "cosmetic scheduler exists")
	if not FileAccess.file_exists(path):
		return
	var Atmos = load(path)
	var reflections := 0
	var sounds := 0
	for seed in range(1, 501):
		var reflection: int = Atmos.event_turn(seed, "reflection")
		var sound: int = Atmos.event_turn(seed, "sound")
		check(reflection == Atmos.event_turn(seed, "reflection"), "repeatable schedule")
		check(reflection == -1 or reflection >= 18 and reflection <= 50, "reflection late, bounded window")
		check(sound == -1 or sound >= 25 and sound <= 70, "sound late, bounded window")
		reflections += int(reflection >= 0)
		sounds += int(sound >= 0)
	check(reflections > 0 and reflections <= 100, "reflection scheduled in at most 20% of nights")
	check(sounds > 0 and sounds <= 125, "sound scheduled in at most 25% of nights")
	check(Atmos.event_turn(0, "reflection") == -1 and Atmos.event_turn(0, "sound") == -1, "capture baseline is quiet")
	check(not Atmos.eligible(20, 20, true, true), "one shot only")
	check(not Atmos.eligible(20, 20, false, false), "no cue over essential feedback")
	check(Atmos.eligible(22, 20, false, true), "quiet opportunity after scheduled turn")
	check(not Atmos.eligible(29, 20, false, true), "missed window stays missed")


func test_wall_coping_is_weathered_without_geometry_change() -> void:
	var Harbor = preload("res://scripts/harbor_geometry.gd")
	var room = Room.parse("#####\n#H..#\n#####")
	var mesh: ArrayMesh = Harbor.new().wall_for(room, Vector2i(1, 0))
	var arrays := mesh.surface_get_arrays(0)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] != null else PackedColorArray()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	check(colors.size() == vertices.size(), "wall vertices carry weathering")
	if colors.size() != vertices.size():
		return
	var moss := false
	var stone := false
	for i in colors.size():
		if vertices[i].y > 2.0 and colors[i].g > colors[i].r:
			moss = true
		if vertices[i].y < 1.0 and colors[i] == Color.WHITE:
			stone = true
	check(moss and stone, "moss concentrated at coping with lower stone preserved")


func test_atmosphere_yields_to_gameplay_and_silent_bell() -> void:
	var sound = load("res://scripts/audio.gd")
	check(sound.has_method("atmosphere_conflicts"), "ambient cue has a gameplay priority gate")
	if not sound.has_method("atmosphere_conflicts"):
		return
	var calm = Night.start("###########\n#H........#\n###########")
	check(not sound.atmosphere_conflicts(calm, [], calm.positions()), "quiet turn permits atmosphere")
	check(sound.atmosphere_conflicts(calm, ["toll"], calm.positions()), "bell cue takes priority")
	calm.dread = 50
	check(sound.atmosphere_conflicts(calm, [], calm.positions()), "high dread takes priority")
	var bride = Night.start("#######\n#H....#\n#.....#\n#....S#\n#######")
	bride.facing = Vector2i.LEFT
	bride.thralls[0].target = bride.hunter
	check(sound.stalker_free(bride), "Bride is free to move")
	check(sound.atmosphere_conflicts(bride, [], bride.positions()), "intentional silence takes priority")


func test_atmosphere_yields_to_stationary_hunting_thrall() -> void:
	var g = Night.start("############\n#H.....T...#\n############")
	g.facing = Vector2i.LEFT
	g.thralls[0].target = g.hunter
	check(Audio.behind(g).is_empty() and Audio.heard(g, g.positions()).is_empty(), "stationary thrall is not a moved or behind cue")
	check(Audio.atmosphere_conflicts(g, [], g.positions()), "within-earshot pursuing thrall has a shuffle priority even when stationary")


# ---------------------------------------------------------------- The Same Street Twice (scripts/street)

const Street = preload("res://scripts/street/street_night.gd")


## One step or turn along the shortest way to `to`, round anyone in the road.
func _street_step(g, to: Vector2i) -> Array:
	var path: Array = g.room.path_in(g.room.reachable(g.hunter, 999, g.live_positions()), g.hunter, to)
	if path.size() < 2:
		path = g.room.path_in(g.room.reachable(g.hunter, 999), g.hunter, to)
	if path.size() < 2:
		return g.wait()
	var d: Vector2i = path[1] - g.hunter
	if d == g.facing:
		var at: int = g.hook_target()
		if g.hook_wear > 0 and at >= 0 and not g.thralls[at].waits and not g.thralls[at].gathered and g.thralls[at].stun == 0:
			return g.hook()
		var was: int = g.turn
		var ev: Array = g.step_dir(d)
		return ev if g.turn != was else g.wait()
	return g.turn_by(1 if Vector2i(-g.facing.y, g.facing.x) == d else -1)


func _street_turn_round(g) -> Array:
	g.about = true
	g.turned = false
	var ev: Array = g.turn_by(1)
	ev += g.turn_by(1)
	g.about = false
	return ev


## In the lane, light up and walking backwards, until somebody holds out a hand.
func _street_to_the_hand(g) -> void:
	g.hunter = Vector2i(11, 15)
	g.facing = Vector2i.RIGHT
	g.set_lantern(0)
	g.fog.update(g.lights())
	for i in 3:
		g.step_dir(Vector2i.RIGHT)
	_street_turn_round(g)
	g.set_lantern(1)
	for i in 12:
		if g.act == Street.Act.FARE or g.over():
			return
		g.step_dir(-g.facing)


func test_street_is_the_second_choice() -> void:
	check(ProjectSettings.get_setting("application/run/main_scene") == "res://branding/studio_boot.tscn", "Lethemoor's own title opens first")
	var presets := ConfigFile.new()
	presets.load("res://export_presets.cfg")
	check(presets.get_value("preset.1.options", "package/unique_name") == "com.duffpowell.lethemoor" and presets.get_value("preset.1.options", "package/name") == "Lethemoor", "the phone app is still Lethemoor's")


func test_street_same_walls() -> void:
	var a = Street.begin(1)
	var b = Street.begin(4)
	var same := true
	for y in a.room.size.y:
		for x in a.room.size.x:
			same = same and a.room.is_wall(Vector2i(x, y)) == b.room.is_wall(Vector2i(x, y))
	check(same, "both nights walk the very same street")
	check(a.hunter == b.hunter and a.room.bells == b.room.bells, "from the same door to the same bell")


func test_street_turning() -> void:
	var a = Street.begin(1)
	a.turn_by(1)
	check(a.oil == Street.START[1], "night one: a turn costs no oil")
	a.step_dir(a.open_way(a.hunter))
	check(a.oil == Street.START[1] - 1, "but a step does")
	var b = Street.begin(1)
	var f: Vector2i = b.facing
	_street_turn_round(b)
	check(b.facing == -f and b.turn == 1, "turning round is one turn")


## One Night never charges oil for a turn; the street keeps its own rule. The hook is the same tool in both.
func test_street_and_the_december_rules() -> void:
	var b = Street.begin(4)
	b.set_lantern(1)
	b.lit_lamps.clear()              # out of the lamplight, where nothing burns
	b.turn_by(1)
	check(b.oil == Street.START[4] - 1, "night four: a turn still costs oil")
	var one = Night.start("#####\n#H..#\n#####")
	var was: int = one.oil
	one.turn_by(1)
	check(one.oil == was, "One Night: it doesn't")
	var g = Street.begin(4)
	var i: int = g.thralls.find_custom(func(t): return t.waits)
	g.thralls[i].waits = false
	for k in Night.HOOK_FELL:
		g.hunter = g.thralls[i].pos - g.facing
		g.hook()
	check(g.thralls[i].gone and g.thralls[i].felled, "the second hit puts one down for good here too")
	g.return_to_lamps()
	check(not g.thralls[i].gone and not g.thralls[i].felled and g.thralls[i].waits, "and after the bell it stands under its lamp again")


func test_street_waiting_ones() -> void:
	var g = Street.begin(4)
	g.set_lantern(0)
	for i in 40:
		if g.hunter == Vector2i(10, 20):
			break
		_street_step(g, Vector2i(10, 20))
	var home: Array = g.thralls.filter(func(t): return t.waits)
	for i in 6:
		g.wait()
	check(home.all(func(t): return t.waits and t.pos == t.home), "shut lantern: they keep to their lamps")
	check(g.oil == Street.START[4], "and the oil keeps")
	g.set_lantern(1)
	var one: Dictionary = g.thralls[g.thrall_at(Vector2i(10, 18))]
	check(one.lifted and one.waits, "open it near one and its head comes up first")
	g.set_lantern(0)
	g.wait()
	check(one.waits and not one.lifted, "shut it in time and the head goes down again")
	g.set_lantern(1)
	g.wait()
	g.wait()
	check(not one.waits, "leave it open and it comes")


func test_street_bride_moves_unwatched() -> void:
	var g = Street.begin(4)
	g.hunter = Vector2i(11, 15)
	g.facing = Vector2i.RIGHT
	g.set_lantern(0)
	g.fog.update(g.lights())
	for i in 3:
		g.step_dir(Vector2i.RIGHT)
	check(g.act == Street.Act.LANE and not g.thralls[g.bride].gone, "she is behind you in the lane")
	_street_turn_round(g)
	g.set_lantern(2)
	g.wait()
	var at: Vector2i = g.thralls[g.bride].pos
	for i in 8:
		g.wait()
	check(g.thralls[g.bride].pos == at and not g.dead, "light on her and your eyes on her: she can't move")
	g.set_lantern(0)
	for i in 8:
		g.wait()
	check(g.dead and g.killer == "stalker", "shut your lantern and she has you")


func test_street_the_open_hand() -> void:
	var g = Street.begin(4)
	_street_to_the_hand(g)
	check(g.act == Street.Act.FARE and g.fare_offered and not g.dead, "you back into them and a hand opens")
	check(g.facing == Vector2i.RIGHT, "and you're facing it")
	check(g.thralls[g.bride].gone, "she won't come where they are")
	check(g.can_take_coin() and g.take_coin() and not g.can_take_coin(), "one coin, once")
	var here: Vector2i = g.hunter
	g.step_dir(Vector2i.RIGHT)
	check(g.hunter == here and g.why_blocked == "fare", "they don't move for an open lantern")
	g.set_lantern(0)
	g.step_dir(Vector2i.RIGHT)
	check(g.hunter == Street.MOUTH and not g.dead, "shut it and they let you between them")
	var open = Street.begin(4)
	_street_to_the_hand(open)
	for i in Street.PATIENCE:
		open.wait()
	check(open.act == Street.Act.FOLLOW, "stand there with it open and they close in")


func test_street_halfway_mark() -> void:
	var g = Street.begin(4)
	g.set_lantern(0)
	var ev: Array = []
	for i in 60:
		if g.hunter == Street.LANE_DOOR or g.over():
			break
		ev = _street_step(g, Street.LANE_DOOR)
	check("mark" in ev and g.marked, "the lane door is the halfway mark")
	g.oil = 9
	var again = Street.begin(4, "", g.mark_state())
	check(again.hunter == Street.LANE_DOOR and again.oil == Street.MARK_OIL, "you start again there, with oil enough")
	check(again.act == Street.Act.LAMPS and not again.dead, "and the lane still ahead of you")


func test_street_can_be_walked() -> void:
	var g = Street.begin(1)
	for i in 120:
		if g.over():
			break
		_street_step(g, g.room.bells[0])
	check(g.rang, "night one: walk, hook what comes, ring the bell (turn %d, oil %d)" % [g.turn, g.oil])
	var h = Street.begin(4)
	h.set_lantern(0)
	for i in 60:
		if h.over() or h.hunter == Vector2i(13, 15):
			break
		_street_step(h, Vector2i(13, 15))
	_street_turn_round(h)
	h.set_lantern(1)
	for i in 12:
		if h.over() or h.act == Street.Act.FARE:
			break
		h.step_dir(-h.facing)
	h.set_lantern(0)
	for i in 80:
		if h.over():
			break
		_street_step(h, h.room.bells[0])
	check(h.rang and h.fare_offered, "night four: shut, look back, back away, go between them, ring (turn %d, oil %d, %s)" % [h.turn, h.oil, h.cause])


## Vig/Codex review of 004d528: each of these failed on that build.
const StreetRun = preload("res://scripts/street/street_run.gd")


## The save tests write to their own file, so a player's walk on this machine is never touched, pass or fail.
func _street_save_begin() -> void:
	StreetRun.file = "user://street_under_test.cfg"
	StreetRun.forget()
	StreetRun.reset()


func _street_save_end() -> void:
	StreetRun.forget()
	StreetRun.reset()
	StreetRun.file = "user://street.cfg"


func test_street_win_is_kept() -> void:
	var real := FileAccess.get_file_as_string("user://street.cfg") if FileAccess.file_exists("user://street.cfg") else "none"
	_street_save_begin()
	for ch in [1, 4]:
		StreetRun.reset()
		StreetRun.chapter = ch
		var g = Street.begin(ch)
		g.hunter = Vector2i(27, 5)
		g.facing = Vector2i.RIGHT
		for t in g.thralls:
			t.gone = true
		g.step_dir(Vector2i.RIGHT)
		check(g.rang, "night %d: the bell" % ch)
		g.coin = ch == 4
		g.fare_offered = ch == 4
		StreetRun.win(g, 60.0)
		StreetRun.reset()              # the app is closed
		check(StreetRun.restore(), "night %d: there is something to continue" % ch)
		check(StreetRun.chapter == ch and StreetRun.next_scene() == StreetRun.DAWN, "night %d: Continue opens the dawn after it" % ch)
		check(StreetRun.coin == (ch == 4) and StreetRun.offered == (ch == 4), "night %d: with what you carried" % ch)
		check(StreetRun.secs[ch] == 60.0 and StreetRun.turns[ch] == 1, "night %d: and the time it took" % ch)
	StreetRun.reset()
	StreetRun.save()
	check(not StreetRun.restore(), "a night barely begun is nothing to continue")
	_street_save_end()
	var after := FileAccess.get_file_as_string("user://street.cfg") if FileAccess.file_exists("user://street.cfg") else "none"
	check(real == after, "the player's own save is untouched")


func test_street_answers_are_kept() -> void:
	_street_save_begin()
	StreetRun.chapter = 4
	StreetRun.dawn = true
	StreetRun.asking = true
	StreetRun.scarier = "lamps"
	StreetRun.fun = 7
	StreetRun.save()
	StreetRun.reset()
	check(StreetRun.restore() and StreetRun.asking, "closed halfway through the questions")
	check(StreetRun.scarier == "lamps" and StreetRun.fun == 7 and StreetRun.again == "", "two answers kept, the third still to ask")
	_street_save_end()


func test_street_only_looking_back_calls_them() -> void:
	for look in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT]:
		var g = Street.begin(4)
		g.hunter = Vector2i(11, 15)
		g.facing = Vector2i.RIGHT
		g.set_lantern(0)
		g.fog.update(g.lights())
		for i in 3:
			g.step_dir(Vector2i.RIGHT)
		g.set_lantern(1)
		if look == Vector2i.LEFT:
			_street_turn_round(g)
		else:
			g.turn_by(-1 if look == Vector2i.UP else 1)
		check(g.facing == look, "turned to %s" % look)
		check((g.act == Street.Act.GATHERED) == (look == Vector2i.LEFT), "facing %s in the lane: gathered only when you look back down it" % look)


func test_street_gathering_needs_the_lane() -> void:
	for off in [Vector2i(14, 14), Vector2i(14, 16)]:
		var g = Street.begin(4)
		g.act = Street.Act.LANE
		g.thralls[g.bride].gone = false
		g.hunter = off
		g.facing = Vector2i.LEFT
		g.set_lantern(1)
		g._direct([])
		check(g.act == Street.Act.LANE, "looking west from %s, off the lane's row, calls nobody" % off)
		g.hunter = Vector2i(14, 15)
		g._direct([])
		check(g.act == Street.Act.GATHERED, "the same look from the lane does")


func test_street_bride_waits_for_room() -> void:
	var g = Street.begin(4)
	g.set_lantern(0)
	g.hunter = Vector2i(12, 15)
	g.facing = Vector2i.RIGHT
	var other: Dictionary = g.thralls[0]
	other.waits = false
	other.pos = Vector2i(9, 15)
	var ev: Array = []
	g._direct(ev)
	check(g.act == Street.Act.LAMPS and g.thralls[g.bride].gone and ev.is_empty(), "somebody is standing where she'd be: not yet")
	other.pos = Vector2i(5, 20)
	g._direct(ev)
	check(g.act == Street.Act.LANE and g.thralls[g.bride].pos == Vector2i(9, 15) and "silk" in ev, "the tile is free: she comes")


func test_street_last_oil() -> void:
	var g = Street.begin(1)
	g.oil = 1
	g.turn_by(1)
	check(g.oil == 1, "a free turn leaves the last oil alone")
	check(g.fog.get_state(g.hunter + g.open_way(g.hunter)) == Fog.LIT, "and the street stays lit through it")
	var b = Street.begin(1)
	b.oil = 5
	_street_turn_round(b)
	check(b.oil == 5, "turning round is free on night one")
	b.step_dir(b.open_way(b.hunter))
	check(b.oil == 4, "and the step after it is not")
	var lamp = Street.begin(4)
	lamp.hunter = Vector2i(4, 24)
	lamp.oil = 1
	var ev: Array = lamp.wait()
	check(lamp.oil == 1 and not "out_of_oil" in ev, "in lamplight the last oil keeps, and never goes out for a moment")


func test_street_nobody_shares_a_tile() -> void:
	var g = Street.begin(4)
	var waiter: Dictionary = g.thralls.filter(func(t): return t.waits)[0]
	g._aside(true)
	check(g.live_positions().has(waiter.pos) and g.thrall_at(waiter.pos) >= 0, "set aside for a rule, they still stand in the way")
	g._aside(false)
	# play it badly, light open, and look for two bodies on one tile
	var shared := ""
	for lantern in [0, 1, 2]:
		var h = Street.begin(4)
		h.set_lantern(lantern)
		for i in 70:
			if h.over():
				break
			_street_step(h, Vector2i(6, 17) if i < 25 else h.room.bells[0])
			var at := {}
			for t in h.thralls:
				if t.gone:
					continue
				if at.has(t.pos):
					shared = "turn %d at %s" % [h.turn, t.pos]
				at[t.pos] = true
	check(shared == "", "no two bodies on one tile (%s)" % shared)


func test_street_patience_is_four_turns() -> void:
	var g = Street.begin(4)
	_street_to_the_hand(g)
	g.wait()
	g.wait()
	g.wait()
	check(g.act == Street.Act.FARE, "three turns with the light open: they stand (the turn the hand opened isn't one)")
	g.wait()
	check(g.act == Street.Act.FOLLOW, "the fourth is the last")


func test_title_build_tag() -> void:
	var info = load("res://scripts/build_info.gd")
	check(info.tag("ab65ef5 2026-11-27 #216") == "BUILD 216  ·  ab65ef5", "CI stamp shows build number and sha")
	check(info.tag("  ab65ef5 2026-11-27 #216\n") == "BUILD 216  ·  ab65ef5", "stamp whitespace is ignored")
	check(info.tag("") == "DEV BUILD", "local run without a stamp says dev build")
	check(info.tag("ab65ef5") == "BUILD ab65ef5", "stamp without a run number still shows the sha")


func test_pour_explained_when_hook_shows_it() -> void:
	# Build-217 acceptance (night 0): picking up the boathook shows POUR OIL, but the OIL SLICK note
	# waited for a thrall in the light or the first pour, so a newcomer could spend 3 oil blind.
	var g = Night.start("###########\n#H........#\n###########")
	var seen := {"goal": true, "hook": true}
	check(Lessons.due(g, seen) != "slick", "no slick note before POUR can show")
	g.hook_wear = Night.HOOK_WEAR
	check(Lessons.due(g, seen) == "slick", "the hook in hand shows POUR, so its note is due too")
	check(Lessons.due(g, {"goal": true}) == "hook", "the boathook note still comes first")


## Dec 2 settings migration: an old build's stored turning chart becomes north up once;
## nothing else in the file changes, a choice made on this build sticks, and it can be undone.
func _old_cfg(north_up) -> ConfigFile:
	var c := ConfigFile.new()
	c.set_value("hints", "on", false)
	c.set_value("hints", "seen", ["goal", "chalk"])
	c.set_value("controls", "pad", true)
	if north_up != null:
		c.set_value("controls", "map_north_up", north_up)
	c.set_value("record", "data", {"nights": 2, "bells": 1, "best": "B", "unlocks": ["deeper", "keep1"]})
	c.set_value("record", "deep_on", true)
	c.set_value("audio", "muted", true)
	c.set_value("perf", "graphics", 1)
	return c


func _cfg_text(c: ConfigFile, skip_meta := true) -> String:
	var out := ""
	for sec in c.get_sections():
		if skip_meta and sec == "meta":
			continue
		for k in c.get_section_keys(sec):
			if sec == "controls" and k == "map_north_up":
				continue
			out += "%s/%s=%s\n" % [sec, k, var_to_str(c.get_value(sec, k))]
	return out


func test_settings_migration_through_the_game_save_path() -> void:
	# the real view code: an old file is migrated on load, a TURNS WITH YOU chosen afterwards is saved with
	# the marker by _save_hints, and the next load keeps it (removing SettingsMigrate.mark in _save_hints fails this)
	var path := "user://lethemoor.cfg"
	var backup := FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
	var old := ConfigFile.new()
	old.set_value("controls", "map_north_up", false)
	old.set_value("record", "data", {"nights": 2})
	old.save(path)
	var FpView = load("res://scripts/fp_view.gd")
	var v = FpView.new()
	v._load_hints()
	check(v.map_north_up == true, "game path: an old turning chart loads north up")
	v.map_north_up = false   # the player picks TURNS WITH YOU in the menu
	v._save_hints()
	var w = FpView.new()
	w._load_hints()
	check(w.map_north_up == false, "game path: TURNS WITH YOU chosen after the migration survives the next launch")
	check(w.record.get("nights", 0) == 2, "game path: the record is untouched")
	v.free()
	w.free()
	# a fresh install: no file at load, so nothing migrates; the first save must carry the marker or the
	# next launch would flip the player's TURNS WITH YOU back to north up
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var f1 = FpView.new()
	f1._load_hints()
	f1.map_north_up = false
	f1._save_hints()
	var f2 = FpView.new()
	f2._load_hints()
	check(f2.map_north_up == false, "fresh install: TURNS WITH YOU chosen on the first night survives the next launch")
	f1.free()
	f2.free()
	if backup != "":
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(backup)
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_settings_migration_ignores_a_damaged_value() -> void:
	var c := ConfigFile.new()
	c.set_value("controls", "map_north_up", "yes")
	check(SettingsMigrate.migrate(c), "a damaged value still gets the marker (runs once)")
	check(c.get_value("controls", "map_north_up") == "yes", "a non-bool value is left alone, not an error")
	check(not SettingsMigrate.migrate(c), "and it doesn't run again")


func test_settings_migration_flips_old_turning_chart_once() -> void:
	var c := _old_cfg(false)
	var others := _cfg_text(c)
	check(SettingsMigrate.migrate(c), "migration runs on an old file")
	check(c.get_value("controls", "map_north_up") == true, "old stored turning chart becomes north up")
	check(_cfg_text(c) == others, "every other setting and the record are untouched")
	check(c.get_value("meta", SettingsMigrate.BEFORE_KEY) == false, "old value kept for undo")
	c.set_value("controls", "map_north_up", false)   # player picks TURNS WITH YOU after the fix
	check(not SettingsMigrate.migrate(c), "second run does nothing")
	check(c.get_value("controls", "map_north_up") == false, "a choice made after the migration sticks")


func test_settings_migration_respects_new_build_files() -> void:
	var c := _old_cfg(false)
	SettingsMigrate.mark(c)   # written by this build: TURNS WITH YOU was a real choice
	check(not SettingsMigrate.migrate(c), "marked file is not migrated")
	check(c.get_value("controls", "map_north_up") == false, "chosen turning chart kept")
	var fresh := _old_cfg(null)   # e.g. audio wrote the file before any chart setting existed
	var others := _cfg_text(fresh)
	check(SettingsMigrate.migrate(fresh), "marker added to a file without a chart key")
	check(not fresh.has_section_key("controls", "map_north_up"), "no chart key invented: the code default (north up) applies")
	check(_cfg_text(fresh) == others, "nothing else touched")
	var up := _old_cfg(true)
	SettingsMigrate.migrate(up)
	check(up.get_value("controls", "map_north_up") == true, "north up stays north up")


func test_settings_migration_undo_restores_exactly() -> void:
	var c := _old_cfg(false)
	var before := _cfg_text(c, false) + var_to_str(c.get_value("controls", "map_north_up"))
	SettingsMigrate.migrate(c)
	SettingsMigrate.undo(c)
	check(_cfg_text(c, false) + var_to_str(c.get_value("controls", "map_north_up")) == before, "undo gives back the original file")


# ---- Dec 2 physical-playtest pass (build 247): oil economy and fighting back ----

func test_turning_burns_no_oil_but_steps_do() -> void:
	var n = Night.start("#####\n#...#\n#.H.#\n#...#\n#####")
	var oil0: int = n.oil
	for i in 4:
		n.turn_by(1)
	check(n.oil == oil0 and n.turn == 4, "four turns in place: four turns pass, no oil burned")
	n.set_lantern(Fog.Lantern.BRIGHT)
	n.turn_by(1)
	check(n.oil == oil0, "even BRIGHT burns nothing while you only turn")
	n.step_dir(n.facing)
	check(n.oil == oil0 - 2, "a step under BRIGHT still burns 2")


func test_second_hook_hit_fells_a_thrall() -> void:
	var n = Night.start("#########\n#H......#\n#########")
	n.thralls.append({pos = Vector2i(2, 1), target = Vector2i(1, 1), seen = true, last_seen = null, kind = "thrall", stun = 0, gone = false})
	n.hook_wear = Night.HOOK_WEAR
	n.facing = Vector2i.RIGHT
	var ev: Array = n.hook()
	var th: Dictionary = n.thralls[0]
	check("hook_hit" in ev and not "felled" in ev and not th.gone, "the first hit knocks it down, no more")
	check(n.down(0), "it's down after the first hit")
	ev = n.hook()
	check("felled" in ev and th.gone and th.get("felled", false), "the second hit fells it for good")
	check(n.hook_wear == Night.HOOK_WEAR - 2, "both hits bend the hook")
	check(n.thrall_at(th.pos) < 0, "a felled body doesn't count")
	n.step_dir(n.facing)
	n.step_dir(n.facing)
	check(n.hunter == th.pos, "you can walk onto a felled body")
	for i in 8:
		n.wait()
	check(not n.dead and th.gone, "it never gets up")


func test_hook_never_fells_the_bride() -> void:
	var n = Night.start("#########\n#H......#\n#########")
	n.thralls.append({pos = Vector2i(2, 1), target = null, seen = true, last_seen = null, kind = "stalker", stun = 0, gone = false})
	n.hook_wear = Night.HOOK_WEAR
	n.facing = Vector2i.RIGHT
	for i in 3:
		n.thralls[0].pos = Vector2i(2, 1)
		n.thralls[0].stun = 0
		n.hook()
	check(not n.thralls[0].gone, "the bride is knocked back, never felled")


func test_knockdown_gives_three_safe_actions() -> void:
	# a dead end: hooked at arm's length, it can't touch you for your next three actions
	var n = Night.start("######\n#H...#\n######")
	n.thralls.append({pos = Vector2i(2, 1), target = Vector2i(1, 1), seen = true, last_seen = null, kind = "thrall", stun = 0, gone = false})
	n.hook_wear = Night.HOOK_WEAR
	n.facing = Vector2i.RIGHT
	n.torn_free = true    # no escapes left: a grab would kill
	n.hook()
	var th: Dictionary = n.thralls[0]
	th.pos = Vector2i(2, 1)    # say it couldn't be shoved back: it's right beside you
	check(n.down(0), "down right after the hit")
	n.wait()
	check(not n.dead and n.down(0), "action 1: still down")
	n.wait()
	check(not n.dead, "action 2: safe")
	n.wait()
	check(not n.dead, "action 3: it's getting up, still no grab")


func test_downed_thrall_never_traps_you() -> void:
	# a corridor: the thing you hooked lies between you and the bell; you shove past it
	var n = Night.start("#######\n#H...B#\n#######")
	n.thralls.append({pos = Vector2i(2, 1), target = Vector2i(1, 1), seen = true, last_seen = null, kind = "thrall", stun = 0, gone = false})
	n.hook_wear = Night.HOOK_WEAR
	n.facing = Vector2i.RIGHT
	n.hook()
	n.thralls[0].pos = Vector2i(2, 1)
	check(n.can_step(Vector2i(2, 1)), "a downed thrall can be walked into")
	var ev: Array = n.step(Vector2i(2, 1))
	check("shoved_past" in ev and n.hunter == Vector2i(2, 1), "you shove past it")


func test_oil_caches_off_the_road() -> void:
	var text := FileAccess.get_file_as_string("res://rooms/one_night.txt")
	var total := 0
	for s in range(1, 21):
		var n = Night.start_dealt(text, s)
		var m = Night.start_dealt(text, s)
		check(n.caches.keys() == m.caches.keys(), "night %d deals the same caches every time" % s)
		var road: Array = n.room.path_in(n.room.reachable(n.hunter, 9999), n.hunter, n.room.bells[0])
		for q in n.caches:
			total += 1
			check(not road.has(q), "night %d: a cache is off the road to the bell" % s)
			check(n.flasks_left.has(q) and n.caches[q] == Night.CACHE_OIL, "a cache is drawn like a flask and holds CACHE_OIL")
			var open := 0
			for d in Night.DIRS:
				if not n.room.is_wall(q + d):
					open += 1
			check(open == 1, "night %d: a cache sits in a dead end" % s)
	check(total >= 30, "most nights hide two caches (got %d in 20 nights)" % total)
	check(Night.start(text).caches.is_empty(), "the handmade night 0 has none (tests, captures)")


func test_cache_pickup_and_cap() -> void:
	var n = Night.start("#####\n#H..#\n#####")
	n.caches[Vector2i(2, 1)] = Night.CACHE_OIL
	n.flasks_left.append(Vector2i(2, 1))
	n.oil = Night.OIL_CAP - 5
	var ev: Array = n.step(Vector2i(2, 1))
	check("oil" in ev and "cache" in ev, "walking onto a cache takes it")
	check(n.oil == Night.OIL_CAP, "the lantern holds OIL_CAP, the rest is lost")
	check(not n.caches.has(Vector2i(2, 1)) and not n.flasks_left.has(Vector2i(2, 1)), "a cache is taken once")


func test_grades_refit_dec2() -> void:
	var n = Night.start("#####\n#H..#\n#####")
	n.met = true
	for pair in [[46, "S"], [45, "A"], [40, "A"], [39, "B"], [32, "B"], [31, "C"], [26, "C"], [25, "D"]]:
		n.oil = pair[0]
		check(n.grade() == pair[1], "%d points grades %s, got %s" % [pair[0], pair[1], n.grade()])


func test_read_letter_button_is_free() -> void:
	var n = Night.start("#######\n#H.N..#\n#######")
	n.facing = Vector2i.RIGHT
	n.thralls.append({pos = Vector2i(5, 1), target = Vector2i(1, 1), seen = false, last_seen = null, kind = "thrall", stun = 0, gone = false})
	check(not n.can_read(), "nothing to read off the letter's tile")
	n.step_dir(n.facing)
	var ev: Array = n.step_dir(n.facing)
	check("letter_dim" in ev and n.letters_read.is_empty(), "NORMAL flame: you stand on it, not read yet")
	check(n.can_read(), "READ LETTER is offered on its tile")
	var turn0: int = n.turn
	var oil0: int = n.oil
	var th0: Vector2i = n.thralls[0].pos
	ev = n.read_letter()
	check("letter" in ev and n.letters_read == [Vector2i(3, 1)], "reading it counts the letter")
	check(n.turn == turn0 and n.oil == oil0 and n.thralls[0].pos == th0, "reading costs no turn, no oil, and nothing moves")
	check(not n.can_read() and n.read_letter().is_empty(), "a letter is read once")
	var m = Night.start("#######\n#H.N..#\n#######")
	m.facing = Vector2i.RIGHT
	m.step_dir(m.facing)
	m.set_lantern(Fog.Lantern.HOODED)
	m.step_dir(m.facing)
	check(not m.can_read(), "hooded, you can't read in the dark")

# Keep the full shipped set, including names assembled by _tex(), letter pages and normal maps.
func test_art_survives_export_filters() -> void:
	var names := [
		"app_icon", "app_icon_192", "app_icon_bg_432", "app_icon_fg_432", "app_icon_mono_432",
		"bearer48", "bearer48_glow", "bearer48_n", "bearer64", "bearer64_glow", "bearer64_n",
		"blood_pool", "canva_bearer48", "canva_bearer48_glow", "canva_bearer48_n", "canva_bearer64",
		"canva_bearer64_glow", "canva_bearer64_n", "canva_bearer80", "canva_bearer80_glow",
		"canva_bearer80_n", "canva_bearer96", "canva_bearer96_glow", "canva_bearer96_n", "decal_fire",
		"decal_oilslick", "deck_wood", "deck_wood_n", "exit", "fire_sheet", "floor_0", "floor_1",
		"floor_2", "floor_3", "floor_stone", "floor_stone_n", "floor_stone_r", "floor_wet",
		"floor_wet_n", "fp_iron", "fp_iron_n", "fp_leather", "fp_leather_n", "fp_pole_wood",
		"fp_pole_wood_n", "fp_wool", "fp_wool_n", "fx_blood_screen", "hand_hook", "hand_lantern",
		"hand_lantern_bright", "hand_lantern_hooded", "harbor_crate_wood", "hunter", "hunter48",
		"hunter48_glow", "hunter48_n", "lamp", "letter_nailed", "letters/page_1", "letters/page_2",
		"letters/page_3", "map_parchment", "prop_boathook", "prop_flask", "puddle_reflection",
		"sky_night", "stalker_bride", "thrall", "thrall_dockwoman", "thrall_hooded",
		"thrall_lunge_nightmare", "thrall_nightmare", "title_keyart", "wall_damask", "wall_face_0",
		"wall_face_1", "wall_granite", "wall_paper", "wall_top",
	]
	var presets := ConfigFile.new()
	if presets.load("res://export_presets.cfg") != OK:
		check(false, "could not read export presets")
		return
	var platforms := []
	for section in presets.get_sections():
		if not presets.has_section_key(section, "platform"):
			continue
		var platform: String = presets.get_value(section, "platform")
		platforms.append(platform)
		var filters: String = presets.get_value(section, "exclude_filter", "")
		for art in names:
			var path := "assets/art/%s.png" % art
			check(ResourceLoader.exists("res://" + path), "missing art: " + path)
			for pattern in filters.split(",", false):
				var glob := pattern.strip_edges().trim_prefix("res://")
				check(not path.matchn(glob), "%s excludes %s via %s" % [platform, path, glob])
	check("Web" in platforms and "Android" in platforms, "expected both Web and Android presets")
