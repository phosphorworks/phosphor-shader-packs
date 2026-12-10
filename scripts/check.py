#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Phosphor Works Team
# SPDX-License-Identifier: LGPL-2.1-or-later
"""Structural checks on the packs and the curves, with the standard library only.

Each family is a directory of packs/ (surface, animation, overlay, pointer).
Every pack directory of a family holds a metadata.json that parses, whose id
is the directory's name and whose shader files exist. Every #include names a
file beside the shader or in the family's shared/ directory. Every shader
carries an SPDX copyright and an LGPL-2.1-or-later or GPL-3.0-or-later license
identifier, joined with AND to a permissive upstream license where the file
incorporates one. No shader uses a name with the prefix of an app (`PZ_`,
`pz_`, `pzName`): the contract names of the packs start with `PHOSPHOR_`,
`phosphor` or `p_`, and a pack's own helpers need no prefix. Every curve in
curves/ parses, and its name is its file name.

What a pack's GLSL compiles to, and whether its parameters match its shader,
is checked by phosphor-pack-validate from phosphor-engine-libs, which CI
runs over every pack.
"""

import json
import re
import sys
from pathlib import Path

TOP = Path(__file__).resolve().parent.parent
PACKS = TOP / "packs"
CURVES = TOP / "curves"
FAMILIES = ("surface", "animation", "overlay", "pointer")
# A file that incorporates permissive upstream code names both licenses,
# e.g. "LGPL-2.1-or-later AND BSD-3-Clause".
LICENCES = {"LGPL-2.1-or-later", "GPL-3.0-or-later"}
UPSTREAM_LICENCES = {"BSD-3-Clause", "MIT"}
SHADER_SUFFIXES = {".frag", ".vert", ".glsl"}
INCLUDE = re.compile(r"^\s*#include\s+[<\"]([^>\"]+)[>\"]", re.MULTILINE)
# A name with the prefix of an app: PZ_FINALIZE_COLOR, pz_rand, pzFinalizeColor.
APP_PREFIX = re.compile(r"(?<![A-Za-z0-9])(?:PZ_|pz_|pz[A-Z])\w*")


def main() -> int:
    problems = []

    def problem(path: Path, message: str) -> None:
        problems.append(f"{path.relative_to(TOP)}: {message}")

    families = sorted(p.name for p in PACKS.iterdir() if p.is_dir())
    if families != sorted(FAMILIES):
        problem(PACKS, f"holds {families}, expected {sorted(FAMILIES)}")

    pack_count = 0
    for family in FAMILIES:
        root = PACKS / family
        shared = root / "shared"
        if not root.is_dir():
            continue
        packs = sorted(p for p in root.iterdir() if p.is_dir() and p != shared)
        if not packs:
            problem(root, "no packs found")
        pack_count += len(packs)
        for pack in packs:
            meta_path = pack / "metadata.json"
            if not meta_path.is_file():
                problem(pack, "no metadata.json")
                continue
            try:
                meta = json.loads(meta_path.read_text(encoding="utf-8"))
            except json.JSONDecodeError as error:
                problem(meta_path, f"does not parse: {error}")
                continue
            if meta.get("id") != pack.name:
                problem(meta_path, f"id is {meta.get('id')!r}, not the directory name {pack.name!r}")
            shaders = [meta.get("fragmentShader")]
            for key in ("vertexShader", "bufferShader"):
                if key in meta:
                    shaders.append(meta[key])
            shaders += [s for s in meta.get("bufferShaders", []) if not s.startswith("builtin:")]
            for shader in shaders:
                if not isinstance(shader, str) or not (pack / shader).is_file():
                    problem(meta_path, f"names shader {shader!r}, which is not in the pack")

        for shader in sorted(p for p in root.rglob("*") if p.suffix in SHADER_SUFFIXES):
            text = shader.read_text(encoding="utf-8")
            head = text.splitlines()[:10]
            if not any(line.startswith("// SPDX-FileCopyrightText: ") for line in head):
                problem(shader, "no SPDX-FileCopyrightText line in its header")
            # REUSE-IgnoreStart
            tag = "// SPDX-License-Identifier:"
            # REUSE-IgnoreEnd
            ids = [line[len(tag):].strip() for line in head if line.startswith(tag)]
            parts = ids[0].split(" AND ") if len(ids) == 1 else []
            if not parts or parts[0] not in LICENCES or not set(parts[1:]) <= UPSTREAM_LICENCES:
                problem(shader, f"license identifier {ids or 'missing'}, expected one of {sorted(LICENCES)}")
            for name in sorted(set(m.group(0) for m in APP_PREFIX.finditer(text))):
                problem(shader, f"uses {name}, which has the prefix of an app")
            for name in INCLUDE.findall(text):
                if not (shader.parent / name).is_file() and not (shared / name).is_file():
                    problem(shader, f"includes {name}, which is neither beside it nor in packs/{family}/shared")

    curves = sorted(CURVES.glob("*.json"))
    if not curves:
        problem(CURVES, "no curves found")
    for curve in curves:
        try:
            data = json.loads(curve.read_text(encoding="utf-8"))
        except json.JSONDecodeError as error:
            problem(curve, f"does not parse: {error}")
            continue
        if data.get("name") != curve.stem:
            problem(curve, f"name is {data.get('name')!r}, not the file name {curve.stem!r}")

    for line in problems:
        print(line)
    print(f"{pack_count} packs and {len(curves)} curves checked, {len(problems)} problems")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
