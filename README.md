# OmaFocus Room

A Flow-inspired, local-first focus workspace for [Omarchy](https://omarchy.org/):
a floating or full-screen focus room with a Total Timer, Pomodoro, exact study
stats, nested tasks, daily habits, an offline ambient music mixer (plus optional
YouTube live/video links), app/site blocking, appearance controls, and a hard
commitment mode.

![OmaFocus Room](preview.png)

The core works entirely on your machine: no accounts, no telemetry, no bundled
network client, and no extra packages beyond what Omarchy already ships
(`python3`, `mpv`, Quickshell/Hyprland). The only network activity is what you
explicitly add: custom YouTube links are played through `mpv`'s `yt-dlp`
integration (the `yt-dlp` package is already installed here; local loops and
every timer/blocking feature keep working without it).

## What is in it

- **Large floating card, not forced full screen** - the room opens as a
  centered window with a **Full screen** button that toggles a persisted
  full-screen layout; `Esc` or `Hide` closes it.
- **Total Timer main page** - shows **today's study total** and the current
  **day reset time (`Day resets at HH:MM`)**, continuing from the day's
  accumulated time and counting up while running with no hidden target or
  auto-stop. `Space` starts or stops and saves the current segment to Stats;
  the total stays visible until the next day rollover.
- **Configurable day rollover and goal** - Settings edits the daily goal in
  hours/minutes and the time of day when today's total and daily stats reset
  (logical-day tracking across midnight/reset boundaries). The rollover time is
  shown on the Timer page and updates live.
- **Pomodoro mode inside Total Timer** - Classic 25/5, Deep Work 50/10 or Exam
  Sprint 45/10 cycles and breaks on the same timer page. `Space` pauses/resumes;
  the **Reset** pill (or `R`) restarts the whole Pomodoro cycle: focus phase,
  full duration, idle, cleared cycle dots, with a visible "Pomodoro reset to
  25:00" notice. It never touches study stats, and Reset is hidden and not
  advertised in Total Timer.
- **Minimal top navigation** - Timer, Stats, Ambient, Tasks, Habits and Settings,
  with a persistent shortcut footer that updates for the active page. Every
  page is reachable with `Ctrl+1`–`Ctrl+6`.
- **Stats with mini-month heatmaps** - day cards, full-width week bars, a large
  month heatmap with summary/top days, and a 12-month year grid where every
  month tile contains a mini calendar heatmap. Click a month tile or select it
  with the arrow keys and press `Enter` to open that month.
- **Equal-loudness ambient card grid** - 16 bundled offline loops (rainstorm,
  thunderstorm, ocean, stream, forest, birds, wind, summer night, wind chimes,
  fireplace, cafe, boat, piano, guitar, lofi study, lofi night) normalized to
  -21 LUFS with peak limiting. Cards stay in a stable order; click a card to
  toggle, drag its bar for volume, or use the keyboard: arrows move selection,
  `Shift+↑/↓` or `+/-` adjust the selected volume, `Enter` toggles, `Del` removes.
  `A` focuses the link field to add a YouTube live/video URL (up to 8; shown as
  `YouTube · online`); invalid, duplicate and full-list links get specific
  messages, and a stream that fails or stops resets its card to off and shows
  the error (trying it again clears the error and retries).
  `M` toggles Sound, `S` stops all audio, and `R` restores removed built-ins;
  removed custom links are deleted. Master volume, auto-start with focus, and
  **Stop all audio** live in the header. Sources/credits are in
  [`SOUNDS_ATTRIBUTION.md`](SOUNDS_ATTRIBUTION.md).
- **Timer and ambient audio are independent** - pausing, stopping or finishing
  the timer never pauses or stops sounds. Audio starts when you use its own
  controls, or on entering an active focus session if **Start sounds with
  sessions** is enabled; **Stop all audio** stops it and turns the master off
  until you start it again. Volume changes (local loops and custom streams)
  are applied through mpv's IPC socket so playback keeps running smoothly
  without restarting the sound while dragging or pressing volume controls.
- **Real cava-style equalizer** - a centered, mirrored 24-band audio spectrum
  (48 bars) sits inside the Timer ring and in the commitment hero. It reacts to
  the actual audio output while sounds are playing (captured from PipeWire/Pulse
  monitor by the audio helper, using `parec`), not a fake animation; when silent
  or capture is unavailable it rests flat, and reduced-motion renders a static
  baseline.
- **Appearance and visualizer** - defaults follow the active Omarchy theme;
  Settings adds a **Theme** choice (`Omarchy` or **Liquid Glass**), accent
  (`Omarchy accent`, `Warning`, `Urgent`, or a validated custom hex),
  background glow, surface opacity, visualizer intensity, an **EQ visualizer
  during timer / commitment** toggle (on by default; respects reduced motion,
  stops when idle/hidden, low frame rate) and **Reset appearance**.
- **Liquid Glass theme** - an optional in-plugin macOS Tahoe-style appearance:
  genuinely transparent low-alpha glass surfaces that show the live desktop
  (wallpaper and windows) beneath, blurred/refracted by Hyprland's layer blur
  (`acrylic` variant recommended below), with transparent specular sheen,
  iridescent lens edges, bright rims, capsule buttons, macOS system blue accent
  (`#0A84FF` dark / `#007AFF` light), Apple system red/yellow semantics, and
  Liberation Sans typography (the installed SF-like sans fallback; icon glyphs
  keep the Nerd Font). It never paints a fake wallpaper: the real content under
  the window is what you see through the glass. It follows the active
  light/dark theme, works in every view and the commitment console, and
  respects reduced motion. No new packages, fonts, or network access.
- **Editable tasks and habits** - tasks and habits can be renamed inline with
  Edit / Save / Cancel (Enter saves, Esc cancels) as well as added, completed
  and deleted. Tasks stay nested; `S` on a selected task starts a new subtask
  under it; including editing replaces the old text (no accidental append), and
  only `Del` deletes (not `Backspace`). Full keyboard navigation is available on
  every page, and Settings supports `Tab`/`Shift+Tab` focus traversal with
  visible focus rings, automatic scrolling to the focused control,
  `Enter`/`Space` activation, spinner keys, arrow-key sliders, validated custom
  accent Save, and inline invalid/duplicate domain feedback.
- **Smooth trackpad scrolling** - every scrollable view uses Omarchy's shared
  `WheelScroll` handler (`Style.touchpadScrollFactor`, 3×), so touchpad gestures
  and mouse wheels travel a useful distance without changing volumes.
- **Flexible commitment mode** - arm it before starting or while already
  running, including open-ended Total Timer with no target. While committed the
  room is locked behind exclusive shields and `ShortcutInhibitor`, but the
  lock itself is a focus console: plain `Space` pauses/saves Total Timer (or
  pauses/resumes Pomodoro), the centered hero shows elapsed/remaining time,
  the live cava spectrum, current task and hold-Esc progress, and you can still
  manage **Tasks** (click or drag a task onto the centered **Current Task**
  card to make it current, tick off, edit, add) and **Ambient** sound
  (mute/unmute, master volume, toggle/change sounds, adjust selected volume)
  from its panels. The full-screen shields use an ignored exclusive zone so the
  top bar can never clip or reserve part of the lock; volume changes apply live
  through mpv IPC without cutting the ambient loop. `Tab` switches panels;
  every action is keyboard accessible.
  Modified shortcuts such as `SUPER+SPACE` are swallowed without acting. Hold
  plain `Esc` for **10 seconds** to end commitment; time is always credited to
  Stats (abandoned time is marked abandoned, never lost). DND/app/site blocking
  follow the focus session; DND is restored after focus.
- **Break screen** - optional full-screen break overlay on every monitor; plain
  `Esc` dismisses it, plain `Space` starts/pauses the break.
- **Theme-native and private** - default colors come from Omarchy theme roles
  (Liquid Glass is an explicit opt-in palette); every text element is plain
  text, state is written atomically with `0700`/`0600` permissions and never on
  timer ticks. Legacy unreadable settings files are ignored rather than
  permanently disabling saves.

## Install

Requires Omarchy 4.6 or newer with Quickshell and Hyprland. `python3`, `mpv` and
`parec` are already installed on Omarchy. The bundled offline loops work without
`yt-dlp`; add YouTube links only if `mpv` can use `yt-dlp` (already present on
this machine; `pacman -S yt-dlp` elsewhere if missing). The audio-reactive
equalizer captures the default PipeWire/Pulse output monitor via `parec`; if
capture is unavailable it rests flat rather than showing fake motion.

```bash
omarchy plugin add https://github.com/thepathless/omafocus.git --enable
```

Or from this checkout, copy as a real directory (symlinked plugin folders fail
validation) and enable it:

```bash
omarchy plugin remove thepathless.omafocus --yes 2>/dev/null || true
cp -r ~/Work/Plugins/OmaFocus ~/.config/omarchy/plugins/thepathless.omafocus
rm -f ~/.config/omarchy/plugins/thepathless.omafocus/AGENTS.md
omarchy plugin enable thepathless.omafocus --section right
```

Open the room from the bar icon, or:

```bash
omarchy-shell shell toggle thepathless.omafocus '{}'
```

Optional keybind in `~/.config/hypr/bindings.lua`:

```lua
o.bind("SUPER + F", "OmaFocus", "omarchy-shell shell toggle thepathless.omafocus '{}'")
```

### Liquid Glass: real desktop blur/refraction

The Liquid Glass theme is transparent on its own, but Hyprland must be told to
blur the actual desktop behind OmaFocus's layer-shell surfaces. On Omarchy 4.6
(Hyprland 0.57+) add these two layer rules to `~/.config/hypr/bindings.lua`
(exact namespace names; `ignore_alpha = 0.08` blurs only the glass pixels, not
the transparent margins of the full-screen layer):

```lua
hl.layer_rule({ match = { namespace = "thepathless-omafocus" }, blur = true, ignore_alpha = 0.08 })
hl.layer_rule({ match = { namespace = "thepathless-omafocus-shield" }, blur = true, ignore_alpha = 0.08 })
```

For macOS-style lensing/refraction instead of plain frosted blur, enable
Hyprland 0.57's built-in `acrylic` blur variant. Append this to the end of
`~/.config/hypr/hyprland.lua` (after the Omarchy toggles, so it is not
overwritten by Glassy defaults) and reload Hyprland:

```lua
hl.config({
  decoration = {
    blur = {
      enabled = true,
      variant = "acrylic",
      acrylic = { clarity = 0.35, refraction = 30, bulb = 64, aberration = 0.03 },
    },
  },
})
```

`acrylic` is a global Hyprland blur style, so it also affects other blurred
surfaces (for example the Glassy bar/dock); set `variant = "kawase"` to return
to plain blur. Both settings are optional for the theme to render—they are
what make the desktop underneath the glass genuinely blurred and refractive.
Remove the layer rules or add `blur = false` to turn blur off for OmaFocus. The
full macOS desktop restyle found in research (menu bar, dock, icons, SF Pro,
hyprglass lensing) is a separate system-wide project (see
`docs/project/research-2026-12-19-liquid-glass.md`).

### Optional: site blocking helper

Site blocking needs one root-owned helper. Install it once in a visible
terminal (the plugin itself never elevates files from its checkout):

```bash
sudo install -o root -g root -m 755 \
  ~/.config/omarchy/plugins/thepathless.omafocus/bin/omafocus-hosts \
  /usr/local/bin/omafocus-hosts
```

The Settings view shows this exact command when the helper is missing. The
plugin invokes the installed helper through `/usr/bin/timeout 120 /usr/bin/pkexec`
when a site block must be applied or cleared: at focus start/end, when the site
list changes while focus is active, and for stale-marker recovery. Pausing focus
keeps the block active; breaks and finishing/abandoning clear it. Each such
change prompts through polkit unless your system already authorizes it. Without
the helper, everything else works.

## Controls

Every page shows its current shortcut hints along the bottom edge.

| Key / control | Action |
| --- | --- |
| Click bar icon | Open / close the focus card |
| `Space` | Start/stop and save Total Timer (continues today's total) or pause/resume Pomodoro; works on any page unless a control/text field has focus |
| Click the clock | Same as `Space` |
| `M` / `1` `2` `3` | Switch Total Timer/Pomodoro (idle) / choose a Pomodoro preset (idle) |
| `R` | Reset Pomodoro to focus/idle, full duration and cleared cycle dots (Pomodoro only; never discards study time) |
| `C` | Arm or toggle commitment before starting / while running |
| `F` | Toggle the large card / full-screen layout |
| `Ctrl+1`–`Ctrl+6` | Jump to Timer, Stats, Ambient, Tasks, Habits or Settings from any page |
| `Esc` or `Hide` | Hide the card; the timer keeps running (armed-but-not-started commitment disarms) |
| Ambient cards | Arrows select (row-aware), `Shift+↑/↓` or `+/-` volume ±5, `Enter` toggle, `Del` remove, `A` add YouTube link, `M` Sound on/off, `S` Stop all audio, `R` restore removed; click card toggles, drag bar sets volume |
| Stats | `1`–`4` or `←/→` tabs, `↑/↓` month, Year: arrows select month, `Enter` opens it |
| Tasks | `↑/↓` select, `Enter` done, `E` edit, `N` new, `S` subtask, `Del` remove; inline `Enter` saves / `Esc` cancels |
| Habits | `↑/↓` select, `Enter` toggle today, `E` edit, `N` new, `Del` remove |
| Settings | `↑/↓` scroll, `Tab`/`Shift+Tab` move between controls (auto-scrolls into view), `Enter`/`Space` toggle, arrows/PageUp/PageDown/Home/End adjust sliders and spinners; focus fields and type normally |
| Commitment console | `Tab` switch Tasks/Ambient · `↑/↓` select · `Enter` tick task / toggle sound · `T` set current task · `N` add task · `E` edit task · `M` mute/unmute sound · `+/-` or `Shift+↑/↓` selected sound volume · `Space` pause/save or pause/resume timer · hold `Esc` 10 s to end commitment; mouse clicks on checkboxes/rows/sound chips/buttons work too |
| Break screen `Esc` / `Space` | Dismiss the break screen / start or pause break |

## Commitment mode: what it locks and what it cannot

Arm **Commitment** before starting, or while the timer is already running. It does
not need a fixed target; it stays locked for as long as you keep it and ends only
through the deliberate hold-to-end gesture (or a Pomodoro focus phase ending).
While committed:

- the room cannot be hidden or closed from the plugin; `Space` pauses/saves Total Timer (keeping the lock) or pauses/resumes Pomodoro;
- full-screen exclusive-keyboard shields cover every monitor;
- Quickshell `ShortcutInhibitor` tells Hyprland to ignore keybinds while the
  focused shield owns the keyboard, including `SUPER + SPACE` (omacast);
- newly opened windows are closed or moved to `special:minimized`;
- notifications are silenced (DND) and configured sites/apps are blocked;
- the Task panel lets you tick off tasks, set/change the current task, rename or
  add tasks; the Ambient panel lets you mute/unmute, change master volume,
  toggle or change sounds and adjust the selected sound volume;
- the cava spectrum stays centered under the timer and reacts to real output
  audio (when sounds are playing).

**Honest limits:** this is a hard lock *inside Hyprland while the shell is
alive*. A normal Wayland app cannot block TTY switching (`Ctrl+Alt+F*`), another
TTY/SSH, root, the power button, or compositor binds explicitly flagged
`dont_inhibit` in a user's config. If the shell crashes, the inhibitor disappears
and the lock releases; the timer keeps running from its saved state and the
service re-engages the lock on shell restart if a committed session is still
running. A deliberate 10-second `Esc` hold ends the commitment; elapsed time is
kept in Stats as abandoned and a Pomodoro cycle is not counted.

## Site blocking: friction, not a firewall

The helper writes a marked block in `/etc/hosts` (IPv4 `0.0.0.0` and IPv6 `::`
entries for each domain and `www.` variant, up to 200 domains). It preserves all
other bytes and refuses a damaged marker block.

- It blocks hostnames, not URLs or wildcards; subdomains must be listed.
- Browser Secure DNS/DNS-over-HTTPS, VPNs, proxies or cached DNS can bypass it.
- On a crash or cancellation, the next service start checks for a stale marker
  and clears it (via pkexec) while the helper is installed. Removing the plugin
  does not remove the root helper or an active marker; clear it first as shown
  below (if the helper is already gone, delete the lines between the two
  `thepathless.omafocus` marker lines in `/etc/hosts` manually).

## Storage and privacy

- State: `~/.local/state/omafocus/state.json` (private `0700` directory, `0600`
  file, single JSON document, schema v2). Writes are atomic via the small
  descriptor-validated Python helper `bin/omafocus-state`; no per-second writes.
  New settings normalize with defaults, so existing tasks, habits, sessions and
  sound volumes survive plugin updates.
- Migration: v0.1 `~/.config/omarchy/omafocus.json` is read safely once and
  written to the new path. The old file is left untouched for you to delete.
- Audio helper: `bin/omafocus-audio` runs one supervised `/usr/bin/mpv` process
  per active sound; local loops use `--loop-file=inf`, custom YouTube links use
  canonical watch URLs with `--ytdl=yes`, and every player keeps a private IPC
  socket so volume/master changes update live without restarting audio
  (pending updates retry until the socket is ready). Its stdin is tied to the
  service so a shell crash stops audio (stale processes from a killed helper
  are reaped on next start).
- No learning, no telemetry, no credentials, no cloud sync, and no plugin
  network calls. Added YouTube links are played online by `mpv`/`yt-dlp`.

## Update / remove

```bash
omarchy plugin update thepathless.omafocus
```

To remove cleanly, finish any focus session first (so the site block is cleared),
then:

```bash
# if a site block might still be active:
sudo /usr/local/bin/omafocus-hosts --clear 2>/dev/null || true
sudo rm -f /usr/local/bin/omafocus-hosts
omarchy plugin remove thepathless.omafocus --yes
rm -f ~/.local/state/omafocus/state.json
rmdir ~/.local/state/omafocus 2>/dev/null || true
rm -f ~/.config/omarchy/omafocus.json   # optional old v0.1 file
```

State survives plugin removal unless you delete the files above. The installed
root helper also survives removal unless you run the `sudo rm` line. No daemon
or systemd unit is installed.

## Development

```bash
node --test tests/model.test.mjs tests/qa.test.mjs
PYTHONDONTWRITEBYTECODE=1 python3 -m unittest tests/test_state_helper.py tests/test_audio_helper.py tests/test_hosts_helper.py
omarchy plugin validate .
omarchy agent look plugin . --out /tmp/omafocus-bar.png
```

The site-block helper is tested unprivileged against patched temporary copies;
it never modifies `/etc/hosts` during tests. Bundled audio attribution is in
[`SOUNDS_ATTRIBUTION.md`](SOUNDS_ATTRIBUTION.md). Design research and hardening
evidence live in [`docs/project/`](docs/project/).

## License

MIT - see [LICENSE](LICENSE). Copyright (c) 2026 thepathless. Bundled ambient
recordings keep their own licenses (see `SOUNDS_ATTRIBUTION.md`).
