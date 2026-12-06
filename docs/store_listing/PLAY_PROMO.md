# Play promo: Mandelbrot deep zoom

[Download the silent MP4](play-promo.mp4) · [Owner upload checklist](PLAY_UPLOAD_CHECKLIST.md#listing-only-assets)

![A black Mandelbrot silhouette surrounded by a cyan fringe on a pink field.](play-promo-first-frame.png)

**Scene description (0:00–0:24, one continuous shot):** A black, heart-shaped
Mandelbrot silhouette and its round satellites sit against a pink field. The
camera dives into the narrow gap between the main shape and the largest round
satellite. Cyan, violet and yellow fringes resolve into curls and smaller
repeating shapes as the outer silhouette moves off-screen. The shot ends with
bright repeating spirals filling the screen. There is no text or sound.

## Provenance

- App revision: `855059da3fbbc716302d84474d8b1c659aea3d8d`. The capture-only
  [Linux driver](../../integration_test/screenshots/play_promo.dart) uses the
  production `FractalRenderer` and `ExportService.capturePng` at native size.
- Module `mandelbrot`, shader `shaders/legacy/escape_time/mandel_step_smooth.frag`;
  based on preset `mandelbrot-spiral` (Deep Spiral). Centre/pan held at
  `(-0.743643887037158, 0.131825904205330)`, rotation `(0, 0, 0)`. Zoom grows
  geometrically from `0.44` to `2500` over 720 captured frames inclusive.
- `iterations=500` (base; the app scales the uniform from 500 to 1095, but
  the shader caps it at 500), `bailout=4`, `colorScheme=2` (built-in cosine
  palette), opaque background, shader time held at `0`.
  The app's cosine palette technique is credited in
  [Third-party notices](../../THIRD_PARTY_NOTICES.md) as `iq-cosine-palette`.
- Tools: Flutter 3.47.9 (framework `c197ca5199`, engine `89c39edfdf`), Dart
  3.13.7; Xvfb/Xorg 21.1.12, Mesa 25.2.8 llvmpipe (LLVM 20.1.2), and
  FFmpeg/ffprobe 6.1.1-3ubuntu5 with libx264 0.164.3108, on x86-64 Linux.
  This is software-backed app shader capture, not hardware GPU or device qualification.

| File | SHA-256 |
|---|---|
| `play-promo.mp4` (8,962,022 bytes) | `7d1c0dc0ca266a482368b06a24db44901d4d936ccc6b7d13e63a39f04c913073` |
| `play-promo-first-frame.png` (unmodified app capture) | `d3e79310c6a620e7f47d7f673fd8fe7ec0017d4939c6dc1d422d1994a38bf91e` |

## Regenerate from a clean delivery checkout

On x86-64 Linux, select the pinned Flutter SDK and provisioned caches using the
[common offline setup](../../AGENTS.md#common-offline-integration-gate). Use the
normal Flutter Linux desktop build tools (including GTK development headers),
Xvfb, xauth, `dbus-run-session` and FFmpeg with the `libx264` encoder. Allow a few
GB of temporary disk for the native PNG frames and build.

```bash
out=release-artifacts/play-promo-recapture
scripts/capture-play-promo.sh "$out"
```

Use a new output path each time. If the script reports `Output already exists`,
choose a fresh path; it never appends to a prior capture. If the Linux build or
shader capture fails, resolve the reported tool, viewport or shader error before
retrying in a fresh directory. The script builds the profile driver, captures
`frames/0000.png` through `frames/0719.png`, and saves the effective endpoint
states in `frames/scene.json`. It produces `play-promo.mp4`, saves the `ffprobe`
report and prints SHA-256 digests for both the MP4 and the original first frame.
A clean source export reproduced all 720 source PNGs byte for byte. The
re-encoded MP4 passed the same checks, but its digest differed; the SHA-256
above identifies the committed encode.

To repeat the decoded-frame check on the generated MP4:

```bash
timeout 90 ffmpeg -v error -i "$out/play-promo.mp4" \
    -vf "select='not(mod(n,90))+eq(n,719)',signalstats,metadata=mode=print:file=-" \
    -fps_mode passthrough -f null - > "$out/frame-stats.txt"
```

Samples are frames 0, 90, 180, 270, 360, 450, 540, 630 and 719. A positive
`YHIGH − YLOW` (90th minus 10th percentile of decoded luma, in 8-bit levels)
shows that a sample is neither blank nor a single colour. `YDIF` is the mean
absolute luma difference from the previous selected sample; it must be positive
for every pair (zero for the first frame, which has no predecessor).

`ffprobe` reported one H.264 video stream, 1920×1080, 16:9, 30/1 fps,
720 frames and 24.000 seconds, with no audio stream. All nine samples passed
(`YHIGH − YLOW`: 62–179), and all eight consecutive sample pairs differed
(`YDIF`: 27.0299–69.2492).
