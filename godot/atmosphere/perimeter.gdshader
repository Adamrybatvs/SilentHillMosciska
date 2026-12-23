shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, depth_draw_never, depth_test_disabled;

uniform sampler2D depth_map : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D wisps : repeat_enable, filter_linear_mipmap;
uniform vec3 mist_color : source_color;
uniform vec2 edge[15];

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
	// Fog is taken at this depth, so the bank ends up in the same colour as the fogged houses in front
	// of it. Without it the gaps between trees shone white in fog and stood out black at night.
	vec4 near = INV_PROJECTION_MATRIX * vec4(VERTEX.xy, 1.0, 1.0);
	VERTEX = near.xyz / -near.z * 60.0;
}

float cross2(vec2 a, vec2 b) {
	return a.x*b.y - a.y*b.x;
}

void fragment() {
	float depth = textureLod(depth_map, SCREEN_UV, 0.0).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV*2.0-1.0, depth, 1.0);
	vec3 delta = mat3(INV_VIEW_MATRIX) * (view.xyz / view.w);
	vec3 ray = normalize(delta);
	vec3 origin = CAMERA_POSITION_WORLD;
	// Only consider rays leaving the polygon. This also handles the two
	// recessed corners without mist showing through nearby walls.
	float exit_t = 2000.0;
	for (int i = 0; i < edge.length(); i++) {
		vec2 a = edge[i];
		vec2 segment = edge[(i+1)%edge.length()] - a;
		float det = cross2(ray.xz, segment);
		if (det > 0.00001) {
			vec2 diff = a - origin.xz;
			float u = cross2(diff, ray.xz) / det;
			float t = cross2(diff, segment) / det;
			if (u >= -0.00001 && u <= 1.00001 && t >= -0.5) {
				exit_t = min(exit_t, max(t, 0.0));
			}
		}
	}
	float beyond = length(delta) - exit_t;
	if (beyond < -22.0) { discard; }
	vec3 hit = origin + ray * max(exit_t, 4.0);
	vec2 uv = vec2(hit.x + hit.z*0.67, hit.y*1.6 - hit.z*0.32);
	float cloud = textureLod(wisps, uv*0.027 + vec2(TIME*0.008, -TIME*0.002), 0.0).r;
	float detail = textureLod(wisps, uv*0.077 - vec2(TIME*0.012, TIME*0.002), 0.0).r;
	float swirl = 0.73*cloud + 0.27*detail;
	// Taper into open sky, but keep the horizon closed during flight.
	float base = max(origin.y, 0.0);
	float height_fade = 1.0 - smoothstep(base + 3.0, base + 14.0 + swirl*11.0, hit.y);
	float bank = smoothstep(-11.0 - 10.0*swirl, 3.0, beyond);
	// Leave nearby ground visible to guide a player back out of the mist.
	ALPHA = bank * height_fade * smoothstep(0.0, 4.5, length(delta));
	ALBEDO = mist_color * (0.84 + 0.20*swirl);
}

