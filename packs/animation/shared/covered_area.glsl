// SPDX-FileCopyrightText: 2026 Phosphor Works Team
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// The part of a window that a transition changes, for a pack that plays on the
// covered part of a window and draws on the whole output.
//
// A pack that includes this file has "fboExtent": "surface". All positions are in
// logical pixels of the rect that vTexCoord spans, Y-down, as in covers.glsl. In
// these pixels, a fragment is at uv * rectSize().
//
//   - winAt(): the live window with its shadow.
//   - shadowAt(): the same, for a pixel outside the frame where the shadow fades.
//   - wasVisible(): if the pixel was visible before the transition. A pack does not
//     change such a pixel.
//   - wholeArea(): the part that changes. On a focus, it is the smallest rect around
//     the covered parts. On a maximize, a restore or a snap, it is the smallest rect
//     around the old and the new place. Else it is the whole window.
//   - stillAt(): what shows at a pixel that the transition did not reach yet.
//
// This file reads iFromRect. Thus the host does not move or stretch the window, and the
// pack must show the change of place itself.
//
// Include it AFTER animation_uniforms.glsl.
#ifndef PHOSPHOR_COVERED_AREA_GLSL
#define PHOSPHOR_COVERED_AREA_GLSL

#include <covers.glsl>
#include <old_content.glsl>

#ifdef PHOSPHOR_KWIN
uniform vec4 iFromRect;
uniform vec4 iToRect;
#endif

vec2 rectSize() { return resolutionSafe(); }
// True on a maximize, a restore or a snap.
bool resizing() {
    return iFromRect.z >= 1.0 && iFromRect.w >= 1.0 && iToRect.z >= 1.0 && iToRect.w >= 1.0
        && distance(iFromRect.xy, iToRect.xy) + distance(iFromRect.zw, iToRect.zw) > 2.0;
}

// The place of the window. On a resize, it is the position where the window ends, which is not
// always the live one: a column that leaves a scrolling strip is parked off the screen. The
// size is always the live one, because a client can keep another size than the host asks for.
vec2 screenOrigin() { return iSurfaceScreenPos.xy - iAnchorPosInFbo; }
vec2 frameLo() { return resizing() ? iToRect.xy - screenOrigin() : iAnchorPosInFbo; }
vec2 frameSize() { return max(iAnchorSize, vec2(1.0)); }
vec2 frameHi() { return frameLo() + frameSize(); }

bool isIn(vec2 px, vec4 rect) {
    return all(greaterThanEqual(px, rect.xy)) && all(lessThanEqual(px, rect.zw));
}

bool inFrame(vec2 px) { return isIn(px, vec4(frameLo(), frameHi())); }

// True when there are covers and none of them hid the pixel.
bool wasVisible(vec2 px) {
    for (int i = 0; i < 4; ++i) {
        if (i >= iCoverCount) {
            break;
        }
        if (isIn(px, iCoverRects[i])) {
            return false;
        }
    }
    return iCoverCount > 0;
}

// The live window at px. It is transparent outside the texture, which also holds the
// shadow of the window.
vec4 winAt(vec2 px) {
    vec2 at = (px - frameLo()) / frameSize();
    vec4 rect = (iHasSurfaceLayer != 0) ? iLayerRectInTexture : iAnchorRectInTexture;
    if (!isIn(rect.xy + at * rect.zw, vec4(0.0, 0.0, 1.0, 1.0))) {
        return vec4(0.0);
    }
    return surfaceColor(at);
}

// The window at px with its shadow, where shown (0 to 1) is how much of the shadow shows.
// Many decorations draw a thin line close around the frame, as a part of the shadow. That
// line comes in last and goes first. Else it shows as an empty frame before the window.
vec4 shadowAt(vec2 px, float shown) {
    vec2 off = px - clamp(px, frameLo(), frameHi());
    vec2 past = px + sign(off) * max(2.5 - abs(off), 0.0); // clear of the line
    return mix(winAt(past), winAt(px), smoothstep(0.7, 1.0, shown)) * shown;
}

// The old place of the window, as (left, top, right, bottom).
vec4 oldRect() {
    vec2 lo = iFromRect.xy - screenOrigin();
    return vec4(lo, lo + iFromRect.zw);
}

// The old window at px. Without a snapshot, it is the live window in the size of the old
// one.
vec4 oldWinAt(vec2 px) {
    vec4 r = oldRect();
    vec2 size = max(r.zw - r.xy, vec2(1.0));
    vec2 card = (px - r.xy) / size;
    if (iHasOldWindow != 0) {
        // One texel of the snapshot is one pixel of the screen. fwidth() is not valid here,
        // because a pack calls this after a return that is not the same for all pixels.
        vec4 rect = (iOldAnchorRectInTexture.z > 0.0) ? iOldAnchorRectInTexture : iAnchorRectInTexture;
        vec2 texels = vec2(textureSize(uOldWindow, 0)) * rect.zw;
        return oldColor(card, 1.0 / max(texels, vec2(1.0)));
    }
    return isIn(px, r) ? winAt(frameLo() + card * frameSize()) : vec4(0.0);
}

vec4 wholeArea() {
    vec2 lo = frameLo();
    vec2 hi = frameHi();
    if (resizing()) {
        vec4 r = oldRect();
        return vec4(min(r.xy, lo), max(r.zw, hi));
    }
    if (iCoverCount <= 0) {
        return vec4(lo, hi);
    }
    vec2 a = hi;
    vec2 b = lo;
    for (int i = 0; i < 4; ++i) {
        if (i >= iCoverCount) {
            break;
        }
        a = min(a, iCoverRects[i].xy);
        b = max(b, iCoverRects[i].zw);
    }
    a = clamp(a, lo, hi);
    return vec4(a, max(clamp(b, lo, hi), a + 1.0));
}

bool inArea(vec2 px) { return resizing() ? isIn(px, wholeArea()) : inFrame(px); }

// It is transparent where the windows below this one still show.
vec4 stillAt(vec2 px) {
    return resizing() ? oldWinAt(px) : (wasVisible(px) ? winAt(px) : vec4(0.0));
}

#endif // PHOSPHOR_COVERED_AREA_GLSL
