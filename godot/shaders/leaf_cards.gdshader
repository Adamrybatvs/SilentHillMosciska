// Leafy twigs on alpha-tested cards (realism.py, make_foliage_atlas.py). The vertex colour holds the
// species tint and the shade baked by crown depth, the vertex normal follows the crown, not the card.
// No alpha_to_coverage: it moves the leaves to the transparent pass, where mesh fences cut them out,
// the shop's VoxelGI blackens them and every hidden leaf is shaded.
shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform sampler2D atlas_col : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D atlas_dat : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float dampness = 0.0;
uniform float wind = 1.0;
uniform float roughness = 0.62;

varying float gust;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// slow sway of the whole crown, then a quicker flutter that differs from twig to twig
	float t = TIME * wind;
	float lift = smoothstep(0.3, 7.0, w.y);
	vec3 sway = vec3(sin(t * 0.7 + w.x * 0.11 + w.z * 0.07), 0.0, cos(t * 0.53 + w.z * 0.13)) * 0.045 * lift;
	float f = dot(w, vec3(3.1, 2.3, 2.7));
	sway += vec3(sin(t * 2.3 + f), 0.6 * sin(t * 1.9 + f * 1.3), cos(t * 2.1 + f * 0.9)) * 0.011;
	VERTEX += sway * wind;
	gust = f;
}

void fragment() {
	vec4 col = texture(atlas_col, UV);
	vec3 dat = texture(atlas_dat, UV).rgb;
	// Mip levels average the coverage away: widen it so distant crowns do not go bald.
	vec2 px = UV * vec2(textureSize(atlas_col, 0));
	float lod = max(0.0, 0.5 * log2(max(dot(dFdx(px), dFdx(px)), dot(dFdy(px), dFdy(px)))));
	ALPHA = col.a * (1.0 + min(lod, 5.0) * 0.13);
	ALPHA_SCISSOR_THRESHOLD = 0.42;

	// the renderer turns the normal round on back faces; the crown normal must stay as it is
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	vec2 r = (dat.rg * 2.0 - 1.0) * mix(0.85, 0.25, clamp(lod * 0.3, 0.0, 1.0));
	NORMAL = normalize(n + TANGENT * r.x + BINORMAL * r.y);

	ALBEDO = COLOR.rgb * col.rgb * 2.0 * (1.0 - 0.20 * dampness);
	BACKLIGHT = COLOR.rgb * vec3(1.15, 1.25, 0.45) * dat.b * (1.0 - 0.45 * dampness);
	ROUGHNESS = mix(roughness, 0.46, dampness * 0.6);
	// The crown normal often points away from the eye on the rim of a crown; the highlight then
	// blows up and frosts the tree tops against a low sun.
	SPECULAR = 0.22 * smoothstep(0.05, 0.45, dot(NORMAL, VIEW));
	AO = clamp(0.35 + dot(COLOR.rgb, vec3(2.4)), 0.35, 1.0);
	AO_LIGHT_AFFECT = 0.0;
}
