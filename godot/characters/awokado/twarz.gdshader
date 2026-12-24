// The portrait coordinates and the blend at the temples are baked by awokado_uv.
shader_type spatial;

uniform sampler2D portrait : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

void fragment() {
	vec3 base = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	vec3 face = texture(portrait, UV).rgb;
	// Compensate for the stronger shadow on the right of the indoor portrait.
	face *= mix(0.86, 1.30, smoothstep(0.28, 0.74, UV.x));
	ALBEDO = mix(base, face, COLOR.a * 0.91) * mix(UV2.y, 1.0, COLOR.a * 0.7);
	ROUGHNESS = UV2.x;
	SPECULAR = 0.28;
}
