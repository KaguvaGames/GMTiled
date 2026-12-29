// The village as a model: made once from the atlas, the way to each picture's edge and how far it is.
precision highp float;
varying vec2 v_place;
uniform vec4 u_size;

void main() {
    vec2 way = vec2(0.0);
    float near = 12.0;
    for (int i = 0; i < 24; i++) {
        float a = float(i) * 0.2617994;
        vec2 d = vec2(cos(a), sin(a));
        float hit = 12.0;
        for (int j = 1; j < 12; j++) {
            float r = float(j);
            float there = texture2D(gm_BaseTexture, v_place + d * r / u_size.xy).a;
            if (there < 0.5 && r < hit) hit = r;
        }
        near = min(near, hit);
        way += d * (1.0 - hit / 12.0);
    }
    float l = length(way);
    if (l > 0.01) way /= l;
    way *= clamp(l * 0.6, 0.0, 1.0);
    gl_FragColor = vec4(way * 0.5 + 0.5, near / 12.0, 1.0);
}
