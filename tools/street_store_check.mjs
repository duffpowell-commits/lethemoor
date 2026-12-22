// The browser half of The Same Street Twice's save (the JS in scripts/street/street_store.gd), run against a
// small stand-in for IndexedDB that completes a transaction only when told to.
//   node tools/street_store_check.mjs      -> STORE PASS
// It proves what the script asks of the browser and when it says "stored". It is not a browser: whether a real
// one keeps its word after an abrupt close needs a real browser.
import { readFileSync } from "node:fs";
const src = readFileSync(new URL("../scripts/street/street_store.gd", import.meta.url), "utf8");
const js = src.split('const JS := """')[1].split('"""')[0];

const later = () => new Promise(r => setTimeout(r, 5));
let disk = {}, waiting = [], asked = [], said = [], openFails = false, dead = false, opens = 0;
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
				get(k) { return request(disk[k]); } });
			tx.finish = ok => { if (ok) { Object.assign(disk, tx.writes); tx.oncomplete(); } else tx.onabort(); };
			waiting.push(tx);
			return tx;
		} };
}
globalThis.window = globalThis;
globalThis.console.warn = () => {};
globalThis.indexedDB = { open() {
	opens++;
	const r = {}; setTimeout(() => { if (openFails) { r.error = new Error("denied"); r.onerror(); } else { r.result = database(); r.onupgradeneeded(); r.onsuccess(); } }, 1);
	return r; } };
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
console.log(bad ? `STORE FAIL (${bad})` : "STORE PASS");
process.exit(bad ? 1 : 0);
