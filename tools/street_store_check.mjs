// The browser half of The Same Street Twice's save (the JS in scripts/street/street_store.gd), run against a
// small stand-in for IndexedDB that completes a transaction only when told to.
//   node tools/street_store_check.mjs      -> STORE PASS
// It proves what the script asks of the browser and when it says "stored". It is not a browser: whether a real
// one keeps its word after an abrupt close needs a real browser.
import { readFileSync } from "node:fs";
const src = readFileSync(new URL("../scripts/street/street_store.gd", import.meta.url), "utf8");
const js = src.split('const JS := """')[1].split('"""')[0];

const later = () => new Promise(r => setTimeout(r, 5));
let disk = {}, waiting = [], asked = [], said = [], openFails = false, dead = false, opens = 0, openTakes = 1;
function request(value) { return { result: value }; }
function database() {
	const mine = { closed: false };
	return {
		createObjectStore() {}, close() { mine.closed = true; },
		transaction(store, mode, opts) {
			if (mine.closed || dead) { dead = false; throw new Error("InvalidStateError"); }
			asked.push([mode, opts && opts.durability]);
			const tx = { error: new Error("aborted"), writes: {} };
			tx.objectStore = () => ({
				put(v, k) { tx.writes[k] = v; return request(k); },
				get(k) { const r = request(disk[k]); setTimeout(() => r.onsuccess?.(), 0); return r; } });
			tx.abort = () => tx.finish(false);
			tx.finish = ok => { if (ok) { Object.assign(disk, tx.writes); tx.oncomplete(); } else tx.onabort(); };
			waiting.push(tx);
			return tx;
		} };
}
globalThis.window = globalThis;
globalThis.console.warn = () => {};
globalThis.indexedDB = { open() {
	opens++;
	const r = {}; setTimeout(() => { if (openFails) { r.error = new Error("denied"); r.onerror(); } else { r.result = database(); r.onupgradeneeded(); r.onsuccess(); } }, openTakes);
	return r; } };
window.lmStreetWait = 40;
window.lmStreetDone = (id, ok, text) => said.push([id, ok, text]);
(0, eval)(js);

let bad = 0;
const say = (ok, what) => { console.log("  " + (ok ? "ok   " : "WRONG"), what); bad += ok ? 0 : 1; };
const last = () => JSON.stringify(said.at(-1));

lmStreet.put(1, "one"); await later();
say(asked[0][0] === "readwrite" && asked[0][1] === "strict", "a save asks for strict durability");
say(said.length === 0, "and says nothing while the browser is still writing");
lmStreet.put(2, "two"); await later();
say(waiting.length === 1, "a second save waits its turn behind the first");
waiting.shift().finish(true); await later();
say(last() === '[1,1,""]' && disk.now === "one", "stored is said only once the transaction is complete");
waiting.shift().finish(true); await later();
say(last() === '[2,1,""]' && disk.now === "two", "the later save is the one that stands");
lmStreet.take(3); await later(); waiting.shift().finish(true); await later();
say(last() === '[3,1,"two"]', "reading gives it back");
lmStreet.put(4, "bad"); await later(); waiting.shift().finish(false); await later();
say(last() === '[4,0,""]' && disk.now === "two", "an aborted save is reported as not stored");
dead = true; const n = opens;
lmStreet.put(5, "five"); await later(); await later(); waiting.shift().finish(true); await later();
say(last() === '[5,1,""]' && opens === n + 1 && disk.now === "five", "a connection the browser dropped is opened again");
openFails = true; dead = true;
lmStreet.put(6, "six"); await later(); await later();
say(last() === '[6,0,""]', "a browser that won't open the store is reported, not left hanging");
openFails = false;
// a stuck browser: WAIT is 40 ms here (lmStreetWait), 8 s in the game
const slow = ms => new Promise(r => setTimeout(r, ms));
waiting = [];
lmStreet.put(7, "stuck"); lmStreet.put(8, "eight"); await later(); await later();
waiting[0].abort = function () { this.finish(false); };
await slow(60);
say(said.some(s => s[0] === 7 && s[1] === 0) && disk.now === "five", "a stuck save is called off and reported");
waiting.at(-1).finish(true); await later();
say(last() === '[8,1,""]' && disk.now === "eight", "and the next one isn't stuck behind it");
waiting = [];
lmStreet.put(9, "done after all"); await later();
waiting[0].abort = () => { throw new Error("InvalidStateError"); };
await slow(90);                       // well past the watchdog (40) and the grace it gives an undo (10)
say(said.at(-1)[0] !== 9, "too late to call off: nothing is said until the browser says how it went");
lmStreet.put(9.5, "again"); await later();
say(waiting.length === 1, "and a second try waits behind it");
waiting[0].finish(true); await later();
say(last() === '[9,1,""]' && disk.now === "done after all", "it was stored after all, and that's what is said");
waiting.at(-1).finish(true); await later();
say(last() === '[9.5,1,""]' && disk.now === "again", "and then the second try goes in");
waiting = [];
lmStreet.put(10, "deaf"); await later(); waiting[0].abort = () => {}; await slow(70);
say(last() === '[10,0,""]', "a browser that answers nothing at all is reported too");
waiting = [];
lmStreet.put(11, "a"); lmStreet.put(12, "b"); await later(); await later();
waiting[0].abort = function () { this.finish(false); };
lmStreet.drop(12); lmStreet.drop(11); await later(); await later();
say(said.slice(-2).every(s => s[1] === 0) && waiting.length === 1 && disk.now === "again", "a save the game gave up on is undone, or never starts");
// given up on while the browser is still opening the store: neither a transaction yet nor waiting in line
for (const how of ["a store that was never open", "a connection the browser dropped"]) {
	const id = how.includes("never") ? 13 : 14;
	if (id === 13) { waiting = []; lmStreet.put(12.5, "deaf"); await later(); waiting[0].abort = () => {}; await slow(70); }   // no answer at all: the next one opens afresh
	else { lmStreet.put(13.5, "kept"); await later(); waiting.at(-1).finish(true); await later(); dead = true; }
	waiting = []; openTakes = 20;
	const was = disk.now, before = opens;
	lmStreet.put(id, "-"); await later();
	const off = lmStreet.drop(id);
	await slow(30); waiting.forEach(t => t.finish(true)); await later();
	say(opens === before + 1 && off === 1 && waiting.length === 0 && disk.now === was && last() === `[${id},0,""]`, `${how}: a clearing given up on while it opens never happens`);
	openTakes = 1;
}
waiting = [];
lmStreet.put(15, "sent"); await later();
waiting[0].abort = function () { throw new Error("InvalidStateError"); };
const off = lmStreet.drop(15); waiting[0].finish(true); await later();
say(off === 0 && last() === '[15,1,""]' && disk.now === "sent", "too late to call off: the game is told so, and then that it was stored");
waiting = [];
disk.now = "torn"; lmStreet.aside(16); await later(); await later(); waiting[0].finish(true); await later();
say(last() === '[16,1,""]' && disk.now === "torn" && disk.torn === "torn", "a damaged place is kept beside the walk, not over it");
// Two tabs on one store. What they write can be word for word the same: it's still the other tab's.
const heard = [], other = { lmStreetDone: (id, ok, text) => heard.push([id, ok, text]) };
new Function("window", "indexedDB", js)(other, indexedDB);
const land = async () => { await later(); await later(); waiting.at(-1)?.finish(true); await later(); };
disk = {}; waiting = [];
lmStreet.take(17); await land(); lmStreet.put(18, "fresh"); await land();
other.lmStreet.take(1); await land();
say(heard.at(-1)[2] === "fresh", "the other tab sees the walk");
other.lmStreet.put(2, "-"); await land(); other.lmStreet.put(3, "fresh"); await land();
say(heard.at(-1)[1] === 1 && disk.now === "fresh", "it begins again, and the record reads just as it did");
lmStreet.put(19, "old walk"); await land();
say(last() === '[19,0,"elsewhere"]' && disk.now === "fresh", "the first tab can't put the old walk back, and says why");
lmStreet.take(20); await land(); lmStreet.put(21, "new walk"); await land();
say(last() === '[21,1,""]' && disk.now === "new walk", "once it has looked again, it can save");
other.lmStreet.take(4); await land(); other.lmStreet.put(5, "sound"); await land();
lmStreet.aside(21.5); await land();
say(last() === '[21.5,0,"elsewhere"]' && disk.torn === undefined, "a record another tab has replaced since isn't copied aside as damaged");
disk.now = 7; lmStreet.take(22); await land();
say(last() === '[22,1,"?"]', "a record that isn't even text is something, not nothing");
console.log(bad ? `STORE FAIL (${bad})` : "STORE PASS");
process.exit(bad ? 1 : 0);
