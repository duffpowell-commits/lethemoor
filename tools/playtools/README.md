# Play tools (rough, handed over Dec 24, 2026)

Scratch scripts used to look at Lethemoor and measure it. Never part of the game, not reviewed, not covered by tests.
This folder is on its own branch and isn't meant to merge as it is.

- `street_driver.gd`, `one_night_driver.gd`: add as an autoload in a COPY of the repo, set `OUT=/tmp/somewhere`, run the
  game under `xvfb-run`. They read commands from files dropped in `OUT` and save a picture after each one.
- `street_sim.gd` (`--script`): walks The Same Street Twice with the rules only, no picture.
- `dread_stats.gd` (`--script`): 120 bot nights, what the dread bar and the bride's sound really do.
- `find_test_night.gd` (`--script`): finds a night with a letter, a hook and a thrall close together. Night 883 came from it
  (`?night=883&gentle=1`). It uses the December rules, so run it on PR #96's branch or after that merges.
- `title_and_street_shots.gd`, `thrall_shots.gd`: pictures of the title, both street nights and a thrall at three distances.
  Point a one-node scene at the script and run that scene with `--rendering-driver opengl3`. `thrall_shots.gd` wants #96's rules.
- `stage_mockups.gd`: how the plan's mock-up pictures were staged.
