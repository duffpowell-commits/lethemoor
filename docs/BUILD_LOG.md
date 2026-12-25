# BUILD LOG: pick up the build here

Plain handoff for any coding AI (Claude, Grok, Codex...) or person. Duff, Nov 26: "Continue but keep
logs for another ai to build where you stop." Updated as the work goes, not only at the end.
The newest entry is at the top. Rules and commands: `CLAUDE.md` (it applies to every agent).
Details of each system: `docs/HANDOFF_LOG.md`. Short state: `STATUS.md`.

## Studio mascot (Duff, Nov 26)
- **The three-eyed fox is in every game as a rare cameo, not a pal**: a small event
  that matters but never ruins a run. Duff OKs the fox art on a card before it's built. Rule + this game's idea: `docs/MASCOT.md`.

## Right now (2026-11-27; atmosphere merged as `ab65ef5`)
- **Live:** build 216, code commit `ab65ef5` (#80). Public `version.json` confirmed `{"code":216,"sha":"ab65ef5"}`; live web HTML references `lethemoor-ab65ef5` assets. APK: https://github.com/duffpowell-commits/lethemoor/releases/download/dev/lethemoor.apk ; web: https://duffpowell-commits.github.io/lethemoor/ . Main [build #216](https://github.com/duffpowell-commits/lethemoor/actions/runs/46040084387) completed test and export/publication successfully, using fixed signing key. Published Chromium WebGL 2.0 mobile-emulated smoke passed (real touch, 75→73 oil, zero page errors; actual PNGs in verification gallery).
- **Stack integrated in order:** #76 `64e27fd214f4bf6c8f3855bd238bb70f82484dc5`, #77 `a5befeb48348bc6087b1bf5d8652c633b6d8b7b3`, #78 `ff0bd05d880834f238d40837d16a3f0b310ae9ce`, #79 `e31f818f66dc49b683ef3358c86807ffca176899`. Each passed build, rule-lock, gitleaks and exact-head fresh-eyes; #79 also required independently inspected actual crate renders.
- **Merged atmosphere:** #80 `ab65ef570a709fd97ff80fa8b9d1304bd2ff6acf`; final reviewed head `00cb67786ef024025a456f52b1b808b1d746d1bd`. CI build #215 [run 46038899848](https://github.com/duffpowell-commits/lethemoor/actions/runs/46038899848), 92/92 tests, full actual input ART PASS, fixed-key signed APK + web export, APK update validation, gitleaks/rule-lock/fresh-eyes green. Exact-head local repeated 500-night benchmark unchanged and real HIGH/LOW staged captures pass, including audio priority and ringing-toll restart suppression.
- **Evidence:** `docs/ATMOSPHERE_VERIFICATION.md` (actual PNGs, before/after, warning reproduction and mitigation, automated versus human evidence). No changes to the fixed signing key, approved 3D assets, simulation rules or paid content. Audio cue yields to the Bride's silence and essential audio; reflection is hidden immediately when hooded/unlit.
- **Old open PRs:** #31 (out of date) and #36 (superseded) remain untouched. #74 is the approved design reference; not a code dependency.
- **Human enjoyment:** build 183 historical blind first-timer 5/10; build 196 6.4/10; build 199 review cancelled. No new human enjoyment score or replay intent has been measured; Duff does not need to personally playtest. Nov 28 viability gate (median 6+/10 + voluntary replay) is separate; no parked full-game systems until that evidence exists.

## The gap pass (done, PR #68, build 199): what a first-timer still hit at 6.4
Tick each line when it's built, tested and in the branch.
- [x] **A scare every night.** Rule in `scripts/sim/night.gd`: `_beat()`; if no horror has come into
      your light by `BEAT_TURN` (20), the nearest standing thrall turns up 6-9 walking tiles away on a
      dark tile and comes for you (event `scent`). Built, test `test_every_night_gets_a_scare`. Status line
      and sound for `scent` done. Bot cost: newcomer first nights 41% -> 34% won; being tuned.
- [x] **No S for an empty night.** `Night.met`, `grade()` caps at `UNMET_CAP` ("B") if nothing came
      into your light; `capped()`. Built and tested. End card says why ("Nothing came into your light tonight...").
- [x] **A hook early on first nights.** 36 of 200 newcomer first nights never got the boathook.
      `Night._hook_near_start()`: when gentle, the nearest hook moves 3-6 steps from the start, on
      the shortest road to the bell when it can (a side room was still missed).
- [x] **Death tip only suggests the hook if you hold one** (`scripts/lessons.gd` `death()`).
- [x] **THRALLS card before OIL SLICK** (`lessons.gd`: make "slick" trigger on kind "thrall" only).
- [x] **No cliff after night 3.** `Record.easing(rec)` 2 for nights 1-3, 1 for nights 4-6
      (`Night.half`: `HALF_OIL` 8 more oil, chalk, two escapes, normal bride), 0 after.
      Newcomer bot nights 4-6: 11% -> 29% won.
- [x] **Show oil spills**: red "-10 SPILLED" under the oil bar on torn_free / panic (`_show_spill`).
- [x] **A real bell**: `Harbor.bell()` is now the iron yoke plus a child "Body" (lathe-turned
      bronze, `BELL_PROFILE`, hanger + clapper). `fp_view._swing_bell()` swings it 1.7 s before the card.
- [x] **Downed thralls slump** (`fp_view.gd` `_drive_rig`): while `stun > 0` it still plays idle.
- [x] **Status line stops repeating**: `AMBIENT` lines turn over every 4 turns at normal flame;
      on a toll, `_toll_line()` says which way (ahead / behind / left / right of where you face).
- [x] **End card on first nights** says "FIRST NIGHT 1 OF 3" (`_night_tag()`, `night_no`).
- [x] Docs: `CLAUDE.md` Where things stand, `docs/HANDOFF_LOG.md`, `STATUS.md`, this file.
- [x] Gate: tests, capture ART PASS, CI green, fresh-eyes review PASS on the head, merge (#68).
      (Blind first-timer review cancelled by Duff for this round.)

## How to build, test and review (cloud sandbox)
1. Godot 4.8-stable Linux at `/usr/local/bin/godot`; fresh clone: `godot --headless --path . --import`.
2. `git config core.hooksPath .githooks` once per clone. `git fetch` before starting and pushing.
3. Tests: `tools/test.sh` (must print `TESTS PASS`; it records the tree the push guard checks).
   Commit, then push in a separate command.
4. Capture (~10 min): `xvfb-run -a -s "-screen 0 1080x1920x24" godot --path . --rendering-driver opengl3
   --resolution 1080x1920 res://scenes/fp_room.tscn -- --capture`, last line `ART PASS`. It rewrites
   `docs/renders/*.png`; keep only the renders your change is about.
5. Bots: newcomer `BOT_GENTLE=1 godot --headless --path . --script tools/first_timer_bot.gd -- 200`
   (first nights; drop BOT_GENTLE for later nights); expert `tools/balance_bot.gd -- 300`.
6. Blind first-timer review: a fresh reviewer that hasn't seen the code plays 2-3 nights through Eyes
   (`docs/EYES.md`, pilot `tools/eyes/first_timer.gd`) and reads only the screenshots.
   **Reset the save first, including `hints/seen`**, or no field notes appear and teaching isn't tested.
7. PR: draft, fresh-eyes review comment `FRESH-EYES REVIEW: PASS <full sha>` on the head
   (`docs/FRESH_EYES.md`), combined status success, then squash-merge. Live when
   `version.json` shows the merge sha.

## Gotchas
- `tools/test.sh` doesn't load `scripts/fp_view.gd`: a type error there only shows in the capture or
  `godot --headless --path . --check-only --script scripts/fp_view.gd`.
- `UI.unlit()` strips a button's plate style: restore `_plate_style()` instead on item buttons.
- Rules live in `scripts/sim/` and are tested; the view only draws. The newcomer bot may only use what a
  player sees on screen.
- Rule files (CLAUDE.md rules/guards sections, `.claude/`, `.githooks/`...) are locked: a PR touching
  them is marked RULE CHANGE and says why. (Duff retired the `duff-ok` label on Dec 23, 2026.) The "Where things stand" section is free.
- Lethemoor keeps its own signing key. Never make or change a key.

## Log (newest first)
- 2026-12-24: the approved lantern launcher icon from #83 (three PNGs, the one-colour version Android tints, one export line). Name, package id, version and signing unchanged.
- 2026-12-24: #88 (Dec 2 phone notes) merged on top of #94's head `b472e82`. Clashes settled: the title keeps both ways to play plus #88's bug link, build stamp and tap guard (FIELD GUIDE / HINTS / DEEPER share one row); the street takes the shared `can_read` / `read_letter`, the new hook, the north-up chart and the settings marker, and keeps its own oil rule. One Night's thralls take the street's softened head and cold haze (`_soften_head`, `_add_haze`, now in `fp_view.gd`): without them the black head vanished against a black street and they read as headless (`docs/renders/feedback247/thralls_dec24.jpg`, top = main, bottom = this). Rules files are byte for byte #88's. Tests: `test_street_and_the_december_rules`.
- 2026-12-02: physical Android feedback pass on build 247 (#86 head `cf6145d`, Duff's S26 Ultra), branch `claude/lethemoor-feedback-pass-qq5n4r` (AI-nexus T-025). Gameplay: turning burns no oil, two 12-oil caches in dead ends off the road, lantern cap 100, hook 6 hits / 4-turn knockdown / second hit fells a thrall for good (bride only knocked back), READ LETTER button (free), grades re-fit S 46 / A 40 / B 32 / C 26. Visual: quay planks textured + normal maps, slab normal/roughness maps, matched leather gloves + wool sleeves + iron hook, thrall preview (stretched, drowned grey, void head). Sweep (newcomer 200 / expert 300 seeds, 4 night types, parity cell identical to 247): normal newcomer 11% -> 28%, expert 49% -> 56%. 112 tests. Write-up, full grid, deviations and Duff's phone checklist: `docs/FEEDBACK_PASS_247.md`. Thrall look awaits Duff's OK.
- 2026-12-01: outside first-night playtest of PR #85 (CI #222, desktop Chromium with a mouse): 5/10, partial night, lost at the start. #85 adds only a title stamp/link outline; the rest is deferred to a separate PR after #85 (list in `docs/ACCEPTANCE_217.md`).
- 2026-12-01: build 217 candidate, PR #85 (draft) on #84's exact head `cd0a371`. Title build stamp (`scripts/build_info.gd`), quiet title bug link, letter nail gleam at NORMAL (`fp_view` `letter_gleams`), OIL SLICK note due with the hook in hand (`lessons.gd`; was: POUR shown from turn 5 unexplained). 94 tests, 500-night parity identical, full ART PASS, rendered checks at 540×960/360×640/960×540 (`tools/acceptance_capture.tscn`), web first-touch/save on Chromium + WebKit (`tools/web_touch_check.mjs`). `docs/ACCEPTANCE_217.md`. Next: outside first-night playtest on the exact head, fresh-eyes, then Duff decides on merge.
- 2026-11-27: #80 is merged and build 216 is live. Exact-head review/build #215, main publication #216, repeated 500-night benchmark and real staged/full/browser screenshots recorded in `ATMOSPHERE_VERIFICATION.md`; separate human enjoyment decision remains unmeasured.
- 2026-11-27: stack #76–79 merged in dependency order; final #74 atmosphere completion built on `e31f818`. Real captures and low graphics, 92 tests, benchmark and OGG/dummy material investigations are in `docs/ATMOSPHERE_VERIFICATION.md`. Independent reviews found and prompted fixes for reflection fog visibility, the Bride silence, stationary hunting shuffles and active priority audio tails. PR #80 merged as `ab65ef5` after final 92-test CI #215 and independent fresh-eyes review.
- 2026-11-27: `feat/harbor-remembers` adds one rare, seeded top-crate shift per night after the player has seen a pot landmark, then moved >=7 tiles away and >=8 turns elapsed, outside the view cone and light. Same fixture and map; no simulation changes. Capture seed zero unchanged. 88/88 tests, parse pass on prototype; headless scene startup exited 0 with existing dummy material warning. Real rendered return visit remains unverified.
- 2026-11-27: atmosphere prototype `feat/seeded-atmosphere-dawn`: seed-select wet-floor material distribution and a short unsettling success verdict line. Seed 0 retains capture baseline; cosmetic only, no simulation change, no new assets. 87/87 tests, fp_view parse pass. Actual rendered validation pending. An explicit audio stop/clear experiment did not resolve dummy-driver OGG cleanup warnings; reverted it. Wall coping still awaits suitable painted texture. PRs #76/77 merged after green CI and independent reviews.
- 2026-11-27: pacing follow-up `fix/scent-retry-pacing`: `_beat` now records delivery only after a valid safe spawn exists and retries later if none exists. Regression test blocks every candidate then clears them. 86/86 tests; 200 newcomer and 300 expert outcomes identical to QA branch (81 and 148 wins, zero early deaths, zero expert stuck). The alternative occupied-path restriction reduced wins to 79/140 and left no-encounter rate at 7%, so discarded. Retry fix is correctness, not proven pacing improvement. Verbose headless exit identified three playing OGG streams (amb_moor, flame_loop, night_start); investigate ordinary rendered shutdown before changing audio. Real capture still pending.
- 2026-11-27: QA reliability branch `fix/qa-stuck-hud`: expert bot seeds 235/255 oscillated after running out of oil; both now finish (102/121 turns) by resuming routing instead of trying to freeze the Bride without light. Illegal non-turn actions also fall back to waiting; incomplete runs log seed and state. HUD top bar uses anchor offset instead of size setter; startup anchor warning gone. Tests 85/85, newcomer 81/200 wins (unchanged), expert 148/300 wins, 152 deaths, zero stuck (was 144/154/2). Simulation rules unchanged. Dummy renderer material/cleanup warnings remain; real capture blocked by unavailable display. Horror pacing unchanged; next inspect scent events vs actual sightings, then approved atmosphere pass. No human playtest required from owner.
- 2026-11-26 19:50 UTC: handoff refresh (no code). Main is `48a526d`, live build 199. Noted the two old open PRs; STATUS engine line fixed to 4.7.2.
- 2026-11-26 13:50 UTC: PR #68 (gap pass) merged as e17a537. Every gap item ticked; no blind review
  (Duff cancelled it). Next for any AI: wait for Duff (game paused, Rush has the focus).
- 2026-11-26 13:40 UTC: Duff paused, then "build all of the fixes, cancel the reviews". Built: hook on
  the bell road, slump, spill label, lathe bell + swing, rotating status, toll direction, scent line +
  sound, first-night label, grade-cap note. Tests 83 pass. Next: tune the first-night win rate back
  (beat dropped it 41% -> 34%), easing nights 4-6 (22%), then capture, PR, merge.
- 2026-11-26 13:10 UTC: gap pass started. Built the scare-every-night rule and the grade cap (tests
  pass, 83). Next: early hook on first nights, then easing over nights 4-6.
- 2026-11-26 12:57 UTC: PR #66 (8.5 pass) merged, build 196 live. First-timer review 6.4.
- 2026-11-26 06:00-07:00 UTC: review fixes A-D merged (#62 tear free, #63 red rim mark, #64 HOOK IT!,
  #65 lighter gloves).
