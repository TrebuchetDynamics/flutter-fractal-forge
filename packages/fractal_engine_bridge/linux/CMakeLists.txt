cmake_minimum_required(VERSION 3.18)
project(fractal_engine_bridge LANGUAGES NONE)

# Flutter base64-encodes dart-defines. RUST_CORE=false needs no Cargo.
include("${CMAKE_SOURCE_DIR}/flutter/ephemeral/generated_config.cmake")
set(fractal_engine_bridge_bundled_libraries "" PARENT_SCOPE)
foreach(entry IN LISTS FLUTTER_TOOL_ENVIRONMENT)
  if(entry MATCHES "^DART_DEFINES=(.*,)?UlVTVF9DT1JFPWZhbHNl($|,)")
    return()
  endif()
endforeach()

find_program(CARGO_EXECUTABLE cargo)
if(NOT CARGO_EXECUTABLE)
  message(FATAL_ERROR "Rust core requires cargo on PATH (see rust/rust-toolchain.toml).")
endif()
get_filename_component(PLUGIN_ROOT "${CMAKE_CURRENT_SOURCE_DIR}/.." REALPATH)
get_filename_component(REPO_ROOT "${PLUGIN_ROOT}/../.." REALPATH)
execute_process(
  COMMAND "${CARGO_EXECUTABLE}" fetch --locked --offline
  WORKING_DIRECTORY "${REPO_ROOT}/rust"
  TIMEOUT 120
  RESULT_VARIABLE RUST_FETCH_RESULT)
if(NOT RUST_FETCH_RESULT EQUAL 0)
  message(FATAL_ERROR "Rust core could not prepare locked offline dependencies (${RUST_FETCH_RESULT}). Run 'cd rust && cargo fetch --locked' or point CARGO_HOME at the pinned crate cache.")
endif()
set(RUST_TARGET_DIR "${CMAKE_CURRENT_BINARY_DIR}/rust-target")
if(CMAKE_BUILD_TYPE STREQUAL "Debug")
  set(RUST_PROFILE debug)
  set(RUST_PROFILE_ARG "")
else()
  set(RUST_PROFILE release)
  set(RUST_PROFILE_ARG --release)
endif()
set(RUST_LIBRARY "${RUST_TARGET_DIR}/${RUST_PROFILE}/libfractal_bridge.so")
file(GLOB_RECURSE RUST_INPUTS CONFIGURE_DEPENDS
  "${REPO_ROOT}/rust/crates/*.rs" "${REPO_ROOT}/rust/crates/*/Cargo.toml")
add_custom_command(
  OUTPUT "${RUST_LIBRARY}"
  COMMAND "${CARGO_EXECUTABLE}" build
    --manifest-path "${REPO_ROOT}/rust/crates/fractal-bridge/Cargo.toml"
    --target-dir "${RUST_TARGET_DIR}" --locked --offline ${RUST_PROFILE_ARG}
  WORKING_DIRECTORY "${REPO_ROOT}/rust"
  DEPENDS ${RUST_INPUTS} "${REPO_ROOT}/rust/Cargo.toml"
    "${REPO_ROOT}/rust/Cargo.lock" "${REPO_ROOT}/rust/rust-toolchain.toml"
  VERBATIM)
add_custom_target(fractal_engine_bridge_build ALL DEPENDS "${RUST_LIBRARY}")
set(fractal_engine_bridge_bundled_libraries "${RUST_LIBRARY}" PARENT_SCOPE)
