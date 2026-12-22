extends RefCounted
## Where the walk is kept in a browser, and how we know that it is.
##
## In a browser, Godot writes user:// to memory and copies it to IndexedDB a frame or more later. It never
## tells the game when that copy is finished, and it asks for no durability, so Chrome may call a copy
## finished while it's still only in the system's memory. Close the page in between and the last thing the
## player saw is gone (Vig's play test of build 262: the night four bell and a dawn answer).
## So here the walk goes into a small IndexedDB record of its own, written with durability "strict", and
## the caller gets a Ticket that settles only when the browser says that transaction is complete. The view
## waits for it before it shows that something counted. Nothing here waits a fixed time.
## On a phone app user:// is a real file, written before save() returns: this script isn't used.

class Ticket extends RefCounted:
	signal settled
	var done := false
	var ok := false
	var text := ""

	func settle(fine: bool, what := "") -> void:
		if done:
			return
		done = true
		ok = fine
		text = what
		settled.emit()


## Tests put a stand-in here: anything with put(text, ticket) and take(ticket).
static var stand_in = null
const GIVE_UP := 10.0       # seconds without any word from the browser: treat it as a refusal, not as a yes
const GONE := "-"           # written over a walk that was given up, so an older copy can't come back

static var _open := {}      # id -> Ticket, until the browser answers
static var _next := 0
static var _done_cb = null  # JavaScriptObject: must be held or the browser calls into nothing

const JS := """
(function(){
	if (window.lmStreet) return;
	var db = null, opening = null;
	function open() {
		if (db) return Promise.resolve(db);
		if (opening) return opening;
		opening = new Promise(function(yes, no) {
			var r = indexedDB.open('lethemoor-street', 1);
			r.onupgradeneeded = function() { r.result.createObjectStore('walk'); };
			r.onsuccess = function() {
				db = r.result;
				db.onclose = db.onversionchange = function() { try { db.close(); } catch (e) {} db = null; };
				yes(db);
			};
			r.onerror = function() { no(r.error); };
			r.onblocked = function() { no(new Error('blocked')); };
		});
		opening.then(function() { opening = null; }, function() { opening = null; });
		return opening;
	}
	function run(mode, work, again) {
		return open().then(function(d) {
			var tx;
			try { tx = d.transaction('walk', mode, {durability: 'strict'}); }
			catch (e) { db = null; if (again) throw e; return run(mode, work, true); }
			return new Promise(function(yes, no) {
				var req = work(tx.objectStore('walk'));
				tx.oncomplete = function() { yes(req.result); };
				tx.onabort = tx.onerror = function() { no(tx.error); };
			});
		});
	}
	var line = Promise.resolve();
	function queue(job, id) {
		line = line.then(job).then(
			function(v) { window.lmStreetDone(id, 1, typeof v === 'string' ? v : ''); },
			function(e) { console.warn('street save', e); window.lmStreetDone(id, 0, ''); });
	}
	window.lmStreet = {
		put: function(id, text) { queue(function() { return run('readwrite', function(s) { return s.put(text, 'now'); }).then(function() { return ''; }); }, id); },
		take: function(id) { queue(function() { return run('readonly', function(s) { return s.get('now'); }); }, id); }
	};
})();
"""


static func used() -> bool:
	return stand_in != null or OS.has_feature("web")


static func put(text: String) -> Ticket:
	var t := Ticket.new()
	if stand_in != null:
		stand_in.put(text, t)
	else:
		_ask(t, "put(%d, %s)", text)
	return t


static func take() -> Ticket:
	var t := Ticket.new()
	if stand_in != null:
		stand_in.take(t)
	else:
		_ask(t, "take(%d)", null)
	return t


static func _ask(t: Ticket, call: String, text) -> void:
	if _done_cb == null:
		_done_cb = JavaScriptBridge.create_callback(_answer)
		JavaScriptBridge.get_interface("window").lmStreetDone = _done_cb
		JavaScriptBridge.eval(JS, true)
	_next += 1
	_open[_next] = t
	JavaScriptBridge.eval("window.lmStreet." + (call % ([_next] if text == null else [_next, JSON.stringify(text)])), true)


static func _answer(args: Array) -> void:
	var id := int(args[0])
	if _open.has(id):
		var t: Ticket = _open[id]
		_open.erase(id)
		t.settle(int(args[1]) == 1, str(args[2]))


## Wait for the browser's word. True only if it said yes. GIVE_UP is for a browser that never answers at
## all: that comes back false, and the player is told their place isn't being kept.
static func sure(node: Node, t: Ticket) -> bool:
	var from := Time.get_ticks_msec()
	while not t.done and (Time.get_ticks_msec() - from) / 1000.0 < GIVE_UP:
		if not node.is_inside_tree():
			return false
		await node.get_tree().process_frame
	return t.ok
