// Pingo's skin under the coat and where the hair is short. COLOR = coat colour (linear), UV from build_pingo.py runs
// round the limb and along the lay of the hair, Granda's strands.png holds a tile of combed hair (normal in RG, shade in B).
shader_type spatial;
render_mode diffuse_lambert_wrap;

uniform sampler2D strands : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float dampness = 0.0;

void fragment() {
	vec3 t = texture(strands, UV).rgb;
	vec3 fine = texture(strands, UV * vec2(2.0, 2.3) + vec2(0.37, 0.11)).rgb;
	float tone = mix(t.b, fine.b, 0.4);
	float black = 1.0 - smoothstep(0.015, 0.05, max(COLOR.r, max(COLOR.g, COLOR.b)));
	vec3 c = COLOR.rgb * mix(0.70, 1.16, tone) + vec3(0.0065, 0.0080, 0.0112) * black;    // the sheen of the hairs over it
	ALBEDO = c * (1.0 - 0.35 * dampness);
	vec2 n = (t.rg - 0.5) * 0.65 + (fine.rg - 0.5) * 0.35;
	NORMAL_MAP = vec3(n + 0.5, 1.0);
	NORMAL_MAP_DEPTH = 0.55;
	ROUGHNESS = mix(0.78, 0.45, dampness);
	SPECULAR = 0.25;
}
