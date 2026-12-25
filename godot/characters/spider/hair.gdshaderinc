// The spiders' hair: cards from build_spider.py. COLOR.rgb = square root of the colour, COLOR.a = how pale the tips are, UV.x picks a
// tuft of hairs.png, UV.y = 0 at the root and 1 at the tip, UV2.x = metres that hang free. The strands run along BINORMAL.
// Long hair falls towards the ground whichever way the spider sits.
// Included by hair.gdshader and by ../stork/neck_hair.gdshader, which bends it first (NECK).

render_mode cull_disabled, depth_draw_opaque, alpha_to_coverage;

uniform sampler2D hairs : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float shiver = 0.0022;

varying vec3 nrm;
varying vec3 strand;

void vertex() {
#ifdef NECK
	bend(VERTEX, NORMAL, BINORMAL);
#endif
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 down = normalize(transpose(mat3(MODEL_MATRIX)) * vec3(0.0, -1.0, 0.0));
	VERTEX += (down - vec3(0.0, -1.0, 0.0)) * UV2.x * 0.86;
	float t = UV.y * UV.y;
	float gust = sin(TIME * 2.3 + w.x * 7.0 + w.z * 5.0) + 0.6 * sin(TIME * 17.0 + w.x * 31.0 + w.y * 27.0);
	VERTEX += vec3(1.0, 0.3, 0.7) * gust * t * (shiver * 0.35 + UV2.x * 0.035);
	nrm = (MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	strand = (MODELVIEW_MATRIX * vec4(BINORMAL, 0.0)).xyz;
}

void fragment() {
	vec4 t = texture(hairs, UV);
	vec2 size = vec2(textureSize(hairs, 0));
	vec2 dx = dFdx(UV * size), dy = dFdy(UV * size);
	float mip = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy))));
	ALPHA = clamp(t.a * (1.0 + mip * 0.30), 0.0, 1.0);                       // thin hairs must not vanish with distance
	ALPHA_SCISSOR_THRESHOLD = 0.34;
	ALPHA_ANTIALIASING_EDGE = 0.25;
	ALPHA_TEXTURE_COORDINATE = UV * size;
	float tip = UV.y;
	vec3 c = COLOR.rgb * COLOR.rgb * mix(0.45, 1.25, t.r);
	c = mix(c * 0.55, c * 1.25 + vec3(0.060, 0.046, 0.032) * COLOR.a * t.r, smoothstep(0.10, 0.95, tip));
	ALBEDO = c;
	AO = mix(0.35, 1.0, smoothstep(0.0, 0.5, tip));
	AO_LIGHT_AFFECT = 0.7;
	ROUGHNESS = 0.6;
	SPECULAR = 0.3;
	NORMAL = normalize(nrm);
	BACKLIGHT = c * tip;
}

void light() {
	vec3 n = normalize(nrm);
	vec3 s = normalize(strand);
	float ndl = dot(n, LIGHT);
	float wrap = clamp((ndl + 0.45) / 1.45, 0.0, 1.0);
	float along = dot(s, LIGHT);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (wrap * mix(1.0, sqrt(max(0.0, 1.0 - along * along)), 0.45) + BACKLIGHT * clamp(-ndl, 0.0, 1.0)) / PI;
	float th = dot(s, normalize(LIGHT + VIEW));
	float shine = pow(sqrt(max(0.0, 1.0 - th * th)), 60.0);
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * shine * clamp(ndl * 1.3 + 0.25, 0.0, 1.0) * 0.011;
}
