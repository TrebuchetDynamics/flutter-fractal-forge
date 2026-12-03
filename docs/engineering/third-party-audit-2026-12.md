# Third-party attribution audit — December 2026

This is a read-and-record audit of `48a28d6880cc1131b63ae7014c3d8363b3678bc8`
for [#247](https://github.com/TrebuchetDynamics/flutter-fractal-forge/issues/247).
Use the [registry](../../THIRD_PARTY_NOTICES.md#registry) for credits and the
[third-party content policy](third-party-content.md#allowed-licences) for
reuse decisions. Neither an attribution nor an upstream licence is proof that
our particular copy is cleared for distribution. No underlying material was
changed.

## Row counts

**22 before / 156 after**. The issue describes the original five-row registry;
the frozen audit revision already had 22 rows. All 22 IDs are retained. A row
is counted once, in the area where its new evidence is recorded; a row can
cover multiple files.

| Area | Rows added |
| --- | ---: |
| Shader and formula credits (including Dart descriptions and CPU implementations) | 58 |
| Palette data | 3 |
| Assets and platform templates | 8 |
| Harvest and research, including retained source excerpts | 62 |
| `packages/` and `rust/` vendoring/ports | 3 |
| **Total added** | **134** |

Existing credit rows were also extended: e.g. Quílez’s cosine formula recurs
in shader templates, Burning Ship credits the same bas-relief technique as the
legacy shader, and the CPU fallback carries the Magnet family. An extension
does not count as an additional row.

## What was searched and how

The commands below were run from the worktree root. The tracked shader
inventory at this revision is **557** (551 `.frag`, six `.glsl`, no `.inc`),
not the earlier 549. Hits were inspected in context: a `Ported from shaders/…`
comment usually points to this repository, and a `reference orbit` is not a
citation. A mathematical formula or visual study is credited separately from
copied code, media or data. An exact quotation, a matching implementation, or
tracked provenance is stronger evidence than a shared title or common formula.

```sh
credit='https?://|doi:|doi\.org|SPDX|copyright|licen[cs][e]|third.party|\bauthor[s]?\b|\bpaper\b|\bcredits?\b|\breferences?[: ]|published|arXiv|\b(19|20)[0-9]{2}\b|based on|adapted|port(ed| of)|inspir(ed|ation)|derived from|according to|courtesy|originally|attributed|introduced by|described by|proposed by|\bby [A-Z][a-z]+|shadertoy|fractint|mandelbulber|ultra fractal|kalles fraktaler|\bkf2\b|par-fractal|glchaos|shader-fractals|fractalexplorer|jwildfire|fractalshark|\bgiulia\b|\bfractl\b|fragm(entarium)?\b|fractal forums|fract(alwiki|al.wiki)'
git ls-files shaders | grep -E '\.(frag|glsl|inc)$' | wc -l
git grep -inE "$credit" -- 'shaders/*.frag' 'shaders/*.glsl' 'shaders/*.inc' > .orbi/shader-hits.txt
git grep -inE "$credit" -- 'lib/core/modules/*.dart' 'lib/features/renderer/cpu/formulas/*.dart' > .orbi/formula-hits.txt
git ls-files lib/core/services/rendering/palette '*palette*.json'
git grep -inE 'viridis|magma|cividis|inferno|plasma|turbo|colorbrewer|matplotlib|scientific.colour|\bparula\b|\bcubehelix\b|\btwilight\b' -- lib assets web '*palette*.json' > .orbi/palette-hits.txt
git ls-files assets web android ios linux windows macos packages rust > .orbi/platform-vendor-files.txt
git grep -inIE "$credit" -- assets web android ios linux windows macos packages rust ':!rust/Cargo.lock' > .orbi/platform-vendor-hits.txt
git ls-files docs/opensource_audits opensource research > .orbi/research-files.txt
git grep -inIE "$credit" -- docs/opensource_audits opensource research > .orbi/research-hits.txt
git ls-files | grep -Ei '(^|/)(licen[cs]e|copyright|notice|authors|copying)([./]|$)'
git grep -inE 'MandlebrotSetSFML|from [A-Z][a-z]+[A-Z]|source:|provenance:|IQ.style|Quilez|Quílez' \
  -- shaders lib/core/modules lib/features/renderer/cpu/formulas opensource
# Search for recognisable implementations even without a credit comment.
git grep -lnE 'mod289|1\.79284291400159|0\.1031|dot\(p, p \+ 19\.19\)|a *\+ *b *\* *cos\((6\.28|TAU|TWO_PI)' \
  -- 'shaders/*.frag' 'shaders/*.glsl'
git ls-files -z -- assets web android ios linux windows macos | timeout 20 xargs -0 file
timeout 20 identify -verbose assets/ss/*.jpg assets/generated_*.png ios/Runner/Assets.xcassets/LaunchImage.imageset/*.png
git log --format='%h %s' --name-status --diff-filter=A -- assets/ss assets/feature-graphic.png assets/generated_512.png
git log --format='%h %s' -- assets/generated_1024x500.png assets/generated_1024x512.png assets/icon/zig_zag_julia web/landing-assets
# Look for each harvest ID, then inspect the selected shader and module, not just the hit.
{
  jq -r '.candidates[].proposed_id' docs/opensource_audits/formula_harvest_A.json
  sed -nE 's/^[0-9]+\. `([^`]+)`.*/\1/p' docs/opensource_audits/formula_harvest_B.md
} | while IFS= read -r id; do
  printf '\n%s\n' "$id"
  git grep -ilE "(^|[^[:alnum:]_])$id([^[:alnum:]_]|$)|/${id}_gpu\.frag" \
    -- lib/core/modules shaders lib/features/renderer/cpu/formulas
done
git grep -inE 'par-fractal|shader-fractals|glChAoS.P|FractalExplorer|kf2|FractalShark|JWildfire|giulia|Fractl' \
  -- opensource/scripts/clone-all.sh opensource/docs docs/opensource_audits
# Compare the retained platform sources against the pinned Flutter SDK template.
git show HEAD:.metadata
git -C "$FLUTTER_ROOT" show 3b62efc2a3da49882f43c372e0bc53daef7295a6:LICENSE
git ls-files -- android ios linux macos web windows | while IFS=/ read -r platform rel; do
  case "$platform" in web) folder=web;; *) folder="$platform.tmpl";; esac
  template="$FLUTTER_ROOT/packages/flutter_tools/templates/app/$folder/$rel"
  if test -f "$template" || test -f "$template.tmpl"; then
    if cmp -s "$template" "$platform/$rel"; then printf 'same\t%s\n' "$platform/$rel"
    else printf 'candidate\t%s\n' "$platform/$rel"; fi
  fi
done
# Follow the non-generated Rust VM port comment back to the installed SDK.
git grep -inE 'Port of dart-sdk|dart-sdk/lib/|SPDX|licence|all rights reserved|ported from' \
  -- 'rust/crates/*/src/*.rs' 'packages/*/*.sh' 'packages/*/*.gradle' 'packages/*/CMakeLists.txt'
cat "$FLUTTER_ROOT/bin/cache/dart-sdk/revision"
sed -n '193,271p' "$FLUTTER_ROOT/bin/cache/dart-sdk/lib/_internal/vm/lib/math_patch.dart"
head -17 "$FLUTTER_ROOT/bin/cache/dart-sdk/LICENSE"
# Inspect retained code/README snapshots separately from metadata search results.
git grep -inE '^```(glsl|wgsl|c\+\+|javascript|java|cpp|cuda)|source:|license:' \
  -- opensource/docs 'research/**/report.md' 'research/**/source-inventory.md'
```

For the retained Reference Corpus, the following reads used existing local
clones (no fetch or checkout). `corpus` points to the local `opensource/repos/`
directory; these source files are not tracked in the app repository.

```sh
git -C "$corpus/formula-catalogs/fract4d-formulas" show 2b3e04b:LICENSE
git -C "$corpus/formula-catalogs/fract4d-formulas" show 2b3e04b:orgform/fotdv7.frm | grep -inE '^[[:space:]]*(MandelbrotMix4|MandelbrotMix3a|multimin-XZ-YW-new|multirot-XY-ZW-new)'
git -C "$corpus/renderers/deep-zoom/MandlebrotSetSFML" show 8c175b1:LICENSE.txt
git -C "$corpus/renderers/deep-zoom/MandlebrotSetSFML" show 8c175b1:MUST_TRY_FORMULAS.md | grep -E '^[0-9]+\.'
git -C "$corpus/formula-catalogs/JWildfire" show 2a26806:src/org/jwildfire/create/tina/variation/VariationFunc.java | head -25
git -C "$corpus/renderers/deep-zoom/GAPFixFractal" show 35d62bc:COPYING3 | head -7
git -C "$corpus/renderers/deep-zoom/GAPFixFractal" show 35d62bc:src/gpuhandler.cc | sed -n '53,67p'
```

Source checks for the less obvious matches used public upstream files saved
locally for comparison; nothing from the downloads was added to the tree:

```sh
while read -r name url; do
  timeout 12 curl -fLsS --max-time 9 "$url" -o ".orbi/$name"
done <<'URLS'
bids-colormap https://raw.githubusercontent.com/BIDS/colormap/master/colormaps.py
mpl-cmaps https://raw.githubusercontent.com/matplotlib/matplotlib/v3.10.9/lib/matplotlib/_cm_listed.py
cmap-data https://raw.githubusercontent.com/pnnl/cmaputil/master/colormaps/cividis.txt
cividis-license https://raw.githubusercontent.com/pnnl/cmaputil/master/LICENSE
cmap-paper https://journals.plos.org/plosone/article?id=10.1371/journal.pone.0199239
simplex https://raw.githubusercontent.com/ashima/webgl-noise/master/src/noise2D.glsl
simplex-license https://raw.githubusercontent.com/ashima/webgl-noise/master/LICENSE
hash https://www.shadertoy.com/view/4djSRW
lygia-random https://raw.githubusercontent.com/patriciogonzalezvivo/lygia/main/generative/random.glsl
par-license https://raw.githubusercontent.com/paulrobello/par-fractal/main/LICENSE
glchaos-license https://raw.githubusercontent.com/BrutPitt/glChAoS.P/master/license.txt
shader-fractals-license https://raw.githubusercontent.com/pedrotrschneider/shader-fractals/master/LICENSE
MandlebrotSetSFML-repo.json https://api.github.com/repos/NeKon69/MandlebrotSetSFML
URLS
```

### Follow-up checks on explicit source anchors and templates

Names and IDs in the research implementation notes were checked against the
catalog and the shader formulas. These checks credit independently implemented
mathematics separately from copied material. Earlier waves identify references
for the Möbius Julia, fixed-point iteration, parabolic petal and Baker-domain
modules. The tenth-wave notes link the shipped modular fields, circle map,
Talbot carpet and paperfolding atlas to specific references. The Perron-tree
feasibility note records the actual implementation after the initial design. A related
reference is not evidence of code reuse (e.g. the layered IFS paper does not
establish authorship of the exact six-map octahedral construction).

```sh
git grep -inE 'Klein j-invariant|Paperfolding|Talbot|Perron|Matouk|Fractional-order complex cosine|Quaternion Mandelbrot' \
  -- 'research/*report.md' research/besicovitch-shader.md 'shaders/*.frag' 'lib/core/modules/*.dart'
git grep -inE 'Inspired by Íñigo|Borwein accelerated|OEIS A005132' -- lib/core/modules/fractal_mathematics.dart
git grep -inE 'fixed.point.iteration|Möbius Transformation Julia|Parabolic Petal|Fractal Interpolation Relief|Baker / Wandering' \
  -- lib/core/modules/builders/escape_time_catalog/research_batches 'research/fractal-types-*/report.md'
git grep -inE 'Representative review themes|third-party copyright' -- research/fraksl-app-analysis/report.md
rev=3b62efc2a3da49882f43c372e0bc53daef7295a6
for path in build.gradle.kts app/build.gradle.kts; do
  git -C "$FLUTTER_ROOT" show "$rev:packages/flutter_tools/templates/app/android-kotlin.tmpl/$path.tmpl" | diff - "android/$path"
done
for name in LaunchImage.png LaunchImage@2x.png LaunchImage@3x.png; do
  git -C "$FLUTTER_ROOT" show "$rev:packages/flutter_tools/templates/module/ios/host_app_ephemeral/Runner.tmpl/Assets.xcassets/LaunchImage.imageset/$name" | \
    cmp - "ios/Runner/Assets.xcassets/LaunchImage.imageset/$name"
done
for doi in 10.1017/s0305004100072789 10.1016/j.physa.2014.01.051 10.1016/j.tcs.2011.09.025 10.1103/PhysRevLett.65.3076; do
  timeout 6 curl -fLsS --max-time 5 -H 'Accept: application/vnd.citationstyles.csl+json' "https://doi.org/$doi"
done
timeout 8 curl -fLsS --max-time 6 https://api.crossref.org/works/10.3934/jmd.2014.8.1
timeout 8 curl -fLsS --max-time 6 https://arxiv.org/abs/1301.3917
```

The DOI associated with the complex Hénon reference in the repository's
research notes resolves to Yakov Pesin's *On the work of Sarig on countable
Markov chains and thermodynamic formalism*, not the named Hénon paper. The
registry links Dinh and Sibony's matching arXiv record instead. The
Bedford–McMullen DOI is a paper by Yuval Peres about the carpets, not the
original source by Bedford or McMullen. The paperfolding DOI lists Michel
Dekking as its author.

### Palette data

The upstream BIDS table carries its own CC0 dedication. The rounded 8-bit
Viridis samples match indices `0, 64, 128, 192, 255`; the Magma samples match
`0, 51, 102, 153, 204, 255`. The app interpolates the stops at its own
positions. Cividis is credited to the authors of the published map, but the
app’s six stops are not a rounded sampling of either checked table (for
example the first local stop is `00204C`, versus `00204D` in the PNNL table and
`00224E` in the checked Matplotlib table). The [Cividis decision](#needs-an-owner-decision)
is about the local values, not about authorship of the original map.

`Plasma Wave`, `Royal Plasma`, and `Green Inferno` are legacy labels, not
Matplotlib data. [The name mapping](../../lib/core/models/palette/built_in_palette_names.dart)
and [palette generator](../../lib/core/services/rendering/palette/palette_service.dart)
show that the corresponding ramps are generated by index-dependent HSV
math. The names also survive in the [compatibility JSON](../../test/palette/fixtures/builtin_palette_compatibility.json).
No other tracked palette JSON was found by name.

### Harvest A and B → shipped modules

[A’s Markdown](../opensource_audits/formula_harvest_A.md) and
[A’s JSON](../opensource_audits/formula_harvest_A.json) describe candidate
identities, not an implementation ledger. The table accounts for all 25
proposals. “Reference” credits the comparator from the harvest, not a claim
that the renderer was derived from its code. The related-but-unproven cases
are listed again for the owner below so that near matches are not mistaken
for provenance.

| Harvest A source | Candidate(s) | Shipped mapping or disposition |
| --- | --- | --- |
| par-fractal | `julia_quaternion_3d` | `quaternion_julia_3d`, quaternion square and running derivative: `par-quaternion-square`. |
| par-fractal | `lorenz_3d`, `rossler_3d` | `lorenz_2d`, `rossler_2d` share the ODEs, with projection and different rendering: `par-projected-lorenz`, `par-projected-rossler`. |
| par-fractal | `kleinian_3d`, `apollonian_gasket_3d`, `icosahedral_ifs`, `sierpinski_gasket_3d` | `pseudo_kleinian`, `apollonian_sphere_packing_3d`, `sculpture_icosahedral_kifs`, `kifs_sierpinski_tetra`: reference rows for the corresponding mathematical/fold families, not exact candidate ports. The latter lacks the proposed inversion. |
| par-fractal | `martin`, `octahedral_ifs`, `quaternion_cubic_3d`, `pickover_3d`, `hybrid_mandelbulb_julia` | Related modules exist but a mapping does not follow from the equations or the names; see owner decisions. |
| par-fractal | `chip`, `quadruptwo`, `threeply` | No shipped equation/ID match; the app has a different Hopalong recurrence. |
| glChAoS.P | `kings_dream`, `sincos_3d`, `multichua_ii`, `chen_celikovsky`, `popcorn_4d`, `mira_4d`, `hopalong_4d`, `kaneko_3d` | No verified shipped match. `king` is a root finder; 2D Popcorn, Mira and Hopalong are not their coupled 4D counterparts. Chua and Chen neighbours are not evidence of the candidate variants. `glchaos-extracts` credits the retained research. |
| shader-fractals | `menger_broccoli`, `menger_mushroom` | No shipped derivative match; `kifs_menger` and the sculpture Menger variants are not proof. `shader-fractals-extracts` credits the retained research. |
| FractalExplorer | No net-new candidates | Overlap with existing Newton/Multibrot/Multicorn does not establish use. `fractalexplorer-extracts` credits the retained research. |

[B](../opensource_audits/formula_harvest_B.md) records 42 candidates. No
exact proposed IDs matched. The selected close cases (existing Phoenix,
Mandelbox, perturbation, Multibrot and interior rejection) have no verified
connection to B’s JWildfire, FractalShark, giulia or Fractl definitions. The
FractalShark/giulia notes distinguish retained examples from the app. KF2's
catalogue of formula numbers is credited as research, not treated as shipped
variants. The [Precision Ladder extraction](../../opensource/docs/deep-zoom-precision-ladder-extraction.md)
credits ideas from KF2, FractalShark, MV2, DeepDrill and rust-fractal; it
explicitly rules out direct GPL/AGPL code reuse in its first slice. The mix
and planar-slice family is a **different** positive mapping: the tracked
[fract4d-formulas provenance](../../opensource/docs/mandelbrot-mix-source.md)
names the formula file and revision and distinguishes it from copied code.
The public fract4d-formulas link returned HTTP 404, but the retained local
clone at `2b3e04b` contains the four named formulas and Edwin Young’s MIT
notice. Some other external citations were unavailable to the audit client
(e.g. Quílez’s site returned HTTP 404 and Shadertoy returned HTTP 403); the
recorded URLs are source pointers, not evidence that their current terms were
read. Local documentation links were checked separately.

### Assets, templates, research snapshots and vendor boundaries

- The launcher icon family has an [app-render source recipe](../../assets/fractal-forge-icon-source.json).
  The current feature graphic has a [separate artwork record](../store_listing/artwork/PROMPTS.md).
  README/landing captures show the app; web uses system font stacks. No
  stand-alone bundled font or sound file was found in the specified asset
  and platform directories. Unidentified media are listed below rather than
  inferred to be stock art or first-party.
- The Flutter scaffold is evidenced by the template path, stock content
  (`linux/runner/main.cc`, `windows/runner/flutter_window.cpp`, Android
  `launch_background.xml`, and both iOS storyboards compare byte-for-byte),
  and local runner/build modifications. [Project metadata](../../.metadata)
  records the Flutter creation revision used for the registry links.
  Android's root build file retains the Kotlin template's project layout
  and clean task around local compatibility changes. All three iOS launch
  PNGs match the corresponding files in Flutter's pinned iOS host template
  byte for byte; the app template itself has empty `.img.tmpl` markers.
  Generated plugin registrants and bridge bindings are excluded; the retained
  app runner templates and their stock media are not.
- `packages/fractal_engine_bridge/LICENSE` and the local bridge integration
  do not establish outside vendoring. The Rust workspace manifests and
  sources show local engine crates, an internal Dart-to-Rust camera port and
  a production Rust port of the Dart SDK’s seeded VM RNG. Its credit (and the
  algorithm credits carried by the upstream file) concerns that production
  source, not the excluded migration oracle data. No other separately vendored
  crate/source tree was found. Package-manager
  dependencies, generated files and the migration oracles are excluded.
- `opensource/repos/` clones are ignored. The tracked [learning catalog](../../opensource/docs/CATALOG.md),
  [tools survey](../../opensource/docs/opensource-tools-fractals.md),
  [refactor plan](../../opensource/docs/refactor-plan.md) and the WebGL
  Fluid snapshot contain actual examples or code and are not dismissed as a
  list of links. Conversely, search result/index exports, failed searches,
  metadata-only citations, and unselected follow-up proposals do not prove
  copied code or a shipped formula. The [academic mapping file](../../research/academic/mappings.json)
  has no reviewed mappings at this revision.

## Needs an owner decision

These findings are follow-up cases, not permissions. For copied or adapted
material, establish the exact revision and applicable terms, restore any
required notice, or open a separate permission/removal/clean-room issue.
For a candidate attribution, verify the origin before asserting a port. Do
not apply source-code licence restrictions to independent mathematical or
visual references just because a reference project’s code has such terms.

### Runtime code, data and templates

| Registry ID or item | File and evidence | Decision needed |
| --- | --- | --- |
| `ashima-simplex-noise` | [Gray–Scott shader](../../shaders/cellular_and_stochastic/gray_scott_rd_gpu.frag), `mod289` through `snoise`: matches the upstream Ashima 2D kernel's constants, swizzles, gradient normalisation and output scale. The local helpers/offset differ; the MIT header is absent. | Identify the source revision and restore its notice (or replace the kernel). |
| `hash-without-sine` | The registry lists the affected shaders, including [dielectric breakdown](../../shaders/cellular_and_stochastic/dielectric_breakdown_gpu.frag) and [fractal flame](../../shaders/escape_time_family/geometry_and_ifs/fractal_flame_gpu.frag). The local swizzled `0.1031`/`33.33` functions and the `19.19` scalar variant have no notice. LYGIA attributes the former structure to David Hoskins with an MIT notice; Shadertoy returned HTTP 403. | Trace the local variants and the exact upstream terms; restore the applicable notice or replace the helpers. |
| `muth-fractint-fotd` | [FOTD catalog](../../lib/core/modules/builders/shared_catalogs/shared_legalize_fotd_catalog.dart), [FOTD manifest](../../research/legalize-fractals/fotd-parameter-manifest.json) and [renderer](../../shaders/escape_time_family/experimental_named/polynomial_variants/legalize_fotd_muth_gpu.frag) identify XMission’s `.par` archive and `fotdv*.frm`. Archive-wide permission and the origin/terms of individual imported parameter sets are not recorded. The MIT licence of a separate fract4d-formulas collection does not clear all XMission entries. | Verify the actual upstream `.par`/`.frm` inputs and redistribution permission for the shipped names/parameters and any translated code. |
| `nagel-fractint-yinfinite` | [Shared Julia catalog](../../lib/core/modules/builders/shared_catalogs/shared_julia_catalog.dart) names Ethan Nagel and Fractint `fractint.par`; [CPU iterator](../../lib/features/renderer/cpu/formulas/cpu_iterators.dart) implements the registered variant. The source preset’s terms are not recorded. | Obtain the exact original preset and its terms, or replace any unlicensed preset data. |
| `mandlebrotsetsfml-formulas` | The registry lists the numbered source comments in the fragment shaders and the two Dart batches, including [batch 1](../../lib/core/modules/builders/escape_time_catalog/research_batches/mandlebrot_sfml_batch_1.dart). The original URL redirects to CUDA-FractalExplorer; the retained `8c175b1` clone holds the named numbered formula guide and an MIT notice, which is not in the app’s shader files. | Distinguish copied/translated implementation from equations and retain the applicable notice; reconcile individual formula authors if known. |
| `palette-cividis` | [Palette service](../../lib/core/services/rendering/palette/palette_service.dart), `builtin_cividis_safe`: local six-stop origin is not recorded and the checked tables do not exactly match. The PLOS paper is CC0; the `cmaputil` repository also has separate Battelle terms, so the software licence must not be substituted for a data attribution. | Establish the source of the local six stops, or use a traceable set of stops under verified data terms. |
| `flutter-android-scaffold`, `flutter-ios-scaffold`, `flutter-linux-scaffold`, `flutter-macos-scaffold`, `flutter-web-scaffold`, `flutter-windows-scaffold` | Platform rows give the individual files. The template match is strong but most copied scaffolding has no in-file Flutter notice. The pinned Flutter framework contains a BSD-3-Clause licence; the app’s root [NOTICE](../../NOTICE) is not that text. | Determine and retain the required source and distribution notices for the actual scaffold revision, including the user-visible credit route. |
| `flutter-ink-sparkle` | [Ink sparkle](../../shaders/runtime/ink_sparkle.frag) retains the upstream copyright header, but that header points to the Flutter `LICENSE`, not the app’s Apache `LICENSE`. | Verify the release carries the applicable BSD text for this vendored shader; the registry link is not distribution evidence. |
| `dart-vm-seeded-random` | [Seeded RNG port](../../rust/crates/fractal-core/src/seeded_random.rs) names `math_patch.dart`; the pinned SDK source matches the state advance, Wang seed mix and rejection rule and has the Dart authors’ BSD header, absent in the Rust file. | Preserve the SDK notice for the production port and verify it travels with distribution. |

### Retained research excerpts

| Registry ID | File and evidence | Decision needed |
| --- | --- | --- |
| `webgl-fluid-research` | [Research script](../../research/fluid-mode-fractals/webgl-fluid-script.js) and [retained licence](../../research/fluid-mode-fractals/webgl-fluid-license.txt) carry Pavel Dobryakov’s MIT notice. The separately retained [algorithm snippets](../../research/fluid-mode-fractals/webgl-fluid-algorithm-snippets.txt) begin with extraction offsets, not the notice. The [README snapshot](../../research/fluid-mode-fractals/webgl-fluid-readme.md) refers to the upstream licence. | Carry the notice with the extracted blocks; preserve the upstream notice and verify the source revision. |
| `glchaos-extracts`, `shader-fractals-extracts` | [Tools survey](../../opensource/docs/opensource-tools-fractals.md) §§1, 8 and [refactor plan](../../opensource/docs/refactor-plan.md) §§5, 9 retain examples including particle/shadow routines, distance estimators and Julia coordinates. The upstream notices are BSD-2-Clause and MIT respectively; the snippets do not carry those notices. | Separate copied snippets/data from local restatements and supply the missing notices where required. |
| `mandelbulber-extracts` | [Tools survey](../../opensource/docs/opensource-tools-fractals.md) §2 and [refactor plan](../../opensource/docs/refactor-plan.md) §5 show source-labelled DE and Mandelbox code/pseudocode. The project declares GPL-3.0, a “No” licence for copying under the policy. | Identify the provenance of the retained blocks and obtain permission or replace copied expression with mathematical explanations. This is not evidence that the app’s similarly named shaders copy those blocks. |
| `mv2-extracts`, `kf2-extracts`, `jwildfire-extracts` | [Learning catalog](../../opensource/docs/CATALOG.md) §§12, 14 and 16 show MV2 GLSL uniforms/normal mapping, the KF2 glitch test in C++, and an abridged JWildfire Java interface. The research reports GPL-3.0 and AGPL-3.0 for the first two. The retained JWildfire interface confirms LGPL-2.1-or-later in its header. | Establish whether each block is copied expression or a local illustration; obtain permission or replace copied code, not the underlying mathematical descriptions. |
| `fractavista-example`, `gapfixfractal-example` | [Learning catalog](../../opensource/docs/CATALOG.md) §§17 and 19 show a FractaVista preset JSON and GAPFixFractal coordinate-packing C++. The FractaVista JSON’s exact origin and terms are not established. The GAPFixFractal example closely matches `encode_coord` at the pinned source revision, with the declarations abbreviated; the project ships GPLv3 text. | Establish the source for the preset example; obtain permission or replace the adapted GAPFixFractal code. |
| `fractalshark-extracts` | [Tools survey](../../opensource/docs/opensource-tools-fractals.md) §6, [learning catalog](../../opensource/docs/CATALOG.md) and [refactor plan](../../opensource/docs/refactor-plan.md) §3 retain double-float/perturbation examples, including the reference to `HpSharkFloatLib/dblflt.cuh`. The cited project is GPL-3.0. | Verify which lines are translations/excerpts versus independent arithmetic examples; resolve any copied expression separately. |
| `psychtoolbox-extracts` | [Tools survey](../../opensource/docs/opensource-tools-fractals.md) §3 labels the fragment shader as a direct reference; [visual-fidelity extraction](../../opensource/docs/visual-fidelity-extraction.md) records mixed terms, not a specific licence for every component. | Establish governing terms/credits for the retained shader and gamma examples, not just the overall project. |
| `fractalexplorer-extracts` | [Tools survey](../../opensource/docs/opensource-tools-fractals.md) §4 and [refactor plan](../../opensource/docs/refactor-plan.md) §9 give the complex-number and Newton GLSL; Harvest A reports no root licence. | Establish the exact files/terms or replace copied blocks. |
| `fractals-explorer-extracts` | [Tools survey](../../opensource/docs/opensource-tools-fractals.md) §5 shows non-identical **Fractals-Explorer** project’s GLSL and C++ examples. The [visual-fidelity notes](../../opensource/docs/visual-fidelity-extraction.md) report no local licence. | Resolve separately from FractalExplorer; establish rights for the retained code examples. |
| `giulia-extracts` | [Tools survey](../../opensource/docs/opensource-tools-fractals.md) §7 gives shader and colour-preset examples; the [learning catalog](../../opensource/docs/CATALOG.md) reports no declared licence. | Verify whether each block is copied and establish permission or replace it. |
| `fraksl-review-quotations` | The [Fraksl analysis](../../research/fraksl-app-analysis/report.md#fraksl-evidence-from-play-listing) says the listing and screenshot copies were removed, but retains short quoted fragments under “Representative review themes.” Reviewer names, original review links and reuse terms are not recorded. | Verify the source and terms of the retained quotes, or summarize without quoting if the owner elects to change the report later. |

### Media without adequate provenance

- `uncredited-screenshot-jpegs`: All 13 JPEGs in [`assets/ss/`](../../assets/ss/) first appeared together in
  `6e35d769` (`update`). Image metadata did not establish a creator or licence.
  Confirm origin and permission for each file; image content and filename
  conventions are not proof of ownership.

  ```text
  assets/ss/photo_4949617705048804300_y.jpg
  assets/ss/photo_4949617705048804302_y.jpg
  assets/ss/photo_4949617705048804310_y.jpg
  assets/ss/photo_4949617705048804312_x.jpg
  assets/ss/photo_4949617705048804313_x.jpg
  assets/ss/photo_4949617705048804314_x.jpg
  assets/ss/photo_4949617705048804315_x.jpg
  assets/ss/photo_4949617705048804316_w.jpg
  assets/ss/photo_4949617705048804317_w.jpg
  assets/ss/photo_4949617705048804318_w.jpg
  assets/ss/photo_4949617705048804319_y.jpg
  assets/ss/photo_4949617705048804320_y.jpg
  assets/ss/photo_4949617705048804322_y.jpg
  ```

- `legacy-launch-artwork`: [`assets/generated_1024x500.png`](../../assets/generated_1024x500.png),
  [`assets/generated_1024x512.png`](../../assets/generated_1024x512.png), and
  [`assets/generated_512.png`](../../assets/generated_512.png) — `e9b3777e`
  added the legacy launch assets; the current icon and feature-graphic records
  do not describe these files. Confirm the original inputs and rights. The
  filenames alone are not evidence of how the artwork was produced.

### Unconfirmed formula origins and uncopied references

- **Harvest A, `martin` (par-fractal):** the [Hopalong catalog](../../lib/core/modules/builders/shared_catalogs/shared_hopalong_catalog.dart)
  uses the Martin name, but its [shader](../../shaders/strange_attractors/hopalong_gpu.frag)
  uses a signed square root, not `y − sin(x)`. Do not label it as that port
  without a different source/module mapping.
- **Harvest A, `octahedral_ifs`, `quaternion_cubic_3d`, `hybrid_mandelbulb_julia`
  (par-fractal):** the [ray-marched catalog](../../lib/core/modules/builders/raymarched_3d/catalog_impl.dart)
  has octahedral and Mandelbulb/quaternion relatives, not evidence of the
  named candidate’s fold sequence, cubic iteration or alternating recurrence.
  Confirm a provenance link before assigning those specific ports.
- **Harvest A, `pickover_3d` (par-fractal):** [Pickover](../../shaders/strange_attractors/pickover_gpu.frag)
  is a biomorph shader, not the three-state trigonometric map from the JSON.
  Credit the local biomorph as such; verify a separate candidate mapping if
  one was intended.
- **Harvest A’s remaining candidates:** the table above names them all.
  No matching module was established for those marked unmatched. If an
  alias or unpublished provenance record exists, supply the effective
  recurrence and the live module path; do not infer use from a name alone.
- **B and precision-ladder references:** [Harvest B](../opensource_audits/formula_harvest_B.md)
  reports AGPL-3.0 for KF2, GPL-3.0 for FractalShark and Fractl, LGPL-2.1+
  for JWildfire and no clear licence for giulia. The
  [precision exploration](../../opensource/docs/deep-zoom-precision-ladder-extraction.md)
  also identifies GPL-3.0 terms for MV2, DeepDrill and rust-fractal. Credit
  the equations and research as such; if any of these projects supplied code
  beyond the excerpts above, confirm no-code reuse or open a separate review
  for the exact code. These licences are not permission to copy into the app.
- **Visual studies:** [Shadertoy `scySRd`](../../research/shadertoy-scySRd-glowmarcher/source-inventory.md)
  has an unverified licence; the clean-room record says the source was never
  read. The [Deforum study](../../research/deforum-fractalish-motion/source-inventory.md)
  identifies an unlicensed/unlocated Reddit lead and AGPL-3.0 project code;
  [MilkDrop3](../../research/milkdrop-carpathian-fractals/source-inventory.md)
  has mixed terms and a clip with unverified rights;
  [TORTOISE](../research/tortoise-toroidal-fractal.md) names the recording but
  not its rights holder. The shipped shaders are documented as original and
  do not bundle those assets. Confirm credits if better identifying evidence
  is available; do not copy the media or source on the basis of these rows.
- **BryceGuy log-polar sketch:** the [source inventory](../../research/log-polar-fractal-tessellation/source-inventory.md)
  names an excerpt but gives no archival URL or terms. The shader uses the
  dimensionless mapping with original procedural motifs; the report retains
  a mathematical transcription. Verify the source link and keep that
  distinction if anyone proposes reusing the original code or imagery.

### Missing bibliographic details (credit only)

For the following references the names below are recorded, but the exact
source page, revision or author identity is not. See the named registry row
for its file(s) and the surviving citation. These are not findings of copied
material; supply a precise source if known. The unknown *reuse rights* and
suspected copies are listed separately above.

- `iq-bas-relief` — Bas-relief (normal-map) shading of escape-time fractals.
- `sprott-magnet` — Magnet family of rational maps, as cited in the shader comment ("Sprott 2003").
- `kali-kaliset` — Kaliset map `z <- abs(z)/dot(z,z) - c`.
- `doyle-spiral` — Doyle spiral circle packings (rendered here as a Doyle-style approximation: exp of a hexagonal disc lattice).
- `prouhet-thue-morse` — Prouhet–Thue–Morse sequence and generalized digit-sum parity.
- `hadamard-gap-theorem` — Hadamard gap theorem: lacunary power series have a natural boundary.
- `pappus-chain` — Pappus chain in the arbelos (centre and radius formulas).
- `mondrian-composition` — Grid compositions of Piet Mondrian; visual idea only, procedural reimplementation.
- `knighty-polyhedral-kifs` — Kaleidoscopic IFS with the <2,3,5> polyhedral fold.
- `haines-sphereflake` — Sphereflake, from A proposal for standard graphics environments, IEEE CG&A 7(11) (1987).
- `mosely-snowflake` — Mosely snowflake (lighter and heavier variants).
- `menger-sponge` — Menger sponge.
- `musgrave-ridged-multifractal` — Ridged multifractal terrain, in Texturing and Modeling: A Procedural Approach.
- `ngai-wang-finite-type` — Finite type condition for iterated function systems, in Hausdorff dimension of self-similar sets with overlaps, J. London Math. Soc. 63 (2001).
- `lagarias-wang-self-affine-tiles` — Self-affine tiles from an integer expanding matrix and a digit set, in Self-affine tiles in R^n, Adv. Math. 121 (1996).
- `jarratt-method` — Jarratt’s two-point fourth-order root-finding method (1966).
- `ostrowski-root-method` — Squared Ostrowski correction; not Neta’s published order-16 scheme.
- `king-root-method` — King’s fourth-order method for roots, not King’s Dream.
- `harper-hofstadter` — Harper equation and Hofstadter butterfly.
- `pickover-biomorph` — Biomorphs (1986) and Pickover cross orbit trap.
- `barnsley-piecewise` — Barnsley piecewise Julia maps and fern-type IFS.
- `rampe-attractors` — Jason Rampe discrete attractors 1 and 2.
- `gray-scott-pattern` — Gray–Scott reaction–diffusion model (visual approximation, not a solver).
- `perlin-like-value-noise` — Perlin-like perturbation field; uses compact value noise, not the Perlin implementation.
- `wolfram-rule-30` — Rule 30 elementary cellular automaton.
- `clifford` — Clifford attractor.
- `peter-de-jong` — Peter de Jong attractor.
- `gumowski-mira` — Gumowski–Mira map.
- `lozi` — Lozi map.
- `svensson` — Svensson attractor.
- `hopalong` — Martin Hopalong signed square-root map.
- `langton-ant` — Langton’s ant.
- `milnor-brieskorn` — Brieskorn singularity geometry and Milnor fibre (inspiration for an orbit, not an exact exotic sphere).
- `chen-lee` — Rigid-body Chen–Lee attractor (2004).
- `coullet` — Coullet–Tresser–Arneodo oscillator (1979); Sparrow parametrisation (1982).
- `dequan-li` — Dequan Li attractor (2008).
- `qi-chen` — Four-wing attractor (2005).
- `rayleigh-benard` — Lorenz-84 atmospheric circulation model (1984).
- `rucklidge` — Magnetoconvection attractor (1992).
- `shimizu-morioka` — Shimizu–Morioka attractor (1980).
- `tsucs` — Two-Scroll Unified Chaotic System (2007).
- `wang-sun-cang` — Wang–Sun–Cang tilted double-scroll attractor (2010).
- `yu-wang` — Yu–Wang attractor (2012).
- `zhou-chen` — Zhou–Chen four-wing system (2004).
- `douady-hubbard-estimator` — Hubbard–Douady-style escape-time distance estimator.
- `klausmeier-vegetation` — Banded vegetation model (static iteration).
- `de-rham-curve` — the named functional-equation paper is credited; the Numdam link in the [source inventory](../../research/fractal-types-tenth-wave/source-inventory.md) returned HTTP 404.
- `jerusalem-cube-construction` — the [3D expansion study](../../research/3d-fractal-expansion-2026-07-29/report.md) points to the construction in a secondary source; it does not establish the original author.
- `sierpinski_octahedron_3d` — the [3D expansion study](../../research/3d-fractal-expansion-2026-07-29/report.md) does not establish the historical origin of the exact six-map transform in [the shared shader](../../shaders/ifs_and_geometric/raymarched_3d/polyhedral_ifs_3d_gpu.frag). The `tsuiki-layered-ifs` row is a comparator, not an origin claim.
- `bryceguy-log-polar` — “I wrote some code that made these”: angle/log-radius tile mapping; procedural app motifs replace source imagery.
- `tortoise-symbol-composer` — TORTOISE — Symbol Composer in “The Mother of all Symbols...”.
- `milkdrop-carpathian` — MilkDrop3 scene grammar in “The kind of raw, pure, majestic…”; no preset or feedback implementation used.
- `deforum-reddit-study` — “Deforum, SDXL, spiders and such”: stable visual composition across changing subjects.
- `multiply-with-carry-constant` — Numerical Recipes, 3rd edition, p. 348, B1, cited by Dart for the constant; the audit used Dart’s citation, not an independently established edition URL or author list.
