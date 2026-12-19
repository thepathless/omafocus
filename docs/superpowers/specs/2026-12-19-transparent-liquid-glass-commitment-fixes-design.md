# Transparent Liquid Glass, commitment fixes and journal research (2026-12-19)

## Request

Follow-up after 0.3.0 testing: make the macOS Liquid Glass appearance genuinely
transparent over the real desktop with a proper glass effect (no fake painted
background), let the active task change by drag-and-drop in commitment mode,
make commitment truly full-screen (top bar no longer clips/reserves part of the
lock), and stop ambient volume changes cutting audio off. Also research a
journal tab with Hex dictation and exam personalization (idea/spec only for
now).

## Approaches considered

### Glass

- **A. Internal painted backdrop** (first draft): draw color fields/caustics in
  a QML Canvas inside the card. Rejected: it is a shortcut, hides the real
  desktop, and cannot show the user's actual wallpaper/windows beneath.
- **B. Third-party glass plugin** (`hyprglass` via Omaglass, or `hyprliquid`):
  real lens shaders, but requires compiling against the exact Hyprland ABI and
  system-level configuration/packages; out of scope for the plugin and adds a
  dependency.
- **C. Native transparent layer surface + Hyprland 0.57 blur** (chosen):
  low-alpha glass tints in QML, no painted backdrop, two exact-namespace
  Hyprland layer rules (`blur = true`, `ignore_alpha = 0.08`) for
  `thepathless-omafocus` and `thepathless-omafocus-shield`, plus Hyprland's
  built-in `decoration.blur.variant = "acrylic"` (0.57.2) for lens
  refraction/chromatic edges (fallback `kawase` works too). `GlassSheen` adds
  only transparent specular/iridescent finish. Palette uses Omaglass/Apple
  system colors in `Theme.js`, Liberation Sans for UI text, Nerd Font for icon
  glyphs. README documents the Hyprland config; the machine's live config gets
  the rules with a backup and `hyprctl reload`/`configerrors` verification.

### Commitment fixes

- **Top clipping:** `PanelWindow` shields previously used the default exclusive
  zone, so the Omarchy bar's top reservation pushed the surface down/clipped it.
  Set `exclusionMode: ExclusionMode.Ignore` on every per-monitor shield; verified
  with a fake Top-layer bar that the shield layer covers `0 0 1920 1080`.
- **Current task change:** add explicit drag threshold state on `LockController`
  (`beginTaskDrag`/`updateTaskDrag`/`finishTaskDrag`, screen-scoped ghost and
  drop highlight) and release onto the centered Current Task card to call
  `Service.setTask`. Plain row click still sets current task; dropping outside
  does nothing.
- **Volume cutoff:** previously local loops were restarted for volume changes
  (audible gap). Every mpv player now gets a private `--input-ipc-server`, live
  `set_property volume` updates keep the same PID, pending retries run in the
  helper select loop (50 ms cadence while pending), and `AudioController` uses a
  coalescing 60 ms debounce. Unit + run-loop tests cover no-restart retries.

### Journal (research only)

Research notes and a phased proposal live in
`docs/project/research-2026-12-19-journal.md`: local Markdown day files via a
bounded helper, calm single-day editor with timeline/calendar, mood/tags, Hex
dictation through `hex dictation start` / `stop --print`, optional local
exam-metric insights, and an explicit opt-in OpenCode bridge. Not implemented
until the user chooses storage/fields/privacy/AI behavior.

## Addendum (0.4.1, after user feedback)

- Do not change global Hyprland blur variant; keep only the two OmaFocus layer
  rules so the Omarchy bar/dock/menus keep their normal look. Liquid Glass
  uses Omarchy's existing blur for OmaFocus layers.
- Do not alter corners, radii or control geometry; preserve original card,
  panel, input, button and nav shapes.
- Keep accent/warning/urgent/selection colors on the active Omarchy theme;
  only the neutral glass material/typography changes.
