<!-- SPDX-FileCopyrightText: 2026 Phosphor Works Team -->
<!-- SPDX-License-Identifier: CC0-1.0 -->

<!-- BEGIN shared: tools/sync writes this block from workspace/sync/claude-header.md. Change it there. -->
# phosphor-shader-packs

This file has two parts. The rules that every phosphor-works repository follows come first, from the conventions of
the workspace repository, imported below. The sections after them belong to this repository only: what it is, its
layout, how to build and test it, and its own rules, code, skills and agents, and links to the other repositories.
A section here does not repeat a convention. When a section and the conventions disagree, change one of them so
that they agree.

The Claude Code tooling comes from the plugins that `.claude/settings.json` enables and `workspace/tools/setup`
installs. The `phosphor-works` plugin has the command guard, the shared skills (`phosphor-works:build`, `debug`,
`code-audit`, `record-lesson`, `new-repo`), the shared reviewers, and the lesson index, which adds the lessons that
fit each prompt.

@../workspace/claude/conventions.md
<!-- END shared -->

## Overview

The shader packs and animation curves that the phosphor-works apps share: surface decoration packs (borders, glows,
shadows, blur, glass and animated backdrops), window and desktop transition packs, zone overlay packs, pointer packs,
and the curves. The repository is data only: GLSL, pack metadata, curve JSON and a CMake helper that installs each
family under `share/phosphor-works/`.

## Layout

- `packs/<family>/<id>/` is one pack: `metadata.json` and its GLSL (most packs have one `effect.frag`). The families
  are `surface`, `animation`, `overlay` and `pointer`.
- `packs/<family>/shared/` is the family's contract: its uniform block, its vertex stage and the helpers its packs
  include. `packs/animation/shared/covers.glsl` is for a pack that handles the covered parts of a window itself.
  `packs/surface/shared/` also has the Kawase and Gaussian blur passes that a surface pack names as
  `builtin:` in `bufferShaders`.
- `curves/<name>.json` is one animation curve.
- `cmake/PhosphorShaderPacks.cmake` sets `PHOSPHOR_<FAMILY>_PACKS_DIR`, `PHOSPHOR_<FAMILY>_PACKS_DATA_SUBDIR`,
  `PHOSPHOR_CURVES_DIR` and `PHOSPHOR_CURVES_DATA_SUBDIR`, and defines `phosphor_install_shader_packs([FAMILY...])`.
  The root `CMakeLists.txt` only installs every family and the `PhosphorShaderPacks` package, for a distribution.

## Build and test

There is nothing to compile here. CI (`.github/workflows/ci.yml`) runs two jobs on every push to `main` and every pull
request. The `check` job runs three steps:

- `python3 scripts/check.py` (standard library only, read-only): the metadata parses, ids and shader files match,
  includes resolve, every shader has an SPDX copyright and a license of `LGPL-2.1-or-later` or `GPL-3.0-or-later`,
  optionally joined with `AND` to `BSD-3-Clause` or `MIT`, and each curve's `name` is its file name.
- `reuse lint`.
- A standalone `cmake --install` into a staging prefix.

check.py does not compile GLSL or compare parameters with the shader. The `validate` job does: it builds
`phosphor-pack-validate` from the phosphor-engine-libs commit that `cmake/PhosphorShaderPacksDependencies.cmake` pins
(Arch packages in `.github/ci/arch-packages.txt`) and runs it with `--surface`, `--animation`, `--overlay` and
`--pointer` over each family. The JSON schema gate (`tools/validate-json-schemas.py`) runs in PlasmaZones, against the
commit it pins. Before a pull request that changes GLSL or metadata, run `phosphor-pack-validate --<family> <pack dirs>`
from a PlasmaZones or phosphor-engine-libs build over this checkout's packs, and the schema gate from PlasmaZones with
`PHOSPHOR_SHADER_PACKS_DIR=<checkout>`.

## Rules

### The pack format

- The metadata `id` must equal the directory name. `fragmentShader`, `vertexShader`, `bufferShader` and every
  non-`builtin:` entry of `bufferShaders` must name a file in the pack. An `#include` resolves beside the shader or in
  the family's `shared/`.
- The schemas are in `data/schemas/` of phosphor-libs (`surface-metadata`, `animation-metadata`, `shader-metadata`
  for overlays, `pointer-metadata`, `curve`). The renderers are `libs/phosphor-surface`, `libs/phosphor-animation`
  and `libs/phosphor-pointer` there, and `libs/phosphor-zone-rendering` in phosphor-engine-libs. Each family's
  uniform block is mirrored by a C++ struct in its library (for example `SurfaceUniforms` in phosphor-surface's
  `SurfaceShaderUniforms.h`, pinned by `static_assert`), so a contract change is a change set with that library.
- Metadata `name`, `description` and parameter descriptions are user-facing text.
- The install subdirectory of each family is part of the contract. The apps and the users' own packs use it.

### Licensing

REUSE governs the repository. Each shader states its own license in its header. Most surface, animation and pointer
shaders and their shared contracts are `LGPL-2.1-or-later`. The whole overlay family is `GPL-3.0-or-later`. Seven
surface `.frag` files (`blur`, `duotone`, `frosted-glass`, `glass`, `mosaic`, `rain-glass`, `rippled-glass`) and the
animation packs that port Burn-My-Windows are `GPL-3.0-or-later` too. A file that ports upstream code carries a
second `SPDX-FileCopyrightText` for it. The vibrancy block in `packs/surface/shared/surface_color.glsl` ports Hyprland
and is `LGPL-2.1-or-later AND BSD-3-Clause`. A new pack is LGPL unless it incorporates copyleft upstream code.
Metadata JSON, the curves, the textures, `.gitignore`, `README.md` and `.claude/settings.json` are licensed in
`REUSE.toml`. The license texts are in `LICENSES/`.

## Other repositories

### How a change reaches the apps

PlasmaZones and Lambent pin a commit of this repository by archive URL and SHA-256, and fetch it with CPM. A pack
change is a pull request here, then a pin bump in each app: `cmake/PlasmaZonesDependencies.cmake` and the
PlasmaZones packaging (`packaging/nix/package.nix`, `arch/PKGBUILD`, `rpm/plasmazones.spec`), and
`cmake/LambentDependencies.cmake` with Lambent's `packaging/nix/package.nix`. A pin that moves past a breaking
commit (`feat!:` or `refactor!:`) needs the app-side change in the same bump.
