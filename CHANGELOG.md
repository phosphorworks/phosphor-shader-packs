<!-- SPDX-FileCopyrightText: 2026 Phosphor Works Team -->
<!-- SPDX-License-Identifier: CC0-1.0 -->

# Changelog

This file records each release of phosphor-shader-packs, the shader packs and animation curves that the suite
shares. Up to 0.1.0, the repository was phosphor-surface-packs and held the surface packs only.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). The versions follow
[Semantic Versioning](https://semver.org/spec/v2.0.0.html), as the phosphor-works conventions say.

## [Unreleased]

### Changed

- The animation UBO block (`animation_uniforms.glsl`) grows from 1344 to 1376 bytes. The new 32-byte tail adds
  `iLayerRectInTexture`, `iWindowOpacity`, `iHasSurfaceLayer`, and `iOutputLinearColor`. Breaking ABI change: UBO
  hosts must update `phosphor-libs` (`AnimationUniformExtension`) in lockstep so `iWindowOpacity` defaults to `1.0`.
- `strip_transition.glsl` runs `stripComposite()` on the UBO branch as well as KWin, using Porter-Duff src-over alpha
  on UBO hosts.
- `animation_uniforms.glsl` provides `phosphorFinalizeColor()` on the UBO branch to decode premultiplied sRGB and
  emissive glow into linear output when `iOutputLinearColor` is non-zero.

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

[Unreleased]: https://github.com/phosphorworks/phosphor-shader-packs/compare/v0.2.0...HEAD
[0.2.0]: https://github.com/phosphorworks/phosphor-shader-packs/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/phosphorworks/phosphor-shader-packs/releases/tag/v0.1.0
