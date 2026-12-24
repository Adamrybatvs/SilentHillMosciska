// Luna's coat: hair cards from build_luna.py, after Granda's fur.gdshader but for pale hair.
// COLOR.rgb = colour of the hair (linear), COLOR.a = how dark it is at the root, UV.x picks one of eight tufts of
// fur.png, UV.y = 1 at the root and 0 at the tip. The strands run along BINORMAL.
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, alpha_to_coverage;

uniform sampler2D fur : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 drift;                 // how far the tips trail behind when she runs and jumps (her own space, metres)

varying vec3 nrm;
varying vec3 strand;
varying vec3 across;
varying vec3 lay;

void vertex() {
	float tip = 1.0 - UV.y;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gust = sin(TIME * 2.1 + w.x * 6.0 + w.z * 5.0) + 0.5 * sin(TIME * 4.7 + w.x * 12.0);
	VERTEX += (vec3(0.0010, -0.0004, 0.0008) * gust + drift) * tip * tip;
	nrm = (MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	strand = (MODELVIEW_MATRIX * vec4(BINORMAL, 0.0)).xyz;
	across = (MODELVIEW_MATRIX * vec4(TANGENT, 0.0)).xyz;
}

void fragment() {
	vec4 t = texture(fur, UV);
	float tip = 1.0 - UV.y;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.30;
	ALPHA_ANTIALIASING_EDGE = 0.25;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(fur, 0));
	// the lay of the coat, never flipped on the back of a card, rounded over each lock
	lay = normalize(normalize(nrm) + normalize(across) * (t.g - 0.5) * 1.3);
	// SDFGI has probes under the floor of the hall that see the bright fog: hair that looks down would glow.
	// So the ambient light gets a normal that never looks down; lamps and the sun use the true one.
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	float rise = dot(lay, up);
	NORMAL = normalize(lay + up * (max(rise, 0.05) - rise));
	float root = COLOR.a * (1.0 - smoothstep(0.0, 0.60, tip));
	vec3 c = COLOR.rgb * mix(vec3(1.0), vec3(0.46, 0.36, 0.28), root);        // pale hair is redder and darker at the root
	c *= mix(0.42, 1.16, t.r);
	ALBEDO = min(c, vec3(0.88));
	AO = (1.0 - 0.55 * root) * mix(0.62, 1.0, smoothstep(-0.8, 0.1, rise));
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = 0.72;
	SPECULAR = 0.18;
	BACKLIGHT = c * 0.40 * tip;
}

void light() {
	vec3 n = normalize(lay);
	vec3 s = normalize(strand + n * 0.12);
	float ndl = dot(n, LIGHT);
	float wrap = clamp((ndl + 0.40) / 1.40, 0.0, 1.0);
	float along = dot(s, LIGHT);
	float hair = sqrt(max(0.0, 1.0 - along * along));
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * wrap * mix(1.0, hair, 0.35) / PI;
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * BACKLIGHT * clamp(-ndl, 0.0, 1.0) / PI;
	float th = dot(s, normalize(LIGHT + VIEW));
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * pow(sqrt(max(0.0, 1.0 - th * th)), 40.0) * clamp(ndl * 1.4 + 0.1, 0.0, 1.0) * 0.010;
}
