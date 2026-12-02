#!/usr/bin/env python3
"""First-person hands pass (Dec 2, 2026, physical playtest of build 247: "lantern and hook hands have
inconsistent models and materials"). Procedural, original, free (numpy + Pillow, helpers from
gen_floor_maps.py). Tiling 256 px maps, applied triplanar in scripts/hands.gd so they don't depend
on the Meshy models' UV atlases:
  assets/art/fp_leather.png / fp_leather_n.png   worn glove leather: pores, creases, stitched seams
  assets/art/fp_wool.png    / fp_wool_n.png      the coat sleeve: coarse, felted, frayed weave
  assets/art/fp_iron.png    / fp_iron_n.png      the hook's iron: pitted, rust in the pits
  python3 tools/gen_hand_maps.py
"""
import pathlib
import numpy as np
from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parents[1]
# reuse blur/noise/normal_map without re-running the floor generator's main body
src = (ROOT / "tools/gen_floor_maps.py").read_text().split("# ---- weathered harbour planks")[0]
ns = {"__file__": str(ROOT / "tools/gen_floor_maps.py")}
exec(compile(src, "gen_floor_maps", "exec"), ns)
blur, noise, normal_map, save = ns["blur"], ns["noise"], ns["normal_map"], ns["save"]
rng = np.random.default_rng(1247)
N = 256
yy, xx = np.mgrid[0:N, 0:N] / N


def rgb(a):
    return Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8), "RGB")


# leather: fine pores, a few creases, one stitched seam line across the tile
pores = blur(rng.random((N, N)), 1)
crease = np.abs(np.sin((xx * 3 + noise(N, N, 3) * 1.2) * np.pi * 2)) ** 8
seam = np.exp(-((yy - 0.5) * 60) ** 2)
stitch = seam * (np.sin(xx * np.pi * 2 * 24) > 0.3) * np.exp(-((yy - 0.535) * 120) ** 2) * 0 + \
    (np.sin(xx * np.pi * 2 * 24) > 0.4) * np.exp(-((yy - 0.53) * 140) ** 2)
h = 0.5 * noise(N, N, 4) + 0.25 * pores - 0.5 * crease - 0.8 * seam + 0.6 * stitch
wear = noise(N, N, 2, 3)
base = np.array([0.20, 0.13, 0.08])           # dark oxblood-brown, not black
worn = np.array([0.36, 0.25, 0.16])
col = base * (1 - wear[..., None] * 0.6) + worn * (wear[..., None] * 0.6)
col *= (0.85 + 0.3 * h[..., None])
col = col * (1 - stitch[..., None]) + np.array([0.42, 0.36, 0.27]) * stitch[..., None]
save(rgb(col), "fp_leather.png")
save(normal_map(blur(h, 1), 4.0), "fp_leather_n.png")

# wool: a coarse twill with felting and frays
tw = (np.sin((xx * 40 + yy * 40) * np.pi * 2) * 0.5 + 0.5) * 0.6 + (np.sin(yy * 80 * np.pi * 2) * 0.5 + 0.5) * 0.4
felt = noise(N, N, 8, 3)
h = 0.5 * tw * (0.6 + 0.4 * felt) + 0.5 * blur(rng.random((N, N)), 1)
col = np.array([0.16, 0.15, 0.14]) * (0.7 + 0.5 * h[..., None]) * (0.85 + 0.3 * noise(N, N, 2)[..., None])
save(rgb(col), "fp_wool.png")
save(normal_map(blur(h, 1), 3.0), "fp_wool_n.png")

# iron: pitted, rust gathering in the pits, rubbed bright on the edges
pits = blur((rng.random((N, N)) > 0.985).astype(float), 2)
pits /= pits.max()
rustn = noise(N, N, 5, 4)
h = 0.4 * noise(N, N, 6) - 1.2 * pits
rust = np.clip(pits * 1.6 + (rustn - 0.55) * 1.5, 0, 1)[..., None]
col = np.array([0.20, 0.19, 0.18]) * (1 - rust) + np.array([0.33, 0.17, 0.08]) * rust
col *= (0.85 + 0.3 * noise(N, N, 12, 2)[..., None])
save(rgb(col), "fp_iron.png")
save(normal_map(blur(h, 1), 5.0), "fp_iron_n.png")
