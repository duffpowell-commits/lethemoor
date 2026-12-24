# Physical Android feedback pass on build 247 (Dec 2, 2026)

Baseline: PR #86 head `cf6145d` (build 247), played by Duff on a Galaxy S26 Ultra. Branch
`claude/lethemoor-feedback-pass-qq5n4r`. Not merged, not published: review first.

## What the phone test found, and what changed

| Finding (phone) | Change | Where |
|---|---|---|
| Oil felt short | Turning your head costs a turn but **no oil**. Two **12-oil caches** hide in dead ends off the road to the bell (dealt nights only; seeded). Lantern holds **100** max. Lantern mode costs unchanged. | `scripts/sim/night.gd` `TURN_BURNS`, `CACHES`, `CACHE_OIL`, `OIL_CAP` |
| Hook never finished a thrall; recovering thralls cornered you | Hook holds **6** hits (was 3). First hit: knocked down for **4** turns (it ticks once on the hit turn, so it can't touch you through your next **3** actions; was 2). **Second hit on the same thrall fells it for good** (its body stays slumped, no longer blocks or hunts). The bride is only ever knocked back. Downed thralls can still be shoved past. | `night.gd` `HOOK_WEAR`, `HOOK_STUN`, `HOOK_FELL`; view `felled` |
| Parchment seen, letters stayed 0/3 | Investigated, see below. New **READ LETTER** button on an unread letter's tile: free (no turn, no oil, nothing moves). | `night.gd` `can_read()` / `read_letter()`, `fp_view.gd` `read_letter()` |
| Grades | Thresholds re-fitted for the extra oil: **S 46 / A 40 / B 32 / C 26** (was 35/29/23/18), so the yardstick bot's grade shares on normal nights match build 247. | `night.gd` `GRADES`, `lessons.gd` |
| Floors flat and unrealistic | The quay decking was a flat brown colour: now weathered wet planks with a normal map. The approved stone slabs keep their painting and gain a normal map made from it plus a roughness map (damp joints shine, dry tops matte). Walls and layout untouched. | `tools/gen_floor_maps.py`, `fp_view.gd` `_tile_mat` |
| Hands didn't match | Both gloves share one worn-leather material (matte, stitched, normal-mapped; the vinyl shine is gone), both arms get the same wool coat sleeve, the hook head is pitted rusty iron and its pole the quay's wet wood. Lantern untouched. | `tools/gen_hand_maps.py`, `scripts/hands.gd` |
| Thralls not frightening | Same rigs, clips and lore. Stretched (16% taller, 16% narrower), drowned grey and wet (the orange skin tone is gone), and the head is an unlit black void that turns with the head snap: faceless, a hole where the face should be. One call (`RigHorror.dread`), fully reversible. **Preview for Duff's OK, not a final redesign.** | `scripts/rig_horror.gd`, `scripts/veil_follow.gd` |

Not changed: walls, map, lantern, bride, save format, `user://` path, settings keys, signing.
Directional footsteps, drag and the breath at your neck already play positionally (`scripts/audio.gd`
`at()`, `breath_behind`); no change this pass.

## Letters: what was actually wrong
- The visible parchment **is** a real letter (nailed to the wall beside its tile), not decoration.
- It is collected by **standing on that tile** with the lantern on **BRIGHT**. Tapping the page does
  nothing (there was never a tap interaction); standing on it at NORMAL only said "Too dim to read.
  Burn brighter." and the page stayed unread once you walked on. Nothing told you BRIGHT reads it.
- So: not a counter bug, an unclear interaction. Fix: on an unread letter's tile (flame lit) a
  **READ LETTER** button shows in the item column and the line says "Tap READ LETTER: it costs no
  turn." Reading takes no turn and no oil, so nothing advances while the page is up. BRIGHT still
  reads on arrival. Counter = `letters_read` (tested), rereading = MENU › LETTERS READ TONIGHT
  (unchanged; letters are per night, not saved, as before).

## Balance evidence (deterministic, same seeds for every variant)
Harness: `tools/balance_fb/` (runner adapted from the survival-options experiment on branch
`ccr-3faa18d0-ltca1g`, which tested extra flasks / bottles / cleaver and recommended nothing; this
pass doesn't touch that branch). Pilots: newcomer = `tools/eyes/first_timer.gd` (sees only the
screen), expert = `tools/balance_bot.gd`'s policy. Seeds 1-200 newcomer, 1-300 expert, all four night
types. `old` (the new code with every lever set back) matches build 247 in **every cell** (fingerprint parity).
Re-run: `tools/balance_fb/sweep.sh` then `python3 tools/balance_fb/report.py <out>`. Raw: `tools/balance_fb/results_2026-12-02.jsonl`.

| nights | pilot | won % 247 → now | paired won/lost | died with a dry lantern | oil at bell mean (p25) | taken by a thrall you'd already hooked | thralls felled | caches found |
|---|---|---|---|---|---|---|---|---|
| gentle | newcomer | 40.5 → **60.0** | 49/10 | 49 → 10 | 34.8 (19) → 53.9 (40) | 46 → 17 | 53 | 38 of 400 |
| gentle | expert | 61.3 → **66.0** | 24/10 | 36 → 22 | 32.4 (12) → 42.2 (22) | 6 → 0 | 16 | 3 of 600 |
| half | newcomer | 29.5 → **52.0** | 48/3 | 83 → 19 | 28.9 (17) → 44.9 (33) | 52 → 23 | 62 | 43 of 400 |
| half | expert | 58.3 → **61.0** | 18/10 | 49 → 27 | 23.3 (5) → 32.9 (13) | 7 → 2 | 19 | 3 of 600 |
| normal | newcomer | 11.0 → **28.0** | 34/0 | 91 → 34 | 23.2 (9) → 39.3 (25) | 57 → 40 | 31 | 60 of 400 |
| normal | expert | 49.3 → **55.7** | 26/7 | 45 → 21 | 20.6 (6) → 29.2 (11) | 8 → 2 | 19 | 3 of 600 |
| deeper | newcomer | 4.5 → **18.5** | 28/0 | 146 → 71 | 11.4 (4) → 19.0 (12) | 56 → 34 | 29 | 57 of 400 |
| deeper | expert | 43.7 → **50.7** | 32/11 | 93 → 57 | 8.2 (0) → 13.5 (0) | 6 → 1 | 22 | 3 of 600 |

Reading it:
- **Fighting back works without making it an action game.** Deaths to a thrall you had already hooked
  (Duff's "recovering enemies cornered me") drop by roughly half for newcomers and to ~0 for the expert.
  Unseen grabs are still the main killer (the hook only helps against what you can see).
- **Oil stops being the thing that kills newcomers** (dry-lantern deaths 91 → 34 on normal nights) but
  still matters: expert p25 oil at the bell is 11 on normal nights, 0 on Deeper.
- **Caches are a modest, opt-in reward:** the newcomer pilot finds 10-15%, the road-walking expert ~0.5%.
  Alone they change little (see `caches` below); with free turning they pay for looking around.
- Normal-night newcomers win 28% (was 11%), experts 56% (was 49%): harder than first nights, still dangerous.

### Deviations from the proposed settings (and why)
- **Start oil not raised to 75.** Duff's death had 13 oil left (it was a thrall, not the oil), and
  `start75` mostly inflated oil at the bell (+12 to +14, S share up) for ~+1-5 points of wins.
  Free turning + caches did the oil job. Easy to flip later (`START_OIL`, `DEEP_OIL`).
- **Knockdown 4 turns, not 3.** With 3 the thing can grab you after your 3rd action (seen in
  `test_knockdown_gives_three_safe_actions` failing at 3). 4 meets "at least three player actions".
  The `stun3` variant scored a hair better for newcomers (within noise) because fewer get up before
  a second hit: noted, not chosen.
- **Capacity 100**, above every start (75 on first nights) so no night is clipped at the start.

### Full grid (every variant)
`turnfree` / `hook` / `caches` = that lever alone; `live` = this branch; `stun3` = 3-turn knockdown; `start75` = live + start 75.
"taken by a thrall you'd hooked" reads 0 for `base` because build 247 didn't record hits; `old` has the real count (in the table above).

| nights | pilot | variant | win % | death % | stalled | died dry | thrall unseen/seen, bride | oil at bell mean/p25 | grades S/A/B/C/D | hook hits | felled | taken by a thrall you'd hooked | caches found | turns in place | paired won/lost vs base |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| gentle | newcomer | base | 40.5 | 53.0 | 13 | 49 | 76/17, 13 | 34.8/19 | 33/6/17/6/19 | 243 | 0 | 0 | 0 | 5270 | 0/0 |
| gentle | newcomer | turnfree | 47.5 | 49.0 | 7 | 18 | 67/22, 9 | 51.1/36 | 46/10/18/11/10 | 256 | 0 | 48 | 0 | 4734 | 15/1 |
| gentle | newcomer | hook | 52.5 | 41.0 | 13 | 44 | 58/6, 18 | 36.7/21 | 28/12/19/12/34 | 175 | 50 | 15 | 0 | 5528 | 31/7 |
| gentle | newcomer | caches | 38.0 | 55.5 | 13 | 44 | 82/16, 13 | 35.0/18 | 18/7/15/5/31 | 239 | 0 | 48 | 34 | 5375 | 1/6 |
| gentle | newcomer | stun3 | 59.0 | 36.5 | 9 | 18 | 52/5, 16 | 54.3/36 | 67/10/16/13/12 | 217 | 79 | 14 | 36 | 5444 | 46/9 |
| gentle | newcomer | live | 60.0 | 34.5 | 11 | 10 | 56/4, 9 | 53.9/40 | 66/17/19/10/8 | 184 | 53 | 17 | 38 | 5743 | 49/10 |
| gentle | newcomer | start75 | 61.5 | 35.5 | 6 | 10 | 56/5, 10 | 65.7/54 | 95/8/14/0/6 | 185 | 54 | 17 | 39 | 5580 | 51/9 |
| gentle | expert | base | 61.3 | 38.7 | 0 | 36 | 41/46, 29 | 32.4/12 | 66/17/39/7/55 | 51 | 0 | 0 | 0 | 3861 | 0/0 |
| gentle | expert | turnfree | 61.7 | 38.3 | 0 | 26 | 47/52, 16 | 42.5/23 | 70/18/40/8/49 | 56 | 0 | 7 | 0 | 3930 | 13/12 |
| gentle | expert | hook | 64.0 | 36.0 | 0 | 34 | 37/42, 29 | 32.9/13 | 42/14/51/19/66 | 46 | 14 | 0 | 0 | 3908 | 8/0 |
| gentle | expert | caches | 61.3 | 38.7 | 0 | 36 | 41/46, 29 | 32.4/12 | 40/12/49/18/65 | 51 | 0 | 6 | 3 | 3861 | 0/0 |
| gentle | expert | stun3 | 65.3 | 34.7 | 0 | 24 | 45/45, 14 | 42.7/23 | 76/22/39/9/50 | 51 | 17 | 0 | 3 | 3974 | 22/10 |
| gentle | expert | live | 66.0 | 34.0 | 0 | 22 | 45/45, 12 | 42.2/22 | 76/20/40/10/52 | 50 | 16 | 0 | 3 | 3989 | 24/10 |
| gentle | expert | start75 | 65.3 | 34.7 | 0 | 11 | 45/50, 9 | 55.1/35 | 109/7/40/3/37 | 50 | 16 | 0 | 3 | 4003 | 24/12 |
| half | newcomer | base | 29.5 | 66.5 | 8 | 83 | 97/14, 22 | 28.9/17 | 18/6/11/8/16 | 286 | 0 | 0 | 0 | 4859 | 0/0 |
| half | newcomer | turnfree | 35.5 | 60.5 | 8 | 30 | 96/19, 6 | 47.2/36 | 34/6/17/9/5 | 305 | 0 | 51 | 0 | 4729 | 12/0 |
| half | newcomer | hook | 36.0 | 54.5 | 19 | 72 | 74/4, 31 | 28.8/16 | 7/4/20/8/33 | 210 | 58 | 27 | 0 | 6317 | 18/5 |
| half | newcomer | caches | 31.5 | 63.5 | 10 | 71 | 94/14, 19 | 28.8/17 | 5/4/18/7/29 | 287 | 0 | 50 | 39 | 4999 | 7/3 |
| half | newcomer | stun3 | 55.0 | 41.5 | 7 | 22 | 63/11, 9 | 45.6/34 | 49/11/24/9/17 | 261 | 89 | 23 | 42 | 5523 | 52/1 |
| half | newcomer | live | 52.0 | 45.0 | 6 | 19 | 72/7, 11 | 44.9/33 | 41/15/24/9/15 | 223 | 62 | 23 | 43 | 5577 | 48/3 |
| half | newcomer | start75 | 55.5 | 42.5 | 4 | 10 | 70/8, 7 | 56.9/45 | 75/8/11/4/13 | 225 | 63 | 24 | 43 | 5383 | 55/3 |
| half | expert | base | 58.3 | 41.7 | 0 | 49 | 48/49, 28 | 23.3/5 | 37/14/35/15/74 | 64 | 0 | 0 | 0 | 3906 | 0/0 |
| half | expert | turnfree | 57.0 | 43.0 | 0 | 30 | 49/62, 18 | 32.2/11 | 39/15/38/12/67 | 70 | 0 | 9 | 0 | 3913 | 10/14 |
| half | expert | hook | 60.7 | 39.3 | 0 | 45 | 44/46, 28 | 24.1/6 | 22/11/31/18/100 | 51 | 17 | 1 | 0 | 3948 | 8/1 |
| half | expert | caches | 58.3 | 41.7 | 0 | 49 | 48/49, 28 | 23.3/5 | 19/9/30/18/99 | 64 | 0 | 7 | 3 | 3906 | 0/0 |
| half | expert | stun3 | 61.0 | 39.0 | 0 | 27 | 48/54, 15 | 32.8/13 | 45/14/39/14/71 | 56 | 19 | 2 | 3 | 3979 | 18/10 |
| half | expert | live | 61.0 | 39.0 | 0 | 27 | 48/54, 15 | 32.9/13 | 45/15/39/13/71 | 55 | 19 | 2 | 3 | 3985 | 18/10 |
| half | expert | start75 | 59.7 | 40.3 | 0 | 16 | 49/63, 9 | 45.9/26 | 85/7/34/11/42 | 61 | 21 | 1 | 3 | 4002 | 20/16 |
| normal | newcomer | base | 11.0 | 87.5 | 3 | 91 | 112/23, 40 | 23.2/9 | 3/1/6/4/8 | 213 | 0 | 0 | 0 | 4963 | 0/0 |
| normal | newcomer | turnfree | 19.0 | 79.0 | 4 | 40 | 113/34, 11 | 36.8/27 | 8/6/7/8/9 | 236 | 0 | 63 | 0 | 4666 | 17/1 |
| normal | newcomer | hook | 14.0 | 85.0 | 2 | 97 | 107/12, 51 | 23.9/9 | 3/0/7/3/15 | 140 | 26 | 38 | 0 | 5138 | 6/0 |
| normal | newcomer | caches | 14.0 | 85.0 | 2 | 82 | 113/21, 36 | 24.8/9 | 3/0/6/4/15 | 206 | 0 | 54 | 50 | 4807 | 6/0 |
| normal | newcomer | stun3 | 30.5 | 66.5 | 6 | 33 | 101/17, 15 | 39.4/23 | 19/8/9/9/16 | 185 | 58 | 33 | 61 | 5471 | 39/0 |
| normal | newcomer | live | 28.0 | 70.5 | 3 | 34 | 112/13, 16 | 39.3/25 | 17/7/10/8/14 | 159 | 31 | 40 | 60 | 5114 | 34/0 |
| normal | newcomer | start75 | 29.5 | 68.5 | 4 | 20 | 114/14, 9 | 51.8/38 | 30/8/11/3/7 | 164 | 34 | 39 | 60 | 5531 | 37/0 |
| normal | expert | base | 49.3 | 50.7 | 0 | 45 | 85/39, 28 | 20.6/6 | 23/11/32/15/67 | 62 | 0 | 0 | 0 | 3618 | 0/0 |
| normal | expert | turnfree | 51.3 | 48.7 | 0 | 23 | 90/45, 11 | 29.0/12 | 22/13/36/19/64 | 68 | 0 | 11 | 0 | 3728 | 14/8 |
| normal | expert | hook | 52.7 | 47.3 | 0 | 43 | 80/35, 27 | 21.2/6 | 9/13/20/18/98 | 49 | 17 | 2 | 0 | 3658 | 11/1 |
| normal | expert | caches | 49.3 | 50.7 | 0 | 45 | 85/39, 28 | 20.6/6 | 8/11/18/16/95 | 62 | 0 | 8 | 3 | 3618 | 0/0 |
| normal | expert | stun3 | 55.3 | 44.7 | 0 | 21 | 84/40, 10 | 29.3/12 | 26/14/36/20/70 | 56 | 19 | 3 | 3 | 3788 | 25/7 |
| normal | expert | live | 55.7 | 44.3 | 0 | 21 | 83/40, 10 | 29.2/11 | 26/14/37/20/70 | 55 | 19 | 2 | 3 | 3797 | 26/7 |
| normal | expert | start75 | 55.0 | 45.0 | 0 | 15 | 87/44, 4 | 41.2/22 | 64/14/33/10/44 | 55 | 19 | 2 | 3 | 3841 | 29/12 |
| deeper | newcomer | base | 4.5 | 93.5 | 4 | 146 | 125/12, 50 | 11.4/4 | 0/0/2/1/6 | 194 | 0 | 0 | 0 | 4762 | 0/0 |
| deeper | newcomer | turnfree | 14.5 | 83.5 | 4 | 83 | 116/22, 29 | 17.1/10 | 0/1/3/2/23 | 219 | 0 | 58 | 0 | 4761 | 20/0 |
| deeper | newcomer | hook | 5.0 | 92.5 | 5 | 150 | 121/5, 59 | 10.4/1 | 0/0/0/1/9 | 113 | 17 | 38 | 0 | 5190 | 1/0 |
| deeper | newcomer | caches | 6.0 | 92.5 | 3 | 136 | 124/12, 49 | 10.3/3 | 0/0/0/1/11 | 183 | 0 | 53 | 45 | 4782 | 3/0 |
| deeper | newcomer | stun3 | 20.5 | 77.5 | 4 | 76 | 103/10, 42 | 19.2/12 | 1/0/5/5/30 | 170 | 54 | 32 | 57 | 5448 | 32/0 |
| deeper | newcomer | live | 18.5 | 79.5 | 4 | 71 | 110/9, 40 | 19.0/12 | 1/0/3/6/27 | 144 | 29 | 34 | 57 | 5316 | 28/0 |
| deeper | newcomer | start75 | 26.0 | 72.0 | 4 | 41 | 114/10, 20 | 27.3/15 | 3/4/13/8/24 | 157 | 32 | 39 | 61 | 5323 | 43/0 |
| deeper | expert | base | 43.7 | 56.3 | 0 | 93 | 82/28, 59 | 8.2/0 | 1/2/10/7/111 | 57 | 0 | 0 | 0 | 3577 | 0/0 |
| deeper | expert | turnfree | 47.0 | 53.0 | 0 | 63 | 85/36, 38 | 13.2/0 | 1/2/13/10/115 | 64 | 0 | 6 | 0 | 3686 | 22/12 |
| deeper | expert | hook | 46.7 | 53.3 | 0 | 85 | 78/26, 56 | 8.5/0 | 0/1/2/6/131 | 44 | 15 | 1 | 0 | 3598 | 10/1 |
| deeper | expert | caches | 43.7 | 56.3 | 0 | 93 | 82/28, 59 | 8.2/0 | 0/0/2/6/123 | 57 | 0 | 6 | 3 | 3577 | 0/0 |
| deeper | expert | stun3 | 50.7 | 49.3 | 0 | 57 | 79/33, 36 | 13.4/0 | 2/2/14/12/122 | 60 | 24 | 1 | 3 | 3696 | 32/11 |
| deeper | expert | live | 50.7 | 49.3 | 0 | 57 | 79/33, 36 | 13.5/0 | 2/2/14/12/122 | 57 | 22 | 1 | 3 | 3706 | 32/11 |
| deeper | expert | start75 | 50.7 | 49.3 | 0 | 25 | 87/48, 13 | 23.0/5 | 16/8/31/14/83 | 63 | 23 | 1 | 3 | 3790 | 41/20 |

## Fresh-eyes review fixes (review of `6c4484c`)
- **Blocker fixed:** oil caches were on the chart but not on the stones: the 3D flask props were built from
  `room.oil_flasks`, which the caches aren't in. Now built from `game.flasks_left`. `tools/cache_view_check.gd`
  (night 5): FAIL on `6c4484c`, PASS after.
- Deeper Night caches hold 10 (`DEEP_CACHE`; a Deeper flask is 8). Deeper re-run: newcomer 18.5% won (same),
  expert 50.7% (same), oil at the bell 18.5 / 13.5 (rows `live_deepcache10` in the results file).
- "Too dim" line no longer says "tap READ LETTER" when the lantern is hooded or dry (the button is hidden then).
- New floor/hand textures import with mipmaps (they shimmered at distance without).
- Felling counts any second hit on the same thrall, down or up (comment fixed to match; Duff's "second successful strike").
- Test fix: the felled-body walk-over check now walks onto the body's real tile.
- **Open for Duff (design, not changed):** turning is now a free way to pass a turn, and a lit turn still lowers
  dread by 2, while WAIT burns oil. So turning in place is strictly better than WAIT. Options: make WAIT free
  too, or leave it (stalling still lets the bride and the bell's clock run).

## Tests
- `tools/test.sh`: **112 passed, 0 failed** (103 on `cf6145d`; 2 updated for the new rules, 9 new).
- New tests seen failing on the old values (`TURN_BURNS true, CACHES 0, HOOK 3/2/no fell, old grades`):
  turning, felling, knockdown, caches, grades (6 test functions failed), and READ with the button stubbed out.
- Capture (`--capture`, 1080x1920, opengl3): `ART PASS`, new `READ` check (real tap on READ LETTER,
  no turn, no oil, page up).
- Before/after shots (same night, same tiles): `docs/renders/feedback247/before_*.jpg` vs `after_*.jpg` (side by side: `compare.jpg`)
  (start/quay floor, corridor floor, hands with hook, thrall, crouch, first hit, second hit).
  Made by `tools/feedback_capture.tscn`.

## Physical Android acceptance checklist (Duff, S26 Ultra, on the PR's APK)
1. Starts, old save continues (title shows your bells/best), north-up chart kept.
2. Turn on the spot several times: OIL number doesn't move; a step still costs 1 (NORMAL).
3. Find a dead end off the road: a flask there gives a big drink ("Oil, tucked away..."). Oil never shows above 100.
4. Hook a thrall once: it slumps; walk into it: you shove past. Count three moves: it doesn't grab you.
5. Hook the same one again: it folds and stays down; you can walk over it.
6. HOOK shows 6 hits on pickup.
7. Stand on a letter's tile at NORMAL: READ LETTER shows; tap it: page opens, turn and oil unchanged; LETTERS 1/3.
8. Quay planks at the start look like wood; stone floors have relief; both gloves match; hook is dark iron.
9. Thralls: taller, thinner, grey, no face. Scarier or sillier? (Your call: one line to revert.)
10. Ring the bell: grade card shows S 46+ / A 40+ ..., ONE MORE NIGHT loads, no black screen.
11. Die: death card, ONE MORE NIGHT, no black screen. Walking/turning still smooth.
