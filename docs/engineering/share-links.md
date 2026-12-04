# Share links

Share links reopen a fractal with its saved settings. Fractal Forge uses one viewer-state link builder for the share sheet and the captions attached to image and GIF exports. For the same state and link form, they produce the same base URL. Image exports use the export option for transparency and, for Number Walls, the frozen capture state. GIF links open at the first camera keyframe and can also carry the rest of the loop.

## What a link carries

- The fractal module ID and its parameters.
- The view: zoom, pan (X and Y), and rotation (X, Y, and Z).
- Transparent background and rotation lock.
- Glow: enabled, sigma, and intensity.
- Fluid mode: enabled and strength.
- Kaleidoscope: enabled, sectors, mirror, rotation, and mirror mode.

The compact web form omits default view and visual settings. The readable form used on web, including in the address bar, keeps the defaults explicit and exposes module parameters as `param.*` values that can be inspected or edited and reloaded. Opening a link resets omitted visual settings to their link defaults instead of inheriting settings from the viewer already open. Dedicated kaleidoscope modules still require the kaleidoscope effect to be on.

## Compact form

Compact web links use `/view?t=<module-id>` with optional camera fields `z`, `x`, `y`, `rx`, `ry`, and `rz`. A module parameter is `&p.<id>=<JSON scalar>`: use the full parameter ID, followed by a number, `true`, `false`, or a quoted string. Apply URL query encoding to the key and value as usual (for example, `p.prime=%222%22` represents the string `"2"`). These fields use the module's parameter ranges, not the ranges of unprefixed URL fields such as `power` or `iterations`.

- Round zoom to 7 significant digits and each rotation component to 6 decimal places. Round pan X and Y to `max(0, ceil(log10(zoom * 409600)))` decimal places, using the zoom before rounding. This keeps the pan error within 0.01 pixel on a 4096-pixel short side. Above 17 decimal places, keep the original pan text. Strip trailing decimal zeros, and use the rounded camera text only when it is shorter than the original.
- Round double-valued module parameters to at most 12 significant digits, without trailing decimal zeros or `.0` on integral values. Omit values equal to their schema defaults after rounding (`0` and `0.0` are equal). Keep `colorScheme` and strings explicit even at their defaults, because the viewer may otherwise substitute palette 0 or an empty string.
- Long field names, the legacy base64url JSON `p` payload, and readable `param.<id>` values still parse. For the same module parameter ID, a valid `param.<id>` overrides a valid `p.<id>`, and either overrides the value in `p`, regardless of query order. Invalid scalar values are ignored; repeated occurrences of the same `p.<id>` or `param.<id>` query key reject the link. The `fractalforge://` form is unchanged.

For example, the 433-character legacy Mix Julia link becomes 317 characters. Its zoom of `0.3250739192503873` becomes `0.3250739`, its pan uses six decimal places, and `p.juliaImag` carries `-0.232864` instead of `-0.23286400000000002`:

```text
https://fractal.trebuchetdynamics.com/view?t=mix_julia_2_3&z=0.3250739&x=0.097527&y=0.062581&rz=-0.203367&p.bailout=6.73072&p.colorScheme=1&p.iterations=446&p.juliaImag=-0.232864&p.juliaMode=0&p.juliaReal=-0.817736&p.mixA=0.87772&p.mixB=-2.54504&p.mixD=-0.3&p.mixF=4.59064&p.mixG=0.55496&p.mixH=0.47624&p.mixK=1.34208
```

## Trajectory settings (`tr`)

For trajectory modules such as Lorenz 2D, Thomas, and Four-Wing, both forms of share link include `tr` only when the view has non-default trajectory settings. The value is unpadded base64url JSON in the same format as a saved viewer session: version, system, seed, integrator, step size, burn-in steps, retained steps, and projection. The seed and step size use up to six decimal places, except that small positive step sizes keep their precision rather than rounding to zero. Modules without trajectory settings do not emit `tr`.

If `tr` is missing (including in older links), invalid, or incompatible with the module, the link opens the module's default trajectory, not its legacy fixed portrait. Invalid values produce one `deeplink` warning and no on-screen error. A duplicate `tr` rejects the link. To recover a custom trajectory from a corrupted link, ask the sender to copy the original share link again.

## The loop (`l`)

GIF export captions can include `l`, an unpadded base64url-encoded JSON object `{"d": <seconds>, "k": [<delta>, ...]}`. The main link state is keyframe A. Each object in `k` describes one subsequent keyframe relative to **A**, not the previous keyframe. Include only changed values: camera fields `z`, `x`, `y`, `rx`, `ry`, and `rz`, plus full module parameter IDs for any changed parameters. Numbers use the compact rounding rules above. An empty object repeats A. Visual effects are shared link settings, not per-keyframe values.

For example, consider a Julia link with `z=2`, `x=0.1`, and `p.juliaCReal=-0.7`. A payload of `{"d":9,"k":[{"z":4,"x":0.2},{"juliaCReal":-0.5}]}` adds a nine-second loop. B zooms to 4 and pans to X = 0.2 while keeping Julia's real constant at −0.7. C returns to A's zoom and pan and changes the constant to −0.5.

The duration is a whole number from 1 to 15 seconds. A link can include at most eight keyframes (A plus seven deltas); `l` can be at most 1500 characters, string parameter values are still capped at 256 characters, and the entire link still has the 4096-character cap. If the loop does not fit, the caption links to A without `l` and says “The loop was too large for the link.” Remove keyframes or simplify them and export again to share a playable loop.

Opening the link loads the loop paused. An invalid `l` opens A with no linked loop and no on-screen error; ask the sender to resend the original link. Duplicate `l` values reject the link. Modules without looper controls ignore `l`. Share-sheet and image-export links do not include it.

## Limits

| What is measured | Maximum |
| --- | ---: |
| Entire link, including its host, path, and query | 4096 characters |
| `p` query value, before base64 decoding | 3000 characters |
| Module parameters in `p`, `p.*`, and `param.*` combined, before applying overrides | 128 entries |
| Any decoded string parameter value | 256 characters |

The limits in this table are inclusive. A link that exceeds any limit is ignored without a message on screen, just like an unparsable link. None of its state is applied or truncated, and one `deeplink` warning names the exceeded limit. If an edited link is too large, remove unnecessary additions or reopen the original share link.
