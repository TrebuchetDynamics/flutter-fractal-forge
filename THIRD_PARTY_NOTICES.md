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
| iq-cosine-palette | shaders/shared/color.glsl<br>shaders/ifs_and_geometric/curved_chaos_game_gpu.frag<br>shaders/lyapunov_and_stability/lyapunov_gpu.frag | Cosine colour palette formula `a + b * cos(2π(c t + d))` | Inigo Quilez | https://iquilezles.org/articles/palettes/ | not applicable (formula; no code copied) | technique |
| iq-bas-relief | shaders/legacy/escape_time/mandel_step_smooth.frag | Bas-relief (normal-map) shading of escape-time fractals | Inigo Quilez; "MV2" as named in the shader comment | unknown (the shader comment names the technique and gives no link) | not applicable (technique; no code copied) | technique |
| sprott-magnet | shaders/escape_time_family/newton_and_orthogonal/magnet_maps/magnet1_gpu.frag | Magnet family of rational maps, as cited in the shader comment ("Sprott 2003") | J. C. Sprott | unknown (the shader comment gives author and year only) | not applicable (mathematics) | reference |
| mrange-glowmarcher | shaders/3d_and_hypercomplex/raymarched_volumes/luminous_fold_lattice_gpu.frag | Shadertoy shader `scySRd` (a "glowmarcher"); visual idea only, the source was never read | mrange | https://www.shadertoy.com/view/scySRd | not applicable (no material copied; see research/shadertoy-scySRd-glowmarcher/report.md) | inspiration |
| kali-kaliset | shaders/ifs_and_geometric/art_gallery/fractal_art_gallery_gpu.frag | Kaliset map `z <- abs(z)/dot(z,z) - c` | Kali (Pablo Román Andrioli) | unknown (Fractal Forums thread on a very simple formula for fractal patterns; link not verified) | not applicable (formula; no code copied) | technique |
| vogel-phyllotaxis | shaders/ifs_and_geometric/art_gallery/fractal_art_gallery_gpu.frag | A better way to construct the sunflower head, Mathematical Biosciences 44 (1979) | H. Vogel | https://doi.org/10.1016/0025-5564(79)90080-4 | not applicable (mathematics) | reference |
| gielis-superformula | shaders/ifs_and_geometric/art_gallery/fractal_art_gallery_gpu.frag | A generic geometric transformation that unifies a wide range of natural and abstract shapes, American Journal of Botany 90(3) (2003) | Johan Gielis | https://doi.org/10.3732/ajb.90.3.333 | not applicable (mathematics) | reference |
| doyle-spiral | shaders/ifs_and_geometric/art_gallery/fractal_art_gallery_gpu.frag | Doyle spiral circle packings (rendered here as a Doyle-style approximation: exp of a hexagonal disc lattice) | Peter Doyle; H. S. M. Coxeter | unknown (no single canonical source page) | not applicable (mathematics) | reference |
| prouhet-thue-morse | shaders/ifs_and_geometric/art_gallery/fractal_art_gallery_gpu.frag | Prouhet–Thue–Morse sequence and generalized digit-sum parity | E. Prouhet; A. Thue; M. Morse | unknown (classical mathematics, 1851–1921) | not applicable (mathematics) | reference |
| hadamard-gap-theorem | shaders/ifs_and_geometric/art_gallery/fractal_art_gallery_gpu.frag | Hadamard gap theorem: lacunary power series have a natural boundary | Jacques Hadamard | unknown (classical mathematics, 1892) | not applicable (mathematics) | reference |
| pappus-chain | shaders/ifs_and_geometric/art_gallery/fractal_art_gallery_gpu.frag | Pappus chain in the arbelos (centre and radius formulas) | Pappus of Alexandria | unknown (classical mathematics, Collection, c. 320 AD) | not applicable (mathematics) | reference |
| escher-print-gallery-droste | shaders/ifs_and_geometric/art_gallery/fractal_art_gallery_gpu.frag | Print Gallery (1956) and The mathematical structure of Escher's Print Gallery, Notices of the AMS 50(4) (2003); visual idea and the log-map construction only, no image used | M. C. Escher; B. de Smit and H. W. Lenstra Jr. | https://www.ams.org/notices/200304/fea-escher.pdf | not applicable (no material copied) | inspiration |
| mondrian-composition | shaders/ifs_and_geometric/art_gallery/fractal_art_gallery_gpu.frag | Grid compositions of Piet Mondrian; visual idea only, procedural reimplementation | Piet Mondrian | unknown (visual style; no specific work used) | not applicable (no material copied) | inspiration |
| knighty-polyhedral-kifs | shaders/3d_and_hypercomplex/raymarched_volumes/fractal_sculpture_gallery_gpu.frag | Kaleidoscopic IFS with the <2,3,5> polyhedral fold | Knighty | unknown (Fractal Forums kaleidoscopic IFS threads, 2010; link not verified) | not applicable (technique; no code copied) | technique |
| iq-distance-functions | shaders/3d_and_hypercomplex/raymarched_volumes/fractal_sculpture_gallery_gpu.frag | Signed distance functions for box, box frame, capsule, torus and octahedron bound | Inigo Quilez | https://iquilezles.org/articles/distfunctions/ | not applicable (formulas; no code copied) | technique |
| haines-sphereflake | shaders/3d_and_hypercomplex/raymarched_volumes/fractal_sculpture_gallery_gpu.frag | Sphereflake, from A proposal for standard graphics environments, IEEE CG&A 7(11) (1987) | Eric Haines | unknown (IEEE CG&A 7(11), 1987; DOI not verified) | not applicable (mathematics) | reference |
| mosely-snowflake | shaders/3d_and_hypercomplex/raymarched_volumes/fractal_sculpture_gallery_gpu.frag | Mosely snowflake (lighter and heavier variants) | Jeannine Mosely | unknown (no single canonical source page) | not applicable (mathematics) | reference |
| menger-sponge | shaders/3d_and_hypercomplex/raymarched_volumes/fractal_sculpture_gallery_gpu.frag | Menger sponge | Karl Menger | unknown (classical mathematics, 1926) | not applicable (mathematics) | reference |
| musgrave-ridged-multifractal | shaders/3d_and_hypercomplex/raymarched_volumes/fractal_sculpture_gallery_gpu.frag | Ridged multifractal terrain, in Texturing and Modeling: A Procedural Approach | F. Kenton Musgrave | unknown (book; no link) | not applicable (technique; no code copied) | technique |
| pythagoras-tree | shaders/3d_and_hypercomplex/raymarched_volumes/fractal_sculpture_gallery_gpu.frag | Pythagoras tree (squares on the sides of right triangles), here as a 3D cube tree | Albert E. Bosman | unknown (1942; no single canonical source page) | not applicable (mathematics) | reference |
| crick-coiled-coil | shaders/3d_and_hypercomplex/raymarched_volumes/fractal_sculpture_gallery_gpu.frag | Coiled coil (a helix wound on a helix), The packing of alpha-helices: simple coiled-coils, Acta Crystallographica 6 (1953); name and idea only | Francis Crick | unknown (Acta Crystallographica 6, 1953; DOI not verified) | not applicable (no material copied) | reference |
| concentric-puzzle-ball | shaders/3d_and_hypercomplex/raymarched_volumes/fractal_sculpture_gallery_gpu.frag | Concentric carved puzzle balls (nested pierced ivory spheres); visual idea only | traditional Chinese carvers (unknown) | unknown (traditional craft) | not applicable (no material copied) | inspiration |
| barnsley-chaos-game | shaders/ifs_and_geometric/curved_chaos_game_gpu.frag<br>lib/core/modules/builders/escape_time_catalog/research_batches/batch_34_curved_chaos_games.dart | Chaos game (jump a fixed fraction toward a randomly chosen polygon vertex) and its iterated function system attractor; Fractals Everywhere (1988) | Michael Barnsley | unknown (Fractals Everywhere, Academic Press, 1988) | not applicable (mathematics) | reference |
| ungar-mobius-gyrovector | shaders/ifs_and_geometric/curved_chaos_game_gpu.frag | Mobius gyro-addition and scalar multiplication for geodesics in the Poincare disk; Analytic Hyperbolic Geometry (2005) | Abraham A. Ungar | unknown (World Scientific, 2005) | not applicable (formulas; no code copied) | technique |
| kappa-stereographic-model | shaders/ifs_and_geometric/curved_chaos_game_gpu.frag | One gyrovector formula family for every constant curvature (tan_k, kappa-stereographic model); Constant Curvature Graph Convolutional Networks, ICML 2020 | Gregor Bachmann, Gary Becigneul, Octavian-Eugen Ganea | unknown (ICML 2020; arXiv:1911.05076, not verified) | not applicable (formulas; no code copied) | technique |
| reddit-curved-chaos-games | shaders/ifs_and_geometric/curved_chaos_game_gpu.frag<br>lib/core/modules/builders/escape_time_catalog/research_batches/batch_34_curved_chaos_games.dart | Post "Chaos game fractals in curved planes" on r/fractals (2026-12-02); the idea of playing the chaos game on curved planes only, the video itself was not viewed | u/Flat_Field_5888 (Reddit) | unknown (r/fractals post; no URL recorded) | not applicable (no material copied) | inspiration |
| roman-aqueduct-tiers | shaders/3d_and_hypercomplex/raymarched_volumes/fractal_sculpture_gallery_gpu.frag | Stacked arcade tiers of Roman aqueducts such as the Pont du Gard; visual idea only | unknown (Roman builders) | unknown (historical architecture) | not applicable (no material copied) | inspiration |
<!-- registry:end -->
