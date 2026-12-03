# Share links

Fractal Forge uses one viewer-state link builder for the share sheet and the captions attached to image and GIF exports. For the same state and link form, they produce the same URL. Image exports use the export option for transparency and, for Number Walls, the frozen capture state. GIF links use the view and parameters from before the export, not the final frame.

## What a link carries

- The fractal module ID and its parameters.
- The view: zoom, pan (X and Y), and rotation (X, Y, and Z).
- Transparent background and rotation lock.
- Glow: enabled, sigma, and intensity.
- Fluid mode: enabled and strength.
- Kaleidoscope: enabled, sectors, mirror, rotation, and mirror mode.

The compact form omits view and visual settings that equal their defaults. The readable form used on web, including in the address bar, keeps the defaults explicit. Opening a link resets omitted visual settings to their link defaults instead of inheriting settings from the viewer already open. Dedicated kaleidoscope modules still require the kaleidoscope effect to be on.
