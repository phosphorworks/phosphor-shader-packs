// SPDX-FileCopyrightText: 2026 Phosphor Works Team
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// Tide: a sheet of water runs over the covered part, from the part that was visible
// before. The window shows through the waves and becomes clear behind the foam. When
// Water Color Strength, Light and Foam are 0, the water only bends the picture. On a
// maximize, a restore or a snap, the water takes the old window away.
//
// The water always runs in the same direction. When the window goes away, a new wave
// runs over it, and the window dissolves in the water.

#include <animation_uniforms.glsl>
#include <noise.glsl>
#include <covered_area.glsl>

float ridges(vec2 p) { return 1.0 - abs(2.0 * simplex2D(p) - 1.0); }

float surface(vec2 px, float time)
{
    return simplex2D(px / 62.0 + vec2(time * 1.3, -time)) + 0.5 * simplex2D(px / 27.0 - vec2(time * 1.7, time * 0.8));
}

vec4 pTransition(vec2 uv, float t)
{
    vec2 px = uv * rectSize();
    vec4 window = winAt(px);
    t = clamp(t, 0.0, 1.0);
    bool leaves = iIsReversed == 1;
    t = leaves ? 1.0 - t : t;
    if (t >= 1.0 || wasVisible(px)) {
        return leaves && t >= 1.0 ? vec4(0.0) : window;
    }
    bool moved = resizing() && !leaves;
    vec4 before = leaves ? window : stillAt(px);
    if (!inArea(px)) {
        return leaves ? shadowAt(px, 1.0 - t) : before * (1.0 - t) + shadowAt(px, t);
    }
    vec4 area = wholeArea();
    vec2 size = area.zw - area.xy;
    vec2 way = 0.5 * (area.xy + area.zw) - 0.5 * (frameLo() + frameHi());
    way = length(way) < 8.0 ? vec2(0.0, -1.0) : normalize(way);
    vec2 mid = 0.5 * (area.xy + area.zw);
    float reach = 0.5 * dot(size, abs(way));
    float s = dot(px - mid, way);
    float l = dot(px - mid, vec2(-way.y, way.x));
    vec2 seed = legSeedOffset();
    float time = t * 1.6;

    float shore = 26.0 * sin(l / 61.0 + seed.x + time * 2.0) + 46.0 * (simplex2D(vec2(l / 120.0, time * 0.6) + seed) - 0.5)
        + 12.0 * (simplex2D(vec2(l / 24.0, time) + seed) - 0.5);
    float behind = mix(-reach - 56.0, reach + 70.0, t) + shore - s;
    if (behind < -16.0) {
        return before;
    }
    float calm = 1.0 - smoothstep(0.72, 1.0, t);
    float h = surface(px + seed * 50.0, time);
    vec2 slope = vec2(surface(px + seed * 50.0 + vec2(2.0, 0.0), time) - h, surface(px + seed * 50.0 + vec2(0.0, 2.0), time) - h) / 2.0;
    float rough = exp(-max(behind, 0.0) / 210.0) * calm * p_waves;
    // The front edge is round, so it bends the picture like the rim of a lens.
    float rim = exp(-max(behind, 0.0) / 9.0) * calm * p_waves;
    vec2 at = px + slope * 620.0 * rough - way * 34.0 * rim;
    vec4 now = winAt(moved ? at : clamp(at, frameLo() + 0.5, frameHi() - 0.5));
    if (!moved) { // the opacity of the window comes back at the end, with its round corners
        now = now.a > 0.001 ? now / now.a : vec4(0.0);
    }
    if (leaves) { // the window dissolves in the water
        now *= exp(-max(behind, 0.0) / 75.0) * calm;
    }
    vec3 color = now.rgb;
    // How solid the water is where it runs over the bare desktop.
    float solid = now.a;

    float deep = exp(-max(behind, 0.0) / 130.0) * calm;
    color = mix(color, p_waterColor.rgb * (0.75 + 0.5 * h), 0.72 * deep * p_tint);
    solid = mix(solid, 1.0, 0.72 * deep * p_tint);
    vec2 bent = px + slope * 300.0;
    float light = pow(ridges(bent / 46.0 + seed + time * 0.5) * ridges(bent / 33.0 - seed - time * 0.7), 5.0);
    color += vec3(0.75, 1.0, 0.95) * light * 0.8 * deep * p_light;
    color += clamp(dot(slope, vec2(-0.5, -0.8)) * 16.0, 0.0, 0.5) * rough * mix(0.35, 1.0, clamp(p_light, 0.0, 1.0));
    float crest = (behind - 3.0) / 2.0;
    color += (0.5 - 0.5 * dot(way, vec2(0.5, 0.8))) * 0.35 * exp(-crest * crest) * calm;

    // Foam: a solid lip, then lace that thins out behind it.
    float lace = ridges(px / 30.0 + seed) * 0.6 + ridges(px / 13.0 - seed + time * 0.4) * 0.4;
    float lip = 1.0 - smoothstep(5.0, 13.0, behind + 9.0 * (lace - 0.5));
    float web = smoothstep(0.66 + behind / 330.0, 0.80 + behind / 330.0, lace);
    float foam = clamp(max(lip, web * exp(-behind / 90.0)) * p_foam, 0.0, 1.0) * calm;
    color = mix(color, vec3(0.97, 0.995, 1.0) * (0.90 + 0.10 * lace), foam);
    solid = mix(solid, 1.0, foam);

    float shape = smoothstep(-0.8, 0.8, behind);
    float shadow = 0.40 * smoothstep(-16.0, 0.0, behind) * (1.0 - shape);
    if (moved || leaves) {
        solid = clamp(max(solid, max(color.r, max(color.g, color.b)) * deep), 0.0, 1.0);
        before.rgb *= 1.0 - shadow;
        vec4 wet = vec4(clampContent(color, solid), solid) * (leaves ? window.a : 1.0);
        return mix(before, wet, shape); // the old window goes as the water comes
    }
    return vec4(clampLight(color) * shape, max(shape, shadow)) * window.a;
}
