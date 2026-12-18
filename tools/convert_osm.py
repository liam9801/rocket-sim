#!/usr/bin/env python3
"""Convert an OpenStreetMap (Overpass API) extract into a compact, game-ready
world description for Port Melbourne: Drive.

Usage:
    python3 tools/convert_osm.py <osm_raw.json> <osm_coast.json> <out.json>

Input: Overpass `out geom;` JSON for highways, buildings, water, piers,
railways and landuse (see tools/fetch_world.sh), plus a coastline extract.
Output units: decimetres (int) in a local metric frame, +x east, +z south, y up.
"""
import json, math, os, sys

LAT0 = -37.8415
LON0 = 144.9260
M_PER_DEG_LAT = 110540.0
M_PER_DEG_LON = 111320.0 * math.cos(math.radians(LAT0))


def project(lat, lon):
    return ((lon - LON0) * M_PER_DEG_LON, (LAT0 - lat) * M_PER_DEG_LAT)


ROAD_CLASS = {
    "motorway": 0, "motorway_link": 0,
    "trunk": 1, "trunk_link": 1,
    "primary": 2, "primary_link": 2,
    "secondary": 3, "secondary_link": 3,
    "tertiary": 4, "tertiary_link": 4,
    "residential": 5,
    "service": 6,
    "living_street": 7,
    "unclassified": 5,
    "road": 6,
    "track": 8,
}
DEFAULT_WIDTH = {0: 18.0, 1: 15.0, 2: 13.0, 3: 11.5, 4: 10.0, 5: 8.5, 6: 6.0, 7: 7.0, 8: 4.5}
WATER = {"water", "reservoir", "basin", "dock", "river", "canal", "lake"}


def num(tag, default=None):
    if tag is None:
        return default
    try:
        return float(str(tag).strip().split()[0].replace(",", "."))
    except Exception:
        return default


def simplify(points, tol):
    """Douglas-Peucker on projected metres."""
    if len(points) < 3:
        return points
    a, b = points[0], points[-1]
    dx, dz = b[0] - a[0], b[1] - a[1]
    l2 = dx * dx + dz * dz
    best_i, best_d = -1, -1.0
    for i in range(1, len(points) - 1):
        px, pz = points[i]
        if l2 <= 1e-9:
            d = math.hypot(px - a[0], pz - a[1])
        else:
            t = max(0.0, min(1.0, ((px - a[0]) * dx + (pz - a[1]) * dz) / l2))
            d = math.hypot(px - (a[0] + t * dx), pz - (a[1] + t * dz))
        if d > best_d:
            best_i, best_d = i, d
    if best_d <= tol:
        return [a, b]
    left = simplify(points[:best_i + 1], tol)
    right = simplify(points[best_i:], tol)
    return left[:-1] + right


def poly_area(points):
    s = 0.0
    for i in range(len(points)):
        x1, z1 = points[i]
        x2, z2 = points[(i + 1) % len(points)]
        s += x1 * z2 - x2 * z1
    return abs(s) * 0.5


def poly_centroid(points):
    return (sum(p[0] for p in points) / len(points), sum(p[1] for p in points) / len(points))


def pack(points, tol=0.55):
    """Simplify, quantise to decimetres, flatten to [x0,z0,x1,z1,...]."""
    sp = simplify(points, tol)
    clean = []
    for x, z in sp:
        p = (int(round(x * 10)), int(round(z * 10)))
        if clean and abs(clean[-1][0] - p[0]) < 1 and abs(clean[-1][1] - p[1]) < 1:
            continue
        clean.append(p)
    flat = []
    for x, z in clean:
        flat += [x, z]
    return flat


def building_kind(tags):
    b = (tags.get("building") or "").lower()
    if b in ("warehouse", "industrial", "factory", "hangar", "roof", "carport"):
        return 2
    if b in ("house", "detached", "apartments", "residential", "terrace", "dormitory",
             "bungalow", "semidetached_house"):
        return 1
    if b in ("retail", "commercial", "office", "supermarket", "kiosk", "shop"):
        return 3
    if b in ("church", "cathedral", "civic", "public", "government", "school", "university",
             "hospital", "museum", "train_station", "stadium"):
        return 4
    if b in ("garage", "garages", "shed", "hut", "storage_tank", "silo"):
        return 5
    return 0


def building_height(tags, kind):
    h = num(tags.get("height"))
    if h is not None and 1.5 < h < 300:
        return h
    lv = num(tags.get("building:levels"))
    if lv is not None and 0.5 < lv < 90:
        roof = num(tags.get("roof:levels"), 0.0) or 0.0
        return 3.35 * lv + 1.0 + roof * 3.0
    return {0: 9.0, 1: 7.5, 2: 9.5, 3: 8.0, 4: 14.0, 5: 4.5}.get(kind, 9.0)


def read_elements(path):
    with open(path) as f:
        return json.load(f)["elements"]


# ---------------------------------------------------------------------------
# Water: authoritative bay / lake polygons come from OSM water relations
# (Port Phillip, Albert Park Lake, ...). Outer member ways are stitched into
# rings and clipped to the play area.
# ---------------------------------------------------------------------------

def _ring_key(p):
    return (round(p[0] * 3) / 3, round(p[1] * 3) / 3)


def stitch_rings(ways):
    """Join way geometries into closed rings (any direction)."""
    rings, pool = [], [list(w) for w in ways if len(w) >= 2]
    while pool:
        ring = pool.pop(0)
        changed = True
        while changed and pool:
            changed = False
            for j, other in enumerate(pool):
                if _ring_key(other[0]) == _ring_key(ring[-1]):
                    ring += other[1:]; pool.pop(j); changed = True; break
                if _ring_key(other[-1]) == _ring_key(ring[-1]):
                    ring += list(reversed(other))[1:]; pool.pop(j); changed = True; break
                if _ring_key(other[-1]) == _ring_key(ring[0]):
                    ring = other[:-1] + ring; pool.pop(j); changed = True; break
                if _ring_key(other[0]) == _ring_key(ring[0]):
                    ring = list(reversed(other))[:-1] + ring; pool.pop(j); changed = True; break
        if len(ring) >= 3:
            rings.append(ring)
    return rings


def clip_polygon(poly, rect):
    """Sutherland-Hodgman clip against an axis-aligned rect (x0,z0,x1,z1)."""
    x0, z0, x1, z1 = rect

    def clip_edge(points, inside, intersect):
        out = []
        n = len(points)
        for i in range(n):
            cur = points[i]
            prv = points[i - 1]
            cur_in = inside(cur)
            prv_in = inside(prv)
            if cur_in:
                if not prv_in:
                    out.append(intersect(prv, cur))
                out.append(cur)
            elif prv_in:
                out.append(intersect(prv, cur))
        return out

    def ix_x(a, b, x):
        t = (x - a[0]) / (b[0] - a[0]) if abs(b[0] - a[0]) > 1e-9 else 0.0
        return (x, a[1] + (b[1] - a[1]) * t)

    def ix_z(a, b, z):
        t = (z - a[1]) / (b[1] - a[1]) if abs(b[1] - a[1]) > 1e-9 else 0.0
        return (a[0] + (b[0] - a[0]) * t, z)

    pts = list(poly)
    pts = clip_edge(pts, lambda p: p[0] >= x0, lambda a, b: ix_x(a, b, x0))
    if not pts:
        return []
    pts = clip_edge(pts, lambda p: p[0] <= x1, lambda a, b: ix_x(a, b, x1))
    if not pts:
        return []
    pts = clip_edge(pts, lambda p: p[1] >= z0, lambda a, b: ix_z(a, b, z0))
    if not pts:
        return []
    pts = clip_edge(pts, lambda p: p[1] <= z1, lambda a, b: ix_z(a, b, z1))
    return pts


def read_water_relations(path, clip_rect, out_water):
    if not os.path.exists(path):
        return 0
    try:
        relations = [e for e in read_elements(path) if e.get("type") == "relation"]
    except Exception:
        return 0
    made = 0
    for rel in relations:
        tags = rel.get("tags") or {}
        if tags.get("natural") not in ("water", "bay"):
            continue
        outers = [
            [project(g["lat"], g["lon"]) for g in m.get("geometry", [])]
            for m in rel.get("members", [])
            if m.get("role", "outer") == "outer" and m.get("type") == "way" and m.get("geometry")
        ]
        if not outers:
            continue
        for ring in stitch_rings(outers):
            clipped = clip_polygon(ring, clip_rect)
            clipped = simplify(clipped + [clipped[0]], 0.8) if len(clipped) > 2 else clipped
            flat = pack(clipped, 0.6)
            if len(flat) >= 8:
                out_water.append(flat)
                made += 1
    return made


# ---------------------------------------------------------------------------
# Water bake: rasterise the bay / lake polygons into a gameplay bitmask plus a
# smooth signed-distance texture that the water shader turns into a coastline.
# ---------------------------------------------------------------------------


def bake_water(polys, rect, mask_cell=80.0):
    """Rasterise water polygons into a gameplay mask and a smooth shoreline SDF.

    polys: flat dm lists from read_water_relations / OSM water ways.
    Returns (mask_dict, sdf_png_bytes, stats)."""
    import base64, struct, zlib

    x0, z0, x1, z1 = rect
    mw = max(1, int(math.ceil((x1 - x0) / mask_cell)))
    mh = max(1, int(math.ceil((z1 - z0) / mask_cell)))
    wet = bytearray(mw * mh)

    for flat in polys:
        n = len(flat) // 2
        if n < 3:
            continue
        pts = [(flat[2 * i], flat[2 * i + 1]) for i in range(n)]
        edges = [(pts[i], pts[(i + 1) % n]) for i in range(n)]
        zs = [p[1] for p in pts]
        rz0 = max(0, int((min(zs) - z0) / mask_cell))
        rz1 = min(mh - 1, int((max(zs) - z0) / mask_cell))
        for row in range(rz0, rz1 + 1):
            sz = z0 + (row + 0.5) * mask_cell
            xs = []
            for (ax, az), (bx, bz) in edges:
                if (az > sz) != (bz > sz):
                    xs.append(ax + (sz - az) * (bx - ax) / (bz - az))
            xs.sort()
            for k in range(0, len(xs) - 1, 2):
                cs = max(0, int(math.ceil((xs[k] - x0) / mask_cell - 0.5)))
                ce = min(mw - 1, int(math.floor((xs[k + 1] - x0) / mask_cell - 0.5)))
                for col in range(cs, ce + 1):
                    wet[row * mw + col] = 1

    # signed distance transform (chamfer 3-4), positive in water
    INF = 1 << 20
    dist = [0 if wet[i] else INF for i in range(mw * mh)]
    for row in range(mh):
        for col in range(mw):
            i = row * mw + col
            d = dist[i]
            if col > 0:
                d = min(d, dist[i - 1] + 3)
            if row > 0:
                d = min(d, dist[i - mw] + 3)
                if col > 0:
                    d = min(d, dist[i - mw - 1] + 4)
                if col < mw - 1:
                    d = min(d, dist[i - mw + 1] + 4)
            dist[i] = d
    for row in range(mh - 1, -1, -1):
        for col in range(mw - 1, -1, -1):
            i = row * mw + col
            d = dist[i]
            if col < mw - 1:
                d = min(d, dist[i + 1] + 3)
            if row < mh - 1:
                d = min(d, dist[i + mw] + 3)
                if col < mw - 1:
                    d = min(d, dist[i + mw + 1] + 4)
                if col > 0:
                    d = min(d, dist[i + mw - 1] + 4)
            dist[i] = d
    for i in range(mw * mh):
        dist[i] = min(dist[i] / 3.0 * mask_cell, 2000.0)

    pixel = bytearray(mw * mh)
    for i in range(mw * mh):
        signed = dist[i] if wet[i] else -dist[i]
        pixel[i] = int(max(0, min(255, round(127.5 + signed / 2000.0 * 127.0))))

    def png_gray(width, height, data):
        raw = b"".join(b"\x00" + bytes(data[y * width:(y + 1) * width]) for y in range(height))

        def chunk(tag, payload):
            return (struct.pack(">I", len(payload)) + tag + payload
                    + struct.pack(">I", zlib.crc32(tag + payload) & 0xFFFFFFFF))
        ihdr = struct.pack(">IIBBBBB", width, height, 8, 0, 0, 0, 0)
        return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr)
                + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))

    packed = bytearray((len(wet) + 7) // 8)
    for i, v in enumerate(wet):
        if v:
            packed[i >> 3] |= 1 << (i & 7)

    mask = {
        "origin": [x0, z0],
        "size": [mw, mh],
        "cell": mask_cell,
        "bits": base64.b64encode(bytes(packed)).decode("ascii"),
    }
    stats = {"water_cells": int(sum(wet)), "mask_cells": mw * mh}
    return mask, png_gray(mw, mh, pixel), stats


def main():
    if len(sys.argv) < 4:
        print(__doc__)
        return 1
    raw_path, coast_path, out_path = sys.argv[1], sys.argv[2], sys.argv[3]
    elements = read_elements(raw_path)

    roads, buildings, water, green, piers, rails = [], [], [], [], [], []
    land_pts = []

    for el in elements:
        tags = el.get("tags") or {}
        geom = el.get("geometry")
        if not geom or len(geom) < 2:
            continue
        pts = [project(g["lat"], g["lon"]) for g in geom]

        if "highway" in tags:
            cls = ROAD_CLASS.get(tags["highway"])
            if cls is None:
                continue
            if num(tags.get("lanes")):
                w = num(tags["lanes"]) * 3.3 + 1.4
            elif tags.get("width"):
                w = num(tags.get("width"), DEFAULT_WIDTH[cls])
            else:
                w = DEFAULT_WIDTH[cls]
            w = max(3.0, min(30.0, w))
            bridge = 1 if tags.get("bridge") not in (None, "no", "") else 0
            surface = (tags.get("surface") or "").lower()
            surf = 0
            if surface in ("gravel", "unpaved", "dirt", "ground", "compacted", "fine_gravel"):
                surf = 1
            elif surface in ("concrete", "concrete:plates"):
                surf = 2
            roads.append({
                "p": pack(pts, 0.7),
                "w": int(round(w * 10)),
                "c": cls,
                "s": surf,
                "b": bridge,
                "one": 1 if tags.get("oneway") in ("yes", "true", "1", "-1") else 0,
                "n": (tags.get("name") or "")[:48],
            })
            land_pts.extend(pts[::6])
        elif "building" in tags:
            if poly_area(pts) < 28.0:
                continue
            kind = building_kind(tags)
            flat = pack(pts, 0.45)
            if len(flat) < 8:
                continue
            buildings.append({"p": flat, "h": int(round(building_height(tags, kind) * 10)), "k": kind})
            land_pts.append(poly_centroid(pts))
        elif tags.get("natural") == "water" or tags.get("water") in WATER:
            flat = pack(pts, 0.9)
            if len(flat) >= 8:
                water.append(flat)
        elif tags.get("man_made") == "pier":
            flat = pack(pts, 0.7)
            if len(flat) >= 8:
                piers.append({"p": flat, "h": 20})
                land_pts.append(poly_centroid(pts))
        elif "landuse" in tags:
            codes = {"industrial": 1, "commercial": 2, "retail": 3, "residential": 4,
                     "port": 1, "railway": 6, "cemetery": 5, "grass": 7,
                     "recreation_ground": 7, "village_green": 7, "park": 7}
            if tags["landuse"] in codes:
                flat = pack(pts, 1.2)
                if len(flat) >= 8:
                    green.append({"p": flat, "k": codes[tags["landuse"]]})
        elif "leisure" in tags and tags["leisure"] in (
                "park", "garden", "golf_course", "pitch", "nature_reserve",
                "recreation_ground", "playground"):
            flat = pack(pts, 1.2)
            if len(flat) >= 8:
                green.append({"p": flat, "k": 7})
        elif "railway" in tags and tags["railway"] in ("rail", "light_rail", "tram", "preserved"):
            rails.append(pack(pts, 0.9))

    xs = [v for r in roads for v in r["p"][0::2]] or [0]
    zs = [v for r in roads for v in r["p"][1::2]] or [0]
    bbox = [min(xs), min(zs), max(xs), max(zs)]

    clip_rect = (bbox[0] - 1200, bbox[1] - 1200, bbox[2] + 1200, bbox[3] + 1200)
    bay_count = read_water_relations(coast_path, clip_rect, water)
    water_mask, water_png, water_stats = bake_water(water, clip_rect)
    water_stats["bay_polygons"] = bay_count
    out_dir = os.path.dirname(os.path.abspath(out_path))
    with open(os.path.join(out_dir, "water_distance.png"), "wb") as f:
        f.write(water_png)
    print("water:", water_stats)

    out = {
        "meta": {
            "name": "Port Melbourne",
            "origin": [LAT0, LON0],
            "attribution": "Map data (c) OpenStreetMap contributors, ODbL 1.0",
            "bounds": bbox,
            "counts": {"roads": len(roads), "buildings": len(buildings), "water": len(water),
                       "green": len(green), "piers": len(piers), "rails": len(rails)},
        },
        "water_mask": water_mask,
        "water_sdf": {
            "file": "res://world/water_distance.png",
            "origin": water_mask["origin"],
            "size": water_mask["size"],
            "cell": water_mask["cell"],
            "range": 2000.0,
        },
        "roads": roads,
        "buildings": buildings,
        "water": water,
        "green": green,
        "piers": piers,
        "rails": rails,
    }
    with open(out_path, "w") as f:
        json.dump(out, f, separators=(",", ":"))
    print("counts:", out["meta"]["counts"])
    print("size: %.1f MB" % (os.path.getsize(out_path) / 1e6))
    print("bbox dm (xmin,zmin,xmax,zmax):", bbox)
    return 0


if __name__ == "__main__":
    sys.exit(main())
