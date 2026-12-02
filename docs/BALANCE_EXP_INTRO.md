# Intro-night balance experiment (Dec 2, 2026): turning oil and warning window

**Status: experiment only. Nothing here changes the game.** `scripts/sim/` is untouched; variants are generated
copies of `night.gd` under `tools/balance_exp/gen/` (tools/ never ships). Adopting a variant is Duff's call.

## What was compared
Both levers apply only on introductory nights (gentle = nights 1-3, half-eased = nights 4-6). World ticks stay on
turns (a turn in place still moves thralls, the bride, dread, prints, fire and the bell). Illegal wall steps stay free.
The bride's light mechanic, art, audio, world, progression, saves, signing and package id are untouched.

| variant | change |
|---|---|
| base | current rules (control; results identical to `scripts/sim/night.gd`, same fingerprint) |
| turnoil | turning in place burns no oil on intro nights |
| warn | the thrall crouch (lunge tell) lasts 2 turns instead of 1 on intro nights |
| both | turnoil + warn |

Pilots on identical seeds: **newcomer** (`tools/eyes/first_timer.gd`, sees only the screen; 200 nights, seeds 1-200)
and **expert** (`tools/balance_bot.gd`'s whole-map policy; 300 nights, seeds 1-300). Night types: gentle, half,
normal, deeper. Reproduce: `tools/balance_exp/sweep.sh` then `python3 tools/balance_exp/report.py` (~9 min, 4 cores).

## Headline
| first nights (gentle) | win % | newly won / newly lost vs base (same seeds) | died with no oil | stalled | oil at bell | D grades |
|---|---|---|---|---|---|---|
| newcomer base | 40.5 | - | 49 | 13 | 34.8 | 19 |
| newcomer **turnoil** | **47.5** | **15 / 1** (z 3.5) | **18** | 7 | 51.1 | 3 |
| newcomer warn | 37.5 | 10 / 16 | 64 | 24 | 35.2 | 18 |
| newcomer both | 46.5 | 23 / 11 | 31 | 10 | 51.3 | 3 |
| expert base | 61.3 | - | 36 | 0 | 32.4 | 55 |
| expert turnoil | 61.7 | 13 / 12 | 26 | 0 | 42.5 | 37 |
| expert warn | 64.7 | 26 / 16 | 66 | 0 | 30.4 | 67 |
| expert both | 62.7 | 26 / 22 | 65 | 0 | 40.5 | 48 |

Nights 4-6 (half): newcomer turnoil 29.5 -> 35.5 % (12 newly won, **0** newly lost); warn 25.5 % (3 / 11).
**Later nights and Deeper Night: every variant is identical to base for both pilots (same fingerprint), so no
regression there.** No variant moves deaths before turn 20 (0 everywhere).

## Read
- **turnoil** is a near-pure gain for newcomers: 15 seeds rescued, 1 lost on first nights; 12 and 0 on nights 4-6.
  It cuts running-dry deaths by ~60 % and bride deaths 13 -> 9 (newcomer), 29 -> 16 (expert), the death Blitzo hit.
  Expert win rate is flat (61.3 -> 61.7): it helps players who look around, not the optimal route.
  Cost: grades inflate (newcomer first-night S 33 -> 63 of 200) because grade is oil left. If that matters, the fix
  is a grade tweak, not dropping the lever.
- **warn backfires.** A 2-turn crouch parks thralls longer: lunges almost vanish for the expert (1.05 -> 0.02 a
  night) but nights drag (median death turn 48 -> 71), the bride wakes and bride deaths double (29 -> 59). Newcomers
  stall more (13 -> 24 out of time) and win less. It brings back the build-160 standoff.
- **both** is weaker than turnoil alone for newcomers on every measure but stalls, and inherits warn's bride deaths.
- Most newcomer deaths are a thrall they could not see (76 of 106 on first nights, `thrall_unseen`), not the lunge.
  A warning lever aimed at the unseen grab would be the next experiment; it was not built here (scope).

## Preferred variant for Duff's approval: **turnoil** (turning in place costs no oil on nights 1-6)
Not applied. If Duff approves, it is a `scripts/sim/night.gd` change in its own PR (the patch is the `turnoil`
block in `tools/balance_exp/make_variants.py`), with a sim test, the field note that says "turning burns oil" updated
for intro nights, and a fresh newcomer + expert run.

## Full grid
See `tools/balance_exp/results_2026-12-02.jsonl` (all 40 cells) and `paired_2026-12-02.jsonl` (per-seed W/D/S).
| nights | pilot | variant | win % | death % | stalled | deaths<=t20 | median death turn | died dry | death kinds | oil at bell (mean/p25) | grades S/A/B/C/D | horrors/night | lunges/night | grabs torn free | turns in place/night | same as base |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| gentle | newcomer | live | 40.5 | 53.0 | 13 | 0 | 66 | 49 | bride 13, thrall_seen 17, thrall_unseen 76 | 34.8/19 | 33/6/17/6/19 | 6.64 | 2.72 | 270 | 26.4 | yes |
| gentle | newcomer | base | 40.5 | 53.0 | 13 | 0 | 66 | 49 | bride 13, thrall_seen 17, thrall_unseen 76 | 34.8/19 | 33/6/17/6/19 | 6.64 | 2.72 | 270 | 26.4 | yes |
| gentle | newcomer | turnoil | 47.5 | 49.0 | 7 | 0 | 66 | 18 | bride 9, thrall_seen 22, thrall_unseen 67 | 51.1/36 | 63/7/15/7/3 | 7.31 | 2.98 | 270 | 23.7 | no |
| gentle | newcomer | warn | 37.5 | 50.5 | 24 | 0 | 77 | 64 | bride 13, thrall_seen 10, thrall_unseen 78 | 35.2/18 | 29/6/19/3/18 | 7.38 | 1.76 | 266 | 29.5 | no |
| gentle | newcomer | both | 46.5 | 48.5 | 10 | 0 | 78 | 31 | bride 11, thrall_seen 15, thrall_unseen 71 | 51.3/34 | 59/12/15/4/3 | 8.16 | 2.04 | 267 | 24.6 | no |
| gentle | expert | live | 61.3 | 38.7 | 0 | 0 | 48 | 36 | bride 29, thrall_seen 46, thrall_unseen 41 | 32.4/12 | 66/17/39/7/55 | 5.55 | 1.05 | 259 | 12.9 | yes |
| gentle | expert | base | 61.3 | 38.7 | 0 | 0 | 48 | 36 | bride 29, thrall_seen 46, thrall_unseen 41 | 32.4/12 | 66/17/39/7/55 | 5.55 | 1.05 | 259 | 12.9 | yes |
| gentle | expert | turnoil | 61.7 | 38.3 | 0 | 0 | 48 | 26 | bride 16, thrall_seen 52, thrall_unseen 47 | 42.5/23 | 95/11/33/9/37 | 6.00 | 1.09 | 263 | 13.1 | no |
| gentle | expert | warn | 64.7 | 35.3 | 0 | 0 | 71 | 66 | bride 59, thrall_seen 24, thrall_unseen 23 | 30.4/9 | 64/17/39/7/67 | 9.12 | 0.02 | 191 | 12.6 | no |
| gentle | expert | both | 62.7 | 37.3 | 0 | 0 | 73 | 65 | bride 59, thrall_seen 25, thrall_unseen 28 | 40.5/17 | 92/11/33/4/48 | 9.84 | 0.03 | 195 | 12.6 | no |
| half | newcomer | live | 29.5 | 66.5 | 8 | 0 | 65 | 83 | bride 22, thrall_seen 14, thrall_unseen 97 | 28.9/17 | 18/6/11/8/16 | 7.24 | 2.90 | 308 | 24.3 | yes |
| half | newcomer | base | 29.5 | 66.5 | 8 | 0 | 65 | 83 | bride 22, thrall_seen 14, thrall_unseen 97 | 28.9/17 | 18/6/11/8/16 | 7.24 | 2.90 | 308 | 24.3 | yes |
| half | newcomer | turnoil | 35.5 | 60.5 | 8 | 0 | 65 | 30 | bride 6, thrall_seen 19, thrall_unseen 96 | 47.2/36 | 50/4/12/1/4 | 8.12 | 3.23 | 309 | 23.6 | no |
| half | newcomer | warn | 25.5 | 66.5 | 16 | 0 | 67 | 91 | bride 23, thrall_seen 11, thrall_unseen 99 | 27.6/16 | 13/4/10/8/16 | 7.54 | 2.01 | 305 | 26.4 | no |
| half | newcomer | both | 32.0 | 62.5 | 11 | 0 | 73 | 48 | bride 14, thrall_seen 19, thrall_unseen 92 | 44.9/30 | 38/7/13/4/2 | 8.39 | 2.25 | 312 | 25.1 | no |
| half | expert | live | 58.3 | 41.7 | 0 | 0 | 45 | 49 | bride 28, thrall_seen 49, thrall_unseen 48 | 23.3/5 | 37/14/35/15/74 | 6.33 | 1.29 | 303 | 13.0 | yes |
| half | expert | base | 58.3 | 41.7 | 0 | 0 | 45 | 49 | bride 28, thrall_seen 49, thrall_unseen 48 | 23.3/5 | 37/14/35/15/74 | 6.33 | 1.29 | 303 | 13.0 | yes |
| half | expert | turnoil | 57.0 | 43.0 | 0 | 0 | 45 | 30 | bride 18, thrall_seen 62, thrall_unseen 49 | 32.2/11 | 70/10/29/11/51 | 6.69 | 1.35 | 316 | 13.0 | no |
| half | expert | warn | 59.7 | 40.3 | 0 | 0 | 60 | 75 | bride 54, thrall_seen 26, thrall_unseen 41 | 22.9/3 | 37/13/37/15/77 | 8.98 | 0.10 | 247 | 12.3 | no |
| half | expert | both | 63.7 | 36.3 | 0 | 0 | 53 | 55 | bride 43, thrall_seen 32, thrall_unseen 34 | 29.3/7 | 70/10/27/10/74 | 9.71 | 0.12 | 260 | 12.7 | no |
| normal | newcomer | live | 11.0 | 87.5 | 3 | 0 | 69 | 91 | bride 40, thrall_seen 23, thrall_unseen 112 | 23.2/9 | 3/1/6/4/8 | 5.67 | 2.17 | 171 | 24.8 | yes |
| normal | newcomer | base | 11.0 | 87.5 | 3 | 0 | 69 | 91 | bride 40, thrall_seen 23, thrall_unseen 112 | 23.2/9 | 3/1/6/4/8 | 5.67 | 2.17 | 171 | 24.8 | yes |
| normal | newcomer | turnoil | 11.0 | 87.5 | 3 | 0 | 69 | 91 | bride 40, thrall_seen 23, thrall_unseen 112 | 23.2/9 | 3/1/6/4/8 | 5.67 | 2.17 | 171 | 24.8 | yes |
| normal | newcomer | warn | 11.0 | 87.5 | 3 | 0 | 69 | 91 | bride 40, thrall_seen 23, thrall_unseen 112 | 23.2/9 | 3/1/6/4/8 | 5.67 | 2.17 | 171 | 24.8 | yes |
| normal | newcomer | both | 11.0 | 87.5 | 3 | 0 | 69 | 91 | bride 40, thrall_seen 23, thrall_unseen 112 | 23.2/9 | 3/1/6/4/8 | 5.67 | 2.17 | 171 | 24.8 | yes |
| normal | expert | live | 49.3 | 50.7 | 0 | 0 | 43 | 45 | bride 28, thrall_seen 39, thrall_unseen 85 | 20.6/6 | 23/11/32/15/67 | 5.63 | 1.22 | 171 | 12.1 | yes |
| normal | expert | base | 49.3 | 50.7 | 0 | 0 | 43 | 45 | bride 28, thrall_seen 39, thrall_unseen 85 | 20.6/6 | 23/11/32/15/67 | 5.63 | 1.22 | 171 | 12.1 | yes |
| normal | expert | turnoil | 49.3 | 50.7 | 0 | 0 | 43 | 45 | bride 28, thrall_seen 39, thrall_unseen 85 | 20.6/6 | 23/11/32/15/67 | 5.63 | 1.22 | 171 | 12.1 | yes |
| normal | expert | warn | 49.3 | 50.7 | 0 | 0 | 43 | 45 | bride 28, thrall_seen 39, thrall_unseen 85 | 20.6/6 | 23/11/32/15/67 | 5.63 | 1.22 | 171 | 12.1 | yes |
| normal | expert | both | 49.3 | 50.7 | 0 | 0 | 43 | 45 | bride 28, thrall_seen 39, thrall_unseen 85 | 20.6/6 | 23/11/32/15/67 | 5.63 | 1.22 | 171 | 12.1 | yes |
| deeper | newcomer | live | 4.5 | 93.5 | 4 | 0 | 61 | 146 | bride 50, thrall_seen 12, thrall_unseen 125 | 11.4/4 | 0/0/2/1/6 | 4.42 | 1.74 | 164 | 23.8 | yes |
| deeper | newcomer | base | 4.5 | 93.5 | 4 | 0 | 61 | 146 | bride 50, thrall_seen 12, thrall_unseen 125 | 11.4/4 | 0/0/2/1/6 | 4.42 | 1.74 | 164 | 23.8 | yes |
| deeper | newcomer | turnoil | 4.5 | 93.5 | 4 | 0 | 61 | 146 | bride 50, thrall_seen 12, thrall_unseen 125 | 11.4/4 | 0/0/2/1/6 | 4.42 | 1.74 | 164 | 23.8 | yes |
| deeper | newcomer | warn | 4.5 | 93.5 | 4 | 0 | 61 | 146 | bride 50, thrall_seen 12, thrall_unseen 125 | 11.4/4 | 0/0/2/1/6 | 4.42 | 1.74 | 164 | 23.8 | yes |
| deeper | newcomer | both | 4.5 | 93.5 | 4 | 0 | 61 | 146 | bride 50, thrall_seen 12, thrall_unseen 125 | 11.4/4 | 0/0/2/1/6 | 4.42 | 1.74 | 164 | 23.8 | yes |
| deeper | expert | live | 43.7 | 56.3 | 0 | 0 | 48 | 93 | bride 59, thrall_seen 28, thrall_unseen 82 | 8.2/0 | 1/2/10/7/111 | 5.14 | 1.13 | 181 | 11.9 | yes |
| deeper | expert | base | 43.7 | 56.3 | 0 | 0 | 48 | 93 | bride 59, thrall_seen 28, thrall_unseen 82 | 8.2/0 | 1/2/10/7/111 | 5.14 | 1.13 | 181 | 11.9 | yes |
| deeper | expert | turnoil | 43.7 | 56.3 | 0 | 0 | 48 | 93 | bride 59, thrall_seen 28, thrall_unseen 82 | 8.2/0 | 1/2/10/7/111 | 5.14 | 1.13 | 181 | 11.9 | yes |
| deeper | expert | warn | 43.7 | 56.3 | 0 | 0 | 48 | 93 | bride 59, thrall_seen 28, thrall_unseen 82 | 8.2/0 | 1/2/10/7/111 | 5.14 | 1.13 | 181 | 11.9 | yes |
| deeper | expert | both | 43.7 | 56.3 | 0 | 0 | 48 | 93 | bride 59, thrall_seen 28, thrall_unseen 82 | 8.2/0 | 1/2/10/7/111 | 5.14 | 1.13 | 181 | 11.9 | yes |
