# The Same Street Twice (test piece)

One set of streets, walked on two nights, with a short dawn between. It asks one question: can a place
you already know frighten you again? At the end the player picks the scarier night, gives a score out
of ten and says if they'd walk another night. Nothing is sent until they send it.

- **Night one:** the dark. Chalk at the forks, the drowned come to your light, no tip cards.
- **Dawn:** the ferryman's room. Tap through it.
- **Night four:** every lamp is lit and somebody stands under most of them, back to you. They stay there
  unless your lantern is the brighter light. Chapel Lane has no lamps, and the bride walks in the dark.

One Night (`scenes/fp_room.tscn`) doesn't use any of this.

## Where it is
- `scripts/street/street_night.gd` rules (no nodes, tested by `test_street_*`), on top of `scripts/sim/night.gd`.
- `scripts/street/street_view.gd` the look, on top of `scripts/fp_view.gd`. `street_dawn.gd` the room and the three
  questions. `street_run.gd` what carries over (saved to `user://street.cfg`). `street_title.gd` the title.
- `rooms/street_1.txt`, `rooms/street_4.txt`: the walls must match (a test checks).
- Faceless heads (`rig_horror.gd dread()`, `veil_follow.gd`) come from PR #88; One Night still doesn't use them.

## Keeping your place
- Phone: `user://street.cfg`, written the instant a night is won.
- Browser: Godot copies `user://` to the browser's store later and never says when it's done, so
  `street_store.gd` keeps the walk in its own record with strict durability. The bell, the way into night
  four and each answer wait for the browser to say it's stored before the game shows that it counted.
- If the browser refuses or doesn't answer, `street_notice.gd` says so on the screen you're on: try again, or
  go on without saving. A place that couldn't be read is never written over. A stuck write is called off,
  also while the store is still opening, so it can't land later. A record that makes no sense is kept beside the
  new walk (key `torn`) and the title says so.
- Two tabs: every save carries its own number (key `rev`), and looks at the one that's there before it writes, in
  one transaction. If another tab has saved since, this one leaves it alone and says so.
- Checks, both run by hand (CI doesn't run them): `tools/street_close_check.gd` (`CLOSE PASS`) and
  `node tools/street_store_check.mjs` (`STORE PASS`). Neither is a real browser.
- CI runs `tools/web_close_check.mjs` (`WEB CLOSE PASS`) on every build: a real Chrome, killed the moment each
  bell and each answer counts, then opened again. It steers through `street_probe.gd`, which is only there
  with `?probe=1` in the address.

## Easy to take out
- **The dead think your lantern is the ferry:** the coin and the open hand. Rules: `_offer`, `take_coin`,
  `Act.FARE`. Look: `_open_hand`. Words: `AFTER_FOUR` in `street_dawn.gd`.
- **The town silenced the bell:** only hinted at, in the page on night four (`LAMPS` in `street_pages.gd`).

## The packaging commit is not for main
This branch makes CI's APK a separate app: package `com.duffpowell.lethemoor.street`, name "Same Street Twice",
its own first scene, and no in-app updates (`lethemoor/test_piece`). Take that one commit out before any merge,
or the main game's APK would become this test.
