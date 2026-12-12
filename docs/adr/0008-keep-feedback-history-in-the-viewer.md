# Keep Feedback Loop history in its viewer surface

Reviewed in [PR #611](https://github.com/TrebuchetDynamics/fractal-forge/pull/611) before merging [#582](https://github.com/TrebuchetDynamics/fractal-forge/issues/582).

## Decision

Use a reduced-resolution CPU raster painted on Canvas for this one image
compositing effect. Two pre-zeroed 224 × 224 buffers hold linear intensity and
hue. For each destination pixel, inverse rotate/scale/translate into the old
image, sample the nearest pixel, shift its hue and decay its intensity. Outside
the image sample black. Stamp the seed at a fixed location without adding
brightness on overlap, then swap. This is display-local image processing, not a
new fractal-domain engine ([ADR 0005](0005-rust-owns-all-mathematical-domain-logic.md)).
GPU ping-pong would require offscreen texture management on all Flutter
backends; no other module needs or acquires history. No device camera is used.

- Opening the module or applying a preset warms up 48 frames and displays a
  still. Edits affect the next frame. Step does one iteration; Reset stops
  playback and clears both buffers to black until Step or Play. Play is opt-in
  and submits at most one frame at a time, without catch-up. The frame count
  is shown only when paused, so bright digits do not update during playback.
  Reduced motion (system or in-app) permits Step only, with no playback timer
  or ticker.
- Resizing fits the same square in the new viewport (no history to reallocate
  or resample). Pausing, hiding the route or backgrounding stops playback and
  discards a pending playback frame; play can be restarted explicitly. Leaving
  the surface releases its image; history is not part of saved parameters.
- Still export uses the viewer's existing capture boundary, containing the
  opaque canvas only. Freeze stops playback before capture. The image can be
  enlarged by export, but no extra iterations or detail are synthesized.
  There is no animation export for this module.
- At the renderer's 900 px cap, two RGBA8 images alone would cost
  6,480,000 bytes (6.18 MiB). At 224 px the two 6-byte-per-pixel history
  buffers total 602,112 bytes. A staging RGBA frame and old/new display
  images cost 200,704 bytes each, for about 1.15 MiB of explicit frame storage
  at swap, excluding engine upload/codec, palette and compositor overhead.

## Flash bound

The [WCAG 2.3.1 definitions](https://www.w3.org/WAI/WCAG22/Understanding/three-flashes-or-below-threshold.html#dfn-general-flash-and-red-flash-thresholds)
require opposing transitions. Encoded pixels are opaque with linear-light
channels below 0.10, including the background. Thus no pixel can make even
one qualifying luminance transition, regardless of area, edits or tap speed.
The encoded red channel is also limited to 1.5 times the larger of green and
blue: with the sRGB transfer function this keeps the linear red fraction below
0.8, ruling out a necessary condition for a red flash. Nearest-neighbor display
preserves that envelope. The numerical test checks these stronger conditions
on the actual RGBA frames for defaults, every built-in preset, and extremes,
including the start from black. Slider ranges limit motion as well; safety does
not depend on slider bounds, playback timing or averaging over dark pixels.

The [rendered-frame regression](../../test/modules/feedback_loop_test.dart)
checks 120 frames at a nominal 60 fps per configuration. Default, Tunnel and
Bloom each produced **0 general flashes and 0 red flashes** in every one-second
window. Their maximum luminance excursions were bounded by 0.05772, 0.06227 and
0.05772 (threshold: 0.10); their maximum linear red fractions were 0.52253,
0.51343 and 0.52172 (threshold: 0.80), respectively.

## Reviewer capture

The repository's `run-flutter-fractal-forge` skill drove the Linux debug app
with the pinned Flutter SDK and `GDK_BACKEND=x11` under Xvfb. Open Feedback
Loop in Explore: at Frame 48 a teal seed and curved violet trail appear on
black. Tap Reset feedback: the canvas goes black and the status reads Frame 0.
Tap Step: Frame 1 shows one teal dot. Tap Step again: Frame 2 shows the new
seed overlapping its offset copy. Each Step advances the count once without
starting playback.
