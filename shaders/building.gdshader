shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Buildings. Walls get a procedural facade: framed windows with sills, blinds,
// brick courses on houses, balconies on flagged apartment buildings, glazed
// shopfronts with sign bands on the ground floor and roller doors on
// warehouses. Roofs use a tile/metal palette. The roof style travels in UV.x
// (negative = roof, index = -UV.x - 1). COLOR.a carries the building kind
// (kind / 5) plus 0.1 for apartment buildings. Lit windows glow after dark.

uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform float floor_height = 3.4;
uniform float window_pitch = 3.6;
uniform vec3 glass_color : source_color = vec3(0.10, 0.14, 0.18);
uniform vec3 glass_reflect_color : source_color = vec3(0.42, 0.55, 0.70);
uniform vec3 roof_color : source_color = vec3(0.26, 0.26, 0.25);
uniform float low_detail : hint_range(0.0, 1.0) = 0.0;
uniform float wetness : hint_range(0.0, 1.0) = 0.0;
uniform float rain_drips : hint_range(0.0, 1.0) = 0.0;
uniform float neon_glow : hint_range(0.0, 1.0) = 1.0;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

varying vec3 world_pos;
varying vec3 wall_uv;      // x: metres along the facade, y: metres above ground, z: roof style (-1 = wall)
varying vec3 world_normal;
varying vec3 tint;
varying float kind;
varying float apt;
varying float mat_code;   // real OSM building:material (0 = untagged)

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 19.19);
	return fract(p.x * p.y);
}

// Tileable noise atlas (WorldTextures.noise_atlas). Sampling any coordinate
// as `p / 32.0` gives one texture tap with four noise scales at once (R
// finest, then B, G and A), so wall grain, trowel marks and streaks cost a
// few texture taps on High instead of hash-noise fields.
vec4 ntex(vec2 p) {
	return texture(noise_tex, p * (1.0 / 32.0));
}

vec3 roof_palette(float s) {
	if (s < 0.5) {
		return vec3(0.55, 0.27, 0.16);   // terracotta tile
	} else if (s < 1.5) {
		return vec3(0.33, 0.34, 0.36);   // slate grey
	} else if (s < 2.5) {
		return vec3(0.35, 0.26, 0.18);   // brown tile
	} else if (s < 3.5) {
		return vec3(0.17, 0.18, 0.19);   // charcoal
	} else if (s < 4.5) {
		return vec3(0.62, 0.64, 0.63);   // pale metal
	} else if (s < 5.5) {
		return vec3(0.44, 0.21, 0.13);   // dark terracotta
	}
	return vec3(0.27, 0.27, 0.26);       // flat roof membrane
}

vec3 sign_palette(float s) {
	if (s < 0.2) {
		return vec3(0.05, 0.25, 0.15);
	} else if (s < 0.4) {
		return vec3(0.44, 0.08, 0.07);
	} else if (s < 0.55) {
		return vec3(0.07, 0.15, 0.34);
	} else if (s < 0.7) {
		return vec3(0.62, 0.43, 0.10);
	} else if (s < 0.85) {
		return vec3(0.82, 0.80, 0.73);
	}
	return vec3(0.09, 0.09, 0.10);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	if (UV.x < 0.0) {
		wall_uv = vec3(0.0, 0.0, -UV.x - 1.0);
	} else {
		wall_uv = vec3(UV.x, UV.y, -1.0);
	}
	tint = COLOR.rgb;
	// COLOR.a packs (kind * 20 + apartment * 8 + OSM material 0-6) / 120.
	float ka = COLOR.a * 120.0;
	float kind_raw = floor(ka * 0.05 + 0.001);
	kind = clamp(kind_raw, 0.0, 5.0);
	float rem_code = ka - kind_raw * 20.0;
	apt = step(7.5, rem_code);
	mat_code = clamp(floor(rem_code - apt * 8.0 + 0.5), 0.0, 6.0);
}

void fragment() {
	float grain = 0.5;
	if (low_detail < 0.5) {
		// Two scales from one tap: R at 4 /m, B at 2 /m.
		vec4 n_wall = ntex(world_pos.xz * 4.0);
		grain = n_wall.r * 0.6 + n_wall.b * 0.4;
	}
	float up = abs(world_normal.y);
	float is_roof_tri = step(-0.5, wall_uv.z);

	// ---- roof -------------------------------------------------------------
	float style = max(wall_uv.z, 0.0);
	vec3 rc = (is_roof_tri > 0.5) ? roof_palette(style) : roof_color;
	vec3 roof_albedo = rc * (0.84 + 0.30 * grain);
	vec2 tp = world_pos.xz * 0.95;
	vec2 tq = vec2(tp.x + tp.y, tp.x - tp.y) * 1.7;
	vec2 tqf = abs(fract(tq) - 0.5);
	float tfade = 1.0 - smoothstep(0.10, 0.34, max(fwidth(tq.x), fwidth(tq.y)));
	float seams = max(smoothstep(0.42, 0.5, tqf.x), smoothstep(0.42, 0.5, tqf.y)) * tfade;
	roof_albedo *= 1.0 - 0.10 * seams;
	// Tile courses climb the pitch in horizontal rows; metal sheets run
	// in vertical ribs. Both follow the world slope, not the flat grid.
	float course_f = fract(world_pos.y * 2.6);
	float course_shadow = (1.0 - smoothstep(0.0, 0.10, course_f)) * (1.0 - smoothstep(0.82, 1.0, course_f));
	float is_tile_roof = step(style, 3.5) * step(0.5, is_roof_tri);
	roof_albedo *= 1.0 - 0.13 * course_shadow * is_tile_roof * tfade;
	float is_sheet_roof = step(3.5, style) * step(style, 5.5) * step(0.5, is_roof_tri);
	float roof_rib = 0.5 + 0.5 * sin((world_pos.x + world_pos.z) * 9.4);
	roof_albedo *= 0.96 + 0.08 * roof_rib * is_sheet_roof;
	roof_albedo *= 1.0 + (hash21(floor(tq)) - 0.5) * 0.10 * step(style, 0.5) * is_tile_roof * tfade;

	// ---- facade -----------------------------------------------------------
	float pitch = window_pitch;
	float floor_h = floor_height;
	if (kind > 1.5 && kind < 2.5) {
		pitch = 6.4;
		floor_h = 5.0;
	} else if (kind > 4.5) {
		pitch = 8.0;
		floor_h = 4.0;
	}
	float is_res = step(0.5, kind) * (1.0 - step(1.5, kind));
	float is_ind = max(step(1.5, kind) * (1.0 - step(2.5, kind)), step(4.5, kind));
	float is_unk = 1.0 - step(0.5, kind);
	float bseed = fract((tint.r * 13.1 + tint.g * 7.7 + tint.b * 5.3) * 17.3);
	// Untagged buildings are mostly houses with the odd corner shop.
	float houses = max(is_res, is_unk * (1.0 - step(bseed, 0.25)));
	// Apparent wall material: the real OSM tag when present, otherwise
	// the finish a street of this kind usually wears in real life.
	float amat = mat_code;
	if (amat < 0.5) {
		if (is_ind > 0.5) {
			amat = (bseed < 0.30) ? 1.0 : 4.0;
		} else if (houses > 0.5) {
			amat = (bseed < 0.42) ? 1.0 : ((bseed < 0.72) ? 2.0 : 3.0);
		} else {
			amat = (bseed < 0.22) ? 5.0 : 2.0;
		}
	}
	float is_brick = step(0.5, amat) * step(amat, 1.5);
	float is_render = step(1.5, amat) * step(amat, 2.5);
	float is_board = step(2.5, amat) * step(amat, 3.5);
	float is_metal_wall = step(3.5, amat) * step(amat, 4.5);
	float is_glass_b = step(4.5, amat) * step(amat, 5.5);
	float is_stone = step(5.5, amat);

	float u = wall_uv.x;
	float v = wall_uv.y;
	vec2 cell = vec2(u / pitch, v / floor_h);
	vec2 cell_id = floor(cell);
	vec2 f = fract(cell);
	float fade = 1.0 - smoothstep(0.22, 0.6, fwidth(cell.x) + fwidth(cell.y));
	float ground = 1.0 - step(4.2, v);
	float upper = 1.0 - ground;

	vec3 wall = tint * (0.86 + 0.26 * grain);
	// Brick courses (0.28 m bricks, staggered joints) on brick walls.
	float row = v * 3.57;
	float row_id = floor(row);
	float course_line = step(0.90, fract(row));
	float joint_line = step(0.93, fract(u * 2.1 + row_id * 0.5));
	float brick_fade = 1.0 - smoothstep(0.18, 0.55, fwidth(row) + fwidth(u * 2.1));
	float brick = max(course_line, joint_line) * brick_fade * is_brick;
	wall *= 1.0 - 0.22 * brick;
	// Ashlar stone blocks: bigger courses, deeper joints.
	float srow = v * 3.33;
	float stone_line = max(step(0.92, fract(srow)), step(0.95, fract(u * 0.9 + floor(srow) * 0.5)));
	float stone_fade = 1.0 - smoothstep(0.18, 0.55, fwidth(srow) + fwidth(u * 0.9));
	wall *= 1.0 - 0.28 * stone_line * stone_fade * is_stone;
	// Weatherboard: overlapping boards with a shadowed lip each course.
	float brow = v * 5.9;
	float board_line = step(0.86, fract(brow)) * (1.0 - smoothstep(0.18, 0.55, fwidth(brow)));
	wall *= 1.0 - 0.26 * board_line * is_board;
	wall *= 1.0 + (hash21(vec2(floor(brow), bseed * 7.0)) - 0.5) * 0.10 * is_board;
	// Corrugated iron: fine vertical ribs, panel seams, rust creeping up.
	float rib = 0.5 + 0.5 * sin(u * 41.89);
	wall *= mix(1.0, 0.92 + 0.12 * rib, is_metal_wall);
	float seam_m = step(0.97, fract(u / 3.0)) * (1.0 - smoothstep(0.2, 0.6, fwidth(u / 3.0)));
	wall *= 1.0 - 0.22 * seam_m * is_metal_wall;
	if (low_detail < 0.5) {
		float rust_n = ntex(vec2(u * 0.45 + bseed * 13.0, v * 0.05)).b;
		float rust = smoothstep(0.62, 0.88, rust_n) * (1.0 - smoothstep(0.0, 3.5, v)) * is_metal_wall;
		wall = mix(wall, vec3(0.40, 0.25, 0.15), rust * 0.55);
	}
	// Render patchiness: broad tonal drift instead of courses.
	if (low_detail < 0.5) {
		wall *= 1.0 + (ntex(vec2(u * 0.11 + bseed * 7.0, v * 0.11)).g - 0.5) * 0.10 * max(is_render, is_brick * 0.4);
	}
	// Per-brick tone variation (hash only).
	// Downpipes: dark vertical pipes dropping at regular intervals.
	float dp_d = abs(fract((u + bseed * 7.3) / 7.3 + 0.5) - 0.5) * 7.3;
	float downpipe = (1.0 - smoothstep(0.035, 0.055, dp_d)) * fade;
	wall *= 1.0 - 0.42 * downpipe;
	wall += vec3(0.09, 0.09, 0.09) * (1.0 - smoothstep(0.0, 0.02, abs(dp_d - 0.05))) * fade;
	// Graffiti pieces on warehouse and shed walls near the ground.
	if (is_ind > 0.5 && low_detail < 0.5) {
		vec2 gcell = vec2(floor(u / 2.6), floor(v / 1.4));
		float gh = hash21(gcell + vec2(bseed * 31.0, 4.7));
		float gmask = step(0.84, gh) * (1.0 - step(2.8, v)) * fade;
		vec2 gf2 = fract(vec2(u / 2.6, v / 1.4));
		float blob = smoothstep(0.48, 0.14, length((gf2 - 0.5) * vec2(1.0, 1.7)));
		vec3 gcol = mix(vec3(0.72, 0.28, 0.52), vec3(0.18, 0.52, 0.72), step(0.5, fract(gh * 7.0)));
		gcol = mix(gcol, vec3(0.85, 0.63, 0.14), step(0.82, fract(gh * 3.0)));
		wall = mix(wall, gcol * (0.78 + 0.32 * grain), clamp(gmask * blob * 0.85, 0.0, 1.0));
	}
	// concrete plinth at the base of the wall
	wall *= 1.0 - 0.16 * (1.0 - step(0.55, v)) * fade;
	if (low_detail < 0.5) {
		// Per-brick tone variation (hash only), then fine render trowel grain.
		float brick_cell_x = floor(u * 2.1 + row_id * 0.5);
		float brick_id = hash21(vec2(brick_cell_x, row_id + bseed * 3.0));
		wall *= 1.0 + (brick_id - 0.5) * 0.13 * is_brick * brick_fade;
		wall *= 0.95 + 0.10 * ntex(vec2(u * 1.6 + bseed * 11.0, v * 1.3)).r;
		// Vertical weather streaks, heavier toward the ground and under sills.
		float streak = ntex(vec2(u * 0.55 + bseed * 17.0, v * 0.06)).r;
		float streak_fine = ntex(vec2(u * 2.4 + bseed * 5.0, v * 0.16)).r;
		float streak_mask = smoothstep(0.42, 0.84, streak) * (0.35 + 0.65 * streak_fine);
		wall *= 1.0 - 0.17 * streak_mask;
		// Grime gathered along the base of the wall.
		wall *= 1.0 - 0.12 * exp(-v * 0.55);
	}

	vec3 frame_col = mix(wall, vec3(0.88, 0.87, 0.82), 0.70);
	vec3 sill_col = vec3(0.74, 0.73, 0.69) * (0.90 + 0.20 * grain);

	// upper-floor window openings, frames, sills and glazing bars.
	// Window proportions vary per opening like real streets: standard
	// sash, tall Victorian, wide picture, with bars to match.
	float r_wtype = hash21(cell_id + vec2(9.3, 4.1));
	float w_tall = step(0.50, r_wtype) * (1.0 - step(0.72, r_wtype));
	float w_pic = step(0.72, r_wtype) * (1.0 - step(0.88, r_wtype));
	float in_x = mix(step(0.20, f.x) * step(f.x, 0.80), step(0.12, f.x) * step(f.x, 0.88), w_pic);
	in_x = mix(in_x, step(0.30, f.x) * step(f.x, 0.70), w_tall);
	float in_y = mix(step(0.27, f.y) * step(f.y, 0.80), step(0.40, f.y) * step(f.y, 0.78), w_pic);
	in_y = mix(in_y, step(0.16, f.y) * step(f.y, 0.88), w_tall);
	float win_rect = in_x * in_y;
	float fr_x = step(0.155, f.x) * step(f.x, 0.845);
	float fr_y = step(0.21, f.y) * step(f.y, 0.845);
	float frame_u = max(fr_x * fr_y - win_rect, 0.0) * fade * upper;
	float bar_x = (1.0 - step(0.017, abs(f.x - 0.5))) * in_y;
	float bar_y = (1.0 - step(0.014, abs(f.y - 0.585))) * in_x;
	float bars_u = max(bar_x, bar_y) * (1.0 - w_pic);
	bars_u = max(bars_u, (1.0 - step(0.014, abs(f.y - 0.36))) * in_x * w_tall);
	// Glass towers: floor-to-ceiling panes, hairline mullions only.
	float g_rect = step(0.03, f.x) * step(f.x, 0.97) * step(0.10, f.y) * step(f.y, 0.97);
	float g_bars = max(1.0 - step(0.012, abs(f.x - 0.5)), 1.0 - step(0.012, abs(f.y - 0.12))) * g_rect;
	win_rect = mix(win_rect, g_rect, is_glass_b);
	bars_u = mix(bars_u, g_bars, is_glass_b);
	float win_u = win_rect * (1.0 - bars_u) * fade * upper;
	float bars_up = bars_u * win_rect * fade * upper;
	float sill_u = step(0.145, f.x) * step(f.x, 0.855) * step(0.185, f.y) * (1.0 - step(0.225, f.y)) * fade * upper;
	float sill_sh_u = step(0.145, f.x) * step(f.x, 0.855) * step(0.15, f.y) * (1.0 - step(0.185, f.y)) * fade * upper;

	float r_win = hash21(cell_id + vec2(3.7, 1.3));
	float blind_h = 0.10 + fract(r_win * 7.31) * 0.34;
	float blind_u = step(0.56, r_win) * step(0.80 - blind_h, f.y) * in_x * fade * upper;

	// Balconies on apartment buildings (flag bit in the kind code): a concrete
	// slab under each window, a shadow line, and a railing panel with a top
	// rail across the lower part of the window.
	float r_bal = hash21(vec2(cell_id.x * 0.37 + 5.3, bseed * 91.0));
	float bal_bay = step(r_bal, 0.55) * apt * fade * step(0.75, cell.y);
	float bal_in = step(0.15, f.x) * step(f.x, 0.85);
	float bal_shadow = bal_in * step(0.14, f.y) * step(f.y, 0.195) * bal_bay;
	float bal_slab = bal_in * step(0.195, f.y) * step(f.y, 0.262) * bal_bay;
	float bal_panel = step(0.152, f.x) * step(f.x, 0.848) * step(0.27, f.y) * step(f.y, 0.555) * bal_bay;
	float bal_rail = step(0.15, f.x) * step(f.x, 0.85) * step(0.545, f.y) * step(f.y, 0.585) * bal_bay;
	float bal_slat = step(0.55, fract(f.x * 15.0)) * bal_panel;
	float bal_glass = step(0.55, fract(bseed * 7.3));
	vec3 slab_col = vec3(0.72, 0.71, 0.68) * (0.90 + 0.18 * grain);
	vec3 bal_col = mix(vec3(0.17, 0.19, 0.21), vec3(0.58, 0.66, 0.70), bal_glass);

	vec3 glass = glass_color;
	float face_sky = clamp(world_normal.y * 0.5 + 0.5, 0.0, 1.0);
	// Glass reflects the sky: cool blue-grey with a per-window variation.
	glass = mix(glass, glass_reflect_color, 0.20 + 0.24 * face_sky);
	if (low_detail < 0.5) {
		float r_win2 = fract(r_win * 5.37 + bseed);
		vec3 sky_reflect = glass_reflect_color * (0.72 + 0.52 * r_win2);
		sky_reflect = mix(sky_reflect, vec3(0.88, 0.92, 0.96), clamp(f.y * 0.5, 0.0, 0.35));
		glass = mix(glass, sky_reflect, 0.16 + 0.18 * r_win2);
		// Soft diagonal sheen across each pane.
		float sheen = smoothstep(0.26, 0.0, abs(f.x - (0.5 + (f.y - 0.53) * 0.9) + (r_win - 0.5) * 0.2));
		glass = mix(glass, vec3(0.80, 0.87, 0.94), sheen * 0.15);
		// Dim room behind the lower part of the glass gives the window depth.
		vec3 room_col = mix(vec3(0.22, 0.18, 0.13), vec3(0.12, 0.14, 0.17), step(0.5, r_win2));
		glass = mix(glass, room_col, smoothstep(0.62, 0.30, f.y) * 0.24);
	}
	// At night unlit panes fall back to dark glass; lit panes glow below.
	glass = mix(glass, glass_color * 0.55, night * 0.62);
	vec3 blind_col = vec3(0.58, 0.56, 0.50) * (0.82 + 0.30 * fract(r_win * 3.17)) * mix(1.0, 0.42, night);
	glass = mix(glass, blind_col, blind_u * 0.80);

	float lit = 0.0;
	vec3 lit_col = vec3(1.0, 0.82, 0.55);
	if (night > 0.01) {
		float lit_rand = fract(r_win * 11.7 + 0.31);
		lit = step(0.62, r_win) * win_rect * fade * upper * night * (1.0 - blind_u * 0.55);
		// Warm tungsten, soft white or cool TV blue, each at its own brightness.
		lit_col = mix(vec3(1.0, 0.80, 0.50), vec3(0.84, 0.91, 1.0), step(0.78, lit_rand));
		lit_col *= 0.62 + 0.58 * fract(r_win * 3.91);
	}

	vec3 facade_col = wall;
	float facade_rough = 0.88;
	float facade_spec = 0.30;
	float facade_metal = (is_ind > 0.5) ? 0.22 : 0.0;

	facade_col = mix(facade_col, frame_col, frame_u);
	facade_col = mix(facade_col, sill_col, sill_u);
	facade_col *= 1.0 - 0.22 * sill_sh_u;
	if (low_detail < 0.5) {
		// Recessed reveal shadow above the glass and a sunlit sill lip.
		float lintel = step(0.805, f.y) * step(f.y, 0.845) * fr_x * fade * upper;
		float lip = step(0.145, f.x) * step(f.x, 0.855) * step(0.208, f.y) * step(f.y, 0.225) * fade * upper;
		facade_col *= 1.0 - 0.18 * lintel;
		facade_col = mix(facade_col, vec3(0.84, 0.83, 0.78), lip * 0.55);
	}
	facade_col = mix(facade_col, glass, win_u);
	// Metal spandrel band below each glass-tower pane.
	facade_col = mix(facade_col, vec3(0.30, 0.32, 0.34), is_glass_b * step(f.y, 0.10) * step(0.03, f.x) * step(f.x, 0.97) * fade * upper);
	facade_col = mix(facade_col, frame_col * 0.92, bars_up);
	facade_rough = mix(facade_rough, 0.45, max(frame_u, sill_u));
	facade_rough = mix(facade_rough, 0.12, win_u);
	facade_spec = mix(facade_spec, 0.70, win_u);

	// balconies sit in front of the upper-floor windows
	facade_col = mix(facade_col, slab_col, bal_slab);
	facade_col *= 1.0 - 0.25 * bal_shadow;
	facade_col = mix(facade_col, bal_col, bal_panel);
	facade_col = mix(facade_col, bal_col * 0.72, bal_slat);
	facade_col = mix(facade_col, slab_col * 0.92, bal_rail);
	facade_rough = mix(facade_rough, 0.80, max(bal_slab, max(bal_panel, bal_rail)));
	facade_spec = mix(facade_spec, 0.55, bal_glass * bal_panel);

	// ---- ground floor ------------------------------------------------------
	float bay_id = floor(u / pitch);
	vec3 sign_col = sign_palette(bseed);
	float light_sign = step(0.70, bseed) * (1.0 - step(0.85, bseed));
	vec3 sign_text_col = mix(vec3(0.95, 0.93, 0.86), vec3(0.11, 0.11, 0.12), light_sign);
	float gf = fade * ground;

	// Shopfronts on retail, civic and untagged buildings.
	float shop_building = (1.0 - houses) * (1.0 - is_ind);
	float door_bay = step(2.5, mod(bay_id, 3.0));
	float shop_x = mix(step(0.07, f.x) * step(f.x, 0.93), step(0.27, f.x) * step(f.x, 0.73), door_bay);
	float shop_lo = mix(0.55, 0.04, door_bay);
	float shop_hi = mix(2.74, 2.44, door_bay);
	float shop = shop_x * step(shop_lo, v) * step(v, shop_hi) * gf * shop_building;
	float sf_x = mix(step(0.045, f.x) * step(f.x, 0.955), step(0.235, f.x) * step(f.x, 0.765), door_bay);
	float shop_frame = max(sf_x * step(shop_lo - 0.10, v) * step(v, shop_hi + 0.12) - shop_x * step(shop_lo, v) * step(v, shop_hi), 0.0) * gf * shop_building;
	float riser = (1.0 - door_bay) * step(0.07, f.x) * step(f.x, 0.93) * step(0.10, v) * step(v, 0.55) * gf * shop_building;
	float mull = (1.0 - door_bay) * (1.0 - step(0.018, abs(f.x - 0.5))) * step(0.55, v) * step(v, 2.74) * gf * shop_building;
	float transom = (1.0 - door_bay) * (1.0 - step(0.035, abs(v - 2.12))) * step(0.07, f.x) * step(f.x, 0.93) * gf * shop_building;
	float handle = door_bay * step(0.63, f.x) * step(f.x, 0.675) * step(1.02, v) * step(v, 1.34) * gf * shop_building;
	float door_solid = door_bay * step(0.27, f.x) * step(f.x, 0.73) * step(0.04, v) * step(v, 0.42) * gf * shop_building;
	float fascia = step(3.00, v) * step(v, 3.66) * gf * shop_building;
	float fascia_trim = (1.0 - step(0.035, abs(v - 3.00))) * gf * shop_building;
	float sign_text = step(0.16, f.x) * step(f.x, 0.84) * step(3.16, v) * step(v, 3.46) * step(0.34, fract(f.x * 11.0 + bseed * 5.0)) * gf * shop_building;
	float r_bay = hash21(vec2(bay_id * 0.73 + 11.0, 5.1));
	float shop_lit = shop * (0.55 + 0.45 * r_bay) * night;

	facade_col = mix(facade_col, vec3(0.10, 0.11, 0.12) + sign_col * 0.18, riser);
	facade_col = mix(facade_col, glass * 1.05 + vec3(0.02, 0.025, 0.03), shop);
	facade_rough = mix(facade_rough, 0.08, shop);
	facade_spec = mix(facade_spec, 0.75, shop);
	facade_col = mix(facade_col, frame_col * 0.72, max(shop_frame, max(mull, transom)));
	facade_rough = mix(facade_rough, 0.35, max(shop_frame, max(mull, transom)));
	facade_col = mix(facade_col, vec3(0.82, 0.84, 0.86), handle);
	facade_col = mix(facade_col, sign_col * 0.55, door_solid);
	facade_col = mix(facade_col, sign_col, fascia);
	facade_rough = mix(facade_rough, 0.60, fascia);
	facade_col = mix(facade_col, sign_col * 0.70, fascia_trim);
	facade_col = mix(facade_col, sign_text_col, sign_text);

	// Houses: front doors and ground-floor windows.
	float r_door = hash21(vec2(floor(u / pitch), 23.7));
	float res_door_bay = step(0.70, r_door) * houses;
	float gmask = fade * ground * houses * (1.0 - res_door_bay);
	float gframe = max(fr_x * fr_y - win_rect, 0.0) * gmask;
	float gbars = bars_u * win_rect * gmask;
	float gwin = win_rect * (1.0 - bars_u) * gmask;
	float gsill = step(0.145, f.x) * step(f.x, 0.855) * step(0.185, f.y) * (1.0 - step(0.225, f.y)) * gmask;
	float res_door = res_door_bay * step(0.50, f.x) * step(f.x, 0.74) * step(0.02, v) * step(v, 2.15) * gf;
	float res_door_frame = res_door_bay * step(0.465, f.x) * step(f.x, 0.775) * step(0.02, v) * step(v, 2.26) * gf;
	float door_glass = step(0.56, f.x) * step(f.x, 0.68) * step(1.15, v) * step(v, 1.86) * res_door;
	float door_knob = step(0.69, f.x) * step(f.x, 0.715) * step(0.98, v) * step(v, 1.08) * res_door_bay * gf;
	vec3 door_col = mix(vec3(0.30, 0.18, 0.10), vec3(0.10, 0.16, 0.20), step(0.55, bseed));

	facade_col = mix(facade_col, frame_col, max(gframe, res_door_frame));
	facade_col = mix(facade_col, sill_col, gsill);
	facade_col = mix(facade_col, glass, gwin);
	facade_col = mix(facade_col, frame_col * 0.92, gbars);
	facade_col = mix(facade_col, door_col, res_door);
	facade_col = mix(facade_col, glass, door_glass);
	facade_col = mix(facade_col, vec3(0.82, 0.72, 0.42), door_knob);
	facade_rough = mix(facade_rough, 0.45, max(gframe, res_door_frame));
	facade_rough = mix(facade_rough, 0.12, max(gwin, door_glass));
	facade_spec = mix(facade_spec, 0.70, max(gwin, door_glass));
	if (night > 0.01) {
		lit += step(0.62, r_win) * win_rect * gmask * night;
	}

	// Warehouses and sheds: metal roller doors.
	float ind_roll = step(0.42, hash21(vec2(bay_id, 31.0))) * is_ind;
	float roller = ind_roll * step(0.12, f.x) * step(f.x, 0.88) * step(0.04, v) * step(v, floor_h * 0.62) * gf;
	vec3 roll_col = mix(vec3(0.56, 0.58, 0.59), vec3(0.36, 0.38, 0.40), step(0.5, fract(v * 4.0)));
	facade_col = mix(facade_col, roll_col, roller);
	facade_rough = mix(facade_rough, 0.50, roller);
	facade_metal = mix(facade_metal, 0.45, roller);

	float bal_cover = clamp(bal_panel + bal_rail, 0.0, 1.0);
	// A few lit windows breathe and flicker like someone's just home.
	if (low_detail < 0.5) {
		float tw_seed: float = hash21(cell_id + vec2(floor(TIME * 0.6), 9.1));
		float tw_sel: float = step(0.86, r_win) * step(r_win, 0.94);
		lit *= mix(1.0, 0.45 + 0.55 * (0.5 + 0.5 * sin(TIME * 2.6 + tw_seed * 39.0)), tw_sel);
	}
	vec3 facade_emission = lit_col * lit * 1.9 * (1.0 - bal_cover);
	vec3 shop_glow = mix(vec3(1.0, 0.86, 0.64), vec3(0.86, 0.93, 1.0), step(0.72, r_bay));
	facade_emission += shop_glow * shop_lit * 0.62;
	facade_emission += glass * win_u * 0.03;
	// Neon fascia signs hum after dark; a few faulty ones blink out.
	float neon_pulse: float = 0.74 + 0.26 * sin(TIME * 2.1 + bseed * 43.0);
	float faulty: float = step(0.94, bseed);
	neon_pulse *= mix(1.0, step(0.45, fract(TIME * 1.3 + bseed * 7.0)), faulty);
	facade_emission += sign_col * fascia * night * 0.9 * neon_pulse * neon_glow;
	facade_emission += sign_text_col * sign_text * night * 0.5 * neon_glow;

	// ---- combine ----------------------------------------------------------
	float roof_mask = max(smoothstep(0.55, 0.85, up), is_roof_tri);
	// Wet roofs darken and turn glossy, mirroring the wet road below.
	float roof_wet = roof_mask * clamp(wetness, 0.0, 1.0);
	vec3 final_col = mix(facade_col, roof_albedo, roof_mask);
	final_col *= 1.0 - 0.28 * roof_wet;
	final_col = mix(final_col, final_col * vec3(0.82, 0.90, 1.05), roof_wet * 0.35);
	ALBEDO = final_col;
	ROUGHNESS = mix(mix(facade_rough, 0.92, roof_mask), 0.14, roof_wet);
	if (rain_drips > 0.01 && low_detail < 0.5) {
		vec2 dcoord: vec2 = vec2(world_pos.x + world_pos.z, world_pos.y);
		float col_i: float = floor(dcoord.x * 2.3);
		float h1: float = hash21(vec2(col_i, 3.7));
		float speed: float = 0.25 + h1 * 0.75;
		float drop_y: float = fract(dcoord.y * (0.10 + h1 * 0.10) - TIME * speed * 0.35 + h1 * 9.0);
		float lane: float = smoothstep(0.10, 0.0, abs(fract(dcoord.x * 2.3) - 0.15 - h1 * 0.7));
		float trail: float = smoothstep(0.0, 0.10, drop_y) * step(drop_y, 0.55);
		float drip: float = lane * trail * rain_drips;
		ALBEDO *= 1.0 - 0.16 * drip;
		ROUGHNESS = mix(ROUGHNESS, 0.25, drip * 0.7);
	}
	SPECULAR = mix(facade_spec, mix(0.25, 0.85, roof_wet), roof_mask);
	METALLIC = mix(facade_metal, is_ind * 0.35, roof_mask);
	EMISSION = facade_emission * (1.0 - roof_mask);
}
