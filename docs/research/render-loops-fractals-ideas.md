# "The render" script: ideas for Fractal Forge

Dated study, 2026-12-11. This is a proposal, not a product promise. All nine
ideas now have a GitHub issue (Orbi's execution queue); each issue, not this
note, holds the scope and acceptance criteria. #582 and #583 begin with a
design or measurement step that may end the work early.

## Source

- An unattributed narrated video script, pasted by the owner on 2026-12-11.
  Author, licence and publication are unknown.
- Theme: perception as a "render" built by the brain; loops (strange loops,
  circles, Fourier series); fractals (Mandelbrot zoom and its mini copies,
  the Koch snowflake, coastlines); the fourth dimension (Flatland, the
  tesseract, the block universe); cyclic cosmology (Penrose's aeons, the
  ouroboros).
- **Use is idea only.** Do not copy the script's text into the app, captions,
  store listing or tours. Whoever builds one of these ideas adds a
  `THIRD_PARTY_NOTICES.md` row (use: inspiration, author: unknown) in the
  same change, as
  [the third-party content rule](../engineering/third-party-content.md)
  requires.

## What the app already covers

Checked against main at `c90faae6`.

| Script moment | In the app |
| --- | --- |
| Square a number, add a constant, repeat | Mandelbrot, Julia and the escape-time family |
| Zooming deeper and deeper | Auto-explore (zoom cap 1e12, `FractalViewInputBounds.maxZoom`), the perturbation module, continuous tours (#347, #350) |
| Koch snowflake: infinite perimeter, finite area | About ten Koch modules (`koch_snowflake`, `f0223_koch_curve`, IFS variants) |
| Four-dimensional objects | Quaternion Julia (2D and 3D), dual quaternion, `multijulia4` |
| Circles make waves (Fourier) | Fourier View analyses image spectra; it has no epicycles |

Gap found while checking: the viewer has no zoom readout.
`FractalNavigationDock` (`lib/features/viewer/chrome/fractal_navigation_dock.dart`)
has a `zoomLabel`, but nothing in `lib/` builds it.

## Ideas, best value for effort first

### 1. Zoom depth readout with a size comparison — [#541](https://github.com/TrebuchetDynamics/fractal-forge/issues/541)

Show the zoom as a power of ten, and optionally as a plain-language size
comparison ("if the starting view were 1 metre wide, this view would be about
the width of a molecule"). Cheap, testable from zoom in to text out, and it
gives screen readers something meaningful to announce. No depth records or
rewards.

### 2. Auto-explore dive to a real mini copy — [#542](https://github.com/TrebuchetDynamics/fractal-forge/issues/542)

The script's high point is finding the whole shape again inside its own
border. Find a minibrot nucleus by its period (atom-domain period finder,
then Newton's method on f_c^p(0) = 0), estimate its size, and dive until it
fills the frame. The mathematics goes in Rust (ADR 0005). The target is a
real structure, so it fits the calm-zone policy (#347–#351).

### 3. Seamless zoom loop export — [#543](https://github.com/TrebuchetDynamics/fractal-forge/issues/543)

A looper mode whose last frame joins its first: zoom from a view into a
self-similar copy and crossfade back to the start. The script ends where it
began, like an ouroboros; this turns that idea into an exportable MP4 or GIF.
It reuses the looper's A/B keyframes and the existing video export, and
supports #399 (promo video).

### 4. Epicycles module — [#579](https://github.com/TrebuchetDynamics/fractal-forge/issues/579)

Circles turning on circles draw a curve: show a point on a circle tracing a
sine wave, then a discrete Fourier transform of a closed path drawn by the user
or taken from a catalog curve (Koch, Hilbert), drawn with epicycles. A small
2D Canvas module. Measurable: reconstruction error against the input path
falls as terms are added. It is separate from Fourier View, which analyses
image spectra.

### 5. 4D slicing slider and a tesseract — [#580](https://github.com/TrebuchetDynamics/fractal-forge/issues/580)

Flatland's lesson: you see only slices of a higher-dimensional object. First
check whether the quaternion Julia modules expose the fourth-coordinate slice
as a parameter; if they do, give it a clear name and a slow sweep in the
looper. A tesseract (and hypersphere slice) module with rotation in the xw,
yw and zw planes would be new. Measurable: vertex, edge and face counts (16,
32, 24) and that projected edge lengths match the rotation matrix.

### 6. Coastline and fractal dimension tool — [#581](https://github.com/TrebuchetDynamics/fractal-forge/issues/581)

Overlay a ruler on Koch-type modules: as the ruler shrinks, the measured
length grows. Estimate dimension by box counting on the rendered mask and
show it next to the known value (Koch curve: log 4 / log 3 ≈ 1.2619). It is
numerical, testable, and fits the app's honest "unverified" labels. A finite
box-counting estimate on pixels must be labelled as an estimate.

### 7. "Strange loop" feedback module — [#582](https://github.com/TrebuchetDynamics/fractal-forge/issues/582)

Video feedback, like pointing a camera at its own screen: each frame is the
previous frame, rotated, scaled and tinted, plus a small seed. Striking, but
the renderer would have to keep the previous frame (a ping-pong framebuffer),
which today's stateless shader modules do not do. An architectural change, so
it comes last. It also needs a reduced-motion and flashing-content check
before release. See [ADR 0008](../adr/0008-keep-feedback-history-in-the-viewer.md)
for the module-local raster and flash bound.

### 8. Sharpen where the user is looking first — [#583](https://github.com/TrebuchetDynamics/fractal-forge/issues/583)

Like foveated rendering: during pan and pinch gestures, render full
resolution near the touch point and lower resolution elsewhere, then refine
the whole frame when the gesture ends. Measurable with frame-time numbers
before and after on the same device and view, and the final settled frame
must be pixel-identical to today's.

### 9. Cyclic palettes — [#584](https://github.com/TrebuchetDynamics/fractal-forge/issues/584)

The script's colour wheel joins the two ends of the spectrum. Smooth
escape-time colouring wraps palettes around, so a palette whose two ends do
not match shows seams. Audit the 64 schemes: compute the colour difference
(ΔE) between each palette's first and last stops, mark which ones are cyclic,
and either fix the seam or stop wrapping the non-cyclic ones.

## Facts checked for any in-app text

Safe to state, with a citation:

- The Mandelbrot set is connected (Douady and Hubbard, 1982).
- Its boundary has Hausdorff dimension 2 (Shishikura, 1998).
- The Koch snowflake has infinite perimeter and encloses 8/5 of its starting
  triangle's area.
- Coastline length depends on ruler length (Mandelbrot, *Science*, 1967).
- A tesseract has 16 vertices, 32 edges, 24 square faces and 8 cubic cells.

Leave out of app text: the cosmology (the DESI hints that dark energy may be
weakening, the 33-billion-year lifespan model, Penrose's conformal cyclic
cosmology). They are hypotheses or unconfirmed, and the app does not need
them.

## Policy fit

- Calm-zone engagement policy (2026-12-04, #347–#351): no rewards, streaks,
  counters or fake discovery effects. Ideas 1–3 are opt-in or quiet.
- Accessibility: every new readout and control needs a semantics label and
  English and Spanish strings. Ideas 3 and 7 must respect reduced motion.
