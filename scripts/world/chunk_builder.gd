class_name ChunkBuilder
extends RefCounted
## Builds the merged render geometry for one 256 m world chunk and returns the
## building colliders that belong to it. Everything is generated from OSM data.

const ROAD_Y: float = 0.12
const WALK_Y: float = 0.26
const GREEN_Y: float = 0.035
const RAIL_Y: float = 0.07
const PIER_Y: float = 0.18
const PARAPET: float = 0.55
const TREE_SPACING: float = 10.5
const TREE_CHANCE: float = 0.58
const TREE_EDGE: float = 1.6
const MAX_TREES_PER_CHUNK: int = 28
const SHOP_PITCH: float = 3.6
const BALCONY_MIN_HEIGHT: float = 11.0
const PATH_Y: float = 0.085
## Low concrete kerb along the edge of parks and gardens (same as WorldData.KERB_Y).
const KERB_Y: float = 0.15
const KERB_WIDTH: float = 0.34
const KERB_COLOR: Color = Color(0.62, 0.61, 0.58)
const MAX_STREET_TREES: int = 8
const GRASS_SPACING: float = 5.5
const GRASS_CHANCE: float = 0.30
const SHRUB_CHANCE: float = 0.008
const MAX_GRASS_TUFTS: int = 56
const MAX_SHRUBS: int = 5
## Street lamps on the footpath edge of streets with footpaths (class 2-5).
const MAX_STREET_LAMPS: int = 8
const LAMP_SPACING: float = 34.0
const LAMP_CHANCE: float = 0.62
const CATSEYE_SPACING: float = 9.0
const CATSEYE_EDGE_SPACING: float = 18.0
const LAMP_HEIGHT: float = 6.3
const LAMP_ARM: float = 1.55
const LAMP_POOL_ALONG: float = 4.2
const LAMP_POOL_ACROSS: float = 3.2

# Wall colour palettes give every building its own paint job instead of one
# fixed colour per kind (GTA-style street variety, no texture files).
const HOUSE_PALETTE: Array[Color] = [
	Color(0.64, 0.38, 0.30),  # red brick
	Color(0.84, 0.78, 0.67),  # cream render
	Color(0.74, 0.76, 0.77),  # pale weatherboard
	Color(0.78, 0.69, 0.55),  # warm tan
	Color(0.89, 0.88, 0.84),  # white
	Color(0.47, 0.32, 0.26),  # dark brick
	Color(0.63, 0.69, 0.73),  # blue-grey
	Color(0.52, 0.55, 0.44),  # sage
]
const APARTMENT_PALETTE: Array[Color] = [
	Color(0.80, 0.72, 0.60),  # sandstone render
	Color(0.72, 0.71, 0.68),  # concrete
	Color(0.56, 0.35, 0.28),  # brick
	Color(0.86, 0.85, 0.81),  # white render
	Color(0.40, 0.45, 0.50),  # slate
	Color(0.62, 0.60, 0.55),
]
const COMMERCIAL_PALETTE: Array[Color] = [
	Color(0.71, 0.71, 0.69),  # concrete
	Color(0.80, 0.75, 0.63),  # sandstone
	Color(0.55, 0.35, 0.28),  # brick
	Color(0.30, 0.33, 0.38),  # dark modern
	Color(0.36, 0.46, 0.56),  # blue glass
	Color(0.84, 0.84, 0.82),  # white cladding
	Color(0.66, 0.62, 0.54),
]
const INDUSTRIAL_PALETTE: Array[Color] = [
	Color(0.60, 0.62, 0.64),  # metal cladding
	Color(0.72, 0.70, 0.64),  # cream
	Color(0.48, 0.50, 0.52),  # dark grey
	Color(0.66, 0.56, 0.46),  # tan
	Color(0.42, 0.48, 0.52),  # blue steel
]
const AWNING_PALETTE: Array[Color] = [
	Color(0.58, 0.12, 0.12),
	Color(0.12, 0.34, 0.22),
	Color(0.10, 0.20, 0.42),
	Color(0.74, 0.56, 0.12),
	Color(0.10, 0.42, 0.46),
	Color(0.42, 0.10, 0.28),
]
const SIGN_PALETTE: Array[Color] = [
	Color(0.06, 0.28, 0.17),
	Color(0.48, 0.10, 0.08),
	Color(0.08, 0.18, 0.38),
	Color(0.64, 0.46, 0.10),
	Color(0.86, 0.84, 0.78),
	Color(0.10, 0.10, 0.11),
]
# Palettes picked by a real OSM building:material tag.
const BRICK_PALETTE: Array[Color] = [
	Color(0.64, 0.38, 0.30),
	Color(0.47, 0.32, 0.26),
	Color(0.56, 0.33, 0.24),
	Color(0.70, 0.46, 0.34),
	Color(0.76, 0.70, 0.62),
]
const RENDER_PALETTE: Array[Color] = [
	Color(0.84, 0.80, 0.72),
	Color(0.88, 0.87, 0.83),
	Color(0.76, 0.75, 0.72),
	Color(0.80, 0.72, 0.60),
	Color(0.70, 0.71, 0.69),
]
const WEATHERBOARD_PALETTE: Array[Color] = [
	Color(0.86, 0.85, 0.81),
	Color(0.78, 0.69, 0.55),
	Color(0.74, 0.76, 0.77),
	Color(0.89, 0.88, 0.84),
	Color(0.63, 0.69, 0.73),
	Color(0.52, 0.55, 0.44),
]
const METAL_PALETTE: Array[Color] = [
	Color(0.60, 0.62, 0.64),
	Color(0.72, 0.70, 0.64),
	Color(0.48, 0.50, 0.52),
	Color(0.66, 0.56, 0.46),
	Color(0.42, 0.48, 0.52),
]
const GLASS_PALETTE: Array[Color] = [
	Color(0.36, 0.46, 0.56),
	Color(0.30, 0.33, 0.38),
	Color(0.43, 0.55, 0.65),
	Color(0.25, 0.32, 0.40),
]
const STONE_PALETTE: Array[Color] = [
	Color(0.80, 0.72, 0.60),
	Color(0.78, 0.77, 0.72),
	Color(0.72, 0.68, 0.60),
	Color(0.84, 0.82, 0.76),
]
# Same values as roof_palette() in shaders/building.gdshader, used to pick the
# closest roof finish when OSM has a real roof:colour tag.
const ROOF_STYLE_COLORS: Array[Color] = [
	Color(0.55, 0.27, 0.16),  # 0 terracotta tile
	Color(0.33, 0.34, 0.36),  # 1 slate grey
	Color(0.35, 0.26, 0.18),  # 2 brown tile
	Color(0.17, 0.18, 0.19),  # 3 charcoal
	Color(0.62, 0.64, 0.63),  # 4 pale metal
	Color(0.44, 0.21, 0.13),  # 5 dark terracotta
	Color(0.27, 0.27, 0.26),  # 6 flat membrane
]

var road_st: SurfaceTool = SurfaceTool.new()
var flat_st: SurfaceTool = SurfaceTool.new()
var building_st: SurfaceTool = SurfaceTool.new()
## Additive lamp light pools and lamp lenses (faded by night in the shader).
var glow_st: SurfaceTool = SurfaceTool.new()
var colliders: Array[Dictionary] = []
## House-front details added by the latest _build_building calls.
var front_detail_count: int = 0
## Solar panel arrays added by the latest roof builds.
var solar_count: int = 0
## Front fences/hedges and backyard clotheslines from the latest builds.
var fence_count: int = 0
var gate_count: int = 0
var skirt_count: int = 0
var wear_count: int = 0
var yard_count: int = 0
## Apartment balconies and warehouse docks from the latest builds.
var balcony_count: int = 0
var dock_count: int = 0
## Terrace parapets, fire escapes and rear lane garages.
var terrace_count: int = 0
var fireesc_count: int = 0
var reargarage_count: int = 0
## Verandas, garden beds and backyard play gear.
var veranda_count: int = 0
var garden_count: int = 0
var play_count: int = 0
## Shop A-frame signs and rainwater tanks.
var aframe_count: int = 0
var tank_count: int = 0
## Dormer windows and eave gutters on pitched roofs.
var dormer_count: int = 0
var gutter_count: int = 0
## Carports, pergolas and garden sheds.
var carport_count: int = 0
var pergola_count: int = 0
var shed_count: int = 0
## Civic flagpoles on the frontage.
var flag_count: int = 0
## Window awnings and satellite dishes.
var awn_count: int = 0
var dish_count: int = 0
## Sawtooth factory roofs and church spires.
var saw_count: int = 0
var spire_count: int = 0
## Mansard roofs, stair bulkheads and rear sunrooms.
var mansard_count: int = 0
var bulk_count: int = 0
var lean_count: int = 0
## Skillion roofs and backyard pools.
var skill_count: int = 0
var pool_count: int = 0
## Conical roofs and shopfront awnings.
var cone_count: int = 0
var shopawn_count: int = 0
## Ridge caps and eave fascias.
var ridge_count: int = 0
var fascia_count: int = 0
## Gambrel roofs and Velux windows.
var gambrel_count: int = 0
var velux_count: int = 0
## Whirlybird vents and porch hoods.
var whirly_count: int = 0
var hood_count: int = 0
## Catslide roofs and plumbing vents.
var cat_count: int = 0
var pipevent_count: int = 0
## Butterfly roofs and rear decks.
var butterfly_count: int = 0
var deck_count: int = 0
## Arched windows and door lanterns.
var archwin_count: int = 0
var lantern_count: int = 0
## Rooftop terraces and oriel windows.
var apterrace_count: int = 0
var oriel_count: int = 0
## Power poles and sagging wires.
var pole_count: int = 0
var wire_count: int = 0
## Kerbside parked cars.
var parkedcar_count: int = 0
## Newspaper boxes and speed humps.
var newsbox_count: int = 0
var hump_count: int = 0
## Painted bike and bus lanes.
var bikelane_count: int = 0
var buslane_count: int = 0
## Median strips with shrubs.
var median_count: int = 0
## Highway sound walls.
var soundwall_count: int = 0
## Guardrails and kerb grates.
var guardrail_count: int = 0
var grate_count: int = 0
## Street name signs and street libraries.
var sign_count: int = 0
var library_count: int = 0
## External stairs and balcony screens.
var extstair_count: int = 0
var balscreen_count: int = 0
## Rooftop billboards and elevated tanks.
var billboard_count: int = 0
var elevtank_count: int = 0
## Garden gnomes and kerbside bins.
var gnome_count: int = 0
var kerbbin_count: int = 0

var _world: Node
var _tris_road: int = 0
var _tris_flat: int = 0
var _tris_building: int = 0
var _tris_glow: int = 0
var _street_trees: int = 0
var _grass_tufts: int = 0
var _shrubs: int = 0
var _street_lamps: int = 0
var _street_props: int = 0
var _catseyes: int = 0
var _cones: int = 0


func _init(world_ref: Node) -> void:
	_world = world_ref
	for st: SurfaceTool in [road_st, flat_st, building_st, glow_st]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)


## Resumable chunk build: begin_chunk queues every road, green area,
## path, pier, rail, barrier and building in the chunk; step_chunk
## processes items until its microsecond budget runs out (always at
## least one item); finish_chunk commits the merged mesh. The streamer
## drives this across frames so no single frame pays a whole chunk's
## build cost; build_chunk() is the synchronous all-at-once wrapper.
var _work: Array[Dictionary] = []
var _work_i: int = 0
var _begun: bool = false
var _w_rect: Rect2 = Rect2()
var _w_padded: Rect2 = Rect2()
var _w_data: Dictionary = {}


func begin_chunk(key: Vector2i) -> bool:
	var data: Dictionary = _world.chunk_data(key)
	if data.is_empty():
		_begun = false
		return false
	_w_data = data
	_w_rect = _world.chunk_rect(key)
	_w_padded = _w_rect.grow(0.75)
	_street_trees = 0
	_grass_tufts = 0
	_shrubs = 0
	_street_lamps = 0
	_street_props = 0
	_catseyes = 0
	_cones = 0
	colliders.clear()
	_tris_road = 0
	_tris_flat = 0
	_tris_building = 0
	_tris_glow = 0
	_work.clear()
	for idx: Variant in data["roads"] as Array:
		_work.append({"t": 0, "i": int(idx)})
	for idx: Variant in data["green"] as Array:
		_work.append({"t": 1, "i": int(idx)})
	for idx: Variant in (data.get("paths", []) as Array):
		_work.append({"t": 2, "i": int(idx)})
	for idx: Variant in data["piers"] as Array:
		_work.append({"t": 3, "i": int(idx)})
	for idx: Variant in data["rails"] as Array:
		_work.append({"t": 4, "i": int(idx)})
	for idx: Variant in (data.get("barriers", []) as Array):
		_work.append({"t": 5, "i": int(idx)})
	for idx: Variant in data["buildings"] as Array:
		_work.append({"t": 6, "i": int(idx)})
	_work_i = 0
	_begun = true
	return true


func step_chunk(budget_usec: int) -> bool:
	if not _begun:
		return true
	var started: int = Time.get_ticks_usec()
	while _work_i < _work.size():
		_run_item(_work[_work_i])
		_work_i += 1
		if Time.get_ticks_usec() - started >= budget_usec:
			break
	return _work_i >= _work.size()


func _run_item(item: Dictionary) -> void:
	var idx: int = int(item["i"])
	match int(item["t"]):
		0:
			_build_road(_world.roads[idx] as RoadData, _w_padded, _w_rect, idx)
		1:
			var entry: Dictionary = (_world.green[idx] as Dictionary)
			var gpoly: PackedVector2Array = entry["poly"] as PackedVector2Array
			var gkind: int = int(entry["kind"])
			_build_green(gpoly, gkind, _w_padded)
			_build_benches(gpoly, gkind)
			if gkind == 7 or gkind == 5:
				_build_trees(gpoly, _w_rect, _w_data)
				_build_grass_detail(gpoly, _w_rect)
				_build_kerb(gpoly, _w_rect, _w_data)
		2:
			_build_path(_world.paths[idx] as Dictionary, _w_padded)
		3:
			_build_pier(_world.piers[idx] as PackedVector2Array, _w_padded)
			_build_bollards(_world.piers[idx] as PackedVector2Array, _w_padded)
		4:
			_build_rail(_world.rails[idx] as PackedVector2Array, _w_padded)
		5:
			_build_barrier(_world.barriers[idx] as Dictionary, _w_padded, _w_rect)
		6:
			if not WorldData.excluded_buildings.has(idx):
				_build_building(_world.buildings[idx] as BuildingData, _w_rect)


func finish_chunk() -> Dictionary:
	if not _begun:
		return {}
	while _work_i < _work.size():
		_run_item(_work[_work_i])
		_work_i += 1
	var mesh: ArrayMesh = _commit()
	var total_tris: int = _tris_road + _tris_flat + _tris_building + _tris_glow
	return {"mesh": mesh, "colliders": colliders, "lamps": _street_lamps, "props": _street_props, "cateyes": _catseyes, "cones": _cones, "tris": total_tris}


func build_chunk(key: Vector2i) -> Dictionary:
	if not begin_chunk(key):
		return {}
	step_chunk(1 << 40)
	return finish_chunk()


# ---------------------------------------------------------------------------
# Roads
# ---------------------------------------------------------------------------

func _build_road(road: RoadData, rect: Rect2, chunk_rect: Rect2, road_index: int = 0) -> void:
	var pieces: Array = _clip_polyline(road.points, road.heights, rect)
	if pieces.is_empty():
		return
	var half: float = road.width * 0.5
	# Each carriageway sits a few millimetres above or below its neighbours
	# (main roads on top, then by index), so roads that cross at a junction
	# never z-fight. Driving heights come from WorldData, not from this lift.
	var lift: float = ROAD_Y + _road_lift(road, road_index)
	var surface_color: Color = Color(
		float(road.road_class) / 8.0,
		float(road.surface) / 2.0,
		road.width / 30.0,
		1.0
	)
	for piece: Variant in pieces:
		var p: Dictionary = piece as Dictionary
		var pts: PackedVector2Array = p["pts"] as PackedVector2Array
		var ys: PackedFloat32Array = p["ys"] as PackedFloat32Array
		if pts.size() < 2:
			continue
		_ribbon(road_st, pts, ys, -half, half, lift, surface_color)
		if pts.size() >= 2 and pts[0].distance_to(road.points[0]) < 0.6 and pts[1].distance_to(road.points[0]) > 3.0:
			var sdir_sg: Vector2 = (pts[1] - pts[0]).normalized()
			var sperp_sg: Vector2 = Vector2(-sdir_sg.y, sdir_sg.x)
			var sbase_sg: Vector2 = pts[0] + sperp_sg * (half + 1.3) + sdir_sg * 4.0
			var sy_sg: float = (ys[0] if ys.size() == pts.size() else 0.0) + lift
			var syaw_sg: float = atan2(-sdir_sg.y, sdir_sg.x)
			_prop_box(Vector3(sbase_sg.x, sy_sg + 1.30, sbase_sg.y), Vector3(0.07, 2.60, 0.07), syaw_sg, Color(0.40, 0.41, 0.42))
			var sgn_c: Vector3 = Vector3(sbase_sg.x, sy_sg + 2.45, sbase_sg.y)
			_prop_box(sgn_c, Vector3(1.60, 0.30, 0.05), syaw_sg, Color(0.10, 0.42, 0.22))
			_prop_box(sgn_c + Vector3(sperp_sg.x, 0.0, sperp_sg.y) * -0.035, Vector3(1.46, 0.19, 0.02), syaw_sg, Color(0.92, 0.92, 0.90))
			sign_count += 1
		_build_junction_paint(road, pts, half, lift)
		if road.road_class >= 4 and not road.is_bridge:
			var lane_col: Color = Color(0.22, 0.52, 0.30)
			_ribbon(flat_st, pts, ys, half - 2.4, half - 1.0, lift + 0.015, lane_col)
			_ribbon(flat_st, pts, ys, -half + 1.0, -half + 2.4, lift + 0.015, lane_col)
			bikelane_count += 1
		if road.road_class >= 5 and not road.is_bridge:
			var bus_col: Color = Color(0.55, 0.25, 0.20)
			_ribbon(flat_st, pts, ys, half - 4.6, half - 1.6, lift + 0.018, bus_col)
			buslane_count += 1
		if road.width >= 11.0 and road.road_class >= 4 and not road.is_bridge:
			var med_col: Color = Color(0.62, 0.61, 0.58)
			var med_y: float = lift + 0.09
			var trav_m: float = 0.0
			var next_shrub: float = 7.0
			for mi in range(pts.size() - 1):
				var ma: Vector2 = pts[mi]
				var mb: Vector2 = pts[mi + 1]
				var seg_m: float = ma.distance_to(mb)
				if seg_m < 0.01:
					continue
				var mdir: Vector2 = (mb - ma) / seg_m
				var mperp: Vector2 = Vector2(-mdir.y, mdir.x)
				var ya_m: float = med_y + (ys[mi] if ys.size() == pts.size() else 0.0)
				var yb_m: float = med_y + (ys[mi + 1] if ys.size() == pts.size() else 0.0)
				var mmid: Vector2 = (ma + mb) * 0.5
				if not _near_other_road(mmid, road, 11.0):
					_quad(flat_st, Vector3(ma.x - mperp.x * 0.9, ya_m, ma.y - mperp.y * 0.9), Vector3(ma.x + mperp.x * 0.9, ya_m, ma.y + mperp.y * 0.9), Vector3(mb.x + mperp.x * 0.9, yb_m, mb.y + mperp.y * 0.9), Vector3(mb.x - mperp.x * 0.9, yb_m, mb.y - mperp.y * 0.9), Vector3.UP, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, med_col)
					median_count += 1
				while next_shrub < trav_m + seg_m:
					var tt_m: float = (next_shrub - trav_m) / seg_m
					var sp_m: Vector2 = ma.lerp(mb, tt_m)
					if not _near_other_road(sp_m, road, 10.0):
						var sy_m: float = lerpf(ya_m, yb_m, tt_m)
						var shrub_col: Color = Color(0.30, 0.48, 0.24).darkened(_noise01(sp_m.x * 0.31, sp_m.y * 0.31) * 0.25)
						_prop_box(Vector3(sp_m.x, sy_m + 0.34, sp_m.y), Vector3(1.05, 0.68, 1.05), atan2(-mdir.y, mdir.x), shrub_col)
					next_shrub += 14.0
				trav_m += seg_m
		if road.road_class >= 5 and road.width >= 13.0 and not road.is_bridge and _noise01(float(road_index) * 0.83, float(road_index) * 0.37) < 0.55:
			var wall_col_s: Color = Color(0.66, 0.65, 0.62)
			var lat_s: float = half + 2.4
			_wall(flat_st, pts, ys, lat_s, lift - 0.1, lift + 2.1, wall_col_s, false)
			_wall(flat_st, pts, ys, -lat_s, lift - 0.1, lift + 2.1, wall_col_s, true)
			_ribbon(flat_st, pts, ys, lat_s - 0.14, lat_s + 0.14, lift + 2.12, Color(0.42, 0.41, 0.39))
			_ribbon(flat_st, pts, ys, -lat_s - 0.14, -lat_s + 0.14, lift + 2.12, Color(0.42, 0.41, 0.39))
			var trav_s: float = 0.0
			var next_post_s: float = 8.0
			for si in range(pts.size() - 1):
				var sa_s: Vector2 = pts[si]
				var sb_s: Vector2 = pts[si + 1]
				var seg_s: float = sa_s.distance_to(sb_s)
				if seg_s < 0.01:
					continue
				var sdir_s: Vector2 = (sb_s - sa_s) / seg_s
				var sperp_s: Vector2 = Vector2(-sdir_s.y, sdir_s.x)
				var ya_s: float = (ys[si] if ys.size() == pts.size() else 0.0)
				var yb_s: float = (ys[si + 1] if ys.size() == pts.size() else 0.0)
				while next_post_s < trav_s + seg_s:
					var tt_s: float = (next_post_s - trav_s) / seg_s
					var sp_s: Vector2 = sa_s.lerp(sb_s, tt_s)
					var sy_s: float = lerpf(ya_s, yb_s, tt_s) + lift + 1.05
					for sd_s in [-1.0, 1.0]:
						var pp_s: Vector2 = sp_s + sperp_s * lat_s * sd_s + sperp_s * 0.16 * sd_s
						_prop_box(Vector3(pp_s.x, sy_s, pp_s.y), Vector3(0.20, 2.3, 0.20), atan2(-sdir_s.y, sdir_s.x), wall_col_s.darkened(0.18))
					next_post_s += 16.0
				trav_s += seg_s
			soundwall_count += 1
		if road.road_class >= 5 and road.width >= 11.0 and not road.is_bridge and _noise01(float(road_index) * 0.83, float(road_index) * 0.37) >= 0.55:
			var rail_col_g: Color = Color(0.62, 0.63, 0.65)
			var lat_g: float = half + 1.15
			_wall(flat_st, pts, ys, lat_g, lift + 0.32, lift + 0.60, rail_col_g, false)
			_wall(flat_st, pts, ys, -lat_g, lift + 0.32, lift + 0.60, rail_col_g, true)
			var trav_g: float = 0.0
			var next_post_g: float = 4.0
			for gi in range(pts.size() - 1):
				var ga_g: Vector2 = pts[gi]
				var gb_g: Vector2 = pts[gi + 1]
				var seg_g: float = ga_g.distance_to(gb_g)
				if seg_g < 0.01:
					continue
				var gdir_g: Vector2 = (gb_g - ga_g) / seg_g
				var gperp_g: Vector2 = Vector2(-gdir_g.y, gdir_g.x)
				var ya_g: float = (ys[gi] if ys.size() == pts.size() else 0.0)
				var yb_g: float = (ys[gi + 1] if ys.size() == pts.size() else 0.0)
				while next_post_g < trav_g + seg_g:
					var tt_g: float = (next_post_g - trav_g) / seg_g
					var gp_g: Vector2 = ga_g.lerp(gb_g, tt_g)
					var gy_g: float = lerpf(ya_g, yb_g, tt_g) + lift + 0.30
					for gd_g in [-1.0, 1.0]:
						var gpp_g: Vector2 = gp_g + gperp_g * (lat_g + 0.07) * gd_g
						_prop_box(Vector3(gpp_g.x, gy_g, gpp_g.y), Vector3(0.14, 0.62, 0.14), atan2(-gdir_g.y, gdir_g.x), Color(0.42, 0.43, 0.45))
					next_post_g += 8.0
				trav_g += seg_g
			guardrail_count += 1
		if road.road_class >= 3 and not road.is_bridge:
			var trav_gr: float = 0.0
			var next_grate: float = 17.0
			var grate_side: float = 1.0
			for gri in range(pts.size() - 1):
				var gra: Vector2 = pts[gri]
				var grb: Vector2 = pts[gri + 1]
				var seg_gr: float = gra.distance_to(grb)
				if seg_gr < 0.01:
					continue
				var gdir_gr: Vector2 = (grb - gra) / seg_gr
				var gperp_gr: Vector2 = Vector2(-gdir_gr.y, gdir_gr.x)
				var ya_gr: float = (ys[gri] if ys.size() == pts.size() else 0.0)
				var yb_gr: float = (ys[gri + 1] if ys.size() == pts.size() else 0.0)
				while next_grate < trav_gr + seg_gr:
					var tt_gr: float = (next_grate - trav_gr) / seg_gr
					var gp_gr: Vector2 = gra.lerp(grb, tt_gr) + gperp_gr * (half - 0.30) * grate_side
					var gy_gr: float = lerpf(ya_gr, yb_gr, tt_gr) + lift + 0.02
					_prop_box(Vector3(gp_gr.x, gy_gr, gp_gr.y), Vector3(0.55, 0.05, 0.38), atan2(-gdir_gr.y, gdir_gr.x), Color(0.16, 0.16, 0.17))
					grate_count += 1
					grate_side = -grate_side
					next_grate += 35.0
				trav_gr += seg_gr
		if road.is_bridge:
			# low concrete barriers along the deck
			_wall(flat_st, pts, ys, half - 0.15, ROAD_Y + 0.2, ROAD_Y + 1.0, Color(0.60, 0.59, 0.57), false)
			_wall(flat_st, pts, ys, -half + 0.15, ROAD_Y + 0.2, ROAD_Y + 1.0, Color(0.60, 0.59, 0.57), true)
		elif road.road_class >= 2:
			# Pale concrete footpaths and kerbs frame every street, so the darker
			# asphalt carriageway reads clearly against the footpath and grass.
			# They are split at junctions (_footpath_runs) so no gutter runs
			# across another road.
			var walk: float = 2.4 if road.road_class >= 4 else 3.2
			var walk_color: Color = Color(0.60, 0.59, 0.56)
			var kerb_color: Color = Color(0.76, 0.75, 0.72)
			for run_v: Variant in _footpath_runs(road, pts, ys):
				var run: Dictionary = run_v as Dictionary
				var rp: PackedVector2Array = run["pts"] as PackedVector2Array
				var ry: PackedFloat32Array = run["ys"] as PackedFloat32Array
				_ribbon(flat_st, rp, ry, half, half + walk, WALK_Y, walk_color)
				_ribbon(flat_st, rp, ry, -half - walk, -half, WALK_Y, walk_color)
				_wall(flat_st, rp, ry, half, ROAD_Y, WALK_Y, kerb_color, false)
				_wall(flat_st, rp, ry, -half, ROAD_Y, WALK_Y, kerb_color, true)
	if road.road_class >= 2 and road.road_class <= 5 and not road.is_bridge:
		_build_street_trees(pieces, road, chunk_rect)
		_build_street_lamps(pieces, road, half, lift, chunk_rect)
		_build_catseyes(pieces, road, half, lift, chunk_rect)
		_build_roadworks(road, road_index, half, lift, chunk_rect)
		_build_street_props(road, chunk_rect, road_index)
		_build_power_lines(road, chunk_rect, road_index)
		_build_parked_cars(road, chunk_rect, road_index)
		_build_speed_humps(road, chunk_rect, road_index)
		_build_road_wear(road, chunk_rect, road_index)


## Height offset above ROAD_Y for one carriageway: 0 to about 1.6 cm, larger
## for more important roads and spread over 16 steps by road index, so two roads
## that cross at a junction almost never share a height. Driving heights come
## from WorldData, not from this lift.
func _road_lift(road: RoadData, road_index: int) -> float:
	var class_part: float = clampf(6.0 - float(road.road_class), 0.0, 4.0) * 0.002
	return class_part + float((road_index * 7 + 3) % 16) * 0.0004


## Zebra crossing and stop line on the approach to a junction for local
## streets (class 3-5). They are flat, pale vertex-coloured quads just above
## the carriageway, merged into the same flat surface as the footpaths, so
## they add no draw calls and no materials. Main roads keep their lane lines
## only; bridges and dead ends get nothing.
func _build_junction_paint(road: RoadData, pts: PackedVector2Array, half: float, lift: float) -> void:
	if road.road_class < 3 or road.road_class > 5 or road.is_bridge or not road.is_drivable():
		return
	if road.width < 4.6 or road.width > 15.0 or road.length < 16.0:
		return
	for at_start: bool in [true, false]:
		var end_pt: Vector2 = pts[0] if at_start else pts[pts.size() - 1]
		var road_end: Vector2 = road.points[0] if at_start else road.points[road.points.size() - 1]
		if end_pt.distance_squared_to(road_end) > 0.01:
			continue
		if not _junction_end(road, at_start):
			continue
		# The piece must run far enough into the chunk for the paint to fit.
		var piece_len: float = 0.0
		for i in range(pts.size() - 1):
			piece_len += pts[i].distance_to(pts[i + 1])
		if piece_len < 24.0:
			continue
		# Walk in from the road end and remember the farthest point still on
		# another carriageway: that is the edge of the junction mouth. The
		# mouth is not always square to the road (a street can join at an
		# angle or clip the side of a wide crossing), so take the last hit
		# rather than the first clear sample.
		var mouth: float = -1.0
		var d: float = 0.5
		while d <= 16.0:
			var step_pt: Array = _inward_point(pts, at_start, d)
			var q: Vector2 = step_pt[0] as Vector2
			if (step_pt[1] as Vector2) == Vector2.ZERO:
				break
			if _world.on_other_road(q, road, 0.25):
				mouth = d
			d += 0.5
		if mouth < 0.0:
			continue
		# Paint window: zebra (2.6 m), a 0.35 m gap and the 0.4 m stop line.
		var window_len: float = 3.35
		var z0: float = mouth + 0.6
		var limit: float = minf(16.0, piece_len - 1.0)
		# Slide the paint further in until no part of it touches another
		# carriageway: a side street joining at an angle can cover one half
		# of the road while the centre line stays clear.
		while z0 + window_len <= limit and not _paint_window_clear(road, pts, at_start, z0, z0 + window_len):
			z0 += 0.5
		if z0 + window_len > limit:
			continue
		var z1: float = z0 + 2.6
		var paint: Color = Color(0.88, 0.88, 0.84)
		var y: float = lift + 0.012
		# Zebra stripes run along the road and repeat across its width.
		var stripe_w: float = 0.46
		var gap_w: float = 0.46
		var usable: float = road.width - 0.8
		var stripes: int = int(floor((usable + gap_w) / (stripe_w + gap_w)))
		if stripes >= 2:
			var span: float = float(stripes) * stripe_w + float(stripes - 1) * gap_w
			var lat: float = -span * 0.5 + stripe_w * 0.5
			for s in range(stripes):
				_paint_bar(pts, at_start, z0, z1, lat, stripe_w, y, paint)
				lat += stripe_w + gap_w
		# Stop line across the left half of the approach (left-hand traffic).
		var stop_lat: float = (half - 0.45 + 0.55) * 0.5
		var stop_w: float = maxf(1.0, half - 0.45 - 0.55)
		_paint_bar(pts, at_start, z1 + 0.35, z1 + 0.75, stop_lat, stop_w, y, paint)


## True when the whole paint window [d0, d1] across the road width lies clear
## of every other carriageway. The sample grid is finer than the paint and
## asks for a 0.55 m gap instead of the 0.25 m a bar needs, so a curved road
## chord or a crossing street's corner cannot slip between samples.
func _paint_window_clear(road: RoadData, pts: PackedVector2Array, at_start: bool, d0: float, d1: float) -> bool:
	var half: float = road.width * 0.5 - 0.2
	var lat: float = -half
	while lat <= half + 0.001:
		for d: float in [d0, (d0 + d1) * 0.5, d1]:
			var p: Vector3 = _paint_point(pts, at_start, d, lat)
			if _world.on_other_road(Vector2(p.x, p.z), road, 0.55):
				return false
		lat += 0.6
	return true


## True when this end of the road meets other streets: the OSM road graph
## links three or more drivable ways at that node, or the end touches another
## drivable street. Side streets often end on a node in the middle of a longer
## way (the way is not split there), so the graph has only two links at that
## point even though the streets really meet.
func _junction_end(road: RoadData, at_start: bool) -> bool:
	var key: Vector2i = road.node_start if at_start else road.node_end
	var links: Array = _world.road_links.get(key, []) as Array
	if links.size() >= 3:
		return true
	var end_pt: Vector2 = road.points[0] if at_start else road.points[road.points.size() - 1]
	return _world.on_other_road(end_pt, road, 0.8)


## Point and direction `dist` metres along the polyline from one end, heading
## into the road. Returns [point, dir]; dir is zero when the piece is shorter.
func _inward_point(pts: PackedVector2Array, at_start: bool, dist: float) -> Array:
	var n: int = pts.size()
	var left: float = dist
	var i: int = 0 if at_start else n - 2
	while i >= 0 and i < n - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var seg: float = a.distance_to(b)
		var from_pt: Vector2 = a if at_start else b
		var to_pt: Vector2 = b if at_start else a
		var dir: Vector2 = (to_pt - from_pt) / seg if seg > 0.0001 else Vector2.ZERO
		if seg >= left and seg > 0.0001:
			return [from_pt + dir * left, dir]
		left -= seg
		i += 1 if at_start else -1
	return [pts[n - 1] if at_start else pts[0], Vector2.ZERO]


## A point on the road plane `dist` metres in from the junction end and `lat`
## metres to the left of the traffic that drives toward that end.
func _paint_point(pts: PackedVector2Array, at_start: bool, dist: float, lat: float) -> Vector3:
	var id: Array = _inward_point(pts, at_start, dist)
	var q: Vector2 = id[0] as Vector2
	var inward: Vector2 = id[1] as Vector2
	var travel: Vector2 = -inward if at_start else inward
	var left_n: Vector2 = Vector2(travel.y, -travel.x)
	return Vector3(q.x + left_n.x * lat, 0.0, q.y + left_n.y * lat)


## One flat paint bar: from `d0` to `d1` metres in from the end, `width`
## metres wide, centred `lat` metres left of the approaching traffic.
func _paint_bar(pts: PackedVector2Array, at_start: bool, d0: float, d1: float, lat: float, width: float, y: float, color: Color) -> void:
	var l0: float = lat - width * 0.5
	var l1: float = lat + width * 0.5
	var a3: Vector3 = _paint_point(pts, at_start, d0, l0)
	var b3: Vector3 = _paint_point(pts, at_start, d0, l1)
	var c3: Vector3 = _paint_point(pts, at_start, d1, l1)
	var d3: Vector3 = _paint_point(pts, at_start, d1, l0)
	a3.y = y
	b3.y = y
	c3.y = y
	d3.y = y
	_flat_quad(a3, b3, c3, d3, color, Vector3.UP)


## Split a road polyline where other streets cross it. Footpaths and kerb
## faces are built per run, so a side street's gutter stops at the main road
## instead of running out across it, and the main road's kerb stops at the
## side street mouth. Most segments are far from any junction and stay whole,
## so the triangle count stays low.
func _footpath_runs(road: RoadData, pts: PackedVector2Array, ys: PackedFloat32Array) -> Array:
	var runs: Array = []
	var cur_pts: PackedVector2Array = PackedVector2Array()
	var cur_ys: PackedFloat32Array = PackedFloat32Array()
	var n: int = pts.size()
	var has_y: bool = ys.size() == n
	for i in range(n - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var ya: float = ys[i] if has_y else 0.0
		var yb: float = ys[i + 1] if has_y else 0.0
		var seg: float = a.distance_to(b)
		if seg < 0.0001:
			continue
		var near: bool = _world.on_other_road(a, road, 0.4) or _world.on_other_road(b, road, 0.4) \
			or _world.on_other_road((a + b) * 0.5, road, 0.4)
		if not near:
			_append_run_point(cur_pts, cur_ys, a, ya)
			_append_run_point(cur_pts, cur_ys, b, yb)
			continue
		# Near a junction: walk the segment in 1 m pieces. Fully clear pieces
		# stay coarse; only pieces that touch another road are cut in 0.2 m
		# steps, so the kerb ends right at the other carriageway's edge.
		var coarse_steps: int = maxi(1, int(ceilf(seg / 1.0)))
		for c in range(coarse_steps):
			var c0: float = float(c) / float(coarse_steps)
			var c1: float = float(c + 1) / float(coarse_steps)
			var q0: Vector2 = a.lerp(b, c0)
			var q1: Vector2 = a.lerp(b, c1)
			var b0: bool = _world.on_other_road(q0, road, 0.0)
			var b1: bool = _world.on_other_road(q1, road, 0.0)
			var bm: bool = _world.on_other_road((q0 + q1) * 0.5, road, 0.0)
			var y0: float = lerpf(ya, yb, c0)
			var y1: float = lerpf(ya, yb, c1)
			if not b0 and not b1 and not bm:
				_append_run_point(cur_pts, cur_ys, q0, y0)
				_append_run_point(cur_pts, cur_ys, q1, y1)
				continue
			if b0 and b1 and bm:
				if cur_pts.size() >= 2:
					runs.append({"pts": cur_pts, "ys": cur_ys})
				cur_pts = PackedVector2Array()
				cur_ys = PackedFloat32Array()
				continue
			var fine: int = maxi(1, int(ceilf(q0.distance_to(q1) / 0.2)))
			for s in range(fine):
				var t0: float = float(s) / float(fine)
				var t1: float = float(s + 1) / float(fine)
				var p0: Vector2 = q0.lerp(q1, t0)
				var p1: Vector2 = q0.lerp(q1, t1)
				var blocked: bool = _world.on_other_road(p0, road, 0.0) or _world.on_other_road(p1, road, 0.0) \
					or _world.on_other_road((p0 + p1) * 0.5, road, 0.0)
				if blocked:
					if cur_pts.size() >= 2:
						runs.append({"pts": cur_pts, "ys": cur_ys})
					cur_pts = PackedVector2Array()
					cur_ys = PackedFloat32Array()
				else:
					_append_run_point(cur_pts, cur_ys, p0, lerpf(y0, y1, t0))
					_append_run_point(cur_pts, cur_ys, p1, lerpf(y0, y1, t1))
	if cur_pts.size() >= 2:
		runs.append({"pts": cur_pts, "ys": cur_ys})
	return runs


## Append one point to a footpath run. A point that continues in the same
## straight line just moves the last vertex, so clear stretches of road stay a
## single two-point segment instead of hundreds of tiny triangles.
func _append_run_point(cur_pts: PackedVector2Array, cur_ys: PackedFloat32Array, p: Vector2, y: float) -> void:
	var count: int = cur_pts.size()
	if count >= 1 and cur_pts[count - 1].distance_squared_to(p) < 0.0001:
		return
	if count >= 2:
		var last: Vector2 = cur_pts[count - 1]
		var prev: Vector2 = cur_pts[count - 2]
		var d_new: Vector2 = p - last
		var d_prev: Vector2 = last - prev
		if d_new.length_squared() > 0.0001 and d_prev.length_squared() > 0.0001 \
				and absf(d_prev.normalized().dot(d_new.normalized())) > 0.9995:
			cur_pts[count - 1] = p
			cur_ys[count - 1] = y
			return
	cur_pts.append(p)
	cur_ys.append(y)


func _ribbon(
	st: SurfaceTool,
	pts: PackedVector2Array,
	ys: PackedFloat32Array,
	off_a: float,
	off_b: float,
	lift: float,
	color: Color
) -> void:
	var n: int = pts.size()
	if n < 2:
		return
	var normals: PackedVector2Array = _miter_normals(pts)
	var travelled: float = 0.0
	for i in range(n - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var seg: float = a.distance_to(b)
		if seg < 0.0001:
			continue
		var na: Vector2 = normals[i]
		var nb: Vector2 = normals[i + 1]
		var va: Vector2 = a + na * off_a
		var vb: Vector2 = a + na * off_b
		var vc: Vector2 = b + nb * off_b
		var vd: Vector2 = b + nb * off_a
		var ya: float = lift + (ys[i] if ys.size() == n else 0.0)
		var yb: float = lift + (ys[i + 1] if ys.size() == n else 0.0)
		_tri(st, Vector3(va.x, ya, va.y), Vector3(vb.x, ya, vb.y), Vector3(vc.x, yb, vc.y),
			Vector3.UP, Vector2(0.0, travelled), Vector2(1.0, travelled), Vector2(1.0, travelled + seg), color)
		_tri(st, Vector3(va.x, ya, va.y), Vector3(vc.x, yb, vc.y), Vector3(vd.x, yb, vd.y),
			Vector3.UP, Vector2(0.0, travelled), Vector2(1.0, travelled + seg), Vector2(0.0, travelled + seg), color)
		travelled += seg


func _wall(
	st: SurfaceTool,
	pts: PackedVector2Array,
	ys: PackedFloat32Array,
	offset: float,
	y_bottom: float,
	y_top: float,
	color: Color,
	flip: bool
) -> void:
	var n: int = pts.size()
	if n < 2:
		return
	var normals: PackedVector2Array = _miter_normals(pts)
	for i in range(n - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		if a.distance_to(b) < 0.0001:
			continue
		var na: Vector2 = normals[i]
		var nb: Vector2 = normals[i + 1]
		var ya: float = (ys[i] if ys.size() == n else 0.0)
		var yb: float = (ys[i + 1] if ys.size() == n else 0.0)
		var va: Vector2 = a + na * offset
		var vb: Vector2 = b + nb * offset
		var n3: Vector3 = Vector3(-na.x if flip else na.x, 0.0, -na.y if flip else na.y).normalized()
		_tri(st, Vector3(va.x, ya + y_bottom, va.y), Vector3(vb.x, yb + y_bottom, vb.y),
			Vector3(vb.x, yb + y_top, vb.y), n3, Vector2.ZERO, Vector2(1.0, 0.0), Vector2(1.0, 1.0), color)
		_tri(st, Vector3(va.x, ya + y_bottom, va.y), Vector3(vb.x, yb + y_top, vb.y),
			Vector3(va.x, ya + y_top, va.y), n3, Vector2.ZERO, Vector2(1.0, 1.0), Vector2(0.0, 1.0), color)


func _miter_normals(pts: PackedVector2Array) -> PackedVector2Array:
	var n: int = pts.size()
	var out: PackedVector2Array = PackedVector2Array()
	out.resize(n)
	for i in range(n):
		var prev: Vector2 = pts[maxi(i - 1, 0)]
		var next: Vector2 = pts[mini(i + 1, n - 1)]
		var d: Vector2 = next - prev
		if d.length_squared() < 0.000001:
			d = Vector2.RIGHT
		d = d.normalized()
		var nrm: Vector2 = Vector2(-d.y, d.x)
		if i > 0 and i < n - 1:
			var d0: Vector2 = (pts[i] - pts[i - 1])
			var d1: Vector2 = (pts[i + 1] - pts[i])
			if d0.length_squared() > 0.000001 and d1.length_squared() > 0.000001:
				d0 = d0.normalized()
				d1 = d1.normalized()
				var n0: Vector2 = Vector2(-d0.y, d0.x)
				var n1: Vector2 = Vector2(-d1.y, d1.x)
				var avg: Vector2 = (n0 + n1)
				if avg.length_squared() > 0.0001:
					avg = avg.normalized()
					var scale: float = clampf(1.0 / maxf(avg.dot(n0), 0.35), 1.0, 2.4)
					nrm = avg * scale
		out[i] = nrm
	return out


# ---------------------------------------------------------------------------
# Buildings
# ---------------------------------------------------------------------------

func _build_building(b: BuildingData, rect: Rect2) -> void:
	if b.polygon.size() < 3:
		return
	if not rect.grow(60.0).intersects(b.bounds):
		return
	var poly: PackedVector2Array = _ensure_ccw(b.polygon)
	var height: float = clampf(b.height, 2.5, 150.0)
	# Tall residential blocks are flats: the shader adds balconies to them.
	var apartment: bool = b.kind == 1 and height >= BALCONY_MIN_HEIGHT
	var color: Color = _wall_color(b, height, apartment)

	# oriented footprint frame (longest edge = ridge direction)
	var longest: float = 0.0
	var dir_x: Vector2 = Vector2.RIGHT
	for i in range(poly.size()):
		var a: Vector2 = poly[i]
		var bb: Vector2 = poly[(i + 1) % poly.size()]
		var e: Vector2 = bb - a
		if e.length() > longest:
			longest = e.length()
			dir_x = e.normalized()
	var yaw: float = atan2(-dir_x.y, dir_x.x)
	var u: Vector2 = Vector2(cos(yaw), -sin(yaw))
	var v: Vector2 = Vector2(sin(yaw), cos(yaw))
	var min_u: float = INF
	var max_u: float = -INF
	var min_v: float = INF
	var max_v: float = -INF
	for p: Vector2 in poly:
		var du: float = p.dot(u)
		var dv: float = p.dot(v)
		min_u = minf(min_u, du)
		max_u = maxf(max_u, du)
		min_v = minf(min_v, dv)
		max_v = maxf(max_v, dv)
	var span_u: float = max_u - min_u
	var span_v: float = max_v - min_v
	var roof_hash: float = _hash01(b.center + Vector2(17.3, 41.9))
	var short_side: float = minf(span_u, span_v)
	var long_side: float = maxf(span_u, span_v)
	var area: float = absf(_signed_area(poly))
	var fill: float = area / maxf(span_u * span_v, 0.01)
	var envelope_ok: bool = short_side >= 3.6 and long_side <= short_side * 7.0 and fill >= 0.78 and poly.size() <= 10
	var pitched_shape: bool = b.roof_shape >= 2 and b.roof_shape <= 5
	# Flat, skillion and other non-pitched tags keep a flat roof even on houses.
	var flat_shape: bool = b.roof_shape > 0 and not pitched_shape
	var small_house: bool = (b.kind == 0 or b.kind == 1) and height >= 2.4 and height <= 10.5 \
		and not flat_shape and envelope_ok and long_side <= 27.0
	# Buildings tagged with a real pitched roof shape (churches, halls, some
	# houses) keep that roof even when they are taller than a house.
	var tagged_pitched: bool = pitched_shape and b.kind != 2 and (b.kind != 5 or b.roof_shape == 2) \
		and height <= 20.0 and envelope_ok and long_side <= 42.0
	var pitched: bool = small_house or tagged_pitched
	var gabled: bool = b.roof_shape == 2 or b.roof_shape == 5
	var pyramidal: bool = b.roof_shape == 4
	# Same seed as the building shader, so mesh signs and awnings line up with
	# the shader's shopfronts.
	var bseed: float = fposmod((color.r * 13.1 + color.g * 7.7 + color.b * 5.3) * 17.3, 1.0)
	var wall_hash: float = _hash01(b.center + Vector2(9.1, 27.3))
	var shop_building: bool = b.kind == 3 or b.kind == 4 or (b.kind == 0 and bseed > 0.25)
	var parapet: bool = not pitched and b.kind != 5 and height >= 3.4 and poly.size() <= 24

	# One road query per building (at its centre, reaching past the
	# farthest edge) instead of one per wall edge: the front edge is the
	# edge whose midpoint sits closest to that road's closest point.
	var front_hit: Dictionary = _world.nearest_road(b.center, 20.0 + (span_u + span_v) * 0.5)
	var front_pt: Vector2 = front_hit.get("point", Vector2(1.0e9, 1.0e9)) as Vector2
	var front_road: RoadData = front_hit.get("road") as RoadData
	# Walls, with parapets on flat roofs and awnings / hanging signs on shops.
	var perimeter: float = 0.0
	# Street-facing edge for houses: bays, garages and paths go where the
	# real front door meets the street.
	var f_found: bool = false
	var f_a: Vector2 = Vector2.ZERO
	var f_b: Vector2 = Vector2.ZERO
	var f_nrm: Vector2 = Vector2.ZERO
	var f_u0: float = 0.0
	var f_len: float = 0.0
	var f_dist: float = 999.0
	var f_road_half: float = 3.5
	for i in range(poly.size()):
		var a: Vector2 = poly[i]
		var bb: Vector2 = poly[(i + 1) % poly.size()]
		var edge: Vector2 = bb - a
		var edge_len: float = edge.length()
		if edge_len < 0.3:
			continue
		var nrm: Vector2 = Vector2(-edge.y, edge.x).normalized()
		var mid: Vector2 = (a + bb) * 0.5
		if nrm.dot(mid - b.center) < 0.0:
			nrm = -nrm
		var n3: Vector3 = Vector3(nrm.x, 0.0, nrm.y)
		var u0: float = perimeter
		var u1: float = perimeter + edge_len
		if not shop_building:
			# Centre whole window bays on each edge so house fronts sit
			# symmetric, like the real terraces these footprints came from.
			var pitch_b: float = 3.6
			if b.kind == 2:
				pitch_b = 6.4
			elif b.kind == 5:
				pitch_b = 8.0
			var n_bays: float = maxf(1.0, round(edge_len / pitch_b))
			var rem_b: float = edge_len - n_bays * pitch_b
			u0 = -rem_b * 0.5
			u1 = edge_len - rem_b * 0.5
		_quad(building_st,
			Vector3(a.x, 0.0, a.y), Vector3(bb.x, 0.0, bb.y),
			Vector3(bb.x, height, bb.y), Vector3(a.x, height, a.y),
			n3, Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, height), Vector2(u0, height), color)
		# Splash-back grime band grounds the building on its slab.
		var skirt_h: float = 0.45
		var skirt_o: Vector3 = n3 * 0.04
		_quad(building_st,
			Vector3(a.x, 0.0, a.y) + skirt_o, Vector3(bb.x, 0.0, bb.y) + skirt_o,
			Vector3(bb.x, skirt_h, bb.y) + skirt_o, Vector3(a.x, skirt_h, a.y) + skirt_o,
			n3, Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, skirt_h), Vector2(u0, skirt_h), color.darkened(0.45))
		skirt_count += 1
		if parapet and edge_len >= 1.2:
			_parapet(a, bb, nrm, height, color)
		if shop_building and height >= 4.4 and edge_len >= 3.0:
			_build_shop_edge(a, bb, nrm, edge_len, u0, b, wall_hash)
		if edge_len >= 5.0 and front_road != null:
			var dist_f: float = mid.distance_to(front_pt)
			if dist_f < f_dist:
				f_dist = dist_f
				f_found = true
				f_a = a
				f_b = bb
				f_nrm = nrm
				f_u0 = u0
				f_len = edge_len
				f_road_half = front_road.width * 0.5
		perimeter += edge_len

	# Front-of-house details on the street edge, like the real homes: a
	# projecting bay window, a garage with slatted door and driveway for
	# some, a footpath to the gate, and a letterbox by the road.
	if f_found and (b.kind == 0 or b.kind == 1) and not shop_building and height <= 10.5:
		var fdir: Vector2 = (f_b - f_a).normalized()
		var fmid: Vector2 = (f_a + f_b) * 0.5
		var fout3: Vector3 = Vector3(f_nrm.x, 0.0, f_nrm.y)
		var falong3: Vector3 = Vector3(fdir.x, 0.0, fdir.y)
		var fyaw: float = atan2(-fdir.y, fdir.x)
		var gar_hash: float = _hash01(b.center + Vector2(51.3, 8.9))
		var bay_off: float = (wall_hash - 0.5) * maxf(f_len - 5.5, 0.0)
		var drive_len: float = clampf(f_dist - f_road_half + 0.8, 2.0, 9.0)
		var has_garage: bool = gar_hash < 0.45 and f_len >= 7.6
		var gar_off: float = 0.0
		if has_garage:
			gar_off = (f_len * 0.5 - 1.7) * (1.0 if bay_off <= 0.0 else -1.0)
			if absf(gar_off - bay_off) < 2.8:
				has_garage = false
		var conc: Color = Color(0.62, 0.61, 0.58)
		var drive_col: Color = conc if _hash01(b.center + Vector2(7.7, 71.7)) < 0.6 else Color(0.55, 0.32, 0.24)
		if wall_hash < 0.68 and f_len >= 6.0:
			# Bay window: front glass follows the wall UVs so the ground
			# floor window pattern continues onto the projection.
			var bay_c: Vector2 = fmid + fdir * bay_off + f_nrm * 0.52
			var hw_b: float = 0.95
			var by0: float = 0.12
			var byt: float = 2.72
			var s_c: float = (bay_c - f_a).dot(fdir)
			var u_l: float = f_u0 + s_c - hw_b
			var u_r: float = f_u0 + s_c + hw_b
			var b3: Vector3 = Vector3(bay_c.x, 0.0, bay_c.y)
			var obl: Vector3 = b3 - falong3 * hw_b + Vector3(0.0, by0, 0.0)
			var obr: Vector3 = b3 + falong3 * hw_b + Vector3(0.0, by0, 0.0)
			var otl: Vector3 = b3 - falong3 * hw_b + Vector3(0.0, byt, 0.0)
			var otr: Vector3 = b3 + falong3 * hw_b + Vector3(0.0, byt, 0.0)
			var wtl: Vector3 = b3 - falong3 * hw_b - fout3 * 0.52 + Vector3(0.0, byt, 0.0)
			var wtr: Vector3 = b3 + falong3 * hw_b - fout3 * 0.52 + Vector3(0.0, byt, 0.0)
			var wtl2: Vector3 = wtl + Vector3(0.0, 0.24, 0.0)
			var wtr2: Vector3 = wtr + Vector3(0.0, 0.24, 0.0)
			_quad(building_st, obl, obr, otr, otl, fout3,
				Vector2(u_l, by0), Vector2(u_r, by0), Vector2(u_r, byt), Vector2(u_l, byt), color)
			var bl_node: Vector3 = -falong3
			var br_node: Vector3 = falong3
			var wbl: Vector3 = b3 - falong3 * hw_b - fout3 * 0.52 + Vector3(0.0, by0, 0.0)
			var wbr: Vector3 = b3 + falong3 * hw_b - fout3 * 0.52 + Vector3(0.0, by0, 0.0)
			_quad(building_st, wbl, obl, otl, wtl, bl_node,
				Vector2(u_l, by0), Vector2(u_l, by0), Vector2(u_l, byt), Vector2(u_l, byt), color)
			_quad(building_st, obr, wbr, wtr, otr, br_node,
				Vector2(u_r, by0), Vector2(u_r, by0), Vector2(u_r, byt), Vector2(u_r, byt), color.darkened(0.06))
			var roof_n: Vector3 = (fout3 * 0.55 + Vector3.UP).normalized()
			_quad(building_st, wtl2, wtr2, otr, otl, roof_n,
				Vector2(-2.0, 0.0), Vector2(-2.0, 0.0), Vector2(-2.0, 0.0), Vector2(-2.0, 0.0), color)
			front_detail_count += 1
		if has_garage:
			var gar_c: Vector2 = fmid + fdir * gar_off
			var g3: Vector3 = Vector3(gar_c.x, 0.0, gar_c.y)
			_prop_box(g3 + fout3 * 0.03 + Vector3(0.0, 1.16, 0.0), Vector3(2.62, 2.32, 0.06), fyaw, Color(0.30, 0.30, 0.31))
			_prop_box(g3 + fout3 * 0.07 + Vector3(0.0, 1.08, 0.0), Vector3(2.44, 2.16, 0.05), fyaw, Color(0.66, 0.67, 0.68))
			for si3 in range(4):
				_prop_box(g3 + fout3 * 0.10 + Vector3(0.0, 0.42 + float(si3) * 0.48, 0.0), Vector3(2.44, 0.05, 0.03), fyaw, Color(0.48, 0.49, 0.50))
			var dn1: Vector3 = g3 - falong3 * 1.3 + fout3 * 0.10 + Vector3(0.0, 0.145, 0.0)
			var dn2: Vector3 = g3 + falong3 * 1.3 + fout3 * 0.10 + Vector3(0.0, 0.145, 0.0)
			var df1: Vector3 = dn1 + fout3 * drive_len
			var df2: Vector3 = dn2 + fout3 * drive_len
			_quad(flat_st, dn1, df1, df2, dn2, Vector3.UP, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, drive_col)
			front_detail_count += 2
		var path_side: float = -1.0 if has_garage and gar_off > 0.0 else 1.0
		var path_c: Vector2 = fmid + fdir * (path_side * f_len * 0.16) + f_nrm * 0.10
		var p3: Vector3 = Vector3(path_c.x, 0.145, path_c.y)
		var pn1: Vector3 = p3 - falong3 * 0.55
		var pn2: Vector3 = p3 + falong3 * 0.55
		var pf1: Vector3 = pn1 + fout3 * drive_len
		var pf2: Vector3 = pn2 + fout3 * drive_len
		_quad(flat_st, pn1, pf1, pf2, pn2, Vector3.UP, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, drive_col.darkened(0.05))
		front_detail_count += 1
		var lb_c: Vector2 = path_c + fdir * (path_side * 0.85) + f_nrm * minf(drive_len - 0.3, 1.4)
		var lb3: Vector3 = Vector3(lb_c.x, 0.0, lb_c.y)
		_prop_box(lb3 + Vector3(0.0, 0.40, 0.0), Vector3(0.09, 0.80, 0.09), fyaw, Color(0.16, 0.18, 0.16))
		_prop_box(lb3 + Vector3(0.0, 0.92, 0.0), Vector3(0.44, 0.22, 0.26), fyaw, Color(0.14, 0.20, 0.14))
		front_detail_count += 1
		# Front fence or hedge along the boundary with gaps at the path and
		# driveway, posts and rails (or a clipped hedge), collided like the
		# OSM fences so cars notice it.
		var fence_h: float = _hash01(b.center + Vector2(63.7, 19.1))
		if fence_h < 0.82:
			var out_f: float = clampf(drive_len - 0.6, 1.2, 2.6)
			var gaps_f: Array[Vector2] = []
			gaps_f.append(Vector2(path_side * f_len * 0.16 - 0.8, path_side * f_len * 0.16 + 0.8))
			if has_garage:
				gaps_f.append(Vector2(gar_off - 1.55, gar_off + 1.55))
			var spans_f: Array[Vector2] = []
			var cur_f: float = -f_len * 0.5 + 0.3
			var sorted_gaps: Array[Vector2] = gaps_f.duplicate()
			sorted_gaps.sort()
			for gap_f: Vector2 in sorted_gaps:
				if gap_f.x > cur_f:
					spans_f.append(Vector2(cur_f, gap_f.x))
				cur_f = maxf(cur_f, gap_f.y)
			if f_len * 0.5 - 0.3 > cur_f:
				spans_f.append(Vector2(cur_f, f_len * 0.5 - 0.3))
			var hedge_f: bool = fence_h < 0.28
			for span_f: Vector2 in spans_f:
				var seg_len: float = span_f.y - span_f.x
				if seg_len < 0.8:
					continue
				var seg_mid: Vector2 = fmid + fdir * ((span_f.x + span_f.y) * 0.5) + f_nrm * out_f
				var seg3: Vector3 = Vector3(seg_mid.x, 0.0, seg_mid.y)
				if hedge_f:
					_prop_box(seg3 + Vector3(0.0, 0.42, 0.0), Vector3(seg_len, 0.84, 0.38), fyaw, Color(0.16, 0.30, 0.14))
				else:
					_prop_box(seg3 + Vector3(0.0, 0.72, 0.0), Vector3(seg_len, 0.07, 0.05), fyaw, Color(0.88, 0.87, 0.83))
					_prop_box(seg3 + Vector3(0.0, 0.38, 0.0), Vector3(seg_len, 0.07, 0.05), fyaw, Color(0.88, 0.87, 0.83))
					var n_post: int = maxi(2, int(seg_len / 1.8))
					for pi_f in range(n_post + 1):
						var ps_f: float = lerpf(span_f.x, span_f.y, float(pi_f) / float(n_post))
						var pp_f: Vector2 = fmid + fdir * ps_f + f_nrm * out_f
						_prop_box(Vector3(pp_f.x, 0.45, pp_f.y), Vector3(0.10, 0.90, 0.10), fyaw, Color(0.92, 0.91, 0.87))
				colliders.append({"center": Vector3(seg_mid.x, 0.45, seg_mid.y), "size": Vector3(seg_len, 0.9, 0.38), "yaw": fyaw})
				fence_count += 1
			# A gate leaf in the path gap for most fenced homes: bars
			# and rails (pale pales to match a picket fence, dark metal
			# on a hedge), swung ajar by hash so streets look lived in.
			if _hash01(b.center + Vector2(17.9, 71.3)) < 0.85:
				var gate_off_g: float = path_side * f_len * 0.16
				var hinge_g: Vector2 = fmid + fdir * (gate_off_g - 0.8) + f_nrm * out_f
				var ajar_g: float = _hash01(b.center + Vector2(23.7, 5.1)) * 0.55
				var gdir_g: Vector2 = fdir.rotated(ajar_g)
				var gyaw_g: float = atan2(-gdir_g.y, gdir_g.x)
				var gate_col_g: Color = Color(0.16, 0.17, 0.18) if hedge_f else Color(0.92, 0.91, 0.87)
				for bi_g in range(6):
					var bp_g: Vector2 = hinge_g + gdir_g * ((float(bi_g) + 0.5) / 6.0 * 1.6)
					_prop_box(Vector3(bp_g.x, 0.45, bp_g.y), Vector3(0.055, 0.90, 0.04), gyaw_g, gate_col_g)
				for ry_g: float in [0.68, 0.28]:
					var rp_g: Vector2 = hinge_g + gdir_g * 0.8
					_prop_box(Vector3(rp_g.x, ry_g, rp_g.y), Vector3(1.6, 0.07, 0.045), gyaw_g, gate_col_g)
				var gc_g: Vector2 = hinge_g + gdir_g * 0.8
				colliders.append({"center": Vector3(gc_g.x, 0.45, gc_g.y), "size": Vector3(1.6, 0.9, 0.10), "yaw": gyaw_g})
				gate_count += 1
		# Wall air-conditioning units beside the front windows.
		var ac_h: float = _hash01(b.center + Vector2(27.9, 44.3))
		if ac_h < 0.62:
			var ac_offs: Array[float] = [-f_len * 0.24]
			if ac_h < 0.30:
				ac_offs.append(f_len * 0.12)
			for ac_o: float in ac_offs:
				var ac_c: Vector2 = fmid + fdir * ac_o + f_nrm * 0.17
				var ac3: Vector3 = Vector3(ac_c.x, 2.35, ac_c.y)
				_prop_box(ac3, Vector3(0.85, 0.60, 0.28), fyaw, Color(0.80, 0.81, 0.80))
				_prop_box(ac3 + fout3 * 0.15, Vector3(0.70, 0.44, 0.03), fyaw, Color(0.30, 0.31, 0.32))
			front_detail_count += 1
		# Canvas window awnings over ground-floor front windows on
		# some homes: sloped shade with a valance drop, skipping the
		# bay window span.
		if _hash01(b.center + Vector2(91.7, 29.3)) < 0.5:
			var pitch_w: float = 3.6
			var n_wb: int = maxi(1, int(round(f_len / pitch_w)))
			var rem_w: float = f_len - float(n_wb) * pitch_w
			var bay_s: float = f_len * 0.5 + bay_off if (wall_hash < 0.68 and f_len >= 6.0) else 9999.0
			var awn_cols: Array[Color] = [Color(0.20, 0.45, 0.30), Color(0.80, 0.72, 0.55), Color(0.55, 0.25, 0.20)]
			for bw in range(n_wb):
				var s_wc: float = (float(bw) + 0.5) * pitch_w + rem_w * 0.5
				if absf(s_wc - bay_s) < 1.5:
					continue
				if _hash01(b.center + Vector2(float(bw) * 7.3, 3.9)) < 0.42:
					var awn_col: Color = awn_cols[bw % awn_cols.size()]
					_flat_quad(
						_edge_pt(f_a, fdir, f_nrm, s_wc - 0.75, 0.05, 2.86), _edge_pt(f_a, fdir, f_nrm, s_wc + 0.75, 0.05, 2.86),
						_edge_pt(f_a, fdir, f_nrm, s_wc + 0.75, 0.62, 2.62), _edge_pt(f_a, fdir, f_nrm, s_wc - 0.75, 0.62, 2.62),
						awn_col, Vector3.UP)
					_flat_quad(
						_edge_pt(f_a, fdir, f_nrm, s_wc - 0.75, 0.62, 2.62), _edge_pt(f_a, fdir, f_nrm, s_wc + 0.75, 0.62, 2.62),
						_edge_pt(f_a, fdir, f_nrm, s_wc + 0.75, 0.62, 2.48), _edge_pt(f_a, fdir, f_nrm, s_wc - 0.75, 0.62, 2.48),
						awn_col.darkened(0.18), Vector3(f_nrm.x, 0.0, f_nrm.y))
					awn_count += 1
		# Wheelie bins parked by the driveway (or path), green waste and
		# recycling yellow-top, red general waste.
		var bin_s: float = gar_off + 1.85 if has_garage else path_side * f_len * 0.16 + 0.95
		var bin_cols: Array[Color] = [Color(0.62, 0.11, 0.10), Color(0.85, 0.68, 0.12)]
		for bi_f in range(2):
			var bin_c: Vector2 = fmid + fdir * (bin_s + float(bi_f) * 0.55) + f_nrm * 0.55
			var bin3: Vector3 = Vector3(bin_c.x, 0.0, bin_c.y)
			_prop_box(bin3 + Vector3(0.0, 0.48, 0.0), Vector3(0.50, 0.96, 0.55), fyaw, Color(0.13, 0.30, 0.13))
			_prop_box(bin3 + Vector3(0.0, 0.99, 0.0), Vector3(0.54, 0.07, 0.58), fyaw, bin_cols[bi_f])
		front_detail_count += 1
		# Hills Hoist clothesline out the back: pole, crossed arms, square
		# frame and a sheet hanging limp in the still air.
		var rear_pt: Vector2 = b.center - f_nrm * ((fmid - b.center).dot(f_nrm) + 2.2)
		var rp3: Vector3 = Vector3(rear_pt.x, 0.0, rear_pt.y)
		var galv: Color = Color(0.62, 0.63, 0.64)
		_prop_box(rp3 + Vector3(0.0, 0.98, 0.0), Vector3(0.09, 1.96, 0.09), fyaw, galv)
		_prop_box(rp3 + Vector3(0.0, 1.92, 0.0), Vector3(3.3, 0.045, 0.045), fyaw, galv)
		_prop_box(rp3 + Vector3(0.0, 1.92, 0.0), Vector3(3.3, 0.045, 0.045), fyaw + PI * 0.5, galv)
		for ai_f in range(4):
			var ang_f: float = fyaw + float(ai_f) * PI * 0.5
			var off_f: Vector3 = Vector3(cos(ang_f), 0.0, -sin(ang_f)) * 1.18
			_prop_box(rp3 + off_f + Vector3(0.0, 1.92, 0.0), Vector3(2.36, 0.035, 0.035), fyaw + float(ai_f) * PI * 0.5 + PI * 0.5, galv)
		var sheet_off: Vector3 = Vector3(cos(fyaw), 0.0, -sin(fyaw)) * 1.18
		_prop_box(rp3 + sheet_off + Vector3(0.0, 1.45, 0.0), Vector3(1.7, 0.9, 0.03), fyaw + PI * 0.5, Color(0.94, 0.94, 0.92))
		yard_count += 1
		# Terrace parapet band across the front of double-storey homes:
		# the stucco strip with its cap that fronts the pitched roof.
		if pitched and height >= 5.5 and _hash01(b.center + Vector2(17.7, 61.3)) < 0.6:
			var par_c: Vector3 = Vector3(fmid.x + f_nrm.x * 0.06, height - 0.55, fmid.y + f_nrm.y * 0.06)
			_prop_box(par_c, Vector3(f_len * 0.98, 0.52, 0.20), fyaw, color.darkened(0.04))
			_prop_box(par_c + Vector3(0.0, 0.30, 0.0), Vector3(f_len * 0.98, 0.09, 0.28), fyaw, Color(0.84, 0.82, 0.77))
			terrace_count += 1
		# Rear lane garage at the back of the block, door facing the lane.
		if _hash01(b.center + Vector2(45.5, 23.9)) < 0.45:
			var rg_c: Vector2 = rear_pt + fdir * 3.9
			var rg3: Vector3 = Vector3(rg_c.x, 0.0, rg_c.y)
			_prop_box(rg3 + Vector3(0.0, 1.25, 0.0), Vector3(5.4, 2.5, 3.2), fyaw, Color(0.52, 0.36, 0.28))
			_prop_box(rg3 + Vector3(0.0, 2.58, 0.0), Vector3(5.65, 0.18, 3.45), fyaw, Color(0.30, 0.26, 0.24))
			var rgd_c: Vector3 = rg3 - fout3 * 1.64 + Vector3(0.0, 1.03, 0.0)
			_prop_box(rgd_c, Vector3(2.6, 2.06, 0.08), fyaw, Color(0.64, 0.65, 0.66))
			reargarage_count += 1
		# Cottage veranda over the path section: chamfered posts and a
		# skillion roof sloping out from the wall (weatherboard homes
		# and some others wear one).
		if f_len >= 7.0 and (b.material == 3 or _hash01(b.center + Vector2(59.7, 31.1)) < 0.35):
			var vs_c: float = path_side * f_len * 0.16
			var vw_c: float = 1.8
			for ps_v in [-1.0, 1.0]:
				var post_v: Vector2 = fmid + fdir * (vs_c + ps_v * vw_c) + f_nrm * 1.55
				_prop_box(Vector3(post_v.x, 1.25, post_v.y), Vector3(0.10, 2.5, 0.10), fyaw, Color(0.90, 0.89, 0.85))
			var vw0l: Vector2 = fmid + fdir * (vs_c - vw_c - 0.3)
			var vw0r: Vector2 = fmid + fdir * (vs_c + vw_c + 0.3)
			var vq_a: Vector3 = Vector3(vw0l.x + f_nrm.x * 0.05, 2.95, vw0l.y + f_nrm.y * 0.05)
			var vq_b: Vector3 = Vector3(vw0r.x + f_nrm.x * 0.05, 2.95, vw0r.y + f_nrm.y * 0.05)
			var vq_c: Vector3 = Vector3(vw0r.x + f_nrm.x * 1.75, 2.52, vw0r.y + f_nrm.y * 1.75)
			var vq_d: Vector3 = Vector3(vw0l.x + f_nrm.x * 1.75, 2.52, vw0l.y + f_nrm.y * 1.75)
			var vq_n: Vector3 = (Vector3(f_nrm.x, 0.0, f_nrm.y) * -0.42 + Vector3.UP).normalized()
			_quad(flat_st, vq_a, vq_b, vq_c, vq_d, vq_n, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Color(0.60, 0.61, 0.60))
			var val_c: Vector2 = fmid + fdir * vs_c + f_nrm * 1.72
			_prop_box(Vector3(val_c.x, 2.36, val_c.y), Vector3(vw_c * 2.0 + 0.7, 0.20, 0.05), fyaw, Color(0.92, 0.91, 0.87))
			veranda_count += 1
		# Garden beds along the front wall: soil strip with shrubs and
		# the odd flower clump, gaps at bay, path and garage.
		if _hash01(b.center + Vector2(83.3, 47.9)) < 0.6:
			var bed_gaps: Array[Vector2] = [Vector2(bay_off - 1.35, bay_off + 1.35), Vector2(path_side * f_len * 0.16 - 0.85, path_side * f_len * 0.16 + 0.85)]
			if has_garage:
				bed_gaps.append(Vector2(gar_off - 1.6, gar_off + 1.6))
			var bed_spans: Array[Vector2] = []
			var cur_g: float = -f_len * 0.36
			bed_gaps.sort()
			for gap_g: Vector2 in bed_gaps:
				if gap_g.x > cur_g:
					bed_spans.append(Vector2(cur_g, gap_g.x))
				cur_g = maxf(cur_g, gap_g.y)
			if f_len * 0.36 > cur_g:
				bed_spans.append(Vector2(cur_g, f_len * 0.36))
			var shrub_cols: Array[Color] = [Color(0.18, 0.34, 0.16), Color(0.24, 0.40, 0.18), Color(0.15, 0.28, 0.20)]
			var flower_cols: Array[Color] = [Color(0.85, 0.30, 0.35), Color(0.92, 0.72, 0.20), Color(0.55, 0.35, 0.75)]
			for span_g: Vector2 in bed_spans:
				var glen: float = span_g.y - span_g.x
				if glen < 0.7:
					continue
				var gmid: Vector2 = fmid + fdir * ((span_g.x + span_g.y) * 0.5) + f_nrm * 0.48
				_prop_box(Vector3(gmid.x, 0.07, gmid.y), Vector3(glen, 0.14, 0.66), fyaw, Color(0.24, 0.17, 0.11))
				var n_sh: int = maxi(1, int(glen / 1.1))
				for si_g in range(n_sh):
					var ss_g: float = lerpf(span_g.x + 0.35, span_g.y - 0.35, (float(si_g) + 0.5) / float(n_sh)) if n_sh > 1 else (span_g.x + span_g.y) * 0.5
					var sh_c: Vector2 = fmid + fdir * ss_g + f_nrm * 0.48
					var sh_h: float = _hash01(b.center + Vector2(ss_g * 3.7, 9.3))
					_prop_box(Vector3(sh_c.x, 0.32 + sh_h * 0.1, sh_c.y), Vector3(0.58, 0.42 + sh_h * 0.25, 0.46), fyaw + sh_h * 0.6, shrub_cols[si_g % shrub_cols.size()])
					if sh_h < 0.42:
						_prop_box(Vector3(sh_c.x, 0.62 + sh_h * 0.25, sh_c.y), Vector3(0.16, 0.14, 0.16), fyaw, flower_cols[si_g % flower_cols.size()])
				garden_count += 1
		# Backyard play gear: trampoline or a cubby house by the lane.
		var play_h: float = _hash01(b.center + Vector2(37.7, 71.9))
		if play_h < 0.38:
			var tr_c: Vector2 = rear_pt - fdir * 3.9
			var tr3: Vector3 = Vector3(tr_c.x, 0.0, tr_c.y)
			_prop_box(tr3 + Vector3(0.0, 0.78, 0.0), Vector3(3.3, 0.22, 3.3), fyaw, Color(0.16, 0.22, 0.45))
			_prop_box(tr3 + Vector3(0.0, 0.92, 0.0), Vector3(3.0, 0.06, 3.0), fyaw, Color(0.07, 0.07, 0.08))
			for lx_g in [-1.45, 1.45]:
				for lz_g in [-1.45, 1.45]:
					var leg_o: Vector3 = Vector3(cos(fyaw) * lx_g + sin(fyaw) * lz_g, 0.0, -sin(fyaw) * lx_g + cos(fyaw) * lz_g)
					_prop_box(tr3 + leg_o + Vector3(0.0, 0.39, 0.0), Vector3(0.10, 0.78, 0.10), fyaw, Color(0.55, 0.56, 0.57))
			play_count += 1
		elif play_h < 0.55:
			var cu_c: Vector2 = rear_pt - fdir * 3.9 - f_nrm * 0.8
			var cu3: Vector3 = Vector3(cu_c.x, 0.0, cu_c.y)
			_prop_box(cu3 + Vector3(0.0, 0.75, 0.0), Vector3(1.7, 1.5, 1.7), fyaw, Color(0.72, 0.62, 0.45))
			_prop_box(cu3 + Vector3(0.0, 1.78, 0.0), Vector3(2.05, 0.55, 2.05), fyaw + PI * 0.25, Color(0.62, 0.36, 0.24))
			var cud_c: Vector3 = cu3 + fout3 * 0.88 + Vector3(0.0, 0.62, 0.0)
			_prop_box(cud_c, Vector3(0.55, 1.05, 0.06), fyaw, Color(0.30, 0.20, 0.12))
			play_count += 1
		# Rainwater tank down the side of the house: pale cylinder on
		# a low stand, ubiquitous in real backyards here.
		if _hash01(b.center + Vector2(11.9, 57.3)) < 0.4:
			var tank_pt: Vector2 = rear_pt - fdir * 2.2 - f_nrm * 0.4
			var tcu2: float = tank_pt.dot(u)
			var tcv2: float = tank_pt.dot(v)
			var tank_col: Color = Color(0.62, 0.68, 0.60) if _hash01(b.center + Vector2(3.3, 8.8)) < 0.5 else Color(0.58, 0.60, 0.62)
			_roof_cyl(u, v, tcu2, tcv2, 0.85, 0.08, 1.72, 10, tank_col, tank_col.darkened(0.18))
			tank_count += 1
		# Carport at the front corner: four posts, flat roof, a simple
		# car parked beneath and its own driveway slab to the street.
		if f_len >= 8.0 and _hash01(b.center + Vector2(69.1, 41.7)) < 0.4:
			var car_side: float = -1.0 if has_garage and gar_off > 0.0 else 1.0
			var car_off: float = (f_len * 0.5 - 2.0) * car_side
			var cp_c: Vector2 = fmid + fdir * car_off + f_nrm * 1.9
			var cp3: Vector3 = Vector3(cp_c.x, 0.0, cp_c.y)
			for px_c in [-2.3, 2.3]:
				for pz_c in [-1.15, 1.15]:
					var post_o: Vector3 = Vector3(cos(fyaw) * px_c + sin(fyaw) * pz_c, 0.0, -sin(fyaw) * px_c + cos(fyaw) * pz_c)
					_prop_box(cp3 + post_o + Vector3(0.0, 1.15, 0.0), Vector3(0.10, 2.3, 0.10), fyaw, Color(0.42, 0.40, 0.37))
			_prop_box(cp3 + Vector3(0.0, 2.36, 0.0), Vector3(5.1, 0.09, 2.7), fyaw, Color(0.58, 0.59, 0.60))
			_prop_box(cp3 + Vector3(0.0, 0.22, 0.0), Vector3(4.3, 0.30, 1.78), fyaw, Color(0.08, 0.08, 0.09))
			var car_cols_c: Array[Color] = [Color(0.55, 0.16, 0.14), Color(0.20, 0.32, 0.55), Color(0.75, 0.75, 0.73)]
			var carport_car_col: Color = car_cols_c[int(wall_hash * 2.99) % 3]
			_prop_box(cp3 + Vector3(0.0, 0.62, 0.0), Vector3(4.2, 0.55, 1.72), fyaw, carport_car_col)
			_prop_box(cp3 + Vector3(0.0, 1.08, 0.0), Vector3(2.1, 0.48, 1.58), fyaw, Color(0.13, 0.16, 0.20))
			var cdn1: Vector3 = Vector3(cp_c.x - fdir.x * 1.4 + f_nrm.x * -1.8, 0.145, cp_c.y - fdir.y * 1.4 + f_nrm.y * -1.8)
			var cdn2: Vector3 = Vector3(cp_c.x + fdir.x * 1.4 + f_nrm.x * -1.8, 0.145, cp_c.y + fdir.y * 1.4 + f_nrm.y * -1.8)
			var cdf1: Vector3 = cdn1 + fout3 * drive_len
			var cdf2: Vector3 = cdn2 + fout3 * drive_len
			_quad(flat_st, cdn1, cdf1, cdf2, cdn2, Vector3.UP, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, conc)
			carport_count += 1
		# Backyard pergola: posts, bearer beams and rafter slats over
		# the patio behind the house.
		if _hash01(b.center + Vector2(21.7, 83.9)) < 0.45:
			var pg_c: Vector2 = rear_pt + fdir * 2.1 - f_nrm * 0.5
			var pg3: Vector3 = Vector3(pg_c.x, 0.0, pg_c.y)
			var timb: Color = Color(0.55, 0.42, 0.30)
			for px_p in [-1.7, 1.7]:
				for pz_p in [-1.3, 1.3]:
					var ppost_o: Vector3 = Vector3(cos(fyaw) * px_p + sin(fyaw) * pz_p, 0.0, -sin(fyaw) * px_p + cos(fyaw) * pz_p)
					_prop_box(pg3 + ppost_o + Vector3(0.0, 1.18, 0.0), Vector3(0.12, 2.36, 0.12), fyaw, timb.darkened(0.1))
			for pz_b in [-1.3, 1.3]:
				var beam_o: Vector3 = Vector3(sin(fyaw) * pz_b, 0.0, cos(fyaw) * pz_b)
				_prop_box(pg3 + beam_o + Vector3(0.0, 2.42, 0.0), Vector3(3.9, 0.10, 0.13), fyaw, timb)
			for sl_p in range(6):
				var sl_o: float = -1.75 + float(sl_p) * 0.7
				var slat_o: Vector3 = Vector3(cos(fyaw) * sl_o, 0.0, -sin(fyaw) * sl_o)
				_prop_box(pg3 + slat_o + Vector3(0.0, 2.52, 0.0), Vector3(0.13, 0.06, 3.1), fyaw, timb.lightened(0.06))
			pergola_count += 1
		# Garden shed tucked at the back corner: pale body, flat cap
		# and a door facing the house.
		if _hash01(b.center + Vector2(53.3, 13.1)) < 0.4:
			var sh_c2: Vector2 = rear_pt - fdir * 5.4 - f_nrm * 1.2
			var sh3: Vector3 = Vector3(sh_c2.x, 0.0, sh_c2.y)
			var shed_col: Color = Color(0.55, 0.62, 0.52) if wall_hash < 0.5 else Color(0.60, 0.61, 0.62)
			_prop_box(sh3 + Vector3(0.0, 1.03, 0.0), Vector3(2.3, 2.06, 1.9), fyaw, shed_col)
			_prop_box(sh3 + Vector3(0.0, 2.12, 0.0), Vector3(2.55, 0.14, 2.15), fyaw, Color(0.32, 0.33, 0.34))
			_prop_box(sh3 + fout3 * 0.98 + Vector3(0.0, 0.85, 0.0), Vector3(0.82, 1.62, 0.06), fyaw, shed_col.darkened(0.25))
			shed_count += 1
		# Glass lean-to sunroom along the back wall: sloped glass
		# roof, glazed ends and a concrete slab floor.
		if _hash01(b.center + Vector2(77.7, 29.9)) < 0.32:
			var lt_c: Vector2 = rear_pt - fdir * 1.8
			var lt_w: float = 3.4
			var lt_d: float = 1.9
			var glass_lt: Color = Color(0.55, 0.68, 0.74)
			var wl_l: Vector3 = Vector3(lt_c.x - fdir.x * lt_w * 0.5 - f_nrm.x * 0.06, 2.55, lt_c.y - fdir.y * lt_w * 0.5 - f_nrm.y * 0.06)
			var wl_r: Vector3 = Vector3(lt_c.x + fdir.x * lt_w * 0.5 - f_nrm.x * 0.06, 2.55, lt_c.y + fdir.y * lt_w * 0.5 - f_nrm.y * 0.06)
			var ol_l: Vector3 = Vector3(lt_c.x - fdir.x * lt_w * 0.5 - f_nrm.x * (0.06 + lt_d), 1.98, lt_c.y - fdir.y * lt_w * 0.5 - f_nrm.y * (0.06 + lt_d))
			var ol_r: Vector3 = Vector3(lt_c.x + fdir.x * lt_w * 0.5 - f_nrm.x * (0.06 + lt_d), 1.98, lt_c.y + fdir.y * lt_w * 0.5 - f_nrm.y * (0.06 + lt_d))
			_flat_quad(wl_l, wl_r, ol_r, ol_l, glass_lt, Vector3.UP)
			var ob_l: Vector3 = Vector3(ol_l.x, 0.10, ol_l.z)
			var ob_r: Vector3 = Vector3(ol_r.x, 0.10, ol_r.z)
			var wb_l: Vector3 = Vector3(wl_l.x, 0.10, wl_l.z)
			var wb_r: Vector3 = Vector3(wl_r.x, 0.10, wl_r.z)
			_flat_quad(wb_l, ob_l, ol_l, wl_l, glass_lt, Vector3(-fdir.x, 0.0, -fdir.y))
			_flat_quad(ob_r, wb_r, wl_r, ol_r, glass_lt, Vector3(fdir.x, 0.0, fdir.y))
			_quad(flat_st, wb_l + Vector3(0.0, 0.035, 0.0), ob_l + Vector3(0.0, 0.035, 0.0), ob_r + Vector3(0.0, 0.035, 0.0), wb_r + Vector3(0.0, 0.035, 0.0), Vector3.UP, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, conc)
			for post_lt in [-1.0, 1.0]:
				var pp_lt: Vector3 = ol_l.lerp(ol_r, 0.5 + post_lt * 0.48)
				_prop_box(Vector3(pp_lt.x, 1.0, pp_lt.z), Vector3(0.09, 2.0, 0.09), fyaw, Color(0.36, 0.37, 0.38))
			lean_count += 1
		# Backyard pool: pale coping stones around bright cyan
		# water with a diving board at the deep end.
		if _hash01(b.center + Vector2(41.3, 73.7)) < 0.16:
			var pool_c: Vector2 = rear_pt - f_nrm * 7.2 - fdir * 3.2
			var cop_c: Color = Color(0.82, 0.80, 0.74)
			for pn_s in [-1.75, 1.75]:
				var cp_s: Vector2 = pool_c + f_nrm * pn_s
				_prop_box(Vector3(cp_s.x, 0.08, cp_s.y), Vector3(7.4, 0.16, 0.34), fyaw, cop_c)
			for pt_s in [-3.65, 3.65]:
				var cp_t: Vector2 = pool_c + fdir * pt_s
				_prop_box(Vector3(cp_t.x, 0.08, cp_t.y), Vector3(0.34, 0.16, 3.84), fyaw, cop_c)
			var wc0: Vector2 = pool_c - fdir * 3.5 - f_nrm * 1.6
			var wc1: Vector2 = pool_c + fdir * 3.5 - f_nrm * 1.6
			var wc2: Vector2 = pool_c + fdir * 3.5 + f_nrm * 1.6
			var wc3: Vector2 = pool_c - fdir * 3.5 + f_nrm * 1.6
			_quad(flat_st, Vector3(wc0.x, 0.10, wc0.y), Vector3(wc1.x, 0.10, wc1.y), Vector3(wc2.x, 0.10, wc2.y), Vector3(wc3.x, 0.10, wc3.y), Vector3.UP, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Color(0.20, 0.62, 0.72))
			var bd_c: Vector2 = pool_c + fdir * 4.05
			_prop_box(Vector3(bd_c.x, 0.62, bd_c.y), Vector3(1.7, 0.07, 0.52), fyaw, Color(0.85, 0.85, 0.86))
			for bp_s in [-0.16, 0.16]:
				var bp_c: Vector2 = bd_c + f_nrm * bp_s - fdir * 0.55
				_prop_box(Vector3(bp_c.x, 0.30, bp_c.y), Vector3(0.09, 0.60, 0.09), fyaw, Color(0.45, 0.46, 0.47))
			pool_count += 1
		# Little porch hood over the front door: sloped slab with
		# a valance drop above the path side of the frontage.
		if _hash01(b.center + Vector2(58.8, 44.1)) < 0.45:
			var hd_c: Vector2 = fmid + fdir * (path_side * f_len * 0.16) + f_nrm * 0.45
			var hd_w: float = 0.85
			var p_in_l: Vector3 = Vector3(hd_c.x - fdir.x * hd_w - f_nrm.x * 0.45, 2.50, hd_c.y - fdir.y * hd_w - f_nrm.y * 0.45)
			var p_in_r: Vector3 = Vector3(hd_c.x + fdir.x * hd_w - f_nrm.x * 0.45, 2.50, hd_c.y + fdir.y * hd_w - f_nrm.y * 0.45)
			var p_out_l: Vector3 = Vector3(hd_c.x - fdir.x * hd_w + f_nrm.x * 0.45, 2.26, hd_c.y - fdir.y * hd_w + f_nrm.y * 0.45)
			var p_out_r: Vector3 = Vector3(hd_c.x + fdir.x * hd_w + f_nrm.x * 0.45, 2.26, hd_c.y + fdir.y * hd_w + f_nrm.y * 0.45)
			_flat_quad(p_in_l, p_in_r, p_out_r, p_out_l, color.darkened(0.22), Vector3.UP)
			_flat_quad(p_out_l, p_out_r, p_out_r + Vector3(0.0, -0.14, 0.0), p_out_l + Vector3(0.0, -0.14, 0.0), color.darkened(0.30), Vector3(f_nrm.x, 0.0, f_nrm.y))
			hood_count += 1
		# Wall lanterns flanking the front door: dark lantern
		# boxes with warm glass cores.
		if _hash01(b.center + Vector2(66.6, 38.3)) < 0.5:
			var dr_c: Vector2 = fmid + fdir * (path_side * f_len * 0.16) + f_nrm * 0.14
			for ln_s in [-0.62, 0.62]:
				var ln_c: Vector2 = dr_c + fdir * ln_s
				_prop_box(Vector3(ln_c.x, 2.12, ln_c.y), Vector3(0.16, 0.26, 0.16), fyaw, Color(0.16, 0.16, 0.17))
				_prop_box(Vector3(ln_c.x, 2.12, ln_c.y), Vector3(0.10, 0.17, 0.10), fyaw, Color(0.95, 0.85, 0.58))
			lantern_count += 1
		# Rear timber deck off the back door: planked slab on
		# stub legs with two steps down to the lawn.
		if _hash01(b.center + Vector2(83.5, 21.4)) < 0.40:
			var dk_c: Vector2 = rear_pt - f_nrm * 1.7 + fdir * 1.6
			var dk3: Vector3 = Vector3(dk_c.x, 0.0, dk_c.y)
			var dk_col: Color = Color(0.52, 0.40, 0.28)
			_prop_box(dk3 + Vector3(0.0, 0.20, 0.0), Vector3(3.3, 0.14, 2.3), fyaw, dk_col)
			for lx_dk in [-1.45, 1.45]:
				for lz_dk in [-0.95, 0.95]:
					var leg_o: Vector3 = Vector3(cos(fyaw) * lx_dk + sin(fyaw) * lz_dk, 0.0, -sin(fyaw) * lx_dk + cos(fyaw) * lz_dk)
					_prop_box(dk3 + leg_o + Vector3(0.0, 0.07, 0.0), Vector3(0.12, 0.14, 0.12), fyaw, dk_col.darkened(0.2))
			for st_dk in range(2):
				var st_off: Vector2 = dk_c - f_nrm * (1.32 + float(st_dk) * 0.30)
				_prop_box(Vector3(st_off.x, 0.16 - float(st_dk) * 0.07, st_off.y), Vector3(1.5, 0.10, 0.30), fyaw, dk_col.lightened(0.05))
			deck_count += 1
		# Garden gnome sentry by the front path: blue coat,
		# red conical hat (diamond-reading box at this scale).
		if _hash01(b.center + Vector2(27.3, 88.8)) < 0.25:
			var gn_c: Vector2 = fmid + fdir * (path_side * f_len * 0.16 + 1.1) + f_nrm * 1.25
			var gn3: Vector3 = Vector3(gn_c.x, 0.0, gn_c.y)
			_prop_box(gn3 + Vector3(0.0, 0.14, 0.0), Vector3(0.20, 0.28, 0.20), fyaw, Color(0.20, 0.30, 0.62))
			_prop_box(gn3 + Vector3(0.0, 0.38, 0.0), Vector3(0.24, 0.20, 0.24), fyaw + 0.78, Color(0.75, 0.18, 0.14))
			gnome_count += 1
	# Apartment blocks: real balcony slabs with railings on the street
	# face each floor, matching the shader's window rows, plus an
	# entrance canopy at the centre of the frontage.
	if f_found and b.kind == 1 and height >= BALCONY_MIN_HEIGHT:
		var fdir_a: Vector2 = (f_b - f_a).normalized()
		var fmid_a: Vector2 = (f_a + f_b) * 0.5
		var fout_a: Vector3 = Vector3(f_nrm.x, 0.0, f_nrm.y)
		var fyaw_a: float = atan2(-fdir_a.y, fdir_a.x)
		var n_fl: int = clampi(int(height / 3.4), 1, 10)
		var n_ba: int = clampi(int(f_len / 3.6), 1, 9)
		for fl_a in range(1, n_fl):
			var y_slab: float = float(fl_a) * 3.4 + 0.92
			if y_slab > height - 1.2:
				break
			for ba_a in range(n_ba):
				var s_ba: float = -f_len * 0.5 + (float(ba_a) + 0.5) * (f_len / float(n_ba))
				var bc_a: Vector2 = fmid_a + fdir_a * s_ba
				var slab_c: Vector3 = Vector3(bc_a.x + f_nrm.x * 0.58, y_slab, bc_a.y + f_nrm.y * 0.58)
				_prop_box(slab_c, Vector3(3.0, 0.16, 1.18), fyaw_a, Color(0.70, 0.69, 0.66))
				var rail_c: Vector3 = Vector3(bc_a.x + f_nrm.x * 1.14, y_slab + 0.42, bc_a.y + f_nrm.y * 1.14)
				var rail_col: Color = Color(0.45, 0.62, 0.68) if _hash01(b.center + Vector2(float(ba_a) * 3.1, float(fl_a) * 7.7)) < 0.5 else Color(0.16, 0.17, 0.19)
				_prop_box(rail_c, Vector3(3.0, 0.62, 0.05), fyaw_a, rail_col)
				if _hash01(b.center + Vector2(float(ba_a) * 6.3 + 3.0, float(fl_a) * 4.9)) < 0.4:
					var scr_col: Color = Color(0.45, 0.38, 0.30) if _hash01(b.center + Vector2(float(ba_a) * 2.7, float(fl_a) * 9.1)) < 0.5 else Color(0.25, 0.27, 0.29)
					for sd_a in [-1.47, 1.47]:
						var scr_c: Vector3 = slab_c + Vector3(fdir_a.x, 0.0, fdir_a.y) * sd_a + Vector3(0.0, 0.50, 0.0)
						_prop_box(scr_c, Vector3(0.05, 0.85, 1.12), fyaw_a, scr_col)
					balscreen_count += 1
				balcony_count += 1
		if f_len >= 6.0:
			var can_c: Vector3 = Vector3(fmid_a.x + f_nrm.x * 0.75, 2.95, fmid_a.y + f_nrm.y * 0.75)
			_prop_box(can_c, Vector3(3.4, 0.14, 1.5), fyaw_a, Color(0.32, 0.34, 0.36))
			for ps_a in [-1.5, 1.5]:
				var post_c: Vector2 = fmid_a + fdir_a * ps_a + f_nrm * 1.35
				_prop_box(Vector3(post_c.x, 1.45, post_c.y), Vector3(0.09, 2.9, 0.09), fyaw_a, Color(0.25, 0.26, 0.28))
			front_detail_count += 1
	# Oriel windows: projecting glazed boxes on the first floor
	# of apartment frontages, capped with a little sloped lid.
	if f_found and b.kind == 1 and height >= 7.0 and f_len >= 9.0 and _hash01(b.center + Vector2(93.4, 47.9)) < 0.35:
		var fdir_o: Vector2 = (f_b - f_a).normalized()
		var falong3_o: Vector3 = Vector3(fdir_o.x, 0.0, fdir_o.y)
		var fout3_o: Vector3 = Vector3(f_nrm.x, 0.0, f_nrm.y)
		var s_or: float = f_len * (0.28 if _hash01(b.center + Vector2(11.1, 71.7)) < 0.5 else 0.72)
		var oc_o: Vector2 = f_a + fdir_o * s_or + f_nrm * 0.30
		var hw_o: float = 1.15
		var oy0: float = 3.55
		var oyt: float = 6.35
		var s_co: float = (oc_o - f_a).dot(fdir_o)
		var ou_l: float = f_u0 + s_co - hw_o
		var ou_r: float = f_u0 + s_co + hw_o
		var ob3: Vector3 = Vector3(oc_o.x, 0.0, oc_o.y)
		var oobl: Vector3 = ob3 - falong3_o * hw_o + Vector3(0.0, oy0, 0.0)
		var oobr: Vector3 = ob3 + falong3_o * hw_o + Vector3(0.0, oy0, 0.0)
		var ootl: Vector3 = ob3 - falong3_o * hw_o + Vector3(0.0, oyt, 0.0)
		var ootr: Vector3 = ob3 + falong3_o * hw_o + Vector3(0.0, oyt, 0.0)
		var owbl: Vector3 = ob3 - falong3_o * hw_o - fout3_o * 0.42 + Vector3(0.0, oy0, 0.0)
		var owbr: Vector3 = ob3 + falong3_o * hw_o - fout3_o * 0.42 + Vector3(0.0, oy0, 0.0)
		var owtl: Vector3 = ob3 - falong3_o * hw_o - fout3_o * 0.42 + Vector3(0.0, oyt, 0.0)
		var owtr: Vector3 = ob3 + falong3_o * hw_o - fout3_o * 0.42 + Vector3(0.0, oyt, 0.0)
		_quad(building_st, oobl, oobr, ootr, ootl, fout3_o, Vector2(ou_l, oy0), Vector2(ou_r, oy0), Vector2(ou_r, oyt), Vector2(ou_l, oyt), color)
		_quad(building_st, owbl, oobl, ootl, owtl, -falong3_o, Vector2(ou_l, oy0), Vector2(ou_l, oy0), Vector2(ou_l, oyt), Vector2(ou_l, oyt), color)
		_quad(building_st, oobr, owbr, owtr, ootr, falong3_o, Vector2(ou_r, oy0), Vector2(ou_r, oy0), Vector2(ou_r, oyt), Vector2(ou_r, oyt), color.darkened(0.06))
		var oroof_n: Vector3 = (fout3_o * 0.55 + Vector3.UP).normalized()
		var owtl2: Vector3 = owtl + Vector3(0.0, 0.24, 0.0)
		var owtr2: Vector3 = owtr + Vector3(0.0, 0.24, 0.0)
		_quad(building_st, owtl2, owtr2, ootr, ootl, oroof_n, Vector2(-2.0, 0.0), Vector2(-2.0, 0.0), Vector2(-2.0, 0.0), Vector2(-2.0, 0.0), color)
		oriel_count += 1
	# External walk-up stairs: steel flight with treads climbing
	# the frontage to a first-floor landing by the unit doors.
	if f_found and b.kind == 1 and height >= 4.5 and height <= 11.0 and f_len >= 8.0 and _hash01(b.center + Vector2(71.9, 58.4)) < 0.30:
		var fdir_t: Vector2 = (f_b - f_a).normalized()
		var fout_t: Vector3 = Vector3(f_nrm.x, 0.0, f_nrm.y)
		var steel_t: Color = Color(0.35, 0.38, 0.42)
		var n_tr: int = 9
		var rise_t: float = 3.35 / float(n_tr)
		var run_t: float = 0.30
		var s_top: float = f_len * 0.62
		var land_c: Vector2 = f_a + fdir_t * s_top + f_nrm * 0.85
		_prop_box(Vector3(land_c.x, 3.35, land_c.y), Vector3(1.7, 0.12, 1.5), atan2(-fdir_t.y, fdir_t.x), steel_t.darkened(0.1))
		for st_i in range(n_tr):
			var ascen: float = float(st_i + 1)
			var tread_s: float = s_top - ascen * run_t - 0.8
			var tp_c: Vector2 = f_a + fdir_t * tread_s + f_nrm * 0.85
			_prop_box(Vector3(tp_c.x, ascen * rise_t - 0.06, tp_c.y), Vector3(0.34, 0.08, 1.15), atan2(-fdir_t.y, fdir_t.x), steel_t)
		var low_t: Vector2 = f_a + fdir_t * (s_top - float(n_tr) * run_t - 0.8) + f_nrm * 0.85
		var p_lo: Vector3 = Vector3(low_t.x, 0.15, low_t.y)
		var p_hi: Vector3 = Vector3(land_c.x - fdir_t.x * 0.8, 3.05, land_c.y - fdir_t.y * 0.8)
		var p_lo2: Vector3 = p_lo + fout_t * 0.55
		var p_hi2: Vector3 = p_hi + fout_t * 0.55
		_flat_quad(p_lo, p_hi, p_hi2, p_lo2, steel_t.darkened(0.25), Vector3(f_nrm.x, 0.0, f_nrm.y))
		for lp_t in [-0.6, 0.6]:
			var post_t: Vector2 = land_c + fdir_t * lp_t + f_nrm * 0.7
			_prop_box(Vector3(post_t.x, 1.65, post_t.y), Vector3(0.09, 3.3, 0.09), atan2(-fdir_t.y, fdir_t.x), steel_t.darkened(0.15))
		extstair_count += 1
	# Warehouses and sheds: raised loading dock with a canopy on the
	# street face, yellow edge line, roller doors above it.
	if f_found and (b.kind == 2 or b.kind == 5) and f_len >= 8.0:
		var dock_h: float = _hash01(b.center + Vector2(91.3, 15.8))
		if dock_h < 0.75:
			var fdir_d: Vector2 = (f_b - f_a).normalized()
			var fmid_d: Vector2 = (f_a + f_b) * 0.5
			var fout_d: Vector3 = Vector3(f_nrm.x, 0.0, f_nrm.y)
			var fyaw_d: float = atan2(-fdir_d.y, fdir_d.x)
			var dock_len: float = minf(f_len * 0.6, 14.0)
			var dock_c2: Vector2 = fmid_d - fdir_d * f_len * 0.08
			var dock_c: Vector3 = Vector3(dock_c2.x + f_nrm.x * 0.75, 0.45, dock_c2.y + f_nrm.y * 0.75)
			_prop_box(dock_c, Vector3(dock_len, 0.9, 1.5), fyaw_d, Color(0.55, 0.54, 0.51))
			var stripe_c: Vector3 = Vector3(dock_c2.x + f_nrm.x * 1.45, 0.93, dock_c2.y + f_nrm.y * 1.45)
			_prop_box(stripe_c, Vector3(dock_len, 0.05, 0.18), fyaw_d, Color(0.85, 0.68, 0.12))
			var dcan_c: Vector3 = Vector3(dock_c2.x + f_nrm.x * 0.85, 3.15, dock_c2.y + f_nrm.y * 0.85)
			_prop_box(dcan_c, Vector3(dock_len + 0.6, 0.12, 1.9), fyaw_d, Color(0.40, 0.42, 0.44))
			for ps_d in [-1.0, 1.0]:
				var dpost: Vector2 = dock_c2 + fdir_d * (ps_d * (dock_len * 0.5 - 0.2)) + f_nrm * 1.6
				_prop_box(Vector3(dpost.x, 1.55, dpost.y), Vector3(0.12, 3.1, 0.12), fyaw_d, Color(0.30, 0.31, 0.33))
			dock_count += 1
			front_detail_count += 1
	# Fixed shopfront awnings: sloped canvas over the shop bays
	# on commercial frontages, with a valance drop, skipping
	# the centre entrance bay.
	if f_found and (b.kind == 3 or b.kind == 4) and f_len >= 9.0 and _hash01(b.center + Vector2(18.4, 66.6)) < 0.55:
		var fdir_s: Vector2 = (f_b - f_a).normalized()
		var shop_cols_s: Array[Color] = [Color(0.62, 0.22, 0.18), Color(0.18, 0.38, 0.55), Color(0.20, 0.48, 0.32), Color(0.85, 0.78, 0.62)]
		var pitch_s: float = 4.2
		var n_sb: int = maxi(2, int(round(f_len / pitch_s)))
		var rem_s: float = f_len - float(n_sb) * pitch_s
		for sb in range(n_sb):
			var s_sc: float = (float(sb) + 0.5) * pitch_s + rem_s * 0.5
			if absf(s_sc - f_len * 0.5) < 1.7:
				continue
			if _hash01(b.center + Vector2(float(sb) * 5.9, 8.8)) < 0.25:
				continue
			var sc_s: Color = shop_cols_s[sb % shop_cols_s.size()]
			_flat_quad(
				_edge_pt(f_a, fdir_s, f_nrm, s_sc - pitch_s * 0.44, 0.06, 3.42), _edge_pt(f_a, fdir_s, f_nrm, s_sc + pitch_s * 0.44, 0.06, 3.42),
				_edge_pt(f_a, fdir_s, f_nrm, s_sc + pitch_s * 0.44, 1.05, 3.08), _edge_pt(f_a, fdir_s, f_nrm, s_sc - pitch_s * 0.44, 1.05, 3.08),
				sc_s, Vector3.UP)
			_flat_quad(
				_edge_pt(f_a, fdir_s, f_nrm, s_sc - pitch_s * 0.44, 1.05, 3.08), _edge_pt(f_a, fdir_s, f_nrm, s_sc + pitch_s * 0.44, 1.05, 3.08),
				_edge_pt(f_a, fdir_s, f_nrm, s_sc + pitch_s * 0.44, 1.05, 2.90), _edge_pt(f_a, fdir_s, f_nrm, s_sc - pitch_s * 0.44, 1.05, 2.90),
				sc_s.darkened(0.18), Vector3(f_nrm.x, 0.0, f_nrm.y))
			shopawn_count += 1
	# Arched feature window centred on civic frontages: pale
	# stone surround with a dark glazed arch head.
	if f_found and b.kind == 4 and height >= 10.0 and f_len >= 8.0 and _hash01(b.center + Vector2(44.9, 12.6)) < 0.5:
		var fdir_w: Vector2 = (f_b - f_a).normalized()
		var sc_w: float = f_len * 0.5
		var y1_w: float = height * 0.42
		var y2_w: float = y1_w + 2.6
		var frame_w: Color = Color(0.78, 0.75, 0.70)
		var glass_w: Color = Color(0.13, 0.17, 0.22)
		_flat_quad(
			_edge_pt(f_a, fdir_w, f_nrm, sc_w - 0.98, 0.06, y1_w - 0.15), _edge_pt(f_a, fdir_w, f_nrm, sc_w + 0.98, 0.06, y1_w - 0.15),
			_edge_pt(f_a, fdir_w, f_nrm, sc_w + 0.98, 0.06, y2_w), _edge_pt(f_a, fdir_w, f_nrm, sc_w - 0.98, 0.06, y2_w),
			frame_w, Vector3(f_nrm.x, 0.0, f_nrm.y))
		_flat_quad(
			_edge_pt(f_a, fdir_w, f_nrm, sc_w - 0.80, 0.09, y1_w), _edge_pt(f_a, fdir_w, f_nrm, sc_w + 0.80, 0.09, y1_w),
			_edge_pt(f_a, fdir_w, f_nrm, sc_w + 0.80, 0.09, y2_w), _edge_pt(f_a, fdir_w, f_nrm, sc_w - 0.80, 0.09, y2_w),
			glass_w, Vector3(f_nrm.x, 0.0, f_nrm.y))
		for seg_w in range(7):
			var a0_w: float = PI * float(seg_w) / 7.0
			var a1_w: float = PI * float(seg_w + 1) / 7.0
			_flat_tri(
				_edge_pt(f_a, fdir_w, f_nrm, sc_w, 0.06, y2_w), _edge_pt(f_a, fdir_w, f_nrm, sc_w - cos(a0_w) * 0.98, 0.06, y2_w + sin(a0_w) * 0.98), _edge_pt(f_a, fdir_w, f_nrm, sc_w - cos(a1_w) * 0.98, 0.06, y2_w + sin(a1_w) * 0.98),
				frame_w, Vector3(f_nrm.x, 0.0, f_nrm.y))
			_flat_tri(
				_edge_pt(f_a, fdir_w, f_nrm, sc_w, 0.09, y2_w), _edge_pt(f_a, fdir_w, f_nrm, sc_w - cos(a0_w) * 0.80, 0.09, y2_w + sin(a0_w) * 0.80), _edge_pt(f_a, fdir_w, f_nrm, sc_w - cos(a1_w) * 0.80, 0.09, y2_w + sin(a1_w) * 0.80),
				glass_w, Vector3(f_nrm.x, 0.0, f_nrm.y))
		archwin_count += 1
	# Fire escape down the front of older tall warehouses: landing
	# balcony at each floor with a tread stair zigzagging between.
	if f_found and b.kind == 2 and height >= 7.0 and f_len >= 9.0 and _hash01(b.center + Vector2(73.7, 39.7)) < 0.55:
		var fdir_e: Vector2 = (f_b - f_a).normalized()
		var fmid_e: Vector2 = (f_a + f_b) * 0.5
		var fyaw_e: float = atan2(-fdir_e.y, fdir_e.x)
		var steel_e: Color = Color(0.20, 0.21, 0.23)
		var n_fe: int = clampi(int(height / 3.6), 1, 4)
		var s_land: float = -f_len * 0.28
		for fl_e in range(1, n_fe + 1):
			var y_land: float = float(fl_e) * 3.6
			if y_land > height - 0.8:
				break
			var land_c: Vector2 = fmid_e + fdir_e * s_land + f_nrm * 1.0
			_prop_box(Vector3(land_c.x, y_land, land_c.y), Vector3(3.2, 0.09, 1.05), fyaw_e, steel_e)
			var rail_ec: Vector2 = fmid_e + fdir_e * s_land + f_nrm * 1.5
			_prop_box(Vector3(rail_ec.x, y_land + 0.5, rail_ec.y), Vector3(3.2, 0.85, 0.045), fyaw_e, steel_e.darkened(0.15))
			if fl_e > 1:
				for st_e in range(9):
					var s_st: float = s_land + 1.55 + float(st_e) * 0.36
					var y_st: float = y_land + 3.6 - (float(st_e) + 0.5) * 0.4
					var st_c: Vector2 = fmid_e + fdir_e * s_st + f_nrm * 1.0
					_prop_box(Vector3(st_c.x, y_st, st_c.y), Vector3(0.38, 0.05, 0.9), fyaw_e, steel_e)
				s_land += 3.3
				if s_land > f_len * 0.3:
					s_land = -f_len * 0.28
		fireesc_count += 1
	# Civic buildings fly a flag from a pole in the front ground:
	# silver mast, gold finial, ensign segments frozen mid-wave.
	if f_found and b.kind == 4 and f_len >= 6.0 and _hash01(b.center + Vector2(61.9, 43.3)) < 0.65:
		var fdir_f: Vector2 = (f_b - f_a).normalized()
		var flag_pt: Vector2 = (f_a + f_b) * 0.5 + f_nrm * clampf(f_dist - f_road_half + 0.6, 1.5, 4.5)
		var fyaw_f: float = atan2(-fdir_f.y, fdir_f.x)
		var fcu: float = flag_pt.dot(u)
		var fcv: float = flag_pt.dot(v)
		var silver_f: Color = Color(0.72, 0.73, 0.75)
		_roof_cyl(u, v, fcu, fcv, 0.05, 0.0, 7.5, 6, silver_f, silver_f)
		_roof_cyl(u, v, fcu, fcv, 0.09, 7.5, 7.68, 6, Color(0.85, 0.68, 0.20), Color(0.85, 0.68, 0.20))
		var flag_base: Vector3 = Vector3(flag_pt.x, 0.0, flag_pt.y)
		var fout_f3: Vector3 = Vector3(fdir_f.x, 0.0, fdir_f.y)
		var flag_cols: Array[Color] = [Color(0.10, 0.20, 0.55), Color(0.92, 0.92, 0.90), Color(0.10, 0.20, 0.55)]
		for seg_f in range(3):
			var seg_c: Vector3 = flag_base + fout_f3 * (0.28 + float(seg_f) * 0.47) + Vector3(0.0, 7.08 - float(seg_f) * 0.13, 0.0)
			_prop_box(seg_c, Vector3(0.50, 0.44, 0.035), fyaw_f, flag_cols[seg_f])
		flag_count += 1

	# Roofs. Small low houses get a pitched hip roof over their footprint, and
	# tagged pitched shapes override it; everything else keeps a flat roof. The
	# finish style is packed into the roof UV for the building shader.
	var roof_uv: Vector2
	if pitched:
		var style: float = 0.0
		if roof_hash >= 0.93:
			style = 5.0
		elif roof_hash >= 0.84:
			style = 4.0
		elif roof_hash >= 0.68:
			style = 3.0
		elif roof_hash >= 0.52:
			style = 2.0
		elif roof_hash >= 0.30:
			style = 1.0
		if b.roof_color >= 0:
			style = _roof_color_style(_int_color(b.roof_color), false)
		roof_uv = Vector2(-(style + 1.0), 0.0)
		_hip_roof(u, v, min_u, max_u, min_v, max_v, height, color, roof_uv, b.center, gabled, color, pyramidal, b.roof_shape == 5)
		# Dormer windows punching out of the front slope, and a gutter
		# with downpipe along the front eave, as on the real houses.
		if not pyramidal and span_v >= 5.5 and _hash01(b.center + Vector2(39.1, 7.7)) < 0.7:
			var vm_b: float = (min_v + max_v) * 0.5
			var um_b: float = (min_u + max_u) * 0.5
			var hs_b: float = span_v * 0.5 + 0.3
			var rise_b: float = clampf((span_v + 0.6) * 0.34, 0.9, 3.4)
			var side_d: float = 1.0
			if f_found and f_nrm.dot(v) < 0.0:
				side_d = -1.0
			var pv_d: float = vm_b + side_d * (hs_b - 1.15)
			var y_dorm: float = height + rise_b * (1.15 / maxf(hs_b, 0.01))
			var n_dorm: int = 2 if span_u > 11.0 and roof_hash < 0.5 else 1
			var yaw_u: float = atan2(-u.y, u.x)
			for di_d in range(n_dorm):
				var pu_off: float = (float(di_d) - float(n_dorm - 1) * 0.5) * 3.4 + (_hash01(b.center + Vector2(5.5, 5.5)) - 0.5) * 1.5
				var dc2: Vector2 = u * (um_b + pu_off) + v * pv_d + v * side_d * 0.35
				_prop_box(Vector3(dc2.x, y_dorm + 0.30, dc2.y), Vector3(1.15, 1.20, 0.95), yaw_u, color.darkened(0.05))
				var dw_c: Vector2 = dc2 + v * side_d * 0.50
				_prop_box(Vector3(dw_c.x, y_dorm + 0.35, dw_c.y), Vector3(0.72, 0.80, 0.06), yaw_u, Color(0.13, 0.17, 0.22))
				_prop_box(Vector3(dc2.x, y_dorm + 0.98, dc2.y), Vector3(1.40, 0.40, 1.20), yaw_u + PI * 0.25, Color(0.32, 0.33, 0.35))
				dormer_count += 1
		if f_found and _hash01(b.center + Vector2(47.7, 27.3)) < 0.7:
			var fdir_g: Vector2 = (f_b - f_a).normalized()
			var fmid_g: Vector2 = (f_a + f_b) * 0.5 + f_nrm * 0.34
			var fyaw_g: float = atan2(-fdir_g.y, fdir_g.x)
			_prop_box(Vector3(fmid_g.x, height + 0.10, fmid_g.y), Vector3(f_len + 0.4, 0.13, 0.15), fyaw_g, Color(0.36, 0.36, 0.37))
			var dp_c: Vector2 = (f_a + f_b) * 0.5 - fdir_g * f_len * 0.42 + f_nrm * 0.14
			_prop_box(Vector3(dp_c.x, height * 0.5, dp_c.y), Vector3(0.09, height, 0.09), fyaw_g, Color(0.32, 0.32, 0.33))
			gutter_count += 1
		# Church spire: square turret on the ridge with a steep
		# slate cone and a gold finial spike.
		if b.kind == 4 and height >= 11.0 and not pyramidal and span_u >= 6.0:
			var vm_s: float = (min_v + max_v) * 0.5
			var um_s: float = (min_u + max_u) * 0.5
			var rise_s: float = clampf((span_v + 0.6) * 0.34, 0.9, 3.4)
			var y_ridge_s: float = height + rise_s
			var tur_c: Vector3 = _roof_point(u, v, um_s, vm_s, y_ridge_s + 0.35)
			_prop_box(tur_c + Vector3(0.0, 0.55, 0.0), Vector3(1.25, 1.5, 1.25), atan2(-u.y, u.x), color.darkened(0.05))
			var tw_s: float = 0.95
			var apex_s: Vector3 = tur_c + Vector3(0.0, 3.35, 0.0)
			var cone_cols: Color = Color(0.30, 0.32, 0.36)
			var c00s: Vector3 = _roof_point(u, v, um_s - tw_s, vm_s - tw_s, y_ridge_s + 1.25)
			var c10s: Vector3 = _roof_point(u, v, um_s + tw_s, vm_s - tw_s, y_ridge_s + 1.25)
			var c11s: Vector3 = _roof_point(u, v, um_s + tw_s, vm_s + tw_s, y_ridge_s + 1.25)
			var c01s: Vector3 = _roof_point(u, v, um_s - tw_s, vm_s + tw_s, y_ridge_s + 1.25)
			_flat_tri(c00s, c10s, apex_s, cone_cols, Vector3(-v.x, 0.0, -v.y))
			_flat_tri(c10s, c11s, apex_s, cone_cols, Vector3(u.x, 0.0, u.y))
			_flat_tri(c11s, c01s, apex_s, cone_cols, Vector3(v.x, 0.0, v.y))
			_flat_tri(c01s, c00s, apex_s, cone_cols, Vector3(-u.x, 0.0, -u.y))
			_roof_cyl(u, v, um_s, vm_s, 0.035, y_ridge_s + 3.2, y_ridge_s + 3.75, 5, Color(0.85, 0.68, 0.20), Color(0.85, 0.68, 0.20))
			spire_count += 1
	else:
		var fstyle: float = 6.0
		if roof_hash < 0.30:
			fstyle = 3.0
		elif roof_hash < 0.55:
			fstyle = 1.0
		elif roof_hash < 0.75:
			fstyle = 4.0
		if b.roof_color >= 0:
			fstyle = _roof_color_style(_int_color(b.roof_color), true)
		roof_uv = Vector2(-(fstyle + 1.0), 0.0)
		if b.roof_shape == 7 and span_u >= 8.0 and span_v >= 4.0:
			# Sawtooth factory roof: repeating asymmetric teeth, pale
			# metal slopes facing the light with steep glazed drops.
			var n_teeth: int = clampi(int(span_v / 2.8), 1, 6)
			var tooth_w: float = span_v / float(n_teeth)
			var rise_t: float = clampf(tooth_w * 0.55, 0.8, 2.0)
			var saw_uv: Vector2 = Vector2(-5.0, 0.0)
			for tj in range(n_teeth):
				var tv0: float = min_v + float(tj) * tooth_w
				var tv1: float = tv0 + tooth_w
				var tvp: float = tv1 - 0.20
				var sa0: Vector3 = _roof_point(u, v, min_u - 0.15, tv0, height)
				var sa1: Vector3 = _roof_point(u, v, max_u + 0.15, tv0, height)
				var sp0: Vector3 = _roof_point(u, v, min_u - 0.15, tvp, height + rise_t)
				var sp1: Vector3 = _roof_point(u, v, max_u + 0.15, tvp, height + rise_t)
				var sb1: Vector3 = _roof_point(u, v, max_u + 0.15, tv1, height)
				var sb0: Vector3 = _roof_point(u, v, min_u - 0.15, tv1, height)
				_roof_quad(sa0, sa1, sp1, sp0, color, saw_uv)
				_roof_quad(sp1, sp0, sb0, sb1, color, saw_uv)
				var end_col: Color = color.darkened(0.10)
				_flat_tri(sa0, sb0, sp0, end_col, Vector3(-u.x, 0.0, -u.y))
				_flat_tri(sa1, sp1, sb1, end_col, Vector3(u.x, 0.0, u.y))
			saw_count += 1
		elif b.roof_shape == 7 and span_u >= 2.5 and span_v >= 2.5:
			# Round / conical roof: ring of slopes from the wall
			# head up to a central apex with a finial spike.
			var rise_cn: float = clampf(minf(span_u, span_v) * 0.45, 1.0, 4.5)
			var apex_cn: Vector3 = Vector3(b.center.x, height + rise_cn, b.center.y)
			for ei_cn in range(poly.size()):
				var pa_cn: Vector2 = poly[ei_cn]
				var pb_cn: Vector2 = poly[(ei_cn + 1) % poly.size()]
				var mid_cn: Vector2 = (pa_cn + pb_cn) * 0.5
				var out_cn: Vector2 = (mid_cn - b.center).normalized()
				_flat_tri(Vector3(pa_cn.x, height - 0.05, pa_cn.y), Vector3(pb_cn.x, height - 0.05, pb_cn.y), apex_cn, color, Vector3(out_cn.x, 0.4, out_cn.y))
			_roof_cyl(u, v, (min_u + max_u) * 0.5, (min_v + max_v) * 0.5, 0.09, height + rise_cn - 0.2, height + rise_cn + 0.35, 6, Color(0.30, 0.31, 0.33), Color(0.30, 0.31, 0.33))
			cone_count += 1
		elif b.roof_shape == 6 and fill >= 0.85 and span_u >= 3.0 and span_v >= 3.0:
			# Skillion roof: one mono-pitch slope from the low eave
			# to the high rear wall, triangular gable ends.
			var rise_sk: float = clampf(span_v * 0.22, 0.7, 2.4)
			var lo0_sk: Vector3 = _roof_point(u, v, min_u - 0.1, min_v - 0.1, height + 0.04)
			var lo1_sk: Vector3 = _roof_point(u, v, max_u + 0.1, min_v - 0.1, height + 0.04)
			var hi1_sk: Vector3 = _roof_point(u, v, max_u + 0.1, max_v + 0.1, height + rise_sk)
			var hi0_sk: Vector3 = _roof_point(u, v, min_u - 0.1, max_v + 0.1, height + rise_sk)
			_roof_quad(lo0_sk, lo1_sk, hi1_sk, hi0_sk, color, roof_uv)
			var end_wall_sk: Color = color.darkened(0.06)
			_flat_tri(_roof_point(u, v, min_u, min_v, height), _roof_point(u, v, min_u, max_v, height), _roof_point(u, v, min_u, max_v, height + rise_sk), end_wall_sk, Vector3(-u.x, 0.0, -u.y))
			_flat_tri(_roof_point(u, v, max_u, max_v, height), _roof_point(u, v, max_u, min_v, height), _roof_point(u, v, max_u, max_v, height + rise_sk), end_wall_sk, Vector3(u.x, 0.0, u.y))
			skill_count += 1
		elif b.roof_shape == 1 and (b.kind == 0 or b.kind == 1 or b.kind == 3) and height <= 7.5 and fill >= 0.85 and _hash01(b.center + Vector2(29.6, 57.3)) < 0.05:
			# Butterfly roof: two slopes rising from a central
			# valley to opposite eaves, modernist V profile.
			var rise_bf: float = clampf(span_v * 0.34, 0.9, 3.4)
			var vm_bf: float = (min_v + max_v) * 0.5
			var yv_bf: float = height + 0.18
			var ye_bf: float = height + rise_bf
			var gv0_bf: Vector3 = _roof_point(u, v, min_u - 0.1, vm_bf, yv_bf)
			var gv1_bf: Vector3 = _roof_point(u, v, max_u + 0.1, vm_bf, yv_bf)
			var fe0_bf: Vector3 = _roof_point(u, v, min_u - 0.1, min_v - 0.1, ye_bf)
			var fe1_bf: Vector3 = _roof_point(u, v, max_u + 0.1, min_v - 0.1, ye_bf)
			var be0_bf: Vector3 = _roof_point(u, v, min_u - 0.1, max_v + 0.1, ye_bf)
			var be1_bf: Vector3 = _roof_point(u, v, max_u + 0.1, max_v + 0.1, ye_bf)
			_roof_quad(fe0_bf, fe1_bf, gv1_bf, gv0_bf, color, roof_uv)
			_roof_quad(gv0_bf, gv1_bf, be1_bf, be0_bf, color, roof_uv)
			var wall_bf: Color = color.darkened(0.06)
			_flat_tri(fe0_bf, be0_bf, _roof_point(u, v, min_u, vm_bf, height - 0.05), wall_bf, Vector3(-u.x, 0.0, -u.y))
			_flat_tri(be1_bf, fe1_bf, _roof_point(u, v, max_u, vm_bf, height - 0.05), wall_bf, Vector3(u.x, 0.0, u.y))
			butterfly_count += 1
		elif b.kind != 5 and height >= 9.0 and fill >= 0.85 and _hash01(b.center + Vector2(63.2, 18.9)) < 0.12:
			# Mansard roof: steep sloped skirt rising on every edge
			# from the parapet line to a flat gravel cap.
			var inset_m: float = 1.15
			var y_top_m: float = height + 1.55
			var top_pts_m: PackedVector2Array = PackedVector2Array()
			for mp in poly:
				var to_c: Vector2 = b.center - mp
				var q_m: Vector2 = mp
				if to_c.length() > inset_m:
					q_m = mp + to_c.normalized() * inset_m
				elif to_c.length() > 0.01:
					q_m = b.center
				top_pts_m.append(q_m)
			for ei_m in range(poly.size()):
				var pa_m: Vector2 = poly[ei_m]
				var pb_m: Vector2 = poly[(ei_m + 1) % poly.size()]
				var qa_m: Vector2 = top_pts_m[ei_m]
				var qb_m: Vector2 = top_pts_m[(ei_m + 1) % poly.size()]
				_roof_quad(Vector3(pa_m.x, height - 0.05, pa_m.y), Vector3(pb_m.x, height - 0.05, pb_m.y), Vector3(qb_m.x, y_top_m, qb_m.y), Vector3(qa_m.x, y_top_m, qa_m.y), color, roof_uv)
			var tris_m: PackedInt32Array = Geometry2D.triangulate_polygon(top_pts_m)
			for i_m in range(0, tris_m.size() - 2, 3):
				var mp0: Vector2 = top_pts_m[tris_m[i_m]]
				var mp1: Vector2 = top_pts_m[tris_m[i_m + 1]]
				var mp2: Vector2 = top_pts_m[tris_m[i_m + 2]]
				_tri(building_st, Vector3(mp0.x, y_top_m, mp0.y), Vector3(mp1.x, y_top_m, mp1.y), Vector3(mp2.x, y_top_m, mp2.y), Vector3.UP, roof_uv, roof_uv, roof_uv, color.darkened(0.18))
			mansard_count += 1
		else:
			var tris: PackedInt32Array = Geometry2D.triangulate_polygon(poly)
			for i in range(0, tris.size() - 2, 3):
				var p0: Vector2 = poly[tris[i]]
				var p1: Vector2 = poly[tris[i + 1]]
				var p2: Vector2 = poly[tris[i + 2]]
				_tri(building_st,
					Vector3(p0.x, height, p0.y), Vector3(p1.x, height, p1.y), Vector3(p2.x, height, p2.y),
					Vector3.UP, roof_uv, roof_uv, roof_uv, color)
		_build_roof_clutter(b, poly, height, area, color, u, v, min_u, max_u, min_v, max_v, wall_hash)
		if b.kind == 1 and area >= 150.0 and span_u >= 7.0 and span_v >= 6.0 and _hash01(b.center + Vector2(52.8, 34.7)) < 0.30:
			# Rooftop terrace: pergola corner with planter boxes on
			# roomy apartment roofs.
			var tc_u: float = min_u + 2.6
			var tc_v: float = min_v + 2.4
			var yaw_t: float = atan2(-u.y, u.x)
			var timb_t: Color = Color(0.55, 0.42, 0.30)
			for px_t in [-1.6, 1.6]:
				for pz_t in [-1.25, 1.25]:
					_prop_box(_roof_point(u, v, tc_u + px_t, tc_v + pz_t, height + 1.15), Vector3(0.12, 2.3, 0.12), yaw_t, timb_t.darkened(0.1))
			for sl_t in range(5):
				_prop_box(_roof_point(u, v, tc_u, tc_v - 1.5 + float(sl_t) * 0.75, height + 2.36), Vector3(3.6, 0.08, 0.20), yaw_t, timb_t)
			for pb_t in range(2):
				_prop_box(_roof_point(u, v, tc_u + 2.6, tc_v - 0.9 + float(pb_t) * 1.8, height + 0.30), Vector3(0.55, 0.60, 1.5), yaw_t, Color(0.45, 0.33, 0.24))
			apterrace_count += 1
		if (b.kind == 2 or b.kind == 3 or b.kind == 5) and height >= 8.0 and area >= 200.0 and span_u >= 9.0 and _hash01(b.center + Vector2(38.6, 74.2)) < 0.25:
			var bb_u: float = (min_u + max_u) * 0.5
			var bb_v: float = max_v - 1.3
			var yaw_bb: float = atan2(-u.y, u.x)
			var frame_bb: Color = Color(0.30, 0.31, 0.33)
			for blx_bb in [-2.4, 2.4]:
				_prop_box(_roof_point(u, v, bb_u + blx_bb, bb_v, height + 0.9), Vector3(0.18, 1.8, 0.18), yaw_bb, frame_bb)
			var face_cols_bb: Array[Color] = [Color(0.92, 0.88, 0.78), Color(0.85, 0.75, 0.55), Color(0.75, 0.82, 0.88)]
			var face_bb: Color = face_cols_bb[int(wall_hash * 2.99) % 3]
			_prop_box(_roof_point(u, v, bb_u, bb_v, height + 2.55), Vector3(5.8, 2.1, 0.16), yaw_bb, face_bb)
			_prop_box(_roof_point(u, v, bb_u, bb_v - 0.10, height + 2.55), Vector3(5.2, 0.55, 0.05), yaw_bb, Color(0.62, 0.20, 0.16))
			billboard_count += 1
		if (b.kind == 2 or b.kind == 3 or b.kind == 5) and area >= 250.0 and span_u >= 8.0 and span_v >= 8.0 and _hash01(b.center + Vector2(84.3, 19.8)) < 0.18:
			var et_u: float = min_u + 3.0
			var et_v: float = min_v + 3.0
			var yaw_et: float = atan2(-u.y, u.x)
			var steel_et: Color = Color(0.52, 0.48, 0.42)
			for lx_et in [-0.95, 0.95]:
				for lz_et in [-0.95, 0.95]:
					_prop_box(_roof_point(u, v, et_u + lx_et, et_v + lz_et, height + 1.1), Vector3(0.14, 2.2, 0.14), yaw_et, steel_et.darkened(0.2))
			_roof_cyl(u, v, et_u, et_v, 1.15, height + 2.2, height + 4.0, 10, steel_et, steel_et.darkened(0.2))
			_roof_cyl(u, v, et_u, et_v, 1.30, height + 4.0, height + 4.35, 10, steel_et.darkened(0.25), steel_et.darkened(0.25))
			elevtank_count += 1

	# oriented collision box
	var center_xz: Vector2 = u * ((min_u + max_u) * 0.5) + v * ((min_v + max_v) * 0.5)
	colliders.append({
		"center": Vector3(center_xz.x, height * 0.5, center_xz.y),
		"size": Vector3(maxf(span_u, 0.6), height, maxf(span_v, 0.6)),
		"yaw": yaw,
	})


## Pick a wall colour from the palette for this building type and height.
## Alpha keeps the shader's kind code, plus 0.1 for apartment buildings.
func _wall_color(b: BuildingData, height: float, apartment: bool) -> Color:
	# Alpha packs kind*20 + apartment*8 + OSM material (0-6), all /120, so the
	# shader can draw the real wall finish (brick, render, weatherboard...).
	var alpha_code: float = (float(b.kind) * 20.0 + (8.0 if apartment else 0.0) + clampf(float(b.material), 0.0, 6.0)) / 120.0
	# Real OSM building:colour wins over every palette.
	if b.wall_color >= 0:
		var real_col: Color = _int_color(b.wall_color)
		var real_var: float = _hash01(b.center + Vector2(31.7, 3.9)) * 0.04 - 0.02
		return Color(
			clampf(real_col.r + real_var, 0.0, 1.0),
			clampf(real_col.g + real_var, 0.0, 1.0),
			clampf(real_col.b + real_var, 0.0, 1.0),
			clampf(alpha_code, 0.0, 1.0)
		)
	var pal: Array[Color] = HOUSE_PALETTE
	if b.kind == 2 or b.kind == 5:
		pal = INDUSTRIAL_PALETTE
	elif apartment:
		pal = APARTMENT_PALETTE
	elif b.kind == 1:
		pal = HOUSE_PALETTE
	elif b.kind == 3 or b.kind == 4 or height >= 11.0:
		pal = COMMERCIAL_PALETTE
	else:
		pal = HOUSE_PALETTE if height <= 10.5 else COMMERCIAL_PALETTE
	# Real OSM building:material picks the matching palette.
	if b.material == 1:
		pal = BRICK_PALETTE
	elif b.material == 2:
		pal = RENDER_PALETTE
	elif b.material == 3:
		pal = WEATHERBOARD_PALETTE
	elif b.material == 4:
		pal = METAL_PALETTE
	elif b.material == 5:
		pal = GLASS_PALETTE
	elif b.material == 6:
		pal = STONE_PALETTE
	var pick: float = _hash01(b.center + Vector2(5.3, 12.7))
	var c: Color = pal[int(pick * float(pal.size())) % pal.size()]
	var variation: float = _hash01(b.center + Vector2(31.7, 3.9)) * 0.10 - 0.05
	return Color(
		clampf(c.r + variation, 0.0, 1.0),
		clampf(c.g + variation, 0.0, 1.0),
		clampf(c.b + variation, 0.0, 1.0),
		clampf(alpha_code, 0.0, 1.0)
	)


func _int_color(packed: int) -> Color:
	return Color(
		float((packed >> 16) & 255) / 255.0,
		float((packed >> 8) & 255) / 255.0,
		float(packed & 255) / 255.0
	)


## Closest roof palette index (same colours as roof_palette() in the building
## shader) for a real roof:colour tag. Flat roofs skip the tile-only entries.
func _roof_color_style(c: Color, flat_roof: bool) -> float:
	var best_style: float = 6.0 if flat_roof else 0.0
	var best_d: float = INF
	for si in range(ROOF_STYLE_COLORS.size()):
		if flat_roof and (si == 0 or si == 5):
			continue
		var sc: Color = ROOF_STYLE_COLORS[si]
		var dr: float = c.r - sc.r
		var dg: float = c.g - sc.g
		var db: float = c.b - sc.b
		var d: float = dr * dr + dg * dg + db * db
		if d < best_d:
			best_d = d
			best_style = float(si)
	return best_style


## Point on a wall edge: s metres from edge start `a`, `off` metres outward
## along the normal, at height y.
func _edge_pt(a: Vector2, dir: Vector2, nrm: Vector2, s: float, off: float, y: float) -> Vector3:
	return Vector3(a.x + dir.x * s + nrm.x * off, y, a.y + dir.y * s + nrm.y * off)


## Low parapet wall (outer face + cap) along one roof edge.
func _parapet(a: Vector2, bb: Vector2, nrm: Vector2, height: float, wall_col: Color) -> void:
	const H: float = 0.50
	const T: float = 0.24
	var y0: float = height
	var y1: float = height + H
	var ai: Vector2 = a - nrm * T
	var bi: Vector2 = bb - nrm * T
	var face_col: Color = wall_col.darkened(0.08)
	var cap_col: Color = Color(0.70, 0.69, 0.66)
	var n_out: Vector3 = Vector3(nrm.x, 0.0, nrm.y)
	_flat_tri(Vector3(a.x, y0, a.y), Vector3(bb.x, y0, bb.y), Vector3(bb.x, y1, bb.y), face_col, n_out)
	_flat_tri(Vector3(a.x, y0, a.y), Vector3(bb.x, y1, bb.y), Vector3(a.x, y1, a.y), face_col, n_out)
	_flat_tri(Vector3(a.x, y1, a.y), Vector3(bb.x, y1, bb.y), Vector3(bi.x, y1, bi.y), cap_col, Vector3.UP)
	_flat_tri(Vector3(a.x, y1, a.y), Vector3(bi.x, y1, bi.y), Vector3(ai.x, y1, ai.y), cap_col, Vector3.UP)


## Striped awnings and hanging blade signs for one street-facing shop edge.
## Bays line up with the shader's 3.6 m shopfront bays along the perimeter.
func _build_shop_edge(
	a: Vector2, bb: Vector2, nrm: Vector2, edge_len: float, u0: float,
	b: BuildingData, wall_hash: float
) -> void:
	var mid: Vector2 = (a + bb) * 0.5
	var hit: Dictionary = _world.nearest_road(mid, 18.0)
	if hit.is_empty():
		return
	var road: RoadData = hit["road"] as RoadData
	if float(hit["distance"]) > road.width * 0.5 + 12.0:
		return
	var dir: Vector2 = (bb - a) / edge_len
	var u1: float = u0 + edge_len
	var first: int = int(floor(u0 / SHOP_PITCH)) - 1
	var last: int = int(floor(u1 / SHOP_PITCH)) + 1
	var pal: int = int(_hash01(b.center + Vector2(8.8, 2.2)) * 6.0) % 6
	var main_col: Color = AWNING_PALETTE[pal]
	var light_col: Color = Color(0.90, 0.88, 0.82)
	var sign_col: Color = SIGN_PALETTE[int(_hash01(b.center + Vector2(14.2, 6.4)) * 6.0) % 6]
	for bay in range(first, last + 1):
		var centre: float = (float(bay) + 0.5) * SHOP_PITCH
		if centre - SHOP_PITCH * 0.44 < u0 + 0.05 or centre + SHOP_PITCH * 0.44 > u1 - 0.05:
			continue
		var hb: float = _hash01(Vector2(
			b.center.x * 0.37 + float(bay) * 2.71 + wall_hash * 0.9,
			b.center.y * 0.41 + float(bay) * 1.33 + u0 * 0.013
		))
		if hb < 0.58:
			_awning(a, dir, nrm, centre - u0, main_col, light_col)
		elif hb < 0.84:
			_blade_sign(a, dir, nrm, centre - u0 + SHOP_PITCH * 0.44, sign_col)
		elif hb < 0.97:
			_aframe_sign(a, dir, nrm, centre - u0 - 0.9, sign_col)


func _awning(a: Vector2, dir: Vector2, nrm: Vector2, s_c: float, main_col: Color, light_col: Color) -> void:
	const HALF_W: float = 1.58
	const ATTACH_Y: float = 3.06
	const OUT_Y: float = 2.74
	const DEPTH: float = 1.18
	const VALANCE: float = 0.24
	const STRIPES: int = 4
	var s0: float = s_c - HALF_W
	var s1: float = s_c + HALF_W
	var n_out: Vector3 = Vector3(nrm.x, 0.0, nrm.y)
	for k in range(STRIPES):
		var sa: float = lerpf(s0, s1, float(k) / float(STRIPES))
		var sb: float = lerpf(s0, s1, float(k + 1) / float(STRIPES))
		var col: Color = main_col if k % 2 == 0 else light_col
		_flat_quad(
			_edge_pt(a, dir, nrm, sa, 0.03, ATTACH_Y), _edge_pt(a, dir, nrm, sb, 0.03, ATTACH_Y),
			_edge_pt(a, dir, nrm, sb, DEPTH, OUT_Y), _edge_pt(a, dir, nrm, sa, DEPTH, OUT_Y),
			col, Vector3.UP)
		_flat_quad(
			_edge_pt(a, dir, nrm, sa, DEPTH, OUT_Y), _edge_pt(a, dir, nrm, sb, DEPTH, OUT_Y),
			_edge_pt(a, dir, nrm, sb, DEPTH, OUT_Y - VALANCE), _edge_pt(a, dir, nrm, sa, DEPTH, OUT_Y - VALANCE),
			col, n_out)
	var side_col: Color = main_col.darkened(0.15)
	var side_hint: Vector3 = Vector3(dir.x, 0.0, dir.y)
	_flat_tri(_edge_pt(a, dir, nrm, s0, 0.03, ATTACH_Y), _edge_pt(a, dir, nrm, s0, DEPTH, OUT_Y), _edge_pt(a, dir, nrm, s0, 0.03, OUT_Y), side_col, side_hint)
	_flat_tri(_edge_pt(a, dir, nrm, s1, 0.03, ATTACH_Y), _edge_pt(a, dir, nrm, s1, DEPTH, OUT_Y), _edge_pt(a, dir, nrm, s1, 0.03, OUT_Y), side_col, side_hint)


## A-frame sandwich board on the footpath: two boards leaning
## together with a pale menu panel, as outside every cafe.
func _aframe_sign(a: Vector2, dir: Vector2, nrm: Vector2, s_c: float, color: Color) -> void:
	var hw_a: float = 0.31
	var s0: float = s_c - hw_a
	var s1: float = s_c + hw_a
	var hint_a: Vector3 = Vector3(nrm.x, 0.0, nrm.y)
	# Front board leaning back to the ridge.
	_flat_quad(
		_edge_pt(a, dir, nrm, s0, 1.98, 0.03), _edge_pt(a, dir, nrm, s1, 1.98, 0.03),
		_edge_pt(a, dir, nrm, s1, 1.62, 0.78), _edge_pt(a, dir, nrm, s0, 1.62, 0.78),
		color, hint_a)
	# Back board.
	_flat_quad(
		_edge_pt(a, dir, nrm, s1, 1.24, 0.03), _edge_pt(a, dir, nrm, s0, 1.24, 0.03),
		_edge_pt(a, dir, nrm, s0, 1.60, 0.78), _edge_pt(a, dir, nrm, s1, 1.60, 0.78),
		color.darkened(0.15), hint_a)
	# Pale menu panel inset on the front board.
	var trim_a: Color = Color(0.92, 0.90, 0.84) if color.get_luminance() < 0.55 else Color(0.12, 0.12, 0.13)
	_flat_quad(
		_edge_pt(a, dir, nrm, s_c - 0.22, 1.915, 0.15), _edge_pt(a, dir, nrm, s_c + 0.22, 1.915, 0.15),
		_edge_pt(a, dir, nrm, s_c + 0.22, 1.71, 0.62), _edge_pt(a, dir, nrm, s_c - 0.22, 1.71, 0.62),
		trim_a, hint_a)
	aframe_count += 1


## Small sign board sticking out over the footpath, with a pale or dark band.
func _blade_sign(a: Vector2, dir: Vector2, nrm: Vector2, s: float, color: Color) -> void:
	var hint: Vector3 = Vector3(dir.x, 0.0, dir.y)
	var trim: Color = Color(0.92, 0.90, 0.84) if color.get_luminance() < 0.55 else Color(0.10, 0.10, 0.11)
	_flat_quad(
		_edge_pt(a, dir, nrm, s, 0.10, 3.32), _edge_pt(a, dir, nrm, s, 1.02, 3.32),
		_edge_pt(a, dir, nrm, s, 1.02, 4.02), _edge_pt(a, dir, nrm, s, 0.10, 4.02),
		color, hint)
	for side in [-0.012, 0.012]:
		var ss: float = s + float(side)
		_flat_quad(
			_edge_pt(a, dir, nrm, ss, 0.18, 3.52), _edge_pt(a, dir, nrm, ss, 0.94, 3.52),
			_edge_pt(a, dir, nrm, ss, 0.94, 3.76), _edge_pt(a, dir, nrm, ss, 0.18, 3.76),
			trim, hint)


## Rooftop clutter on flat roofs: plant rooms, air-conditioning boxes, vent
## stacks, water tanks, skylights and antenna masts on tall buildings.
func _build_roof_clutter(
	b: BuildingData, poly: PackedVector2Array, height: float, area: float, wall_col: Color,
	u: Vector2, v: Vector2, min_u: float, max_u: float, min_v: float, max_v: float, wall_hash: float
) -> void:
	if area < 40.0:
		return
	var span_u: float = max_u - min_u
	var span_v: float = max_v - min_v
	var count: int = clampi(int(area / 130.0), 0, 4)
	if area >= 190.0 and b.kind != 5 and wall_hash < 0.62:
		var hb_u: float = 1.4 + _hash01(b.center + Vector2(1.7, 9.2)) * 0.8
		var hb_v: float = 1.2 + _hash01(b.center + Vector2(4.1, 2.6)) * 0.8
		var bh: float = 2.2 + _hash01(b.center + Vector2(6.3, 5.5)) * 0.7
		var cu: float = lerpf(min_u, max_u, 0.30 + _hash01(b.center + Vector2(12.1, 3.4)) * 0.40)
		var cv: float = lerpf(min_v, max_v, 0.30 + _hash01(b.center + Vector2(7.7, 8.8)) * 0.40)
		if _roof_spot_ok(poly, u, v, cu, cv, hb_u, hb_v):
			_roof_box(u, v, cu, cv, hb_u, hb_v, height, height + bh, wall_col.darkened(0.10), Color(0.66, 0.65, 0.62))
	for ci in range(count):
		var seed_v: Vector2 = Vector2(float(ci) * 7.31 + 2.4, float(ci) * 3.17 + 11.2)
		if span_u < 4.0 or span_v < 4.0:
			break
		var hu: float = 0.75
		var hv: float = 0.55
		var top: float = 1.1
		var t: float = _hash01(b.center + seed_v + Vector2(9.3, 4.4))
		if t >= 0.62 and t < 0.80 and (b.kind == 0 or b.kind == 1 or b.kind == 3) and area >= 75.0:
			# rooftop water tank
			var r: float = 0.75 + _hash01(b.center + seed_v + Vector2(4.9, 2.2)) * 0.40
			if span_u >= r * 2.0 + 1.6 and span_v >= r * 2.0 + 1.6:
				var tcu: float = lerpf(min_u + r + 0.8, max_u - r - 0.8, _hash01(b.center + seed_v + Vector2(0.7, 3.3)))
				var tcv: float = lerpf(min_v + r + 0.8, max_v - r - 0.8, _hash01(b.center + seed_v + Vector2(5.9, 1.1)))
				if _roof_spot_circle_ok(poly, u, v, tcu, tcv, r + 0.1):
					var rust: float = _hash01(b.center + seed_v + Vector2(6.6, 8.1))
					var tank_col: Color = Color(0.58, 0.60, 0.61).lerp(Color(0.46, 0.31, 0.23), rust * 0.7)
					var th: float = 1.5 + _hash01(b.center + seed_v + Vector2(3.9, 1.7)) * 0.5
					_roof_cyl(u, v, tcu, tcv, r, height, height + th, 8, tank_col, tank_col.lightened(0.10))
			continue
		if t >= 0.80 and t < 0.92 and area >= 75.0:
			# Satellite dish: stub mast with a tilted fan dish.
			var dcu: float = lerpf(min_u + 1.2, max_u - 1.2, _hash01(b.center + seed_v + Vector2(6.1, 2.9)))
			var dcv: float = lerpf(min_v + 1.2, max_v - 1.2, _hash01(b.center + seed_v + Vector2(1.9, 7.7)))
			if _roof_spot_circle_ok(poly, u, v, dcu, dcv, 0.55):
				var steel_d: Color = Color(0.62, 0.63, 0.65)
				_roof_cyl(u, v, dcu, dcv, 0.05, height, height + 0.55, 6, steel_d, steel_d.darkened(0.3))
				var dc_c: Vector3 = _roof_point(u, v, dcu, dcv, height + 0.78)
				var dish_col: Color = Color(0.78, 0.79, 0.80)
				for dk in range(8):
					var ang0: float = TAU * float(dk) / 8.0
					var ang1: float = TAU * float(dk + 1) / 8.0
					var dp0: Vector2 = u * (dcu + cos(ang0) * 0.48) + v * (dcv + sin(ang0) * 0.48)
					var dp1: Vector2 = u * (dcu + cos(ang1) * 0.48) + v * (dcv + sin(ang1) * 0.48)
					var dy0: float = height + 0.66 + sin(ang0) * 0.20
					var dy1: float = height + 0.66 + sin(ang1) * 0.20
					_flat_tri(dc_c, Vector3(dp0.x, dy0, dp0.y), Vector3(dp1.x, dy1, dp1.y), dish_col, Vector3.UP)
				dish_count += 1
			continue
		var is_bulk: bool = false
		var s: float = _hash01(b.center + seed_v + Vector2(0.7, 3.3))
		var cu2: float = lerpf(min_u + hu + 0.6, max_u - hu - 0.6, s)
		var cv2: float = lerpf(min_v + hv + 0.6, max_v - hv - 0.6, _hash01(b.center + seed_v + Vector2(5.9, 1.1)))
		var hull: Color
		var cap: Color
		if t < 0.46:
			# air-conditioning / plant box
			var sc: float = 1.0 + _hash01(b.center + seed_v + Vector2(2.2, 6.1)) * 0.55
			if b.kind == 2 or b.kind == 5:
				sc *= 1.35
			hu = 0.75 * sc
			hv = 0.55 * sc
			top = (0.85 + _hash01(b.center + seed_v + Vector2(3.1, 0.4)) * 0.55) * sc
			var g: float = 0.52 + _hash01(b.center + seed_v + Vector2(8.4, 5.7)) * 0.20
			hull = Color(g, g + 0.02, g + 0.04)
			cap = Color(g * 0.72, g * 0.74, g * 0.76)
			cu2 = lerpf(min_u + hu + 0.6, max_u - hu - 0.6, s)
			cv2 = lerpf(min_v + hv + 0.6, max_v - hv - 0.6, _hash01(b.center + seed_v + Vector2(5.9, 1.1)))
		elif t < 0.62:
			# vent stack
			hu = 0.16
			hv = 0.16
			top = 0.9 + _hash01(b.center + seed_v + Vector2(1.1, 7.3)) * 0.8
			hull = Color(0.50, 0.52, 0.53)
			cap = Color(0.32, 0.33, 0.35)
		elif t < 0.92:
			# skylight / roof light
			hu = 0.9 + _hash01(b.center + seed_v + Vector2(2.6, 4.8)) * 0.5
			hv = 0.5 + _hash01(b.center + seed_v + Vector2(7.2, 9.9)) * 0.3
			top = 0.24
			hull = Color(0.46, 0.52, 0.56)
			cap = Color(0.64, 0.74, 0.80)
			cu2 = lerpf(min_u + hu + 0.6, max_u - hu - 0.6, s)
			cv2 = lerpf(min_v + hv + 0.6, max_v - hv - 0.6, _hash01(b.center + seed_v + Vector2(5.9, 1.1)))
		else:
			# stair bulkhead hut with a door onto the roof
			hu = 0.85
			hv = 1.05
			top = 2.15
			hull = Color(0.62, 0.60, 0.57)
			cap = Color(0.40, 0.40, 0.41)
			is_bulk = true
		if cu2 - hu < min_u + 0.4 or cu2 + hu > max_u - 0.4 or cv2 - hv < min_v + 0.4 or cv2 + hv > max_v - 0.4:
			continue
		if not _roof_spot_ok(poly, u, v, cu2, cv2, hu, hv):
			continue
		_roof_box(u, v, cu2, cv2, hu, hv, height, height + top, hull, cap)
		if is_bulk:
			_flat_quad(
				_roof_point(u, v, cu2 - 0.38, cv2 - hv - 0.03, height + 0.12),
				_roof_point(u, v, cu2 + 0.38, cv2 - hv - 0.03, height + 0.12),
				_roof_point(u, v, cu2 + 0.38, cv2 - hv - 0.03, height + 1.30),
				_roof_point(u, v, cu2 - 0.38, cv2 - hv - 0.03, height + 1.30),
				Color(0.30, 0.31, 0.33), Vector3(-v.x, 0.0, -v.y))
			bulk_count += 1
	# Antenna mast on tall buildings.
	if height >= 24.0 and _hash01(b.center + Vector2(3.3, 44.4)) < 0.5 and span_u > 4.0 and span_v > 4.0:
		var cu3: float = lerpf(min_u + 1.2, max_u - 1.2, _hash01(b.center + Vector2(11.1, 21.3)))
		var cv3: float = lerpf(min_v + 1.2, max_v - 1.2, _hash01(b.center + Vector2(17.5, 6.8)))
		if _roof_spot_ok(poly, u, v, cu3, cv3, 0.12, 0.12):
			var mast_h: float = 3.5 + _hash01(b.center + Vector2(8.8, 33.1)) * 3.5
			_roof_box(u, v, cu3, cv3, 0.09, 0.09, height, height + mast_h, Color(0.24, 0.24, 0.26), Color(0.66, 0.14, 0.12))


func _roof_spot_ok(poly: PackedVector2Array, u: Vector2, v: Vector2, cu: float, cv: float, hu: float, hv: float) -> bool:
	return Geometry2D.is_point_in_polygon(u * (cu - hu) + v * (cv - hv), poly) \
		and Geometry2D.is_point_in_polygon(u * (cu + hu) + v * (cv - hv), poly) \
		and Geometry2D.is_point_in_polygon(u * (cu + hu) + v * (cv + hv), poly) \
		and Geometry2D.is_point_in_polygon(u * (cu - hu) + v * (cv + hv), poly)


func _roof_spot_circle_ok(poly: PackedVector2Array, u: Vector2, v: Vector2, cu: float, cv: float, r: float) -> bool:
	for k in range(8):
		var ang: float = TAU * float(k) / 8.0
		var p: Vector2 = u * (cu + cos(ang) * r) + v * (cv + sin(ang) * r)
		if not Geometry2D.is_point_in_polygon(p, poly):
			return false
	return true


## Axis-aligned (in the footprint frame) box sitting on a roof: 4 sides + cap.
func _roof_box(
	u: Vector2, v: Vector2, cu: float, cv: float, hu: float, hv: float,
	y0: float, y1: float, color: Color, top_col: Color
) -> void:
	var p00: Vector2 = u * (cu - hu) + v * (cv - hv)
	var p10: Vector2 = u * (cu + hu) + v * (cv - hv)
	var p11: Vector2 = u * (cu + hu) + v * (cv + hv)
	var p01: Vector2 = u * (cu - hu) + v * (cv + hv)
	var c00: Vector3 = Vector3(p00.x, y0, p00.y)
	var c10: Vector3 = Vector3(p10.x, y0, p10.y)
	var c11: Vector3 = Vector3(p11.x, y0, p11.y)
	var c01: Vector3 = Vector3(p01.x, y0, p01.y)
	var t00: Vector3 = Vector3(p00.x, y1, p00.y)
	var t10: Vector3 = Vector3(p10.x, y1, p10.y)
	var t11: Vector3 = Vector3(p11.x, y1, p11.y)
	var t01: Vector3 = Vector3(p01.x, y1, p01.y)
	var nv: Vector3 = Vector3(v.x, 0.0, v.y)
	var nu: Vector3 = Vector3(u.x, 0.0, u.y)
	_flat_tri(c00, c10, t10, color, -nv)
	_flat_tri(c00, t10, t00, color, -nv)
	_flat_tri(c11, c01, t01, color, nv)
	_flat_tri(c11, t01, t11, color, nv)
	_flat_tri(c01, c00, t00, color, -nu)
	_flat_tri(c01, t00, t01, color, -nu)
	_flat_tri(c10, c11, t11, color, nu)
	_flat_tri(c10, t11, t10, color, nu)
	_flat_tri(t00, t10, t11, top_col, Vector3.UP)
	_flat_tri(t00, t11, t01, top_col, Vector3.UP)


## Low-poly round tank on a roof (sides + flat top, no bottom).
func _roof_cyl(
	u: Vector2, v: Vector2, cu: float, cv: float, r: float,
	y0: float, y1: float, sides: int, color: Color, top_col: Color
) -> void:
	var centre: Vector2 = u * cu + v * cv
	var pts: PackedVector2Array = PackedVector2Array()
	pts.resize(sides)
	for k in range(sides):
		var ang: float = TAU * float(k) / float(sides) + 0.2
		pts[k] = centre + u * (cos(ang) * r) + v * (sin(ang) * r)
	var top_centre: Vector3 = Vector3(centre.x, y1, centre.y)
	for k in range(sides):
		var p0: Vector2 = pts[k]
		var p1: Vector2 = pts[(k + 1) % sides]
		var mid: Vector2 = (p0 + p1) * 0.5 - centre
		var hint: Vector3 = Vector3(mid.x, 0.0, mid.y)
		_flat_tri(Vector3(p0.x, y0, p0.y), Vector3(p1.x, y0, p1.y), Vector3(p1.x, y1, p1.y), color, hint)
		_flat_tri(Vector3(p0.x, y0, p0.y), Vector3(p1.x, y1, p1.y), Vector3(p0.x, y1, p0.y), color, hint)
		_flat_tri(Vector3(p0.x, y1, p0.y), Vector3(p1.x, y1, p1.y), top_centre, top_col, Vector3.UP)


## Hip, gable or pyramid roof over the oriented footprint frame (u = ridge
## direction). Some roofs also get a brick chimney near the ridge.
func _hip_roof(
	u: Vector2, v: Vector2, min_u: float, max_u: float, min_v: float, max_v: float,
	height: float, color: Color, roof_uv: Vector2, seed_pos: Vector2,
	gabled: bool = false, wall_col: Color = Color.WHITE, pyramidal: bool = false, gambrel: bool = false
) -> void:
	const OVERHANG: float = 0.30
	var u0: float = min_u - OVERHANG
	var u1: float = max_u + OVERHANG
	var v0: float = min_v - OVERHANG
	var v1: float = max_v + OVERHANG
	var span_u: float = u1 - u0
	var span_v: float = v1 - v0
	var rise: float = clampf(span_v * 0.34, 0.9, 3.4)
	var y_eave: float = height + 0.02
	var y_ridge: float = height + rise
	var vm: float = (v0 + v1) * 0.5
	var um: float = (u0 + u1) * 0.5
	var hs: float = span_v * 0.5
	var a0: Vector3 = _roof_point(u, v, u0, v0, y_eave)
	var a1: Vector3 = _roof_point(u, v, u1, v0, y_eave)
	var b0: Vector3 = _roof_point(u, v, u0, v1, y_eave)
	var b1: Vector3 = _roof_point(u, v, u1, v1, y_eave)
	var has_ridge: bool = gabled or (not pyramidal and span_u > span_v + 0.05)
	if gambrel:
		# Gambrel roof: steep lower slope breaking to a shallow
		# upper slope at a kink line, pentagon gable ends.
		var yb_gb: float = y_eave + rise * 0.62
		var vb0_gb: float = v0 + span_v * 0.20
		var vb1_gb: float = v1 - span_v * 0.20
		_roof_quad(a0, a1, _roof_point(u, v, u1, vb0_gb, yb_gb), _roof_point(u, v, u0, vb0_gb, yb_gb), color, roof_uv)
		_roof_quad(_roof_point(u, v, u0, vb0_gb, yb_gb), _roof_point(u, v, u1, vb0_gb, yb_gb), _roof_point(u, v, u1, vm, y_ridge), _roof_point(u, v, u0, vm, y_ridge), color, roof_uv)
		_roof_quad(b1, b0, _roof_point(u, v, u0, vb1_gb, yb_gb), _roof_point(u, v, u1, vb1_gb, yb_gb), color, roof_uv)
		_roof_quad(_roof_point(u, v, u1, vb1_gb, yb_gb), _roof_point(u, v, u0, vb1_gb, yb_gb), _roof_point(u, v, u0, vm, y_ridge), _roof_point(u, v, u1, vm, y_ridge), color, roof_uv)
		var gable_col_gb: Color = wall_col.darkened(0.05)
		var e0_gb: Array[Vector3] = [_roof_point(u, v, u0, v0, y_eave), _roof_point(u, v, u0, v1, y_eave), _roof_point(u, v, u0, vb1_gb, yb_gb), _roof_point(u, v, u0, vm, y_ridge), _roof_point(u, v, u0, vb0_gb, yb_gb)]
		var e1_gb: Array[Vector3] = [_roof_point(u, v, u1, v1, y_eave), _roof_point(u, v, u1, v0, y_eave), _roof_point(u, v, u1, vb0_gb, yb_gb), _roof_point(u, v, u1, vm, y_ridge), _roof_point(u, v, u1, vb1_gb, yb_gb)]
		for fi_gb in range(1, 4):
			_flat_tri(e0_gb[0], e0_gb[fi_gb], e0_gb[fi_gb + 1], gable_col_gb, Vector3(-u.x, 0.0, -u.y))
			_flat_tri(e1_gb[0], e1_gb[fi_gb], e1_gb[fi_gb + 1], gable_col_gb, Vector3(u.x, 0.0, u.y))
		var chin_gb: float = _hash01(seed_pos + Vector2(53.1, 29.7))
		if chin_gb < 0.42 and span_u > 5.0:
			var tgb: float = 0.25 + _hash01(seed_pos + Vector2(7.2, 91.4)) * 0.5
			var cugb: float = lerpf(u0 + hs, u1 - hs, tgb)
			var cvgb: float = vm + (0.16 if chin_gb < 0.21 else -0.16)
			var chimney_col_gb: Color = Color(0.42, 0.26, 0.20).lerp(Color(0.52, 0.35, 0.26), _noise01(cugb, cvgb))
			_chimney(u, v, cugb, cvgb, y_ridge - rise * 0.45, y_ridge + 0.55, chimney_col_gb)
		gambrel_count += 1
	var cat_h: float = _hash01(seed_pos + Vector2(37.4, 81.8))
	var catslide: bool = gabled and not gambrel and cat_h < 0.18 and span_v >= 4.0 and span_u > 5.0
	if catslide:
		# Catslide: the back slope runs long past the rear eave
		# down over the back wall, triangular ends.
		var gr0_cs: Vector3 = _roof_point(u, v, u0, vm, y_ridge)
		var gr1_cs: Vector3 = _roof_point(u, v, u1, vm, y_ridge)
		_roof_quad(a0, a1, gr1_cs, gr0_cs, color, roof_uv)
		var re0_cs: Vector3 = _roof_point(u, v, u0, v1 + span_v * 0.22, y_eave - span_v * 0.30)
		var re1_cs: Vector3 = _roof_point(u, v, u1, v1 + span_v * 0.22, y_eave - span_v * 0.30)
		_roof_quad(re1_cs, re0_cs, gr0_cs, gr1_cs, color, roof_uv)
		var gable_col_cs: Color = wall_col.darkened(0.05)
		_flat_tri(a0, re0_cs, gr0_cs, gable_col_cs, Vector3(-u.x, 0.0, -u.y))
		_flat_tri(re1_cs, a1, gr1_cs, gable_col_cs, Vector3(u.x, 0.0, u.y))
		var chin_cs: float = _hash01(seed_pos + Vector2(53.1, 29.7))
		if chin_cs < 0.42 and span_u > 5.0:
			var tcs: float = 0.25 + _hash01(seed_pos + Vector2(7.2, 91.4)) * 0.5
			var cucs: float = lerpf(u0 + hs, u1 - hs, tcs)
			var cvcs: float = vm + (0.16 if chin_cs < 0.21 else -0.16)
			var chimney_col_cs: Color = Color(0.42, 0.26, 0.20).lerp(Color(0.52, 0.35, 0.26), _noise01(cucs, cvcs))
			_chimney(u, v, cucs, cvcs, y_ridge - rise * 0.45, y_ridge + 0.55, chimney_col_cs)
		cat_count += 1
	elif gabled:
		# Gabled roof: the ridge runs the full length and both ends close with a
		# wall-coloured gable triangle.
		var gr0: Vector3 = _roof_point(u, v, u0, vm, y_ridge)
		var gr1: Vector3 = _roof_point(u, v, u1, vm, y_ridge)
		_roof_quad(a0, a1, gr1, gr0, color, roof_uv)
		_roof_quad(b1, b0, gr0, gr1, color, roof_uv)
		var gable_col: Color = wall_col.darkened(0.05)
		_flat_tri(a0, b0, gr0, gable_col, Vector3(-u.x, 0.0, -u.y))
		_flat_tri(a1, b1, gr1, gable_col, Vector3(u.x, 0.0, u.y))
		var chin_g: float = _hash01(seed_pos + Vector2(53.1, 29.7))
		if chin_g < 0.42 and span_u > 5.0:
			var tg: float = 0.25 + _hash01(seed_pos + Vector2(7.2, 91.4)) * 0.5
			var cug: float = lerpf(u0 + hs, u1 - hs, tg)
			var cvg: float = vm + (0.16 if chin_g < 0.21 else -0.16)
			var chimney_col_g: Color = Color(0.42, 0.26, 0.20).lerp(Color(0.52, 0.35, 0.26), _noise01(cug, cvg))
			_chimney(u, v, cug, cvg, y_ridge - rise * 0.45, y_ridge + 0.55, chimney_col_g)
	elif has_ridge:
		var r0: Vector3 = _roof_point(u, v, u0 + hs, vm, y_ridge)
		var r1: Vector3 = _roof_point(u, v, u1 - hs, vm, y_ridge)
		_roof_quad(a0, a1, r1, r0, color, roof_uv)
		_roof_quad(b1, b0, r0, r1, color, roof_uv)
		_roof_tri(b0, a0, r0, color, roof_uv)
		_roof_tri(a1, b1, r1, color, roof_uv)
		var chin: float = _hash01(seed_pos + Vector2(53.1, 29.7))
		if chin < 0.42 and span_u > 5.0:
			var t: float = 0.25 + _hash01(seed_pos + Vector2(7.2, 91.4)) * 0.5
			var cu: float = lerpf(u0 + hs, u1 - hs, t)
			var cv: float = vm + (0.16 if chin < 0.21 else -0.16)
			var chimney_col: Color = Color(0.42, 0.26, 0.20).lerp(Color(0.52, 0.35, 0.26), _noise01(cu, cv))
			_chimney(u, v, cu, cv, y_ridge - rise * 0.45, y_ridge + 0.55, chimney_col)
	else:
		var apex: Vector3 = _roof_point(u, v, um, vm, y_ridge)
		_roof_tri(a0, a1, apex, color, roof_uv)
		_roof_tri(a1, b1, apex, color, roof_uv)
		_roof_tri(b1, b0, apex, color, roof_uv)
		_roof_tri(b0, a0, apex, color, roof_uv)

	# Ridge cap roll along the apex where there is one, and dark
	# fascia boards trimming both eave lines.
	if gabled or has_ridge:
		var r_lo: float = u0 if gabled else u0 + hs
		var r_hi: float = u1 if gabled else u1 - hs
		if r_hi - r_lo > 0.6:
			var rcen: Vector3 = _roof_point(u, v, (r_lo + r_hi) * 0.5, vm, y_ridge + 0.02)
			_prop_box(rcen, Vector3(r_hi - r_lo, 0.13, 0.36), atan2(-u.y, u.x), color.darkened(0.14))
			ridge_count += 1
	var fascia_col: Color = Color(0.30, 0.29, 0.28)
	var yaw_f: float = atan2(-u.y, u.x)
	_prop_box(_roof_point(u, v, um, v0 + 0.03, y_eave - 0.07), Vector3(span_u, 0.17, 0.08), yaw_f, fascia_col)
	_prop_box(_roof_point(u, v, um, v1 - 0.03, y_eave - 0.07), Vector3(span_u, 0.17, 0.08), yaw_f, fascia_col)
	fascia_count += 1
	# Rooftop solar on one slope of ridge/gable roofs, panel array
	# hugging the pitch like on half the real rooftops in town.
	var sol_h: float = _hash01(seed_pos + Vector2(71.7, 13.9))
	if (gabled or has_ridge) and not gambrel and sol_h < 0.38 and span_u > 6.5 and span_v > 5.0:
		var side_s: float = 1.0 if sol_h < 0.19 else -1.0
		var pv_e: float = (v0 + 0.55) if side_s < 0.0 else (v1 - 0.55)
		var pv_t: float = (vm - 0.55) if side_s < 0.0 else (vm + 0.55)
		var pu_l: float = um - 1.7
		var pu_r: float = um + 1.7
		var pts_s: Array[Vector3] = []
		for jj in range(3):
			var pv_j: float = lerpf(pv_e, pv_t, float(jj) * 0.5)
			var y_j: float = lerpf(y_eave, y_ridge, clampf(1.0 - absf(pv_j - vm) / maxf(hs, 0.01), 0.0, 1.0)) + 0.07
			for ii in range(3):
				var pu_i: float = lerpf(pu_l, pu_r, float(ii) * 0.5)
				pts_s.append(_roof_point(u, v, pu_i, pv_j, y_j))
		var n_s: Vector3 = (pts_s[2] - pts_s[0]).cross(pts_s[6] - pts_s[0])
		n_s = n_s.normalized() if n_s.length_squared() > 0.0001 else Vector3.UP
		if n_s.y < 0.0:
			n_s = -n_s
		for cy in range(2):
			for cx in range(2):
				var c00: Vector3 = pts_s[cy * 3 + cx]
				var c10: Vector3 = pts_s[cy * 3 + cx + 1]
				var c02: Vector3 = pts_s[(cy + 1) * 3 + cx]
				var c12: Vector3 = pts_s[(cy + 1) * 3 + cx + 1]
				var cen_s: Vector3 = (c00 + c10 + c02 + c12) * 0.25
				var p00: Vector3 = c00.lerp(cen_s, 0.10)
				var p10: Vector3 = c10.lerp(cen_s, 0.10)
				var p02: Vector3 = c02.lerp(cen_s, 0.10)
				var p12: Vector3 = c12.lerp(cen_s, 0.10)
				var tone_s: float = 0.9 + _hash01(seed_pos + Vector2(float(cx * 3 + cy * 7), 4.4)) * 0.25
				_quad(flat_st, p00, p10, p12, p02, n_s, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Color(0.10 * tone_s, 0.14 * tone_s, 0.30 * tone_s))
		solar_count += 1
	# Velux-style roof window flush in one pitch: pale frame
	# with a dark glass pane, on a third of ridge roofs.
	var vel_h: float = _hash01(seed_pos + Vector2(88.6, 47.2))
	if (gabled or has_ridge) and not gambrel and vel_h < 0.35 and span_u > 5.5 and span_v > 4.5:
		var vside: float = 1.0 if vel_h < 0.175 else -1.0
		var ve_v: float = (v0 + 0.7) if vside < 0.0 else (v1 - 0.7)
		var vt_v: float = (vm - 0.7) if vside < 0.0 else (vm + 0.7)
		var vu0_v: float = um - 1.15
		var vu1_v: float = um + 1.15
		var ye_v: float = lerpf(y_eave, y_ridge, clampf(1.0 - absf(ve_v - vm) / maxf(hs, 0.01), 0.0, 1.0))
		var yt_v: float = lerpf(y_eave, y_ridge, clampf(1.0 - absf(vt_v - vm) / maxf(hs, 0.01), 0.0, 1.0))
		var vp00: Vector3 = _roof_point(u, v, vu0_v - 0.10, ve_v, ye_v + 0.05)
		var vp10: Vector3 = _roof_point(u, v, vu1_v + 0.10, ve_v, ye_v + 0.05)
		var vp11: Vector3 = _roof_point(u, v, vu1_v + 0.10, vt_v, yt_v + 0.05)
		var vp01: Vector3 = _roof_point(u, v, vu0_v - 0.10, vt_v, yt_v + 0.05)
		var nv_v: Vector3 = (vp10 - vp00).cross(vp01 - vp00)
		if nv_v.length_squared() > 0.0001:
			nv_v = nv_v.normalized()
			if nv_v.y < 0.0:
				nv_v = -nv_v
		else:
			nv_v = Vector3.UP
		_quad(flat_st, vp00, vp10, vp11, vp01, nv_v, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Color(0.72, 0.71, 0.68))
		_quad(flat_st, _roof_point(u, v, vu0_v, ve_v, ye_v + 0.075), _roof_point(u, v, vu1_v, ve_v, ye_v + 0.075), _roof_point(u, v, vu1_v, vt_v, yt_v + 0.075), _roof_point(u, v, vu0_v, vt_v, yt_v + 0.075), nv_v, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Color(0.09, 0.12, 0.17))
		velux_count += 1
	# TV aerial sprouting from the ridge on many houses.
	var ant_h: float = _hash01(seed_pos + Vector2(33.3, 77.7))
	if ant_h < 0.45 and span_u > 5.0:
		var acu: float = um + (ant_h - 0.225) * span_u * 0.55
		_roof_cyl(u, v, acu, vm, 0.025, y_ridge - 0.5, y_ridge + 1.5, 5, Color(0.55, 0.56, 0.57), Color(0.55, 0.56, 0.57))
		var atop: Vector3 = _roof_point(u, v, acu, vm, y_ridge + 1.32)
		_prop_box(atop, Vector3(1.15, 0.03, 0.03), atan2(-u.y, u.x), Color(0.55, 0.56, 0.57))
		_prop_box(atop + Vector3(0.0, -0.28, 0.0), Vector3(0.85, 0.025, 0.025), atan2(-u.y, u.x), Color(0.50, 0.51, 0.52))
	# Whirlybird turbo vent spinning on the slope: neck pipe
	# with a squat silver cowl, a fixture on Aussie roofs.
	var wh_h: float = _hash01(seed_pos + Vector2(19.9, 66.3))
	if (gabled or has_ridge) and not gambrel and wh_h < 0.32 and span_u > 5.5 and span_v > 4.5:
		var wcu: float = um - (wh_h - 0.09) * span_u * 0.9
		var wcv: float = vm + hs * 0.42 * (1.0 if wh_h < 0.16 else -1.0)
		var wy: float = lerpf(y_eave, y_ridge, clampf(1.0 - absf(wcv - vm) / maxf(hs, 0.01), 0.0, 1.0))
		var steel_w: Color = Color(0.58, 0.59, 0.60)
		_roof_cyl(u, v, wcu, wcv, 0.09, wy - 0.12, wy + 0.38, 6, steel_w.darkened(0.25), steel_w.darkened(0.25))
		_roof_cyl(u, v, wcu, wcv, 0.27, wy + 0.30, wy + 0.60, 10, steel_w, steel_w.lightened(0.15))
		whirly_count += 1
	# Plumbing vents: stub pipes poking through one pitch with
	# little mushroom caps.
	var pv_h: float = _hash01(seed_pos + Vector2(71.1, 25.6))
	if (gabled or has_ridge) and not gambrel and pv_h < 0.40 and span_u > 5.5 and span_v > 4.5:
		for pvi in range(2):
			var pvhu: float = um + (float(pvi) - 0.5) * span_u * 0.45 + (pv_h - 0.2) * 2.0
			var pvhv: float = vm + hs * 0.45 * (1.0 if pv_h < 0.20 else -1.0)
			var pvy: float = lerpf(y_eave, y_ridge, clampf(1.0 - absf(pvhv - vm) / maxf(hs, 0.01), 0.0, 1.0))
			_roof_cyl(u, v, pvhu, pvhv, 0.055, pvy - 0.15, pvy + 0.42, 6, Color(0.52, 0.53, 0.54), Color(0.52, 0.53, 0.54))
			_roof_cyl(u, v, pvhu, pvhv, 0.115, pvy + 0.42, pvy + 0.50, 8, Color(0.62, 0.62, 0.63), Color(0.62, 0.62, 0.63))
		pipevent_count += 1


func _noise01(x: float, z: float) -> float:
	return _hash01(Vector2(x, z) * 0.37 + Vector2(3.1, 0.7))


func _roof_point(u: Vector2, v: Vector2, pu: float, pv: float, y: float) -> Vector3:
	var p: Vector2 = u * pu + v * pv
	return Vector3(p.x, y, p.y)


func _roof_tri(a: Vector3, b: Vector3, c: Vector3, color: Color, roof_uv: Vector2) -> void:
	var n: Vector3 = (b - a).cross(c - a)
	if n.length_squared() < 0.000001:
		n = Vector3.UP
	else:
		if n.y < 0.0:
			n = -n
		n = n.normalized()
	_tri(building_st, a, b, c, n, roof_uv, roof_uv, roof_uv, color)


func _roof_quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, roof_uv: Vector2) -> void:
	var n: Vector3 = (b - a).cross(c - a)
	if n.length_squared() < 0.000001:
		n = Vector3.UP
	else:
		if n.y < 0.0:
			n = -n
		n = n.normalized()
	_tri(building_st, a, b, c, n, roof_uv, roof_uv, roof_uv, color)
	_tri(building_st, a, c, d, n, roof_uv, roof_uv, roof_uv, color)


func _flat_tri(a: Vector3, b: Vector3, c: Vector3, color: Color, hint: Vector3) -> void:
	var n: Vector3 = (b - a).cross(c - a)
	if n.length_squared() < 0.000001:
		n = hint
	elif n.dot(hint) < 0.0:
		n = -n
	n = n.normalized()
	_tri(flat_st, a, b, c, n, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, color)


func _flat_quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, hint: Vector3) -> void:
	_flat_tri(a, b, c, color, hint)
	_flat_tri(a, c, d, color, hint)


func _chimney(u: Vector2, v: Vector2, cu: float, cv: float, y0: float, y1: float, color: Color) -> void:
	const HALF: float = 0.28
	var p00: Vector2 = u * (cu - HALF) + v * (cv - HALF)
	var p10: Vector2 = u * (cu + HALF) + v * (cv - HALF)
	var p11: Vector2 = u * (cu + HALF) + v * (cv + HALF)
	var p01: Vector2 = u * (cu - HALF) + v * (cv + HALF)
	var c00: Vector3 = Vector3(p00.x, y0, p00.y)
	var c10: Vector3 = Vector3(p10.x, y0, p10.y)
	var c11: Vector3 = Vector3(p11.x, y0, p11.y)
	var c01: Vector3 = Vector3(p01.x, y0, p01.y)
	var t00: Vector3 = Vector3(p00.x, y1, p00.y)
	var t10: Vector3 = Vector3(p10.x, y1, p10.y)
	var t11: Vector3 = Vector3(p11.x, y1, p11.y)
	var t01: Vector3 = Vector3(p01.x, y1, p01.y)
	var nv: Vector3 = Vector3(v.x, 0.0, v.y)
	var nu: Vector3 = Vector3(u.x, 0.0, u.y)
	_flat_tri(c00, c10, t10, color, -nv)
	_flat_tri(c00, t10, t00, color, -nv)
	_flat_tri(c11, c01, t01, color, nv)
	_flat_tri(c11, t01, t11, color, nv)
	_flat_tri(c01, c00, t00, color, -nu)
	_flat_tri(c01, t00, t01, color, -nu)
	_flat_tri(c10, c11, t11, color, nu)
	_flat_tri(c10, t11, t10, color, nu)
	var cap_col: Color = Color(0.30, 0.28, 0.26)
	_flat_tri(t00, t10, t11, cap_col, Vector3.UP)
	_flat_tri(t00, t11, t01, cap_col, Vector3.UP)
	# Twin terracotta pots on top, like the real terrace chimneys.
	_roof_cyl(u, v, cu - 0.13, cv, 0.075, y1, y1 + 0.38, 6, Color(0.62, 0.38, 0.26), Color(0.16, 0.13, 0.11))
	_roof_cyl(u, v, cu + 0.13, cv, 0.075, y1, y1 + 0.38, 6, Color(0.58, 0.34, 0.24), Color(0.16, 0.13, 0.11))


# ---------------------------------------------------------------------------
# Overlays: landuse, piers, rail
# ---------------------------------------------------------------------------

## One small street prop (bin, hydrant, bench part, bollard) merged into the
## flat surface: a vertex-coloured box with no extra draw calls, materials
## or colliders — the same treatment as the street trees.
func _prop_box(centre: Vector3, size: Vector3, yaw: float, color: Color) -> void:
	var bas: Basis = Basis(Vector3.UP, yaw)
	var hx: float = size.x * 0.5
	var hz: float = size.z * 0.5
	var b00: Vector3 = centre + bas * Vector3(-hx, 0.0, -hz)
	var b10: Vector3 = centre + bas * Vector3(hx, 0.0, -hz)
	var b11: Vector3 = centre + bas * Vector3(hx, 0.0, hz)
	var b01: Vector3 = centre + bas * Vector3(-hx, 0.0, hz)
	var up: Vector3 = Vector3(0.0, size.y, 0.0)
	var t00: Vector3 = b00 + up
	var t10: Vector3 = b10 + up
	var t11: Vector3 = b11 + up
	var t01: Vector3 = b01 + up
	_flat_quad(t00, t10, t11, t01, color, Vector3.UP)
	_flat_quad(b00, b10, t10, t00, color, bas * Vector3(0.0, 0.0, -1.0))
	_flat_quad(b10, b11, t11, t10, color, bas * Vector3(1.0, 0.0, 0.0))
	_flat_quad(b11, b01, t01, t11, color, bas * Vector3(0.0, 0.0, 1.0))
	_flat_quad(b01, b00, t00, t01, color, bas * Vector3(-1.0, 0.0, 0.0))


## Kerbside props scattered deterministically along the footpaths of local
## streets: litter bins and fire hydrants roughly every 40 m.
func _build_street_props(road: RoadData, chunk_rect: Rect2, road_index: int) -> void:
	var walk: float = 2.4 if road.road_class >= 4 else 3.2
	var lat_mag: float = road.width * 0.5 + walk * 0.55
	var phase: float = _noise01(float(road_index) * 0.37, float(road_index) * 0.91) * 40.0
	var offs: float = phase
	while offs < road.length:
		var pt: Vector2 = road.point_at_offset(offs)
		if chunk_rect.grow(2.0).has_point(pt):
			var dirv: Vector2 = road.direction_at_offset(offs)
			var perp: Vector2 = Vector2(-dirv.y, dirv.x)
			var side: float = 1.0 if _noise01(pt.x * 0.11, pt.y * 0.11) > 0.48 else -1.0
			var base2: Vector2 = pt + perp * lat_mag * side
			var y: float = road.height_at_offset(offs) + WALK_Y
			var yaw: float = atan2(-dirv.x, -dirv.y)
			var roll: float = _noise01(pt.x * 0.073 + 7.0, pt.y * 0.073 - 3.0)
			if roll < 0.62:
				# litter bin: dark green body + lid band
				_prop_box(Vector3(base2.x, y, base2.y), Vector3(0.52, 0.92, 0.52), yaw, Color(0.10, 0.22, 0.14))
				_prop_box(Vector3(base2.x, y + 0.92, base2.y), Vector3(0.58, 0.07, 0.58), yaw, Color(0.16, 0.30, 0.20))
			elif roll < 0.82:
				# fire hydrant: dark base, red body, yellow cap
				_prop_box(Vector3(base2.x, y, base2.y), Vector3(0.34, 0.18, 0.34), yaw, Color(0.12, 0.12, 0.13))
				_prop_box(Vector3(base2.x, y + 0.18, base2.y), Vector3(0.30, 0.42, 0.30), yaw, Color(0.78, 0.12, 0.08))
				_prop_box(Vector3(base2.x, y + 0.60, base2.y), Vector3(0.34, 0.10, 0.34), yaw, Color(0.90, 0.72, 0.10))
			elif roll < 0.92:
				# newspaper vending box on a stand: bright body,
				# dark window band facing the footpath and a cap.
				_prop_box(Vector3(base2.x, y + 0.30, base2.y), Vector3(0.40, 0.60, 0.36), yaw, Color(0.30, 0.30, 0.32))
				_prop_box(Vector3(base2.x, y + 0.78, base2.y), Vector3(0.46, 0.38, 0.40), yaw, Color(0.75, 0.20, 0.16))
				_prop_box(Vector3(base2.x - perp.x * side * 0.21, y + 0.80, base2.y - perp.y * side * 0.21), Vector3(0.04, 0.22, 0.34), atan2(-perp.y, perp.x), Color(0.12, 0.13, 0.15))
				_prop_box(Vector3(base2.x, y + 1.0, base2.y), Vector3(0.50, 0.06, 0.44), yaw, Color(0.20, 0.20, 0.21))
				newsbox_count += 1
			else:
				# street library cabinet on a post: teal body, pale
				# glass front facing the footpath, little roof.
				_prop_box(Vector3(base2.x, y + 0.55, base2.y), Vector3(0.09, 1.10, 0.09), yaw, Color(0.35, 0.35, 0.36))
				_prop_box(Vector3(base2.x, y + 1.45, base2.y), Vector3(0.62, 0.75, 0.35), yaw, Color(0.15, 0.45, 0.45))
				_prop_box(Vector3(base2.x - perp.x * side * 0.19, y + 1.45, base2.y - perp.y * side * 0.19), Vector3(0.04, 0.55, 0.48), atan2(-perp.y, perp.x), Color(0.78, 0.84, 0.86))
				_prop_box(Vector3(base2.x, y + 1.86, base2.y), Vector3(0.72, 0.06, 0.45), yaw, Color(0.22, 0.22, 0.23))
				library_count += 1
			_street_props += 1
		offs += 40.0


## Power poles with crossarms and sagging wires running down
## one side of the street, wires tied between consecutive poles.
func _build_power_lines(road: RoadData, chunk_rect: Rect2, road_index: int) -> void:
	var walk: float = 2.4 if road.road_class >= 4 else 3.2
	var lat: float = road.width * 0.5 + walk * 0.95
	var side: float = 1.0 if _noise01(float(road_index) * 0.61, float(road_index) * 0.23) > 0.5 else -1.0
	var phase: float = _noise01(float(road_index) * 0.37, float(road_index) * 0.91) * 24.0
	var timber: Color = Color(0.36, 0.29, 0.22)
	var wire_col: Color = Color(0.09, 0.09, 0.10)
	var prev_attach: Array[Vector3] = []
	var prev_base: Vector2 = Vector2.ZERO
	var offs: float = phase
	while offs < road.length:
		var pt: Vector2 = road.point_at_offset(offs)
		var dirv: Vector2 = road.direction_at_offset(offs)
		var perp: Vector2 = Vector2(-dirv.y, dirv.x)
		var base: Vector2 = pt + perp * lat * side
		var y: float = road.height_at_offset(offs) + WALK_Y
		var perp3: Vector3 = Vector3(perp.x, 0.0, perp.y)
		var attach: Array[Vector3] = [
			Vector3(base.x, y + 8.45, base.y),
			Vector3(base.x, y + 8.05, base.y) + perp3 * 0.92,
			Vector3(base.x, y + 8.05, base.y) - perp3 * 0.92,
			Vector3(base.x, y + 7.25, base.y) + perp3 * 0.68,
			Vector3(base.x, y + 7.25, base.y) - perp3 * 0.68,
		]
		if chunk_rect.grow(4.0).has_point(base):
			var yaw_p: float = atan2(-perp.y, perp.x)
			_prop_box(Vector3(base.x, y + 4.3, base.y), Vector3(0.28, 8.6, 0.28), yaw_p, timber)
			_prop_box(Vector3(base.x, y + 8.05, base.y), Vector3(1.95, 0.15, 0.15), yaw_p, timber.darkened(0.1))
			_prop_box(Vector3(base.x, y + 7.25, base.y), Vector3(1.45, 0.13, 0.13), yaw_p, timber.darkened(0.1))
			if _noise01(pt.x * 0.13, pt.y * 0.13) < 0.30:
				var tr_c: Vector3 = Vector3(base.x, y + 7.55, base.y) + perp3 * side * 0.42
				_prop_box(tr_c, Vector3(0.52, 0.72, 0.52), yaw_p, Color(0.55, 0.56, 0.57))
			pole_count += 1
		if not prev_attach.is_empty():
			var mid_w: Vector2 = (base + prev_base) * 0.5
			if chunk_rect.grow(34.0).has_point(mid_w):
				for wi in range(5):
					var wa: Vector3 = prev_attach[wi]
					var wb: Vector3 = attach[wi]
					var sag: float = clampf(wa.distance_to(wb) * 0.035, 0.3, 1.7)
					var seg_prev: Vector3 = wa
					for sg in range(1, 5):
						var tt: float = float(sg) / 4.0
						var wp: Vector3 = wa.lerp(wb, tt)
						wp.y -= sag * (1.0 - (2.0 * tt - 1.0) * (2.0 * tt - 1.0))
						_flat_quad(seg_prev + Vector3(0.0, -0.03, 0.0), wp + Vector3(0.0, -0.03, 0.0), wp + Vector3(0.0, 0.03, 0.0), seg_prev + Vector3(0.0, 0.03, 0.0), wire_col, perp3)
						seg_prev = wp
				wire_count += 1
		prev_attach = attach
		prev_base = base
		offs += 48.0


## Cars parked parallel along the kerb: simple bodies with
## glasshouses in street-parked colours, clear of junctions.
func _build_parked_cars(road: RoadData, chunk_rect: Rect2, road_index: int) -> void:
	var lat: float = road.width * 0.5 - 1.2
	if lat < 1.2:
		return
	var phase: float = _noise01(float(road_index) * 0.53, float(road_index) * 0.31) * 26.0
	var car_cols_p: Array[Color] = [Color(0.55, 0.16, 0.14), Color(0.20, 0.32, 0.55), Color(0.75, 0.75, 0.73), Color(0.16, 0.17, 0.19), Color(0.62, 0.63, 0.65), Color(0.18, 0.42, 0.30)]
	var offs: float = phase
	while offs < road.length:
		if offs > 15.0 and offs < road.length - 15.0:
			var pt: Vector2 = road.point_at_offset(offs)
			if chunk_rect.grow(3.0).has_point(pt) and _noise01(pt.x * 0.09 + 3.0, pt.y * 0.09) < 0.38:
				var dirv: Vector2 = road.direction_at_offset(offs)
				var perp: Vector2 = Vector2(-dirv.y, dirv.x)
				var side: float = 1.0 if _noise01(pt.x * 0.17 + 9.0, pt.y * 0.17) > 0.45 else -1.0
				var base: Vector2 = pt + perp * lat * side
				var y: float = road.height_at_offset(offs) + ROAD_Y
				var yaw_c: float = atan2(-dirv.y, dirv.x) + (PI if side < 0.0 else 0.0)
				var ci: int = int(_noise01(pt.x * 0.21, pt.y * 0.21) * 5.99) % car_cols_p.size()
				var body_col: Color = car_cols_p[ci]
				var cen: Vector3 = Vector3(base.x, y, base.y)
				_prop_box(cen + Vector3(0.0, 0.18, 0.0), Vector3(4.35, 0.30, 1.78), yaw_c, Color(0.08, 0.08, 0.09))
				_prop_box(cen + Vector3(0.0, 0.42, 0.0), Vector3(4.3, 0.55, 1.75), yaw_c, body_col)
				var gh_off: Vector3 = Vector3(dirv.x, 0.0, dirv.y) * -0.15
				_prop_box(cen + gh_off + Vector3(0.0, 0.88, 0.0), Vector3(2.1, 0.48, 1.60), yaw_c, Color(0.13, 0.16, 0.20))
				if _noise01(pt.x * 0.31 + 5.0, pt.y * 0.31) < 0.35:
					var bn_off: Vector3 = Vector3(dirv.x, 0.0, dirv.y) * 2.45
					var bn_c: Vector3 = cen + bn_off + Vector3(perp.x, 0.0, perp.y) * side * 1.05
					_prop_box(bn_c + Vector3(0.0, 0.48, 0.0), Vector3(0.55, 0.95, 0.60), yaw_c, Color(0.16, 0.38, 0.18))
					_prop_box(bn_c + Vector3(0.0, 1.0, 0.0), Vector3(0.60, 0.10, 0.65), yaw_c, Color(0.85, 0.70, 0.12))
					kerbbin_count += 1
				parkedcar_count += 1
		offs += 26.0


## True when some other road passes within `dist` of the point
## (used to leave gaps in medians at junctions).
func _near_other_road(pnt: Vector2, own: RoadData, dist: float) -> bool:
	var ids: Array[int] = _world.roads_in_radius(pnt, dist + 20.0, 14)
	for rid: int in ids:
		var r2: RoadData = _world.roads[rid]
		if r2 == null or r2 == own:
			continue
		var hit: Dictionary = r2.closest_point(pnt)
		if float(hit.get("distance", 999.0)) < dist:
			return true
	return false


## Speed humps across local streets: alternating yellow and
## dark segments every 55 m or so, clear of junction ends.
## Road wear: tar seams across the lanes, darker patched rectangles
## and square iron covers -- the small stains that stop asphalt
## reading as one flat, new surface.
func _build_road_wear(road: RoadData, chunk_rect: Rect2, road_index: int) -> void:
	if road.is_bridge or road.length < 30.0:
		return
	var phase_w: float = _noise01(float(road_index) * 1.37, float(road_index) * 0.83) * 34.0
	var offs_w: float = phase_w
	while offs_w < road.length:
		if offs_w > 10.0 and offs_w < road.length - 10.0:
			var pt_w: Vector2 = road.point_at_offset(offs_w)
			if chunk_rect.grow(4.0).has_point(pt_w):
				var dir_w: Vector2 = road.direction_at_offset(offs_w)
				var perp_w: Vector2 = Vector2(-dir_w.y, dir_w.x)
				var y_w: float = road.height_at_offset(offs_w) + ROAD_Y
				var yaw_w: float = atan2(-perp_w.y, perp_w.x)
				var h_w: float = _hash01(pt_w + Vector2(31.7, 7.9))
				if h_w < 0.45:
					_prop_box(Vector3(pt_w.x, y_w + 0.02, pt_w.y), Vector3(road.width * 0.96, 0.03, 0.45), yaw_w, Color(0.10, 0.10, 0.11))
					wear_count += 1
				elif h_w < 0.78:
					var lat_w: float = (h_w - 0.615) * road.width * 0.55
					var c_w: Vector2 = pt_w + perp_w * lat_w
					_prop_box(Vector3(c_w.x, y_w + 0.018, c_w.y), Vector3(road.width * 0.52, 0.025, 3.8), yaw_w, Color(0.165, 0.165, 0.175))
					wear_count += 1
				else:
					var lat2_w: float = ((h_w - 0.78) / 0.22 - 0.5) * road.width * 0.6
					var c2_w: Vector2 = pt_w + perp_w * lat2_w
					_prop_box(Vector3(c2_w.x, y_w + 0.022, c2_w.y), Vector3(0.8, 0.03, 0.8), yaw_w + 0.4, Color(0.23, 0.24, 0.25))
					wear_count += 1
		offs_w += 34.0


func _build_speed_humps(road: RoadData, chunk_rect: Rect2, road_index: int) -> void:
	if road.road_class != 3 and road.road_class != 4:
		return
	var phase: float = _noise01(float(road_index) * 0.71, float(road_index) * 0.47) * 55.0
	var offs: float = phase
	while offs < road.length:
		if offs > 18.0 and offs < road.length - 18.0:
			var pt: Vector2 = road.point_at_offset(offs)
			if chunk_rect.grow(3.0).has_point(pt):
				var dirv: Vector2 = road.direction_at_offset(offs)
				var perp: Vector2 = Vector2(-dirv.y, dirv.x)
				var y: float = road.height_at_offset(offs) + ROAD_Y
				var yaw_h: float = atan2(-perp.y, perp.x)
				var n_seg: int = 6
				var seg_w: float = road.width / float(n_seg)
				for sg_h in range(n_seg):
					var lat_h: float = -road.width * 0.5 + seg_w * (float(sg_h) + 0.5)
					var seg_c: Vector2 = pt + perp * lat_h
					var hcol: Color = Color(0.85, 0.70, 0.12) if sg_h % 2 == 0 else Color(0.16, 0.16, 0.17)
					_prop_box(Vector3(seg_c.x, y + 0.045, seg_c.y), Vector3(seg_w + 0.02, 0.09, 0.55), yaw_h, hcol)
				hump_count += 1
		offs += 55.0


## Simple park benches (slatted seat + backrest) on larger green areas.
func _build_benches(gpoly: PackedVector2Array, gkind: int) -> void:
	if gpoly.size() < 3 or (gkind != 5 and gkind != 7):
		return
	var centre2: Vector2 = Vector2.ZERO
	var lo: Vector2 = gpoly[0]
	var hi: Vector2 = gpoly[0]
	for p: Vector2 in gpoly:
		centre2 += p
		lo = lo.min(p)
		hi = hi.max(p)
	centre2 /= float(gpoly.size())
	var span: Vector2 = hi - lo
	if span.length() < 24.0:
		return
	var along: Vector2 = Vector2.RIGHT if span.x >= span.y else Vector2(0.0, 1.0)
	var wood: Color = Color(0.45, 0.32, 0.20)
	var iron: Color = Color(0.15, 0.16, 0.17)
	for i in range(2):
		var bp: Vector2 = centre2 + along * (float(i) - 0.5) * span.length() * 0.26
		var yaw: float = atan2(-along.y, -along.x) + PI * 0.5 + (PI if i == 1 else 0.0)
		var bas: Basis = Basis(Vector3.UP, yaw)
		var base3: Vector3 = Vector3(bp.x, GREEN_Y, bp.y)
		for sx: float in [-0.82, 0.82]:
			var leg_c: Vector3 = base3 + bas * Vector3(sx, 0.0, 0.0)
			_prop_box(leg_c, Vector3(0.08, 0.45, 0.48), yaw, iron)
			var post_c: Vector3 = base3 + bas * Vector3(sx, 0.45, -0.24)
			_prop_box(post_c, Vector3(0.07, 0.55, 0.07), yaw, iron)
		for sz: float in [-0.16, 0.0, 0.16]:
			var slat_c: Vector3 = base3 + bas * Vector3(0.0, 0.45, sz)
			_prop_box(slat_c, Vector3(1.9, 0.05, 0.13), yaw, wood)
		for sy: float in [0.72, 0.90]:
			var back_c: Vector3 = base3 + bas * Vector3(0.0, sy, -0.26)
			_prop_box(back_c, Vector3(1.9, 0.11, 0.04), yaw, wood)
		_street_props += 1


## Reflective-topped bollards along pier edges (visual scatter).
func _build_bollards(poly: PackedVector2Array, rect: Rect2) -> void:
	var clipped: PackedVector2Array = _clip_polygon(poly, rect)
	if clipped.size() < 3:
		return
	var ccw: PackedVector2Array = _ensure_ccw(clipped)
	var centre2: Vector2 = Vector2.ZERO
	for p: Vector2 in ccw:
		centre2 += p
	centre2 /= float(ccw.size())
	for i in range(ccw.size()):
		var a: Vector2 = ccw[i]
		var b: Vector2 = ccw[(i + 1) % ccw.size()]
		var edge: Vector2 = b - a
		var seg_len: float = edge.length()
		if seg_len < 6.0:
			continue
		var dirv: Vector2 = edge / seg_len
		var steps: int = int(seg_len / 4.0)
		for k in range(1, steps + 1):
			var p: Vector2 = a + dirv * (float(k) * 4.0)
			var to_c: Vector2 = centre2 - p
			if to_c.length_squared() > 0.01:
				p += to_c.normalized() * 0.45
			_prop_box(Vector3(p.x, PIER_Y, p.y), Vector3(0.20, 0.78, 0.20), 0.0, Color(0.15, 0.16, 0.18))
			_prop_box(Vector3(p.x, PIER_Y + 0.66, p.y), Vector3(0.22, 0.12, 0.22), 0.0, Color(0.82, 0.78, 0.52))
			_street_props += 1


func _build_green(poly: PackedVector2Array, kind: int, rect: Rect2) -> void:
	# Grass, parks and residential blocks show the ground shader's varied grass,
	# with 3D tufts and trees added on top, not a flat single-colour sheet.
	if kind == 0 or kind == 4 or kind == 5 or kind == 7:
		return
	var clipped: PackedVector2Array = _clip_polygon(poly, rect)
	if clipped.size() < 3:
		return
	var color: Color = _green_color(kind)
	var tris: PackedInt32Array = Geometry2D.triangulate_polygon(clipped)
	if tris.is_empty():
		return
	for i in range(0, tris.size() - 2, 3):
		var p0: Vector2 = clipped[tris[i]]
		var p1: Vector2 = clipped[tris[i + 1]]
		var p2: Vector2 = clipped[tris[i + 2]]
		_tri(flat_st,
			Vector3(p0.x, GREEN_Y, p0.y), Vector3(p1.x, GREEN_Y, p1.y), Vector3(p2.x, GREEN_Y, p2.y),
			Vector3.UP, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, color)


func _green_color(kind: int) -> Color:
	match kind:
		1:
			return Color(0.42, 0.39, 0.34)  # port / industrial hardstanding
		2:
			return Color(0.44, 0.44, 0.42)  # commercial
		3:
			return Color(0.40, 0.40, 0.39)  # retail
		4:
			return Color(0.34, 0.37, 0.25)  # residential
		5:
			return Color(0.27, 0.32, 0.20)  # cemetery
		6:
			return Color(0.33, 0.28, 0.24)  # railway
		_:
			return Color(0.28, 0.34, 0.20)  # park / grass


func _build_pier(poly: PackedVector2Array, rect: Rect2) -> void:
	var clipped: PackedVector2Array = _clip_polygon(poly, rect)
	if clipped.size() < 3:
		return
	var tris: PackedInt32Array = Geometry2D.triangulate_polygon(clipped)
	if tris.is_empty():
		return
	var color: Color = Color(0.58, 0.57, 0.54)
	for i in range(0, tris.size() - 2, 3):
		var p0: Vector2 = clipped[tris[i]]
		var p1: Vector2 = clipped[tris[i + 1]]
		var p2: Vector2 = clipped[tris[i + 2]]
		_tri(flat_st,
			Vector3(p0.x, PIER_Y, p0.y), Vector3(p1.x, PIER_Y, p1.y), Vector3(p2.x, PIER_Y, p2.y),
			Vector3.UP, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, color)
	# skirt down to the waterline
	var ccw: PackedVector2Array = _ensure_ccw(clipped)
	for i in range(ccw.size()):
		var a: Vector2 = ccw[i]
		var bb: Vector2 = ccw[(i + 1) % ccw.size()]
		var edge: Vector2 = bb - a
		if edge.length() < 0.4:
			continue
		var nrm: Vector2 = Vector2(-edge.y, edge.x).normalized()
		_quad(flat_st,
			Vector3(a.x, -0.8, a.y), Vector3(bb.x, -0.8, bb.y),
			Vector3(bb.x, PIER_Y, bb.y), Vector3(a.x, PIER_Y, a.y),
			Vector3(nrm.x, 0.0, nrm.y), Vector2.ZERO, Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0),
			Color(0.46, 0.45, 0.42))


func _build_rail(pts: PackedVector2Array, rect: Rect2) -> void:
	var pieces: Array = _clip_polyline(pts, PackedFloat32Array(), rect)
	for piece: Variant in pieces:
		var p: Dictionary = piece as Dictionary
		var clipped: PackedVector2Array = p["pts"] as PackedVector2Array
		if clipped.size() >= 2:
			_ribbon(flat_st, clipped, PackedFloat32Array(), -1.4, 1.4, RAIL_Y, Color(0.28, 0.26, 0.24))


# ---------------------------------------------------------------------------
# Footpaths, cycleways and plaza paths from OSM, drawn over parks and open land.
# ---------------------------------------------------------------------------

func _path_color(kind: int) -> Color:
	match kind:
		1:
			return Color(0.40, 0.35, 0.27)  # earth track
		2:
			return Color(0.36, 0.36, 0.35)  # cycleway
		3:
			return Color(0.47, 0.46, 0.43)      # steps
		4:
			return Color(0.46, 0.44, 0.41)      # paved plaza
		_:
			return Color(0.50, 0.49, 0.46)      # footway


func _build_path(entry: Dictionary, rect: Rect2) -> void:
	var raw: PackedVector2Array = entry["poly"] as PackedVector2Array
	var kind: int = int(entry["kind"])
	var width: float = float(entry["width"])
	var color: Color = _path_color(kind)
	var pieces: Array = _clip_polyline(raw, PackedFloat32Array(), rect)
	for piece: Variant in pieces:
		var p: Dictionary = piece as Dictionary
		var pts: PackedVector2Array = p["pts"] as PackedVector2Array
		if pts.size() >= 2:
			_ribbon(flat_st, pts, PackedFloat32Array(), -width * 0.5, width * 0.5, PATH_Y, color)


# ---------------------------------------------------------------------------
# Street barriers: timber and metal fences, masonry walls, hedges and guard
# rails from OSM. Geometry merges into the flat surface and nearby chunks get
# thin box colliders so the car can crash into fences and walls.
# ---------------------------------------------------------------------------

## True when p lies on a drivable carriageway (plus a small margin), where no
## fence, wall, hedge, guard rail or park kerb may stand.
func _on_road(p: Vector2, margin: float) -> bool:
	var hit: Dictionary = _world.nearest_road(p, 16.0)
	if hit.is_empty():
		return false
	var road: RoadData = hit["road"] as RoadData
	return float(hit["distance"]) < road.width * 0.5 + margin


## True when the whole piece from a to b is clear of every carriageway.
func _piece_clear_of_road(a: Vector2, b: Vector2, margin: float) -> bool:
	if _on_road(a, margin) or _on_road(b, margin):
		return false
	return not _on_road((a + b) * 0.5, margin)


func _build_barrier(entry: Dictionary, rect: Rect2, chunk_rect: Rect2) -> void:
	var raw: PackedVector2Array = entry["poly"] as PackedVector2Array
	var kind: int = int(entry["kind"])
	var height: float = float(entry["height"])
	var pieces: Array = _clip_polyline(raw, PackedFloat32Array(), rect.grow(0.75))
	for piece: Variant in pieces:
		var p: Dictionary = piece as Dictionary
		var pts: PackedVector2Array = p["pts"] as PackedVector2Array
		for i in range(1, pts.size()):
			var a: Vector2 = pts[i - 1]
			var b: Vector2 = pts[i]
			var seg: float = a.distance_to(b)
			if seg < 0.25:
				continue
			# Some OSM fences, walls and hedges cross carriageways. Split long
			# pieces and drop every part that lands on a road, so nothing stands
			# in the middle of a street or blocks a lane.
			var steps: int = maxi(1, int(ceilf(seg / 1.5)))
			for s in range(steps):
				var p0: Vector2 = a.lerp(b, float(s) / float(steps))
				var p1: Vector2 = a.lerp(b, float(s + 1) / float(steps))
				if not _piece_clear_of_road(p0, p1, 0.5):
					continue
				_build_barrier_segment(p0, p1, p0.distance_to(p1), kind, height, chunk_rect)


func _build_barrier_segment(
	a: Vector2, b: Vector2, seg: float, kind: int, data_height: float, chunk_rect: Rect2
) -> void:
	const DEFAULT_HEIGHTS: Array[float] = [1.15, 1.25, 1.10, 0.80, 1.35]
	var h: float = clampf(data_height if data_height > 0.1 else DEFAULT_HEIGHTS[clampi(kind, 0, 4)], 0.55, 3.2)
	var dir: Vector2 = (b - a) / seg
	var mid: Vector2 = (a + b) * 0.5
	var seed_v: float = _hash01(a * 0.37 + b * 0.61 + Vector2(3.7, 8.1))
	var col: Color
	var thickness: float = 0.20
	match kind:
		1:
			# Masonry wall with a pale cap course.
			var wall_cols: Array[Color] = [
				Color(0.48, 0.28, 0.21), Color(0.62, 0.55, 0.43),
				Color(0.50, 0.50, 0.47), Color(0.36, 0.25, 0.20), Color(0.33, 0.35, 0.37),
			]
			col = wall_cols[int(seed_v * 5.0) % 5]
			thickness = 0.30
			_barrier_box(a, b, 0.28, 0.0, h, col)
			_barrier_box(a, b, 0.38, h, h + 0.08, col.lightened(0.22))
		2:
			# Clipped hedge: two stacked rounded courses of foliage.
			col = Color(0.11, 0.22, 0.10).lerp(Color(0.19, 0.32, 0.14), seed_v)
			thickness = 0.78
			_barrier_box(a, b, 0.82, 0.0, h * 0.86, col)
			_barrier_box(a, b, 0.62, h * 0.82, h, col.lightened(0.13))
		3:
			# Galvanised guard rail: posts and a corrugated beam.
			col = Color(0.56, 0.58, 0.60).lerp(Color(0.42, 0.44, 0.46), seed_v)
			thickness = 0.18
			_barrier_posts(a, b, dir, seg, 2.5, 0.08, 0.0, h + 0.05, col.darkened(0.12))
			_barrier_box(a, b, 0.09, h - 0.32, h - 0.08, col)
			_barrier_box(a, b, 0.06, h - 0.55, h - 0.45, col.darkened(0.18))
		4:
			# Metal fence / gate: posts, top and mid rails, vertical bars.
			var metal_cols: Array[Color] = [Color(0.08, 0.09, 0.10), Color(0.10, 0.20, 0.14), Color(0.34, 0.36, 0.38)]
			col = metal_cols[int(seed_v * 3.0) % 3]
			thickness = 0.14
			_barrier_posts(a, b, dir, seg, 2.2, 0.07, 0.0, h, col)
			_barrier_box(a, b, 0.05, h - 0.12, h - 0.03, col)
			_barrier_box(a, b, 0.04, h * 0.5 - 0.03, h * 0.5 + 0.03, col)
			var bar_n: int = maxi(1, int(seg / 0.62))
			for k in range(bar_n):
				var t: float = (float(k) + 0.5) / float(bar_n)
				var bp: Vector2 = a.lerp(b, t)
				_barrier_box(bp - dir * 0.018, bp + dir * 0.018, 0.03, 0.06, h - 0.08, col)
		_:
			# Timber fence: posts and three broad rails (cheap enough for iPad).
			var wood_cols: Array[Color] = [
				Color(0.74, 0.70, 0.60), Color(0.43, 0.31, 0.21),
				Color(0.83, 0.82, 0.78), Color(0.31, 0.25, 0.20), Color(0.48, 0.56, 0.47),
			]
			col = wood_cols[int(seed_v * 5.0) % 5]
			thickness = 0.20
			_barrier_posts(a, b, dir, seg, 2.8, 0.09, 0.0, h + 0.05, col.darkened(0.14))
			_barrier_box(a, b, 0.06, h * 0.30, h * 0.46, col.darkened(0.08))
			_barrier_box(a, b, 0.06, h * 0.70, h * 0.86, col.darkened(0.08))
	if chunk_rect.has_point(mid) and seg >= 0.8 and h >= 0.6:
		colliders.append({
			"center": Vector3(mid.x, h * 0.5, mid.y),
			"size": Vector3(thickness, h, seg),
			"yaw": atan2(dir.x, dir.y),
		})


func _barrier_posts(
	a: Vector2, b: Vector2, dir: Vector2, seg: float, spacing: float,
	size: float, y0: float, y1: float, color: Color
) -> void:
	var count: int = maxi(1, int(ceil(seg / spacing)))
	for k in range(count + 1):
		var p: Vector2 = a.lerp(b, float(k) / float(count))
		_barrier_box(p - dir * (size * 0.5), p + dir * (size * 0.5), size, y0, y1, color)


## Oriented low box between two ground points (walls, fence rails, hedges, posts).
func _barrier_box(a: Vector2, b: Vector2, thickness: float, y0: float, y1: float, color: Color) -> void:
	var edge: Vector2 = b - a
	if edge.length_squared() < 0.000001 or y1 <= y0:
		return
	var dir: Vector2 = edge.normalized()
	var off: Vector2 = Vector2(-dir.y, dir.x) * (thickness * 0.5)
	var p0: Vector2 = a + off
	var p1: Vector2 = b + off
	var p2: Vector2 = b - off
	var p3: Vector2 = a - off
	var side_a: Vector3 = Vector3(off.x, 0.0, off.y).normalized()
	var along: Vector3 = Vector3(dir.x, 0.0, dir.y)
	_flat_quad(Vector3(p0.x, y0, p0.y), Vector3(p1.x, y0, p1.y), Vector3(p1.x, y1, p1.y), Vector3(p0.x, y1, p0.y), color, side_a)
	_flat_quad(Vector3(p3.x, y0, p3.y), Vector3(p2.x, y0, p2.y), Vector3(p2.x, y1, p2.y), Vector3(p3.x, y1, p3.y), color, -side_a)
	_flat_quad(Vector3(p0.x, y0, p0.y), Vector3(p3.x, y0, p3.y), Vector3(p3.x, y1, p3.y), Vector3(p0.x, y1, p0.y), color, -along)
	_flat_quad(Vector3(p1.x, y0, p1.y), Vector3(p2.x, y0, p2.y), Vector3(p2.x, y1, p2.y), Vector3(p1.x, y1, p1.y), color, along)
	_flat_quad(Vector3(p0.x, y1, p0.y), Vector3(p1.x, y1, p1.y), Vector3(p2.x, y1, p2.y), Vector3(p3.x, y1, p3.y), color.lightened(0.07), Vector3.UP)


# ---------------------------------------------------------------------------
# Grass detail: low-poly tufts, wildflowers and shrubs in parks and cemeteries.
# ---------------------------------------------------------------------------

func _ground_spot_ok(p: Vector2, poly: PackedVector2Array, margin: float, road_clear: float) -> bool:
	if not Geometry2D.is_point_in_polygon(p, poly):
		return false
	if not Geometry2D.is_point_in_polygon(p + Vector2(margin, 0.0), poly) \
			or not Geometry2D.is_point_in_polygon(p - Vector2(margin, 0.0), poly) \
			or not Geometry2D.is_point_in_polygon(p + Vector2(0.0, margin), poly) \
			or not Geometry2D.is_point_in_polygon(p - Vector2(0.0, margin), poly):
		return false
	if _world.is_water(p):
		return false
	var hit: Dictionary = _world.nearest_road(p, road_clear + 9.0)
	if not hit.is_empty():
		var road: RoadData = hit["road"] as RoadData
		if float(hit["distance"]) < road.width * 0.5 + road_clear:
			return false
	return true


func _build_grass_detail(poly: PackedVector2Array, rect: Rect2) -> void:
	var gx0: int = int(floor(rect.position.x / GRASS_SPACING))
	var gx1: int = int(floor(rect.end.x / GRASS_SPACING))
	var gz0: int = int(floor(rect.position.y / GRASS_SPACING))
	var gz1: int = int(floor(rect.end.y / GRASS_SPACING))
	for gx in range(gx0, gx1 + 1):
		for gz in range(gz0, gz1 + 1):
			if _grass_tufts >= MAX_GRASS_TUFTS and _shrubs >= MAX_SHRUBS:
				return
			var h: float = _hash01(Vector2(float(gx) * 1.913 + 4.7, float(gz) * 2.371 + 9.3))
			var want_tuft: bool = h < GRASS_CHANCE and _grass_tufts < MAX_GRASS_TUFTS
			var want_shrub: bool = h > 1.0 - SHRUB_CHANCE and _shrubs < MAX_SHRUBS
			if not want_tuft and not want_shrub:
				continue
			var jx: float = _hash01(Vector2(float(gx) * 0.713 + 11.3, float(gz) * 1.917 + 3.9)) - 0.5
			var jz: float = _hash01(Vector2(float(gx) * 1.531 + 17.7, float(gz) * 0.611 + 23.2)) - 0.5
			var p: Vector2 = Vector2(
				(float(gx) + 0.5 + jx * 0.82) * GRASS_SPACING,
				(float(gz) + 0.5 + jz * 0.82) * GRASS_SPACING
			)
			if not rect.has_point(p):
				continue
			if want_shrub:
				if _ground_spot_ok(p, poly, 0.9, 1.2):
					_add_shrub(p)
					_shrubs += 1
			elif want_tuft:
				if _ground_spot_ok(p, poly, 0.35, 0.7):
					_add_grass_tuft(p)
					_grass_tufts += 1


func _add_grass_tuft(p: Vector2) -> void:
	var base_y: float = GREEN_Y + 0.005
	var seed_v: float = _hash01(p * 0.77 + Vector2(2.1, 5.3))
	var tuft_h: float = 0.26 + seed_v * 0.34
	var col: Color = Color(0.19, 0.31, 0.12).lerp(Color(0.35, 0.40, 0.16), _hash01(p * 0.41 + Vector2(7.2, 1.9)))
	var lit: Color = col.lightened(0.15)
	var blades: int = 4
	for k in range(blades):
		var ang: float = TAU * float(k) / float(blades) + _hash01(p + Vector2(float(k) * 3.1, 1.7)) * 1.4
		var dir: Vector2 = Vector2(cos(ang), sin(ang))
		var side: Vector2 = Vector2(-dir.y, dir.x) * (0.055 + _hash01(p + Vector2(float(k) * 1.3, 4.2)) * 0.045)
		var lean: Vector2 = dir * (0.05 + _hash01(p + Vector2(float(k) * 2.7, 8.8)) * 0.12)
		var height: float = tuft_h * (0.72 + _hash01(p + Vector2(float(k) * 4.9, 2.6)) * 0.42)
		var p0: Vector3 = Vector3(p.x - side.x, base_y, p.y - side.y)
		var p1: Vector3 = Vector3(p.x + side.x, base_y, p.y + side.y)
		var tip: Vector3 = Vector3(p.x + lean.x, base_y + height, p.y + lean.y)
		_flat_tri(p0, p1, tip, col if k % 2 == 0 else lit, Vector3(dir.x, 0.55, dir.y))
	# Some tufts carry tiny wildflower heads.
	if seed_v > 0.80:
		var fcol: Color = Color(0.90, 0.86, 0.72) if seed_v < 0.90 else Color(0.92, 0.78, 0.34)
		var fy: float = base_y + tuft_h + 0.03
		var r: float = 0.055
		var c: Vector3 = Vector3(p.x, fy, p.y)
		var ax: Vector3 = Vector3(r, 0.0, 0.0)
		var az: Vector3 = Vector3(0.0, 0.0, r)
		_flat_tri(c - ax, c + az, c + ax, fcol, Vector3.UP)
		_flat_tri(c - ax, c - az, c + ax, fcol, Vector3.UP)


func _add_shrub(p: Vector2) -> void:
	var seed_v: float = _hash01(p * 0.63 + Vector2(1.9, 6.4))
	var r: float = 0.46 + seed_v * 0.34
	var h: float = 0.40 + _hash01(p * 0.47 + Vector2(5.2, 3.1)) * 0.32
	var col: Color = Color(0.09, 0.21, 0.10).lerp(Color(0.18, 0.30, 0.13), seed_v)
	var base_y: float = GREEN_Y + 0.01
	var sides: int = 5
	var top: Vector3 = Vector3(p.x, base_y + h, p.y)
	var mid_y: float = base_y + h * 0.42
	for k in range(sides):
		var a0: float = TAU * float(k) / float(sides) + 0.3
		var a1: float = TAU * float(k + 1) / float(sides) + 0.3
		var d0: Vector2 = Vector2(cos(a0), sin(a0))
		var d1: Vector2 = Vector2(cos(a1), sin(a1))
		var l0: Vector3 = Vector3(p.x + d0.x * r, base_y, p.y + d0.y * r)
		var l1: Vector3 = Vector3(p.x + d1.x * r, base_y, p.y + d1.y * r)
		var m0: Vector3 = Vector3(p.x + d0.x * r * 0.86, mid_y, p.y + d0.y * r * 0.86)
		var m1: Vector3 = Vector3(p.x + d1.x * r * 0.86, mid_y, p.y + d1.y * r * 0.86)
		var n: Vector3 = Vector3(d0.x + d1.x, 0.45, d0.y + d1.y)
		_flat_tri(l0, l1, m1, col, n)
		_flat_tri(l0, m1, m0, col, n)
		_flat_tri(m0, m1, top, col.lightened(0.12), n)


# ---------------------------------------------------------------------------
# Street lamps: slim poles on the footpath edge with a short arm over the road,
# a small lamp head and a warm additive pool of light on the carriageway. The
# pole, arm and head live in the flat surface; the lamp lens and the road pool
# live in the additive glow surface (faded out by day in the shader). Both
# merge into the chunk mesh, so lamps add no per-lamp draw calls and no real
# lights; a chunk with lamps draws one extra additive surface.
# ---------------------------------------------------------------------------

## Roadworks sites: a fixed handful of streets (picked by road index, so
## the site is at the same world spot in every chunk) get a tapering line
## of traffic cones and a striped barrier closing the left lane.
func _build_roadworks(road: RoadData, road_index: int, half: float, lift: float, chunk_rect: Rect2) -> void:
	if road.is_bridge or not road.is_drivable():
		return
	if road.road_class < 2 or road.road_class > 5 or road.length < 60.0:
		return
	if _hash01(Vector2(float(road_index) * 3.71, 9.4)) > 0.09:
		return
	var target: float = road.length * lerpf(0.12, 0.78, _hash01(Vector2(float(road_index) * 1.37, 2.9)))
	var walked: float = 0.0
	for i in range(1, road.points.size()):
		var a: Vector2 = road.points[i - 1]
		var b: Vector2 = road.points[i]
		var seg: float = a.distance_to(b)
		if seg < 0.001:
			continue
		if walked + seg >= target:
			var dir: Vector2 = (b - a) / seg
			var centre: Vector2 = a + dir * (target - walked)
			if chunk_rect.has_point(centre) and not _world.on_other_road(centre, road, 1.2):
				_add_roadworks_site(centre, dir, half, lift, chunk_rect)
			return
		walked += seg


## Cone taper closing in from the left edge, plus a striped barrier at the
## head of the works propped up by two more cones.
func _add_roadworks_site(centre: Vector2, dir: Vector2, half: float, lift: float, chunk_rect: Rect2) -> void:
	var nrm: Vector2 = Vector2(-dir.y, dir.x)
	var y: float = lift + 0.01
	for k in range(5):
		var along: float = -7.0 + float(k) * 3.0
		var lat: float = -(half - 0.5) + float(k) * 0.55
		var p: Vector2 = centre + dir * along + nrm * lat
		if chunk_rect.has_point(p):
			_add_traffic_cone(p, y)
	var bp: Vector2 = centre + dir * 6.5 + nrm * (-(half - 0.5) + 1.1)
	if chunk_rect.has_point(bp):
		_add_barrier(bp, dir, nrm, y)
		_add_traffic_cone(bp - dir * 1.15, y)
		_add_traffic_cone(bp + dir * 1.15, y)


## One traffic cone: orange frustum stack with a white band on a square base.
func _add_traffic_cone(p: Vector2, y: float) -> void:
	var orange: Color = Color(0.92, 0.38, 0.08)
	var white: Color = Color(0.92, 0.92, 0.90)
	var sides: int = 8
	for k in range(sides):
		var a0: float = TAU * float(k) / float(sides)
		var a1: float = TAU * float(k + 1) / float(sides)
		var d0: Vector2 = Vector2(cos(a0), sin(a0))
		var d1: Vector2 = Vector2(cos(a1), sin(a1))
		var n: Vector3 = Vector3(d0.x + d1.x, 0.35, d0.y + d1.y).normalized()
		var b0 := Vector3(p.x + d0.x * 0.17, y, p.y + d0.y * 0.17)
		var b1 := Vector3(p.x + d1.x * 0.17, y, p.y + d1.y * 0.17)
		var m0 := Vector3(p.x + d0.x * 0.115, y + 0.30, p.y + d0.y * 0.115)
		var m1 := Vector3(p.x + d1.x * 0.115, y + 0.30, p.y + d1.y * 0.115)
		var w0 := Vector3(p.x + d0.x * 0.092, y + 0.52, p.y + d0.y * 0.092)
		var w1 := Vector3(p.x + d1.x * 0.092, y + 0.52, p.y + d1.y * 0.092)
		var t0 := Vector3(p.x + d0.x * 0.045, y + 0.72, p.y + d0.y * 0.045)
		var t1 := Vector3(p.x + d1.x * 0.045, y + 0.72, p.y + d1.y * 0.045)
		_flat_tri(b0, b1, m1, orange, n)
		_flat_tri(b0, m1, m0, orange, n)
		_flat_tri(m0, m1, w1, white, n)
		_flat_tri(m0, w1, w0, white, n)
		_flat_tri(w0, w1, t1, orange, n)
		_flat_tri(w0, t1, t0, orange, n)
	_cone_base_plate(p, y, orange)
	_cones += 1


func _cone_base_plate(p: Vector2, y: float, color: Color) -> void:
	var sz: float = 0.26
	_flat_tri(Vector3(p.x - sz, y, p.y - sz), Vector3(p.x + sz, y, p.y - sz), Vector3(p.x + sz, y, p.y + sz), color, Vector3.UP)
	_flat_tri(Vector3(p.x - sz, y, p.y - sz), Vector3(p.x + sz, y, p.y + sz), Vector3(p.x - sz, y, p.y + sz), color, Vector3.UP)


## Striped roadworks barrier plank (2.2 m), both faces painted.
func _add_barrier(c: Vector2, dir: Vector2, nrm: Vector2, y: float) -> void:
	var h: float = 0.55
	var n3: Vector3 = Vector3(nrm.x, 0.0, nrm.y)
	for k in range(4):
		var t0: float = lerpf(-1.1, 1.1, float(k) / 4.0)
		var t1: float = lerpf(-1.1, 1.1, float(k + 1) / 4.0)
		var col: Color = Color(0.92, 0.40, 0.08) if k % 2 == 0 else Color(0.92, 0.92, 0.90)
		var p0: Vector2 = c + dir * t0
		var p1: Vector2 = c + dir * t1
		_flat_quad(Vector3(p0.x, y + h, p0.y), Vector3(p1.x, y + h, p1.y), Vector3(p1.x, y + h * 0.45, p1.y), Vector3(p0.x, y + h * 0.45, p0.y), col, n3)
		_flat_quad(Vector3(p1.x, y + h, p1.y), Vector3(p0.x, y + h, p0.y), Vector3(p0.x, y + h * 0.45, p0.y), Vector3(p1.x, y + h * 0.45, p1.y), col, -n3)


## Raised cat's-eye reflectors: warm-white studs down the centre line every
## 9 m and amber studs along both edges every 18 m. They live in the
## additive glow layer, so they only shine after dark and cost no extra
## draw calls. Studs inside junctions are skipped (they would sit in the
## crossing traffic), as are bridges and minor lanes.
func _build_catseyes(pieces: Array, road: RoadData, half: float, lift: float, chunk_rect: Rect2) -> void:
	if road.is_bridge or not road.is_drivable():
		return
	if road.road_class < 3 or road.road_class > 5 or road.width < 4.6:
		return
	var y: float = lift + 0.016
	var dist: float = CATSEYE_SPACING * 0.5
	var edge_dist: float = CATSEYE_EDGE_SPACING * 0.5
	for piece: Variant in pieces:
		var pts: PackedVector2Array = (piece as Dictionary)["pts"] as PackedVector2Array
		for i in range(1, pts.size()):
			var a: Vector2 = pts[i - 1]
			var b: Vector2 = pts[i]
			var seg: float = a.distance_to(b)
			if seg < 0.001:
				continue
			var dir: Vector2 = (b - a) / seg
			var nrm: Vector2 = Vector2(-dir.y, dir.x)
			while dist <= seg:
				var p: Vector2 = a + dir * dist
				dist += CATSEYE_SPACING
				if not chunk_rect.has_point(p):
					continue
				if _world.on_other_road(p, road, 0.9):
					continue
				_add_cateye(p, dir, nrm, y, Color(1.0, 0.93, 0.72, 0.85))
			dist -= seg
			while edge_dist <= seg:
				var ep: Vector2 = a + dir * edge_dist
				edge_dist += CATSEYE_EDGE_SPACING
				for side: float in [-1.0, 1.0]:
					var epos: Vector2 = ep + nrm * side * (half - 0.42)
					if not chunk_rect.has_point(epos):
						continue
					if _world.on_other_road(epos, road, 0.55):
						continue
					_add_cateye(epos, dir, nrm, y, Color(1.0, 0.68, 0.26, 0.7))
			edge_dist -= seg


## One flat reflector stud (0.34 x 0.17 m) aligned with the road direction.
func _add_cateye(p: Vector2, dir: Vector2, nrm: Vector2, y: float, color: Color) -> void:
	var along: Vector2 = dir * 0.17
	var across: Vector2 = nrm * 0.085
	var c0: Vector2 = p - along - across
	var c1: Vector2 = p + along - across
	var c2: Vector2 = p + along + across
	var c3: Vector2 = p - along + across
	_glow_quad(Vector3(c0.x, y, c0.y), Vector3(c1.x, y, c1.y), Vector3(c2.x, y, c2.y), Vector3(c3.x, y, c3.y), color, Vector3.UP)
	_catseyes += 1


func _build_street_lamps(pieces: Array, road: RoadData, half: float, lift: float, chunk_rect: Rect2) -> void:
	if _street_lamps >= MAX_STREET_LAMPS:
		return
	for piece: Variant in pieces:
		var pts: PackedVector2Array = (piece as Dictionary)["pts"] as PackedVector2Array
		for i in range(1, pts.size()):
			if _street_lamps >= MAX_STREET_LAMPS:
				return
			var a: Vector2 = pts[i - 1]
			var b: Vector2 = pts[i]
			var seg: float = a.distance_to(b)
			if seg < 6.0:
				continue
			var dir: Vector2 = (b - a) / seg
			var nrm: Vector2 = Vector2(-dir.y, dir.x)
			var slots: int = maxi(1, int(seg / LAMP_SPACING))
			for k in range(slots):
				if _street_lamps >= MAX_STREET_LAMPS:
					return
				var t: float = (float(k) + 0.5) / float(slots)
				var mid: Vector2 = a.lerp(b, t)
				# About three slots in five get a lamp, with the side picked from
				# the world position so every rebuild (and both chunk edges) agrees.
				if _hash01(mid * 0.37 + Vector2(8.3, 4.1)) > LAMP_CHANCE:
					continue
				var side: float = 1.0 if _hash01(mid * 0.53 + Vector2(2.7, 6.9)) > 0.5 else -1.0
				var p: Vector2 = mid + nrm * side * (half + 0.42)
				if not chunk_rect.has_point(p):
					continue
				if _world.is_water(p) or _world.on_other_road(p, road, 0.4):
					continue
				_add_street_lamp(p, dir, nrm, side, lift)
				_street_lamps += 1


func _add_street_lamp(p: Vector2, dir: Vector2, nrm: Vector2, side: float, lift: float) -> void:
	const METAL: Color = Color(0.15, 0.16, 0.18)
	const METAL_HI: Color = Color(0.21, 0.22, 0.24)
	var toward: Vector2 = -nrm * side
	var base_y: float = WALK_Y
	var top_y: float = base_y + LAMP_HEIGHT
	# Pole: slim square steel post on the footpath edge.
	_lamp_post(p, base_y, top_y, 0.075, METAL)
	# Arm reaching over the carriageway and the lamp head at its end.
	var arm_tip: Vector2 = p + toward * LAMP_ARM
	var arm_y: float = top_y - 0.06
	_lamp_bar(p, arm_tip, arm_y, 0.06, 0.055, METAL_HI)
	var head_c: Vector2 = arm_tip + toward * 0.10
	# Head centre sits so its top edge overlaps the arm's underside (no gap).
	_lamp_bar(head_c - toward * 0.34, head_c + toward * 0.34, arm_y - 0.105, 0.15, 0.06, Color(0.20, 0.21, 0.23))
	# Glowing lens under the head (additive, night only).
	var lens_y: float = arm_y - 0.17
	var hs: Vector2 = Vector2(-toward.y, toward.x)
	var lens_col: Color = Color(1.0, 0.88, 0.62, 1.0)
	var l0: Vector2 = head_c - toward * 0.27 - hs * 0.11
	var l1: Vector2 = head_c + toward * 0.27 - hs * 0.11
	var l2: Vector2 = head_c + toward * 0.27 + hs * 0.11
	var l3: Vector2 = head_c - toward * 0.27 + hs * 0.11
	_glow_quad(Vector3(l0.x, lens_y, l0.y), Vector3(l1.x, lens_y, l1.y), Vector3(l2.x, lens_y, l2.y), Vector3(l3.x, lens_y, l3.y), lens_col, Vector3.DOWN)
	# Warm pool of light on the road under the head: an ellipse fan whose alpha
	# fades to zero at the rim, so the additive light has no hard edge.
	var pool_c: Vector2 = arm_tip + toward * 0.2
	var pool_y: float = lift + 0.024
	_glow_pool(Vector3(pool_c.x, pool_y, pool_c.y), dir, toward, LAMP_POOL_ALONG, LAMP_POOL_ACROSS,
		Color(1.0, 0.80, 0.52, 0.40), Color(1.0, 0.80, 0.52, 0.16), Color(1.0, 0.80, 0.52, 0.0))
	# The pole is solid: a car that hits it stops.
	colliders.append({
		"center": Vector3(p.x, base_y + LAMP_HEIGHT * 0.5, p.y),
		"size": Vector3(0.18, LAMP_HEIGHT, 0.18),
		"yaw": 0.0,
	})


func _lamp_post(p: Vector2, y0: float, y1: float, r: float, color: Color) -> void:
	var c: Array[Vector2] = [p + Vector2(-r, -r), p + Vector2(r, -r), p + Vector2(r, r), p + Vector2(-r, r)]
	for e in range(4):
		var a: Vector2 = c[e]
		var b: Vector2 = c[(e + 1) % 4]
		var out_n: Vector3 = Vector3(a.x + b.x - 2.0 * p.x, 0.0, a.y + b.y - 2.0 * p.y).normalized()
		_flat_quad(Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y), color, out_n)


## Horizontal square bar from `a` to `b`, centred at height `y`.
func _lamp_bar(a: Vector2, b: Vector2, y: float, half_w: float, half_h: float, color: Color) -> void:
	var d: Vector2 = b - a
	if d.length_squared() < 0.0001:
		return
	var across: Vector2 = Vector2(-d.y, d.x).normalized()
	var side: Vector2 = across * half_w
	var a0: Vector2 = a - side
	var a1: Vector2 = a + side
	var b0: Vector2 = b - side
	var b1: Vector2 = b + side
	var yb: float = y - half_h
	var yt: float = y + half_h
	_flat_quad(Vector3(a0.x, yt, a0.y), Vector3(a1.x, yt, a1.y), Vector3(b1.x, yt, b1.y), Vector3(b0.x, yt, b0.y), color, Vector3.UP)
	_flat_quad(Vector3(a0.x, yb, a0.y), Vector3(a1.x, yb, a1.y), Vector3(b1.x, yb, b1.y), Vector3(b0.x, yb, b0.y), color.darkened(0.2), Vector3.DOWN)
	var out_n: Vector3 = Vector3(across.x, 0.0, across.y)
	_flat_quad(Vector3(a1.x, yb, a1.y), Vector3(b1.x, yb, b1.y), Vector3(b1.x, yt, b1.y), Vector3(a1.x, yt, a1.y), color, out_n)
	_flat_quad(Vector3(a0.x, yb, a0.y), Vector3(b0.x, yb, b0.y), Vector3(b0.x, yt, b0.y), Vector3(a0.x, yt, a0.y), color, -out_n)


func _glow_tri(a: Vector3, ca: Color, b: Vector3, cb: Color, c: Vector3, cc: Color, normal: Vector3) -> void:
	_tris_glow += 1
	glow_st.set_color(ca)
	glow_st.set_normal(normal)
	glow_st.set_uv(Vector2.ZERO)
	glow_st.add_vertex(a)
	glow_st.set_color(cb)
	glow_st.set_normal(normal)
	glow_st.set_uv(Vector2.ZERO)
	glow_st.add_vertex(b)
	glow_st.set_color(cc)
	glow_st.set_normal(normal)
	glow_st.set_uv(Vector2.ZERO)
	glow_st.add_vertex(c)


func _glow_quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, normal: Vector3) -> void:
	_glow_tri(a, color, b, color, c, color, normal)
	_glow_tri(a, color, c, color, d, color, normal)


## Fading ellipse of light on the road: centre (full tint), half-radius ring and
## rim (alpha 0). 12 segments, 36 triangles.
func _glow_pool(center: Vector3, along: Vector2, across: Vector2, along_r: float, across_r: float, c_center: Color, c_mid: Color, c_edge: Color) -> void:
	var segs: int = 12
	var ring0: Array[Vector3] = []
	var ring1: Array[Vector3] = []
	for k in range(segs):
		var ang: float = TAU * float(k) / float(segs)
		var off: Vector2 = along * (sin(ang) * along_r) + across * (cos(ang) * across_r)
		ring0.append(Vector3(center.x + off.x * 0.5, center.y, center.z + off.y * 0.5))
		ring1.append(Vector3(center.x + off.x, center.y, center.z + off.y))
	for k in range(segs):
		var k1: int = (k + 1) % segs
		_glow_tri(center, c_center, ring0[k], c_mid, ring0[k1], c_mid, Vector3.UP)
		_glow_tri(ring0[k], c_mid, ring1[k], c_edge, ring1[k1], c_edge, Vector3.UP)
		_glow_tri(ring0[k], c_mid, ring1[k1], c_edge, ring0[k1], c_mid, Vector3.UP)


# ---------------------------------------------------------------------------
# Trees: parks and cemeteries get scattered low-poly trees, and residential
# streets get small street trees on the footpath. Positions come from a
# deterministic world grid so they stay fixed between chunk rebuilds.
# ---------------------------------------------------------------------------

func _build_street_trees(pieces: Array, road: RoadData, chunk_rect: Rect2) -> void:
	if _street_trees >= MAX_STREET_TREES:
		return
	var half: float = road.width * 0.5
	for piece: Variant in pieces:
		var pts: PackedVector2Array = (piece as Dictionary)["pts"] as PackedVector2Array
		for i in range(1, pts.size()):
			if _street_trees >= MAX_STREET_TREES:
				return
			var a: Vector2 = pts[i - 1]
			var b: Vector2 = pts[i]
			var seg: float = a.distance_to(b)
			if seg < 5.0:
				continue
			var dir: Vector2 = (b - a) / seg
			var nrm: Vector2 = Vector2(-dir.y, dir.x)
			var slots: int = maxi(1, int(seg / 24.0))
			for k in range(slots):
				if _street_trees >= MAX_STREET_TREES:
					return
				var t: float = (float(k) + 0.5) / float(slots)
				var mid: Vector2 = a.lerp(b, t)
				var hsh: float = _hash01(mid * 0.31 + Vector2(5.7, 2.3))
				if hsh > 0.34:
					continue
				var side: float = 1.0 if _hash01(mid * 0.57 + Vector2(1.1, 9.4)) > 0.5 else -1.0
				var p: Vector2 = mid + nrm * side * (half + 0.72)
				if not chunk_rect.has_point(p):
					continue
				if _world.is_water(p):
					continue
				var scale_mul: float = 0.58 + _hash01(p * 0.69 + Vector2(3.3, 7.1)) * 0.20
				_add_tree(p, scale_mul, WALK_Y - 0.03)
				_street_trees += 1

func _build_trees(poly: PackedVector2Array, rect: Rect2, data: Dictionary) -> void:
	var count: int = 0
	var checks: int = 0
	# Prefilter the chunk's paths to those that can possibly fall near this
	# green, once, instead of rescanning every path for every candidate
	# tree (that scan dominated chunk build times in park-heavy areas).
	var glo: Vector2 = poly[0]
	var ghi: Vector2 = poly[0]
	for pt: Vector2 in poly:
		glo = glo.min(pt)
		ghi = ghi.max(pt)
	var near_paths: Array = []
	for idx: Variant in data.get("paths", []) as Array:
		var pe: Dictionary = _world.paths[int(idx)] as Dictionary
		var pp: PackedVector2Array = pe["poly"] as PackedVector2Array
		if pp.size() < 2:
			continue
		var plo: Vector2 = pp[0]
		var phi: Vector2 = pp[0]
		for pt2: Vector2 in pp:
			plo = plo.min(pt2)
			phi = phi.max(pt2)
		var dist: float = float(pe["width"]) * 0.5 + 1.0
		var pb: Rect2 = Rect2(plo, phi - plo).grow(dist)
		if pb.intersects(Rect2(glo, ghi - glo)):
			near_paths.append([pp, dist, pb])
	var gx0: int = int(floor(rect.position.x / TREE_SPACING))
	var gx1: int = int(floor(rect.end.x / TREE_SPACING))
	var gz0: int = int(floor(rect.position.y / TREE_SPACING))
	var gz1: int = int(floor(rect.end.y / TREE_SPACING))
	for gx in range(gx0, gx1 + 1):
		for gz in range(gz0, gz1 + 1):
			var chance: float = _hash01(Vector2(float(gx) * 1.371 + 3.7, float(gz) * 2.113 + 9.1))
			if chance > TREE_CHANCE:
				continue
			var jx: float = _hash01(Vector2(float(gx) * 0.713 + 41.3, float(gz) * 1.917 + 17.9)) - 0.5
			var jz: float = _hash01(Vector2(float(gx) * 1.531 + 7.7, float(gz) * 0.611 + 63.2)) - 0.5
			var p: Vector2 = Vector2(
				(float(gx) + 0.5 + jx * 0.72) * TREE_SPACING,
				(float(gz) + 0.5 + jz * 0.72) * TREE_SPACING
			)
			if not rect.has_point(p):
				continue
			checks += 1
			if checks > 280:
				return
			if not _tree_spot_ok(p, poly, near_paths):
				continue
			_add_tree(p)
			count += 1
			if count >= MAX_TREES_PER_CHUNK:
				return


## Low concrete kerb along the edge of a park, garden or cemetery (kinds 7
## and 5). The strip sits inside the grass polygon, so a car has to climb it
## to get into the park. It is open where a path enters the park and where the
## edge meets water.
func _build_kerb(poly: PackedVector2Array, rect: Rect2, data: Dictionary) -> void:
	var n: int = poly.size()
	if n < 3:
		return
	var lo: Vector2 = poly[0]
	var hi: Vector2 = poly[0]
	for pt: Vector2 in poly:
		lo.x = minf(lo.x, pt.x)
		lo.y = minf(lo.y, pt.y)
		hi.x = maxf(hi.x, pt.x)
		hi.y = maxf(hi.y, pt.y)
	if not Rect2(lo, hi - lo).grow(KERB_WIDTH + 1.0).intersects(rect):
		return
	var area: float = _signed_area(poly)
	if absf(area) < 0.01:
		return
	var sgn: float = 1.0 if area > 0.0 else -1.0
	var clip_rect: Rect2 = rect.grow(KERB_WIDTH)
	for i in range(n):
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % n]
		var e: Vector2 = b - a
		var el: float = e.length()
		if el < 0.25:
			continue
		var d: Vector2 = e / el
		var inward: Vector2 = Vector2(-d.y * sgn, d.x * sgn)
		var seg: Array = _clip_segment(a, b, clip_rect)
		if seg.size() < 2:
			continue
		var ca: Vector2 = seg[0] as Vector2
		var cb: Vector2 = seg[1] as Vector2
		if ca.distance_squared_to(cb) < 0.0001:
			continue
		# A park boundary often runs along the middle of a street. Split the
		# edge into short pieces and drop any piece on a carriageway, so no
		# kerb strip is ever drawn across a road.
		var elen: float = ca.distance_to(cb)
		var steps: int = maxi(1, int(ceilf(elen / 3.0)))
		for s in range(steps):
			var p0: Vector2 = ca.lerp(cb, float(s) / float(steps))
			var p1: Vector2 = ca.lerp(cb, float(s + 1) / float(steps))
			var mid: Vector2 = (p0 + p1) * 0.5
			if not _piece_clear_of_road(p0, p1, 0.9):
				continue
			var outside_pt: Vector2 = mid - inward * 0.9
			if _world.is_water(outside_pt):
				continue
			# keep park entrances open where a path crosses the boundary
			if _near_chunk_path(outside_pt, data, 0.9) or _near_chunk_path(mid - inward * 0.15, data, 0.3):
				continue
			var w: float = KERB_WIDTH
			var p0i: Vector2 = p0 + inward * w
			var p1i: Vector2 = p1 + inward * w
			var base_col: Color = KERB_COLOR.lerp(Color(0.52, 0.50, 0.47), _hash01(p0 * 0.23 + Vector2(2.7, 4.1)) * 0.6)
			var top_col: Color = base_col.lightened(0.12)
			# top face
			_flat_quad(
				Vector3(p0.x, KERB_Y, p0.y), Vector3(p1.x, KERB_Y, p1.y),
				Vector3(p1i.x, KERB_Y, p1i.y), Vector3(p0i.x, KERB_Y, p0i.y),
				top_col, Vector3.UP
			)
			# outer face toward the road or footpath, inner face toward the grass
			_flat_quad(
				Vector3(p0.x, 0.0, p0.y), Vector3(p1.x, 0.0, p1.y),
				Vector3(p1.x, KERB_Y, p1.y), Vector3(p0.x, KERB_Y, p0.y),
				base_col, Vector3(-inward.x, 0.0, -inward.y)
			)
			_flat_quad(
				Vector3(p0i.x, GREEN_Y, p0i.y), Vector3(p1i.x, GREEN_Y, p1i.y),
				Vector3(p1i.x, KERB_Y, p1i.y), Vector3(p0i.x, KERB_Y, p0i.y),
				base_col, Vector3(inward.x, 0.0, inward.y)
			)


## True when p lies on a footway, track or cycleway of this chunk.
func _near_chunk_path(p: Vector2, data: Dictionary, margin: float) -> bool:
	for idx: Variant in data.get("paths", []) as Array:
		var pe: Dictionary = _world.paths[int(idx)] as Dictionary
		var pp: PackedVector2Array = pe["poly"] as PackedVector2Array
		if _near_polyline(p, pp, float(pe["width"]) * 0.5 + margin):
			return true
	return false


func _near_polyline(p: Vector2, pts: PackedVector2Array, max_dist: float) -> bool:
	var max_sq: float = max_dist * max_dist
	for i in range(1, pts.size()):
		var a: Vector2 = pts[i - 1]
		var ab: Vector2 = pts[i] - a
		var l2: float = ab.length_squared()
		var t: float = clampf((p - a).dot(ab) / l2, 0.0, 1.0) if l2 > 0.000001 else 0.0
		if p.distance_squared_to(a + ab * t) <= max_sq:
			return true
	return false


func _tree_spot_ok(p: Vector2, poly: PackedVector2Array, near_paths: Array) -> bool:
	# keep a little clear of the park edge so canopies do not overhang roads or water
	if not Geometry2D.is_point_in_polygon(p, poly):
		return false
	if not Geometry2D.is_point_in_polygon(p + Vector2(TREE_EDGE, 0.0), poly) \
			or not Geometry2D.is_point_in_polygon(p - Vector2(TREE_EDGE, 0.0), poly) \
			or not Geometry2D.is_point_in_polygon(p + Vector2(0.0, TREE_EDGE), poly) \
			or not Geometry2D.is_point_in_polygon(p - Vector2(0.0, TREE_EDGE), poly):
		return false
	if _world.is_water(p):
		return false
	# no tree in the middle of a park path, so paths stay clear to walk and drive
	for near_v: Variant in near_paths:
		var near_a: Array = near_v as Array
		if (near_a[2] as Rect2).has_point(p) and _near_polyline(p, near_a[0] as PackedVector2Array, float(near_a[1])):
			return false
	var hit: Dictionary = _world.nearest_road(p, 16.0)
	if not hit.is_empty():
		var road: RoadData = hit["road"] as RoadData
		if float(hit["distance"]) < road.width * 0.5 + 2.6:
			return false
	return true


func _add_tree(p: Vector2, scale_mul: float = 1.0, base_y_override: float = -1.0) -> void:
	var conifer: bool = _hash01(p * 0.43 + Vector2(1.7, 6.1)) < 0.30
	var scale: float = (0.82 + _hash01(p * 0.37 + Vector2(5.1, 2.3)) * 0.42) * scale_mul
	var base_y: float = base_y_override if base_y_override >= 0.0 else GREEN_Y - 0.03
	var trunk_top: float = (1.35 if conifer else 2.0) * scale
	# Solid trunk so a car or a person hits the tree instead of passing through.
	var hit_h: float = maxf(trunk_top + 0.6, 1.5)
	colliders.append({
		"center": Vector3(p.x, base_y + hit_h * 0.5, p.y),
		"size": Vector3(0.52 * scale, hit_h, 0.52 * scale),
		"yaw": 0.0,
	})
	var trunk_col: Color = Color(0.26, 0.21, 0.16).lerp(Color(0.35, 0.30, 0.24), _hash01(p * 0.53 + Vector2(9.0, 1.0)))
	var trunk_r0: float = 0.20 * scale
	var trunk_r1: float = 0.12 * scale
	for k in range(4):
		var a0: float = TAU * float(k) / 4.0 + 0.4
		var a1: float = TAU * float(k + 1) / 4.0 + 0.4
		var d0: Vector2 = Vector2(cos(a0), sin(a0))
		var d1: Vector2 = Vector2(cos(a1), sin(a1))
		var v00: Vector3 = Vector3(p.x + d0.x * trunk_r0, base_y, p.y + d0.y * trunk_r0)
		var v10: Vector3 = Vector3(p.x + d1.x * trunk_r0, base_y, p.y + d1.y * trunk_r0)
		var v11: Vector3 = Vector3(p.x + d1.x * trunk_r1, trunk_top, p.y + d1.y * trunk_r1)
		var v01: Vector3 = Vector3(p.x + d0.x * trunk_r1, trunk_top, p.y + d0.y * trunk_r1)
		var nrm: Vector3 = Vector3(d0.x + d1.x, 0.0, d0.y + d1.y).normalized()
		_tri(flat_st, v00, v10, v11, nrm, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, trunk_col)
		_tri(flat_st, v00, v11, v01, nrm, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, trunk_col)

	var tint_g: float = _hash01(p * 0.61 + Vector2(3.3, 8.8))
	var leaf_low: Color
	var leaf_high: Color
	var lower_y: float
	var upper_y: float
	var lower_r: float
	var upper_r: float
	var apex_y: float
	if conifer:
		leaf_low = Color(0.11, 0.21, 0.13).lerp(Color(0.15, 0.27, 0.16), tint_g)
		leaf_high = leaf_low.lightened(0.12)
		lower_y = trunk_top - 0.25 * scale
		upper_y = trunk_top + 1.35 * scale
		lower_r = 1.30 * scale
		upper_r = 0.78 * scale
		apex_y = trunk_top + 3.90 * scale
	else:
		leaf_low = Color(0.17, 0.29, 0.13).lerp(Color(0.25, 0.36, 0.16), tint_g)
		leaf_high = leaf_low.lightened(0.16)
		lower_y = trunk_top - 0.20 * scale
		upper_y = trunk_top + 1.20 * scale
		lower_r = 0.95 * scale
		upper_r = 1.55 * scale
		apex_y = trunk_top + 3.35 * scale
	var top: Vector3 = Vector3(p.x, apex_y, p.y)
	var under: Vector3 = Vector3(p.x, lower_y - 0.12 * scale, p.y)
	var under_col: Color = leaf_low.darkened(0.35)
	var sides: int = 5
	for k in range(sides):
		var a0: float = TAU * float(k) / float(sides) + 0.25
		var a1: float = TAU * float(k + 1) / float(sides) + 0.25
		var d0: Vector2 = Vector2(cos(a0), sin(a0))
		var d1: Vector2 = Vector2(cos(a1), sin(a1))
		var l0: Vector3 = Vector3(p.x + d0.x * lower_r, lower_y, p.y + d0.y * lower_r)
		var l1: Vector3 = Vector3(p.x + d1.x * lower_r, lower_y, p.y + d1.y * lower_r)
		var m0: Vector3 = Vector3(p.x + d0.x * upper_r, upper_y, p.y + d0.y * upper_r)
		var m1: Vector3 = Vector3(p.x + d1.x * upper_r, upper_y, p.y + d1.y * upper_r)
		var n0: Vector3 = Vector3(d0.x, 0.45, d0.y).normalized()
		var n1: Vector3 = Vector3(d1.x, 0.45, d1.y).normalized()
		var ns: Vector3 = (n0 + n1).normalized()
		_tri(flat_st, l0, l1, m1, ns, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, leaf_low)
		_tri(flat_st, l0, m1, m0, ns, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, leaf_low)
		_tri(flat_st, m0, m1, top, (n0 * 0.6 + Vector3.UP).normalized(), Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, leaf_high)
		var u0v: Vector3 = Vector3(p.x + d0.x * lower_r * 0.94, lower_y, p.y + d0.y * lower_r * 0.94)
		var u1v: Vector3 = Vector3(p.x + d1.x * lower_r * 0.94, lower_y, p.y + d1.y * lower_r * 0.94)
		_tri(flat_st, under, u0v, u1v, Vector3.DOWN, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, under_col)
	if not conifer and _hash01(p * 0.83 + Vector2(9.1, 4.7)) < 0.62:
		# A second overlapping crown lobe breaks up the single-cone silhouette.
		var lobe_ang: float = _hash01(p * 0.71 + Vector2(4.4, 2.9)) * TAU
		var lobe_p: Vector2 = p + Vector2(cos(lobe_ang), sin(lobe_ang)) * (0.70 * scale)
		var lobe_col: Color = leaf_low.lerp(Color(0.21, 0.33, 0.15), 0.35)
		_add_canopy_lobe(lobe_p, lower_y + 0.55 * scale, 0.72 * scale,
			upper_y + 0.05 * scale, 1.05 * scale, apex_y - 0.50 * scale,
			lobe_col, lobe_col.lightened(0.14), 4)


func _add_canopy_lobe(
	p: Vector2, lower_y: float, lower_r: float, upper_y: float, upper_r: float,
	apex_y: float, leaf_low: Color, leaf_high: Color, sides: int
) -> void:
	var top: Vector3 = Vector3(p.x, apex_y, p.y)
	var under: Vector3 = Vector3(p.x, lower_y - 0.10, p.y)
	var under_col: Color = leaf_low.darkened(0.32)
	for k in range(sides):
		var a0: float = TAU * float(k) / float(sides) + 0.25
		var a1: float = TAU * float(k + 1) / float(sides) + 0.25
		var d0: Vector2 = Vector2(cos(a0), sin(a0))
		var d1: Vector2 = Vector2(cos(a1), sin(a1))
		var l0: Vector3 = Vector3(p.x + d0.x * lower_r, lower_y, p.y + d0.y * lower_r)
		var l1: Vector3 = Vector3(p.x + d1.x * lower_r, lower_y, p.y + d1.y * lower_r)
		var m0: Vector3 = Vector3(p.x + d0.x * upper_r, upper_y, p.y + d0.y * upper_r)
		var m1: Vector3 = Vector3(p.x + d1.x * upper_r, upper_y, p.y + d1.y * upper_r)
		var n0: Vector3 = Vector3(d0.x, 0.45, d0.y).normalized()
		var n1: Vector3 = Vector3(d1.x, 0.45, d1.y).normalized()
		var ns: Vector3 = (n0 + n1).normalized()
		_tri(flat_st, l0, l1, m1, ns, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, leaf_low)
		_tri(flat_st, l0, m1, m0, ns, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, leaf_low)
		_tri(flat_st, m0, m1, top, (n0 * 0.6 + Vector3.UP).normalized(), Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, leaf_high)
		var u0v: Vector3 = Vector3(p.x + d0.x * lower_r * 0.92, lower_y, p.y + d0.y * lower_r * 0.92)
		var u1v: Vector3 = Vector3(p.x + d1.x * lower_r * 0.92, lower_y, p.y + d1.y * lower_r * 0.92)
		_tri(flat_st, under, u0v, u1v, Vector3.DOWN, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, under_col)


# ---------------------------------------------------------------------------
# Low level helpers
# ---------------------------------------------------------------------------

func _tri(
	st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, normal: Vector3,
	ua: Vector2, ub: Vector2, uc: Vector2, color: Color
) -> void:
	if st == building_st:
		_tris_building += 1
	elif st == road_st:
		_tris_road += 1
	elif st == flat_st:
		_tris_flat += 1
	elif st == glow_st:
		_tris_glow += 1
	st.set_color(color)
	st.set_normal(normal)
	st.set_uv(ua)
	st.add_vertex(a)
	st.set_color(color)
	st.set_normal(normal)
	st.set_uv(ub)
	st.add_vertex(b)
	st.set_color(color)
	st.set_normal(normal)
	st.set_uv(uc)
	st.add_vertex(c)


func _quad(
	st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3,
	ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2, color: Color
) -> void:
	_tri(st, a, b, c, normal, ua, ub, uc, color)
	_tri(st, a, c, d, normal, ua, uc, ud, color)


func _commit() -> ArrayMesh:
	var mesh: ArrayMesh = ArrayMesh.new()
	var pairs: Array = [
		[road_st, WorldMaterials.road(), _tris_road],
		[flat_st, WorldMaterials.flat(), _tris_flat],
		[building_st, WorldMaterials.building(), _tris_building],
		[glow_st, WorldMaterials.glow(), _tris_glow],
	]
	for pair: Variant in pairs:
		var st: SurfaceTool = pair[0] as SurfaceTool
		if int(pair[2]) == 0:
			continue
		st.set_material(pair[1] as Material)
		st.commit(mesh)
	return mesh


func _ensure_ccw(poly: PackedVector2Array) -> PackedVector2Array:
	if _signed_area(poly) >= 0.0:
		return poly
	var rev: PackedVector2Array = PackedVector2Array(poly)
	rev.reverse()
	return rev


func _signed_area(poly: PackedVector2Array) -> float:
	var total: float = 0.0
	for i in range(poly.size()):
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % poly.size()]
		total += a.x * b.y - b.x * a.y
	return total * 0.5


func _hash01(p: Vector2) -> float:
	var h: float = sin(p.x * 12.9898 + p.y * 78.233) * 43758.5453
	return h - floor(h)


func _clip_segment(a: Vector2, b: Vector2, rect: Rect2) -> Array:
	# Liang-Barsky
	var t0: float = 0.0
	var t1: float = 1.0
	var dx: float = b.x - a.x
	var dz: float = b.y - a.y
	var checks: Array = [
		[-dx, a.x - rect.position.x],
		[dx, rect.end.x - a.x],
		[-dz, a.y - rect.position.y],
		[dz, rect.end.y - a.y],
	]
	for check: Variant in checks:
		var p: float = (check as Array)[0]
		var q: float = (check as Array)[1]
		if absf(p) < 0.000001:
			if q < 0.0:
				return []
		else:
			var r: float = q / p
			if p < 0.0:
				t0 = maxf(t0, r)
			else:
				t1 = minf(t1, r)
	if t0 > t1:
		return []
	return [
		Vector2(a.x + dx * t0, a.y + dz * t0),
		Vector2(a.x + dx * t1, a.y + dz * t1),
	]


func _seg_t(a: Vector2, b: Vector2, p: Vector2) -> float:
	var ab: Vector2 = b - a
	var l2: float = ab.length_squared()
	if l2 < 0.000001:
		return 0.0
	return clampf((p - a).dot(ab) / l2, 0.0, 1.0)


func _clip_polyline(pts: PackedVector2Array, ys: PackedFloat32Array, rect: Rect2) -> Array:
	var pieces: Array = []
	var current: PackedVector2Array = PackedVector2Array()
	var current_ys: PackedFloat32Array = PackedFloat32Array()
	var has_ys: bool = ys.size() == pts.size()
	for i in range(1, pts.size()):
		var a: Vector2 = pts[i - 1]
		var b: Vector2 = pts[i]
		var ya: float = ys[i - 1] if has_ys else 0.0
		var yb: float = ys[i] if has_ys else 0.0
		var seg: Array = _clip_segment(a, b, rect)
		if seg.is_empty():
			_flush_piece(pieces, current, current_ys, has_ys)
			current = PackedVector2Array()
			current_ys = PackedFloat32Array()
			continue
		var ca: Vector2 = seg[0]
		var cb: Vector2 = seg[1]
		if current.size() == 0:
			current.append(ca)
			current_ys.append(lerpf(ya, yb, _seg_t(a, b, ca)))
		elif current[current.size() - 1].distance_to(ca) > 0.05:
			_flush_piece(pieces, current, current_ys, has_ys)
			current = PackedVector2Array()
			current_ys = PackedFloat32Array()
			current.append(ca)
			current_ys.append(lerpf(ya, yb, _seg_t(a, b, ca)))
		current.append(cb)
		current_ys.append(lerpf(ya, yb, _seg_t(a, b, cb)))
	_flush_piece(pieces, current, current_ys, has_ys)
	return pieces


func _flush_piece(pieces: Array, current: PackedVector2Array, ys: PackedFloat32Array, has_ys: bool) -> void:
	if current.size() < 2:
		return
	pieces.append({"pts": current.duplicate(), "ys": ys.duplicate() if has_ys else PackedFloat32Array()})


func _clip_polygon(poly: PackedVector2Array, rect: Rect2) -> PackedVector2Array:
	var output: PackedVector2Array = PackedVector2Array(poly)
	var x0: float = rect.position.x
	var z0: float = rect.position.y
	var x1: float = rect.end.x
	var z1: float = rect.end.y
	output = _clip_poly_edge(output, func(p: Vector2) -> bool: return p.x >= x0, func(a: Vector2, b: Vector2) -> Vector2: return _ix_x(a, b, x0))
	output = _clip_poly_edge(output, func(p: Vector2) -> bool: return p.x <= x1, func(a: Vector2, b: Vector2) -> Vector2: return _ix_x(a, b, x1))
	output = _clip_poly_edge(output, func(p: Vector2) -> bool: return p.y >= z0, func(a: Vector2, b: Vector2) -> Vector2: return _ix_z(a, b, z0))
	output = _clip_poly_edge(output, func(p: Vector2) -> bool: return p.y <= z1, func(a: Vector2, b: Vector2) -> Vector2: return _ix_z(a, b, z1))
	return output


func _clip_poly_edge(poly: PackedVector2Array, inside: Callable, intersect: Callable) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	var n: int = poly.size()
	if n == 0:
		return out
	for i in range(n):
		var cur: Vector2 = poly[i]
		var prv: Vector2 = poly[(i - 1 + n) % n]
		var cur_in: bool = bool(inside.call(cur))
		var prv_in: bool = bool(inside.call(prv))
		if cur_in:
			if not prv_in:
				var hit_a: Vector2 = intersect.call(prv, cur)
				out.append(hit_a)
			out.append(cur)
		elif prv_in:
			var hit_b: Vector2 = intersect.call(prv, cur)
			out.append(hit_b)
	return out


func _ix_x(a: Vector2, b: Vector2, x: float) -> Vector2:
	if absf(b.x - a.x) < 0.000001:
		return Vector2(x, a.y)
	var t: float = (x - a.x) / (b.x - a.x)
	return Vector2(x, a.y + (b.y - a.y) * t)


func _ix_z(a: Vector2, b: Vector2, z: float) -> Vector2:
	if absf(b.y - a.y) < 0.000001:
		return Vector2(a.x, z)
	var t: float = (z - a.y) / (b.y - a.y)
	return Vector2(a.x + (b.x - a.x) * t, z)
