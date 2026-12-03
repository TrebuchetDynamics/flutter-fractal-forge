#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$PROJECT_ROOT"

FLUTTER_BIN="${FLUTTER_BIN:-flutter}"
DEVICE="${ANDROID_DEVICE:-}"
DEVICE_ARGUMENT=""
DISPOSABLE_DEVICE=""
DEVICE_MUTATION_STARTED=0
BUILD_NAME="${RELEASE_BUILD_NAME:-}"
BUILD_NUMBER="${RELEASE_BUILD_NUMBER:-}"
SOAK_SECONDS=300
MAX_PSS_KB="${MAX_PSS_KB:-1048576}"
MAX_PSS_GROWTH_KB="${MAX_PSS_GROWTH_KB:-393216}"
MAX_JANKY_FRAME_PERCENT="${MAX_JANKY_FRAME_PERCENT:-10}"
MIN_JANKY_FRAME_COUNT="${MIN_JANKY_FRAME_COUNT:-10}"
MAX_THERMAL_STATUS="${MAX_THERMAL_STATUS:-3}"
DRY_RUN=0
SKIP_HOST=0
PACKAGE="com.trebuchetdynamics.fractal.forge"
COMPONENT="$PACKAGE/.MainActivity"
DEVICE_ANDROID_ABI=""
DEVICE_FLUTTER_TARGET=""
LOG_DIR=""
WIFI_WAS_ENABLED=""
DATA_WAS_ENABLED=""
FOREGROUND_GUARD_PID=""
SOAK_LOGCAT_START=""

usage() {
  cat <<'EOF'
Usage: scripts/pre-release-gate.sh [options]

Options:
  --device ID          Explicit Flutter/ADB device ID (or ANDROID_DEVICE)
  --disposable-device ID
                       Confirm the same entire device is disposable; required
                       for execution. Apps/data may be deleted or replaced,
                       including by Flutter integration tests. No profile isolation.
  --soak-seconds N     Required wall-clock monkey soak seconds (default: 300 = 5 minutes)
  --build-name NAME    Version name for the production-mode APK
  --build-number N     Version code for the production-mode APK
  --log-dir DIR        Evidence output directory
  --skip-host          Skip analyzer and full host suite
  --dry-run            Print a conditional plan only; no device commands or tests
  --help, -h           Show this help without executing commands

Default: refuse execution before Flutter or ADB. Never use a personal/production
app device. Only an explicitly named, dedicated disposable test device is supported.
No safe same-signature update or isolated Android profile route is established.
A dry run is not qualification evidence; all real gates still need to pass.
EOF
}

set_device_option() {
  local option="$1" value="$2" previous
  if [[ -z "$value" || "$value" == -* ]]; then
    printf '%s requires a nonempty device ID that does not start with "-".\n' "$option" >&2
    exit 2
  fi
  if [[ "$option" == "--device" ]]; then
    # A CLI selection can override ANDROID_DEVICE, but not an earlier CLI ID.
    previous="$DEVICE_ARGUMENT"
  else
    previous="$DISPOSABLE_DEVICE"
  fi
  if [[ -n "$previous" && "$previous" != "$value" ]]; then
    printf 'Conflicting repeated %s IDs are not allowed.\n' "$option" >&2
    exit 2
  fi
  if [[ "$option" == "--device" ]]; then
    DEVICE_ARGUMENT="$value"
    DEVICE="$value"
  else
    DISPOSABLE_DEVICE="$value"
  fi
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --device|--disposable-device)
      set_device_option "$1" "${2:-}"; shift 2 ;;
    --device=*|--disposable-device=*)
      set_device_option "${1%%=*}" "${1#*=}"; shift ;;
    --soak-seconds) SOAK_SECONDS="$2"; shift 2 ;;
    --soak-seconds=*) SOAK_SECONDS="${1#*=}"; shift ;;
    --build-name) BUILD_NAME="$2"; shift 2 ;;
    --build-name=*) BUILD_NAME="${1#*=}"; shift ;;
    --build-number) BUILD_NUMBER="$2"; shift 2 ;;
    --build-number=*) BUILD_NUMBER="${1#*=}"; shift ;;
    --log-dir) LOG_DIR="$2"; shift 2 ;;
    --log-dir=*) LOG_DIR="${1#*=}"; shift ;;
    --skip-host) SKIP_HOST=1; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    --help|-h) usage; exit 0 ;;
    *) printf 'Unknown argument: %s\n' "$1" >&2; exit 2 ;;
  esac
done

if [[ "$DEVICE" == -* ]]; then
  echo 'ANDROID_DEVICE must be a device ID that does not start with "-".' >&2
  exit 2
fi

# Flutter integration can uninstall/reinstall the app before our explicit APK
# install. Refuse before *any* runner or device command, not just adb uninstall.
if [[ "$DRY_RUN" -eq 0 ]]; then
  if [[ -z "$DEVICE" || -z "$DISPOSABLE_DEVICE" || "$DEVICE" != "$DISPOSABLE_DEVICE" ]]; then
    echo 'Refusing device gate: explicitly select --device ID (or ANDROID_DEVICE) and confirm --disposable-device ID with the same ID. The entire device must be dedicated and disposable; app data may be lost. No safe production-app/profile route is established.' >&2
    exit 2
  fi
else
  echo 'PLAN ONLY: not qualification evidence. Execution requires an explicit device and matching --disposable-device ID; the entire test device must be disposable.'
  echo 'ABI below is illustrative (android-x64); execution probes the selected device.'
fi

[[ "$SOAK_SECONDS" =~ ^[0-9]+$ ]] || { echo "--soak-seconds must be an integer" >&2; exit 2; }
if [[ -z "$BUILD_NAME" || -z "$BUILD_NUMBER" ]]; then
  pubspec_identity="$(awk '$1 == "version:" { print $2; exit }' pubspec.yaml)"
  [[ -n "$BUILD_NAME" ]] || BUILD_NAME="${pubspec_identity%+*}"
  [[ -n "$BUILD_NUMBER" ]] || BUILD_NUMBER="${pubspec_identity##*+}"
fi
[[ -n "$BUILD_NAME" ]] || { echo "Could not resolve release build name" >&2; exit 2; }
[[ "$BUILD_NUMBER" =~ ^[0-9]+$ ]] || { echo "--build-number must be an integer" >&2; exit 2; }
LOG_DIR="${LOG_DIR:-qa/pre-release-$(date -u +%Y%m%dT%H%M%SZ)}"
if [[ "$DRY_RUN" -eq 0 ]]; then
  mkdir -p "$LOG_DIR"
fi

print_command() {
  printf '+ '
  printf '%q ' "$@"
  printf '\n'
}

gate_heading() {
  printf '\n=== %s ===\n' "$1" | tee -a "$LOG_DIR/gate.log"
}

run_gate() {
  local label="$1"; shift
  if [[ "$DRY_RUN" -eq 1 ]]; then
    print_command "$@"
    return 0
  fi
  gate_heading "$label" || return
  "$@" 2>&1 | tee -a "$LOG_DIR/gate.log"
}

discover_device() {
  # Execution already requires an explicitly selected and acknowledged device.
  # For a dry run only, render a placeholder rather than discovering a live one.
  [[ -n "$DEVICE" ]] || DEVICE="explicit-disposable-device"
}

remove_disposable_app() {
  if [[ "$DRY_RUN" -eq 1 ]]; then
    print_command adb -s "$DEVICE" uninstall "$PACKAGE"
    return 0
  fi
  if package_is_present "check installed package before uninstall"; then
    adb_gate "remove app on disposable test device" uninstall "$PACKAGE"
  fi
}

install_production_app() {
  remove_disposable_app
  adb_gate "install production-mode device artifact" install \
    build/app/outputs/flutter-apk/app-release.apk
}

adb_lost_device() {
  printf 'adb lost device %s during %s\n' "$DEVICE" "$1" >&2
  exit 3
}

check_adb_connection() {
  timeout --kill-after=2s 10s adb -s "$DEVICE" get-state >/dev/null || adb_lost_device "$1"
}

package_is_present() {
  local path
  if ! path="$(timeout --kill-after=2s 10s adb -s "$DEVICE" shell pm path "$PACKAGE")"; then
    # A missing package can also make pm path exit nonzero.
    check_adb_connection "$1"
    return 1
  fi
  grep -q '^package:' <<<"$path"
}

adb_gate() {
  local label="$1" status=0; shift
  run_gate "$label" adb -s "$DEVICE" "$@" || status=$?
  [[ "$status" -ne 0 ]] || return 0

  check_adb_connection "$label"
  if [[ "$1" == install ]] && package_is_present "$label"; then
    printf 'install reported failure but package is present\n' >&2
  fi
  return "$status"
}

foreground_package() {
  adb -s "$DEVICE" shell dumpsys activity activities 2>/dev/null |
    sed -n -E 's/.* u[0-9]+ ([[:alnum:]_.]+)\/[^ ]+.*/\1/p' |
    head -n1 |
    tr -d '\r'
}

foreground_guard_loop() {
  local current armed=0
  while true; do
    if ! adb -s "$DEVICE" shell pm path "$PACKAGE" 2>/dev/null |
        grep -q '^package:'; then
      armed=0
      sleep 1
      continue
    fi
    current="$(foreground_package || true)"
    if [[ "$current" == "$PACKAGE" ]]; then
      armed=1
    elif [[ "$armed" -eq 1 && -n "$current" ]]; then
      printf '%s foreign_foreground=%s action=restore_%s\n' \
        "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$current" "$PACKAGE" \
        >>"$LOG_DIR/foreground-guard.log"
      adb -s "$DEVICE" shell am start -n "$COMPONENT" \
        >>"$LOG_DIR/foreground-guard.log" 2>&1 || true
    fi
    sleep 1
  done
}

start_foreground_guard() {
  touch "$LOG_DIR/foreground-guard.log"
  foreground_guard_loop &
  FOREGROUND_GUARD_PID=$!
}

stop_foreground_guard() {
  if [[ -n "$FOREGROUND_GUARD_PID" ]]; then
    kill "$FOREGROUND_GUARD_PID" >/dev/null 2>&1 || true
    wait "$FOREGROUND_GUARD_PID" 2>/dev/null || true
    FOREGROUND_GUARD_PID=""
  fi
}

run_foreground_guarded_gate() {
  local label="$1" status=0
  shift
  if [[ "$DRY_RUN" -eq 1 ]]; then
    printf '+ guard foreground package %s while command runs\n' "$PACKAGE"
    run_gate "$label" "$@"
    return
  fi
  start_foreground_guard
  run_gate "$label" "$@" || status=$?
  stop_foreground_guard
  return "$status"
}

collect_soak_sample() {
  local destination="$1" required_marker="$2"
  shift 2
  date -u +%Y-%m-%dT%H:%M:%SZ >>"$destination" || return 1
  local output
  if ! output="$(adb -s "$DEVICE" "$@" 2>&1)"; then
    printf '%s\n' "$output" >>"$destination" || true
    return 1
  fi
  printf '%s\n' "$output" >>"$destination" || return 1
  [[ "$output" == *"$required_marker"* ]]
}

collect_soak_snapshot() {
  local failed=0
  collect_soak_sample "$LOG_DIR/soak-memory.log" 'TOTAL PSS:' \
    shell dumpsys meminfo "$PACKAGE" || failed=1
  collect_soak_sample "$LOG_DIR/soak-frames.log" 'Janky frames:' \
    shell dumpsys gfxinfo "$PACKAGE" framestats || failed=1
  collect_soak_sample "$LOG_DIR/soak-battery.log" 'level:' \
    shell dumpsys battery || failed=1
  collect_soak_sample "$LOG_DIR/soak-thermal.log" 'Thermal Status:' \
    shell dumpsys thermalservice || failed=1
  return "$failed"
}

device_monkey_pids() {
  adb -s "$DEVICE" shell ps -A 2>/dev/null |
    awk '$NF == "com.android.commands.monkey" { print $2 }' |
    tr -d '\r'
}

stop_device_monkey() {
  if [[ "$DRY_RUN" -eq 1 ]]; then
    printf '+ stop Android monkey processes by exact PID\n'
    return 0
  fi
  local pid pids
  pids="$(device_monkey_pids)"
  for pid in $pids; do
    adb -s "$DEVICE" shell kill -INT "$pid" >/dev/null 2>&1 || true
  done
  [[ -z "$pids" ]] || sleep 1
  pids="$(device_monkey_pids)"
  for pid in $pids; do
    adb -s "$DEVICE" shell kill -KILL "$pid" >/dev/null 2>&1 || true
  done
  [[ -z "$pids" ]] || sleep 1
  [[ -z "$(device_monkey_pids)" ]]
}

run_device_soak() {
  # Monkey can discard unsupported event categories and finish a nominal event
  # count early. Use a generous count plus a host wall-clock deadline so the
  # requested soak duration is real rather than an event-count approximation.
  # Lifecycle restoration is covered deterministically above; exclude random
  # navigation/app switches here so the interaction soak cannot repeatedly tear
  # down the EGL surface and trip vendor-driver bugs instead of app behavior.
  # The any-event category can still inject arbitrary system/window keys even
  # with syskeys/nav disabled, so exclude it from this app-interaction soak too.
  # A 500 ms interval keeps the sample representative without turning every
  # raster frame into a synthetic interaction burst on mobile GPUs.
  local events=$((SOAK_SECONDS * 100))
  if [[ "$DRY_RUN" -eq 1 ]]; then
    print_command timeout --signal=INT --kill-after=10 "${SOAK_SECONDS}s" \
      adb -s "$DEVICE" shell monkey -p "$PACKAGE" -s 1 -v -v \
      --pct-syskeys 0 --pct-nav 0 --pct-majornav 0 --pct-appswitch 0 \
      --pct-flip 0 --pct-anyevent 0 --throttle 500 --ignore-crashes --ignore-timeouts "$events"
    printf '+ collect timestamped periodic snapshots and one terminal snapshot after timeout/monkey cleanup\n'
    print_command adb -s "$DEVICE" shell dumpsys meminfo "$PACKAGE"
    print_command adb -s "$DEVICE" shell dumpsys gfxinfo "$PACKAGE"
    print_command adb -s "$DEVICE" shell dumpsys battery
    print_command adb -s "$DEVICE" shell dumpsys thermalservice
    printf '+ preserve shared logcat; collect only entries since device soak start\n'
    printf '+ validate bounded PSS: peak <= %s KiB, growth <= %s KiB\n' \
      "$MAX_PSS_KB" "$MAX_PSS_GROWTH_KB"
    printf '+ validate crash/ANR count: 0\n'
    printf '+ validate janky frames: <= %s%%\n' "$MAX_JANKY_FRAME_PERCENT"
    printf '+ validate thermal status: <= %s\n' "$MAX_THERMAL_STATUS"
    return 0
  fi

  printf '\n=== long-duration interaction soak ===\n' | tee -a "$LOG_DIR/gate.log"
  printf 'Monkey seed: 1 (fixed); verbosity: -v -v\n' | tee -a "$LOG_DIR/gate.log"
  local soak_started_at=$SECONDS
  SOAK_LOGCAT_START="$(adb -s "$DEVICE" shell date '+%m-%d_%H:%M:%S.000' | tr '_' ' ' | tr -d '\r')"
  [[ "$SOAK_LOGCAT_START" =~ ^[0-9]{2}-[0-9]{2}\ [0-9]{2}:[0-9]{2}:[0-9]{2}\.000$ ]] || {
    echo 'Could not read device timestamp for bounded soak logcat.' >&2
    return 1
  }
  timeout --signal=INT --kill-after=10 "${SOAK_SECONDS}s" \
    adb -s "$DEVICE" shell monkey -p "$PACKAGE" -s 1 -v -v \
    --pct-syskeys 0 --pct-nav 0 --pct-majornav 0 --pct-appswitch 0 \
    --pct-flip 0 --pct-anyevent 0 --throttle 500 --ignore-crashes --ignore-timeouts "$events" \
    2>&1 | tee "$LOG_DIR/soak-monkey.log" &
  local soak_pid=$!
  local collection_failed=0
  while kill -0 "$soak_pid" 2>/dev/null; do
    collect_soak_snapshot || collection_failed=1
    sleep 60
  done
  local soak_status
  if wait "$soak_pid"; then
    soak_status=0
  else
    soak_status=$?
  fi
  stop_device_monkey || {
    echo 'Could not stop Android monkey after the soak timeout.' >&2
    return 1
  }
  local soak_elapsed=$((SECONDS - soak_started_at))
  [[ "$soak_status" -eq 124 ]] || {
    echo "Soak ended without the expected wall-clock timeout (exit ${soak_status})." >&2
    return 1
  }
  (( soak_elapsed >= SOAK_SECONDS )) || {
    echo "Soak ended after ${soak_elapsed}s; required ${SOAK_SECONDS}s." >&2
    return 1
  }
  # Cover the last interval only after the full deadline and Monkey cleanup.
  collect_soak_snapshot || {
    echo 'Terminal soak evidence collection failed.' >&2
    return 1
  }
  (( collection_failed == 0 )) || {
    echo 'One or more periodic soak evidence commands failed.' >&2
    return 1
  }

  adb -s "$DEVICE" logcat -d -T "$SOAK_LOGCAT_START" >"$LOG_DIR/soak-logcat.log" 2>&1
  local crash_anr_count
  crash_anr_count="$(
    awk 'BEGIN { IGNORECASE = 1 }
      /FATAL EXCEPTION|ANR in |am_crash|am_anr/ { count++ }
      END { print count + 0 }' \
      "$LOG_DIR/soak-logcat.log" "$LOG_DIR/soak-monkey.log"
  )" || {
    echo "Could not inspect soak logs for crash/ANR markers." >&2
    return 1
  }
  (( crash_anr_count == 0 )) || {
    echo "Soak detected ${crash_anr_count} crash/ANR marker(s)." >&2
    return 1
  }

  local pss_output
  pss_output="$(
    awk '/TOTAL PSS:/ { value=$3; gsub(/,/, "", value); if (value ~ /^[0-9]+$/) print value }' \
      "$LOG_DIR/soak-memory.log"
  )" || {
    echo 'Could not parse soak TOTAL PSS samples.' >&2
    return 1
  }
  mapfile -t pss_samples <<< "$pss_output"
  if [[ "${#pss_samples[@]}" -lt 2 ]]; then
    echo 'Soak did not produce enough TOTAL PSS samples.' >&2
    return 1
  fi
  local first_pss="${pss_samples[0]}"
  local last_pss="${pss_samples[${#pss_samples[@]} - 1]}"
  local peak_pss=0 sample
  for sample in "${pss_samples[@]}"; do
    (( sample > peak_pss )) && peak_pss="$sample"
  done
  local growth_pss=$((last_pss - first_pss))
  printf 'Soak PSS: first=%s KiB last=%s KiB peak=%s KiB growth=%s KiB\n' \
    "$first_pss" "$last_pss" "$peak_pss" "$growth_pss" | tee -a "$LOG_DIR/gate.log"
  (( peak_pss <= MAX_PSS_KB )) || {
    echo "Peak PSS exceeded ${MAX_PSS_KB} KiB." >&2
    return 1
  }
  (( growth_pss <= MAX_PSS_GROWTH_KB )) || {
    echo "PSS growth exceeded ${MAX_PSS_GROWTH_KB} KiB." >&2
    return 1
  }

  local final_janky_percent
  final_janky_percent="$(awk -v min_frames="$MIN_JANKY_FRAME_COUNT" '
    /Total frames rendered:/ { frames = $4 + 0; next }
    frames >= min_frames && /Janky frames:.*\([0-9]+([.][0-9]+)?%\)/ {
      value = $0
      sub(/^.*Janky frames:.*\(/, "", value)
      sub(/%.*/, "", value)
      final = value + 0
      count++
    }
    END { if (count) print final + 0 }
  ' "$LOG_DIR/soak-frames.log")"
  [[ -n "$final_janky_percent" ]] || {
    echo 'Soak did not produce a mature janky-frame percentage sample.' >&2
    return 1
  }
  awk -v actual="$final_janky_percent" -v limit="$MAX_JANKY_FRAME_PERCENT" \
    'BEGIN { exit !(actual <= limit) }' || {
      echo "Final janky frames exceeded ${MAX_JANKY_FRAME_PERCENT}% (${final_janky_percent}%)." >&2
      return 1
    }
  printf 'Soak final janky frames: %s%% (limit %s%%)\n' \
    "$final_janky_percent" "$MAX_JANKY_FRAME_PERCENT" | tee -a "$LOG_DIR/gate.log"

  local peak_thermal_status
  peak_thermal_status="$(awk '
    /[Ss]tatus:[[:space:]]*[0-9]+/ {
      value = $0
      sub(/^.*[Ss]tatus:[[:space:]]*/, "", value)
      sub(/[^0-9].*$/, "", value)
      count++
      if (value + 0 > peak) peak = value + 0
    }
    END { if (count) print peak + 0 }
  ' "$LOG_DIR/soak-thermal.log")"
  [[ -n "$peak_thermal_status" ]] || {
    echo 'Soak did not produce a thermal-status sample.' >&2
    return 1
  }
  (( peak_thermal_status <= MAX_THERMAL_STATUS )) || {
    echo "Thermal status exceeded ${MAX_THERMAL_STATUS} (peak ${peak_thermal_status})." >&2
    return 1
  }
}

run_guarded_device_soak() {
  local status=0
  if [[ "$DRY_RUN" -eq 1 ]]; then
    printf '+ guard foreground package %s while soak runs\n' "$PACKAGE"
    run_device_soak
    return
  fi
  start_foreground_guard
  run_device_soak || status=$?
  stop_foreground_guard
  return "$status"
}

restore_network() {
  if [[ "$DRY_RUN" -eq 0 ]]; then
    if [[ "$WIFI_WAS_ENABLED" == "1" ]]; then
      adb -s "$DEVICE" shell svc wifi enable >/dev/null 2>&1 || true
    elif [[ "$WIFI_WAS_ENABLED" == "0" ]]; then
      adb -s "$DEVICE" shell svc wifi disable >/dev/null 2>&1 || true
    fi
    if [[ "$DATA_WAS_ENABLED" == "1" ]]; then
      adb -s "$DEVICE" shell svc data enable >/dev/null 2>&1 || true
    elif [[ "$DATA_WAS_ENABLED" == "0" ]]; then
      adb -s "$DEVICE" shell svc data disable >/dev/null 2>&1 || true
    fi
  fi
}

capture_network_state() {
  if [[ "$DRY_RUN" -eq 1 ]]; then
    printf '+ preserve network state before offline gate\n'
    return
  fi
  WIFI_WAS_ENABLED="$(adb -s "$DEVICE" shell settings get global wifi_on | tr -d '\r')"
  DATA_WAS_ENABLED="$(adb -s "$DEVICE" shell settings get global mobile_data | tr -d '\r')"
  [[ "$WIFI_WAS_ENABLED" == "0" || "$WIFI_WAS_ENABLED" == "1" ]] ||
    WIFI_WAS_ENABLED=""
  [[ "$DATA_WAS_ENABLED" == "0" || "$DATA_WAS_ENABLED" == "1" ]] ||
    DATA_WAS_ENABLED=""
}
cleanup_device() {
  # Host/preflight failures and plan-only invocations must not mutate a device.
  [[ "$DRY_RUN" -eq 0 && "$DEVICE_MUTATION_STARTED" -eq 1 ]] || return 0
  stop_foreground_guard
  stop_device_monkey || true
  if [[ "$DRY_RUN" -eq 0 && -n "$DEVICE" ]]; then
    adb -s "$DEVICE" shell am broadcast \
      -a android.intent.action.CLOSE_SYSTEM_DIALOGS >/dev/null 2>&1 || true
  fi
  restore_network
}
trap cleanup_device EXIT

if [[ "$SKIP_HOST" -eq 0 ]]; then
  run_gate "analyzer" "$FLUTTER_BIN" analyze
  run_gate "full host suite" "$FLUTTER_BIN" test
fi

discover_device
if [[ "$DRY_RUN" -eq 0 ]]; then
  adb connect "$DEVICE" >/dev/null 2>&1 || true
  # Keep log failures separate from the readiness probe's transport failure.
  gate_heading "device readiness"
  device_state="$(timeout --kill-after=2s 10s adb -s "$DEVICE" get-state)" || adb_lost_device "device readiness"
  printf '%s\n' "$device_state" | tee -a "$LOG_DIR/gate.log"
  DEVICE_ANDROID_ABI="$(timeout --kill-after=2s 10s adb -s "$DEVICE" shell getprop ro.product.cpu.abi | tr -d '\r[:space:]')" || {
    abi_status=$?
    check_adb_connection "probe device ABI"
    printf 'Device ABI probe failed (exit %s).\n' "$abi_status" >&2
    exit "$abi_status"
  }
  case "$DEVICE_ANDROID_ABI" in
    arm64-v8a) DEVICE_FLUTTER_TARGET=android-arm64 ;;
    armeabi-v7a) DEVICE_FLUTTER_TARGET=android-arm ;;
    x86_64) DEVICE_FLUTTER_TARGET=android-x64 ;;
    *) echo "Unsupported device ABI for release gate: $DEVICE_ANDROID_ABI" >&2; exit 2 ;;
  esac
else
  print_command timeout --kill-after=2s 10s adb -s "$DEVICE" get-state
  DEVICE_ANDROID_ABI=x86_64
  DEVICE_FLUTTER_TARGET=android-x64
fi
capture_network_state
if [[ "$DRY_RUN" -eq 0 ]]; then
  DEVICE_MUTATION_STARTED=1
fi

# Interrupted Flutter integration runs can leave device-scoped VM-service port
# forwards behind. Reusing one connects the runner to a dead socket and fails
# before tests load with "Connection closed before full header was received".
# Clear only this device's forwards before creating the suite's fresh tunnel.
if [[ "$DRY_RUN" -eq 1 ]]; then
  print_command adb -s "$DEVICE" forward --remove-all
else
  adb -s "$DEVICE" forward --remove-all
fi
run_gate "clear stale monkey input" stop_device_monkey
adb_gate "close stale system dialogs" shell am broadcast \
  -a android.intent.action.CLOSE_SYSTEM_DIALOGS

integration_files=(
  integration_test/flows/user_flows_test.dart
  integration_test/flows/critical_journey_test.dart
  "integration_test/rendering/render_validation_test.dart"
  "integration_test/rendering/shader_family_validation_test.dart"
  "integration_test/performance/perf_smoke_test.dart"
  integration_test/accessibility/semantics_audit_test.dart
)
# One invocation produces one instrumented build. Running each file separately
# recompiles the full shader catalog each time and can exceed bounded CI/agent
# cgroups even though every individual test is healthy.
run_foreground_guarded_gate "combined device integration suite" \
  "$FLUTTER_BIN" test --concurrency=1 "${integration_files[@]}" -d "$DEVICE"

# Exercise the production runtime-thumbnail path separately: normal integration
# runs deliberately use lightweight test surfaces, while this gate needs real
# GPU rendering and readback after a rapid catalog scroll.
run_foreground_guarded_gate "rapid-scroll catalog thumbnail performance" \
  "$FLUTTER_BIN" test \
    --dart-define=FORCE_RUNTIME_CATALOG_THUMBNAILS=true \
    --dart-define=FORCE_GPU_RENDER=true \
    integration_test/performance/catalog_thumbnail_performance_test.dart \
    -d "$DEVICE"

# On this explicitly disposable device only, Flutter's integration-test runner
# uses a debug-signed instrumented package (and may itself uninstall an app).
# Replace it with a production-mode build matching the connected device before
# exercising deep links, process death, trim-memory, and the long-running soak.
run_gate "build production-mode device artifact" \
  "$FLUTTER_BIN" build apk --release --target-platform "$DEVICE_FLUTTER_TARGET" \
    --android-project-arg "release-abi=$DEVICE_ANDROID_ABI" \
    --build-name="$BUILD_NAME" --build-number="$BUILD_NUMBER"
install_production_app

# Exercise Android's strongest trim callback before another launch. This is not
# a substitute for the host lifecycle tests; it proves the release process can
# survive an actual platform memory-pressure signal.
SESSION_URI='https://fractal.trebuchetdynamics.com/view?type=julia'
if [[ "$DRY_RUN" -eq 1 ]]; then
  printf '+ test deep link: %s\n' "$SESSION_URI"
fi
adb_gate "prepare durable viewer session" shell am start -W \
  -a android.intent.action.VIEW -d "$SESSION_URI" "$PACKAGE"
run_gate "wait for durable session write" sleep 3
adb_gate "critical memory pressure" shell am send-trim-memory "$PACKAGE" RUNNING_CRITICAL
adb_gate "process death" shell am force-stop "$PACKAGE"
adb_gate "process restoration launch" shell am start -W -n "$COMPONENT"
adb_gate "close system dialogs after restoration" shell am broadcast \
  -a android.intent.action.CLOSE_SYSTEM_DIALOGS
run_gate "wait for restored viewer" sleep 3
if [[ "$DRY_RUN" -eq 1 ]]; then
  print_command adb -s "$DEVICE" exec-out screencap -p
  print_command adb -s "$DEVICE" exec-out uiautomator dump /dev/tty
  printf '+ assert foreground package is Fractal Forge\n'
  printf '+ assert restored UI contains the Julia canvas when semantics capture is available\n'
else
  adb -s "$DEVICE" exec-out screencap -p \
    >"$LOG_DIR/process-restoration.png"
  resumed_activity="$(adb -s "$DEVICE" shell dumpsys activity activities | \
    grep -m1 'ResumedActivity:' || true)"
  printf '%s\n' "$resumed_activity" >"$LOG_DIR/process-restoration-activity.txt"
  if [[ "$resumed_activity" != *"$PACKAGE/.MainActivity"* ]]; then
    echo 'Process-death restoration did not return Fractal Forge to the foreground.' >&2
    exit 1
  fi

  # Some Samsung builds kill uiautomator with exit 137 while serializing
  # Flutter's large catalog semantics tree. Preserve the screenshot and
  # foreground-activity proof in that case instead of misreporting an app
  # restoration failure. When semantics are available, keep the stronger
  # route-and-canvas assertion.
  ui_dump="$LOG_DIR/process-restoration-ui.xml"
  if adb -s "$DEVICE" exec-out uiautomator dump /dev/tty \
      >"$ui_dump" 2>"$LOG_DIR/process-restoration-uiautomator.log" && \
      grep -q '<hierarchy' "$ui_dump"; then
    if ! python3 "$PROJECT_ROOT/scripts/verify-restored-viewer.py" "$ui_dump"; then
      echo 'Process-death restoration did not return to the Julia viewer.' >&2
      exit 1
    fi
  else
    printf 'uiautomator unavailable or invalid; screenshot and foreground activity retained for review.\n' \
      | tee -a "$LOG_DIR/gate.log"
  fi
fi

if [[ -f integration_test/flows/lifecycle_restoration_test.dart || "$DRY_RUN" -eq 1 ]]; then
  run_foreground_guarded_gate "lifecycle restoration" \
    "$FLUTTER_BIN" test integration_test/flows/lifecycle_restoration_test.dart -d "$DEVICE"
fi

# The production manifest has no Internet permission. Explicitly disable
# device networking and rerun the reliability flow to keep that promise true.
adb_gate "offline: wifi off" shell svc wifi disable
adb_gate "offline: mobile data off" shell svc data disable
run_foreground_guarded_gate "offline critical journey" \
  "$FLUTTER_BIN" test --dart-define=FORCE_GPU_RENDER=true \
    integration_test/flows/critical_journey_test.dart -d "$DEVICE"
restore_network

# The lifecycle and offline integration runners remove their instrumented app.
# Reinstall the production-mode artifact so the soak measures release behavior.
install_production_app
adb_gate "launch production app for soak" shell am start -W -n "$COMPONENT"

# Constrained random interaction catches lifecycle, route, and renderer leaks.
run_guarded_device_soak

adb_gate "memory evidence" shell dumpsys meminfo "$PACKAGE"
adb_gate "frame evidence" shell dumpsys gfxinfo "$PACKAGE"
adb_gate "battery evidence" shell dumpsys battery
adb_gate "thermal evidence" shell dumpsys thermalservice
adb_gate "crash evidence" logcat -d -b crash -T "$SOAK_LOGCAT_START"

if [[ "$DRY_RUN" -eq 0 ]]; then
  git diff --check | tee -a "$LOG_DIR/gate.log"
  printf 'Pre-release gate completed successfully. Evidence: %s\n' "$LOG_DIR"
else
  print_command git diff --check
fi
