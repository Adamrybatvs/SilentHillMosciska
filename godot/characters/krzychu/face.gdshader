shader_type spatial;
uniform sampler2D portrait : source_color, filter_linear_mipmap, repeat_disable;
varying vec3 local;
void vertex() {
    local = VERTEX;
}
void fragment() {
    // Align the tilted eye line, nose and smile with the sculpt in head space.
    float down = .119 - local.y;
    vec2 pixel = vec2(114.,134.) + vec2(1050.,-209.) * local.x
        + vec2(211.,1050.) * down;
    float mask = smoothstep(.015,.068,local.z);
    mask *= 1.0-smoothstep(.054,.078,abs(local.x));
    mask *= 1.0-smoothstep(.167,.191,local.y);
    mask *= smoothstep(-.006,.014,local.y);
    vec3 skin = vec3(.43,.197,.126);
    vec3 detail = texture(portrait,pixel / vec2(253.,304.)).rgb;
    ALBEDO = mix(skin,detail,.94 * mask);
    ROUGHNESS = .81;
    SPECULAR = .2;
}
