<!-- SPDX-FileCopyrightText: 2026 Phosphor Works Team -->
<!-- SPDX-License-Identifier: CC0-1.0 -->

# Phosphor shader packs

This repository holds the shader packs and the animation curves that the Phosphor apps share. Surface packs decorate
windows, panels and popups. Animation packs draw window and desktop transitions. Overlay packs draw the zone
overlays. Pointer packs draw pointer trails, halos and click ripples. The curves give the easing of each motion.
[PlasmaZones](https://github.com/phosphorworks/PlasmaZones) and [Lambent](https://github.com/phosphorworks/Lambent)
draw them.

## Contents

| Path | Contents |
| --- | --- |
| `packs/surface/` | The surface decoration packs: borders, glows, shadows, blur and glass materials, and animated backdrops |
| `packs/animation/` | The window and desktop transition packs |
| `packs/overlay/` | The zone overlay packs |
| `packs/pointer/` | The pointer packs |
| `packs/<family>/<id>/` | One pack: a `metadata.json` (its id, name, parameters and the shaders it runs) and its GLSL |
| `packs/<family>/shared/` | The uniform contract of the family and the helpers that its packs include |
| `curves/` | The animation curves, one JSON file each |
| `cmake/PhosphorShaderPacks.cmake` | The CMake helper for an app |
| `scripts/check.py` | The pack check |

The metadata schemas are in [phosphor-libs](https://github.com/phosphorworks/phosphor-libs) (`data/schemas/`). The
renderers are `libs/phosphor-surface`, `libs/phosphor-animation` and `libs/phosphor-pointer` there, and
`libs/phosphor-zone-rendering` in [phosphor-engine-libs](https://github.com/phosphorworks/phosphor-engine-libs).

## Use

An app pins a commit of this repository and gets it with CPM, as it does with its other pinned sources. Then the app
includes the helper:

```cmake
include(${phosphor-shader-packs_SOURCE_DIR}/cmake/PhosphorShaderPacks.cmake)
phosphor_install_shader_packs(surface curves)  # with no family, it installs every family
target_compile_definitions(myapp PRIVATE
    SURFACE_PACKS_DATA_SUBDIR="${PHOSPHOR_SURFACE_PACKS_DATA_SUBDIR}")
```

`PHOSPHOR_<FAMILY>_PACKS_DIR` and `PHOSPHOR_CURVES_DIR` are the folders in the source tree, for tests and validators.
Skip the install call where the distribution packages this repository on its own. A distribution can package this
repository one time and make each app depend on that package:

```sh
cmake -B build && cmake --install build --prefix /usr
```

The package installs `PhosphorShaderPacksConfig.cmake`. `find_package(PhosphorShaderPacks)` sets the same variables
as the helper, with each folder at its installed place.

## Install location

| Family | Installs to |
| --- | --- |
| surface | `share/phosphor-works/shaders/surface` |
| animation | `share/phosphor-works/shaders/animations` |
| overlay | `share/phosphor-works/shaders/overlays` |
| pointer | `share/phosphor-works/shaders/pointer` |
| curves | `share/phosphor-works/curves` |

An app looks for each family there under each XDG data directory. Thus a pack that a user puts into the folder of
its family under `~/.local/share/phosphor-works/` shows in each app that draws that family.

## Checks

`python3 scripts/check.py` checks the metadata, the shader files, the includes and the license headers of each pack,
and the name of each curve. CI also runs `reuse lint`, and `phosphor-pack-validate` from
[phosphor-engine-libs](https://github.com/phosphorworks/phosphor-engine-libs), which compiles each stage of each pack
and checks its parameters. `cmake/PhosphorShaderPacksDependencies.cmake` pins the phosphor-engine-libs commit that CI
builds the checker from.

## Contributing

[CONTRIBUTING.md](CONTRIBUTING.md) tells how to propose a change, which licenses apply, and how to sign off your
commits.

## License

Most surface, animation and pointer shaders and their shared contracts are licensed under LGPL-2.1-or-later, so other
tools and packs can use them. The other shaders are licensed under GPL-3.0-or-later. These include the whole overlay
family, its shared contract too, and the animation packs that port Burn-My-Windows. The header of each shader gives its license and credits any upstream project. In the surface
family, `shared/surface_color.glsl` has a vibrancy block that is a BSD-3-Clause port from Hyprland. `REUSE.toml`
gives the license of the metadata, the curves and the textures. The license texts are in `LICENSES/`.
