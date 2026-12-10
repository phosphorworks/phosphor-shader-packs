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

# The address that serves the phosphor-works repositories. Each pin of one of
# them names its archive under this address. With -DPHOSPHOR_FORGE=<url>, a
# build fetches from another address that serves the same archives, such as
# the organization under a new name. The pin files of the pinned libraries
# read the same variable. workspace/tools/sync writes the default.
if(NOT PHOSPHOR_FORGE)
    set(PHOSPHOR_FORGE "https://github.com/phosphorworks")
endif()

# Every pin here is for the checks only. workspace/tools/sync reads this list,
# so that it does not hold an app's phosphor-engine-libs pin to this one.
set(PHOSPHOR_SHADER_PACKS_TEST_DEPS phosphor-engine-libs)

set(PHOSPHOR_SHADER_PACKS_DEP_phosphor-engine-libs_VERSION "73d84ab792351447487e2dd4b0963f23d7d6da80")
set(PHOSPHOR_SHADER_PACKS_DEP_phosphor-engine-libs_URL "${PHOSPHOR_FORGE}/phosphor-engine-libs/archive/73d84ab792351447487e2dd4b0963f23d7d6da80.tar.gz")
set(PHOSPHOR_SHADER_PACKS_DEP_phosphor-engine-libs_FILE "phosphor-engine-libs-73d84ab792351447487e2dd4b0963f23d7d6da80.tar.gz")
set(PHOSPHOR_SHADER_PACKS_DEP_phosphor-engine-libs_SHA256 "0de81f4b214bff1abbb9b7c35bc9e9c10ebe2579a99722f229354c834856b72e")
