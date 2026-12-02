# Survival options: proposal, risks and acceptance criteria (Dec 2, 2026)

**Status: proposal + experiment only. Written and committed BEFORE any variant code, so the bar below was set
before the data.** Nothing here ships. Duff accepts or rejects each item; no merge or publication without that.
Owner direction: "make Lethemoor more rewarding to learn, not less terrifying to play."

Scope: three candidate mechanics, each tested alone against the current rules on matched seeds, then combined.
All work is generated copies of `scripts/sim/night.gd` under `tools/balance_exp/` (tools/ never ships). The UI work
on PR #86 stays separate: no file of #86's lane is touched.

Fixed, whatever the result: the bride's light mechanic (only held light drives her off), the atmosphere, approved art
and audio, the world and walls, progression (Record, unlocks, Deeper), save format and identity, signing, package id.
World ticks stay on turns; illegal wall steps stay free.

## The three candidates

### A. Extra oil on introductory nights (+10 to +15)
- **Mechanic:** one extra oil flask on nights 1-6 (gentle and half-eased nights only), laid on the road to the bell
  at about half way (the same road the chalk marks), so following the chalk pays. Two strengths tested:
  **A10** (+10) and **A15** (+15). Normal nights and Deeper Night: unchanged.
- **Why:** 49 of 106 newcomer first-night deaths come after the oil has run out. A pickup on the chalked road rewards
  learning the chalk rather than handing out oil for nothing.
- **Risk:** oil stops being the clock. Grades are oil left, so they inflate. It overlaps with the reduced turning
  cost (turnoil) Duff already approved as the variant to carry forward.

### B. Throwable glass bottles (sound decoy)
- **Mechanic:** empty bottles lie on the floor: two per night, dealt on the road at about a quarter and three
  fifths of the way. You carry up to 2. THROW (one turn) smashes one on the farthest open tile up to 4 tiles ahead,
  in your line of sight, making noise level 6 there (louder than a hook swing, 4). Thralls in earshot that **don't
  see your light** head for the smash; one that sees your light keeps coming. It works with hooding and darkness:
  hood, throw, slip past. **The bride ignores bottles**: she answers only to light. Present on every night type,
  so later nights are tested too.
- **Why:** 76 of 106 newcomer first-night deaths are a thrall they never saw. A decoy is a tool aimed at the dark
  rather than at the fight, and it is learnable ("the flame gutters: throw the other way").
- **Risk:** a cheap off-switch for every encounter. Mitigations built in: a lit thrall ignores it, only 2 a night,
  and the smash is noise that can also draw others.

### C. Rusty cleaver (rare, breaks)
- **Mechanic:** on 40 % of nights (seeded), one cleaver lies on the road at about two fifths of the way. 2 uses.
  CLEAVE (one turn) hits only the thrall **directly in front of you, beside you** (reach 1; the boathook reaches 2).
  It doesn't kill: the thrall drops and **plays dead**. It is a corpse again and gets up by the existing corpse rule
  when you come close and look away. *The dead don't stay gone.* Loud (noise 5). **Useless on the bride.**
- **Why:** a desperate close-quarters answer that makes you let it get close. Rare and breaking, so you hoard it.
- **Risk:** it removes the grab threat. Mitigations: reach 1 (you must let it next to you), rare, 2 uses, and
  felled thralls come back.

## How it is measured
- Same as `docs/BALANCE_EXP_INTRO.md`: newcomer pilot (`tools/eyes/first_timer.gd`, 200 nights, seeds 1-200) and
  expert pilot (`balance_bot` policy, 300 nights, seeds 1-300); gentle, half, normal and deeper nights; paired by seed.
- Pilots and the new items: the newcomer picks items up only by walking over them (it already follows the chalk).
  Bottle use: when the flame gutters (an unseen thrall close) or a thrall that can't see the light is within 4
  walking tiles, and a smash spot at least 2 tiles ahead is farther from you than from it. Cleaver use: a thrall
  directly in front, beside you, not already down (newcomers still freeze 20 % of the time first). The expert uses
  the same rules, with its whole-map knowledge for everything else.
- Baseline = current rules (`base`). Turnoil (approved) is reported alongside, not mixed in, until the combine phase.

## Acceptance criteria (each item, against `base`, paired seeds)
An item passes only if ALL of these hold. They were fixed before running.

**More rewarding to learn**
1. Newcomer first nights (gentle): win rate up **≥ 5 points**, with newly-won minus newly-lost seeds > 0 and sign
   test **z ≥ 2**.
2. No newcomer night type (gentle, half, normal, deeper) loses more than 2 points of win rate.

**Oil still the clock**
3. Newcomer first-night oil at the bell (mean) up **≤ 15**; expert first-night oil at the bell up **≤ 12**.
4. Grades: the share of first-night wins graded S stays **≤ 55 %** for both pilots (base: newcomer 41 %, expert 36 %).
5. Running dry still kills: newcomer first-night deaths with no oil left stay **≥ 25 %** of base's count.

**Encounters still frightening**
6. Horrors met per night stay **≥ 90 %** of base; nights with no horror met don't rise by more than 2 points.
7. Grabs (tears free + deaths to thralls) stay **≥ 70 %** of base on first nights: a tool that deletes the threat fails.
8. The expert's first-night win rate rises **≤ 8 points** (it should help learners more than optimal play).

**Later nights not trivialized**
9. Normal and Deeper nights, both pilots: win rate up **≤ 5 points**; for an intro-only item (A), identical to base.
10. Bride: her share of deaths may fall only through better play, never because an item affects her (B and C do not
    touch her by construction; checked in code review of the variant).

**Hygiene**
11. Stalls (out of time) don't rise by more than 3 nights in any cell; deaths by turn 20 don't rise.
12. `base` reproduces live `night.gd` exactly (same fingerprint).

## Combine phase
Only items that pass go into a combination, first together, then together with turnoil. The combination must meet
the same 12 criteria. The recommendation names the smallest set that does.
