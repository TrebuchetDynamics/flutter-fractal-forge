cmake_minimum_required(VERSION 3.20)
project(fractal_engine_bridge LANGUAGES NONE)

# Flutter's generated environment carries the Dart flag; off builds need no Cargo.
include("${CMAKE_SOURCE_DIR}/flutter/ephemeral/generated_config.cmake")
set(fractal_engine_bridge_bundled_libraries "" PARENT_SCOPE)
foreach(entry IN LISTS FLUTTER_TOOL_ENVIRONMENT)
  if(entry MATCHES "^DART_DEFINES=(.*,)?UlVTVF9DT1JFPWZhbHNl($|,)")
    # Expand Flutter's configuration-specific bundle destination at generation
    # time, like install(FILES); the install-time prefix can be a literal genex.
    install(CODE "file(REMOVE \"\$ENV{DESTDIR}${CMAKE_INSTALL_PREFIX}/fractal_bridge.dll\")"
      COMPONENT Runtime)
    return()
  endif()
endforeach()

find_program(CARGO_EXECUTABLE cargo REQUIRED)
get_filename_component(PLUGIN_WINDOWS_DIR "${CMAKE_CURRENT_SOURCE_DIR}" REALPATH)
get_filename_component(REPO_ROOT "${PLUGIN_WINDOWS_DIR}/../../.." ABSOLUTE)
set(RUST_TARGET x86_64-pc-windows-msvc)
# Visual Studio selects the configuration at build time, not via CMAKE_BUILD_TYPE.
set(RUST_TARGET_DIR "${CMAKE_CURRENT_BINARY_DIR}/rust-target/$<CONFIG>")
set(RUST_PROFILE "$<IF:$<CONFIG:Debug>,debug,release>")
set(RUST_LIBRARY "${RUST_TARGET_DIR}/${RUST_TARGET}/${RUST_PROFILE}/fractal_bridge.dll")
file(GLOB_RECURSE RUST_INPUTS CONFIGURE_DEPENDS
  "${REPO_ROOT}/rust/crates/*.rs" "${REPO_ROOT}/rust/crates/*/Cargo.toml")
add_custom_command(
  OUTPUT "${RUST_LIBRARY}"
  COMMAND "${CARGO_EXECUTABLE}" build
    --manifest-path "${REPO_ROOT}/rust/crates/fractal-bridge/Cargo.toml"
    --target "${RUST_TARGET}" --target-dir "${RUST_TARGET_DIR}"
    --locked --offline "$<$<NOT:$<CONFIG:Debug>>:--release>"
  WORKING_DIRECTORY "${REPO_ROOT}/rust"
  DEPENDS ${RUST_INPUTS} "${REPO_ROOT}/rust/Cargo.toml"
    "${REPO_ROOT}/rust/Cargo.lock" "${REPO_ROOT}/rust/rust-toolchain.toml"
  COMMAND_EXPAND_LISTS VERBATIM)
add_custom_target(fractal_engine_bridge_build ALL DEPENDS "${RUST_LIBRARY}")
set(fractal_engine_bridge_bundled_libraries "${RUST_LIBRARY}" PARENT_SCOPE)
