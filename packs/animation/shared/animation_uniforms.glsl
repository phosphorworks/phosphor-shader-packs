// SPDX-FileCopyrightText: 2026 Phosphor Works Team
// SPDX-License-Identifier: LGPL-2.1-or-later
//
// Canonical uniform contract for animation/transition shaders. Both
// PlasmaZones runtimes that load animation shaders honor this header:
//
//   • Daemon overlay-surface execution (PhosphorRendering::ShaderEffect →
//     ShaderNodeRhi → BaseUniforms UBO at binding=0). Qt-RHI's SPIR-V
//     pipeline mandates UBO-bound uniforms; default-block uniforms aren't
//     supported. The UBO branch below is std140-aligned with
//     `PhosphorShaders::BaseUniforms` for its 672-byte base, extended to
//     1520 bytes by `AnimationUniformExtension`.
//
//   • Compositor window-content execution (kwin-effect → KWin::GLShader,
//     classic OpenGL). KWin's `GLShader::setUniform(loc, val)` API
//     addresses default-block uniforms only and never binds UBOs. The
//     kwin-effect prepends `#define PHOSPHOR_KWIN` after the
//     `#version` line of every animation shader before compile, which
//     selects the default-block branch below.
//
// Author guidance: include this file from each animation shader's
// effect.frag with `#include <animation_uniforms.glsl>` and use the
// declared names directly (`iTime`, `iResolution`, `customParams[N]`,
// `uTexture0`, etc.) — both branches expose the same identifiers, so
// shader code does not need its own `#ifdef PHOSPHOR_KWIN` blocks.
// The `#define PHOSPHOR_KWIN` switch describes the uniform-binding
// ABI, not the runtime's feature set.
//
// Coordinate convention: `vTexCoord` is a Y-down screen UV — y = 0 at
// the TOP of the surface — on BOTH runtimes, so effect-space math may
// use it directly. The vertex stage is what guarantees that: the
// daemon's Qt-RHI quad emits texCoord Y-down already and passes it
// through (`vTexCoord = texCoord`); KWin 6.7 supplies bottom-up texcoords
// and KWin 6.8 supplies top-down texcoords. `animationScreenUv()` normalizes
// either input. `gl_Position`
// also differs only in WHICH matrix: the kwin path multiplies `position` by
// `modelViewProjectionMatrix`, the daemon by `qt_Matrix`. Neither emits
// clip-space directly.
// See `AnimationShaderRegistry::compositorVertexSource()` and
// `kDefaultVertexShaderSource` in
// `libs/phosphor-rendering/src/shadereffect.cpp`. The screen-level passes
// hold the same invariant another way:
// `AnimationShaderRegistry::compositorScreenVertexSource()` passes texCoord
// through unflipped and gets Y-down from the blend quad's own vertex
// texcoords instead.
//
// Surface texture: KWin 6.8's offscreen texture uses top-down sample
// coordinates, while 6.7's uses bottom-up coordinates. The daemon's
// Qt-RHI texture is top-down. Never sample `uTexture0` directly; call
// `surfaceColor(uv)` (defined at the end of this header) to map a
// top-down effect-space UV to the redirected surface on each runtime.
//
// Layout-drift guard: the offsets in the UBO branch MUST stay aligned
// with `PhosphorShaders::BaseUniforms`. The C++ side enforces that via
// `static_assert(offsetof(...))` in `<PhosphorShaders/BaseUniforms.h>`
// for every BASE field declared below (through iLegSeed at 664). The
// extension tail (iSurfaceScreenPos .. iCoverRects, bytes
// 672-1519, 1520 total) is supplied by AnimationUniformExtension and
// pinned by the size static_asserts in
// `<PhosphorAnimation/AnimationUniformExtension.h>`.
// If any assert fails after a C++-side change, this header has to move
// in lockstep. The GLSL side is pinned by `test_uniform_block_layout` in
// phosphor-engine-libs (`tools/phosphor-pack-validate/tests`), which bakes
// this header and compares the offset of each base member with
// `offsetof(BaseUniforms, ...)`.

#ifndef PHOSPHOR_ANIMATION_UNIFORMS_GLSL
#define PHOSPHOR_ANIMATION_UNIFORMS_GLSL

#ifdef GL_ES
// KWin can compile the vertex and fragment stages with different default int
// precision. Shared uniforms must have the same precision to link on GLES.
precision highp int;
#endif

// KWin 6.8 supplies top-down offscreen-quad texcoords. Earlier KWin versions
// supply bottom-up texcoords. Keep effect-space coordinates top-down on both.
vec2 animationScreenUv(vec2 uv) {
#if defined(PHOSPHOR_KWIN) && !defined(PHOSPHOR_OFFSCREEN_TEXCOORDS_TOP_DOWN)
    return vec2(uv.x, 1.0 - uv.y);
#else
    return uv;
#endif
}

#ifdef PHOSPHOR_KWIN

// ─── KWin classic-GL default-block branch ──────────────────────────────
// `qt_Matrix` / `qt_Opacity` / `_appField0` / `_appField1` /
// `iFlipBufferY` are daemon-only (Qt scene-graph transform/opacity,
// consumer escape-hatch ints, daemon Y-flip signal); they are absent
// here. `iTimeHi` is documented dead and never read by animation
// shaders, but it stays in the contract for parity with the daemon
// side — declared as a default-block uniform so source written against
// the canonical header still compiles. Reads zero on this path.
//
// Sampler binding decorations are intentionally absent: KWin's
// `OffscreenData::paint` binds the redirected window texture to the
// default active unit (TEXTURE0) with no `glActiveTexture` call. With
// `#version 450`, an explicit `layout(binding = N)` would pin the
// sampler to unit N at link time and KWin's bind to unit 0 would be
// invisible — texture sample returns transparent, transition is a
// see-through no-op. Default-bound samplers fall back to GL's default
// (unit 0), which matches KWin's bind.
uniform float iTime;
uniform float iTimeDelta;
uniform int iFrame;
uniform vec2 iResolution;
uniform vec4 iMouse;
uniform vec4 iDate;
uniform vec4 customParams[8];
uniform vec4 customColors[16];
// `iChannelResolution[4]` from the UBO branch is intentionally absent
// here: the kwin-effect never calls `setUniform` for it (single-pass, no
// buffer FBOs), and no animation shader references it — which stays true
// because THIS FAMILY DECLARES NO iChannel SAMPLERS AT ALL, on either
// branch. The parser and the validator both accept `multipass` on an
// animation pack, so its buffer passes would run; nothing in the pack could
// then sample them, and the validator says so rather than leaving it silent.
// Anyone adding the channel block here needs the sibling headers too, and
// should note that they disagree on the TYPE: animation, pointer and surface
// declare `vec4 iChannelResolution[4]` while the overlay header
// (data/overlays/shared/common.glsl) declares `vec2[4]`. There is no third
// spelling: phosphor-shaders ships no GLSL at all, and its C++ BaseUniforms
// mirror declares the vec4 form. The std140 byte layout is identical (a vec2 array
// pads to 16 bytes per element), so a shared helper must read `.xy` rather
// than assume either spelling. Adding a
// default-block declaration would compile and silently read ZERO at runtime
// (GL zero-initializes default-block uniforms, as this file says at the top
// and pointer_uniforms.glsl repeats) — better to surface the gap as a
// compile error if a future shader
// reaches for it on the kwin path. (The UBO branch keeps the field for
// std140 layout parity with `PhosphorShaders::BaseUniforms`; see
// static_asserts in `<PhosphorShaders/BaseUniforms.h>`.)
// `iAudioSpectrumSize` is likewise absent from THIS header on the kwin
// branch, but it is not a dead end: the opt-in audio module
// (data/animations/shared/audio.glsl) declares it as a default-block
// uniform alongside the `uAudioSpectrum` sampler, and
// paint_shader_window.cpp pushes both per frame for packs that include
// the module. A pack that reaches for it WITHOUT the module still gets
// the compile error.
// `iTextureResolution[4]` IS populated on the kwin path: the per-effect
// uTexture<N> setter loop in `paint_shader_window.cpp` writes the
// pixel size of each texture into this uniform array before `drawWindow`.
//
// INDEX ORIGIN, the trap: `iTextureResolution[i].xy` is the pixel size of
// `uTexture<i>`, so index 0 is the WINDOW's own content and a metadata slot N,
// which feeds `uTexture<N+1>`, has its size at index N+1. The sampler names are
// one-based over the metadata list and this array is zero-based over the texture
// slots. Read index 0 expecting your first declared texture and you get the
// window instead. The surface family carries the identical convention.
//
// Listed here distinct from the "absent on kwin" set above
// (iChannelResolution, iAudioSpectrumSize) so a future reader doesn't
// mistake the active declaration for an undocumented "compile-but-zero"
// hazard.
uniform vec4 iTextureResolution[4];
uniform float iTimeHi;
// 1 when the runtime is driving this leg in the "reverse" direction
// (window.close / going-to-minimized / unmaximize on the kwin path,
// hide leg on the daemon path); 0 for the forward direction. Symmetric
// shaders ignore this — the runtime ALSO flips iTime so they auto-mirror,
// which is why NO bundled pack branches on it today: every mention in
// data/animations is a comment recording that no branch was needed. It is
// here for an asymmetric pack that cannot auto-mirror. See UBO branch below
// for the full contract.
uniform int iIsReversed;
// iLegSeed: a per-leg random seed in [0, 1). This note is the full contract
// for both branches.
//   - The host draws a new value when a leg starts its progress from the
//     beginning, a superseding leg included. A leg that continues the visible
//     motion of the leg before it keeps that leg's value: a retarget to a new
//     end point, or a leg that resumes the progress of the leg it replaces.
//     The value stays the same for the whole leg.
//   - A pack that wants a new random pattern on each play, and a stable one
//     during the play, offsets its hash input by this value.
//   - Scale the value before you add it, for example
//     `hash12(cell + iLegSeed * 1000.0)`. Use a hash without sin, such as
//     hash12 or hash22 from noise.glsl. A hash that calls sin gets a large
//     argument from the offset, and sin loses precision there on some GPUs.
//   - A hash gives a new pattern for almost any offset. A smooth noise such
//     as simplex2D moves by less than one cell for an offset below 1, so its
//     pattern changes only a little.
//   - A host that does not set the value gives 0.
uniform float iLegSeed;
// .xy = surface origin in logical-screen pixels; .zw = (screenW, screenH).
// Vertex / fragment shaders that need to know where the surface sits on
// its host screen (fly-in from closest edge, screen-relative noise) read
// this. Both runtimes populate it once per leg attach + on every anchor
// or window geometry signal.
uniform vec4 iSurfaceScreenPos;
// Anchor (card) pixel size in logical pixels. Decoupled from iResolution
// because Qt auto-resets iResolution to the QQuickItem's bounds on any
// geometry event: a `fboExtent: "surface"` shader item is surface-sized
// and that auto-reset would clobber any anchor-size override. Vertex
// shaders mapping a captured small texture into a surface-sized FBO
// read this for the card's pixel dimensions; iResolution still carries
// the FBO size as usual.
uniform vec2 iAnchorSize;
// Anchor's top-left position inside the shader item's FBO, in logical
// pixels. Combined with `iAnchorSize` and `iResolution`, shaders compute
// the anchor's UV region inside the FBO:
//   vec2 anchorTopLeftUv = iAnchorPosInFbo / iResolution;
//   vec2 anchorSizeUv    = iAnchorSize    / iResolution;
//   vec2 anchorUv        = (vTexCoord - anchorTopLeftUv) / anchorSizeUv;
// This generalizes the previous `customParams[7].x` ring-padding remap
// (morph, broken-glass) and the surface-extent vertex remap (fly-in)
// onto one contract that works for any FBO size the runtime allocates.
// On the kwin-effect path the value is the captured window's offset
// within whatever rect `vTexCoord` spans: the shadow inset for an
// anchor-extent transition, the window's position within the output for
// a surface-extent transition. `anchorRemap` (anchor_remap.glsl)
// consumes it.
uniform vec2 iAnchorPosInFbo;

// The window's effective opacity in [0, 1] — compositor path only. A dim must
// hold for the whole transition, but the custom transition shader is compiled
// without the `Modulate` trait, so KWin never applies `data.opacity()` to it.
// `surfaceColor()` below multiplies the premultiplied surface sample by this
// uniform so the dim holds across the animation instead of snapping in only
// after it ends.
//
// TWO CORRECTIONS to what this used to say. It is not rule-only: the value is
// the window's RESOLVED opacity, which is the config default with a
// `SetOpacity` rule winning where one matches, so a config-only dim reaches
// here with no rule loaded at all.
//
// And "1.0 for windows with no matching rule" understates how often it is 1.0.
// The effect pushes a non-1.0 value ONLY on the bare-uTexture0 fallback of an
// opacity-baking chain. Everywhere else it is 1.0 outright: an undecorated
// window, a custom chain (which never honors the setting), and — the case
// worth naming — a window whose chain DID composite a surface layer, because
// the plain opacity-tint layer already folded the opacity into its pack param
// and the composite the transition samples carries the dim baked in. Applying
// it again here would dim twice.
//
// UBO hosts declare iWindowOpacity in the AnimationUniforms tail (offset
// 1360) with a default of 1.0, so daemon and preview paths keep a no-op dim
// while QRhi compositors push rule-resolved opacity identically to KWin.
uniform float iWindowOpacity;

// The brightest white that the output can show, relative to the white of SDR
// content. Read it through outputPeak().
uniform float iOutputPeak;

// Card's UV sub-rect within `uTexture0`, as (x, y, width, height) in
// the texture's [0, 1] space. Both runtimes capture more than the bare
// card: KWin's OffscreenEffect redirects the whole window item —
// decoration and shadow included — so `uTexture0` covers the EXPANDED
// geometry; the daemon captures the shader anchor, which a PopupFrame
// enlarges by a glow margin so the glow animates with the card.
// `surfaceColor()` folds this rect in so a card-space [0, 1] sample
// addresses the card's sub-region of that padded texture rather than
// stretching the whole texture across the card. A bare card-sized
// anchor carries the (0, 0, 1, 1) identity.
//
// Lifecycle: populated on every leg attach (alongside `iAnchorPosInFbo`
// / `iAnchorSize`) and on every geometry change while the leg is live.
// kwin-effect: `paint_shader_window.cpp`'s
// `cached->iAnchorRectInTextureLoc` setUniform site writes the value
// computed by `ShaderInternal::computeTextureSubRect(anchorGeo,
// expandedGeo)` for surface-extent legs; anchor-extent legs carry the
// (0, 0, 1, 1) identity. Daemon: the free function
// `syncShaderGeometryNow` (surfaceanimator_p.h, not a SurfaceAnimator
// member) pushes it through
// `AnimationUniformExtension`. Both stamp the value before
// the first painted frame, so a fragment never sees the GL default
// `vec4(0)` — `surfaceColor` would otherwise sample the corner texel
// for every pixel and flash a one-frame solid color.
uniform vec4 iAnchorRectInTexture;

// uTexture0 — redirected window content (the surface the shader is
// transitioning). Auto-bound by the runtime: KWin's OffscreenEffect
// binds the redirected window texture to TEXTURE0 before drawWindow,
// and the daemon's SurfaceAnimator wires the shaderAnchor's live
// texture provider to slot 0 of the underlying user-texture array.
// Animation shaders treat this as their input image; overlay shaders
// (see data/overlays/) use the same uTexture0 name for their first
// user-declared texture, so author shader source compiles unchanged
// across categories — semantics differ only at the runtime binding
// layer.
uniform sampler2D uTexture0;
// User-declared textures — see AnimationShaderEffect::TextureSlot in
// metadata.json or the runtime `uTexture<N>` parameter override. The
// kwin-effect binds these to TEXTURE1..3 before drawWindow; the
// daemon binds them to SRB bindings 12..14 via
// ShaderNodeRhi::setUserTexture. Default `vec4(0)` (transparent black)
// when neither declaration nor override resolves to a loadable file.
uniform sampler2D uTexture1;
uniform sampler2D uTexture2;
uniform sampler2D uTexture3;
// Surface-layer stack output (kwin path). When `iHasSurfaceLayer != 0`,
// `surfaceColor()` samples this in place of `uTexture0`: it holds the window
// with its surface layers (border / rounded corners, future tint, ...) already
// composited, so an animation runs OVER the layered surface and the border
// does not disappear when the animation shader takes the draw slot. The
// kwin-effect renders it (PlasmaZonesEffect::renderSurfaceChain) and binds it
// to a dedicated unit. Unlike KWin 6.8's redirected texture, this compositor-
// created FBO is bottom-origin and still needs a Y-flip when sampled.
// Default unit / `iHasSurfaceLayer == 0` leaves
// the unlayered path untouched.
uniform sampler2D uSurfaceLayer;
uniform int iHasSurfaceLayer;

// 1 when uOldWindow holds a real captured old-content snapshot, 0 when the
// transition began without a capture (lifecycle moves/resizes). Old-content
// samplers gate on this and fall back to surfaceColor() — the no-snapshot
// compositor fallback points uOldWindow at unit 0 (the RAW window), which
// would otherwise blank the decoration for the old side of a cross-fade.
uniform int iHasOldWindow;

// Interactive-move motion state (held move/resize transitions only; zero
// otherwise). iMoveVelocity is spring-smoothed logical px/s and decays
// through zero with a slight overshoot after release, so velocity-driven
// deformations settle naturally. iMoveOffset is the raw frame-origin
// displacement since the grab, logical px.
uniform vec2 iMoveVelocity;
uniform vec2 iMoveOffset;
// Second, looser spring over the same motion: lags iMoveVelocity and rings
// longer after release. Blend by distance from the grip for phase spread.
uniform vec2 iMoveVelocity2;
// Motion history for held move/resize transitions: slot k = the window
// origin k*15 ms ago, relative to now (all zeros at rest). Sample at a
// per-vertex delay for delayed path-following deformations.
uniform vec2 iMoveTrail[16];
// Solved 4x4 soft-body control lattice for held move/resize transitions:
// node (i,j) = iMoveMesh[i + 4*j], deflection from its ideal grid spot on
// the current frame in logical px (row 0 top). All zeros at rest. Sample
// via bilinear or bicubic Bezier across the render mesh for physics-driven
// deformation.
uniform vec2 iMoveMesh[16];
// The animated surface's [0,1] sub-rect within uSurfaceLayer's canvas — the
// layer analogue of iAnchorRectInTexture. The compositor pads the layer canvas
// by the decoration chain's outer margin (glow reach), so the layer cannot be
// sampled with uTexture0's mapping; surfaceColor() remaps through this
// instead. An unpadded layer carries the same value as iAnchorRectInTexture.
uniform vec4 iLayerRectInTexture;
// The animated card's [0,1] sub-rect within the captured old-content snapshot
// (uOldWindow). The snapshot has a canvas of its own: client shadows and
// decorations can reach past the card by other amounts than in uTexture0.
// oldColor() reads it. A host that does not set it leaves (0, 0, 0, 0), and
// oldColor() then uses iAnchorRectInTexture.
uniform vec4 iOldAnchorRectInTexture;
// iCoverRects and iCoverCount are in covers.glsl, because a host looks at
// whether a pack reads iCoverCount.

#else

// ─── Daemon Qt-RHI / SPIR-V UBO branch (default) ───────────────────────
// Std140 array stride note: `int[N]` and `float[N]` arrays have a per-
// element stride of 16 bytes in std140 (rule 4: rounded up to vec4
// alignment). That makes `int _pad0[2]` 32 bytes — NOT 8 — which would
// shove the next field 24 bytes past where the C `BaseUniforms` upload
// places it. Sibling daemon `data/overlays/shared/common.glsl` solves this by
// declaring no explicit padding and relying on std140's natural
// vec4-alignment of the next array to bridge the gap. Match that
// pattern here: after `int iFlipBufferY` (4 bytes at offset 580,
// occupying [580, 584)), the next `vec4 iTextureResolution[4]` is
// auto-aligned to offset 592 by std140 (rule 4 → 16-byte boundary),
// implicitly filling the same 8 bytes the C struct's
// `_pad_after_audioSpectrum[2]` covers. Likewise `iSurfaceScreenPos`
// below is a vec4, so std140 rule 3 aligns it to a 16-byte boundary. That
// bridges the 4 bytes that the C struct's `_pad_after_iLegSeed` owns after
// `iLegSeed` at 664, and lands the base block at 672 bytes. The
// iSurfaceScreenPos .. iCoverRects tail then extends the
// AnimationUniforms UBO block to 1520 bytes (it is supplied by AnimationUniformExtension,
// not BaseUniforms, which stays pinned at 672).
layout(std140, binding = 0) uniform AnimationUniforms {
    mat4 qt_Matrix;              // offset 0   (64 bytes) — Qt scene-graph transform; daemon-only
    float qt_Opacity;            // offset 64  (4 bytes)  — Qt scene-graph opacity; daemon-only
    float iTime;                 // offset 68  — animation progress in [0, 1]
    float iTimeDelta;            // offset 72  — real-time seconds between SurfaceAnimator
                                 //              ticks (daemon path)
    int iFrame;                  // offset 76  — per-leg frame counter starting at 0
    vec2 iResolution;            // offset 80  — surface size in logical pixels
    int _appField0;              // offset 88  — consumer escape-hatch int (daemon-only)
    int _appField1;              // offset 92  — consumer escape-hatch int (daemon-only)
    vec4 iMouse;                 // offset 96  — cursor position in shader-local pixels
                                 //              (.xy = position, (-1,-1) when off-region;
                                 //              .zw = kwin-path position normalized to the
                                 //              frame size, negative under the same
                                 //              off-region sentinel — see kIMouse in
                                 //              AnimationShaderContract.h)
    vec4 iDate;                  // offset 112 — year, month, day, seconds-since-midnight
    vec4 customParams[8];        // offset 128 (128 bytes) — per-effect float/int/bool parameter slots
    vec4 customColors[16];       // offset 256 (256 bytes) — per-effect color parameter slots
    vec4 iChannelResolution[4];  // offset 512 (64 bytes)  — buffer texture sizes (multipass)
    int iAudioSpectrumSize;      // offset 576 — audio spectrum bin count
    int iFlipBufferY;            // offset 580 — always 1 (Y-flip); daemon-only
    // implicit 8-byte std140 padding here — see layout note above.
    vec4 iTextureResolution[4];  // offset 592 (64 bytes)  — texture sizes for bindings
                                 //              11-14, i.e. index 0 is uTexture0 (the
                                 //              window content) and a metadata slot N is
                                 //              at index N+1. See the index-origin note
                                 //              above the declaration.
    float iTimeHi;               // offset 656 — wrap-offset counterpart of iTime;
                                 //              always 0 on the animation path. Do NOT
                                 //              read in animation shaders — exists only
                                 //              to keep std140 layout aligned with the
                                 //              overlay UBO so a single effect.frag
                                 //              source compiles for either runtime.
    int iIsReversed;             // offset 660 — 1 on reverse legs (close / hide /
                                 //              unmaximize), 0 on forward legs.
                                 //              Symmetric shaders ignore this; the
                                 //              runtime ALSO flips iTime for reverse
                                 //              legs so they auto-mirror. Asymmetric
                                 //              shaders branch on this when the iTime
                                 //              flip alone can't express the open-vs-
                                 //              close difference (e.g. matrix's rain
                                 //              direction + windowAlpha reveal).
    float iLegSeed;              // offset 664, a per-leg random seed in [0, 1).
                                 //              See the iLegSeed note in the
                                 //              compositor branch above for
                                 //              when the host draws it and
                                 //              how a pack offsets a hash
                                 //              input by it.
    // Implicit 4-byte std140 pad here. `vec4 iSurfaceScreenPos` below
    // has 16-byte alignment, so std140 forces the next field to offset
    // 672. The C struct mirrors this with `_pad_after_iLegSeed`, the
    // trailing pad of BaseUniforms. The anchor fields themselves live in
    // AnimationUniformExtension.
    vec4 iSurfaceScreenPos;      // offset 672 (16 bytes) — .xy = surface origin
                                 //              in logical-screen pixels;
                                 //              .zw = (screenWidth, screenHeight).
                                 //              Populated by SurfaceAnimator (daemon)
                                 //              and paint_shader_window.cpp
                                 //              (kwin-effect) once per leg attach +
                                 //              on every anchor / window geometry
                                 //              change.
    vec2 iAnchorSize;            // offset 688 (8 bytes) — anchor (card) pixel size
                                 //              in logical pixels. Decoupled from
                                 //              iResolution because Qt's QQuickItem
                                 //              geometryChange auto-resets iResolution
                                 //              to the item's bounds on any geometry
                                 //              event, which clobbers an anchor-size
                                 //              override under fboExtent=surface.
                                 //              Vertex shaders that need the captured
                                 //              card's pixel dimensions read this.
    vec2 iAnchorPosInFbo;        // offset 696 (8 bytes). Anchor's top-left position
                                 //              inside the shader item's FBO, in
                                 //              logical pixels. Lets shaders compute
                                 //              the anchor's UV region for vTexCoord
                                 //              -> anchor-space remap (replaces the
                                 //              old customParams[7].x ring-padding
                                 //              fraction).
    vec4 iAnchorRectInTexture;   // offset 704 (16 bytes) — card's UV sub-rect within
                                 //              uTexture0, as (x, y, width, height) in
                                 //              the captured texture's [0,1] space.
                                 //              iAnchorPosInFbo ends at 704 which is
                                 //              already 16-aligned, so std140 inserts
                                 //              no pad. The daemon captures
                                 //              the shader anchor into uTexture0; when
                                 //              the anchor is larger than the visible
                                 //              card (a PopupFrame capture item that
                                 //              bundles the glow margin), this is the
                                 //              card's region within that texture.
                                 //              `animation.vert` divides texCoord by it
                                 //              so anchor-extent shaders see vTexCoord
                                 //              as [0,1] over the card; `surfaceColor`
                                 //              multiplies by it when sampling. A bare
                                 //              card-sized anchor carries the
                                 //              (0,0,1,1) identity. Populated by
                                 //              SurfaceAnimator per leg attach + on
                                 //              every geometry change.
    // ── Transition-class tail (offsets 720..1519) ──────────────────────
    // The scalars the compositor's transition passes push as default-block
    // uniforms (desktop_transition / strip_transition / old_content /
    // the geometry family's from-to rects, the minimize icon rect, the
    // move-class history arrays, and the surface-layer / color-space tail),
    // mirrored into the UBO so the same pack sources compile and run under
    // the Qt-RHI path. The kwin branch never declares the pass scalars — each
    // pass declares its own default-block uniforms exactly as before. Zero
    // (or identity/1.0 for the surface-layer rect and opacity) when a host
    // does not drive them. C mirror:
    // PhosphorAnimation::AnimationUniformExtension (bytes 48..847 of the
    // extension; block total 1520).
    vec4 iSwitchDelta;           // offset 720 — see desktop_transition.glsl
    vec4 iStripMotion;           // offset 736 — see strip_transition.glsl
    vec4 iStripRect;             // offset 752 — see strip_transition.glsl
    vec4 iFromRect;              // offset 768 — geometry-morph old rect
                                 //              (logical px, x/y/w/h)
    vec4 iToRect;                // offset 784 — geometry-morph new rect
    vec2 iStripAxis;             // offset 800 — see strip_transition.glsl
    float iOldWindowOpacity;     // offset 808 — see old_content.glsl
    int iHasOldWindow;           // offset 812 — 1 when a host bound an old-
                                 //              content snapshot into
                                 //              uOldWindow (uTexture3); the
                                 //              kwin branch declares its
                                 //              default-block twin ABOVE.
    vec4 iIconRect;              // offset 816 — minimize target (x/y/w/h in
                                 //              iSurfaceScreenPos space);
                                 //              all-zero = no icon target.
                                 //              The kwin path pushes its
                                 //              default-block twin only to
                                 //              packs declaring it.
    vec2 iMoveTrail[16];         // offset 832 (256 bytes; std140 pads each
                                 //              vec2 element to 16). Same
                                 //              contract as the kwin twin
                                 //              ABOVE: offsets of past
                                 //              origins vs the current one,
                                 //              newest first, ~15 ms apart.
    vec2 iMoveMesh[16];          // offset 1088 (256 bytes) — wobble lattice
                                 //              deflections, node (i,j) =
                                 //              [i + 4*j], row 0 top.
    vec4 iLayerRectInTexture;    // offset 1344 (16 bytes) — card's UV sub-rect
                                 //              within padded uSurfaceLayer;
                                 //              defaults to (0, 0, 1, 1).
    float iWindowOpacity;        // offset 1360 (4 bytes) — per-window opacity
                                 //              multiplier; defaults to 1.0.
    int iHasSurfaceLayer;        // offset 1364 (4 bytes) — 1 when uTexture0
                                 //              holds a composited surface-layer
                                 //              stack with outer padding.
    int iOutputLinearColor;      // offset 1368 (4 bytes) — 1 when targeting a
                                 //              linear HDR output framebuffer.
    float iOutputPeak;           // offset 1372 (4 bytes) — the brightest white of
                                 //              the output relative to SDR white;
                                 //              1.0 on an SDR output.
    vec4 iOldAnchorRectInTexture; // offset 1376 (16 bytes) — card's UV sub-rect
                                 //              within uOldWindow; (0, 0, 0, 0)
                                 //              means "use iAnchorRectInTexture".
    mat3 iOutputColorMatrix;     // offset 1392 (48 bytes) — from linear light with
                                 //              sRGB primaries to the primaries of
                                 //              a linear target.
    int iCoverCount;             // offset 1440 — see covers.glsl; 0 when a host
                                 //              does not fill it.
    vec4 iCoverRects[4];         // offset 1456 (64 bytes) — see covers.glsl.
                                 //              Total block size 1520 bytes.
};

// On the UBO branch the host binds either the bare window texture or the
// pre-composited surface-layer stack into uTexture0 (binding 11), so
// uSurfaceLayer aliases uTexture0 without consuming an extra sampler slot.
#define uSurfaceLayer uTexture0

// Active card UV sub-rect within uTexture0 on the UBO branch. Selects
// iLayerRectInTexture when uTexture0 holds a padded surface-layer composite,
// and iAnchorRectInTexture otherwise. Vertex stages use this to map quad
// texCoords into card space [0, 1].
vec4 phosphorSurfaceRect() {
    return (iHasSurfaceLayer != 0) ? iLayerRectInTexture : iAnchorRectInTexture;
}
// The move-class history arrays (iMoveTrail / iMoveMesh) are REAL block
// members on this branch these days — see the transition tail above. A
// host with no drag to report leaves them zero, which reads as "no motion
// history, mesh at rest". The spring-velocity scalars, by contrast, have
// no UBO tail slot: stand them in at their rest values so the
// branch-parity promise at the top of this header holds for packs that
// read them (they compile here and read "no motion").
#define iMoveVelocity vec2(0.0)
#define iMoveOffset vec2(0.0)
#define iMoveVelocity2 vec2(0.0)

layout(binding = 11) uniform sampler2D uTexture0;
// User-declared textures — see AnimationShaderEffect::TextureSlot or
// the runtime `uTexture<N>` parameter override. Bindings 12..14 match
// the overlay shader convention (data/overlays/shared/textures.glsl)
// so animation and overlay shaders speak the same sampler-name and
// binding-point dialect.
layout(binding = 12) uniform sampler2D uTexture1;
layout(binding = 13) uniform sampler2D uTexture2;
layout(binding = 14) uniform sampler2D uTexture3;

#endif // PHOSPHOR_KWIN

#ifndef PHOSPHOR_KWIN
// 0.0 for a point of the card that its texture does not hold, else 1.0. A
// client that is late for a larger size has a texture smaller than its card,
// so the anchor rect reaches past the texture. The sampler clamps, and would
// draw the last row and column of the window as streaks there. A `uv` outside
// the card is not changed: a pack that samples there masks it itself. The
// small margin keeps the last pixel when the anchor ends at the edge.
float cardIsInTexture(vec2 uv, vec2 t) {
    const float margin = 1.0e-4;
    bool inCard = all(greaterThanEqual(uv, vec2(0.0))) && all(lessThanEqual(uv, vec2(1.0)));
    bool inTexture = all(greaterThanEqual(t, vec2(-margin))) && all(lessThanEqual(t, vec2(1.0 + margin)));
    return (inCard && !inTexture) ? 0.0 : 1.0;
}
#endif

// ─── Range of the content ──────────────────────────────────────────────
// On an HDR output the pictures that a pack reads can hold highlights above
// white. A glow is above white too, but it is light that the pack adds, and the
// two need different math in phosphorFinalizeColor(). So each helper that reads
// a picture passes its sample through phosphorNoteContent(), which notes the
// darkest and the brightest channel of the content. SDR content stays at 0..1.
float phosphorEncodeLight(float v) {
#ifdef PHOSPHOR_KWIN
    // KWin decodes sRGB with a gamma of 2.2, not with the curve of the standard.
    return pow(max(v, 0.0), 1.0 / 2.2);
#else
    return v <= 0.0031308 ? v * 12.92 : 1.055 * pow(v, 1.0 / 2.4) - 0.055;
#endif
}
#ifndef PHOSPHOR_KWIN
// The brightest straight value that counts as content. Highlights are at most at
// the peak of the output, and a saturated wide color can have a channel of up to
// two times that. Anything above is light that a program adds with a low alpha.
float phosphorContentLimit() {
    return phosphorEncodeLight(2.0 * max(iOutputPeak, 1.0));
}
vec2 phosphorContentRange = vec2(0.0, 1.0);
#endif
vec4 phosphorNoteContent(vec4 c) {
#ifndef PHOSPHOR_KWIN
    if ((iOutputLinearColor != 0 || iOutputPeak > 1.0) && c.a > 1.0e-3) {
        vec3 straight = clamp(c.rgb / c.a, -phosphorContentLimit(), phosphorContentLimit());
        phosphorContentRange.x = min(phosphorContentRange.x, min(straight.r, min(straight.g, straight.b)));
        phosphorContentRange.y = max(phosphorContentRange.y, max(straight.r, max(straight.g, straight.b)));
    }
#endif
    return c;
}

// ─── Surface sampling helper ───────────────────────────────────────────
// Read the transitioning surface (the redirected window / popup
// content) through this helper instead of sampling `uTexture0`
// directly. `uv` is a Y-down screen UV — pass `vTexCoord` (or any
// coordinate derived from it) straight in.
//
// The surface texture's sampler orientation depends on the runtime:
// KWin 6.7 samples its offscreen FBO bottom-up, while KWin 6.8 and the
// daemon sample it top-down. This
// helper maps the sample coordinate so the returned texel is upright
// on both runtimes — keeping effect-space math, which uses the Y-down
// `vTexCoord` directly, decoupled from the surface texture's layout.
//
// Both runtimes capture more than the bare card into `uTexture0`: KWin
// redirects the EXPANDED window geometry (frame + decoration + shadow);
// the daemon captures the shader anchor, which a PopupFrame enlarges by
// a glow margin so the glow animates with the card. `iAnchorRectInTexture`
// is the card's UV sub-rect within that texture on both paths, so this
// helper folds the same remap regardless of runtime — a card-space
// `uv` addresses the card's region of `uTexture0`. A bare card-sized
// anchor carries the (0, 0, 1, 1) identity and the remap is a
// passthrough.
vec4 surfaceColor(vec2 uv) {
    vec2 t = iAnchorRectInTexture.xy + uv * iAnchorRectInTexture.zw;
#ifdef PHOSPHOR_KWIN
    // Scale by the window's resolved opacity: uTexture0 is premultiplied,
    // so multiplying the whole sample by the [0, 1] `iWindowOpacity` is the correct
    // premultiplied-alpha dim. This is what makes a dim hold throughout a
    // transition (with no `Modulate` trait the shader can't see
    // `data.opacity()`). Every window-content shader reads the
    // surface through this helper (directly or via bmw_compat's
    // `getInputColor`), so the dim propagates uniformly without per-shader
    // edits.
    //
    // The uniform is 1.0 in every case but one, so the multiply is a no-op
    // almost always — see its declaration for which case, and for why a window
    // that HAS a live SetOpacity rule is usually one of the 1.0 ones.
    // KWin 6.8's offscreen texture matrix already maps the top-down quad
    // into its sampler coordinates. Flipping again turns dialog content upside
    // down during its open/close animation. KWin 6.7 still needs the flip.
#ifdef PHOSPHOR_OFFSCREEN_TEXCOORDS_TOP_DOWN
    vec2 fc = t;
#else
    vec2 fc = vec2(t.x, 1.0 - t.y);
#endif
    // Surface-layer redirect: when the window has an active surface-layer stack
    // (border / rounded corners, ...), sample the pre-composited layered surface
    // so the animation runs over it. `uSurfaceLayer` is our own bottom-origin
    // FBO on both KWin versions, so it still needs the flip. Its premultiplied
    // alpha gets the same opacity dim. Falls back to the live surface when the window
    // has no layers (`iHasSurfaceLayer == 0`).
    if (iHasSurfaceLayer != 0) {
        // The layer canvas may be PADDED past uTexture0's extent (the
        // decoration chain's outer margin), so it has its own sub-rect
        // remap; uv outside [0,1] reaches the halo in the margin band.
        vec2 tl = iLayerRectInTexture.xy + uv * iLayerRectInTexture.zw;
        return texture(uSurfaceLayer, vec2(tl.x, 1.0 - tl.y)) * iWindowOpacity;
    }
    return texture(uTexture0, fc) * iWindowOpacity;
#else
    // The Qt-RHI texture is top-origin (Y-down), so no Y flip is needed.
    // Apply the same surface-layer sub-rect remap and per-window opacity scale
    // as the KWin branch when a compositor provides them in the UBO tail.
    if (iHasSurfaceLayer != 0) {
        vec2 tl = iLayerRectInTexture.xy + uv * iLayerRectInTexture.zw;
        return phosphorNoteContent(texture(uSurfaceLayer, tl) * (iWindowOpacity * cardIsInTexture(uv, tl)));
    }
    return phosphorNoteContent(texture(uTexture0, t) * (iWindowOpacity * cardIsInTexture(uv, t)));
#endif
}

// How far the composited surface canvas extends PAST the card, in the SAME
// card-space units `surfaceColor()`'s `uv` takes — half-width per axis, so
// the canvas spans `uv` in [-surfacePadRel(), 1 + surfacePadRel()].
//
// A card-space mask built on the bare [0, 1] range clips everything the
// compositor composited outside the frame: the decoration chain's outer
// margin (glow / motes halo) AND the window's own shadow band, both of
// which live in `uSurfaceLayer`. Widening the mask by this value lets the
// whole canvas through, and `surfaceColor()`'s unclamped
// `iLayerRectInTexture` remap resolves the out-of-range `uv` into it.
//
// Derived from `iLayerRectInTexture` ALONE: that rect places the card
// inside the layer canvas the compositor padded (expanded rect plus the
// chain's outer margin), so `1 / rect.zw` is the canvas extent in card
// units and half of the excess over 1 is the band per side. That halving
// assumes the excess sits evenly on both sides of the card. The chain
// padding does, and an applet popup has no shadow, but an app window's
// shadow inset is usually deeper below the frame than above it, so the
// symmetric value under-widens the deeper side by half the difference
// and over-widens the other. The over-widened side reads the canvas's
// transparent edge texel (clamp-to-edge), so that half costs nothing;
// the under-widened side clips the outermost few px of shadow. An earlier
// form differenced it against `iAnchorRectInTexture` so the shadow inset
// common to both canceled, leaving the chain padding alone. That under-
// widened the mask to frame + padding while the canvas (and every pack
// drawing into it) runs to expanded + padding. The gap is the shadow
// inset, which is a few px on an app window and a wide band on a Plasma
// applet popup, where the decoration visibly cropped for the whole show /
// hide leg. The band between frame and expanded is real composited
// content, not smear, so it belongs inside the mask.
//
// The result is in the caller's own card units whichever extent it draws
// at, because the compositor places the card of THAT extent in the layer
// rect: the frame for a surface-extent pack, the expanded rect for an
// anchor-extent one (paint_shader_window.cpp derives the rect from
// `transition.surfaceExtent`). So a surface-extent pack gets band/frame
// and an anchor-extent pack would get pad/expanded, each the unit its
// mask takes. Only surface-extent packs call this today, since an
// anchor-extent pack's card already spans the shadow and only the chain
// padding lies past it.
vec2 surfacePadRel() {
    // No layer means no composited canvas, so `iLayerRectInTexture` carries
    // nothing to measure; the mask stays at the bare card edge.
    if (iHasSurfaceLayer == 0) {
        return vec2(0.0);
    }
    vec2 layerSpan = max(iLayerRectInTexture.zw, vec2(1.0e-6));
    // max() against 0: a capture-scale clamp on a huge window can shrink the
    // canvas below the frame, and a negative band would eat INTO the card
    // rather than extend past it.
    return max(0.5 * (1.0 / layerSpan - 1.0), vec2(0.0));
}

// NOTE on the pad-widened card mask. Several geometry packs hand-inline the
// same four lines against this pad:
//     vec2 pad = surfacePadRel();
//     vec2 fw = max(fwidth(cuv), vec2(1.0e-4));
//     vec2 edge = min(smoothstep(vec2(0.0), fw, cuv + pad),
//                     smoothstep(vec2(0.0), fw, 1.0 + pad - cuv));
//     float mask = edge.x * edge.y;
// A shared helper does NOT belong in this header: `fwidth()` is a
// fragment-stage function, and this header is included by the VERTEX stage
// too (shared/animation.vert and nearly every per-pack effect.vert), so a
// file-scope helper calling fwidth() here fails those vertex compiles.
//
// The fragment-only home already exists: `boundaryMaskAA(uv, pad)` in
// shared/noise.glsl, which no vertex shader includes. bounce and fly-in use
// it. It differs from the inline form only in where the AA band sits — it
// centers the band on the geometric edge, the inline form biases it inside —
// so packs that gate on `mask <= 0.0` would drop a slightly different set of
// fragments if migrated. Migrate deliberately, not mechanically.

// ─── Direction helpers (T1.5) ──────────────────────────────────────────
// A transition plays forward (in: window.open / placeIn / show) or reverse
// (out: window.close / placeOut / hide). The runtime exposes that as
// `iIsReversed` (1 on reverse legs) and by flipping `iTime` (0→1 in, 1→0
// out) so symmetric shaders auto-mirror. Both names below resolve in the
// daemon UBO and the kwin default-block branch, so a shader uses them
// identically on either runtime.

// Direction as a clean boolean. Packs used to hand-inline the comparison at
// every use site; this gives the contract ONE named form, so a pack can no
// longer spell the test differently from its siblings.
#define p_reversed (iIsReversed == 1)

// Un-flipped, always-forward 0→1 leg progress. Bundled shaders used to
// hand-roll exactly this `(iIsReversed == 1) ? (1.0 - iTime) : iTime` to
// recover direction-independent progress; the T1.5 migration replaced
// every hand-rolled copy with this helper — new packs call it directly.
float legProgress() {
    return p_reversed ? (1.0 - iTime) : iTime;
}

// ─── Geometry-leg helpers ──────────────────────────────────────────────
// A geometry morph (window.movement.*) hands the vertex stage the leg's
// endpoints as `iFromRect` / `iToRect`.
//
// THE KWIN BRANCH DOES NOT DECLARE THEM and this header does not either: both
// rects are UBO-branch members of the transition tail, and the compositor
// pushes them to any shader that DECLARES them. So a pack reading either rect
// on the kwin path must declare them itself, inside its own
// `#ifdef PHOSPHOR_KWIN`, which is what all six packs that use them do.
// The helpers below take the rects as arguments for that reason rather than
// reading them.
//
// Packs need two things from these rects:
// which way the window actually went, and how much of the leg was motion
// at all.
//
// Center-to-center delta answers NEITHER. A window pinned at one edge and
// grown across the strip (the scrolling width/height cycles, a zone-span
// widen, an unmaximize back to a shared edge) moves its center by half the
// size change while the window itself is anchored — so a pack that reads
// the center delta as travel applies a full-strength trail, lane stagger or
// crease pattern to what is really a stretch, and the window tears into
// parts that settle at different times. Only `window-morph` escaped that,
// because it morphs in the fragment and never asks which way the leg went.

// The RIGID part of a leg: the displacement both edges of the rect share on
// each axis. Edges moving the same way carry a common translation of the
// smaller magnitude; edges moving apart (or one held still) are the window
// resizing, not traveling, and contribute nothing.
//
// Pinned left edge, width +640  → (0, 0)      pure resize
// Whole rect slid right by 640  → (640, 0)    pure move
// Slid 100 while growing 640    → (100, 0)    the shared 100
vec2 legTranslation(vec4 fromRect, vec4 toRect) {
    vec2 nearEdge = toRect.xy - fromRect.xy;
    vec2 farEdge = (toRect.xy + toRect.zw) - (fromRect.xy + fromRect.zw);
    // step() is 1 where the two deltas agree in sign. A zero delta lands on
    // the 1 side, which is harmless because a zero far delta is zeroed by
    // the min() and a zero near delta by sign(nearEdge) — a held edge means
    // the window is not rigidly traveling on that axis.
    vec2 sameWay = step(vec2(0.0), nearEdge * farEdge);
    return sameWay * sign(nearEdge) * min(abs(nearEdge), abs(farEdge));
}

// How much of the leg is travel rather than resize, in [0, 1]. 1 means the
// leg is pure slide with no size change at all, 0 means pure anchored
// stretch. This is one scalar for the whole leg, not a per-axis split: a leg
// that slides on one axis while growing on the other lands in between and
// damps the transit character on both. Packs whose character only makes
// sense while the window is in transit (trailing lag, lane stagger,
// perpendicular bow) scale that character by this, so they degrade to a
// clean uniform morph on a stretch and keep their full look on a real slide.
//
// Unlike legDirection this has no pixel deadband, so a sub-pixel rigid
// residue still reads as travel and can return a large share of motion
// smaller than legDirection accepts as an axis. Such a leg does not normally
// play at all.
float legTravelShare(vec4 fromRect, vec4 toRect) {
    float moved = length(legTranslation(fromRect, toRect));
    float resized = length(toRect.zw - fromRect.zw);
    return moved / max(moved + resized, 1.0e-3);
}

// The leg's axis, as a unit vector. The rigid translation names it when the
// window traveled; failing that the growth axis does, so an anchored
// stretch still orients along the axis that actually changed rather than a
// fabricated default. On that fallback the direction is a function of the
// SIZE DELTA alone and knows nothing about which edge was held, so its sign
// is per axis the sign of the size change: a grow points along the positive
// axis and a shrink along the negative one, whichever edge stayed put. Only
// a leg that neither moved nor resized falls through to the downward
// default.
//
// The 1.0 thresholds are one square pixel — below that the vector is
// rounding residue and normalize() would amplify it into a random axis.
vec2 legDirection(vec4 fromRect, vec4 toRect) {
    vec2 moved = legTranslation(fromRect, toRect);
    if (dot(moved, moved) > 1.0) {
        return normalize(moved);
    }
    vec2 grown = toRect.zw - fromRect.zw;
    if (dot(grown, grown) > 1.0) {
        return normalize(grown);
    }
    return vec2(0.0, 1.0);
}

// ─── Small shared helpers ──────────────────────────────────────────────
// Premultiply a straight-alpha color (scale rgb by alpha). Many shaders
// build a straight-alpha result and premultiply once at output for the
// premultiplied-alpha blend pipeline; this is that final step by name.
vec4 premultiply(vec4 c) {
    return vec4(c.rgb * c.a, c.a);
}

// iResolution floored to at least 1 px per axis. Guards the early-frame
// `iResolution = (0, 0)` case (Qt resets it to the QQuickItem bounds on
// geometry change) so per-pixel math never divides by zero.
vec2 resolutionSafe() {
    return max(iResolution, vec2(1.0));
}

// The brightest channel that a glow can have on this output without a clipped
// color, as the sRGB value that a pack works with. The final-color hook adds the
// part above alpha as light of its own, so this is not the peak in nits. It is
// 1.0 on an SDR output, and also when a host does not set the peak.
float outputPeak() {
    return 1.0 + phosphorEncodeLight(max(iOutputPeak, 1.0) - 1.0);
}

// The bound for a premultiplied color that must not be brighter than its
// coverage. Use it in place of clamp(rgb, 0.0, a), which gives the same result on
// an SDR output. On an HDR output it keeps the highlights of the content.
vec3 clampContent(vec3 rgb, float a) {
    float cover = max(a, 0.0);
#ifdef PHOSPHOR_KWIN
    return clamp(rgb, vec3(0.0), vec3(cover));
#else
    return clamp(rgb, vec3(cover * phosphorContentRange.x), vec3(cover * phosphorContentRange.y));
#endif
}

// The bound for a premultiplied color that has a glow added. Use it in place of
// clamp(rgb, 0.0, 1.0), which gives the same result on an SDR output. On an HDR
// output it keeps the highlights of the content, and the glow can be as bright
// as the output.
vec3 clampLight(vec3 rgb) {
#ifdef PHOSPHOR_KWIN
    return clamp(rgb, vec3(0.0), vec3(outputPeak()));
#else
    return clamp(rgb, vec3(phosphorContentRange.x), vec3(max(phosphorContentRange.y, outputPeak())));
#endif
}

// ─── Final-color hook (HDR color management) ─────────────────────────
// Every final `fragColor` write in the animation pipeline routes through
// `PHOSPHOR_FINALIZE_COLOR(...)`: the entry scaffold's generated main()s
// (animationshaderregistry.cpp) and bmw_compat's `setOutputColor()`. The
// guarded default below is identity.
//
// The kwin-effect WINDOW-animation path overrides it before this header
// is included: shader_textures.cpp splices KWin's colormanagement.glsl
// plus `#define PHOSPHOR_FINALIZE_COLOR(c) phosphorFinalizeColor(c)` right after
// `#version`, converting the shader's sRGB output into the output's
// blending space. Installing a shader via OffscreenEffect::setShader
// REPLACES KWin's present shader (which normally carries that
// conversion), so without the override HDR outputs render every window
// animation dim and desaturated.
//
// On the UBO branch, phosphorFinalizeColor() returns c unchanged while
// iOutputLinearColor is 0 and the peak is 1.0 (daemon RHI, previews and SDR
// outputs). With iOutputLinearColor, the target is the linear scene of an HDR output, and the function converts
// premultiplied sRGB into premultiplied linear light with the primaries of the
// output. The pictures that a pack reads can hold extended sRGB there: values
// above 1.0 are highlights, and values below 0.0 are colors that sRGB cannot
// hold. See phosphorNoteContent() for how the two stay apart from a glow.
#ifndef PHOSPHOR_FINALIZE_COLOR
#ifdef PHOSPHOR_KWIN
#define PHOSPHOR_FINALIZE_COLOR(c) (c)
#else
vec3 phosphorSrgbToLinear(vec3 srgb) {
    // The curve continues as a mirror image below zero, as extended sRGB says.
    vec3 v = abs(srgb);
    vec3 low = v / 12.92;
    vec3 high = pow((v + 0.055) / 1.055, vec3(2.4));
    return sign(srgb) * mix(high, low, lessThanEqual(v, vec3(0.04045)));
}
vec3 phosphorLinearToSrgb(vec3 light) {
    vec3 v = abs(light);
    return sign(light) * mix(1.055 * pow(v, vec3(1.0 / 2.4)) - 0.055, v * 12.92, lessThanEqual(v, vec3(0.0031308)));
}
// The light of @p add, an sRGB color that a pack adds to content with the coverage
// @p a. The two together are at most at the peak of the output. Else the output cuts
// off each channel, and the glow loses its hue.
vec3 phosphorAddedLight(vec3 add, float a) {
    vec3 room = vec3(max(iOutputPeak, 1.0)) - a * phosphorSrgbToLinear(vec3(phosphorContentRange.y));
    return min(phosphorSrgbToLinear(add), max(room, vec3(0.0)));
}
vec4 phosphorFinalizeColor(vec4 c) {
    bool isLinear = iOutputLinearColor != 0;
    if (!isLinear && iOutputPeak <= 1.0) {
        return c;
    }
    // Split the color into covered light (base) and light that the pack adds on
    // top (add), so a glow above alpha and sparks with alpha zero survive
    // without clipping or a 1/a blowup. The covered light can be as bright as
    // the brightest content that the pack read.
    float a = clamp(c.a, 0.0, 1.0);
    vec3 base = clamp(c.rgb, vec3(a * phosphorContentRange.x), vec3(a * phosphorContentRange.y));
    vec3 add = max(c.rgb - vec3(a * phosphorContentRange.y), vec3(0.0));
    if (!isLinear && add == vec3(0.0)) {
        return c;
    }
    vec3 light = (a > 1.0e-5 ? phosphorSrgbToLinear(base / a) * a : vec3(0.0)) + phosphorAddedLight(add, a);
    if (isLinear) {
        return vec4(max(iOutputColorMatrix * light, vec3(0.0)), a);
    }
    // The target is a picture for another pack, which takes what it reads as
    // content. So write the sum as content, up to the limit for it, and only the
    // rest as added light. The next pack then gets the same light from it.
    vec3 held = min(light, vec3(a * 2.0 * iOutputPeak));
    vec3 srgb = a > 1.0e-5 ? phosphorLinearToSrgb(held / a) * a : vec3(0.0);
    return vec4(srgb + phosphorLinearToSrgb(light - held), a);
}
#define PHOSPHOR_FINALIZE_COLOR(c) phosphorFinalizeColor(c)
#endif
#endif

#endif // PHOSPHOR_ANIMATION_UNIFORMS_GLSL
