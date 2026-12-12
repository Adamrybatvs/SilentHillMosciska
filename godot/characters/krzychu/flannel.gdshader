shader_type spatial;
render_mode cull_disabled;
uniform bool bias = false;

float stripe(float d, float half_width, float aa) {
    return 1.0 - smoothstep(half_width-aa, half_width+aa, abs(d));
}
vec3 yarn(float t, float aa) {
    float x = fract(t) - .5;
    vec3 red = vec3(.34,.012,.018);
    vec3 ink = vec3(.009,.007,.012);
    vec3 c = mix(red,ink,stripe(x,.14,aa));
    c = mix(c,ink,stripe(abs(x)-.314,.019,aa));
    c = mix(c,vec3(.55,.36,.19),stripe(abs(x)-.43,.026,aa));
    c = mix(c,vec3(.6,.52,.39),stripe(x,.011,aa));
    return c;
}
void fragment() {
    vec2 p = UV;
    if (bias) p = mat2(vec2(.707,.707),vec2(-.707,.707))*p;
    p = p / .095 + vec2(.45,.11);
    vec2 aa = clamp(fwidth(p)*.49,vec2(.002),vec2(.12));
    vec3 a = yarn(p.x,aa.x);
    vec3 b = yarn(p.y,aa.y);
    float weave = sin((p.x+p.y)*195.0)*(1.0-smoothstep(.002,.021,aa.x+aa.y));
    ALBEDO = mix(sqrt(a*b),mix(a,b,.5+.28*weave),.46);
    ROUGHNESS = .91;
    SPECULAR = .19;
}
