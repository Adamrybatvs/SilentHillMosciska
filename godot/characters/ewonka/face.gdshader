shader_type spatial;
// Ewonka's face: the frontal photo, faded into plain skin outside the face.
// "local" is head-local (x, height, front) of build_ewonka.py; she faces +Z.
uniform sampler2D portrait : source_color, filter_linear_mipmap, repeat_disable;
varying vec3 local;
void vertex() {
    local = VERTEX;
}
void fragment() {
    float mask = smoothstep(.015,.068,local.z);
    mask *= 1.0-smoothstep(.058,.074,abs(local.x));
    // the hair is modelled; below the fringe the photo shows a little of it, which is fine
    mask *= 1.0-smoothstep(.185,.205,local.y);
    // below the chin the photo shows the sweater: fade to plain skin
    mask *= smoothstep(.0,.02,local.y);
    vec3 skin = vec3(.50,.30,.20);
    // the photo is lit from her left: her right cheek is about half as bright, so even it out
    float gain = mix(1.3, .68, smoothstep(-.05,.05,local.x));
    vec3 detail = texture(portrait,UV).rgb * gain;
    ALBEDO = mix(skin,detail,mask);
    ROUGHNESS = .75;
    SPECULAR = .25;
}
