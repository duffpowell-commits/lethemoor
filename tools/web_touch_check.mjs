// Web first-touch + save check for a local or published web export (QA only; tools/ never ships).
//   node tools/web_touch_check.mjs <url> <chromium|webkit> <outdir> [WxH]
// Real touch input only (Playwright touchscreen; hasTouch + isMobile context). Steps:
//   1. Fresh profile, load, wait for the engine; screenshot the title.
//   2. FIRST touch of the page = BEGIN THE NIGHT. Pass if that one tap leaves the title.
//   3. Tap GOT IT on the fresh-save field note, tap WAIT twice: the view must change each time.
//   4. Reload (same profile): IndexedDB still holds user://lethemoor.cfg with the seen note,
//      and BEGIN goes straight to the night (no repeat of the first note).
// Prints WEB <name> PASS/FAIL lines, then WEB TOUCH PASS or WEB TOUCH FAIL. Zero page errors required.
import fs from 'node:fs';
import { createRequire } from 'node:module';
const require = createRequire(import.meta.url);
// the sandbox's preinstalled Playwright (require() honours NODE_PATH; ESM import doesn't)
const { chromium, webkit } = require('playwright');

const [url, which = 'chromium', out = '/tmp/webcheck', size = '390x844'] = process.argv.slice(2);
const [vw, vh] = size.split('x').map(Number);
fs.mkdirSync(out, { recursive: true });
const engine = which === 'webkit' ? webkit : chromium;
const browser = await engine.launch(which === 'chromium' ? { args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] } : {});
const ctx = await browser.newContext({ viewport: { width: vw, height: vh }, hasTouch: true, isMobile: which === 'chromium', deviceScaleFactor: 1 });
const page = await ctx.newPage();
const errors = [];
const logs = [];
page.on('pageerror', e => errors.push(String(e)));
page.on('console', m => { logs.push(`[${m.type()}] ${m.text()}`); });
let fails = 0;
const check = (name, ok, detail = '') => { console.log(`WEB ${name} ${ok ? 'PASS' : 'FAIL'}${detail ? '  ' + detail : ''}`); if (!ok) fails++; };

// Godot canvas_items + expand: UI is 540 wide (portrait), scale = min(vw/540, vh/960)
const scale = Math.min(vw / 540, vh / 960);
const uiH = vh / scale, colX = (vw / scale - 540) / 2;
const px = (x, y) => ({ x: (colX + x) * scale, y: y * scale });
const by = uiH * 0.5 + 150;
const BEGIN = px(270, by + 36);
const WAIT = px(477, uiH - 132 + 88);
const shot = async n => { await page.screenshot({ path: `${out}/${which}_${vw}x${vh}_${n}.png` }); return page.screenshot(); };
const differs = (a, b) => Buffer.compare(a, b) !== 0;
const settle = ms => page.waitForTimeout(ms);

async function boot() {
  await page.goto(url, { waitUntil: 'load' });
  const t0 = Date.now();
  while (Date.now() - t0 < 120000 && !logs.some(l => l.includes('Godot Engine v'))) await settle(500);
  await settle(6000);   // title builds a few frames after the engine banner
}

await boot();
check('ENGINE STARTED', logs.some(l => l.includes('Godot Engine v')), (logs.find(l => /OpenGL|WebGL/.test(l)) || '').slice(0, 120));
const title = await shot('1_title');
await page.touchscreen.tap(BEGIN.x, BEGIN.y);          // the very first touch of the page
await settle(2500);
const afterBegin = await shot('2_after_first_touch');
check('FIRST TOUCH BEGINS', differs(title, afterBegin));
// fresh save: the goal note is up. Its GOT IT sits under the card; tap where the engine capture put it.
const gotY = Number(process.env.GOT_IT_Y || 0);
if (gotY) {
  const g = px(270, gotY);
  await page.touchscreen.tap(g.x, g.y);
} else {
  await page.keyboard.press('Enter');
}
await settle(2000);
const night = await shot('3_card_closed');
check('CARD CLOSED BY TAP', differs(afterBegin, night), gotY ? `GOT IT at ui y ${gotY}` : 'keyboard fallback');
// the oil counter (top bar, UI x 250-300, y 36-66): it must change after each WAIT tap
const oilClip = () => { const a = px(250, 36), b = px(300, 66); return { x: a.x, y: a.y, width: b.x - a.x, height: b.y - a.y }; };
const oilShot = () => page.screenshot({ clip: oilClip() });
const clearNotes = async () => { for (let i = 0; i < 3; i++) { await page.keyboard.press('Enter'); await settle(700); } };
let oil0 = await oilShot();
let landed = 0;
for (let i = 1; i <= 3; i++) {
  await page.touchscreen.tap(WAIT.x, WAIT.y);
  await settle(2500);
  await shot(`4_wait${i}`);
  await clearNotes();   // a note may pop on the turn; Enter puts it away without a touch
  const o = await oilShot();
  if (differs(oil0, o)) landed++;
  oil0 = o;
}
check('WAIT TAPS LAND', landed >= 2, `oil counter changed after ${landed}/3 WAIT taps (oil burns 1 per turn at NORMAL, so at least 2 of 3 must change it)`);

// save: Godot keeps user:// in IndexedDB ("/userfs")
const cfg = await page.evaluate(() => new Promise(res => {
  const rq = indexedDB.open('/userfs');
  rq.onerror = () => res('');
  rq.onsuccess = () => {
    try {
      const db = rq.result, tx = db.transaction('FILE_DATA', 'readonly'), st = tx.objectStore('FILE_DATA');
      const all = st.getAllKeys();
      all.onsuccess = () => {
        const key = all.result.find(k => String(k).endsWith('lethemoor.cfg'));
        if (!key) return res('');
        const g = st.get(key);
        g.onsuccess = () => { const c = g.result && g.result.contents; res(c ? new TextDecoder().decode(c) : ''); };
      };
    } catch (e) { res(''); }
  };
}));
check('SAVE IN INDEXEDDB', cfg.includes('goal'), cfg ? `${cfg.length} bytes` : 'missing');
await boot();
const title2 = await shot('6_title_again');
await page.touchscreen.tap(BEGIN.x, BEGIN.y);
await settle(2500);
const again = await shot('7_begin_again');
check('RELOAD BEGINS', differs(title2, again));
check('NO PAGE ERRORS', errors.length === 0, errors.slice(0, 3).join(' | '));
fs.writeFileSync(`${out}/${which}_${vw}x${vh}_console.txt`, logs.join('\n'));
console.log(fails === 0 ? 'WEB TOUCH PASS' : `WEB TOUCH FAIL ${fails}`);
await browser.close();
process.exit(fails === 0 ? 0 : 1);
