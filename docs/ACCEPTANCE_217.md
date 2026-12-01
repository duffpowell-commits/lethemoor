# Build 217 candidate: acceptance evidence (Dec 1, 2026)

PR #85, draft. Base: PR #84 exact head `cd0a371a16bd6112f7fd663c764d9d773d8f3bd8` (harbor readability, kept as is).
Live is still build 216 (`ab65ef5`). **No merge or publication until acceptance**: an outside first-night playtest on
the exact PR head, fresh-eyes review passes, CI is green. The last outside rating of build 216 (7.5/10, provisional) was from code
inspection, not a completed playthrough.

## What changed on top of #84 (look/UI only)

| Ask | Change | Where |
|---|---|---|
| Exact build on the title | `BUILD <run> · <sha>` from CI's `res://build.txt`, 14 pt, dim, bottom of the title; `DEV BUILD` locally. Bug reports already carried the raw stamp. | `scripts/build_info.gd` (pure, tested), `fp_view._show_title` |
| REPORT A BUG off the title stack | Title button → quiet italic "Report a bug" text link, 200×48 touch target. Pause menu keeps REPORT A BUG unchanged. | `fp_view._show_title` |
| Letter gleam at NORMAL | Small warm additive glint on the page's nail. Shows only on an unread letter on a tile in the lantern's light (LIT) with the lantern not hooded: 0.85 strength at NORMAL, 0.35 at BRIGHT (the page is lit then), slow soft pulse. Off when read. Fog stays the rule: a never-seen tile 3 away at NORMAL stays dark, so no gleam there. Collection unchanged (still BRIGHT + standing on it). | `fp_view` `letter_gleams`, `_gleam_level` |
| POUR/SPARK timing | **Demonstrated defect, fixed.** Night 0, first-timer pilot, hints on: picking up the boathook on turn 5 shows POUR OIL, but the OIL SLICK note waited for a thrall in the light or the first pour, so 3 oil could go blind ([before](renders/accept_before_fix_slick_note_after_pour.png): the note only after pouring). Now the note is also due while the hook is in hand, so it follows THE BOATHOOK note on the same turn. Test `test_pour_explained_when_hook_shows_it`, seen failing first. Not fixed (not demonstrated): a Stalker sighting also shows POUR; the note then waits for a thrall, per the earlier "THRALLS before OIL SLICK" decision. | `scripts/lessons.gd` |

Not changed: simulation (`scripts/sim/`), progression/record, save format, signing key, URLs, updater, approved art and audio, maps. No second ward, no new gameplay.

## Regression

- `tools/test.sh`: **94 passed, 0 failed** (92 before + build tag + POUR note).
- Matched-seed parity, 500 nights, identical to the published baseline:
  newcomer `BOT_GENTLE=1 first_timer_bot -- 200`: 81 won / 106 died / 13 lost, 0 deaths by turn 20;
  expert `balance_bot -- 300`: 148 won / 152 died / 0 stuck, 20.6 avg oil at the bell, no horror met 7%, 0 deaths by turn 20.
- Full real-input capture at 1080×1920 (`fp_room.tscn --capture`): 39 PASS lines, 0 FAIL, last line `ART PASS`
  (TITLE, MENU, REPORT, PAD, ROTATE, BELL, LETTER/PAGES, KILL3D, DEATH, VERDICT, STALKER, SLICK, HOOK, HARBOR, TOWER, VIEWMODEL, PHANTOM...).
  Its incidental `fp_*` re-renders were not committed.
- Known, unchanged: "N resources still in use at exit" teardown lines (OGG/mixer, see `ATMOSPHERE_VERIFICATION.md`).

## Rendered UI (Godot 4.7.2 Compatibility, Xvfb + Mesa llvmpipe, real input events)

`tools/acceptance_capture.tscn` (`LM_PERF_QUALITY=HIGH|LOW`, `--resolution WxH`, `-- --capture`). Every row passed all ACCEPT checks:
title stamp on screen, link ≥44 px and overlapping nothing, link opens the report sheet, pause has REPORT A BUG,
OIL SLICK note on the same turn POUR first shows, POUR costs 3, SPARK appears after a pour with its label, POUR/SPARK on screen and apart,
gleam hidden hooded / shown at NORMAL / gone once read.

| Size | Title | Pause | POUR appears | OIL SLICK note | After POUR | After SPARK | Letter hooded / normal / bright |
|---|---|---|---|---|---|---|---|
| 540×960 HIGH | [title](renders/accept_high_540x960_title.png) · [link → report](renders/accept_high_540x960_title_report.png) | [pause](renders/accept_high_540x960_pause.png) | [pour](renders/accept_high_540x960_pour_appears.png) | [note](renders/accept_high_540x960_slick_card.png) | [pour](renders/accept_high_540x960_after_pour.png) | [spark](renders/accept_high_540x960_after_spark.png) | [h](renders/accept_high_540x960_letter_hooded.png) / [n](renders/accept_high_540x960_letter_normal.png) / [b](renders/accept_high_540x960_letter_bright.png) |
| 360×640 LOW | [title](renders/accept_low_360x640_title.png) · [link → report](renders/accept_low_360x640_title_report.png) | [pause](renders/accept_low_360x640_pause.png) | [pour](renders/accept_low_360x640_pour_appears.png) | [note](renders/accept_low_360x640_slick_card.png) | [pour](renders/accept_low_360x640_after_pour.png) | [spark](renders/accept_low_360x640_after_spark.png) | [h](renders/accept_low_360x640_letter_hooded.png) / [n](renders/accept_low_360x640_letter_normal.png) / [b](renders/accept_low_360x640_letter_bright.png) |
| 960×540 HIGH | [title](renders/accept_high_960x540_title.png) · [link → report](renders/accept_high_960x540_title_report.png) | [pause](renders/accept_high_960x540_pause.png) | [pour](renders/accept_high_960x540_pour_appears.png) | [note](renders/accept_high_960x540_slick_card.png) | [pour](renders/accept_high_960x540_after_pour.png) | [spark](renders/accept_high_960x540_after_spark.png) | [h](renders/accept_high_960x540_letter_hooded.png) / [n](renders/accept_high_960x540_letter_normal.png) / [b](renders/accept_high_960x540_letter_bright.png) |

#84 harbor readability gallery, re-rendered on this candidate (all 27, which `HARBOR_READABILITY_PREVIEW.md` links;
only 9 were committed on #84): `tools/harbor_readability_capture.tscn` at the same three sizes, all three landmarks captured each run.
Visual review: boat/door/pots silhouettes, lantern warm centre, oil bands and exact count all as #84 described; nothing regressed.
Caveat kept from #84: at 360×640 the lantern captions are small; the move pad still covers the bottom of the lantern.

Readability notes from this pass: at 360×640 the title stamp is small but legible (14 pt × 0.67); the "Report a bug" link is clearly a link, not a fourth button.

## Web: first touch, taps, save (local export of the committed code)

`tools/web_touch_check.mjs <url> <chromium|webkit> <outdir> <WxH>` with Playwright 1.63 (Chromium 1243; WebKit 26.6 build 2359), `hasTouch`, real touchscreen taps only. Exported locally with Godot 4.7.2 web templates (threads off, the CI preset).

| Engine | Size | Engine up | First touch = BEGIN | GOT IT tap | 3 WAIT taps move oil | Save in IndexedDB | Reload: no repeat note | Page errors |
|---|---|---|---|---|---|---|---|---|
| Chromium | 390×844 | WebGL 2 | PASS | PASS | 3/3 | PASS | PASS | 0 |
| Chromium | 540×960 | WebGL 2 | PASS | PASS | 3/3 | PASS | PASS | 0 |
| WebKit | 390×844 | WebGL 2 | PASS | PASS | 3/3 | PASS | PASS | 0 |
| WebKit | 540×960 | WebGL 2 | PASS | PASS | 3/3 | PASS | PASS | 0 |

Screenshots (390×844): Chromium [title](renders/web217/chromium_390x844_1_title.png), [first touch](renders/web217/chromium_390x844_2_after_first_touch.png), [after WAITs](renders/web217/chromium_390x844_4_wait3.png), [reload](renders/web217/chromium_390x844_7_begin_again.png);
WebKit [title](renders/web217/webkit_390x844_1_title.png), [first touch](renders/web217/webkit_390x844_2_after_first_touch.png), [after WAITs](renders/web217/webkit_390x844_4_wait3.png), [reload](renders/web217/webkit_390x844_7_begin_again.png).
No first-touch defect found: the first tap on the page begins the night in both engines.

## What this does NOT prove

Desktop WebKit on Linux is not iPhone Safari; llvmpipe is not a phone GPU. No physical Android/iPhone run, FPS, audio mix
or human enjoyment is claimed. An outside first-night playtest on the exact head is the acceptance step still owed.
CI on the exact head (tests, full capture, fixed-key signed APK + web export) is linked from the PR.

## Outside first-night playtest (CI #222, desktop Chromium with a mouse): 5/10, partial night

Posted on PR #85. It didn't get through the night: lost in the start corridors (oil 75 → 24, no letter, boathook or bell), so the
POUR/SPARK fix and the letter gleam went unverified in play. Mood, cards, move buttons and the pause toggles worked; the stamp and link were present.
- **Acted on in #85 (Duff's pick):** a dark outline on the title stamp and "Report a bug" (they sat on bright cobbles). The "stamp clipped"
  report didn't reproduce: on CI #222's own artifact the stamp is fully on screen at 1920×1072, 1366×657 and 390×664.
- **Deferred to a separate PR after #85 (Duff's pick):** a readable way out of the start (a lit opening / floor mark / a hint after blocked
  steps), staggered opening Field Notes (four in ~15 s), a bigger or tap-to-expand chart, HUD contrast/size (OIL/DREAD, sublabels, blocked-move
  line), rename to "Lethemoor" (`project.godot` `config/name`, the web title), text-size and volume settings, the mouse wheel in the Field Guide,
  and a cost warning on turning. To check on a phone: a first click/tap without a hover sometimes didn't register on that desktop box (the
  Chromium/WebKit touch runs above registered every first tap).
