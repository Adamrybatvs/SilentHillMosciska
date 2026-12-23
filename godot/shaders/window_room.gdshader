// Window glass with a room behind it. The room is not modelled: the view ray is followed through the
// pane into a box with walls, floor, wardrobe and lamp ("interior mapping"), so it shifts correctly when
// the player walks past. In front of it hang curtains, and flower pots stand on the sill.
// window_panes.gd gives every pane its size and random numbers. All lengths are in metres.
// Daylight, fog and the torch light the inside like any other surface, only weaker with depth;
// window_lights.gd switches the lamp on at night through the instance uniform.
shader_type spatial;

instance uniform vec4 lamp = vec4(0.0);          // linear colour times energy, 0 = switched off
uniform float dampness = 0.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float rnd(vec2 s, float k) {
	return fract(sin(dot(s, vec2(127.1, 311.7)) + k * 74.7) * 43758.5453);
}

float wave(float x) {                             // uneven folds of cloth, 0..1
	return 0.5 + 0.28 * sin(x) + 0.22 * sin(x * 1.73 + 1.3 * sin(x * 0.31));
}

float over(float edge, float x, float aa) {       // antialiased step
	return clamp((x - edge) / max(aa, 1e-4) + 0.5, 0.0, 1.0);
}

vec3 pick(vec3 a, vec3 b, vec3 c, vec3 d, float r) {
	return r < 0.25 ? a : (r < 0.5 ? b : (r < 0.75 ? c : d));
}

// Leaves of a pot plant: x = cover, y = brightness, z = random number of the leaf.
vec3 foliage(vec2 b, float size, vec2 s, float px) {
	vec3 best = vec3(0.0);
	vec2 cell = floor(b / 0.034);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 c = cell + vec2(float(i), float(j));
			float r1 = rnd(c + s, 50.0);
			vec2 m = (c + 0.2 + 0.6 * vec2(r1, rnd(c + s, 51.0))) * 0.034;
			if (length(m * vec2(1.0, 0.85)) > size * (0.62 + 0.38 * rnd(c + s, 52.0))) {
				continue;
			}
			// pointed leaf, turned away from the stem
			float a = atan(m.x, m.y + size * 0.8) + (r1 - 0.5) * 1.8;
			vec2 e = b - m;
			e = vec2(e.x * cos(a) - e.y * sin(a), e.x * sin(a) + e.y * cos(a)) / 0.031;
			float body = 0.52 * (1.0 - e.y * e.y) - abs(e.x);
			float cover = over(0.0, body * 0.031, px);
			float light = 0.35 + 0.65 * r1 + 0.25 * step(0.0, e.x) - 0.2 * smoothstep(0.08, 0.0, abs(e.x));
			if (cover * (0.3 + r1) > best.x * (0.3 + best.z)) {
				best = vec3(cover, light, r1);
			}
		}
	}
	return best;
}

void fragment() {
	vec3 n = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), n));
	vec3 ray = normalize(wpos - CAMERA_POSITION_WORLD);
	vec3 d = vec3(dot(ray, right), ray.y, max(dot(ray, -n), 0.03));
	vec2 p = UV;
	vec2 h = UV2;
	vec2 s = round(COLOR.rb * 255.0) / 255.0;     // rnd() would blow up the rounding noise of interpolation
	bool laced = COLOR.g > 0.5;
	bool tall = h.y > 0.85;                       // a balcony door reaches the floor
	vec2 slope = d.xy / d.z;
	float px = max(fwidth(p.x), fwidth(p.y));     // size of a pixel on the glass

	// ---- the room
	float x0 = -h.x - mix(0.3, 1.7, rnd(s, 1.0));
	float x1 = h.x + mix(0.3, 1.7, rnd(s, 2.0));
	float y1 = h.y + 0.38;
	float y0 = tall ? -h.y - 0.05 : -h.y - 0.88;
	float depth = mix(3.0, 4.6, rnd(s, 3.0));
	vec3 inv = 1.0 / (d + vec3(equal(d, vec3(0.0))) * 1e-5);
	float tx = ((d.x > 0.0 ? x1 : x0) - p.x) * inv.x;
	float ty = ((d.y > 0.0 ? y1 : y0) - p.y) * inv.y;
	float tz = depth * inv.z;
	float t = min(tx, min(ty, tz));
	vec3 q = vec3(p, 0.0) + d * t;
	float far_px = px * (1.0 + q.z);

	vec3 paper = pick(vec3(0.58, 0.50, 0.36), vec3(0.42, 0.48, 0.36), vec3(0.60, 0.56, 0.48), vec3(0.52, 0.38, 0.32), rnd(s, 4.0));
	vec3 col;
	if (t == ty) {
		col = d.y > 0.0 ? vec3(0.66, 0.64, 0.58) : vec3(0.24, 0.13, 0.07) * (0.85 + 0.3 * step(0.5, fract(q.x * 5.5)));
	} else {
		float along = t == tx ? q.z : q.x;
		float stripes = smoothstep(0.35, 0.65, abs(fract(along * 6.0) - 0.5) * 2.0);
		col = paper * mix(1.0, 0.86 + 0.2 * stripes, clamp(1.0 - far_px * 14.0, 0.0, 1.0));
		if (t == tz) {
			// wall unit against the far wall, a picture or a door beside it
			float cx = mix(x0 + 1.0, x1 - 1.0, rnd(s, 5.0));
			float wide = mix(0.6, 1.1, rnd(s, 6.0));
			vec2 u = vec2(q.x - cx, q.y - y0);
			float unit = over(-wide, u.x, far_px) * over(-wide, -u.x, far_px) * over(-1.95, -u.y, far_px);
			vec3 wood = pick(vec3(0.20, 0.09, 0.04), vec3(0.30, 0.17, 0.08), vec3(0.13, 0.07, 0.04), vec3(0.34, 0.24, 0.14), rnd(s, 7.0));
			vec2 cellp = fract(vec2(u.x / 0.52, u.y / 0.48)) - 0.5;
			float seam = smoothstep(0.42, 0.48, max(abs(cellp.x), abs(cellp.y)));
			float shelf = step(0.55, rnd(floor(vec2(u.x / 0.52, u.y / 0.48)) + s, 8.0)) * step(0.9, u.y);
			vec3 books = mix(vec3(0.30, 0.10, 0.07), vec3(0.10, 0.17, 0.24), rnd(floor(vec2(u.x * 22.0, u.y / 0.48)), 9.0));
			vec3 front = mix(wood, mix(vec3(0.03), books, step(cellp.y, 0.15)), shelf);
			col = mix(col, front * (1.0 - 0.6 * seam), unit);
			vec2 f = vec2(q.x - (cx > 0.5 * (x0 + x1) ? x0 + 0.55 : x1 - 0.55), q.y - y0 - 1.65);
			float frame = over(-0.24, -abs(f.x), far_px) * over(-0.18, -abs(f.y), far_px);
			float inside = over(-0.20, -abs(f.x), far_px) * over(-0.14, -abs(f.y), far_px);
			vec3 paint = mix(vec3(0.16, 0.22, 0.12), vec3(0.42, 0.44, 0.44), smoothstep(-0.05, 0.05, f.y + 0.04 * sin(f.x * 21.0)));
			col = mix(col, mix(vec3(0.25, 0.16, 0.06), paint, inside), frame * (1.0 - unit));
		}
	}
	// corners are darker, and daylight fades with the distance from the window
	float corner = min(min(q.x - x0, x1 - q.x), min(q.y - y0, y1 - q.y));
	corner = min(corner, t == tz ? 10.0 : depth - q.z);
	float ao = 0.62 + 0.38 * smoothstep(0.0, 0.55, corner + (t == tz ? 0.0 : 0.05));
	vec3 room = col * ao * (0.03 + 0.36 / (1.0 + 0.55 * q.z * q.z));
	vec3 bulb = vec3(0.5 * (x0 + x1), y1 - 0.5, depth * 0.5);
	float away = distance(q, bulb);
	vec3 glow = col * ao * lamp.rgb * 1.5 / (0.7 + 0.55 * away * away);
	// pendant lamp
	vec2 lp = p + slope * bulb.z - bulb.xy;
	float shade = over(0.0, 0.17 - length(lp * vec2(1.0, 1.5)), px * 2.0) * step(-0.05, lp.y + 0.05);
	room = mix(room, vec3(0.10, 0.08, 0.05), shade);
	glow = mix(glow, lamp.rgb * 3.0, shade);

	// ---- curtains, 14 cm behind the glass
	vec2 c = p + slope * 0.14;
	float detail = clamp(1.0 - px * 26.0, 0.0, 1.0);
	float fold = mix(0.5, wave(c.x * 42.0 + s.x * 40.0), detail);
	float style = rnd(s, 10.0);
	vec3 net = pick(vec3(0.74, 0.72, 0.66), vec3(0.70, 0.66, 0.55), vec3(0.76, 0.76, 0.74), vec3(0.72, 0.69, 0.62), rnd(s, 11.0));
	float hem = -2.0 * h.y;                       // lower edge of the net
	if (laced) {
		hem = -h.y * mix(0.35, 0.05, rnd(s, 12.0)) + 0.07 * h.y * cos(c.x / h.x * 3.14159 * 2.0);
	} else if (style > 0.62) {
		hem = 9.0;                                // no net
	}
	float netted = over(hem, c.y, px);
	float border = smoothstep(0.10, 0.06, abs(c.y - hem - 0.05)) + smoothstep(0.02, 0.0, abs(c.y - hem - 0.16));
	vec2 dots = fract(c * vec2(14.0, 14.0) + vec2(0.5 * step(0.5, fract(c.y * 7.0)), 0.0)) - 0.5;
	float flower = smoothstep(0.24, 0.16, length(dots)) * clamp(1.0 - px * 45.0, 0.0, 1.0);
	float thread = netted * clamp(0.52 + 0.26 * fold + 0.16 * border + 0.13 * flower, 0.0, 0.94);
	vec3 cloth = net * (0.66 + 0.34 * fold);
	float cover = thread;
	float through = 0.55;                         // lamp light that shines through the cloth
	if (!laced && style > 0.34 && style < 0.86) { // heavy drapes at both sides
		float open = h.x * mix(0.52, 0.80, rnd(s, 13.0));
		float drape = over(open, abs(c.x) + 0.05 * h.x * sin(c.y * 2.4 + s.y * 6.0), px);
		float heavy = mix(0.5, wave(c.x * 58.0 + s.y * 30.0), detail);
		vec3 dye = pick(vec3(0.36, 0.10, 0.08), vec3(0.42, 0.29, 0.10), vec3(0.14, 0.22, 0.13), vec3(0.46, 0.38, 0.26), rnd(s, 14.0));
		cloth = mix(cloth, dye * (0.45 + 0.75 * heavy), drape);
		cover = mix(cover, 1.0, drape);
		through = mix(through, 0.16, drape);
	} else if (!laced && style >= 0.86 && style < 0.95) {   // roller blind, partly down
		float low = h.y * mix(0.55, -0.75, rnd(s, 15.0));
		float blind = over(low, c.y, px);
		vec3 canvas = pick(vec3(0.62, 0.55, 0.40), vec3(0.48, 0.50, 0.44), vec3(0.66, 0.63, 0.55), vec3(0.50, 0.36, 0.24), rnd(s, 16.0));
		canvas *= 1.0 - 0.45 * smoothstep(0.03, 0.0, abs(c.y - low - 0.015));
		cloth = mix(cloth, canvas, blind);
		cover = mix(cover, 1.0, blind);
		through = mix(through, 0.35, blind);
	}
	vec3 inner = mix(room, cloth * 0.62, cover);
	glow = mix(glow, cloth * lamp.rgb * through, cover);

	// ---- pots on the sill, 7 cm behind the glass
	vec2 g = p + slope * 0.07;
	if (!tall && h.y > 0.4 && rnd(s, 17.0) < 0.55) {
		for (int i = 0; i < 3; i++) {
			float k = float(i);
			if (rnd(s, 20.0 + k) < 0.35) {
				continue;
			}
			vec2 o = vec2(h.x * (-0.62 + 0.62 * k + 0.2 * (rnd(s, 24.0 + k) - 0.5)), -h.y - 0.02);
			vec2 e = g - o;
			float tallness = mix(0.10, 0.24, rnd(s, 28.0 + k));
			vec2 b = e - vec2(0.0, 0.13 + tallness * 0.7);
			if (max(abs(b.x), abs(b.y) * 0.85) > tallness + 0.05) {
				continue;
			}
			vec3 f = foliage(b, tallness, s + k, px);
			float leaf = f.x;
			vec3 green = mix(vec3(0.03, 0.07, 0.02), vec3(0.15, 0.25, 0.07), clamp(f.y * (0.75 + 0.35 * b.y / tallness), 0.0, 1.0));
			float bloom = step(0.6, rnd(s, 32.0 + k)) * step(0.74, f.z) * step(0.0, b.y);
			green = mix(green, pick(vec3(0.60, 0.06, 0.07), vec3(0.62, 0.22, 0.34), vec3(0.66, 0.62, 0.58), vec3(0.55, 0.09, 0.24), rnd(s, 36.0 + k)), bloom);
			float pot = over(0.0, 0.056 + e.y * 0.16 - abs(e.x), px) * over(0.0, 0.14 - e.y, px);
			vec3 clay = pick(vec3(0.36, 0.15, 0.08), vec3(0.52, 0.49, 0.44), vec3(0.30, 0.13, 0.07), vec3(0.16, 0.20, 0.26), rnd(s, 40.0 + k));
			clay *= 0.6 + 0.4 * sqrt(max(0.0, 1.0 - pow(e.x / 0.08, 2.0)));
			inner = mix(inner, green * 0.8, leaf);
			glow *= 1.0 - 0.85 * leaf;
			inner = mix(inner, clay * 0.8, pot);
			glow *= 1.0 - 0.9 * pot;
		}
	}

	// ---- the glass itself: shadow of the frame, dust in the corners, slightly bent panes
	vec2 rim = h - abs(p);
	float edge = min(rim.x, rim.y);
	inner *= 0.55 + 0.45 * smoothstep(0.0, 0.07, edge);
	float dust = 0.012 + 0.05 * smoothstep(0.16, 0.0, edge) * (0.5 + 0.5 * rnd(s, 44.0));
	ALBEDO = mix(inner, vec3(0.42, 0.40, 0.36), dust);
	EMISSION = glow * (0.75 + 0.5 * rnd(s, 45.0));
	vec2 bend = (vec2(rnd(s, 46.0), rnd(s, 47.0)) - 0.5) * 0.030
			+ 0.006 * vec2(sin(p.x * 3.1 + s.x * 9.0 + p.y * 1.7), sin(p.y * 2.7 + s.y * 9.0));
	NORMAL = normalize((VIEW_MATRIX * vec4(n + right * bend.x + vec3(0.0, bend.y, 0.0), 0.0)).xyz);
	ROUGHNESS = mix(0.05, 0.16, dampness);
	SPECULAR = 0.75;
}
