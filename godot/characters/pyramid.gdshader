shader_type spatial;
render_mode cull_disabled;

uniform sampler2D patina : repeat_enable, filter_linear_mipmap;
uniform vec3 tint : source_color;
uniform float metal;
uniform float stain;
varying vec3 rest;

void vertex() {
	rest = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
}

void fragment() {
	vec2 p = vec2(rest.x + 0.81 * rest.z, rest.y - 0.4 * rest.z);
	float grime = texture(patina, p * 0.23 + 0.3).r;
	float pits = texture(patina, p * 3.2).r;
	float scratches = texture(patina, p * vec2(14.0, 1.8)).r;
	float grain = texture(patina, p * 22.0).r;
	float hem = smoothstep(0.32, 0.94, -rest.y) * (1.0 - metal);
	float wet = smoothstep(0.62, 0.83, grime * 0.68 + pits * 0.19 + scratches * 0.12 + grain * 0.07 + stain + hem * 0.21);
	vec3 base = tint * max(0.08, 1.1 * grime + 0.77 * grain + 0.42 * scratches - 0.39);
	base = mix(base, vec3(0.10, 0.032, 0.013) * pits, metal * smoothstep(0.43, 0.76, pits));
	ALBEDO = mix(base, vec3(0.082, 0.005, 0.004) * (0.25 + pits), wet) * (1.0 - 0.53 * hem);
	METALLIC = metal * (1.0 - wet);
	ROUGHNESS = clamp(0.69 + 0.4 * (pits - 0.5) - 0.21 * wet - 0.16 * metal, 0.24, 0.9);
	SPECULAR = 0.36;
}
