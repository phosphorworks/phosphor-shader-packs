// SPDX-FileCopyrightText: 2026 Phosphor Works Team
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// Large Format: a wide inkjet printer prints the window. A carriage goes left and right
// and moves down one band after each pass. Its heads are one band apart. Thus a band gets
// white first, then cyan, magenta, yellow and black, one ink in each pass. Together, the
// inks give the exact colors of the window. On a maximize, a restore or a snap, it prints
// over the old window.
//
// The carriage always starts at the top. When the window goes away, the carriage has one
// head, which takes the window away band by band.

#include <animation_uniforms.glsl>
#include <noise.glsl>
#include <covered_area.glsl>

const int kInks = 5; // white, cyan, magenta, yellow, black
const float kCarriage = 30.0; // width in pixels

vec3 inkColor(int ink)
{
    if (ink == 0) return vec3(0.96);
    if (ink == 1) return vec3(0.00, 0.72, 0.92);
    if (ink == 2) return vec3(0.92, 0.10, 0.56);
    if (ink == 3) return vec3(1.00, 0.86, 0.05);
    return vec3(0.10);
}

// Where the middle of the carriage is, in pixels from the left of the area.
// Even passes go right, odd passes go left.
float carriageAt(float pass, float width)
{
    float way = mix(-0.5 * kCarriage, width + 0.5 * kCarriage, fract(pass));
    return mod(floor(pass), 2.0) < 0.5 ? way : width - way;
}

vec4 pTransition(vec2 uv, float t)
{
    vec2 px = uv * rectSize();
    vec4 window = winAt(px);
    t = clamp(t, 0.0, 1.0);
    bool leaves = iIsReversed == 1;
    t = leaves ? 1.0 - t : t;
    if (leaves ? t >= 1.0 : (t >= 1.0 || wasVisible(px))) {
        return leaves ? vec4(0.0) : window;
    }
    vec4 before = leaves ? window : stillAt(px);
    // What the printer prints. It prints nothing over a window that goes away.
    vec4 print = leaves ? vec4(0.0) : window;
    int heads = leaves ? 1 : kInks;
    if (leaves ? !inFrame(px) : !inArea(px)) {
        return leaves ? shadowAt(px, 1.0 - t) : before * (1.0 - t) + shadowAt(px, t);
    }
    vec4 area = leaves ? vec4(frameLo(), frameHi()) : wholeArea();
    vec2 size = area.zw - area.xy;
    vec2 p = px - area.xy;

    float bands = max(floor(p_bands + 0.5), 1.0);
    float bandPx = size.y / bands;
    float band = clamp(floor(p.y / bandPx), 0.0, bands - 1.0);
    float pass = min(t / 0.985, 1.0) * (bands + float(heads) - 1.0);
    float head = carriageAt(pass, size.x);
    bool right = mod(floor(pass), 2.0) < 0.5;

    // How much of each ink is on the paper here.
    float laid[5];
    float gone = 0.0; // how much of the old window the first pass took away
    for (int i = 0; i < kInks; ++i) {
        float since = pass - (band + float(i)); // passes since this ink started on this band
        float on = 0.0;
        if (since >= 1.0) {
            on = 1.0;
        } else if (since > 0.0) {
            // Behind the carriage. The drops land a little unevenly.
            float behind = right ? head - p.x : p.x - head;
            on = smoothstep(0.0, 14.0, behind + 14.0 * (hash12(floor(px / 1.5) + float(i) * 19.0) - 0.5));
        }
        if (i == 0) {
            gone = on;
        }
        // Fresh ink shows the lines of the nozzles until the next passes cover them.
        float fresh = (1.0 - smoothstep(0.6, 2.2, since)) * (1.0 - smoothstep(0.86, 0.985, t));
        float line = 0.5 + 0.5 * cos(6.2831853 * (p.y / 4.0 + float(i) * 0.2));
        laid[i] = on * (1.0 - 0.38 * p_nozzles * fresh * line);
    }

    // Split the color into inks. Black takes only part of the dark tones, so that
    // the three colors do most of the work. Together they give the color back exactly.
    vec3 rgb = max(print.rgb / max(print.a, 1.0e-3), vec3(0.0));
    // The inks reflect at most white, so a highlight of HDR content is a factor.
    float bright = max(max(max(rgb.r, rgb.g), rgb.b), 1.0);
    rgb /= bright;
    float k = 1.0 - max(max(rgb.r, rgb.g), rgb.b);
    k *= k;
    vec3 cmy = k > 0.999 ? vec3(0.0) : 1.0 - rgb / (1.0 - k);
    vec3 color = 1.0 - cmy * vec3(laid[1], laid[2], laid[3]);
    color *= 1.0 - k * laid[4];
    if (!inFrame(px)) {
        color = rgb; // the shadow is not printed, it comes in as it is
    }
    vec4 c = vec4(color * bright, 1.0) * laid[0] * print.a;
    c += before * (1.0 - mix(gone, laid[0], print.a));

    // The carriage, over the bands that it prints on in this pass.
    float top = (floor(pass) - float(heads) + 1.0) * bandPx;
    vec2 q = vec2(p.x - head, p.y - top);
    float tall = float(heads) * bandPx;
    float fade = p_carriage * smoothstep(0.0, 0.03, t) * (1.0 - smoothstep(0.96, 1.0, t));
    vec2 out2 = vec2(abs(q.x) - 0.5 * kCarriage, abs(q.y - 0.5 * tall) - 0.5 * tall);
    float away = max(out2.x, out2.y);
    c = mix(c, vec4(0.0, 0.0, 0.0, 1.0), 0.40 * exp(-max(away, 0.0) / 7.0) * step(0.0, away) * step(away, 30.0) * fade);
    if (away < 0.0) {
        float slot = clamp(floor(q.y / bandPx), 0.0, float(heads) - 1.0);
        int ink = heads - 1 - int(slot); // black is at the top, white at the bottom
        float side = q.x / (0.5 * kCarriage);
        vec3 body = mix(vec3(0.17, 0.18, 0.21), vec3(0.30, 0.32, 0.36), sqrt(max(1.0 - side * side, 0.0)));
        float inSlot = fract(q.y / bandPx) * bandPx;
        float gap = min(inSlot, bandPx - inSlot);
        float tank = step(abs(q.x), 0.24 * kCarriage) * step(5.0, gap);
        body = mix(body, inkColor(ink) * (0.82 + 0.18 * (1.0 - abs(side))), tank);
        c = mix(c, vec4(body, 1.0), fade);
    }
    return c;
}
