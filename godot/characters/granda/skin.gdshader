// Granda's skin where the hair is short (face, legs). COLOR = coat colour (linear), UV from build_granda.py runs
// round the limb and along the lay of the hair, strands.png holds a tile of combed hair (normal in RG, shade in B).
shader_type spatial;
render_mode diffuse_lambert_wrap;

uniform sampler2D strands : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float dampness = 0.0;

void fragment() {
	vec3 t = texture(strands, UV).rgb;
	vec3 fine = texture(strands, UV * vec2(2.0, 2.3) + vec2(0.37, 0.11)).rgb;
	float tone = mix(t.b, fine.b, 0.4);
	ALBEDO = COLOR.rgb * mix(0.70, 1.16, tone) * (1.0 - 0.35 * dampness);
	vec2 n = (t.rg - 0.5) * 0.65 + (fine.rg - 0.5) * 0.35;
	NORMAL_MAP = vec3(n + 0.5, 1.0);
	NORMAL_MAP_DEPTH = 0.55;
	ROUGHNESS = mix(0.78, 0.45, dampness);
	SPECULAR = 0.25;
}
