// The spiders' eyes (build_spider.py). COLOR.r = kind (square root): 0 black spider eye, 0.707 dead human eye, 1 human eye with several
// pupils. UV.x = ten times the radius. The human ones follow the camera, whichever way the head is turned; all of them throw
// the torch back at whoever holds it, as real spiders' eyes do, so points of light show before the spider does.
shader_type spatial;

varying vec3 dir;
varying vec3 gaze;
varying flat float kind;

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i.x + i.y * 57.0), b = hash(i.x + 1.0 + i.y * 57.0), c = hash(i.x + (i.y + 1.0) * 57.0), d = hash(i.x + 1.0 + (i.y + 1.0) * 57.0);
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	kind = COLOR.r;
	dir = NORMAL;
	vec3 centre = VERTEX - NORMAL * UV.x * 0.1;
	vec3 want = normalize((inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz - centre);
	float beat = floor(TIME * 2.3 + sign(centre.x) * 0.31);                       // small jerks, each eye on its own
	want += (vec3(hash(beat), hash(beat + 7.0), 0.0) - 0.5) * 0.10;
	vec3 ahead = vec3(0.0, 0.0, -1.0);
	float off = acos(clamp(dot(normalize(want), ahead), -1.0, 1.0));
	gaze = normalize(mix(ahead, normalize(want), clamp(0.50 / max(off, 0.001), 0.0, 1.0)));
}

void fragment() {
	vec3 d = normalize(dir);
	vec3 g = normalize(gaze);
	float a = acos(clamp(dot(d, g), -1.0, 1.0));
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), g));
	vec2 p = vec2(dot(d, side), dot(d, cross(g, side)));
	vec3 c = vec3(0.003, 0.002, 0.003);
	float eyeshine = 1.0;
	if (kind > 0.5) {
		bool many = kind > 0.85;
		float ang = atan(p.y, p.x);
		float web = abs(noise(vec2(ang * 5.0, a * 9.0)) + 0.5 * noise(vec2(ang * 13.0 + 3.0, a * 21.0)) - 0.75);
		float vein = (1.0 - smoothstep(0.0, 0.085, web)) * smoothstep(0.40, 0.85, a);
		vec3 white = many ? vec3(0.36, 0.29, 0.18) : vec3(0.33, 0.31, 0.25);
		white = mix(white, vec3(0.30, 0.03, 0.02), clamp(vein * 0.9 + smoothstep(0.65, 1.25, a) * 0.55, 0.0, 1.0));
		float fibre = noise(vec2(ang * 14.0, a * 5.0));
		float iris_r = many ? 0.52 : 0.44;
		vec3 iris = many ? mix(vec3(0.30, 0.19, 0.02), vec3(0.09, 0.035, 0.008), fibre) : mix(vec3(0.40, 0.44, 0.43), vec3(0.17, 0.21, 0.22), fibre);
		iris *= mix(1.0, 0.25, smoothstep(iris_r - 0.10, iris_r, a));
		c = mix(iris, white, smoothstep(iris_r - 0.02, iris_r + 0.05, a));
		float hole;
		if (many) {
			hole = min(length(p - vec2(0.17, 0.09)) - 0.095, length(p - vec2(-0.15, 0.15)) - 0.075);
			hole = min(hole, min(length(p - vec2(-0.06, -0.17)) - 0.110, length(p - vec2(0.21, -0.19)) - 0.050));
			hole = min(hole, length(p - vec2(-0.27, -0.06)) - 0.045);
		} else {
			hole = a - 0.075;
			c = mix(c, vec3(0.38, 0.40, 0.38), 0.30 * (1.0 - smoothstep(0.10, 0.50, a)));              // clouded over
		}
		float pupil = 1.0 - smoothstep(-0.012, 0.018, hole);
		c = mix(c, vec3(0.002), pupil);
		eyeshine = many ? 0.55 * pupil : 0.10 + 0.5 * pupil;
		c *= mix(0.45, 1.0, 1.0 - smoothstep(0.25, 0.95, abs(d.y)));                               // the lids shade it
	}
	ALBEDO = c;
	ROUGHNESS = 0.07;
	SPECULAR = 0.65;
	METALLIC = 0.0;
	BACKLIGHT = vec3(eyeshine, kind, 0.0);
}

void light() {
	float ndl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * mix(ndl, clamp((ndl + 0.3) / 1.3, 0.0, 1.0), 0.5) / PI;
	vec3 h = normalize(LIGHT + VIEW);
	float glint = pow(clamp(dot(NORMAL, h), 0.0, 1.0), 900.0) * 22.0 + pow(clamp(dot(NORMAL, h), 0.0, 1.0), 60.0) * 0.10;
	float back = smoothstep(0.984, 0.9996, dot(LIGHT, VIEW)) * smoothstep(0.25, 0.85, dot(NORMAL, VIEW));
	vec3 tapetum = BACKLIGHT.y > 0.85 ? vec3(1.0, 0.34, 0.10) : (BACKLIGHT.y > 0.5 ? vec3(0.95, 0.95, 0.80) : vec3(0.62, 1.0, 0.74));
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * (glint * ndl + back * BACKLIGHT.x * tapetum * 1.6);
}
