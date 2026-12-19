# Liquid Glass appearance research (2026-12-19)

## Sources checked

- Apple, WWDC 2025 "Meet Liquid Glass": lensing/refraction of the content behind
  glass rather than only scattering it, specular highlight, shadow, adaptive
  light/dark behavior, and restraint (do not use glass on every surface).
  <https://developer.apple.com/videos/play/wwdc2025/219/>
- CSS-Tricks, "Getting Clarity on Apple's Liquid Glass" (2025-07-17): notes the
  highlight/shadow/illumination layers, `backdrop-filter` and SVG displacement
  experiments, and the contrast/accessibility caveat on busy backgrounds.
  <https://css-tricks.com/getting-clarity-on-apples-liquid-glass/>
- `lucasromerodb/liquid-glass-effect-macos` (GitHub, MIT): a pure CSS/SVG
  recreation with three layers: distorted backdrop, translucent tint, and inner
  specular highlights (`inset 2px 2px ... rgba(255,255,255,0.5)` plus a second
  opposite corner highlight). <https://github.com/lucasromerodb/liquid-glass-effect-macos>
- `dotneteeer/omaglass` (GitHub, MIT): macOS Golden Gate/Omarchy 4 Liquid Glass
  layer built on `hyprglass`; its Omaglass Night and Omaglass Light `colors.toml`
  palettes supplied the macOS system colors adopted here (dark accent
  `#0a84ff`, light accent `#007aff`, foreground `#f5f5f7` / `#1d1d1f`, system
  red/yellow, near-black / light gray backgrounds). It also documents that a
  full desktop restyle needs packages, SF Pro/MacTahoe assets, root changes to
  `/usr/share/omarchy`, and hyprglass built against Hyprland's ABI.
  <https://github.com/dotneteeer/omaglass>
- `polyv0x/hyprliquid` (GitHub): another native glass plugin using GLSL lens
  shaders, available as a Hyprland plugin; requires building against the exact
  compositor ABI. Not adopted—Hyprland 0.57 already ships a native blur variant
  with acrylic refraction without another compiled dependency.
- Reddit/web searches pointed to the same CSS/SVG refraction recipes and
  accessibility warnings (for example the `r/webdev` thread cited in
  `joe-bell/skills`'s apple-web-app source notes); the concrete implementation
  guidance came from the repos and Hyprland documentation above.
- Hyprland 0.57.2 wiki, Config options (Blur variants) and Layer rules:
  `decoration.blur.variant` supports `kawase` (default), `frost`, `ripple`,
  `drops`, `water`, `fluid_jar`, `prism`, `heat_shimmer`, `acrylic`, `aurora`,
  and `haze`; `acrylic` is "similar to liquid glass" and exposes `aberration`,
  `bulb`, `clarity`, `refraction`, and `tint`. Layer rules add
  `blur = true` and `ignore_alpha` (blur only pixels above the alpha threshold).
  <https://wiki.hypr.land/0.57.0/configuring/core/config-options/>
  <https://wiki.hypr.land/0.57.0/configuring/core/rules/layer-rules/>
- Local Hyprland headers/shaders installed with 0.57.2 confirm the acrylic
  finish shader (lens displacement, chromatic aberration, Fresnel transmission,
  edge highlight) and the 0.57 `hl.config` / `hl.layer_rule` Lua API
  (`/usr/include/hyprland/src/render/shaders/acrylicfinish.frag.inc`,
  `/usr/share/hypr/stubs/hl.meta.lua`).

## What was built in OmaFocus 0.4.0

The first draft painted an internal blue/indigo color-field canvas to fake a
wallpaper behind the card. That was rejected as a shortcut because it did not
show the user's real desktop and looked wrong over real windows.

The shipped implementation is truly transparent:

1. **Real desktop through the glass.** In Liquid Glass mode the overlay window
   background is a low-alpha scrim and the card/shield fill is a low-alpha tint
   (`Service.glassCardColor` / `glassShieldColor`, driven by the Appearance
   opacity slider). The previous opaque color-field canvas was deleted. The
   actual wallpaper and windows behind the Wayland layer stay visible through
   the surface.
2. **Compositor blur/refraction.** Two layer rules enable Hyprland blur for the
   plugin's own namespaces (`thepathless-omafocus` and
   `thepathless-omafocus-shield`) with `ignore_alpha = 0.08`, so the transparent
   full-screen margins are not blurred while the glass areas are. On Hyprland
   0.57+ the documented setup enables the native `acrylic` blur variant with
   `clarity = 0.35`, `refraction = 30`, `bulb = 64`, `aberration = 0.03`;
   `kawase` remains a fallback for older/plain setups. Verified in an isolated
   nested Hyprland over a checkerboard test wallpaper: the checkerboard behind
   the card turns into soft frosted color and the same overlay changes color
   when the wallpaper beneath changes; without the rule the same surface is
   sharply transparent, proving the desktop itself is being sampled.
3. **Glass finish in QML.** `components/GlassSheen.qml` only paints transparent
   specular light from the upper-left, inner lower-right depth, thin
   spectral/iridescent rim curves, and a top rim highlight. It has no opaque
   background fill and therefore cannot fake the backdrop.
4. **macOS palette and typography.** `Theme.js` holds dark/light system palettes
   based on the Omaglass/Apple system colors; Service derives translucent
   surfaces, semantic red/yellow, panel borders, selection text and the
   `Liberation Sans` UI font (available locally; icon glyphs keep the Nerd
   Font). Capsule buttons, rounded glass panels, centered timer ring and
   equalizer stay intact in every view and in the commitment console.

## Honest limits

- Wayland clients cannot sample pixels behind themselves. Without the two
  Hyprland layer rules the Liquid Glass theme is still transparent (desktop
  visible) but not blurred; the README/config setup is required for frosted
  refraction.
- Hyprland's `acrylic` variant is a global blur style, not per layer, so the
  recommended config also changes other blurred surfaces (glassy bar/dock).
  The plugin itself adds no config edits at runtime; the user's live config is
  changed only with a backup and `hyprctl reload`/`configerrors` verification.
- This is compositor-side blur/refraction, not Apple's hardware/environment
  light sampling; a full macOS desktop restyle (menu bar, dock, icons, dynamic
  wallpapers, hyprglass) remains the separate Omaglass project, intentionally
  not bundled into OmaFocus.


## Correction after live user feedback (0.4.1)

The first 0.4.0 deployment enabled the global `decoration.blur.variant =
"acrylic"` setting and rounded/capsule shapes plus macOS blue palette. On the
live desktop that also turned the Omarchy bar and dock into a macOS-style
acrylic look, over-rounded the OmaFocus panels/buttons, and replaced the user's
Omarchy coral accent with system blue. Those were unrequested side effects.

0.4.1 fixes them:
- Live Hyprland config was restored from backup and now carries only the two
  OmaFocus namespace layer rules (`blur = true, ignore_alpha = 0.08`);
  `decoration.blur.variant` is back to Omarchy's default (`0`/`kawase`), so
  the bar/dock/menus look normal while OmaFocus still gets real desktop blur.
- `Theme.js` now holds neutral glass fills only; Service accent, warning,
  urgent, selection and control colors all use the active Omarchy theme
  roles again. `GlassSheen` uses `Service.accentColor` for its rim highlights.
- All Liquid Glass radius/pill/nav-pill overrides were removed; the card,
  panels, inputs and buttons keep the original Omarchy/OmaFocus geometry and
  corners, and the active nav item is the original underline again.
- Preview refreshed with the coral Omarchy accent and original corners.
