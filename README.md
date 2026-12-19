# OmaFocus Room

A Flow-inspired, local-first focus workspace for [Omarchy](https://omarchy.org/):
a floating or full-screen focus room with a Total Timer, Pomodoro, exact study
stats, nested tasks, daily habits, an offline ambient music mixer (plus optional
YouTube live/video links), a private Journal with dictation and OpenCode
insights, app/site blocking, appearance controls, and a hard commitment mode.

![OmaFocus Room](preview.png)

The focus workspace works entirely on your machine: no accounts, no telemetry,
no bundled network client, and no extra packages beyond what Omarchy already
ships (`python3`, `mpv`, Quickshell/Hyprland). Network activity is only what
you configure: custom YouTube links are played through `mpv`'s `yt-dlp`
integration, and the Journal runs your installed OpenCode CLI for background
analysis of saved entries (the configured model receives the entry and derived
profile). Local loops, timers, tasks, habits, blocking and Journal editing keep
working without either.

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
- **Minimal top navigation** - Timer, Stats, Ambient, Tasks, Habits, Settings
  and Journal, with a persistent shortcut footer that updates for the active
  page. Every page is reachable with `Ctrl+1`–`Ctrl+7` (`Ctrl+7` opens
  Journal). The nav sits between the wordmark and right-side controls so it
  never overlaps on narrower screens.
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
- **Interface cue sounds** - four tiny bundled CC0 Ogg cues, independent of
  ambient music: a crisp chime when Total Timer starts from idle (`Glass`), a
  warm chord when Pomodoro focus starts (`Chord`), a soft confirmation when a
  task is ticked done in Tasks or the commitment console (`Polite`), and a calm
  tone when a Pomodoro break begins (`Calm`). Pause/resume does not chirp.
  Settings has an **Interface cues** on/off toggle and **Cue volume** slider;
  Pomodoro focus completion plays the break-start cue instead of the old
  completion chime so there is never a double sound. Sources and CC0 license are
  in [`SOUNDS_ATTRIBUTION.md`](SOUNDS_ATTRIBUTION.md).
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
- **Liquid Glass theme** - an optional in-plugin glass material (not a macOS
  restyle): genuinely transparent low-alpha glass surfaces that show the live
  desktop (wallpaper and windows) beneath, blurred by Hyprland's layer blur for
  OmaFocus's own surfaces, with a transparent specular sheen, a subtle top rim
  highlight tinted from the active Omarchy accent, soft depth and Liberation
  Sans typography (the installed sans fallback; icon glyphs keep the Nerd Font).
  Decorative top-right rim strokes are gone. While commitment mode is active
  the workspace overlay unmaps, so its timer can never ghost through the
  transparent shield; the shield's depth shade stays subtle. Accent, warning,
  urgent, selection and control colors all stay on the active Omarchy theme;
  corners, radii and layout geometry are unchanged from the default appearance.
  It follows the active light/dark background, works in every view and the
  commitment console, and respects reduced motion. No new packages or fonts.
- **Private Journal with dictation and OpenCode insights** - the seventh page
  (`Ctrl+7`): a calm single-day editor with a searchable left timeline, a mood
  selector, editable tags, autosave and an OpenCode insights panel. Entries are
  plain Markdown files at `~/Documents/Journal/YYYY/YYYY-MM-DD.md` (private
  `0700` directories, `0600` files), one file per day with date/mood/tags
  frontmatter and your text. `Dictate` (or `Ctrl+D`), plus the in-app `F10`
  start / `F11` stop keys and your existing global Omarchy dictation binds,
  drive the configured Omarchy dictation backend (`omarchy-dictation`, Hex on
  this machine) without hardcoding Hex; the transcript lands in the focused
  editor and autosaves. Only a saved non-empty entry (or an explicit Analyze
  now / Retry) queues analysis; merely opening or re-reading an entry sends
  nothing. A bounded background process runs `opencode --standalone run
  --agent omafocus-journal --model opencode/deepseek-v4.1-flash-free
  --format json --archived` with the prompt on stdin, a private empty working
  directory, an injected agent config that denies all tools, a 90 s timeout
  and validated JSON output. Multiple saved dates wait in a queue; unchanged
  content hashes skip the model. It extracts NEET PG / GT scores, weak
  subjects, study hours, questions done, to-dos, mood, personal life,
  relationships, summary and reusable tags; derived analysis is kept under
  `~/Documents/Journal/.omafocus/analysis/` and a cumulative profile
  synthesizes tags, weak subjects, totals, scores, notes and recent personal
  context over time. OpenCode offline/missing never blocks saving: the editor
  shows the error (including provider error messages) and keeps an **Analyze
  now / Retry** action. The model id can be overridden with
  `OMAFOCUS_OPENCODE_MODEL` (the panel shows the resolved model id) or helper
  `--model`; the binary with `OMAFOCUS_OPENCODE_BIN` (default
  `/usr/bin/opencode`).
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
  plain `Esc` for **10 seconds** to finish the focus session and leave; elapsed
  time is saved as completed and counted in Stats (ticking the active task done
  in the console also completes and counts the session and releases the lock).
  A quick Esc tap is ignored. DND/app/site blocking follow the focus session;
  DND is restored after focus.
- **Break screen** - optional full-screen break overlay on every monitor; plain
  `Esc` dismisses it, plain `Space` starts/pauses the break.
- **Theme-native and private** - default colors come from Omarchy theme roles
  (Liquid Glass only changes the neutral glass material; accents stay on Omarchy theme roles); every text element is plain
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

### Liquid Glass: real desktop blur

The Liquid Glass theme is transparent on its own, but Hyprland must be told to
blur the actual desktop behind OmaFocus's layer-shell surfaces. Add these two
layer rules to `~/.config/hypr/bindings.lua` (exact OmaFocus namespace names;
`ignore_alpha = 0.08` blurs only the glass pixels, not the transparent margins
of the full-screen layer):

```lua
hl.layer_rule({ match = { namespace = "thepathless-omafocus" }, blur = true, ignore_alpha = 0.08 })
hl.layer_rule({ match = { namespace = "thepathless-omafocus-shield" }, blur = true, ignore_alpha = 0.08 })
```

These use whatever blur Omarchy already has enabled (no global restyle), so
the bar, dock, menus and other surfaces keep their existing look. Do **not**
set `decoration.blur.variant = "acrylic"` just for OmaFocus: Hyprland's blur
variant is global, so it also changes the bar/dock/menus into a macOS-like
look. If you already tried that, restore `variant = "kawase"` (or remove the
setting) and reload Hyprland. Remove the layer rules or set `blur = false` to
turn OmaFocus's own backdrop blur off. The full macOS desktop restyle found in
research (menu bar, dock, icons, SF Pro, hyprglass lensing) is a separate
system-wide project (see `docs/project/research-2026-12-19-liquid-glass.md`).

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
keeps the block active; breaks and finishing commitment clear it. Each such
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
| `Ctrl+1`–`Ctrl+7` | Jump to Timer, Stats, Ambient, Tasks, Habits, Settings or Journal from any page (`Ctrl+7` is Journal) |
| `Esc` or `Hide` | Hide the card; the timer keeps running (armed-but-not-started commitment disarms) |
| Ambient cards | Arrows select (row-aware), `Shift+↑/↓` or `+/-` volume ±5, `Enter` toggle, `Del` remove, `A` add YouTube link, `M` Sound on/off, `S` Stop all audio, `R` restore removed; click card toggles, drag bar sets volume |
| Stats | `1`–`4` or `←/→` tabs, `↑/↓` month, Year: arrows select month, `Enter` opens it |
| Tasks | `↑/↓` select, `Enter` done, `E` edit, `N` new, `S` subtask, `Del` remove; inline `Enter` saves / `Esc` cancels |
| Habits | `↑/↓` select, `Enter` toggle today, `E` edit, `N` new, `Del` remove |
| Settings | `↑/↓` scroll, `Tab`/`Shift+Tab` move between controls (auto-scrolls into view), `Enter`/`Space` toggle, arrows/PageUp/PageDown/Home/End adjust sliders and spinners; focus fields and type normally |
| Journal | Type directly (editor focuses on open) · `Ctrl+D` toggle dictation · `F10` start / `F11` stop dictation · `Alt+M` cycle mood · `Alt+G` add tag · `Alt+F` search · `Alt+←/→` previous/next day · `Alt+T` today · `Alt+R` analyze/save now · `Ctrl+S` flush; `Esc` hides (autosaved) |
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
running. A deliberate 10-second `Esc` hold finishes the commitment normally:
elapsed time is credited as a completed session, day session count increments,
and in Pomodoro the focus cycle is counted and advances to its break (unless the
session had less than one second). Ticking the active task done in the lock
console does the same; a quick Esc tap is ignored. Historical imported
`abandoned` records are still displayed as Abandoned in Stats.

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
- **Journal:** `~/Documents/Journal/` is user-owned Markdown: one file per day
  at `YYYY/YYYY-MM-DD.md` plus derived `.omafocus/analysis/` JSON (private
  `0700`/`0600`, bounded, atomic writes via `bin/omafocus-journal`). Editing is
  local. After a saved non-empty entry the helper sends the entry text,
  manual mood/tags and the small derived profile to your locally configured
  `/usr/bin/opencode` (`--agent plan`, free
  `opencode/deepseek-v4.1-flash-free`); OpenCode then uses whatever provider
  and network you configured in OpenCode. Nothing is sent until you save a
  non-empty entry, and no raw journal files are sent beyond the current entry
  plus the derived profile excerpts. Remove the plugin does not delete
  `~/Documents/Journal`; delete that folder yourself if you want it gone.
- No learning, no telemetry, no credentials, no cloud sync, and no plugin
  network calls of its own. Added YouTube links are played online by
  `mpv`/`yt-dlp`; Journal analysis is delegated to the installed OpenCode CLI.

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

State survives plugin removal unless you delete the files above. Your
`~/Documents/Journal` Markdown and derived analysis also survive plugin removal;
delete that folder yourself if desired. The installed root helper also survives
removal unless you run the `sudo rm` line. No daemon or systemd unit is
installed.

## Development

```bash
node --test tests/model.test.mjs tests/qa.test.mjs
PYTHONDONTWRITEBYTECODE=1 python3 -m unittest tests/test_state_helper.py tests/test_audio_helper.py tests/test_hosts_helper.py tests/test_journal_helper.py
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
