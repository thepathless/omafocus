# AGENTS.md — OmaFocus technical facts

## What this repository is

OmaFocus Room (`thepathless.omafocus`) is a third-party Omarchy plugin written in QML for Quickshell. It has two entry points:

- `BarWidget.qml` — a compact bar timer that opens the focus room.
- `FocusOverlay.qml` — a full-screen `OverlayWindow` focus room with timer, presets, task intention, cycle dots and settings.

Marketplace ID collision: `omafocus`, `jvb.omafocus` and `io.github.xshubhamg.omafocus` already exist in the Omarchy catalog, so this plugin uses `thepathless.omafocus`.

## Files

| File | Role |
| --- | --- |
| `manifest.json` | `bar-widget` + `overlay`, `keepLoaded: true`, ID `thepathless.omafocus`. |
| `Model.js` | Pure `.pragma library` state machine: presets, phases, timer, day stats, sanitization. |
| `BarWidget.qml` | Reads `~/.config/omarchy/omafocus.json`; displays timer; calls `root.bar.shell.toggle`. |
| `FocusOverlay.qml` | Owns/writes state file, runs the 1s timer only while running, renders the focus room, sends completion notification. |
| `i18n/en.json` | English catalog; other languages fall back to English. |
| `tests/model.test.mjs` | Model behavior tests. |
| `tests/qa.test.mjs` | Manifest, plain-text, no-hex, animation-duration, translation-key and state-file checks. |
| `docs/project/` | Memo (draft), history, hardening table. |

## Runtime facts

- `state` collides with QQuickItem's built-in `state`; the plugin's session object is named `session`.
- All `Text` elements set `textFormat: Text.PlainText` (QA-enforced).
- All animation durations use `Style.duration(ms)` (QA-enforced); no hardcoded hex palette in QML (QA-enforced).
- State file path: `~/.config/omarchy/omafocus.json`; `FileView` with `atomicWrites` and a 250ms save cooldown avoids reload echoes.
- The timer is derived from `endsAt` epoch ms; state is written only on actions/transitions, never every second.
- Phase completion increments `completedSessions` / `todaySessions` / `todayFocusSec` only for `focus`, then moves to short/long break; long break every `longEvery` focus sessions (preset: classic 4, deep 3, exam 4).
- Notification uses `Quickshell.execDetached([omarchyPath + "/bin/omarchy-notification-send", title, body])`.
- `Omarchy` daily stats reset when local date key changes; `completedSessions` persists.
- Overlay `open(payload)`/`close()`/`opened` contract matches shell panel loader; `Esc` hides via `shell.hide(pluginId)`.

## Commands

```bash
cd ~/Work/Plugins/OmaFocus
node --test tests/*.test.mjs
omarchy plugin validate .
omarchy agent look plugin . --out /tmp/omafocus-bar.png
```

Install as a real directory (not symlink):

```bash
rm -rf ~/.config/omarchy/plugins/thepathless.omafocus
cp -r ~/Work/Plugins/OmaFocus ~/.config/omarchy/plugins/thepathless.omafocus
omarchy-shell shell reloadPlugins
omarchy bar put thepathless.omafocus --section right
```

## Boundaries

- Never edit `/usr/share/omarchy/`; read it for API reference only.
- Keep the plugin dependency-free: no network calls, no new packages, no background processes.
- Do not write the state file on every timer tick; write only on state transitions.
- Do not send the plugin to the marketplace as `omafocus`; keep the unique `thepathless.omafocus` ID.
