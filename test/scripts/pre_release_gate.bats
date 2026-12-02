#!/usr/bin/env bats

@test "jank evaluation uses the final mature cumulative sample" {
  frames_file="$BATS_TEST_TMPDIR/frames.log"
  cat >"$frames_file" <<'EOF'
Total frames rendered: 62
Janky frames: 7 (11.29%)
Total frames rendered: 150
Janky frames: 9 (6.00%)
EOF

  run awk -v min_frames=10 '
    /Total frames rendered:/ { frames = $4 + 0; next }
    frames >= min_frames && match($0, /Janky frames:.*\(([0-9]+([.][0-9]+)?)%\)/, value) {
      final = value[1] + 0
      count++
    }
    END { if (count) print final + 0 }
  ' "$frames_file"

  [ "$status" -eq 0 ]
  [ "$output" = "6" ]
}

@test "pre-release gate dry run includes every mandatory host and device gate" {
  run "$BATS_TEST_DIRNAME/../../scripts/pre-release-gate.sh" \
    --dry-run --device=192.0.2.1:5555 --soak-seconds=60 \
    --build-name=9.8.7 --build-number=321

  [ "$status" -eq 0 ]
  [[ "$output" == *"flutter analyze"* ]]
  [[ "$output" == *"flutter test"* ]]
  [[ "$output" == *"adb -s 192.0.2.1:5555 forward --remove-all"* ]]
  [[ "$output" == *"flutter test --concurrency=1 integration_test/flows/user_flows_test.dart"* ]]
  [[ "$output" == *"integration_test/flows/critical_journey_test.dart"* ]]
  [[ "$output" == *"integration_test/rendering/render_validation_test.dart"* ]]
  [[ "$output" == *"integration_test/performance/perf_smoke_test.dart"* ]]
  [[ "$output" == *"integration_test/accessibility/semantics_audit_test.dart"* ]]
  [[ "$output" == *"integration_test/performance/catalog_thumbnail_performance_test.dart"* ]]
  [[ "$output" == *"FORCE_RUNTIME_CATALOG_THUMBNAILS=true"* ]]
  [[ "$output" == *"FORCE_GPU_RENDER=true"* ]]
  [ "$(awk '
    index($0, "FORCE_GPU_RENDER=true") &&
    index($0, "integration_test/flows/critical_journey_test.dart -d") { count++ }
    END { print count + 0 }
  ' <<<"$output")" -eq 1 ]
  [[ "$output" == *"flutter build apk --release --target-platform android-x64"* ]]
  [[ "$output" == *"--android-project-arg release-abi=x86_64"* ]]
  [[ "$output" == *"--build-name=9.8.7"* ]]
  [[ "$output" == *"--build-number=321"* ]]
  [ "$(grep -c "adb -s 192.0.2.1:5555 install build/app/outputs/flutter-apk/app-release.apk" <<<"$output")" -eq 2 ]
  [[ "$output" == *"shell am start -W -n com.trebuchetdynamics.fractal.forge/.MainActivity"* ]]
  [[ "$output" == *"guard foreground package com.trebuchetdynamics.fractal.forge"* ]]
  [ "$(grep -c "guard foreground package com.trebuchetdynamics.fractal.forge" <<<"$output")" -eq 5 ]
  [[ "$output" == *"guard foreground package com.trebuchetdynamics.fractal.forge while soak runs"* ]]
  [[ "$output" == *"send-trim-memory"* ]]
  [[ "$output" == *"https://fractal.trebuchetdynamics.com/view?type=julia"* ]]
  [[ "$output" == *"uiautomator"* ]]
  [[ "$output" == *"am force-stop"* ]]
  [[ "$output" == *"svc wifi disable"* ]]
  [[ "$output" == *"preserve network state"* ]]
  [[ "$output" == *"monkey"* ]]
  [[ "$output" == *"--pct-syskeys 0"* ]]
  [[ "$output" == *"--pct-nav 0"* ]]
  [[ "$output" == *"--pct-majornav 0"* ]]
  [[ "$output" == *"--pct-appswitch 0"* ]]
  [[ "$output" == *"--pct-anyevent 0"* ]]
  [[ "$output" == *"--throttle 500"* ]]
  [[ "$output" == *"-s 1 -v -v"* ]]
  [[ "$output" == *"timestamped periodic snapshots and one terminal snapshot after timeout/monkey cleanup"* ]]
  [[ "$output" == *"timeout --signal=INT --kill-after=10"* ]]
  [[ "$output" == *"dumpsys meminfo"* ]]
  [[ "$output" == *"dumpsys gfxinfo"* ]]
  [[ "$output" == *"dumpsys battery"* ]]
  [[ "$output" == *"dumpsys thermalservice"* ]]
  [[ "$output" == *"validate bounded PSS"* ]]
  [[ "$output" == *"validate crash/ANR count: 0"* ]]
  [[ "$output" == *"validate janky frames"* ]]
  [[ "$output" == *"validate thermal status"* ]]
}
