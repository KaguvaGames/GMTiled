// The village as a model: snowflakes, leaves, fireflies, smoke and the light around lamps.
attribute vec3 in_Position;     // three random numbers
attribute vec4 in_Colour;       // more of them
attribute vec2 in_TextureCoord; // the corner
varying vec2 v_corner;
varying vec4 v_look;

uniform vec3 u_eye;
uniform vec3 u_right;
uniform vec3 u_up;
uniform vec3 u_ahead;
uniform vec4 u_lens;    // zoom x, zoom y, near, far
uniform float u_flip;   // surfaces lie the other way up in Direct3D and OpenGL

vec4 see(vec3 p) {
    vec3 d = p - u_eye;
    float w = dot(d, u_ahead);
    float k = u_lens.w / (u_lens.w - u_lens.z);
    return vec4(dot(d, u_right) * u_lens.x, dot(d, u_up) * u_lens.y * u_flip, k * (w - u_lens.z), w);
}

uniform vec4 u_what;       // 0 snow, 1 leaves, 2 fireflies, 3 smoke, 4 lamps; seconds; how many are there; size
uniform vec4 u_middle;     // the box they fly in
uniform vec4 u_spots[12];

void main() {
    vec3 r = in_Position;
    float t = u_what.y;
    float size = u_what.w;
    float seen = step(in_Colour.a, u_what.z);
    vec3 p;
    v_look = vec4(r, 1.0);
    float turn = 0.0;
    if (u_what.x < 1.5) {
        float fall = u_what.x < 0.5 ? 26.0 + 22.0 * in_Colour.r : 13.0 + 12.0 * in_Colour.r;
        vec3 box = vec3(u_middle.w * 2.0, u_middle.w * 1.5, 190.0);
        vec3 q = r * box + vec3(t * (9.0 + 14.0 * in_Colour.g) + sin(t * 1.3 + in_Colour.b * 30.0) * 7.0, sin(t + in_Colour.r * 40.0) * 6.0, -t * fall);
        q.xy -= u_middle.xy;
        q = mod(q, box);
        p = vec3(q.xy - box.xy * 0.5 + u_middle.xy, q.z);
        size *= 0.6 + 0.7 * in_Colour.g;
        turn = u_what.x * (t * 2.0 + in_Colour.b * 20.0);
    }
    else if (u_what.x < 2.5) {
        p = vec3((r.xy - 0.5) * vec2(2.0, 1.5) * u_middle.w + u_middle.xy, 5.0 + 26.0 * r.z);
        p += vec3(sin(t * 0.6 + in_Colour.r * 50.0), cos(t * 0.5 + in_Colour.g * 50.0), sin(t * 0.8 + in_Colour.b * 50.0) * 0.5) * 13.0;
        v_look.a = pow(0.5 + 0.5 * sin(t * (1.0 + in_Colour.r) + in_Colour.b * 60.0), 3.0);
    }
    else {
        int which = int(floor(r.x * 11.99));
        vec4 spot = vec4(0.0);
        for (int i = 0; i < 12; i++) if (i == which) spot = u_spots[i];
        p = spot.xyz;
        if (u_what.x < 3.5) {
            float age = fract(t * 0.16 + r.y);
            p += vec3(age * age * 30.0 + sin(age * 9.0 + r.z * 9.0) * 3.0 * age, -4.0, age * 58.0);
            size *= 0.45 + 1.7 * age;
            v_look.a = (1.0 - age) * min(1.0, age * 6.0) * step(0.5, spot.w);
        }
        else {
            size *= spot.w;
            v_look.a = step(in_Colour.a, 0.0001 + u_what.z) * step(0.001, spot.w);
        }
    }
    v_corner = in_TextureCoord;
    vec2 k = vec2(in_TextureCoord.x * cos(turn) - in_TextureCoord.y * sin(turn), in_TextureCoord.x * sin(turn) + in_TextureCoord.y * cos(turn));
    p += (u_right * k.x + u_up * k.y) * size * seen;
    gl_Position = see(p);
}
