// Car windows and lamp covers: see-through straight on, more and more a mirror at a flat angle.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;

uniform vec3 tint = vec3(0.012, 0.017, 0.015);
uniform float body = 0.45;                 // how much of the inside the glass hides when seen straight on
uniform float dampness = 0.0;

void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = tint;
	ALPHA = mix(body, 0.97, edge);
	SPECULAR = 0.95;
	ROUGHNESS = mix(0.03, 0.14, dampness);
	CLEARCOAT = 0.8;
	CLEARCOAT_ROUGHNESS = 0.03;
}
