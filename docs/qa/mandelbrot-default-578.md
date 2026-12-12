# Mandelbrot opening palette — #578

The [frame audit](../../test/modules/mandelbrot_opening_frame_test.dart) rendered the production shader at 128×128 with the catalog's whole-set fit, 350 iterations and bailout 4. A transparent-interior pass identified the 14,696 exterior pixels. Loud means HSV saturation and value both above 0.8. Dominance is `RenderAuditMetrics.dominantColorRatio` over the full frame; contrast uses the median exterior WCAG relative luminance against the black interior.

| Scheme | Exterior loud share | Dominant color ratio | Contrast against interior |
| ---: | ---: | ---: | ---: |
| 1 (previous) | 59.4039% | 22.6685% | 5.3151:1 |
| **19 (selected)** | **0.0000%** | **58.9233%** | **6.9909:1** |
| 41 | 0.0000% | 52.3193% | 8.3138:1 |
| 5 | 0.1633% | 36.3770% | 8.4973:1 |

All candidates cleared the gates (loud share below 25%, dominant color ratio below 90%, contrast at least 3:1). Schemes 19 and 41 tied for lowest loud share; 19 won by lower scheme number.

![Mandelbrot in the Linux viewer: a black silhouette with pale edge detail against a rose-pink field that deepens near the set.](mandelbrot-default-578-linux.png)

Captured with `run-flutter-fractal-forge` using `open:Mandelbrot|mandelbrot;shot:mandelbrot-default`. In the UI-free strip (rows 65–624), none of 612,742 nonblack pixels met the loud thresholds. This screenshot measurement is separate from the selection audit and does not qualify appearance on a physical device.

A fresh Chromium profile opened Mandelbrot from Start here with scheme 19, 350 iterations, bailout 4 and the fitted camera. A share link with an unknown module returned `Unknown fractal type: not_a_fractal`; opening the corrected link restored scheme 1 with the same camera. Parameter reset returned to 19. A link omitting the palette also restored 1. The preset, history, share and session decoders accept partial parameter maps, so a missing Mandelbrot scheme is handled separately from the new-session default. Explicit schemes and named presets remain unchanged. The runtime thumbnail cache keys on the palette, and Rust sessions take defaults from their supplied catalog rather than a second live default.
