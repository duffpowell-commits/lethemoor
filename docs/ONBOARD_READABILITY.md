# Onboarding readability pass (Dec 1, lane C, PR #86)

Draft, stacked on #85 (`829ce0b`). Not merged, not released. Source list: Blitzo's exact-head replay of #85
(PR #85 comment 7313718147: 5.5/10, lost in the start corridors).

## What changed (UI/HUD only)
1. **Chart** (`25d929c`): north up by default; remembered floor bright cream on darkened paper; stone is solid
   dark ink; three amber dots on any edge you haven't seen past (could be a way on, could be stone; fog truth,
   nothing revealed); first-night chalk arrows copied onto the chart once seen; bigger player arrow.
2. **Field Notes** (`868fc51`): a calm note waits 3 turns after the last is put away, danger notes
   (`CARD_URGENT`) still come at once; darker sheet, 21 px body with line spacing, brass rule, taller GOT IT;
   a tap beside a note flashes GOT IT and shows "Tap GOT IT to go on." The first note says turning burns oil.
3. **Tap targets / contrast** (`0f0d454`): HOOK/POUR/SPARK 132x64 -> 160x78, brass rim, light 18 px lettering;
   build stamp light 15 px with heavier outline; title record line, Report a bug and footer in warm light text.

4. **Lead's phone-size pass** (commit 5): note body 24 px near-white (was 20 grey), heading 31, GOT IT 22 px;
   a tap beside a note (or on its words) lights GOT IT amber-rimmed and swells it twice, plus "TAP GOT IT TO GO ON";
   `flicker` joins the danger notes; chart zoomed closer (MAP_CELL 12 -> 15) with bigger, brighter unexplored-edge
   dots; status strip 21 px near-white; lantern captions 11 -> 13 px on slightly wider plates (WAIT 86 wide).

5. **Blitzo 6017d14 findings** (commit 6): GOT IT sits at one fixed spot above the bottom panel on every note;
   while a chalk mark is in your light a HUD line says what it means ("CHALK SAYS: TURN RIGHT", same info as the
   floor chalk, fog-true); a legend under the chart ("••• UNEXPLORED  ↑ CHALK"); tap the chart to enlarge it (x1.75),
   tap again to shrink; chart chalk arrows bigger and only within 3 tiles; hint line upright 22 px and shorter;
   DREAD 17 px; move-buttons lantern captions back to 13 px (TILES was clipped); GOT IT pulse tween owned by the button.
   Not done (out of scope, Duff's call): resuming a night after a reload. No build saves a night in progress.

Not changed: `scripts/sim/`, rooms, geometry, mechanics, assets, `project.godot` (name/package), `user://` path,
signing. Settings: one Duff-authorized, one-time, reversible migration (scripts/settings_migrate.gd) flips a stored
turning chart to north up and adds a [meta] marker; nothing else in the file changes.

## Upgrade note (Dec 2: one-time settings migration, Duff authorized)
An old build always wrote `map_north_up=false` once a note was seen, so every upgrading player (and any web tester
whose browser ever ran an old build, e.g. Blitzo's 6d7394e play) kept the turning chart. `scripts/settings_migrate.gd`
now runs once per settings file on load: it flips a stored `false` to `true`, keeps the old value in
`[meta] map_north_up_before_v1`, and writes `[meta] settings_migration=1`. Nothing else in the file changes (records,
unlocks, hints seen, audio, graphics, pad). Files written by this build carry the marker, so TURNS WITH YOU chosen
after the update sticks. `SettingsMigrate.undo()` restores the file exactly. Tests:
`test_settings_migration_*` (seen failing with the flip or the marker removed). Real-game check: a planted old cfg
(2 nights, bell, best B, hints seen, muted) launched on head flips only the chart key and adds `[meta]`; a second
launch changes nothing. Capture `NORTHUP PASS` checks the chart stays north up through a turn (seen failing with the
default set to false). The mid-night save is untouched.

## Evidence
- `tools/test.sh` 94/94 on every commit. Local full `--capture`: commit 1 and the review-fix commit, `ART PASS` with zero FAIL lines (fresh-eyes caught `HOOK GLOW FAIL` on 7d4f924: the check still expected the old hook ink; fixed). Note: `build.yml`'s `! grep FAIL` line never fails the step under `bash -e`; flagged for a separate rule-locked PR.
- Before/after, same night (`LM_NIGHT=1234`), same inputs, real Godot 4.7.2 Compatibility, 540x960 viewport:
  `docs/renders/onboard/` (sheet: `onboard_sheet.png`).
- Note pacing (night 1234, fresh save, steps forward): before, notes on turns 2, 3 and 5; after, turn 3 then none by turn 5.
- Old save -> Continue: a save written by the `829ce0b` build (2 nights, bell rung, best B, DEEPER + keep1, one note
  seen) loads on the new build: title shows BELLS RUNG 1 · BEST B and DEEPER; record, seen notes and map setting
  intact; a step costs oil as before (`continue_oldsave_title.png`).
- Web (Chromium + WebKit, 390x844 touch): see PR #86 comments.

Not measured: enjoyment, physical-phone FPS, Safari on a real iPhone.
