#!/usr/bin/env bash
# Capture the Play listing's Mandelbrot scene using the Linux app renderer.
set -euo pipefail

if [[ $# != 1 ]]; then
    echo "Usage: $0 NEW_OUTPUT_DIRECTORY" >&2
    exit 2
fi
if [[ -e "$1" || -L "$1" ]]; then
    echo "Output already exists: $1. Choose a new directory to avoid mixing frames." >&2
    exit 2
fi

for tool in flutter xvfb-run xauth dbus-run-session ffmpeg ffprobe; do
    command -v "$tool" >/dev/null || { echo "Missing required tool: $tool" >&2; exit 2; }
done
mkdir -p -- "$(dirname -- "$1")"
mkdir -- "$1"
out=$(cd -- "$1" && pwd -P)
mkdir "$out/frames"
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."

timeout 120 flutter pub get --offline --enforce-lockfile
timeout 900 flutter build linux --no-pub --profile \
    --target=integration_test/screenshots/play_promo.dart

# Private display and D-Bus session keep capture away from running app windows.
FRACTAL_FORGE_WINDOW_WIDTH=1920 FRACTAL_FORGE_WINDOW_HEIGHT=1080 \
    FRACTAL_FORGE_FULLSCREEN=0 GDK_BACKEND=x11 GDK_SCALE=1 LIBGL_ALWAYS_SOFTWARE=1 \
    timeout 1800 xvfb-run -a -s '-screen 0 2048x1200x24' dbus-run-session -- \
    build/linux/x64/profile/bundle/flutter_fractals "$out/frames"

timeout 300 ffmpeg -hide_banner -loglevel warning -nostdin \
    -framerate 30 -start_number 0 -i "$out/frames/%04d.png" \
    -vf 'scale=out_color_matrix=bt709,setsar=1' -an -c:v libx264 \
    -pix_fmt yuv420p -preset slow -crf 18 -maxrate 3M -bufsize 5M \
    -colorspace bt709 -color_primaries bt709 -color_trc iec61966-2-1 \
    -movflags +faststart "$out/play-promo.mp4"
timeout 30 ffprobe -v error -show_streams -show_format "$out/play-promo.mp4" \
    > "$out/ffprobe.txt"
(cd "$out" && sha256sum play-promo.mp4 frames/0000.png)
