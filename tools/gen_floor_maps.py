#!/usr/bin/env python3
"""Floor material pass (Dec 2, 2026, physical playtest of build 247: "some floor surfaces appeared
flat and unrealistic"). Procedural, original, free; numpy + Pillow only. Writes:

  assets/art/deck_wood.png      weathered, wet harbour planks (one board per texture, grain along V; the
                                 deck mesh has five boards per tile, each gets the whole texture)
  assets/art/fp_pole_wood(_n).png  the same wood for the boathook's pole, grain along V
  assets/art/deck_wood_n.png    its normal map (grain, splits, worn edges)
  assets/art/floor_stone_n.png  normal map for the approved painted slabs, derived from the painting
                                 itself (joints sink, slab faces undulate), so the look stays the same
  assets/art/floor_wet_n.png    the same for the wet variant
  assets/art/floor_stone_r.png  roughness: damp joints and puddled dips shine, dry tops stay matte
All tile seamlessly (wrap-around filters). 512 px or less: mobile.
  python3 tools/gen_floor_maps.py
"""
import pathlib
import numpy as np
from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parents[1]
ART = ROOT / "assets/art"
rng = np.random.default_rng(247)


def blur(a, r):
    """Box blur with wrap-around (seamless), applied 3x (~gaussian)."""
    for _ in range(3):
        for ax in (0, 1):
            acc = np.zeros_like(a)
            for k in range(-r, r + 1):
                acc += np.roll(a, k, axis=ax)
            a = acc / (2 * r + 1)
    return a


def noise(h, w, scale, octaves=4):
    out = np.zeros((h, w))
    amp = 1.0
    for o in range(octaves):
        cells = max(2, int(scale * 2 ** o))
        g = rng.random((cells, cells))
        # tile-able bilinear upsample
        ys = np.linspace(0, cells, h, endpoint=False)
        xs = np.linspace(0, cells, w, endpoint=False)
        y0 = ys.astype(int); x0 = xs.astype(int)
        fy = (ys - y0)[:, None]; fx = (xs - x0)[None, :]
        fy = fy * fy * (3 - 2 * fy); fx = fx * fx * (3 - 2 * fx)
        a = g[y0 % cells][:, x0 % cells]; b = g[y0 % cells][:, (x0 + 1) % cells]
        c = g[(y0 + 1) % cells][:, x0 % cells]; d = g[(y0 + 1) % cells][:, (x0 + 1) % cells]
        out += amp * ((a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy)
        amp *= 0.5
    out -= out.min()
    return out / out.max()


def normal_map(height, strength):
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * strength
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * strength
    n = np.dstack([-dx, dy, np.ones_like(height)])   # OpenGL convention (+Y up), as Godot expects
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return Image.fromarray(((n * 0.5 + 0.5) * 255).astype(np.uint8), "RGB")


def save(img, name):
    img.save(ART / name, optimize=True)
    print("wrote", name, img.size)


# ---- weathered harbour planks -------------------------------------------------------------
H, W = 512, 128
y = np.arange(H)[:, None] / H
x = np.arange(W)[None, :] / W
warp = noise(H, W, 2) * 0.35
grain = np.sin((x * 4 + warp * 1.2 + noise(H, W, 6, 3) * 0.35) * np.pi * 2) * 0.5 + 0.5
fine = noise(H, W, 40, 2)
streak = blur(rng.random((H, W)), 1)
streak = np.repeat(streak[::8], 8, axis=0)[:H]        # long fibres along the board
wood_h = 0.3 * grain + 0.3 * fine + 0.4 * blur(streak, 1)
# worn, rounded long edges and a few splits along the grain
edge = np.clip(np.minimum(x, 1 - x) * 14, 0, 1) ** 0.6
splits = np.zeros((H, W))
for _ in range(3):
    sx = rng.integers(10, W - 10); sy = rng.integers(0, H); ln = rng.integers(60, 200)
    for k in range(ln):
        yy = (sy + k) % H
        xx = int(sx + 2 * np.sin(k * 0.07))
        splits[yy, xx % W] = 1
splits = blur(splits, 1)
wood_h = wood_h * edge - splits * 1.2
# colour: grey-brown driftwood, darker where wet (low), silvered on worn tops
wet = noise(H, W, 2, 3)
base = np.array([0.36, 0.30, 0.25])
silver = np.array([0.52, 0.50, 0.46])
dark = np.array([0.13, 0.10, 0.08])
t = np.clip(wood_h * 0.9 + 0.1, 0, 1)[..., None]
col = dark * (1 - t) + base * t
col = col * (1 - 0.35 * (fine[..., None] > 0.72)) + silver * 0.25 * (grain[..., None] ** 3)
col *= (0.75 + 0.25 * (1 - wet[..., None] * 0.8))
col *= (0.55 + 0.45 * edge[..., None])
# the boathook's pole (scripts/hands.gd) is the same wood, grain along V (a CylinderMesh's length)
save(Image.fromarray((np.clip(col, 0, 1) * 255).astype(np.uint8), "RGB").resize((64, 256)), "fp_pole_wood.png")
save(normal_map(blur(wood_h, 1), 3.0).resize((64, 256)), "fp_pole_wood_n.png")
# grain along V: on the deck's board boxes that runs along each board (checked in a render: rotated,
# it ran across the boards)
save(Image.fromarray((np.clip(col, 0, 1) * 255).astype(np.uint8), "RGB"), "deck_wood.png")
save(normal_map(blur(wood_h, 1), 3.0), "deck_wood_n.png")

# ---- normals + roughness for the approved painted slabs --------------------------------------
for src, out, k in [("floor_stone.png", "floor_stone_n.png", 7.0), ("floor_wet.png", "floor_wet_n.png", 6.0)]:
    a = np.asarray(Image.open(ART / src).convert("RGB")).astype(float) / 255.0
    lum = a.mean(axis=2)
    # joints are the dark lines: sink them; slab faces get a broad undulation and fine pitting
    joints = np.clip(1.0 - blur(lum, 2) * 2.2, 0, 1)
    hgt = blur(lum, 1) * 0.6 - joints * 0.9 + noise(*lum.shape, 3, 3) * 0.25
    save(normal_map(hgt, k), out)
    if src == "floor_stone.png":
        # damp joints and dips are glossy (low roughness), dry tops matte
        rough = np.clip(0.55 + 0.4 * blur(lum, 2) - 0.35 * joints, 0.18, 0.95)
        save(Image.fromarray((rough * 255).astype(np.uint8), "L"), "floor_stone_r.png")
