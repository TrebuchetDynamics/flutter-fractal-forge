Pod::Spec.new do |s|
  s.name = 'fractal_engine_bridge'
  s.version = '0.1.0'
  s.summary = 'Rust engine FFI bridge for Fractal Forge.'
  s.homepage = 'https://github.com/TrebuchetDynamics/fractal-forge'
  s.license = { :type => 'Apache-2.0', :file => '../LICENSE' }
  s.author = 'TrebuchetDynamics'
  s.source = { :path => '.' }
  s.ios.deployment_target = '15.0'
  # CocoaPods requires a file pattern even for a script-only pod.
  s.preserve_paths = 'fractal_engine_bridge.podspec'

  # CocoaPods' build dir includes the SDK suffix (iphoneos or iphonesimulator).
  archive = '$(PODS_CONFIGURATION_BUILD_DIR)/fractal-engine-rust/libfractal_bridge.a'
  s.script_phase = {
    :name => 'Build iOS Rust bridge',
    :execution_position => :before_compile,
    :shell_path => '/bin/bash',
    :output_files => [archive],
    # Let Cargo track the workspace inputs; check the Dart define on every build.
    :always_out_of_date => '1',
    :script => <<~'BASH'
      set -euo pipefail
      archive="$SCRIPT_OUTPUT_FILE_0"
      output="$(dirname "$archive")"
      mkdir -p "$output"

      case "$PLATFORM_NAME" in
        iphoneos)
          targets=(aarch64-apple-ios)
          clang_flags=(-arch arm64 "-miphoneos-version-min=$IPHONEOS_DEPLOYMENT_TARGET")
          ;;
        iphonesimulator)
          targets=(aarch64-apple-ios-sim x86_64-apple-ios)
          clang_flags=(-arch arm64 -arch x86_64 "-mios-simulator-version-min=$IPHONEOS_DEPLOYMENT_TARGET")
          ;;
        *)
          echo "error: Unsupported iOS platform for the Rust bridge: $PLATFORM_NAME" >&2
          exit 1
          ;;
      esac

      # Flutter writes the app's defines to its generated xcconfig, not the Pods target.
      config="$PODS_ROOT/../Flutter/Generated.xcconfig"
      defines="$(sed -n 's/^DART_DEFINES=//p' "$config")"
      case ",$defines," in
        *,UlVTVF9DT1JFPWZhbHNl,*) # RUST_CORE=false
          # Overwrite the previous archive so toggling the flag relinks Runner.
          xcrun --sdk "$PLATFORM_NAME" clang "${clang_flags[@]}" -x c -c /dev/null -o "$output/disabled.o"
          xcrun libtool -static -o "$archive" "$output/disabled.o"
          exit 0
          ;;
      esac

      export PATH="${CARGO_HOME:-$HOME/.cargo}/bin:$PATH"
      if ! command -v cargo >/dev/null; then
        echo 'error: Rust core needs Cargo on PATH. Install the toolchain pinned in rust/rust-toolchain.toml.' >&2
        exit 1
      fi
      cd -P "$PODS_TARGET_SRCROOT"
      cd ../../../rust
      profile=debug
      set --
      if [[ "$CONFIGURATION" != Debug ]]; then
        profile=release
        set -- --release
      fi
      target_dir="$output/cargo-target"
      archives=()
      for target in "${targets[@]}"; do
        # macOS ships Perl but not GNU timeout. Bound Cargo (including lock waits).
        if ! /usr/bin/perl -e 'alarm shift; exec @ARGV or die "exec: $!\n"' 600 \
          cargo build --manifest-path crates/fractal-bridge/Cargo.toml \
          --target-dir "$target_dir" --target "$target" --locked --offline "$@"; then
          echo "error: Rust build for $target failed (600-second limit per target)." >&2
          echo "error: Add $target to the pinned toolchain, then run cd rust && cargo fetch --locked." >&2
          exit 1
        fi
        archives+=("$target_dir/$target/$profile/libfractal_bridge.a")
      done
      if [[ "$PLATFORM_NAME" == iphoneos ]]; then
        cp "${archives[0]}" "$archive"
      else
        xcrun lipo -create "${archives[@]}" -output "$archive"
      fi
    BASH
  }
end
