# Fractal Art and Sculpture Galleries

Two shared renderers add 48 catalog identities: 27 2D art motifs and 21 3D
sculptures in five batches (1055 → 1096, then 1099 → 1106 after the Curved
Chaos Games). Credits for the
named methods and sources are rows in THIRD_PARTY_NOTICES.md.
Each entry pins its motif through a hidden uniform, so entries stay distinct
identities while their visible controls only reshape that motif.

## Fractal Art Gallery (2D, category "Fractal Art")

Shader: `shaders/ifs_and_geometric/art_gallery/fractal_art_gallery_gpu.frag`
(escape-time layout, slot 10 = hidden variant, slots 11-13 = controls).
Catalog: `lib/core/modules/builders/escape_time_catalog/research_batches/batch_33_fractal_art_gallery.dart`.

| ID | Motif | Mathematics |
| --- | --- | --- |
| `art_xor_munching_squares` | XOR squares | colour = x XOR y on a 256-cell lattice; residue 0 mod m highlighted |
| `art_kaliset`, `art_kali_mandala` | Kaliset | z ← \|z\| / \|z\|² − c, optional n-fold mirror |
| `art_vogel_phyllotaxis`, `art_phyllotaxis_spokes` | Vogel model | seed k at r = s√k, θ = k·α; α = 137.508° vs the rational 360·8/21° |
| `art_superformula_bloom` | Gielis superformula | nested rotated superformula curves |
| `art_doyle_spiral_packing` | Doyle-style spiral | exp() of a hexagonal disc lattice closed by the (A, B) arm vector |
| `art_recursive_star_rosette` | {n/2} star strapwork | recursive inner and tip copies |
| `art_thue_morse_quilt`, `art_prouhet_ternary_quilt` | Prouhet sequence | (s_b(x) + s_b(y)) mod m with coarser-scale wash |
| `art_t_square` | T-square | corner squares at half scale, coloured by overlap depth |
| `art_lacunary_boundary` | Lacunary series | Σ aⁿ z^(kⁿ); the unit circle is a natural boundary (Hadamard gap theorem) |
| `art_recursive_ring_circles`, `art_twisted_ring_circles` | Ring packing | n tangent circles inside a circle, recursively, optional twist |
| `art_droste_spiral` | Droste effect | w = log z times β = 1 − i ln S / 2π, so one turn maps to one picture period plus one turn (seamless) |
| `art_polygon_whirl_square`, `art_polygon_whirl_pentagon` | Polygon whirl | level k = base n-gon scaled by \|(1−t) + t e^{2πi/n}\|^k and turned by k·arg of the same |
| `art_pappus_chain` | Pappus chain | chain circle n: centre (r(1+r)/2D, n r(1−r)/D), radius r(1−r)/2D, D = n²(1−r)² + r |
| `art_mondrian_subdivision` | Recursive subdivision | hashed splits of the longer side, stop chance per level |
| `art_zone_plate_moire` | Discrete zone plate | cos(π(i²+j²)/M) on the integer lattice; period M replicas (Gauss-sum aliasing) |
| `art_hitomezashi_stitching` | Hitomezashi | line x = k stitched on [j, j+1] when j + a_k is odd; a_k a Sturmian word (Fibonacci at s = 1/φ²) or Thue–Morse; closed-form two-colouring S(j) + (j odd ? i − S(i) : S(i)) mod 2 from prefix counts |
| `art_ford_circles`, `art_ford_circles_disc` | Ford circles | radius 1/(2q²) at p/q, first q whose circle holds the point; the disc view applies the Cayley map w = (z − i)/(z + i) |
| `art_h_tree` | H-tree | abs() fold, bar of half-length L, next level turned 90° at ratio A (1/√2 fills a rectangle); stops below a quarter pixel |
| `art_fractal_spirograph` | Fractal spirograph | z(t) = Σ r^k e^{i s^k t}, \|s − 1\|-fold symmetric; polyline with 16·\|s\|^(n−1) samples |
| `art_hyperbolic_tiling` | {p, q} tiling | (p, q, 2) triangle group in the Poincaré disc: dihedral fold plus inversion in the circle R = sin a / √(cos²b − sin²a), d = cos b / √(cos²b − sin²a) |
| `art_modular_times_table` | Times-table circle | chords k → m·k mod N; the envelope is an epicycloid with m − 1 cusps (cardioid at m = 2) |

## Fractal Sculpture Gallery (3D, category "3D Fractals")

Shader: `shaders/3d_and_hypercomplex/raymarched_volumes/fractal_sculpture_gallery_gpu.frag`
(Raymarched3D layout, slot 14 `fractalType` = hidden sculpture id, slot 9 = shape control).
Catalog: `lib/core/modules/builders/raymarched_3d/fractal_sculpture_gallery.dart`.

| ID | Sculpture | Distance estimator |
| --- | --- | --- |
| `sculpture_sphereflake` / `sculpture_cube_flake` | Flakes | octahedral fold, nearest child at ratio 1/Power |
| `sculpture_icosahedral_kifs` / `_dodecahedral_` / `_icosidodecahedral_` | H3 KIFS | <2,3,5> mirror fold, scale toward each fundamental-triangle corner |
| `sculpture_mosely_snowflake` / `sculpture_mosely_heavier` | Mosely snowflakes | 3×3×3 subdivision; lighter removes centre + corners (18 cells), heavier removes corners only (19 cells); holes carved with max(solid, −hole) |
| `sculpture_ring_of_rings` | Threaded rings | polar fold + axis swap, rings threaded on every ring |
| `sculpture_branching_tree` | 4-way tree | quadrant fold, tilted capsules at ratio 0.68 |
| `sculpture_ridged_mountains` | Ridged fBm terrain | damped heightfield march, roughness = Power |
| `sculpture_octahedron_flake` | Octahedron flake | octahedra touching vertex to vertex, ratio 1/Power |
| `sculpture_seashell_horn` | Seashell horn | conical log-spiral of spheres; only chambers near k₀ = log(\|p\| / a√(1+b²)) / log g are tested |
| `sculpture_inverted_menger` | Inverted Menger sponge | sphere inversion of a sponge placed beside the centre; distance scaled by \|p\|²/R² |
| `sculpture_menger_geode` | Menger geode | Menger sponge intersected with a sphere of radius Power |
| `sculpture_recursive_pagoda` | Recursive pagoda | slab + post, four twisted child towers at scale 0.4 |
| `sculpture_pythagoras_cube_tree` | Pythagoras cube tree | quadrant fold; four half-size cubes per top face, tilted by Power degrees |
| `sculpture_coiled_coil` | Coiled coil | moving frame per level: unwrap the cylinder around the core, the helix is a line of slope r·k; 16 turns, then Power turns per turn |
| `sculpture_recursive_cube_frame` | Recursive cube frame | box frame with a frame of ratio Power centred on every corner |
| `sculpture_snow_crystal` | Snow crystal | six-fold wedge fold; arm plus a smaller star centred at Power along the arm, plate thinning per level |
| `sculpture_recursive_aqueduct` | Recursive aqueduct | arch tiers; each has Power times as many arches at 1/Power the size |
| `sculpture_puzzle_ball` | Puzzle ball | concentric shells at ratio 0.72 with cone windows on the 6 face and 8 corner directions |

## Evidence

- `test/modules/fractal_art_galleries_test.dart` renders every default view
  headlessly at 48 px and requires more than 5 % lit coverage, more than 8 colour
  buckets, and pairwise-distinct images; it also pins the shader's digit-wise
  XOR against integer XOR.
- All 48 entries were opened in the Linux app under Xvfb with the
  `run-flutter-fractal-forge` driver and inspected; two defects found that way
  (flush Mosely holes, mis-rotated tree fold) were fixed before commit; batch 2
  review fixed an unbounded inversion, an oversized octahedron flake, an
  over-tiled pagoda and the heavier-Mosely rule (it had built a Menger sponge);
  batch 3 review fixed a Droste seam (wrong complex factor, checked numerically:
  β·2πi = ln S + 2πi) and grey Mondrian canvas cells; batch 4 review replaced
  the first coiled coil (a section-plane epicycle: with few turns it drew a
  wavy star, and a second level could not wind around a steep first coil)
  with the moving-frame estimator, checked first in an offline numpy
  raymarch, and thinned the snow crystal and cube frame; batch 5 review
  stopped the H-tree below a quarter pixel (deeper bars aliased into
  speckle), zoomed Ford circles onto the Farey band and darkened the
  spirograph and times-table backgrounds (a nearest-element tint drew
  Voronoi facets). The Hitomezashi colouring was checked in Python against
  a cell-by-cell propagation (0 mismatches for Thue–Morse and two Sturmian
  slopes).
- Live device and browser qualification has not been run.
