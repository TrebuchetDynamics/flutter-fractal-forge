# Share links

Share links reopen a fractal with its saved settings. Fractal Forge uses one viewer-state link builder for the share sheet and the captions attached to image and GIF exports. For the same state and link form, they produce the same URL. Image exports use the export option for transparency and, for Number Walls, the frozen capture state. GIF links use the view and parameters from before the export, not the final frame.

## What a link carries

- The fractal module ID and its parameters.
- The view: zoom, pan (X and Y), and rotation (X, Y, and Z).
- Transparent background and rotation lock.
- Glow: enabled, sigma, and intensity.
- Fluid mode: enabled and strength.
- Kaleidoscope: enabled, sectors, mirror, rotation, and mirror mode.

The compact form uses a `p` payload and omits view and visual settings that equal their defaults. The readable form used on web, including in the address bar, keeps the defaults explicit and exposes module parameters as `param.*` values that can be inspected or edited and reloaded. Opening a link resets omitted visual settings to their link defaults instead of inheriting settings from the viewer already open. Dedicated kaleidoscope modules still require the kaleidoscope effect to be on.

## Trajectory settings (`tr`)

For trajectory modules such as Lorenz 2D, Thomas, and Four-Wing, both forms of share link include `tr` only when the view has non-default trajectory settings. The value is unpadded base64url JSON in the same format as a saved viewer session: version, system, seed, integrator, step size, burn-in steps, retained steps, and projection. The seed and step size use up to six decimal places, except that small positive step sizes keep their precision rather than rounding to zero. Modules without trajectory settings do not emit `tr`.

If `tr` is missing (including in older links), invalid, or incompatible with the module, the link opens the module's default trajectory, not its legacy fixed portrait. Invalid values produce one `deeplink` warning and no on-screen error. A duplicate `tr` rejects the link. To recover a custom trajectory from a corrupted link, ask the sender to copy the original share link again.

## Limits

| What is measured | Maximum |
| --- | ---: |
| Entire link, including its host, path, and query | 4096 characters |
| `p` query value, before base64 decoding | 3000 characters |
| Module parameters in `p` and `param.*` combined, before applying overrides | 128 entries |
| Any decoded string parameter value | 256 characters |

These limits are inclusive. A link that exceeds any limit is ignored without a message on screen, just like an unparsable link. None of its state is applied or truncated, and one `deeplink` warning names the exceeded limit. If an edited link is too large, remove unnecessary additions or reopen the original share link.
