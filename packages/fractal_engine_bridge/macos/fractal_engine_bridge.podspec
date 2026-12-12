Pod::Spec.new do |s|
  s.name = 'fractal_engine_bridge'
  s.version = '0.1.0'
  s.summary = 'Rust engine FFI bridge for Fractal Forge.'
  s.homepage = 'https://github.com/TrebuchetDynamics/fractal-forge'
  s.license = { :type => 'Apache-2.0', :file => '../LICENSE' }
  s.author = 'TrebuchetDynamics'
  s.source = { :path => '.' }
  s.osx.deployment_target = '12.0'
  # CocoaPods requires a file pattern even for a script-only pod.
  s.preserve_paths = 'fractal_engine_bridge.podspec'

  archive = '$(PODS_CONFIGURATION_BUILD_DIR)/fractal-engine-rust/libfractal_bridge.a'
  # Runner/Configs/AppInfo.xcconfig force-loads this build output.
  s.script_phase = {
    :name => 'Build universal Rust bridge',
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

      # Flutter writes the app's defines to its generated xcconfig, not the Pods target.
      config="$PODS_ROOT/../Flutter/ephemeral/Flutter-Generated.xcconfig"
      defines="$(sed -n 's/^DART_DEFINES=//p' "$config")"
      case ",$defines," in
        *,UlVTVF9DT1JFPWZhbHNl,*) # RUST_CORE=false
          # Keep an explicit linker input so changing the flag relinks the app.
          # This stub replaces any enabled archive without invoking Cargo.
          xcrun clang -arch arm64 -arch x86_64 -x c -c /dev/null -o "$output/disabled.o"
          xcrun libtool -static -o "$archive" "$output/disabled.o"
          exit 0
          ;;
      esac

      export PATH="${CARGO_HOME:-$HOME/.cargo}/bin:$PATH"
      if ! command -v cargo >/dev/null; then
        echo 'error: Rust core needs Cargo on PATH (Rust 1.95.0 with both macOS targets).' >&2
        exit 1
      fi
      cd -P "$PODS_TARGET_SRCROOT"
      cd ../../../rust
      # Empty array expansion with nounset fails in macOS's Bash 3.2.
      profile=debug
      set --
      if [[ "$CONFIGURATION" != Debug ]]; then
        profile=release
        set -- --release
      fi
      target_dir="$output/cargo-target"
      for target in aarch64-apple-darwin x86_64-apple-darwin; do
        # macOS ships Perl but not GNU timeout. Bound Cargo (including lock waits).
        if ! /usr/bin/perl -e 'alarm shift; exec @ARGV or die "exec: $!\n"' 600 \
          cargo build --manifest-path crates/fractal-bridge/Cargo.toml \
          --target-dir "$target_dir" --target "$target" --locked --offline "$@"; then
          echo "error: Rust build for $target failed (600-second limit per target)." >&2
          echo 'error: Install the pinned Rust toolchain and both macOS targets, then run cd rust && cargo fetch --locked.' >&2
          exit 1
        fi
      done
      xcrun lipo -create \
        "$target_dir/aarch64-apple-darwin/$profile/libfractal_bridge.a" \
        "$target_dir/x86_64-apple-darwin/$profile/libfractal_bridge.a" \
        -output "$archive"
    BASH
  }
end
