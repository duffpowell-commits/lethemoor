# Survival options: results (Dec 2, 2026)

Proposal and the 12 acceptance criteria, committed before any variant code: `docs/SURVIVAL_OPTIONS_PROPOSAL.md`
(2c0ac2a). Data: `tools/balance_exp/items_2026-12-02.jsonl`. Re-score: `python3 tools/balance_exp/accept.py
tools/balance_exp/items_2026-12-02.jsonl turnoil oil10 oil15 oil10early bottles cleaver`. Seeds 1-200 newcomer /
1-300 expert, the same for every variant; `base` matches live `night.gd` in every cell (criterion 12).

**Verdict: no item passes. Nothing is recommended for implementation as designed. Per the protocol, no item
reached the combine phase.** Nothing in the game changed.

| item | first-night newcomer win | newly won / lost (same seeds) | fails | the rest |
|---|---|---|---|---|
| A: extra flask +10, half way | 40.5 -> 43.5 | 7 / 1 (z 2.1) | 1 (needs +5) | everything else passes; normal/Deeper identical |
| A: extra flask +15, half way | 40.5 -> 43.5 | 7 / 1 | 1 | same 7 seeds as +10: size doesn't matter, reaching it does |
| A: +10, a fifth of the way (post-hoc) | 40.5 -> 43.5 | 7 / 1 | 1 | picked up 91 of 200 nights (vs 74); no extra wins |
| B: glass bottles | 40.5 -> 41.5 | 5 / 3 (z 0.7) | 1 | neutral; 61 thrown in 200 newcomer nights; later nights -2.3 to +0.5 |
| C: rusty cleaver | 40.5 -> 38.5 | 0 / 4 | 1, 11 | stalls 13 -> 24 (first nights), 8 -> 18 (nights 4-6) |
| turnoil (approved to carry forward) | 40.5 -> 47.5 | 15 / 1 (z 3.5) | 3, 4 | oil at bell +16.3 (cap 15); S share of wins 66 % (cap 55 %) |

## What each tells us
- **Extra oil is safe but small.** It passes every oil, grade, terror and later-night check, but adds only +3 points.
  Moving it earlier on the road got it picked up more often (91 vs 74 of 200) and changed no outcome. Oil isn't what
  kills most newcomers: 76 of 106 first-night deaths are a thrall they never saw.
- **Bottles don't help a newcomer** in this form. A thrall that sees your light ignores the smash (by design, to keep
  encounters frightening), and newcomers rarely hood, so the decoy seldom lands on the thrall that kills them. They
  also don't trivialize anything: horrors met and grabs are unchanged, and the bride is untouched.
- **The cleaver as designed is a trap.** The felled thrall "plays dead" in the corridor right in front of you. The
  corpse rule only wakes it when you look away, so it lies there on the road to the bell. In 10 of the 11 stalled
  nights probed (`tools/balance_exp/probe_cleaver.gd`), the body sat one tile ahead, on the only road. A newcomer
  won't step on a body, so the night runs out. Real players would hit the same wall.
- **turnoil is the only big lever, and it breaks the oil clock as the criteria measure it.** It wins +7 points, but
  oil at the bell rises 16 and two thirds of first-night wins grade S. As a rule change it needs a grade answer with it.

## Options for Duff (none applied)
1. **Ship nothing from this round** (the criteria say so).
2. **Extra flask +10 as a low-risk polish**, if +3 points is worth it: it is the only item that passes everything
   but the size bar. Intro nights only.
3. **Next experiment, if wanted:** turnoil with intro-night grade thresholds raised so S stays rare (a grade rule
   change, needs your OK), and a warning aimed at the unseen grab (the real killer). Redesign the cleaver so a felled
   thrall is knocked back and stays down a few turns (like the hook) instead of playing dead in the corridor.

## Full grid

| nights | pilot | variant | win % | death % | stalled | deaths<=t20 | median death turn | died dry | death kinds | oil at bell (mean/p25) | grades S/A/B/C/D | horrors/night | lunges/night | grabs torn free | turns in place/night | same as base |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| gentle | newcomer | live | 40.5 | 53.0 | 13 | 0 | 66 | 49 | bride 13, thrall_seen 17, thrall_unseen 76 | 34.8/19 | 33/6/17/6/19 | 6.64 | 2.72 | 270 | 26.4 | yes |
| gentle | newcomer | base | 40.5 | 53.0 | 13 | 0 | 66 | 49 | bride 13, thrall_seen 17, thrall_unseen 76 | 34.8/19 | 33/6/17/6/19 | 6.64 | 2.72 | 270 | 26.4 | yes |
| gentle | newcomer | turnoil | 47.5 | 49.0 | 7 | 0 | 66 | 18 | bride 9, thrall_seen 22, thrall_unseen 67 | 51.1/36 | 63/7/15/7/3 | 7.31 | 2.98 | 270 | 23.7 | no |
| gentle | newcomer | oil10 | 43.5 | 50.5 | 12 | 0 | 66 | 41 | bride 13, thrall_seen 17, thrall_unseen 71 | 37.4/22 | 37/8/18/10/14 | 6.76 | 2.75 | 268 | 26.2 | no |
| gentle | newcomer | oil15 | 43.5 | 51.0 | 11 | 0 | 66 | 41 | bride 14, thrall_seen 17, thrall_unseen 71 | 39.5/25 | 40/8/21/4/14 | 6.84 | 2.77 | 269 | 25.7 | no |
| gentle | newcomer | bottles | 41.5 | 52.0 | 13 | 0 | 65 | 49 | bride 14, thrall_seen 18, thrall_unseen 72 | 36.1/20 | 37/7/17/6/16 | 6.33 | 2.58 | 269 | 24.8 | no |
| gentle | newcomer | cleaver | 38.5 | 49.5 | 24 | 0 | 67 | 47 | bride 12, thrall_seen 16, thrall_unseen 71 | 35.1/20 | 31/6/17/6/17 | 6.50 | 2.67 | 257 | 25.5 | no |
| gentle | newcomer | oil10early | 43.5 | 51.0 | 11 | 0 | 65 | 39 | bride 12, thrall_seen 17, thrall_unseen 73 | 36.8/21 | 36/7/20/9/15 | 6.73 | 2.77 | 270 | 23.9 | no |
| gentle | expert | live | 61.3 | 38.7 | 0 | 0 | 48 | 36 | bride 29, thrall_seen 46, thrall_unseen 41 | 32.4/12 | 66/17/39/7/55 | 5.55 | 1.05 | 259 | 12.9 | yes |
| gentle | expert | base | 61.3 | 38.7 | 0 | 0 | 48 | 36 | bride 29, thrall_seen 46, thrall_unseen 41 | 32.4/12 | 66/17/39/7/55 | 5.55 | 1.05 | 259 | 12.9 | yes |
| gentle | expert | turnoil | 61.7 | 38.3 | 0 | 0 | 48 | 26 | bride 16, thrall_seen 52, thrall_unseen 47 | 42.5/23 | 95/11/33/9/37 | 6.00 | 1.09 | 263 | 13.1 | no |
| gentle | expert | oil10 | 63.3 | 36.7 | 0 | 0 | 47 | 26 | bride 22, thrall_seen 49, thrall_unseen 39 | 36.2/14 | 78/15/34/9/54 | 5.69 | 1.07 | 261 | 13.1 | no |
| gentle | expert | oil15 | 62.7 | 37.3 | 0 | 0 | 47 | 26 | bride 23, thrall_seen 49, thrall_unseen 40 | 38.5/14 | 80/12/38/7/51 | 5.73 | 1.07 | 260 | 13.0 | no |
| gentle | expert | bottles | 61.3 | 38.7 | 0 | 0 | 47 | 31 | bride 25, thrall_seen 50, thrall_unseen 41 | 32.0/11 | 65/18/37/8/56 | 5.48 | 1.12 | 277 | 12.9 | no |
| gentle | expert | cleaver | 62.0 | 38.0 | 0 | 0 | 49 | 41 | bride 29, thrall_seen 36, thrall_unseen 49 | 32.3/12 | 67/17/39/7/56 | 5.73 | 1.08 | 261 | 13.0 | no |
| gentle | expert | oil10early | 61.3 | 38.7 | 0 | 0 | 48 | 29 | bride 23, thrall_seen 50, thrall_unseen 43 | 38.0/15 | 87/9/35/7/46 | 5.78 | 1.07 | 259 | 12.9 | no |
| half | newcomer | live | 29.5 | 66.5 | 8 | 0 | 65 | 83 | bride 22, thrall_seen 14, thrall_unseen 97 | 28.9/17 | 18/6/11/8/16 | 7.24 | 2.90 | 308 | 24.3 | yes |
| half | newcomer | base | 29.5 | 66.5 | 8 | 0 | 65 | 83 | bride 22, thrall_seen 14, thrall_unseen 97 | 28.9/17 | 18/6/11/8/16 | 7.24 | 2.90 | 308 | 24.3 | yes |
| half | newcomer | turnoil | 35.5 | 60.5 | 8 | 0 | 65 | 30 | bride 6, thrall_seen 19, thrall_unseen 96 | 47.2/36 | 50/4/12/1/4 | 8.12 | 3.23 | 309 | 23.6 | no |
| half | newcomer | oil10 | 30.5 | 64.0 | 11 | 0 | 65 | 69 | bride 19, thrall_seen 14, thrall_unseen 95 | 32.6/22 | 24/5/15/6/11 | 7.41 | 2.94 | 307 | 24.4 | no |
| half | newcomer | oil15 | 31.0 | 65.0 | 8 | 0 | 65 | 71 | bride 19, thrall_seen 14, thrall_unseen 97 | 34.5/22 | 25/10/11/6/10 | 7.46 | 2.96 | 307 | 23.6 | no |
| half | newcomer | bottles | 27.5 | 67.0 | 11 | 0 | 63 | 82 | bride 24, thrall_seen 14, thrall_unseen 96 | 29.8/18 | 17/6/11/8/13 | 7.19 | 2.87 | 313 | 27.0 | no |
| half | newcomer | cleaver | 29.0 | 62.0 | 18 | 0 | 65 | 78 | bride 22, thrall_seen 11, thrall_unseen 91 | 29.3/17 | 18/6/11/8/15 | 7.18 | 2.85 | 300 | 24.1 | no |
| half | newcomer | oil10early | 30.5 | 64.5 | 10 | 0 | 65 | 64 | bride 18, thrall_seen 16, thrall_unseen 95 | 31.4/18 | 23/5/11/8/14 | 7.50 | 2.98 | 310 | 24.3 | no |
| half | expert | live | 58.3 | 41.7 | 0 | 0 | 45 | 49 | bride 28, thrall_seen 49, thrall_unseen 48 | 23.3/5 | 37/14/35/15/74 | 6.33 | 1.29 | 303 | 13.0 | yes |
| half | expert | base | 58.3 | 41.7 | 0 | 0 | 45 | 49 | bride 28, thrall_seen 49, thrall_unseen 48 | 23.3/5 | 37/14/35/15/74 | 6.33 | 1.29 | 303 | 13.0 | yes |
| half | expert | turnoil | 57.0 | 43.0 | 0 | 0 | 45 | 30 | bride 18, thrall_seen 62, thrall_unseen 49 | 32.2/11 | 70/10/29/11/51 | 6.69 | 1.35 | 316 | 13.0 | no |
| half | expert | oil10 | 56.3 | 43.7 | 0 | 0 | 47 | 42 | bride 24, thrall_seen 57, thrall_unseen 50 | 27.6/8 | 49/9/37/10/64 | 6.50 | 1.31 | 307 | 13.1 | no |
| half | expert | oil15 | 56.0 | 44.0 | 0 | 0 | 47 | 40 | bride 24, thrall_seen 58, thrall_unseen 50 | 29.6/8 | 52/9/36/10/61 | 6.58 | 1.34 | 307 | 13.2 | no |
| half | expert | bottles | 56.0 | 44.0 | 0 | 0 | 46 | 50 | bride 25, thrall_seen 50, thrall_unseen 57 | 23.3/5 | 36/12/34/13/73 | 6.18 | 1.34 | 326 | 12.7 | no |
| half | expert | cleaver | 58.3 | 41.0 | 2 | 0 | 47 | 50 | bride 29, thrall_seen 39, thrall_unseen 55 | 23.2/5 | 37/13/35/15/75 | 6.41 | 1.29 | 305 | 13.1 | no |
| half | expert | oil10early | 57.0 | 43.0 | 0 | 0 | 45 | 33 | bride 20, thrall_seen 61, thrall_unseen 48 | 28.1/7 | 51/16/34/9/61 | 6.58 | 1.32 | 309 | 12.9 | no |
| normal | newcomer | live | 11.0 | 87.5 | 3 | 0 | 69 | 91 | bride 40, thrall_seen 23, thrall_unseen 112 | 23.2/9 | 3/1/6/4/8 | 5.67 | 2.17 | 171 | 24.8 | yes |
| normal | newcomer | base | 11.0 | 87.5 | 3 | 0 | 69 | 91 | bride 40, thrall_seen 23, thrall_unseen 112 | 23.2/9 | 3/1/6/4/8 | 5.67 | 2.17 | 171 | 24.8 | yes |
| normal | newcomer | turnoil | 11.0 | 87.5 | 3 | 0 | 69 | 91 | bride 40, thrall_seen 23, thrall_unseen 112 | 23.2/9 | 3/1/6/4/8 | 5.67 | 2.17 | 171 | 24.8 | yes |
| normal | newcomer | oil10 | 11.0 | 87.5 | 3 | 0 | 69 | 91 | bride 40, thrall_seen 23, thrall_unseen 112 | 23.2/9 | 3/1/6/4/8 | 5.67 | 2.17 | 171 | 24.8 | yes |
| normal | newcomer | oil15 | 11.0 | 87.5 | 3 | 0 | 69 | 91 | bride 40, thrall_seen 23, thrall_unseen 112 | 23.2/9 | 3/1/6/4/8 | 5.67 | 2.17 | 171 | 24.8 | yes |
| normal | newcomer | bottles | 10.5 | 88.0 | 3 | 0 | 67 | 90 | bride 39, thrall_seen 23, thrall_unseen 114 | 25.2/9 | 4/1/6/4/6 | 5.58 | 2.12 | 172 | 24.8 | no |
| normal | newcomer | cleaver | 11.0 | 86.0 | 6 | 0 | 69 | 90 | bride 39, thrall_seen 22, thrall_unseen 111 | 23.2/9 | 3/1/6/4/8 | 5.67 | 2.17 | 171 | 24.6 | no |
| normal | newcomer | oil10early | 11.0 | 87.5 | 3 | 0 | 69 | 91 | bride 40, thrall_seen 23, thrall_unseen 112 | 23.2/9 | 3/1/6/4/8 | 5.67 | 2.17 | 171 | 24.8 | yes |
| normal | expert | live | 49.3 | 50.7 | 0 | 0 | 43 | 45 | bride 28, thrall_seen 39, thrall_unseen 85 | 20.6/6 | 23/11/32/15/67 | 5.63 | 1.22 | 171 | 12.1 | yes |
| normal | expert | base | 49.3 | 50.7 | 0 | 0 | 43 | 45 | bride 28, thrall_seen 39, thrall_unseen 85 | 20.6/6 | 23/11/32/15/67 | 5.63 | 1.22 | 171 | 12.1 | yes |
| normal | expert | turnoil | 49.3 | 50.7 | 0 | 0 | 43 | 45 | bride 28, thrall_seen 39, thrall_unseen 85 | 20.6/6 | 23/11/32/15/67 | 5.63 | 1.22 | 171 | 12.1 | yes |
| normal | expert | oil10 | 49.3 | 50.7 | 0 | 0 | 43 | 45 | bride 28, thrall_seen 39, thrall_unseen 85 | 20.6/6 | 23/11/32/15/67 | 5.63 | 1.22 | 171 | 12.1 | yes |
| normal | expert | oil15 | 49.3 | 50.7 | 0 | 0 | 43 | 45 | bride 28, thrall_seen 39, thrall_unseen 85 | 20.6/6 | 23/11/32/15/67 | 5.63 | 1.22 | 171 | 12.1 | yes |
| normal | expert | bottles | 47.0 | 53.0 | 0 | 0 | 43 | 47 | bride 25, thrall_seen 48, thrall_unseen 86 | 21.0/6 | 23/10/31/15/62 | 5.46 | 1.27 | 182 | 11.6 | no |
| normal | expert | cleaver | 48.7 | 51.0 | 1 | 0 | 44 | 47 | bride 28, thrall_seen 37, thrall_unseen 88 | 20.9/6 | 23/11/32/15/65 | 5.63 | 1.21 | 170 | 11.9 | no |
| normal | expert | oil10early | 49.3 | 50.7 | 0 | 0 | 43 | 45 | bride 28, thrall_seen 39, thrall_unseen 85 | 20.6/6 | 23/11/32/15/67 | 5.63 | 1.22 | 171 | 12.1 | yes |
| deeper | newcomer | live | 4.5 | 93.5 | 4 | 0 | 61 | 146 | bride 50, thrall_seen 12, thrall_unseen 125 | 11.4/4 | 0/0/2/1/6 | 4.42 | 1.74 | 164 | 23.8 | yes |
| deeper | newcomer | base | 4.5 | 93.5 | 4 | 0 | 61 | 146 | bride 50, thrall_seen 12, thrall_unseen 125 | 11.4/4 | 0/0/2/1/6 | 4.42 | 1.74 | 164 | 23.8 | yes |
| deeper | newcomer | turnoil | 4.5 | 93.5 | 4 | 0 | 61 | 146 | bride 50, thrall_seen 12, thrall_unseen 125 | 11.4/4 | 0/0/2/1/6 | 4.42 | 1.74 | 164 | 23.8 | yes |
| deeper | newcomer | oil10 | 4.5 | 93.5 | 4 | 0 | 61 | 146 | bride 50, thrall_seen 12, thrall_unseen 125 | 11.4/4 | 0/0/2/1/6 | 4.42 | 1.74 | 164 | 23.8 | yes |
| deeper | newcomer | oil15 | 4.5 | 93.5 | 4 | 0 | 61 | 146 | bride 50, thrall_seen 12, thrall_unseen 125 | 11.4/4 | 0/0/2/1/6 | 4.42 | 1.74 | 164 | 23.8 | yes |
| deeper | newcomer | bottles | 5.0 | 93.0 | 4 | 0 | 62 | 146 | bride 50, thrall_seen 13, thrall_unseen 123 | 10.5/2 | 0/0/2/1/7 | 4.36 | 1.70 | 165 | 23.9 | no |
| deeper | newcomer | cleaver | 4.5 | 92.5 | 6 | 0 | 62 | 144 | bride 51, thrall_seen 12, thrall_unseen 122 | 11.4/4 | 0/0/2/1/6 | 4.42 | 1.74 | 163 | 23.7 | no |
| deeper | newcomer | oil10early | 4.5 | 93.5 | 4 | 0 | 61 | 146 | bride 50, thrall_seen 12, thrall_unseen 125 | 11.4/4 | 0/0/2/1/6 | 4.42 | 1.74 | 164 | 23.8 | yes |
| deeper | expert | live | 43.7 | 56.3 | 0 | 0 | 48 | 93 | bride 59, thrall_seen 28, thrall_unseen 82 | 8.2/0 | 1/2/10/7/111 | 5.14 | 1.13 | 181 | 11.9 | yes |
| deeper | expert | base | 43.7 | 56.3 | 0 | 0 | 48 | 93 | bride 59, thrall_seen 28, thrall_unseen 82 | 8.2/0 | 1/2/10/7/111 | 5.14 | 1.13 | 181 | 11.9 | yes |
| deeper | expert | turnoil | 43.7 | 56.3 | 0 | 0 | 48 | 93 | bride 59, thrall_seen 28, thrall_unseen 82 | 8.2/0 | 1/2/10/7/111 | 5.14 | 1.13 | 181 | 11.9 | yes |
| deeper | expert | oil10 | 43.7 | 56.3 | 0 | 0 | 48 | 93 | bride 59, thrall_seen 28, thrall_unseen 82 | 8.2/0 | 1/2/10/7/111 | 5.14 | 1.13 | 181 | 11.9 | yes |
| deeper | expert | oil15 | 43.7 | 56.3 | 0 | 0 | 48 | 93 | bride 59, thrall_seen 28, thrall_unseen 82 | 8.2/0 | 1/2/10/7/111 | 5.14 | 1.13 | 181 | 11.9 | yes |
| deeper | expert | bottles | 44.0 | 56.0 | 0 | 0 | 46 | 88 | bride 50, thrall_seen 33, thrall_unseen 85 | 8.2/0 | 1/2/10/7/112 | 5.09 | 1.18 | 192 | 11.8 | no |
| deeper | expert | cleaver | 42.7 | 57.0 | 1 | 0 | 48 | 97 | bride 60, thrall_seen 27, thrall_unseen 84 | 8.4/0 | 1/2/10/7/108 | 5.14 | 1.12 | 179 | 11.8 | no |
| deeper | expert | oil10early | 43.7 | 56.3 | 0 | 0 | 48 | 93 | bride 59, thrall_seen 28, thrall_unseen 82 | 8.2/0 | 1/2/10/7/111 | 5.14 | 1.13 | 181 | 11.9 | yes |
