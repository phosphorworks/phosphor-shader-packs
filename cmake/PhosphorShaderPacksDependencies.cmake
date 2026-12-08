# SPDX-FileCopyrightText: 2026 Phosphor Works Team
# SPDX-License-Identifier: LGPL-2.1-or-later
#
# What the checks of this repository build from another repository: the
# phosphor-engine-libs commit whose phosphor-pack-validate the Validate job of
# CI runs over every pack. Pinned to its archive by version, URL and SHA-256.
# Nothing that installs the packs reads this file.
#
# Bumping the pin: change its VERSION, URL, FILE and SHA256 together, with the
# hash taken from a download you checked.

# Every pin here is for the checks only. workspace/tools/sync reads this list,
# so that it does not hold an app's phosphor-engine-libs pin to this one.
set(PHOSPHOR_SHADER_PACKS_TEST_DEPS phosphor-engine-libs)

set(PHOSPHOR_SHADER_PACKS_DEP_phosphor-engine-libs_VERSION "db0398b906436de893e356fb213805eb55e68937")
set(PHOSPHOR_SHADER_PACKS_DEP_phosphor-engine-libs_URL "https://github.com/phosphorworks/phosphor-engine-libs/archive/db0398b906436de893e356fb213805eb55e68937.tar.gz")
set(PHOSPHOR_SHADER_PACKS_DEP_phosphor-engine-libs_FILE "phosphor-engine-libs-db0398b906436de893e356fb213805eb55e68937.tar.gz")
set(PHOSPHOR_SHADER_PACKS_DEP_phosphor-engine-libs_SHA256 "292e66f034d3146db36f062414eb3a867e81bbfd147f81e3b14debd1211fde42")
