# Third-party notices and credits

Flutter Fractal Forge is licensed under the Apache License 2.0 (see
[LICENSE](LICENSE) and [NOTICE](NOTICE)). This file records material in this
repository that comes from other people, and the people whose methods and ideas
we used.

The rule for adding a row, the allowed licences and the steps for Shadertoy
shaders are in
[docs/engineering/third-party-content.md](docs/engineering/third-party-content.md).
`test/docs/third_party_notices_test.dart` checks this file.

Software packages from `pubspec.yaml` and the Rust crates are not listed here.
Their licences travel with the packages.

This registry is not complete yet. It holds the entries that were checked
against the files on 2026-12-01. An audit of the whole repository is a separate
task.

## Registry

Each row has these fields, in this order:
id | files | work | author | source | licence | use.
Several files in one row are separated by `<br>`.

<!-- registry:start -->
| Id | Files | Work | Author | Source | Licence | Use |
| --- | --- | --- | --- | --- | --- | --- |
| flutter-ink-sparkle | shaders/runtime/ink_sparkle.frag | Ink sparkle fragment shader from the Flutter framework | The Flutter Authors | https://github.com/flutter/flutter | BSD-3-Clause, https://github.com/flutter/flutter/blob/master/LICENSE | verbatim |
| iq-cosine-palette | shaders/shared/color.glsl<br>shaders/lyapunov_and_stability/lyapunov_gpu.frag | Cosine colour palette formula `a + b * cos(2π(c t + d))` | Inigo Quilez | https://iquilezles.org/articles/palettes/ | not applicable (formula; no code copied) | technique |
| iq-bas-relief | shaders/legacy/escape_time/mandel_step_smooth.frag | Bas-relief (normal-map) shading of escape-time fractals | Inigo Quilez; "MV2" as named in the shader comment | unknown (the shader comment names the technique and gives no link) | not applicable (technique; no code copied) | technique |
| sprott-magnet | shaders/escape_time_family/newton_and_orthogonal/magnet_maps/magnet1_gpu.frag | Magnet family of rational maps, as cited in the shader comment ("Sprott 2003") | J. C. Sprott | unknown (the shader comment gives author and year only) | not applicable (mathematics) | reference |
| mrange-glowmarcher | shaders/3d_and_hypercomplex/raymarched_volumes/luminous_fold_lattice_gpu.frag | Shadertoy shader `scySRd` (a "glowmarcher"); visual idea only, the source was never read | mrange | https://www.shadertoy.com/view/scySRd | not applicable (no material copied; see research/shadertoy-scySRd-glowmarcher/report.md) | inspiration |
<!-- registry:end -->
