#!/usr/bin/env python3
"""Building accuracy pass over world/port_melbourne.json.

OSM tags only cover a minority of buildings (in the shipped world ~0.3%
have a wall colour, ~0.5% a roof shape, and ~63% sit on a single flat
default height per kind). This pass makes every building accurate in
colour, size and shape without inventing data:

- Heights: buildings still on the old per-kind defaults get a plausible
  eaves height from building kind + real footprint area (see
  convert_osm.estimate_eaves_height); tagged heights are total heights,
  so pitched roofs lose their rise to become eaves heights. Heights
  already on the eaves-v2 model (fresh converter output) are kept.
- Roof shapes: buildings without a roof:shape tag get the kind/area
  estimate (convert_osm.estimate_roof_shape).
- Colours: buildings without colour tags get a kind-appropriate colour
  from the same palettes the game uses (mirrored below from
  scripts/world/chunk_builder.gd), with a whisper of per-building
  variation. Real tagged colours always win and are never overwritten.

Run after tools/fetch_world.sh:  python3 tools/accuracy_pass.py
Idempotent: a second run changes nothing.
"""

import json
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from convert_osm import estimate_eaves_height, estimate_roof_shape, roof_rise

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WORLD_PATH = os.path.join(ROOT, "world", "port_melbourne.json")

# Old converter defaults in decimetres: a height sitting exactly on its
# kind's default was estimated, not tagged.
DEFAULT_H = {0: 90, 1: 75, 2: 95, 3: 80, 4: 140, 5: 45}

# Mirrors of the palettes in scripts/world/chunk_builder.gd.
HOUSE_PALETTE = [
    (0.64, 0.38, 0.30), (0.84, 0.78, 0.67), (0.74, 0.76, 0.77),
    (0.78, 0.69, 0.55), (0.89, 0.88, 0.84), (0.47, 0.32, 0.26),
    (0.63, 0.69, 0.73), (0.52, 0.55, 0.44),
]
APARTMENT_PALETTE = [
    (0.80, 0.72, 0.60), (0.72, 0.71, 0.68), (0.56, 0.35, 0.28),
    (0.86, 0.85, 0.81), (0.40, 0.45, 0.50), (0.62, 0.60, 0.55),
]
COMMERCIAL_PALETTE = [
    (0.71, 0.71, 0.69), (0.80, 0.75, 0.63), (0.55, 0.35, 0.28),
    (0.30, 0.33, 0.38), (0.36, 0.46, 0.56), (0.84, 0.84, 0.82),
    (0.66, 0.62, 0.54),
]
INDUSTRIAL_PALETTE = [
    (0.60, 0.62, 0.64), (0.72, 0.70, 0.64), (0.48, 0.50, 0.52),
    (0.66, 0.56, 0.46), (0.42, 0.48, 0.52),
]
# Mirrors ROOF_STYLE_COLORS in chunk_builder.gd (same values as the
# shader's roof_palette()).
ROOF_STYLE_COLORS = [
    (0.55, 0.27, 0.16), (0.33, 0.34, 0.36), (0.35, 0.26, 0.18),
    (0.17, 0.18, 0.19), (0.62, 0.64, 0.63), (0.44, 0.21, 0.13),
    (0.27, 0.27, 0.26),
]
ROOF_PITCHED_WEIGHTS = [0.22, 0.18, 0.16, 0.14, 0.12, 0.10, 0.08]
ROOF_FLAT_STYLES = [1, 2, 3, 4, 6]  # tile-only styles 0 and 5 stay off flat roofs
ROOF_FLAT_WEIGHTS = [0.20, 0.15, 0.25, 0.15, 0.25]


def pack_color(rgb, rng):
    """Float RGB -> 0xRRGGBB with a whisper of per-building variation."""
    out = 0
    for channel in rgb:
        value = min(max(channel + rng.uniform(-0.02, 0.02), 0.0), 1.0)
        out = (out << 8) | int(round(value * 255))
    return out


def pick_palette(kind, area, rng):
    if kind == 1:
        return APARTMENT_PALETTE if area >= 350 else HOUSE_PALETTE
    if kind == 2 or kind == 5:
        return INDUSTRIAL_PALETTE
    if kind == 3:
        return COMMERCIAL_PALETTE
    if kind == 4:
        return APARTMENT_PALETTE
    # kind 0 generic: houses when small, commercial when big
    if area < 250:
        return HOUSE_PALETTE
    if area >= 600:
        return COMMERCIAL_PALETTE
    return HOUSE_PALETTE if rng.random() < 0.7 else COMMERCIAL_PALETTE


def weighted_pick(rng, items, weights):
    roll = rng.random()
    acc = 0.0
    for item, weight in zip(items, weights):
        acc += weight
        if roll <= acc:
            return item
    return items[-1]


def polygon_area(pts):
    total = 0.0
    for i in range(len(pts)):
        x1, z1 = pts[i]
        x2, z2 = pts[(i + 1) % len(pts)]
        total += x1 * z2 - x2 * z1
    return abs(total) * 0.5


def main():
    with open(WORLD_PATH) as f:
        data = json.load(f)
    meta = data.setdefault("meta", {})
    already_eaves = meta.get("height_model") == "eaves-v2"
    buildings = data["buildings"]
    stats = {"n": len(buildings), "h_reestimated": 0, "h_eaves_converted": 0,
             "rs_baked": 0, "bc_baked": 0, "rc_baked": 0}
    for b in buildings:
        p = b["p"]
        kind = b.get("k", 0)
        pts = [(p[i] / 10.0, p[i + 1] / 10.0) for i in range(0, len(p) - 1, 2)]
        if len(pts) < 3:
            continue
        area = polygon_area(pts)
        xs = [pt[0] for pt in pts]
        zs = [pt[1] for pt in pts]
        span_x = max(xs) - min(xs)
        span_z = max(zs) - min(zs)
        short_span = min(span_x, span_z)
        aspect = max(span_x, span_z) / max(short_span, 0.1)
        cx = sum(xs) / len(xs)
        cz = sum(zs) / len(zs)
        seed = ((int(round(cx * 10)) * 73856093)
                ^ (int(round(cz * 10)) * 19349663)
                ^ (kind * 83492791) ^ (int(area) * 2971215073))
        rng = random.Random(seed & 0x7FFFFFFF)
        # Roof shape: real tag wins, estimate fills the rest.
        rs = b.get("rs", 0)
        if not rs:
            rs = estimate_roof_shape(kind, area, aspect, rng)
            b["rs"] = rs
            stats["rs_baked"] += 1
        # Height: re-estimate defaults, convert totals to eaves.
        if not already_eaves:
            h_dm = b["h"]
            if h_dm == DEFAULT_H.get(kind):
                eaves = estimate_eaves_height(kind, area, rng)
                stats["h_reestimated"] += 1
            else:
                eaves = max(h_dm / 10.0 - roof_rise(rs, short_span), 2.3)
                stats["h_eaves_converted"] += 1
            b["h"] = int(round(eaves * 10))
        # Colours: bake plausible kind colours where untagged.
        if "bc" not in b:
            pal = pick_palette(kind, area, rng)
            b["bc"] = pack_color(pal[rng.randrange(len(pal))], rng)
            stats["bc_baked"] += 1
        if "rc" not in b:
            if rs in (2, 3, 4, 5):
                style = weighted_pick(rng, list(range(7)), ROOF_PITCHED_WEIGHTS)
            else:
                style = weighted_pick(rng, ROOF_FLAT_STYLES, ROOF_FLAT_WEIGHTS)
            b["rc"] = pack_color(ROOF_STYLE_COLORS[style], rng)
            stats["rc_baked"] += 1
    meta["height_model"] = "eaves-v2"
    meta["accuracy"] = ("heights are eaves heights; colours and roof shapes "
                        "baked by tools/accuracy_pass.py where untagged "
                        "(real OSM tagged values preserved)")
    with open(WORLD_PATH, "w") as f:
        json.dump(data, f, separators=(",", ":"))
    print("accuracy pass:", stats)


if __name__ == "__main__":
    main()
