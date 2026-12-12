<p align="center">
  <img src="assets/icon/ic_launcher_512.png" width="88" height="88" alt="Fractal Forge app icon">
</p>

<h1 align="center">Fractal Forge</h1>

<p align="center">
  <strong>An open-source fractal explorer with 1106 production fractals, rendered live on the GPU.</strong><br>
  Escape-time sets, root-finding basins, attractors, tilings, cellular systems and ray-marched 3D forms.<br>
  Built with Flutter and GLSL. No ads, no tracking, no account.
</p>

<p align="center">
  <a href="https://fractal.trebuchetdynamics.com"><b>Open the web preview</b></a> ·
  <a href="https://play.google.com/store/apps/details?id=com.trebuchetdynamics.fractal.forge&amp;referrer=utm_source%3Dgithub%26utm_medium%3Dreadme%26utm_campaign%3Dget-it-on-play"><b>Get it on Google Play</b></a> ·
  <a href="#run-it-locally"><b>Build from source</b></a>
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-Apache_2.0-blue" alt="License: Apache 2.0"></a>
  <a href="https://github.com/TrebuchetDynamics/fractal-forge/releases/latest"><img src="https://img.shields.io/github/v/release/TrebuchetDynamics/fractal-forge?label=release" alt="Latest GitHub release"></a>
</p>

<p align="center">
  <img src="assets/readme/showcase.webp" width="100%" alt="Four Android screenshots of Fractal Forge: a Mandelbrot set with a red and lavender palette, a purple and gold Julia set, a bronze 3D Mandelbulb, and the catalog with searchable fractal cards">
</p>
<p align="center"><sub>Android captures from 6 November 2026 (Mandelbrot, Julia, Mandelbulb, catalog). They show one device. They are not cross-platform parity evidence. <a href="docs/store_listing/screenshot_captures.json">Capture provenance</a>.</sub></p>

## Try it

| Where | How to start | What to expect |
| --- | --- | --- |
| **Browser** | [fractal.trebuchetdynamics.com](https://fractal.trebuchetdynamics.com) | Fastest start. Needs WebGL 2.0. A preview, not the full app. |
| **Android** | [Google Play](https://play.google.com/store/apps/details?id=com.trebuchetdynamics.fractal.forge&referrer=utm_source%3Dgithub%26utm_medium%3Dreadme%26utm_campaign%3Dget-it-on-play) | The primary mobile experience, with export, sharing and wallpaper. |
| **Android APK** | [GitHub Releases](https://github.com/TrebuchetDynamics/fractal-forge/releases/latest) | Developer-signed reference APKs. F-Droid acceptance is pending. |
| **Desktop, iOS** | [Build from source](#run-it-locally) | Linux, macOS and Windows development targets. iOS needs Apple signing. |

> [!NOTE]
> **The web preview is not full app parity.** Export, sharing, CPU precision, deep zoom and hardware GPU behavior are not fully qualified on the web. See the [backend matrix](docs/engineering/rendering/renderer_backend_matrix.md).

### Browser preview

Your first minute in any version:

1. **Browse.** Pick a catalog card to open its viewer.
2. **Adjust.** Drag to pan in 2D or rotate in 3D. Pinch or scroll to zoom. Open the parameter controls to change iterations, palette, a preset or formula-specific settings.
3. **Inspect.** Read the current rule or formula and any "unverified" or "inspired" label. A colorful preview is not mathematical certification.

On Android or a desktop build, you also get the fullest export, sharing, wallpaper and precision behavior. Availability still depends on the module and platform.

## What makes it useful

- **Many kinds of mathematics.** Escape-time formulas, root-finding basins, attractors, IFS, cellular systems, tilings and ray-marched 3D forms, in one catalog.
- **Shape a view.** Pan, zoom, presets, 64 color schemes and family-specific parameters. Some modules add a deeper GPU preview or a CPU precision path.
- **Keep a result.** Image export, sharing and wallpaper on supported installable targets. These tools do not satisfy the [cross-platform release gate](#platform-support).

<p align="center">
  <img src="assets/readme/shape-and-keep.webp" width="80%" alt="Three Android screenshots of the viewer's bottom sheets: the Color Scheme picker with palettes such as Fire, Ocean and Magma Core; the Export sheet with Save image, Save and share, and Wallpaper; and the Camera looper with A and B keyframes and a duration slider">
</p>
<p align="center"><sub>Color schemes, export and the camera looper, from the same 6 November 2026 Android captures.</sub></p>

<details>
<summary><b>Experimental and specialist tools</b></summary>

<br>

- **Dual Mandelbrot/Julia view.** Long-press to set the Julia seed.
- **Fourier View** (finite image-spectrum analysis) and **Fractal Uncertainty Lab** (finite-mask experiments). Neither tool plays audio or proves a continuous theorem. Fourier Music was removed. The silent camera looper is a separate animation tool. See the [Fourier guide and historical music scope](docs/research/fractal-uncertainty-and-fourier-mode.md).
- **GaussianMoatMap.** The `gaussian_prime_lattice` viewer supports bounded prime walking. The [Gaussian status](PRD.md#gaussian-moat-walking-visualization) separates integration, test source, dated Linux/Chromium execution and unverified release inclusion. Code on main is not proof that the Play build includes it.
- **Number Walls.** Six sequence variants of one finite-field determinant visualization. Choose a prime quick pick, or enter decimal digits and tap **Apply**. Invalid or unverified edits, imports and restored sessions keep the previous completed field and settings. **Cancel** stops a pending check. **Continue checking** raises its trial-division budget. Large primes may not finish quickly. Tap a cell, or focus the plot and use the arrow keys, to read its exact row, column, modulus and residue. Integer computation stays in Dart. GPU mode samples the completed field, CPU mode uses Canvas, and Auto can fall back to Canvas. Self-similarity depends on the sequence and modulus. Cross-platform images, export and installed-device qualification are separate gates in the [Number Walls contract](docs/engineering/spec.md#number-walls-and-modular-windows).

</details>

## Explore the catalog

| Family | Examples |
| --- | --- |
| Escape-time | Mandelbrot, Julia, Burning Ship, Tricorn, Nova, Phoenix, Lyapunov |
| Root finding | Newton, Halley, Householder, Schroeder, Traub–Ostrowski |
| Attractors | Clifford, Peter de Jong, Lorenz, Rössler, Aizawa, Sprott |
| IFS and geometry | Sierpiński, Koch, Barnsley Fern, Hilbert, circle inversion |
| Cellular and number systems | Wolfram rules, Life-like families, Langton systems, Wireworld, Farey and Ulam views |
| Fractalish motion | Arachnid lattices, radial sigils, recursive arcana frames, aurora tides, keyframed metamorphosis |
| 3D and hypercomplex | Mandelbulb, Mandelbox, pseudo-Kleinian, quaternion Julia, KIFS, recursive surfaces |

The count includes only stable, renderable identities. Palettes, camera angles, presets and thumbnails do not count as separate fractals. The [system specification](docs/engineering/spec.md) has the specialist contracts.

## Controls

| Gesture | 2D fractals | 3D fractals |
| --- | --- | --- |
| Drag | Pan | Rotate |
| Pinch / scroll | Zoom | Zoom |
| Double tap | 2× zoom anchored to tap | 2× zoom anchored to tap |
| Long press | Set the Julia seed in the dual viewer | Not used |

Common controls include iterations, bailout, power, color scheme, Julia seed, orbit traps, rendering technique and family-specific coefficients. Hold **Edit** to open Controls directly. On phones, choose one selected parameter to adjust and keep more of the canvas visible.

**Animation.** **Play** runs the camera looper. Hold **Play** to build or edit its path. A loop needs at least two points. Playback stops when the app goes to the background or you leave the viewer. Reduced motion disables live shader-time animation. The former eight-second parameter-breathing loop is no longer available. See the [viewer behavior](lib/features/viewer/fractal_viewer_screen.dart), [looper controller](lib/features/looper/looper_controller.dart) and [change notes](docs/engineering/release/PLAY_1.1.121.md#what-changed-since-the-published-11120).

To sweep **Quaternion Julia 3D**, set **4D Slice** to the start value, then hold **Play** and set **A** from the current view. Change only **4D Slice**, hold **Play** again, and set **B**. Choose a long duration (up to 15 seconds), then select **Preview** to watch the cut change slowly and return to A.

## Privacy, accessibility and security

**No ads, tracking, account requirement or data collection.** The production app has no remote analytics or remote crash-reporting SDK. Settings, presets, history and exports can stay on the device. Diagnostics are shared only by explicit user action. Read the [privacy policy](https://fractal.trebuchetdynamics.com/privacy-policy) and its [repository source](web/privacy-policy.html) for storage, permissions and sharing details.

Accessibility options include **high contrast, reduced motion, screen-reader labels and configurable touch targets**. Report security concerns through the [security policy](SECURITY.md).

## How it renders

Exploration, history and output tools share the selected module's view state. A preview alone does not prove that an exported image matches that state.

| Path | Intended use |
| --- | --- |
| Realtime GPU | Interactive pan, zoom and parameter changes |
| Extended GPU preview | Deeper double-float or perturbation-backed preview for supported modules |
| CPU Precision | Slower refinement for modules with a native CPU formula |

Precision depends on the module's capabilities. A synthetic fallback is **not** CPU Precision. See the [renderer policy](docs/engineering/spec.md#rendering-interface) and [backend matrix](docs/engineering/rendering/renderer_backend_matrix.md) for supported paths and dated evidence.

**Architecture.** The Flutter app shell uses Provider services. `CatalogRepository` and `ModuleRegistry` supply each `FractalModule`. The viewer uses shared controller state for rendering, controls, presets, history and output tools. The registry combines declarative configs, shared catalogs, custom builders and debug-only diagnostics.

## Run it locally

### Prerequisites

- Flutter SDK matching the [repository toolchain pin](fdroid/flutter.version) ([installation guide](https://docs.flutter.dev/get-started/install))
- The Dart SDK bundled with that Flutter SDK. Do not upgrade Dart separately.
- A GPU or emulator with shader support: WebGL 2.0 for browsers, or compatible GPU drivers for installable targets

For provisioned offline work, use the [common offline setup](AGENTS.md#common-offline-integration-gate). It selects the existing pinned SDK and package cache for the process. It does not install tools or change a shared SDK.

```bash
git clone https://github.com/TrebuchetDynamics/fractal-forge.git
cd fractal-forge
flutter pub get
flutter run -d chrome    # fastest preview; some app features are unavailable
```

To try the threaded Rust bridge in a browser, [build and serve the Web bundle with its isolation headers](CONTRIBUTING.md#building-the-web-bridge).

For the fuller app feature set, choose an installable target:

```bash
flutter devices
flutter run -d linux     # or android, macos, windows, ios
```

When the catalog opens, follow [your first minute](#browser-preview). Use Android or a desktop target to diagnose platform-specific shaders, export, sharing, wallpaper or precision behavior. For directory structure, release builds and shader contributions, read the [contributor guide](CONTRIBUTING.md).

### Testing

The [common offline gate](docs/engineering/test-plan.md#common-offline-gate) starts with checkout-local `flutter pub get --offline --enforce-lockfile`. It includes Rust, analyzer, Flutter, Python and Bats checks. These focused commands are **not** the complete gate, and device and browser journeys are separate:

```bash
flutter analyze
flutter test
flutter test integration_test/   # requires a device or emulator
```

See the [test conventions and focused lanes](test/README.md) and the [Linux catalog audit guide](docs/engineering/performance/LINUX_FRACTAL_AUDIT.md) for real-renderer screenshots, frame timings, headless runs and retained GitLab artifacts. GitLab execution remains [deferred by owner policy](PRD.md#active-release-contract).

## Platform support

| Platform | Status | Boundary |
| --- | --- | --- |
| Android | Primary mobile target | Maintained Google Play build path |
| Web | Preview | JavaScript/WebGL 2.0; not full app parity |
| Linux, macOS, Windows | Development targets | Shader behavior depends on GPU and drivers |
| iOS | Build target | Requires Apple signing and Metal-backed Flutter rendering |

> [!IMPORTANT]
> **Accepted next-release gate, not yet qualified as a complete cross-platform journey.** Browse → customize → understand → PNG export must pass on Android, web and Linux. The PNG must match the edited view and selected settings, with no crash and no silent placeholder substitution. Existing IDs, favorites and saved presets must stay intact. Unverified or inspired entries can stay if they are clearly qualified. See the [accepted release contract](PRD.md#active-release-contract) and [verification plan](docs/engineering/test-plan.md#accepted-cross-platform-release-journey). Neither the screenshots nor this table claim current parity.

## Current development priority

Improve existing quality before expanding the catalog. See [the owner decision](PRD.md#quality-first-planning-priority).

- **Order of work.** Compact viewer navigation first. Then a diverse pilot with attractive defaults, useful controls and matching PNG export.
- **Integrated on main.** The phone-overlay work from [#30](https://github.com/TrebuchetDynamics/fractal-forge/issues/30) and its children [#31](https://github.com/TrebuchetDynamics/fractal-forge/issues/31), [#32](https://github.com/TrebuchetDynamics/fractal-forge/issues/32), [#33](https://github.com/TrebuchetDynamics/fractal-forge/issues/33) and [#34](https://github.com/TrebuchetDynamics/fractal-forge/issues/34): hold Edit to open Controls directly, and on phones adjust one selected parameter with more canvas visible. Short-landscape history and overlay hit areas are also updated. See the [tool bindings](lib/features/viewer/chrome/viewer_tools.dart), [parameter HUD](lib/features/viewer/chrome/fractal_controls_hud.dart) and [history sheet](lib/features/history/history_sheet.dart). Gaussian map and walk code is also on main.
- **Not yet evidence.** Source integration and local checks are not release-inclusion, device or full platform qualification.
- **Proposed only.** The OpenAI-math shortlist is **proposed, not implemented**.

Track work in [GitHub Issues](https://github.com/TrebuchetDynamics/fractal-forge/issues) and deliver it through Orbi. The [work queue and history guide](docs/README.md#queues-and-history) distinguishes current work from [historical task records](tasks/items/); the [verification plan](docs/engineering/test-plan.md) describes the checks.

## Project references

<details>
<summary><b>Product, engineering and planning documents</b></summary>

<br>

- [Current product contract](PRD.md)
- [Documentation index, work queue and history](docs/README.md#queues-and-history)
- [GitHub issues / Orbi delivery](https://github.com/TrebuchetDynamics/fractal-forge/issues)
- [Renderer backend matrix](docs/engineering/rendering/renderer_backend_matrix.md)
- [Performance engineering docs](docs/engineering/performance/README.md)
- [Shader optimization notes](docs/engineering/performance/SHADER_OPTIMIZATIONS.md)
- [Formula coverage limitation](docs/engineering/rendering/formula_coverage_limitation.md)
- Historical [task items](tasks/items/) and [goals](tasks/goals/)
- [Historical task archive](todo.archive.md) — not current eligibility
- [Historical readiness snapshot](docs/planning/PRD.md) and [pipeline state — 2026-04-12](docs/planning/PIPELINE_STATE.md)
- [System specification](docs/engineering/spec.md)
- [Verification plan](docs/engineering/test-plan.md)
- [Local operations runbook](docs/engineering/runbook.md)
- [Fibonacci prime-degree Julia](research/fibonacci-prime-degree-julia.md) — native fixed-c diagonal slice with prime-degree escape bands, finite-budget/numeric legend, CPU RGB rendering and frozen PNG export; CPU transparency is explicitly unavailable. [Local checks and remaining target qualification](docs/engineering/test-plan.md#fibonacci-prime-degree-julia-verification).
- [Launch ladder](docs/planning/LAUNCH_LADDER.md)
- [Contributing guide](CONTRIBUTING.md)
- [Security policy](SECURITY.md)
- [Changelog](CHANGELOG.md)

</details>

## Contributing

Contributions are welcome: thumbnail quality, presets, shader correctness, web-preview QA, accessibility, tests and documentation. Read [CONTRIBUTING.md](CONTRIBUTING.md) before you open a pull request.

## License

Apache License 2.0. See [LICENSE](LICENSE).

## Acknowledgments

Built with [Flutter](https://flutter.dev). Shader and fractal techniques are informed by the wider mathematical visualization community, including the educational work of [Inigo Quilez](https://iquilezles.org/).
