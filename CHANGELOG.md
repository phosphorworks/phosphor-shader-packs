<!-- SPDX-FileCopyrightText: 2026 Phosphor Works Team -->
<!-- SPDX-License-Identifier: CC0-1.0 -->

# Changelog

This file records each release of phosphor-shader-packs, the shader packs and animation curves that the suite
shares. Up to 0.1.0, the repository was phosphor-surface-packs and held the surface packs only.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). The versions follow
[Semantic Versioning](https://semver.org/spec/v2.0.0.html), as the phosphor-works conventions say.

## [Unreleased]

### Added

- `iOldAnchorRectInTexture` in `animation_uniforms.glsl` gives the UV sub-rect of the card within the old-content
  snapshot (`uOldWindow`). `oldColor()` of `old_content.glsl` samples the snapshot through it, so the old content of
  a morph or tab transition lands where it was when the snapshot has another canvas than the live texture (client
  shadows). When a host leaves it at (0, 0, 0, 0), `oldColor()` uses `iAnchorRectInTexture` as before. On the
  default-block (KWin) branch it is a new uniform that a host can leave unset.
  ([workspace#162](https://github.com/phosphorworks/workspace/issues/162))
- On an HDR output, `outputPeak()` of the animation, pointer and surface families gives the brightest value
  that a glow can have without a clipped color. It is 1.0 on an SDR output. `clampLight()` (animation) and
  `premulLight()` (pointer) limit a glow to it. `clampContent()` (animation) and `surfaceClampContent()` (surface) limit a color
  that came from a picture, and keep the highlights of the picture. ([workspace#332](https://github.com/phosphorworks/workspace/issues/332))
- The include `covers.glsl` of the animation family is for a pack that handles the covered parts of a window itself, for
  example a pack that is built from tiles. It gives the pack the windows that covered its window when the transition
  started (`iCoverCount` and `iCoverRects`), and `coverTouchesPolygon()` tells if a cover overlaps a tile. A host does not
  mask the output of a pack that reads `iCoverCount`. The count is 0 on a host that does not fill it, and the pack then
  plays on the whole window.
  ([workspace#318](https://github.com/phosphorworks/workspace/issues/318))
- The metadata key `usesHighlights` of a surface pack says that the pack draws light above SDR white. Fireflies uses it.
- The include `covered_area.glsl` of the animation family is for a pack that plays on the covered part of a window and
  draws on the whole output. It gives the pack the part that changes, the old window, and what shows at a pixel that the
  transition did not reach yet.
- The animation pack Tide runs a sheet of water with a foam edge over the covered part of a window. The window becomes
  clear behind the water. On a maximize, a restore or a snap, the water also takes the old window away.
- The animation pack Large Format prints the covered part of a window in bands of white, cyan, magenta, yellow and
  black, as a large format printer does.

### Changed

- **Breaking:** The `AnimationUniforms` UBO block of `animation_uniforms.glsl` grows from 1440 to 1520 bytes, with
  `iCoverCount` at offset 1440 and `iCoverRects` at 1456. A UBO host must update to a phosphor-libs whose
  `AnimationUniformExtension` is 848 bytes.
  ([workspace#318](https://github.com/phosphorworks/workspace/issues/318))
- **Breaking:** The UBO blocks get the colors of the output. `AnimationUniforms` grows from 1392 to 1440 bytes,
  `PointerUniforms` from 1280 to 1344 bytes, and `SurfaceUniforms` from 672 to 736 bytes. A UBO host must update
  phosphor-libs at the same time. ([workspace#328](https://github.com/phosphorworks/workspace/issues/328))
- On an HDR output, the glow of animation packs, four pointer packs and Fireflies can be brighter than SDR white. It is
  never brighter than the peak of the output. Nothing changes on an SDR output.
- **Breaking:** The `AnimationUniforms` UBO block of `animation_uniforms.glsl` grows from 1376 to 1392 bytes, with
  `iOldAnchorRectInTexture` at offset 1376. A UBO host must update to a phosphor-libs whose
  `AnimationUniformExtension` is 720 bytes, which leaves the field at (0, 0, 0, 0) by default.

### Fixed

- On the UBO (Qt RHI) branch, `PHOSPHOR_FINALIZE_COLOR` writes the primaries of the HDR output, and the strip, pointer
  and surface packs use it too. Before, their colors were wrong there.
  ([workspace#328](https://github.com/phosphorworks/workspace/issues/328))
- The packs keep the highlights and the wide colors of an HDR window. Before, they cut them off at SDR white.
- Energize A and Energize B take no power of a negative number at the end of their animation.
- On the UBO (Qt RHI) branch, `surfaceColor()` and `oldColor()` give transparent for a part of the card that the
  texture does not hold. A client that is late for a larger size showed its last pixels as streaks there.
- `oldColor()` gives transparent for every point that the snapshot of the old window does not hold, also outside the
  card. Before, the edge of a maximized window smeared into the place of the shadow when the user restored it.
  ([workspace#355](https://github.com/phosphorworks/workspace/issues/355))
- On the UBO (Qt RHI) branch, Genie and Phosphor Siphon keep the size of a window whose picture has a margin for a
  shadow or a glow. Before, the window filled the margin while it came back. The margin of Genie also stays in its
  place while the window is at rest.
  ([workspace#359](https://github.com/phosphorworks/workspace/issues/359))
- `borderComposite()` and Double Border add the shares of the border and the content. Before, the smooth inner edge of a
  round border was partly transparent. ([workspace#363](https://github.com/phosphorworks/workspace/issues/363))
- The grain of Glass uses the hash without `sin()`, as the other glass packs do, so it looks the same on each driver and
  target format. ([workspace#365](https://github.com/phosphorworks/workspace/issues/365))
- Genie, Phosphor Siphon, Flow, Fold, Stretch, Ripple Snap, Phosphor Stream and Window Morph keep the outer pixel row of
  a window without a margin. Before, that row was half transparent during the whole animation.
  ([workspace#368](https://github.com/phosphorworks/workspace/issues/368))

## [0.3.0] - 2026-12-19

### Added

- `phosphorSurfaceRect()` in `animation_uniforms.glsl` gives the UV sub-rect of the card in `uTexture0` on the UBO
  branch. It returns `iLayerRectInTexture` when `iHasSurfaceLayer` is non-zero, and `iAnchorRectInTexture` if not.

### Changed

- **Breaking:** The `AnimationUniforms` UBO block of `animation_uniforms.glsl` grows from 1344 to 1376 bytes. Its new
  32-byte tail at offset 1344 holds `iLayerRectInTexture`, `iWindowOpacity`, `iHasSurfaceLayer`, `iOutputLinearColor`
  and a pad. Before, the UBO branch defined the first three as the constants (0, 0, 1, 1), 1.0 and 0. A UBO host
  must update to a phosphor-libs whose `AnimationUniformExtension` is 1376 bytes. That extension sets
  `iLayerRectInTexture` to (0, 0, 1, 1) and `iWindowOpacity` to 1.0 by default.
  ([workspace#110](https://github.com/phosphorworks/workspace/issues/110))
- The shared vertex stage `animation.vert` and the vertex stages of flow, fold, phosphor-stream, ripple-snap, stretch
  and wobble use `phosphorSurfaceRect()` on the UBO branch. When a host binds a padded surface-layer stack, they map
  the quad to the card in that stack.
- `surfaceColor()` on the UBO branch reads the surface layer through `iLayerRectInTexture` when `iHasSurfaceLayer`
  is non-zero. It multiplies the color by `iWindowOpacity`, as the KWin branch does. `surfacePadRel()` gives the
  padding of the surface layer on the UBO branch too. Before, it gave 0 there.
- `strip_transition.glsl` applies `stripComposite()` on the UBO branch too. It puts the below-strip content of
  `uTexture2` back under the pack output with Porter-Duff source-over alpha. The KWin branch keeps its opaque output.
  When a host does not feed `uTexture2`, the pack output does not change.
- On the UBO branch, the default `PHOSPHOR_FINALIZE_COLOR` calls the new `phosphorFinalizeColor()` of
  `animation_uniforms.glsl`. While `iOutputLinearColor` is 0, it returns the color unchanged. When
  `iOutputLinearColor` is non-zero, it decodes premultiplied sRGB into premultiplied linear color for a linear HDR
  output. Color above the alpha decodes as additive light, so emissive glow does not clip. A host that defines
  `PHOSPHOR_FINALIZE_COLOR` keeps its own hook.

## [0.2.0] - 2026-12-10

### Added

- The animation uniform contract declares `iLegSeed`, a random value in [0, 1) that the host draws again for each
  leg. It is a `float` at offset 664 of the UBO, in the pad after `iIsReversed`. A pack that offsets a hash by it gets
  a new pattern on each play and a stable pattern during the play. A leg that continues the visible motion of the
  leg before it, such as a retarget, keeps that leg's value. A host that does not set the value gives 0.
  ([workspace#115](https://git.phosphor-works.org/phosphor-works-archive/workspace/issues/115))
- The pointer uniform contract gives each press and each release a seed: a random value in [0, 1) in
  `uPointerFlags.z` (the last press) and `uPointerFlags.w` (the last release), read through `pointerPressSeed()` and
  `pointerReleaseSeed()`. The host draws it once for each event, by the rule of `iLegSeed`. Burst and Sparks offset
  the hash of their click spray by it, so two clicks at the same pixel no longer throw the same spray.
- The animation, overlay and pointer packs and the animation curves, from PlasmaZones. They install to
  `share/phosphor-works/shaders/animations`, `shaders/overlays`, `shaders/pointer` and `curves`, as before.
- A `PhosphorShaderPacks` CMake package, installed with the packs. An application that uses the packaged packs
  finds it with `find_package(PhosphorShaderPacks)`, which sets the folder of each installed family.
- `noise.glsl` of the animation family gives `legSeedOffset()`, an offset in [0, 16) on each axis that is new on each
  leg. A pack adds it to the input of a smooth noise, or of a hash of a continuous input, to draw a new pattern on
  each leg.

### Changed

- Each parameter description is one short sentence: what the parameter does, then its unit or the meaning of the
  ends of its range. A parameter with the same id and meaning has the same text in every pack.
- Each pack description says what the effect looks like, in 40 words or fewer.
- The pack and parameter names and the groups use American spelling: Color Distance, Tint color, the group Color.
  The ids and keys do not change.
- The color hook of the animation and pointer families is `PHOSPHOR_FINALIZE_COLOR`, and a host that overrides it
  declares `phosphorFinalizeColor`. A per-window stage tests `PHOSPHOR_OFFSCREEN_TEXCOORDS_TOP_DOWN` for top-down
  offscreen texture coordinates. No pack uses a name with the prefix of an app, and `scripts/check.py` fails on one.
  A host needs a phosphor-libs whose generated `main()` writes through `PHOSPHOR_FINALIZE_COLOR`, and a host that
  overrides the hook overrides that name.
- 39 animation packs offset their random pattern by `iLegSeed`, so each leg draws its own pattern: aretha-materialize,
  aura-glow, broken-glass, circle, crosshatch, desktop-aretha, desktop-dissolve, desktop-phosphor, dissolve, doom,
  energize-a, energize-b, fire, glitch, heat-melt, hexagon, incinerate, ink-splash, matrix, perlin, phosphor-condense,
  phosphor-gate, phosphor-ignite, phosphor-iris, phosphor-peek, phosphor-siphon, phosphor-stream, phosphor-transfer,
  pixel-wipe, randomsquares, ripple, smoke, snap, soft-warp-fade, static-fade, tab-dissolve, tv-glitch,
  voronoi-shatter and wisps. Before, a window that played a pack twice at one place showed the same pattern twice.
  Each pack offsets its hash or noise input by `iLegSeed`, through `hash12` or `legSeedOffset()`. The density, speed
  and timing of each pack do not change. With Random Color on, aura-glow and fire now give a new hue on each leg.
- `surfaceSeed()` in `noise.glsl` hashes the screen origin with `iLegSeed`, so it is new on each leg.
- The repository is phosphor-shader-packs. The surface packs moved from `packs/` to `packs/surface/`.
- `cmake/PhosphorSurfacePacks.cmake` is `cmake/PhosphorShaderPacks.cmake`, and `phosphor_install_surface_packs()` is
  `phosphor_install_shader_packs([FAMILY...])`. `PHOSPHOR_SURFACE_PACKS_DIR` names `packs/surface/`.

### Removed

- The Seed parameters of the aura-glow, fire, hexagon, incinerate and wisps animation packs. `iLegSeed` already
  gives each leg a new pattern, so a fixed seed only moved a pattern that changes on each leg anyway. A stored value
  for one of these parameters has no effect.

### Fixed

- WindTrail fades its ribbon out when the pointer slows down to a stop. Before, the ribbon went out in one frame,
  because the hand slows down below the activation speed before it stops. The new `pointerHeldActivationGate()` of
  the pointer library keeps the activation gate open while the trail still has a sample that the pointer laid down
  above the activation speed. ([PlasmaZones#1445](https://git.phosphor-works.org/phosphor-works-archive/PlasmaZones/issues/1445))
- Arc, Charge, Comet, Echo, Filament, Phosphor Trail, Prism and Sparks use the same held gate. With an activation
  speed above 0, their trail ages out after a slow stop. Before, it went out in one frame. The `activationSpeed`
  description of each one says that a stroke must reach the speed before the pack draws.
  ([PlasmaZones#1445](https://git.phosphor-works.org/phosphor-works-archive/PlasmaZones/issues/1445))

## [0.1.0] - 2026-11-26

The first release. It holds the surface shader packs that the suite ships, in `packs/`. The tag `v0.1.0` is commit `572e2240`, which PlasmaZones and Lambent pin.

[Unreleased]: https://github.com/phosphorworks/phosphor-shader-packs/compare/v0.3.0...HEAD
[0.3.0]: https://github.com/phosphorworks/phosphor-shader-packs/compare/v0.2.0...v0.3.0
[0.2.0]: https://github.com/phosphorworks/phosphor-shader-packs/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/phosphorworks/phosphor-shader-packs/releases/tag/v0.1.0
