// The village as a model: soft copies of the picture, and the finished one.
precision highp float;
varying vec2 v_place;
uniform sampler2D u_soft;
uniform sampler2D u_glow;
uniform vec4 u_job;     // 0 blur, 1 bright parts and blur, 2 finish; step x, step y, how strong
uniform vec4 u_focus;   // the sharp band: middle, half its height; warmth, vignette

void main() {
    if (u_job.x < 1.5) {
        vec3 sum = vec3(0.0);
        float all_of = 0.0;
        for (int i = -5; i <= 5; i++) {
            float k = exp(-float(i * i) / 12.0);
            vec3 s = texture2D(gm_BaseTexture, clamp(v_place + u_job.yz * float(i), 0.001, 0.999)).rgb;
            if (u_job.x > 0.5) s *= smoothstep(0.82, 1.1, max(s.r, max(s.g, s.b)));
            sum += s * k;
            all_of += k;
        }
        gl_FragColor = vec4(sum / all_of, 1.0);
        return;
    }
    vec3 c = texture2D(gm_BaseTexture, v_place).rgb;
    float far = smoothstep(u_focus.y, u_focus.y + 0.46, abs(v_place.y - u_focus.x));
    c = mix(c, texture2D(u_soft, v_place).rgb, far * u_job.w);
    vec3 g = texture2D(u_glow, v_place).rgb;
    c += g * 0.55 * u_job.w;
    vec2 d = v_place - 0.5;
    vec3 graded = c * c * (3.0 - 2.0 * min(c, vec3(1.0)));
    c = mix(c, graded, 0.30 * u_job.w);
    c *= 1.0 - dot(d, d) * u_focus.w;
    gl_FragColor = vec4(c, 1.0);
}
