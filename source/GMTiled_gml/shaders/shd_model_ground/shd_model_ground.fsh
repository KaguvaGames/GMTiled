// The village as a model: the ground, which is the map itself, and the sides of the piece of land.
precision highp float;
varying vec3 v_world;
varying vec4 v_screen;
varying float v_far;

uniform sampler2D u_shadow;
uniform sampler2D u_mirror;
uniform vec4 u_map;        // width, height, map pixels in a screen pixel at distance 1, 1: the sides
uniform vec4 u_time;       // seconds, how far the model stands up, snow, autumn
uniform vec3 u_sun;
uniform vec3 u_sun_colour;
uniform vec3 u_ambient;
uniform vec3 u_sky;
uniform vec3 u_eye_at;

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

// the map's pixels stay sharp, and their edges smooth
vec3 pixels(vec2 p) {
    float wide = max(0.02, v_far * u_map.z);
    vec2 q = p - 0.5;
    vec2 f = clamp((fract(q) - 0.5) / wide + 0.5, 0.0, 1.0);
    if (wide > 1.0) f = fract(q);
    return texture2D(gm_BaseTexture, (floor(q) + 0.5 + f) / u_map.xy).rgb;
}

float shade(vec2 p) {
    vec2 o = 1.3 / u_map.xy;
    vec2 u = p / u_map.xy;
    float s = texture2D(u_shadow, u).r * 2.0;
    s += texture2D(u_shadow, u + vec2(o.x, o.y)).r;
    s += texture2D(u_shadow, u + vec2(-o.x, o.y)).r;
    s += texture2D(u_shadow, u + vec2(o.x, -o.y)).r;
    s += texture2D(u_shadow, u + vec2(-o.x, -o.y)).r;
    return s / 6.0;
}

void main() {
    vec2 at = v_world.xy;
    vec2 cell = floor(at);
    float side = u_map.w;
    vec3 c = pixels(clamp(at, vec2(1.0), u_map.xy - 1.0));
    float wet = smoothstep(0.04, 0.12, c.b - c.g) * smoothstep(0.1, 0.25, c.b - c.r);
    float stand = u_time.y;
    vec3 n = vec3(0.0, 0.0, 1.0);
    if (side > 0.5) {
        // the cut sides: grass, earth and stones, and water where a river leaves the map
        float along = at.x + at.y;
        float down = -v_world.z;
        float a = floor(along);
        float d = floor(down);
        float rough = noise(vec2(a * 0.035, 3.0)) * 46.0 + noise(vec2(a * 0.13, 9.0)) * 16.0;
        if (down > 34.0 + rough) discard;
        float band = noise(vec2(a * 0.05, d * 0.22));
        vec3 earth = mix(vec3(0.42, 0.28, 0.19), vec3(0.56, 0.39, 0.26), band);
        earth = mix(earth, vec3(0.52, 0.50, 0.52), step(0.86, noise(vec2(floor(a / 5.0) * 5.0 + 0.3, floor(d / 4.0) * 4.0))));
        earth *= 0.94 + 0.12 * hash(vec2(a, d));
        earth *= 1.0 - down / 170.0;
        float grass = step(d, 3.0 + floor(noise(vec2(a * 0.6, 1.0)) * 6.0));
        vec3 green = mix(c * 0.86, vec3(0.88, 0.92, 0.98), u_time.z);
        vec3 col = mix(earth, green, grass);
        float fall = noise(vec2(a * 0.5, d * 0.05 - u_time.x * 2.4)) * 0.6 + noise(vec2(a * 1.3, d * 0.09 - u_time.x * 4.0)) * 0.4;
        vec3 water = mix(vec3(0.20, 0.47, 0.74), vec3(0.86, 0.95, 1.0), smoothstep(0.52, 0.72, fall));
        col = mix(col, water, wet);
        vec3 look = u_map.w > 1.5 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0);
        gl_FragColor = vec4(col * (u_ambient * 1.15 + u_sun_colour * max(0.0, dot(look, u_sun)) + lamps(v_world, look)), 1.0);
        return;
    }
    float snowy = u_time.z * (1.0 - wet);
    if (snowy > 0.0) {
        float cover = noise(cell * 0.045) * 0.5 + noise(cell * 0.17) * 0.3 + hash(cell) * 0.2;
        float on = smoothstep(cover - 0.04, cover + 0.04, snowy * 1.06);
        float path = smoothstep(0.02, 0.12, c.r - c.g);
        vec3 white = mix(vec3(0.83, 0.87, 0.94), vec3(0.72, 0.78, 0.89), noise(cell * 0.09));
        white = mix(white, vec3(0.66, 0.65, 0.70), path * 0.75);
        white *= 0.97 + 0.05 * hash(cell + 7.0);
        c = mix(c, white, on * 0.93);
    }
    c = mix(c, vec3(c.g * 1.02, c.g * 0.80, c.b * 0.62), u_time.w * (1.0 - wet) * 0.42 * step(c.r, c.g));
    float dark = mix(1.0, shade(at), stand);
    vec3 light = u_ambient + u_sun_colour * max(0.0, u_sun.z) * dark + lamps(v_world, n);
    vec3 lit = c * light;
    if (wet > 0.0) {
        // water: the sky and what stands beside it, in ripples of whole map pixels
        vec2 q = floor(at * 0.5) * 2.0;
        float r1 = noise(q * vec2(0.055, 0.16) + vec2(u_time.x * 0.25, u_time.x * 0.9));
        float r2 = noise(q * vec2(0.11, 0.30) - vec2(u_time.x * 0.30, u_time.x * 0.55));
        vec2 ripple = vec2(r1 - 0.5, r2 - 0.5);
        vec2 s = v_screen.xy / v_screen.z * 0.5 + 0.5;
        s.y = 1.0 - s.y;
        vec4 m = texture2D(u_mirror, s + ripple * vec2(0.010, 0.022));
        vec3 view = normalize(u_eye_at - v_world);
        float slant = pow(1.0 - clamp(view.z, 0.0, 1.0), 2.2);
        vec3 deep = mix(vec3(0.05, 0.24, 0.42), vec3(0.11, 0.42, 0.62), r1);
        vec3 w = deep * (light * 0.9 + 0.08);
        w = mix(w, u_sky, 0.18 + 0.62 * slant);
        w = mix(w, m.rgb, m.a * (0.45 + 0.35 * slant));
        vec3 bump = normalize(vec3(ripple * 0.55, 1.0));
        float glint = pow(max(0.0, dot(reflect(-view, bump), u_sun)), 90.0);
        w += u_sun_colour * glint * 1.5 * dark;
        w += lamps(v_world, bump) * smoothstep(0.55, 0.8, r2) * 0.5;
        float foam = smoothstep(0.62, 0.80, c.r);
        w = mix(w, vec3(0.92, 0.97, 1.0) * (light * 0.85 + 0.1), foam);
        w = mix(w, vec3(0.78, 0.88, 0.96) * light, u_time.z * smoothstep(0.42, 0.50, noise(floor(at * 0.5) * 0.08)) * 0.75);
        lit = mix(lit, w, wet * stand);
    }
    gl_FragColor = vec4(mix(c, lit, stand), 1.0);
}
