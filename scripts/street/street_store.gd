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


## Tests put a stand-in here: anything with put(text, ticket), take(ticket) and aside(ticket).
static var stand_in = null
static var give_up := 15.0  # seconds without a word even from our own script in the page: a refusal, not a yes
const ELSEWHERE := "elsewhere"   # a refused ticket's text: another tab has moved the walk on
const UNSURE := "unsure"         # and: the browser began to store it and hasn't said how that went
const GONE := "-"           # written over a walk that was given up, so an older copy can't come back

static var _open := {}      # id -> Ticket, until the browser answers
static var _next := 0
static var _done_cb = null  # JavaScriptObject: must be held or the browser calls into nothing

const JS := """
(function(){
	if (window.lmStreet) return;
	var db = null, opening = null;
	var WAIT = window.lmStreetWait || 8000;   // a stuck browser: call the write off, never let it land later
	function open() {
		if (db) return Promise.resolve(db);
		if (opening) return opening;
		opening = new Promise(function(yes, no) {
			var late = false;
			var clock = setTimeout(function() { late = true; no(new Error('open: no answer')); }, WAIT);
			var r = indexedDB.open('lethemoor-street', 1);
			r.onupgradeneeded = function() { r.result.createObjectStore('walk'); };
			r.onsuccess = function() {
				clearTimeout(clock);
				if (late) { r.result.close(); return; }
				db = r.result;
				db.onclose = db.onversionchange = function() { try { db.close(); } catch (e) {} db = null; };
				yes(db);
			};
			r.onerror = function() { clearTimeout(clock); no(r.error); };
			r.onblocked = function() { late = true; clearTimeout(clock); no(new Error('blocked')); };
		});
		opening.then(function() { opening = null; }, function() { opening = null; });
		return opening;
	}
	var current = null, dropped = {};
	// Every write carries a number no other write ever had. What the text says can come round again (two walks
	// begin alike); this can't. This tab may write only over the one it last read or stored itself.
	var me = Date.now().toString(36) + Math.random().toString(36).slice(2), wrote = 0, seen = '';
	function unlessElsewhere(s, tx, go) {
		var held = s.get('rev');
		held.onsuccess = function() {
			if ((held.result === undefined ? '' : held.result) !== seen) { tx.elsewhere = true; tx.abort(); return; }
			go();
		};
		return {result: ''};
	}
	function run(mode, work, again) {
		return open().then(function(d) {
			if (dropped[doing]) throw new Error('dropped');   // given up on while the store was opening
			var tx;
			try { tx = d.transaction('walk', mode, {durability: 'strict'}); }
			catch (e) { db = null; if (again) throw e; return run(mode, work, true); }
			return new Promise(function(yes, no) {
				current = tx;
				var req = work(tx.objectStore('walk'), tx);
				var last, clock = setTimeout(function() {
					// Ask for it to be undone. If the browser says it's too late for that, it's finishing it: only its
					// own answer counts then, however long it takes, and the next save waits behind it.
					try { tx.abort(); } catch (e) { return; }
					last = setTimeout(function() { try { d.close(); } catch (e) {} if (db === d) db = null; no(new Error('no answer')); }, WAIT / 4);
				}, WAIT);
				function stop() { clearTimeout(clock); clearTimeout(last); }
				tx.oncomplete = function() { stop(); yes(req.result); };
				tx.onabort = tx.onerror = function() { stop(); no(tx.elsewhere ? new Error('elsewhere') : tx.error || new Error('called off')); };
			});
		});
	}
	var line = Promise.resolve();
	var doing = 0;
	function queue(job, id) {
		line = line.then(function() {
			current = null;
			if (dropped[id]) throw new Error('dropped');
			doing = id;
			return job();
		}).then(
			function(v) { window.lmStreetDone(id, 1, typeof v === 'string' ? v : ''); },
			function(e) { console.warn('street save', e); window.lmStreetDone(id, 0, e && e.message === 'elsewhere' ? 'elsewhere' : ''); });
	}
	window.lmStreet = {
		// 1: it's called off, whatever happens now. 0: too late, the browser is already finishing it and will say so.
		drop: function(id) {
			dropped[id] = true;
			if (doing !== id || !current) return 1;
			try { current.abort(); return 1; } catch (e) { return 0; }
		},
		// the record as the browser holds it, whatever it is, copied beside the walk
		aside: function(id) { queue(function() { return run('readwrite', function(s, tx) {
			return unlessElsewhere(s, tx, function() {
				var held = s.get('now');
				held.onsuccess = function() { s.put(held.result, 'torn'); };
			});
		}); }, id); },
		// look and write in one transaction: if another tab has written since, leave it alone and say so
		put: function(id, text) {
			var rev = me + ':' + (++wrote);
			queue(function() { return run('readwrite', function(s, tx) {
				return unlessElsewhere(s, tx, function() { s.put(text, 'now'); s.put(rev, 'rev'); });
			}).then(function(v) { seen = rev; return v; }); }, id);
		},
		take: function(id) { queue(function() {
			var rev;
			return run('readonly', function(s) { rev = s.get('rev'); return s.get('now'); }).then(function(v) {
				seen = rev.result === undefined ? '' : rev.result;
				return v === undefined ? '' : typeof v === 'string' && v !== '' ? v : '?';   // something is there, but it's no walk
			});
		}, id); }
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


## Keep a record we can't make sense of, beside the walk, so a new walk can be saved without destroying it.
static func aside() -> Ticket:
	var t := Ticket.new()
	if stand_in != null:
		stand_in.aside(t)
	else:
		_ask(t, "aside(%d)", null)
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


## Wait for the browser's word. True only if it said yes. The page's script calls off a stuck write itself and
## reports it; give_up is for no answer even from that. Then it's called off, so it can't land after the player was
## told it hadn't. If the browser is already finishing it, that can't be done: wait once more for what it says.
static func sure(node: Node, t: Ticket) -> bool:
	var from := Time.get_ticks_msec()
	var finishing := false
	while not t.done:
		if not node.is_inside_tree():
			return false
		if (Time.get_ticks_msec() - from) / 1000.0 >= give_up:
			var id = _open.find_key(t)
			if id != null:
				var off = JavaScriptBridge.eval("window.lmStreet.drop(%d)" % id, true)
				if off == 0 and not finishing:
					finishing = true
					from = Time.get_ticks_msec()
					continue
				_open.erase(id)
			t.settle(false, UNSURE if finishing else "")
			break
		await node.get_tree().process_frame
	return t.ok
