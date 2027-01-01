// SPDX-FileCopyrightText: 2026 Phosphor Works Team
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// The windows that covered this window when the transition started, for a pack
// that handles the covered parts itself.
//
// A host can play a transition only on the part of a window that other windows
// covered, for example when a click raises it. For most packs the host does
// that: it masks the output of the pack at the edges of the covers. A pack that
// is built from tiles can do better, because it can animate each tile that a
// cover touches as a whole. Such a pack includes this file and reads
// iCoverCount. The host then leaves the output of the pack alone.
//
//   - iCoverCount: the number of covers. It is 0 when the transition plays on
//     the whole window, and on a host that does not fill it. A pack must
//     animate the whole window then.
//   - iCoverRects: the covers, each as (left, top, right, bottom). They are in
//     logical pixels of the rect that vTexCoord spans, Y-down. In the same
//     pixels, a fragment is at vTexCoord * iResolution. Entries at or past
//     iCoverCount have no meaning.
//   - coverTouchesPolygon(): if a cover overlaps a polygon, for example a tile.
//
// Example in pTransition(uv, t), with six corners of a tile in the same pixels:
//
//   vec2 v[12];
//   // ... set v[0] to v[5], in order around the outline ...
//   if (iCoverCount > 0 && !coverTouchesPolygon(v, 6)) {
//       return surfaceColor(uv); // no cover touches this tile: do not animate it
//   }
//
// A pack with "fboExtent": "surface" draws past the window. It samples with
// surfaceColor(anchorRemap(uv)) there, and shows nothing where anchorRemap(uv)
// is outside 0 to 1.
//
// Include this file only in a pack that reads iCoverCount. A pack that does not
// read it keeps the mask of the host. Include it AFTER animation_uniforms.glsl,
// which has the two values in the uniform block of the UBO branch.
#ifndef PHOSPHOR_COVERS_GLSL
#define PHOSPHOR_COVERS_GLSL

#ifdef PHOSPHOR_KWIN
// The size is kMaxCovers of AnimationShaderContract.h. A host that leaves these
// unset gives a count of 0.
uniform vec4 iCoverRects[4];
uniform int iCoverCount;
#endif

// True when a cover overlaps any part of the polygon whose corners are the
// first n entries of v, in order around the outline. n is 3 to 12. Any simple
// polygon works, also a concave one. A cover that only shares an edge with the
// polygon does not overlap it. The corners are in the same pixels as
// iCoverRects.
bool coverTouchesPolygon(vec2 v[12], int n) {
    for (int i = 0; i < 4; ++i) {
        if (i >= iCoverCount) {
            break;
        }
        vec4 r = iCoverRects[i];
        vec2 m = vec2(0.5 * (r.x + r.z), 0.5 * (r.y + r.w));
        bool inside = false;
        int b = n - 1;
        for (int a = 0; a < n; ++a) {
            vec2 p = v[b];
            vec2 q = v[a];
            b = a;
            // Clip the edge from p to q against the cover. [t0, t1] is the
            // part of the edge inside it.
            float t0 = 0.0;
            float t1 = 1.0;
            float dx = q.x - p.x;
            float dy = q.y - p.y;
            if (abs(dx) < 1.0e-6) {
                if (p.x <= r.x || p.x >= r.z) {
                    t1 = -1.0;
                }
            } else {
                t0 = max(t0, min((r.x - p.x) / dx, (r.z - p.x) / dx));
                t1 = min(t1, max((r.x - p.x) / dx, (r.z - p.x) / dx));
            }
            if (abs(dy) < 1.0e-6) {
                if (p.y <= r.y || p.y >= r.w) {
                    t1 = -1.0;
                }
            } else {
                t0 = max(t0, min((r.y - p.y) / dy, (r.w - p.y) / dy));
                t1 = min(t1, max((r.y - p.y) / dy, (r.w - p.y) / dy));
            }
            if (t0 < t1) {
                return true;
            }
            // No edge crosses a cover that lies fully inside the polygon, so
            // test if the middle of the cover is inside.
            if ((p.y > m.y) != (q.y > m.y) && m.x < dx * (m.y - p.y) / dy + p.x) {
                inside = !inside;
            }
        }
        if (inside) {
            return true;
        }
    }
    return false;
}

#endif // PHOSPHOR_COVERS_GLSL
