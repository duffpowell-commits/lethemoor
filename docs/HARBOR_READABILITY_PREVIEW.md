# Harbor readability preview (Nov 27)
Base main 3378fe85b09aa36ee3dd4ee77d17aad44b81e59a, live build 216. No rule, movement, map, save, asset or signing changes.
- Boat and sealed door retain existing layouts; weathered timber and small iron details provide distinct local silhouettes. Pots and existing shift remain unchanged.
- Lantern viewmodel retains exact approved mesh and grip; reduced over-bright emissions/rim, warmer glow, and depth-aware halo. Validate the globe glow in real renderer before acceptance.
- Oil bar uses twelve broad proportional bands plus the exact numeric count; larger oil count, labels and menu text; stronger letters/dread contrast. Preserve HUD footprint and touch bindings.
- Godot 4.7.2 headless import, 92 tests passed, explicit fp_view parse, and landmark geometry smoke passed. Scene starts headlessly; existing dummy material and OGG shutdown diagnostics persist, as recorded in ATMOSPHERE_VERIFICATION.md. No real-render or handset claim.
- Next: capture real 540×960 and 360×640 portrait, landscape, HIGH/LOW, hooded/normal/bright (including low oil), and all three landmarks; prioritize legible glow, no clipping, no overlaps. Compare actual screenshots against build 216, run full ART PASS, 500-night parity, exports and exact-head code review. Keep preview isolated until verified.

## Recovery and verification — 2026-11-30

Recovered from the owner's portable patch on current main `c1811d0d2745056004e0b348845f3209fca0646c` (verified against GitHub). Isolated branch `preview/harbor-readability`. The only additional shipped visual adjustment moves the depth-tested additive glow from +0.010 to +0.045 camera-local Z so the opaque globe does not obscure the warm center. No lamp mesh, grip, world light, fog, controls, simulation, save, signing or release URL changes. No new systems.

### Actual engine gallery

Godot 4.7.2, Xorg dummy display, Mesa llvmpipe OpenGL 4.5 Compatibility; Dummy audio. Staged seed 3; camera looks at existing door and pots, and the production boat mesh is temporarily substituted at a landmark slot for the boat render because the seed does not spawn a boat. This is QA staging, not organic play or a shipped placement change. Menu/accessibility captures stage the existing move buttons and north-up map via the same menu callbacks; no new accessibility settings. The actual engine viewport PNGs are unscaled.

| View | Landmarks | Lantern and low oil | Accessibility |
|---|---|---|---|
| 540×960 HIGH | [boat](renders/readability_high_540x960_boat.png), [door](renders/readability_high_540x960_door.png), [pots](renders/readability_high_540x960_pots.png) | [hooded](renders/readability_high_540x960_lantern_0.png), [normal](renders/readability_high_540x960_lantern_1.png), [bright](renders/readability_high_540x960_lantern_2.png), [3 oil](renders/readability_high_540x960_low_oil.png) | [menu](renders/readability_high_540x960_menu_access.png), [pad/north-up](renders/readability_high_540x960_pad_north_up.png) |
| 360×640 LOW | [boat](renders/readability_low_360x640_boat.png), [door](renders/readability_low_360x640_door.png), [pots](renders/readability_low_360x640_pots.png) | [hooded](renders/readability_low_360x640_lantern_0.png), [normal](renders/readability_low_360x640_lantern_1.png), [bright](renders/readability_low_360x640_lantern_2.png), [3 oil](renders/readability_low_360x640_low_oil.png) | [menu](renders/readability_low_360x640_menu_access.png), [pad/north-up](renders/readability_low_360x640_pad_north_up.png) |
| 960×540 HIGH | [boat](renders/readability_high_960x540_boat.png), [door](renders/readability_high_960x540_door.png), [pots](renders/readability_high_960x540_pots.png) | [hooded](renders/readability_high_960x540_lantern_0.png), [normal](renders/readability_high_960x540_lantern_1.png), [bright](renders/readability_high_960x540_lantern_2.png), [3 oil](renders/readability_high_960x540_low_oil.png) | [menu](renders/readability_high_960x540_menu_access.png), [pad/north-up](renders/readability_high_960x540_pad_north_up.png) |

Reproduce: `LM_PERF_QUALITY=HIGH godot --audio-driver Dummy --path . --rendering-driver opengl3 --resolution 540x960 res://tools/harbor_readability_capture.tscn -- --capture` (use corresponding resolution and quality for other rows). All three staged runs completed. HIGH teardown logged 8 retained objects / 4 resources, consistent with known immediate-exit mixer diagnostics; LOW did not log this. Host VSync unsupported. No script errors in final staging runs.

Visual review: boat/oar, sealed banded door and stacked crates are distinct in lantern light; horizontal wood texture is strongly stylized. Lantern warm center reads again at both graphics levels; hooded remains dim. Oil number and proportional bands stay within the top bar at all three sizes, with exact 3 shown at low oil. Compared visually to build 216's saved atmosphere HUD image, broader bands and brighter letters/dread improve contrast. At 360×640 the unchanged lantern captions are small; the centered landscape HUD is substantially smaller still. No obvious cropped HUD labels or overlapping top-bar text in the staged images, but enabling movement buttons obscures the bottom of the lantern as before. Do not claim physical-phone legibility or improved accessibility from these images alone.

### Regression and remaining gates

- Fresh `tools/test.sh`: 92 passed, zero failed. Handoff geometry smoke: all three meshes and old crate variant passed. Explicit capture harness parse passed.
- 500-night benchmark matches published baseline: newcomers 81 wins / 106 deaths / 13 lost of 200; expert 148 wins / 152 deaths / 0 stuck of 300; mean expert oil 20.6; 7% no encounter; zero deaths by turn 20 in both groups.
- Existing full art/tap regression completed unchanged at 1080×1920 with `ART PASS` against recovered patch prior to halo positioning adjustment; exact final art-only regression at 540×960 completed `ART PASS`, including HARBOR, TOWER, THRALL MODEL, CORPSE, VIEWMODEL, HEAD LOOK and PHANTOM. Known immediate-exit teardown logged 12 retained objects / 6 resources. CI must run the unchanged full checks against exact PR head.
- Local browser candidate export unavailable: Godot export templates are not installed and GitHub HTTPS/CLI access is blocked by proxy. Chromium is installed, but screenshots here are native engine captures, not browser or physical-device evidence. Safari/iPhone, Android physical FPS, audible mix, physical touch and volunteer enjoyment remain unverified. Published build 216 is not candidate evidence.
- Keep PR draft; no merge or publish until exact-head CI, fixed-key exports and independent fresh-eyes review pass. Viability decision remains separate.

## Dec 1: carried into the build 217 candidate

PR #85 keeps every change above and re-renders all 27 gallery images on the candidate (only 9 had been committed). Acceptance evidence: `ACCEPTANCE_217.md`.
