# OmaFocus Room

A whole-screen focus room for [Omarchy](https://omarchy.org/) — a theme-native Pomodoro timer, deep-work presets, session momentum and a quiet bar timer.

![OmaFocus Room](preview.png)

OmaFocus pairs a tiny bar widget (when you are in a session or paused) with a full-screen focus room summoned from the bar. It is built with Omarchy's own `qs.Ui` and theme roles; there are no hardcoded colors and every text element is plain text.

## Why it is different

Most Pomodoro plugins are another dropdown in the bar. OmaFocus gives you a **room**: a calm full-screen surface with a giant progress ring, your session intention, cycle dots, today's focus minutes and one-click controls. Hiding the room with `Esc` keeps the timer running in the bar.

- **Theme-native** — every surface, ring, glow and control follows Omarchy's foreground, background, accent and warning roles.
- **Focus / short break / long break** — classic 25/5, deep work 50/10 and exam sprint 45/10 presets; the fourth focus session (or third for Deep Work) earns a long break.
- **Intention field** — name the thing you are focusing on; it is saved with the session.
- **Auto-start** — optionally roll straight into the next phase when a timer ends.
- **Quiet by design** — no network calls, no background processes, no extra packages; one timer runs only while a session is active.
- **Shared state** — the bar widget and overlay read the same small JSON file at `~/.config/omarchy/omafocus.json`.

## Install

Requirements: Omarchy 4.6 or newer (Quickshell / Qt 6.11). No external dependencies or extra packages are needed.

```bash
omarchy plugin add https://github.com/thepathless/omafocus.git --enable --yes
```

Or copy the folder into `~/.config/omarchy/plugins/thepathless.omafocus` (a real directory; symlinks fail validation) and enable it:

```bash
omarchy plugin enable thepathless.omafocus --section right
```

Open the focus room with the bar icon, or from a shell:

```bash
omarchy-shell shell toggle thepathless.omafocus '{}'
```

Add a keybind in `~/.config/hypr/bindings.lua`:

```lua
o.bind("SUPER + F", "OmaFocus", "omarchy-shell shell toggle thepathless.omafocus '{}'")
```

## Remove

```bash
omarchy plugin remove thepathless.omafocus --yes
```

If you also want to clear the saved session and statistics:

```bash
rm -f ~/.config/omarchy/omafocus.json
```

## Controls in the room

| Key / control | Action |
| --- | --- |
| Click bar timer | Open / close the focus room |
| `Space` or Begin/Pause | Start, pause or resume the session |
| `R` or Reset | Reset the current phase to full duration |
| `S` or Skip | Move to the next phase without counting the skipped focus |
| `1`–`3` preset chips | Switch preset while not running |
| Auto-start button | Toggle auto-start for the next phase |
| `Esc` or Hide | Hide the room; the timer keeps running |
| Task field | Type your intention; Enter commits it |

## State

`~/.config/omarchy/omafocus.json` stores the preset, phase, status, remaining seconds, `endsAt` timestamp, today's sessions/focus seconds, task and auto-start preference. The timer is derived from `endsAt`, so it stays honest across shell reloads and laptop sleep. No personal data leaves the machine.

## Development

```bash
node --test tests/*.test.mjs
omarchy plugin validate .
omarchy agent look plugin . --out /tmp/omafocus-bar.png
```

## License

MIT — see [LICENSE](LICENSE). Copyright © 2026 thepathless.
