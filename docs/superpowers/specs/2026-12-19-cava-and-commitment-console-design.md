# Cava visualizer and commitment console design

Date: 2026-12-19
Status: approved by user request (implemented inline)

## Intent

Fix the timer visualizer so it is centered and reacts to the music the user
hears (cava-style vertical bars, not a radial animation), and make commitment
mode usable without weakening the lock:

- pause, mute, change or adjust ambient sounds while committed;
- see the task list/current task while committed and tick off, change/focus,
  edit or add tasks.

## Chosen approach

- **Real audio spectrum:** `bin/omafocus-audio` gains an opt-in `--spectrum`
  mode used by `AudioController`. While at least one sound is active it runs
  `parec` on `@DEFAULT_MONITOR@` (PCM 16 kHz mono), computes a 24-band
  log-frequency FFT in pure Python, smooths attacks/decays and writes small
  `{"spectrum":[0..100,...]}` JSON lines to stdout. Capture stops when no
  sound is active or the helper exits. If `parec` is unavailable/fails, no
  fake animation is generated; bars stay at baseline. Pure Python keeps the
  helper stdlib-only under `python3 -I -S`.
- **Centered cava component:** `components/EqVisualizer.qml` becomes a
  centered mirrored horizontal bar equalizer (bass in the center, highs out,
  symmetric 48 bars from 24 bands). It draws from real bands, smooths between
  helper frames at 30 fps, respects `Style.reduceMotion` by showing static
  baseline bars, and is mounted explicitly centered in the Timer room ring and
  in the commitment hero—no more card-center radial tick ring.
- **Commitment console:** `controllers/LockController.qml` keeps the
  exclusive-keyboard shield, `ShortcutInhibitor`, plain-Space timer
  pause/resume and hold-Esc abandon. Beside the centered hero (state, big
  timer, centered cava, current task, hold-Esc progress) it adds two focused
  panels:
  - **Tasks:** visible task list with checkbox (tick off), row click/T to set
    the current session task, E to rename inline, N/input to add, current
    task highlighted.
  - **Ambient:** master mute/volume and a compact grid of built-in/custom
    sounds; click or Enter toggles a sound, arrows select, M mutes, +/-/Shift
    arrows adjust selected volume. Changes use existing Service APIs and
    persist in state.
  - Keyboard: `Tab` switches Tasks/Ambient; lock key handler stays exclusive.
    Inline add/edit inputs handle Esc press/release through the same hold-Esc
    logic so the lock can always be released by holding Esc. Focus returns to
    the key catcher after actions.
- **Translations/tests/docs:** add English strings for the lock controls,
  update QA static assertions, add audio helper spectrum tests, update
  technical/audit/hardening/history and previews.

## Non-goals

- No new runtime packages (`cava` is not installed; no network/telemetry).
- No weakening of commitment: no view switching, no hide/close, no timer reset
  or disarm other than hold-Esc.
- No fake visualizer motion when no audio capture is available.
