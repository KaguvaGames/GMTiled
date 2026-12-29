// The village as a model: a tile that stands up. Slices of its picture, one behind the other, make it round.
precision highp float;
varying vec2 v_atlas;
varying vec3 v_world;
varying vec4 v_kind;
varying vec4 v_random;

uniform sampler2D u_form;       // which way the picture's edge lies, and how far it is
uniform vec4 u_atlas;           // width and height, 1: only the shadow
uniform vec4 u_season;          // snow, autumn, how dark it is, seconds
uniform vec3 u_sun;
uniform vec3 u_sun_colour;
uniform vec3 u_ambient;

uniform vec4 u_lamps[12];   // place and reach
uniform vec3 u_lamp_colour;

vec3 lamps(vec3 p, vec3 n) {
    float sum = 0.0;
    for (int i = 0; i < 12; i++) {
        vec3 d = u_lamps[i].xyz - p;
        float l = length(d);
        float near = clamp(1.0 - l / u_lamps[i].w, 0.0, 1.0);
        sum += near * near * (0.35 + 0.65 * max(0.0, dot(n, d / (l + 0.01))));
    }
    return u_lamp_colour * sum;
}

float hash(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void main() {
    vec4 c = texture2D(gm_BaseTexture, v_atlas);
    vec4 f = texture2D(u_form, v_atlas);
    float slice = v_kind.x;
    float kind = floor(v_kind.y + 0.5);   // 0 tree, 1 pine, 2 house, 3 rock, bush or barrel, 4 fence or sign, 5 hero, 6 coin
    float stand = v_kind.w;
    float middle = 1.0 - step(0.25, abs(slice));
    float house = 1.0 - step(0.5, abs(kind - 2.0));
    // the soft shadow in the picture itself is only for the flat map
    float need = mix(0.5, mix(0.05, 0.5, step(0.02, stand)), middle);
    if (c.a < need) discard;
    if (middle < 0.5 && stand < 0.02) discard;
    float edge = clamp(f.b * 12.0 / 9.0, 0.0, 1.0);
    float thick = v_kind.z * sqrt(max(0.0, 1.0 - (1.0 - edge) * (1.0 - edge)));
    if (house < 0.5 && kind < 3.5 && abs(slice) > thick + 0.6) discard;
    if (u_atlas.z > 0.5) {
        gl_FragColor = vec4(0.0, 0.0, 0.0, 1.0);
        return;
    }
    vec2 out_way = f.rg * 2.0 - 1.0;
    vec2 pixel = floor(v_atlas * u_atlas.xy);
    // round: slices in front look to the front, those behind to the back and up
    float round_way = kind < 3.5 ? clamp(slice / max(1.0, v_kind.z), -1.0, 1.0) : 0.6;
    vec3 n = normalize(vec3(out_way.x * (1.15 - edge), 0.25 + round_way * 0.9, -out_way.y * (1.15 - edge) + 0.12));
    float behind = step(0.5, -slice);
    // the chimney is not as deep as the house
    vec2 at = pixel - vec2(66.0, 116.0);
    if (house > 0.5 && slice < -8.5 && at.x > 54.0 && at.x < 67.0 && at.y < (at.x - 40.0) * 0.92 + 3.0) discard;
    if (house * behind > 0.5) {
        // walls and roof behind the front: the colour a little further in, in rows
        c = texture2D(gm_BaseTexture, v_atlas - out_way * 3.2 / u_atlas.xy);
        n = normalize(vec3(out_way.x, 0.02, -out_way.y) + 0.001);
        float roof = step(0.18, c.r - c.g);
        c.rgb *= mix(1.0, 0.86 + 0.14 * step(1.0, mod(-slice, 5.0)), roof);
        if (-slice > v_kind.z - 1.5) c.rgb *= 0.7;
    }
    float leaf = step(c.r, c.g) * step(c.b, c.g) * step(kind, 1.5);
    float grey = dot(c.rgb, vec3(0.35, 0.5, 0.15));
    float hue = v_random.g;
    vec3 autumn = hue < 0.4 ? vec3(2.05, 0.92, 0.28) : (hue < 0.75 ? vec3(2.15, 1.42, 0.36) : vec3(1.75, 0.55, 0.34));
    c.rgb = mix(c.rgb, grey * autumn, leaf * u_season.y * step(kind, 0.5) * 0.92);
    float glass = step(0.10, c.b - c.r) * step(0.6, c.b) * house * (1.0 - behind);
    float cap = noise(pixel * 0.33) * 0.55 + hash(pixel) * 0.2;
    float lie = max(leaf * 0.52, step(0.18, c.r - c.g) * house * 0.85) + max(0.0, n.z) * 0.6;
    float snow = smoothstep(cap, cap + 0.08, u_season.x * lie * step(kind, 4.5));
    c.rgb = mix(c.rgb, vec3(0.84, 0.88, 0.95), snow * (1.0 - glass) * 0.94);
    float low = clamp(v_world.z / 14.0, 0.0, 1.0);
    vec3 light = u_ambient * (0.72 + 0.28 * low) * (0.86 + 0.24 * n.z) + u_sun_colour * (0.16 + 0.84 * max(0.0, dot(n, u_sun))) * 0.95;
    light += pow(max(0.0, 1.0 - edge), 2.0) * u_sun_colour * max(0.0, dot(normalize(vec3(n.x, 0.0, n.z) + 0.001), u_sun)) * 0.35;
    light += lamps(v_world, n);
    vec3 lit = c.rgb * light;
    if (kind > 4.5 && kind < 5.5) lit = c.rgb * (light * 1.15 + 0.16);
    lit = mix(lit, vec3(1.35, 0.92, 0.42), glass * u_season.z);
    if (kind > 5.5) lit = c.rgb * (light * 0.6 + 0.45);
    gl_FragColor = vec4(mix(c.rgb, lit, stand), mix(c.a, 1.0, step(0.5, c.a)));
}
