# SPDX-FileCopyrightText: 2026 Phosphor Works Team
# SPDX-License-Identifier: LGPL-2.1-or-later
#
# Installs the packs and curves on their own, for a distribution that
# packages this repository once for every application that draws them:
#
#   cmake -B build && cmake --install build --prefix /usr
#
# Applications don't add this directory. They include
# cmake/PhosphorShaderPacks.cmake instead (see there).

cmake_minimum_required(VERSION 3.20)
project(phosphor-shader-packs VERSION 0.2.0 LANGUAGES NONE)

include(GNUInstallDirs)
include(cmake/PhosphorShaderPacks.cmake)
phosphor_install_shader_packs()

# The PhosphorShaderPacks package, for an application that uses the installed
# packs (cmake/PhosphorShaderPacksConfig.cmake.in). The packs hold no
# binaries, so the package is architecture-independent and lives under the
# data directory.
include(CMakePackageConfigHelpers)
set(_path_vars)
foreach(_family IN LISTS PHOSPHOR_SHADER_PACKS_FAMILIES)
    if(_family STREQUAL "curves")
        set(_var PHOSPHOR_CURVES)
    else()
        string(TOUPPER "PHOSPHOR_${_family}_PACKS" _var)
    endif()
    set(${_var}_INSTALL_DIR "${CMAKE_INSTALL_DATADIR}/${${_var}_DATA_SUBDIR}")
    list(APPEND _path_vars ${_var}_INSTALL_DIR)
endforeach()
set(_package_dir "${CMAKE_INSTALL_DATADIR}/cmake/PhosphorShaderPacks")
configure_package_config_file(
    "${CMAKE_CURRENT_SOURCE_DIR}/cmake/PhosphorShaderPacksConfig.cmake.in"
    "${CMAKE_CURRENT_BINARY_DIR}/PhosphorShaderPacksConfig.cmake"
    INSTALL_DESTINATION "${_package_dir}"
    PATH_VARS ${_path_vars}
)
write_basic_package_version_file(
    "${CMAKE_CURRENT_BINARY_DIR}/PhosphorShaderPacksConfigVersion.cmake"
    VERSION ${PROJECT_VERSION}
    COMPATIBILITY SameMinorVersion
    ARCH_INDEPENDENT
)
install(FILES
    "${CMAKE_CURRENT_BINARY_DIR}/PhosphorShaderPacksConfig.cmake"
    "${CMAKE_CURRENT_BINARY_DIR}/PhosphorShaderPacksConfigVersion.cmake"
    DESTINATION "${_package_dir}"
)
