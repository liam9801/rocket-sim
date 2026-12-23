#!/usr/bin/env python3
"""Convert an OpenStreetMap (Overpass API) extract into a compact, game-ready
world description for Port Melbourne: Drive.

Usage:
    python3 tools/convert_osm.py <osm_raw.json> <osm_coast.json> <out.json> [osm_pois.json]

Input: Overpass `out geom;` JSON for highways, walking paths, barriers,
buildings, water, piers, railways and landuse (see tools/fetch_world.sh), a coastline extract, and an
optional `out tags center;` extract of named amenities, shops, tourism,
historic, leisure, healthcare and transport places. Output units: decimetres
(int) in a local metric frame,
+x east, +z south, y up.
"""
import json, math, os, random, re, sys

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

# Walking paths: 0 paved footway, 1 earth track, 2 cycleway, 3 steps, 4 paved plaza.
PATH_KINDS = {"footway": 0, "path": 1, "cycleway": 2, "steps": 3, "pedestrian": 4, "bridleway": 1}
PATH_WIDTH = {"footway": 1.8, "path": 1.5, "cycleway": 2.2, "steps": 2.0, "pedestrian": 3.2, "bridleway": 2.0}
# Street barriers: 0 timber fence, 1 masonry wall, 2 hedge, 3 guard rail, 4 metal fence.
BARRIER_KINDS = {
    "fence": 0, "gate": 4, "yes": 0, "line": 0, "wall": 1, "retaining_wall": 1,
    "hedge": 2, "planter": 2, "guard_rail": 3, "handrail": 3, "rope": 3, "chain": 4,
}

# Named colours used by OSM building:colour / roof:colour tags (keys are compact
# lower-case, without spaces, dashes or underscores).
NAMED_COLORS = {
    "white": 0xF2F0EA, "offwhite": 0xEDE9DD, "ivory": 0xEEE8D8,
    "black": 0x1C1C1E, "grey": 0x8A8C8E, "gray": 0x8A8C8E,
    "lightgrey": 0xC8C9C9, "lightgray": 0xC8C9C9,
    "darkgrey": 0x4A4C4E, "darkgray": 0x4A4C4E,
    "silver": 0xC0C2C4, "charcoal": 0x36383A, "slate": 0x5E666E,
    "brown": 0x7A5538, "darkbrown": 0x4A3222, "tan": 0xC2A27A,
    "redbrick": 0x9A4A34, "brickred": 0x9A4A34, "brick": 0x9A4A34,
    "red": 0xA33A2C, "darkred": 0x6E221C, "maroon": 0x5E2424,
    "terracotta": 0xB85A38, "orange": 0xC97A3A, "rust": 0x8A4A2A,
    "yellow": 0xD8B24A, "gold": 0xC9A54A, "cream": 0xE8DCC0,
    "beige": 0xD6C6A8, "sandstone": 0xCBB590, "buff": 0xD2B98A,
    "stone": 0xB6AD98, "concrete": 0xA8A6A0,
    "blue": 0x5A7FA6, "lightblue": 0x9AB8D0, "darkblue": 0x334A66,
    "navy": 0x2A3A52, "skyblue": 0x8FB6D2,
    "green": 0x5A7A5A, "darkgreen": 0x3A5A42, "seagreen": 0x4A8A78,
    "sage": 0x8A9A80, "pink": 0xD2A0A0, "purple": 0x7A6A8A,
    "timber": 0x8A6A48, "wood": 0x8A6A48,
}


def parse_color(value):
    """OSM colour tag -> 0xRRGGBB, or None when missing / not a colour."""
    if not value:
        return None
    raw = str(value).strip().lower()
    key = raw.replace(" ", "").replace("_", "").replace("-", "")
    if key in ("glass", "transparent", "none", ""):
        return None
    if key in NAMED_COLORS:
        return NAMED_COLORS[key]
    h = raw.lstrip("#")
    if len(h) == 3 and all(c in "0123456789abcdef" for c in h):
        h = "".join(c * 2 for c in h)
    if len(h) == 6 and all(c in "0123456789abcdef" for c in h):
        return int(h, 16)
    return None


def material_code(tags):
    raw = (tags.get("building:material") or "").strip().lower()
    if not raw:
        return 0
    if "glass" in raw:
        return 5
    if "brick" in raw:
        return 1
    if any(w in raw for w in ("wood", "weatherboard", "timber", "board")):
        return 3
    if any(w in raw for w in ("metal", "steel", "iron", "alumin", "zinc", "clad")):
        return 4
    if any(w in raw for w in ("stone", "limestone", "sandstone", "bluestone", "slate")):
        return 6
    if any(w in raw for w in ("concrete", "render", "plaster", "masonry", "stucco", "cement")):
        return 2
    return 0


def roof_shape_code(tags):
    raw = (tags.get("roof:shape") or "").strip().lower()
    if not raw:
        return 0
    if raw in ("flat", "skillion"):
        return 6 if raw == "skillion" else 1
    if raw in ("gabled", "saltbox", "double_saltbox", "gabled_row"):
        return 2
    if raw in ("hipped", "side_hipped", "hipped-and-gabled", "half-hipped"):
        return 3
    if raw == "pyramidal":
        return 4
    if raw == "gambrel":
        return 5
    if raw in ("round", "dome", "cone", "onion", "sawtooth"):
        return 7
    return 0


def clean_name(value, limit=46):
    if not value:
        return ""
    name = " ".join(str(value).split())
    if len(name) > limit:
        name = name[:limit].rstrip()
    return name


STREET_TYPES = {
    "street", "st", "road", "rd", "avenue", "ave", "av", "parade", "pde",
    "drive", "dr", "lane", "ln", "place", "pl", "court", "ct", "terrace",
    "tce", "boulevard", "blvd", "highway", "hwy", "way", "crescent", "cres",
    "close", "esplanade", "esp", "circuit", "cct", "grove", "square", "sq",
    "quay", "mews", "walk", "row", "alley", "arcade",
}
DIRECTIONS = {"north", "south", "east", "west"}
NUMBER_WORDS = {
    "one", "two", "three", "four", "five", "six", "seven", "eight",
    "nine", "ten", "eleven", "twelve", "thirteen", "fourteen", "fifteen",
    "sixteen", "seventeen", "eighteen", "nineteen", "twenty",
}


def _name_words(value):
    return " ".join(str(value).lower().replace(".", " ").split())


def street_name_keys(names):
    """Spaced and compact street names, with and without the street type."""
    keys = set()
    for value in names:
        words = _name_words(value).split()
        if not words:
            continue
        variants = [" ".join(words), "".join(words)]
        if len(words) > 1 and words[-1] in STREET_TYPES:
            variants += [" ".join(words[:-1]), "".join(words[:-1])]
        keys.update(variants)
    return keys


def is_address_like(name, street_keys):
    """True when a building name is only a street address, e.g. '101 Collins St'."""
    raw = _name_words(name)
    if raw.startswith("no "):
        raw = raw[3:]
    raw = re.sub(r"\s*\([^)]*\)\s*$", "", raw)
    raw = re.sub(r"\s+(?:car\s?park|carpark)$", "", raw)
    parts = raw.split()
    if len(parts) < 2:
        return False
    lead = parts[0]
    if lead not in NUMBER_WORDS and not re.match(r"^\d+[a-z]?(?:[-/]\d+[a-z]?)?$", lead):
        return False
    words = parts[1:]
    if len(words) > 1 and words[-1] in DIRECTIONS:
        words = words[:-1]
    if words[-1] in STREET_TYPES:
        return True
    base = " ".join(words)
    return base in street_keys or base.replace(" ", "") in street_keys


# Real places from OSM: tag -> {value: POI code}. Codes are shared with
# scripts/world/world_data.gd (0 landmark, 1 pub, 2 bar, 3 restaurant, 4 cafe,
# 5 shop, 6 school, 7 civic, 8 worship, 9 arts, 10 hotel, 11 historic,
# 12 tram/train stop, 13 ferry, 14 park, 15 sport, 16 health, 17 fuel,
# 18 named building).
POI_TAGS = {
    "amenity": {
        "pub": 1, "bar": 2, "biergarten": 2,
        "restaurant": 3, "fast_food": 3, "food_court": 3,
        "cafe": 4, "ice_cream": 4,
        "school": 6, "university": 6, "college": 6, "kindergarten": 6, "childcare": 6,
        "library": 7, "townhall": 7, "community_centre": 7, "police": 7,
        "fire_station": 7, "post_office": 7, "social_facility": 7,
        "place_of_worship": 8,
        "theatre": 9, "cinema": 9, "arts_centre": 9,
        "marketplace": 5, "ferry_terminal": 13,
        "hospital": 16, "clinic": 16, "doctors": 16, "dentist": 16,
        "fuel": 17,
    },
    "tourism": {
        "hotel": 10, "hostel": 10, "motel": 10, "guest_house": 10,
        "attraction": 0, "viewpoint": 0, "artwork": 11,
        "museum": 9, "gallery": 9, "information": 7,
    },
    "historic": {"memorial": 11, "monument": 11, "landmark": 11, "ruins": 11},
    "railway": {"station": 12, "halt": 12, "tram_stop": 12},
    "public_transport": {"station": 12, "ferry_terminal": 13},
    "leisure": {
        "park": 14, "garden": 14, "nature_reserve": 14,
        "marina": 15, "sports_centre": 15, "stadium": 15, "golf_course": 15,
    },
    "shop": {
        "supermarket": 5, "convenience": 5, "bakery": 5, "alcohol": 5,
        "deli": 5, "butcher": 5, "seafood": 5, "greengrocer": 5,
        "grocery": 5, "pastry": 5, "confectionery": 5,
        "department_store": 5, "mall": 5,
    },
    "healthcare": {"doctor": 16, "dentist": 16, "clinic": 16, "hospital": 16, "pharmacy": 16},
}
# Smaller wins when two places share a name close together (e.g. a pub that is
# mapped both as a node and as its building way).
POI_PRIORITY = {
    13: 0, 12: 1, 6: 2, 7: 3, 8: 4, 9: 5, 10: 6, 14: 7, 15: 8, 16: 9, 17: 10,
    11: 11, 0: 12, 1: 13, 2: 14, 3: 15, 4: 16, 5: 17, 18: 18,
}


def poi_lookup(tags):
    for key in ("railway", "public_transport", "amenity", "tourism", "historic", "leisure", "shop", "healthcare"):
        value = (tags.get(key) or "").strip().lower()
        code = POI_TAGS.get(key, {}).get(value)
        if code is not None:
            return code, POI_PRIORITY[code]
    return None


def add_poi(rows, x, z, name, code, prio):
    rows.append((x, z, name, code, prio))


def build_pois(pois_path, named_piers, named_green, named_buildings):
    """Named real places: POI extract + named piers, parks and buildings."""
    rows = []
    if pois_path and os.path.exists(pois_path):
        try:
            elements = read_elements(pois_path)
        except Exception as exc:
            print("pois: could not read %s: %s" % (pois_path, exc))
            elements = []
        for el in elements:
            tags = el.get("tags") or {}
            name = clean_name(tags.get("name"))
            if not name:
                continue
            hit = poi_lookup(tags)
            if hit is None:
                continue
            lat, lon = el.get("lat"), el.get("lon")
            if lat is None or lon is None:
                c = el.get("center") or {}
                lat, lon = c.get("lat"), c.get("lon")
            if lat is None or lon is None:
                continue
            x, z = project(lat, lon)
            add_poi(rows, x, z, name, hit[0], hit[1])
    for (x, z), name in named_piers:
        add_poi(rows, x, z, name, 0, 0.5)
    for (x, z), name in named_green:
        add_poi(rows, x, z, name, 14, POI_PRIORITY[14])
    for (x, z), name in named_buildings:
        add_poi(rows, x, z, name, 18, POI_PRIORITY[18])
    # Sort by priority first so smaller priority numbers win when two places
    # share a name close together (e.g. a pub node and its building way).
    rows.sort(key=lambda r: (r[4], r[2].lower(), r[0], r[1]))
    kept, by_name = [], {}
    for x, z, name, code, prio in rows:
        key = name.lower()
        if any(math.hypot(x - x2, z - z2) < 45.0 for x2, z2 in by_name.get(key, [])):
            continue
        kept.append((x, z, name, code, prio))
        by_name.setdefault(key, []).append((x, z))
    return [
        {"p": [int(round(x * 10)), int(round(z * 10))], "n": name, "c": code}
        for x, z, name, code, _prio in kept
    ]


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


def roof_rise(shape, short_span):
    """Height a pitched roof adds above the eaves, in metres."""
    if shape in (2, 3, 4, 5):
        return min(max(short_span * 0.30, 0.9), 3.2)
    if shape == 6:
        return min(max(short_span * 0.20, 0.6), 2.2) * 0.6
    return 0.0


def estimate_eaves_height(kind, area, rng):
    """Plausible eaves (wall-top) height for a building with no height or
    level tags: by building kind and real footprint area. Australian
    storey heights (~2.7-3.1 m floor-to-floor) drive the bands."""
    r = rng.random
    if kind == 1:  # houses, terraces, apartments
        if area < 90:
            return 5.2 + r() * 1.8
        if area < 180:
            return 5.4 + r() * 2.4
        if area < 350:
            return 6.0 + r() * 2.8
        if area < 1200:
            return 7.0 + r() * 5.0
        return 11.0 + r() * 13.0
    if kind == 2:  # industrial
        base = 5.0 + r() * 3.0
        if area > 1500:
            base += 1.5 + r() * 2.5
        return base
    if kind == 3:  # commercial
        if area < 300:
            return 4.0 + r() * 1.8
        return 5.2 + r() * 3.6
    if kind == 4:  # civic
        if area < 800:
            return 5.8 + r() * 4.6
        return 7.5 + r() * 6.0
    if kind == 5:  # garages, sheds, huts
        if area < 120:
            return 2.6 + r() * 1.3
        return 3.1 + r() * 1.7
    # kind 0: generic building=yes (mostly houses and small blocks)
    if area < 40:
        return 2.7 + r() * 1.1
    if area < 90:
        return 4.4 + r() * 2.0
    if area < 200:
        return 5.2 + r() * 2.4
    if area < 500:
        return 5.8 + r() * 3.0
    if area < 1500:
        return 6.4 + r() * 4.0
    return 7.5 + r() * 7.5


def estimate_roof_shape(kind, area, aspect, rng):
    """Plausible roof shape code for an untagged building, following real
    Port Melbourne stock: gabled/hipped houses, flat blocks and shops,
    skillion sheds and factory roofs on big industrial footprints."""
    r = rng.random()
    if kind == 5:
        return 6 if r < 0.45 else (2 if r < 0.75 else 1)
    if kind == 2:
        if area > 800 and r < 0.18:
            return 7
        if r < 0.52:
            return 1
        if r < 0.72:
            return 6
        if r < 0.90:
            return 2
        return 1
    if kind == 3:
        if r < 0.78:
            return 1
        if r < 0.88:
            return 6
        return 2
    if kind == 4:
        if r < 0.40:
            return 2
        if r < 0.65:
            return 3
        if r < 0.85:
            return 4
        return 1
    if kind == 1:
        if area < 200:
            if aspect >= 1.3:
                return 2 if r < 0.60 else 3
            return 3 if r < 0.60 else (2 if r < 0.85 else 1)
        if area < 600:
            if r < 0.45:
                return 1
            if r < 0.75:
                return 3
            if r < 0.90:
                return 2
            return 6
        return 1 if r < 0.70 else (3 if r < 0.90 else 2)
    # kind 0 generic
    if area < 200:
        if aspect >= 1.3:
            return 2 if r < 0.55 else 3
        return 3 if r < 0.55 else (2 if r < 0.80 else (6 if r < 0.90 else 1))
    if area < 600:
        if r < 0.50:
            return 1
        if r < 0.72:
            return 3
        if r < 0.88:
            return 2
        return 6
    return 1 if r < 0.62 else (3 if r < 0.82 else (2 if r < 0.92 else 6))


def building_height(tags, kind, area=0.0, short_span=0.0, shape=0, rng=None):
    """Eaves (wall-top) height in metres -- the height the game builds
    walls to. A real OSM `height` tag is total height, so pitched roofs
    lose their rise; level counts give honest storey heights."""
    h = num(tags.get("height"))
    if h is not None and 1.5 < h < 300:
        return max(h - roof_rise(shape, short_span), 2.3)
    lv = num(tags.get("building:levels"))
    if lv is not None and 0.5 < lv < 90:
        roof = num(tags.get("roof:levels"), 0.0) or 0.0
        return 3.1 * lv + 0.4 + roof * 2.6
    if rng is None:
        rng = random.Random(12345)
    return estimate_eaves_height(kind, area, rng)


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
    pois_path = sys.argv[4] if len(sys.argv) > 4 else ""
    elements = read_elements(raw_path)

    roads, buildings, water, green, piers, rails = [], [], [], [], [], []
    barriers, paths = [], []
    named_piers, named_green, named_buildings = [], [], []
    street_names = []
    land_pts = []

    for el in elements:
        tags = el.get("tags") or {}
        geom = el.get("geometry")
        if not geom or len(geom) < 2:
            continue
        pts = [project(g["lat"], g["lon"]) for g in geom]

        if "highway" in tags:
            hw = tags["highway"]
            if hw in PATH_KINDS and tags.get("area") != "yes":
                pkind = PATH_KINDS[hw]
                if pkind == 1 and (tags.get("surface") or "").lower() in (
                        "asphalt", "concrete", "paved", "sealed", "paving_stones"):
                    pkind = 0
                pw = num(tags.get("width"), PATH_WIDTH.get(hw, 1.8)) or PATH_WIDTH.get(hw, 1.8)
                pw = max(1.0, min(6.0, pw))
                flat = pack(pts, 1.0)
                if len(flat) >= 4:
                    paths.append({"p": flat, "w": int(round(pw * 10)), "k": pkind})
                continue
            cls = ROAD_CLASS.get(hw)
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
            road_name = tags.get("name") or ""
            if road_name:
                street_names.append(road_name)
            roads.append({
                "p": pack(pts, 0.7),
                "w": int(round(w * 10)),
                "c": cls,
                "s": surf,
                "b": bridge,
                "one": 1 if tags.get("oneway") in ("yes", "true", "1", "-1") else 0,
                "n": road_name[:48],
            })
            land_pts.extend(pts[::6])
        elif "building" in tags:
            area_b = poly_area(pts)
            if area_b < 28.0:
                continue
            kind = building_kind(tags)
            flat = pack(pts, 0.45)
            if len(flat) < 8:
                continue
            centroid = poly_centroid(pts)
            xs_b = [pt[0] for pt in pts]
            zs_b = [pt[1] for pt in pts]
            span_xb = max(xs_b) - min(xs_b)
            span_zb = max(zs_b) - min(zs_b)
            short_span_b = min(span_xb, span_zb)
            aspect_b = max(span_xb, span_zb) / max(short_span_b, 0.1)
            seed_b = ((int(round(centroid[0] * 10)) * 73856093)
                      ^ (int(round(centroid[1] * 10)) * 19349663)
                      ^ (kind * 83492791) ^ (int(area_b) * 2971215073))
            rng_b = random.Random(seed_b & 0x7FFFFFFF)
            # Real roof:shape tag wins; otherwise a kind/area-based estimate
            # keeps every building's shape plausible for Port Melbourne.
            shape_b = roof_shape_code(tags)
            if not shape_b:
                shape_b = estimate_roof_shape(kind, area_b, aspect_b, rng_b)
            b = {"p": flat,
                 "h": int(round(building_height(tags, kind, area_b, short_span_b, shape_b, rng_b) * 10)),
                 "k": kind, "rs": shape_b}
            # Real tags from OSM: wall and roof colour and material.
            # (Run tools/accuracy_pass.py afterwards to bake colours for
            # the untagged majority from the same kind-based palettes.)
            wall_col = parse_color(tags.get("building:colour"))
            if wall_col is not None:
                b["bc"] = wall_col
            roof_col = parse_color(tags.get("roof:colour"))
            if roof_col is not None:
                b["rc"] = roof_col
            mat = material_code(tags)
            if mat:
                b["bm"] = mat
            addr_street = clean_name(tags.get("addr:street"), 80)
            if addr_street:
                street_names.append(addr_street)
            bname = clean_name(tags.get("name"), 44)
            if bname:
                low = bname.lower()
                generic = low.startswith("building ") or low in ("shed", "garage", "toilet", "shelter")
                if len(bname) >= 3 and not generic:
                    named_buildings.append((centroid, bname))
            buildings.append(b)
            land_pts.append(centroid)
        elif tags.get("natural") == "water" or tags.get("water") in WATER:
            flat = pack(pts, 0.9)
            if len(flat) >= 8:
                water.append(flat)
        elif tags.get("man_made") == "pier":
            flat = pack(pts, 0.7)
            if len(flat) >= 8:
                pier = {"p": flat, "h": 20}
                pname = clean_name(tags.get("name"), 44)
                centroid = poly_centroid(pts)
                if pname:
                    named_piers.append((centroid, pname))
                piers.append(pier)
                land_pts.append(centroid)
        elif tags.get("barrier") in BARRIER_KINDS:
            bkind = BARRIER_KINDS[tags["barrier"]]
            mat = (tags.get("material") or tags.get("fence_type") or "").lower()
            if bkind == 0 and any(w in mat for w in ("metal", "steel", "iron", "wire", "chain", "alumin")):
                bkind = 4
            flat = pack(pts, 0.9)
            if len(flat) >= 4:
                entry = {"p": flat, "k": bkind}
                bh = num(tags.get("height"), 0.0) or 0.0
                if 0.6 <= bh <= 3.5:
                    entry["h"] = int(round(bh * 10))
                barriers.append(entry)
        elif "landuse" in tags:
            codes = {"industrial": 1, "commercial": 2, "retail": 3, "residential": 4,
                     "port": 1, "railway": 6, "cemetery": 5, "grass": 7,
                     "recreation_ground": 7, "village_green": 7, "park": 7}
            if tags["landuse"] in codes:
                flat = pack(pts, 1.2)
                if len(flat) >= 8:
                    gkind = codes[tags["landuse"]]
                    entry = {"p": flat, "k": gkind}
                    gname = clean_name(tags.get("name"), 44)
                    if gname and gkind in (5, 7):
                        named_green.append((poly_centroid(pts), gname))
                    green.append(entry)
        elif "leisure" in tags and tags["leisure"] in (
                "park", "garden", "golf_course", "pitch", "nature_reserve",
                "recreation_ground", "playground"):
            flat = pack(pts, 1.2)
            if len(flat) >= 8:
                entry = {"p": flat, "k": 7}
                gname = clean_name(tags.get("name"), 44)
                if gname and tags["leisure"] in ("park", "garden", "nature_reserve", "golf_course"):
                    named_green.append((poly_centroid(pts), gname))
                green.append(entry)
        elif "railway" in tags and tags["railway"] in ("rail", "light_rail", "tram", "preserved"):
            rails.append(pack(pts, 0.9))

    # Named buildings go on the map as places, but street-address-only names
    # add no venue information, so leave them out.
    street_keys = street_name_keys(street_names)
    named_buildings = [(c, n) for c, n in named_buildings if not is_address_like(n, street_keys)]

    xs = [v for r in roads for v in r["p"][0::2]] or [0]
    zs = [v for r in roads for v in r["p"][1::2]] or [0]
    bbox = [min(xs), min(zs), max(xs), max(zs)]

    clip_rect = (bbox[0] - 1200, bbox[1] - 1200, bbox[2] + 1200, bbox[3] + 1200)
    bay_count = read_water_relations(coast_path, clip_rect, water)
    water_mask, water_png, water_stats = bake_water(water, clip_rect)
    water_stats["bay_polygons"] = bay_count
    pois = build_pois(pois_path, named_piers, named_green, named_buildings)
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
            "height_model": "eaves-v2",
            "counts": {"roads": len(roads), "buildings": len(buildings), "water": len(water),
                       "green": len(green), "piers": len(piers), "rails": len(rails),
                       "barriers": len(barriers), "paths": len(paths), "pois": len(pois)},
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
        "pois": pois,
        "water": water,
        "green": green,
        "piers": piers,
        "rails": rails,
        "barriers": barriers,
        "paths": paths,
    }
    with open(out_path, "w") as f:
        json.dump(out, f, separators=(",", ":"))
    print("counts:", out["meta"]["counts"])
    print("size: %.1f MB" % (os.path.getsize(out_path) / 1e6))
    print("bbox dm (xmin,zmin,xmax,zmax):", bbox)
    return 0


if __name__ == "__main__":
    sys.exit(main())
