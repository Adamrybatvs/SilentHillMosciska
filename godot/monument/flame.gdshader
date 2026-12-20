shader_type spatial;
render_mode unshaded, cull_disabled;

varying float height;

void vertex() {
	height = UV.y;
	float t = TIME + dot(NODE_POSITION_WORLD.xz, vec2(3.1, 1.8));
	float tip = 1.0 - height;
	VERTEX.xz *= 0.23 + height;
	VERTEX.y = (VERTEX.y + 0.054) * (0.95 + 0.13 * sin(12.7*t) + 0.07 * sin(23.0*t));
	VERTEX.x += tip * tip * (0.017 * sin(7.0*t) + 0.009 * sin(17.2*t));
}

void fragment() {
	ALBEDO = mix(vec3(3.6, 0.52, 0.02), vec3(9.0, 6.2, 1.8), smoothstep(0.12, 0.8, height));
}
