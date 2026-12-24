// The Same Street Twice in a real Chrome: close it suddenly the moment something counts, open it again, press
// CONTINUE, and see that nothing the player had seen is gone (Vig's play test of build 262).
//   node tools/web_close_check.mjs build/web      -> WEB CLOSE PASS      (Node 22+, Chrome, no packages)
// CI runs it on every build. "Suddenly" is SIGKILL to the whole browser: no goodbye, no time to tidy up.
import { spawn, execFileSync } from "node:child_process";
import { createServer } from "node:http";
import { createReadStream, existsSync, mkdtempSync, readFileSync, rmSync, statSync } from "node:fs";
import { tmpdir } from "node:os";
import { extname, join, normalize } from "node:path";

const dir = process.argv[2] ?? "build/web";
const chrome = process.env.CHROME ?? "google-chrome";
const W = 390, H = 844;
const STREET = "THE SAME STREET TWICE";
const nap = ms => new Promise(r => setTimeout(r, ms));
const types = { ".html": "text/html", ".js": "text/javascript", ".wasm": "application/wasm", ".png": "image/png" };
const server = createServer((q, r) => {
	const f = join(dir, normalize(decodeURIComponent(new URL(q.url, "http://x").pathname)).replace(/^\/$/, "/index.html"));
	if (!f.startsWith(normalize(dir)) || !existsSync(f) || !statSync(f).isFile()) return void r.writeHead(404, { "Content-Type": "text/html" }).end("nothing here");
	r.writeHead(200, { "Content-Type": types[extname(f)] ?? "application/octet-stream", "Cache-Control": "no-store" });
	createReadStream(f).pipe(r);
});
await new Promise(ok => server.listen(0, "127.0.0.1", ok));
// Runners have no graphics card. Which software renderer Chrome still offers changes with its version, so ask it.
const renderers = [
	["--use-angle=swiftshader", "--enable-unsafe-swiftshader"],
	["--use-gl=angle", "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"],
	["--use-gl=angle", "--use-angle=gl", "--ignore-gpu-blocklist"],
	["--ignore-gpu-blocklist"],
];
let renderer = renderers[0];
const home = `http://127.0.0.1:${server.address().port}/index.html?probe=1`;   // one address all through: saves belong to it

class Browser {
	constructor(profile) { this.profile = profile; this.n = 0; this.asked = new Map(); this.heard = []; }

	async start(address) {
		for (const f of ["DevToolsActivePort", "SingletonLock", "SingletonCookie", "SingletonSocket"]) rmSync(join(this.profile, f), { force: true });
		this.proc = spawn(chrome, ["--headless=new", "--remote-debugging-port=0", `--user-data-dir=${this.profile}`, `--window-size=${W},${H}`,
			...renderer, "--no-first-run", "--no-default-browser-check", "--mute-audio",
			"--hide-crash-restore-bubble", "--autoplay-policy=no-user-gesture-required", address], { detached: true, stdio: "ignore" });
		this.gone = new Promise(ok => this.proc.on("exit", ok));
		const port = join(this.profile, "DevToolsActivePort");
		for (let i = 0; !existsSync(port); i++) { if (i > 300) throw new Error("Chrome didn't start"); await nap(100); }
		await nap(200);
		const at = readFileSync(port, "utf8").split("\n")[0];
		let page;
		for (let i = 0; !page; i++) {
			if (i > 100) throw new Error("no page in Chrome");
			page = (await (await fetch(`http://127.0.0.1:${at}/json/list`)).json()).find(t => t.type === "page" && t.url === address);
			if (!page) await nap(100);
		}
		this.at = at;
		await this.join(page);
	}

	// A second tab in the same browser. Only the tab in front is drawn, so only that one plays.
	async tab() {
		const t = new Browser(this.profile);
		Object.assign(t, { proc: this.proc, gone: this.gone, at: this.at });
		await t.join(await (await fetch(`http://127.0.0.1:${this.at}/json/new?${home}`, { method: "PUT" })).json());
		await t.front();
		await t.toTheStreet();
		t.saw = t.last;
		return t;
	}
	front() { return this.send("Page.bringToFront"); }

	async join(page) {
		this.ws = new WebSocket(page.webSocketDebuggerUrl);
		await new Promise((ok, no) => { this.ws.onopen = ok; this.ws.onerror = no; });
		this.ws.onmessage = m => { const d = JSON.parse(m.data); if (d.id) { this.asked.get(d.id)?.(d); this.asked.delete(d.id); }
			const p = d.params;
			if (d.method === "Runtime.consoleAPICalled") this.note(p.args.map(a => a.value ?? a.description ?? "").join(" "));
			if (d.method === "Runtime.exceptionThrown") this.note("EXCEPTION " + (p.exceptionDetails.exception?.description ?? p.exceptionDetails.text));
			if (d.method === "Log.entryAdded") this.note(`${p.entry.level}: ${p.entry.text} ${p.entry.url ?? ""}`); };
		await this.send("Runtime.enable");
		await this.send("Log.enable");
		await this.send("Emulation.setDeviceMetricsOverride", { width: W, height: H, deviceScaleFactor: 1, mobile: false });
	}

	async open() {
		const t = Date.now();
		await this.start(home);
		await this.toTheStreet();
		console.log(`  (title up after ${Math.round((Date.now() - t) / 1000)} s)`);
	}

	// Lethemoor's own title comes first; the street is the second choice on it.
	async toTheStreet() {
		this.first = await this.until(s => STREET in s.buttons, "the title", 100);
		await this.press(STREET);
		await this.until(s => s.scene === "street_title" && ("BEGIN" in s.buttons || "CONTINUE" in s.buttons), "the street's title", 100);
	}

	note(line) { this.heard.push(String(line).slice(0, 300)); if (this.heard.length > 40) this.heard.splice(20, 1); }

	// What a person would look at if it went wrong.
	async report() {
		try { console.log("  page: " + await this.js(`JSON.stringify({ready: document.readyState, visible: document.visibilityState, url: location.href,
			text: document.body.innerText.slice(0, 300), canvas: [...document.querySelectorAll('canvas')].map(c => [c.width, c.height]), shown: window.lmShown ?? null})`)); } catch (e) { console.log("  page: " + e.message); }
		for (const l of this.heard) console.log("  | " + l);
		// the picture itself, small: paste the line into a browser's address bar
		try { console.log("  data:image/jpeg;base64," + (await this.send("Page.captureScreenshot", { format: "jpeg", quality: 35, clip: { x: 0, y: 0, width: W, height: H, scale: 0.5 } })).data); } catch (e) { console.log("  no picture: " + e.message); }
	}

	send(method, params = {}) {
		return new Promise((ok, no) => {
			const id = ++this.n;
			this.asked.set(id, d => d.error ? no(new Error(`${method}: ${d.error.message}`)) : ok(d.result));
			this.ws.send(JSON.stringify({ id, method, params }));
		});
	}

	async js(code) { return (await this.send("Runtime.evaluate", { expression: code, returnByValue: true })).result.value; }
	async store(work) { return (await this.send("Runtime.evaluate", { awaitPromise: true, returnByValue: true, expression: `new Promise(function(yes, no) {
		var r = indexedDB.open('lethemoor-street'); r.onerror = no; r.onsuccess = function() { var d = r.result, t = d.transaction('walk', 'readwrite', {durability: 'strict'}), s = t.objectStore('walk');
			var q = ${work}; t.oncomplete = function() { d.close(); yes(q.result); }; t.onabort = no; }; })` })).result.value; }
	async shown() { return { scene: "", buttons: {}, ...(await this.js("window.lmShown || {}")) }; }

	async until(what, name, secs = 90) {
		const end = Date.now() + secs * 1000;
		for (;;) {
			this.last = await this.shown();
			if (what(this.last)) return this.last;
			if (Date.now() > end) throw new Error(`waited ${secs} s for ${name}; on screen: ${JSON.stringify(this.last)}`);
			await nap(15);
		}
	}

	mouse(type, x, y, down) { return this.send("Input.dispatchMouseEvent", { type, x: x * W, y: y * H, button: "left", buttons: down ? 1 : 0, clickCount: 1 }); }
	async tap(x, y) { await this.mouse("mouseMoved", x, y, false); await this.mouse("mousePressed", x, y, true); await nap(60); await this.mouse("mouseReleased", x, y, false); }
	async press(text) { const s = await this.until(s => text in s.buttons, `the ${text} button`); await this.tap(...s.buttons[text]); }
	async swipeUp() {
		await this.mouse("mousePressed", 0.4, 0.55, true);
		for (const y of [0.5, 0.45, 0.4, 0.35]) { await nap(20); await this.mouse("mouseMoved", 0.4, y, true); }
		await this.mouse("mouseReleased", 0.4, 0.35, false);
	}
	async go(where, ready, name) { await this.js(`window.lmGo = ${JSON.stringify(where)}`); return this.until(ready, name); }

	async kill() {
		process.kill(-this.proc.pid, "SIGKILL");
		await this.gone;
		this.ws.close();
		await nap(300);
	}
}

let bad = 0;
const say = (ok, what) => { console.log(`  ${ok ? "ok   " : "WRONG"} ${what}`); bad += ok ? 0 : 1; };
const settled = s => (s.scene === "street" && !!s.at) || (s.scene === "street_dawn" && (s.can_tap || Object.keys(s.buttons).length > 0));

async function reopen(b) {
	await b.kill();
	await b.open();
	if (!("CONTINUE" in b.last.buttons)) return { scene: "nothing to continue", buttons: {} };
	await b.press("CONTINUE");
	return b.until(settled, "wherever CONTINUE goes");
}

const beside = s => s.scene === "street" && s.at?.[0] === 27 && !s.busy;

// Lethemoor is still what opens, and there's a way back to it.
async function front() {
	const b = new Browser(mkdtempSync(join(tmpdir(), "street-")));
	try {
		await b.open();
		say(b.first.scene === "fp_room" && "BEGIN THE NIGHT" in b.first.buttons, `Lethemoor's own title opens first, with the street under it (${b.first.scene})`);
		await b.press("BACK");
		const s = await b.until(s => s.scene === "fp_room" && STREET in s.buttons, "Lethemoor's title again");
		say("BEGIN THE NIGHT" in s.buttons, "BACK goes back to it");
	} catch (e) { await b.report(); throw e; } finally { await b.kill().catch(() => {}); rmSync(b.profile, { recursive: true, force: true }); }
}

async function bell(night) {
	const b = new Browser(mkdtempSync(join(tmpdir(), "street-")));
	try {
		await b.open();
		await b.go(`bell${night}`, s => beside(s) && s.chapter === night, `the step before the night ${night} bell`);
		await nap(3000);                          // the opening card fades; it takes no taps
		await b.swipeUp();
		await b.until(s => s.status === "The bell.", "the bell");
		const s = await reopen(b);
		say(s.scene === "street_dawn" && s.chapter === night, `night ${night}: closed the moment it reads "The bell.", CONTINUE opens the dawn (${s.scene}, night ${s.chapter})`);
		if (night === 4) return;
		await b.kill();
		await b.open();
		await b.press("BEGIN AGAIN");
		await b.until(s => s.scene === "street", "the first night, begun again");
		await b.kill();
		await b.open();
		say(!("CONTINUE" in b.last.buttons), "begun again, closed the moment the street opens: the old walk doesn't come back");
	} catch (e) { await b.report(); throw e; } finally { await b.kill().catch(() => {}); rmSync(b.profile, { recursive: true, force: true }); }
}

// The other half: hold the save back and the game must not say it counted. This is what makes the rest mean something.
async function held() {
	const b = new Browser(mkdtempSync(join(tmpdir(), "street-")));
	try {
		await b.open();
		await b.go("bell4", s => beside(s) && s.chapter === 4, "the step before the bell");
		await nap(3000);
		await b.js("window.lmStreet.put = function(){}; 1");
		await b.swipeUp();
		await b.until(s => s.at?.[0] === 28, "the step onto the bell");
		await nap(4000);
		say((await b.shown()).status !== "The bell.", `a save that is still on its way: the bell waits (reads "${b.last.status}")`);
		const s = await reopen(b);
		say(s.scene === "street" && s.chapter === 4, `closed then, CONTINUE goes back to the street, as shown (${s.scene}, night ${s.chapter})`);
	} catch (e) { await b.report(); throw e; } finally { await b.kill().catch(() => {}); rmSync(b.profile, { recursive: true, force: true }); }
}

// A browser that refuses: the bell must not ring, the player is asked, and trying again works.
async function refused() {
	const b = new Browser(mkdtempSync(join(tmpdir(), "street-")));
	try {
		await b.open();
		await b.go("bell1", s => beside(s) && s.chapter === 1, "the step before the bell");
		await nap(3000);
		await b.js("window.lmPut = window.lmStreet.put; window.lmStreet.put = function(id){ setTimeout(function(){ window.lmStreetDone(id, 0, ''); }, 5); }; 1");
		await b.swipeUp();
		const s = await b.until(s => "TRY AGAIN" in s.buttons, "the card that says it wasn't saved");
		say(s.status !== "The bell.", `a refused save: the game asks, and the bell hasn't rung (reads "${s.status}")`);
		await b.js("window.lmStreet.put = window.lmPut; 1");
		await b.press("TRY AGAIN");
		await b.until(s => s.status === "The bell.", "the bell after trying again");
		const r = await reopen(b);
		say(r.scene === "street_dawn" && r.chapter === 1, `tried again, closed the moment it rings: CONTINUE opens the dawn (${r.scene}, night ${r.chapter})`);
	} catch (e) { await b.report(); throw e; } finally { await b.kill().catch(() => {}); rmSync(b.profile, { recursive: true, force: true }); }
}

// A record that makes no sense: a new walk, and the old record kept beside it.
async function torn() {
	const b = new Browser(mkdtempSync(join(tmpdir(), "street-")));
	try {
		await b.open();
		await b.store("s.put('not a walk at all', 'now')");
		await b.kill();
		await b.open();
		const kept = await b.store("s.get('torn')");
		say(!("CONTINUE" in b.last.buttons) && kept === "not a walk at all", `a damaged place: BEGIN, and the record is kept beside ("${kept}")`);
	} catch (e) { await b.report(); throw e; } finally { await b.kill().catch(() => {}); rmSync(b.profile, { recursive: true, force: true }); }
}

// Two real tabs. The first is a step from a bell; the second begins again. The first must not put its walk back
// over the new one. On night one, what the second saves reads just like what the first saved at the start; on
// night four there is a walk to CONTINUE, and the second gives it up.
async function tabs(night) {
	const b = new Browser(mkdtempSync(join(tmpdir(), "street-")));
	try {
		await b.open();
		await b.go(`bell${night}`, s => beside(s) && s.chapter === night, "the step before the bell");
		await nap(3000);
		const first = await b.store("s.get('now')");
		const c = await b.tab();
		await c.press(night === 1 ? "BEGIN" : "BEGIN AGAIN");
		await c.until(s => s.scene === "street" && s.chapter === 1 && s.at && !s.busy, "the first night in the second tab");
		await nap(1000);
		const second = await b.store("s.get('now')");
		if (night === 1) say(first === second, "two tabs, night 1: the second begins, and its record reads just like the first's");
		else say("CONTINUE" in c.saw.buttons && first !== second, "two tabs, night 4: the second could CONTINUE, and begins again");
		await b.front();
		await nap(1000);
		await b.swipeUp();
		const s = await b.until(s => "TRY AGAIN" in s.buttons || s.status === "The bell.", "an answer from the first tab");
		say("TRY AGAIN" in s.buttons && s.status !== "The bell.", `the first tab reaches the bell: it asks, and the bell hasn't rung (reads "${s.status}")`);
		say(await b.store("s.get('now')") === second, "and the second tab's walk is untouched");
		await c.ws.close();
		await b.kill();
		await b.open();
		say(!("CONTINUE" in b.last.buttons), "opened again: the old walk isn't back");
	} catch (e) { await b.report(); throw e; } finally { await b.kill().catch(() => {}); rmSync(b.profile, { recursive: true, force: true }); }
}

async function answers() {
	const b = new Browser(mkdtempSync(join(tmpdir(), "street-")));
	const steps = [["THE NIGHT THE LAMPS WERE LIT", "7"], ["7", "YES"], ["YES", "COPY THEM"]];
	try {
		await b.open();
		await b.go("questions", s => s.scene === "street_dawn" && s.can_tap, "the end of the last dawn");
		await b.tap(0.5, 0.3);
		for (const [answer, next] of steps) {
			await b.press(answer);
			await b.until(s => next in s.buttons, `the screen after ${answer}`);
			const s = await reopen(b);
			say(next in s.buttons && !(answer in s.buttons), `answered ${answer}, closed the moment the next screen showed: CONTINUE opens on it`);
		}
	} catch (e) { await b.report(); throw e; } finally { await b.kill().catch(() => {}); rmSync(b.profile, { recursive: true, force: true }); }
}

console.log(execFileSync(chrome, ["--version"]).toString().trim());
for (const r of renderers) {
	renderer = r;
	const b = new Browser(mkdtempSync(join(tmpdir(), "street-")));
	let gl = null;
	try {
		await b.start(`http://127.0.0.1:${server.address().port}/none`);
		gl = await b.js("(function(){ var g = document.createElement('canvas').getContext('webgl2'); if (!g) return null; var i = g.getExtension('WEBGL_debug_renderer_info'); return g.getParameter(i ? i.UNMASKED_RENDERER_WEBGL : g.RENDERER); })()");
	} catch (e) { console.log(`  ${r.join(" ")}: ${e.message}`); }
	await b.kill().catch(() => {});
	rmSync(b.profile, { recursive: true, force: true });
	console.log(`WebGL 2 with ${r.join(" ")}: ${gl ?? "none"}`);
	if (gl) break;
}
const jobs = [["the title", front], ["night 1", () => bell(1)], ["night 4", () => bell(4)], ["held save", held], ["refused save", refused], ["damaged place", torn], ["two tabs", () => tabs(1)], ["two tabs, a walk given up", () => tabs(4)], ["answers", answers]];
for (const [name, job] of jobs) {
	const t = Date.now();
	try { await job(); } catch (e) { say(false, `${name}: ${e.message}`); if (/the title/.test(e.message)) { console.log("  the game never got going, so the rest can't run"); break; } }
	console.log(`  (${name}: ${Math.round((Date.now() - t) / 1000)} s)`);
}
server.close();
console.log(bad ? `WEB CLOSE FAIL (${bad})` : "WEB CLOSE PASS");
process.exit(bad ? 1 : 0);
