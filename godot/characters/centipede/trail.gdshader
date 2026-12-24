// The wet track the centipede leaves. INSTANCE_CUSTOM: x = 1 fresh .. 0 dry, y = a number of its own.
shader_type spatial;
render_mode depth_draw_never, shadows_disabled;

uniform sampler2D detail : filter_linear_mipmap, repeat_enable;

varying flat vec2 own;

void vertex() {
	own = INSTANCE_CUSTOM.xy;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float n = texture(detail, UV * 0.35 + own.y * 7.0).b + 0.6 * texture(detail, UV * 0.9 - own.y * 3.0).b;
	float edge = length(p) + (n - 0.8) * 1.1;
	ALPHA = (1.0 - smoothstep(0.45, 0.85, edge)) * own.x * 0.62;
	ALBEDO = vec3(0.020, 0.013, 0.006);
	ROUGHNESS = 0.08;
	SPECULAR = 0.7;
}
