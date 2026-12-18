# OmaFocus technical facts

## What this repository is

OmaFocus Room (`thepathless.omafocus`) is an Omarchy plugin written in QML for
Quickshell. It has three entry points:

- `Service.qml` - single long-lived service that owns state, persistence and
  side-effect controllers.
- `BarWidget.qml` - compact bar status; clicks open the workspace via shell IPC.
- `FocusOverlay.qml` - workspace shell with view routing, shortcut footer and
  key routing.

Marketplace ID collision: `omafocus`, `jvb.omafocus` and
`io.github.xshubhamg.omafocus` exist, so this plugin keeps `thepathless.omafocus`.

## Files

| File | Role |
| --- | --- |
| `manifest.json` | Kinds `service`, `bar-widget`, `overlay`; entry points; `keepLoaded: true`; version 0.2.0. |
| `Service.qml` | State owner: loads/migrates/saves via `omafocus-state`, tick/actions, notifications/chime, appearance/stream/delete actions, child controllers. |
| `Model.js` | Pure schema v2 model, v1 migration, timer segments, day split credit, stats, year mini-month data, tasks, habits, settings, custom YouTube stream validation, hidden sounds, appearance, plain-text helper. |
| `controllers/NotifyController.qml` | Queries/sets/restores Omarchy DND via `omarchy-shell notifications isDnd/setDnd`. |
| `controllers/LockController.qml` | Per-monitor `PanelWindow` overlay shields, `ShortcutInhibitor`, exclusive keyboard, hold-Esc 10 s abandon, break screen, `EqVisualizer` behind lock content. |
| `controllers/BlockController.qml` | Hyprland toplevel app blocking (close new, hide/restore existing) without root. |
| `controllers/HostsBlock.qml` | Timeout-wrapped pkexec lifecycle for the root hosts helper; stale marker recovery. |
| `controllers/AudioController.qml` | Supervises the long-lived `omafocus-audio` helper and writes bounded mixer JSON lines including active custom stream URLs. |
| `views/*.qml` | `RoomView` timer page (Total Timer default / Pomodoro switch, Reset pill, today + rollover), Stats with year mini-month calendars, card-grid Ambient with streams/delete/restore, editable Tasks/Habits, Settings with Appearance and full keyboard control. |
| `components/EqVisualizer.qml` | Canvas cover disc + radial equalizer behind the room/lock; low-FPS, reduced-motion aware, paints only while active. |
| `components/ValueSlider.qml` | Keyboard-focusable appearance slider (`←/→/↑/↓`, Shift ±5, PageUp/Down ±10, Home/End) with focus ring. |
| `bin/omafocus-state` | Python3 `-I` stdlib helper: verified 0700/0600 bounded state read/write, line-framed stdin write. |
| `bin/omafocus-audio` | Python3 `-I -S` stdlib mpv supervisor: one mpv per active sound, loop or yt-dlp stream, IPC volume for streams, ownership checks, cleanup on EOF/SIGTERM. |
| `bin/omafocus-hosts` | Optional root-owned bash helper: `/etc/hosts` marker block, IPv4+IPv6, domain validation, 200 max. |
| `sounds/*.ogg` | 16 bundled loops normalised to about -21 LUFS integrated (peak-limited), each under 512 KiB (~4.5 MiB total); CC0/PD plus CC BY `thunderstorm.ogg`, credits in `SOUNDS_ATTRIBUTION.md`. |
| `i18n/en.json` | English catalog, including per-page shortcut footer strings and Appearance/Stream labels. |
| `tests/` | `model.test.mjs`, `qa.test.mjs`, `test_state_helper.py`, `test_audio_helper.py`, `test_hosts_helper.py`. |
| `docs/project/` | Memo (approved), research (2026-12-16/18/19), audit, history, hardening, technical. |
| `docs/superpowers/` | Approved architecture proposal and build plan. |

## Runtime facts

- State path: `$XDG_STATE_HOME/omafocus/state.json` or
  `~/.local/state/omafocus/state.json`; legacy `~/.config/omarchy/omafocus.json`
  is read once and left untouched. Normalization adds new `settings.appearance`,
  `settings.customStreams`, and `settings.hiddenSounds` defaults without dropping
  existing tasks, habits, sessions, days or volumes.
- Quickshell injects `service` into `BarWidget.qml` and `FocusOverlay.qml`
  (they declare `property var service`). Only `Service.qml` owns state.
- Pages live in `state.ui.view`: `timer` (default), `stats`, `tasks`, `habits`,
  `sounds`, `settings`; legacy `room` and `pomodoro` map to `timer`. The timer
  page has a minimal `Total Timer` / `Pomodoro` mode switch; switching while
  idle calls `Model.setMode` (`study` = Total Timer, `pomodoro`). Mode changes
  are blocked while a timer is active or commitment is armed. There is no
  separate Pomodoro page.
- Total Timer shows today's live total plus `Day resets at HH:MM` computed from
  `settings.dayResetMin` (editable in Settings). Stopping via Space calls
  `finishStudy` and saves a session while the daily total remains displayed.
  Pomodoro shows a Reset pill (hidden in Total Timer) and `Service.reset()` is
  guarded to `mode === "pomodoro"` and `!committed`, so `R` never discards study
  time.
- FocusOverlay renders a large centered card by default (about 1120x760 max)
  with a persisted `ui.fullscreen` flag toggled by the Full screen button or
  `F`; the outer overlay is a dim scrim around the card. The bottom
  `shortcutsBar` displays `shortcuts.<view>` from `i18n/en.json` for every page.
- Key routing: `keyCatcher` owns global keys when the overlay is open:
  `Escape` hides/returns, `Ctrl+1..6` switches pages, `F` toggles fullscreen,
  `Space` toggles the timer, and the active view's `handleKey(event)` runs first
  (`RoomView`: M/R/C/1-3; `StatsView`: tabs/months/year Enter; `SoundsView`:
  row-aware arrows, Shift+arrows/±, Enter, Del, A; `TasksView`/`HabitsView`:
  arrows, Enter, E, N, Delete, S subtask; `SettingsView`: wheel/arrow scroll).
  Each view also gets a `returnFocus` callback that restores `keyCatcher`.
  `card` has a fallback key handler for Tab/Escape/Ctrl+1-6/F when a Settings
  control owns focus, and Settings buttons set `focusable: true`
  (`activeFocusOnTab`), inputs set `activeFocusOnTab: true` with select-all on
  focus, `NumberField.field.activeFocusOnTab: true`, and `ValueSlider` implements
  its own arrow/Page/Home/End handling with a visible focus border. Qt's native
  Tab traversal moves between those controls; Enter/Space activate a focused
  Button, so Space does not start the timer while a Settings control is focused.
- Smooth scrolling: every vertical `Flickable` uses Omarchy's `WheelScroll` with
  `Style.touchpadScrollFactor` (3.0) and a deliberate `stepHeight`; volume drags
  are separate MouseAreas and wheels over cards only scroll.
- Stats: `Model.yearMonths` returns 12 months each with `{month, secs, offset,
  days}` so Year tiles render a mini 7-column calendar heatmap (today outlined,
  blank padding dimmed). `Service.showStatsMonth(year, month)` computes the
  month offset and switches `statsTab` to `month`; key handling selects a month
  tile and opens it with Enter.
- Settings Appearance: `settings.appearance = { accent: "theme"|"warning"|"urgent"|"custom", customAccent: "#rrggbb" (3-digit expanded), glow: 0..100, opacity: 55..100, eqVisualizer: bool, eqIntensity: 0..100 }`. Defaults follow the theme (`theme`, glow 55, opacity 98, visualizer true, intensity 55). `Model.setAppearance` validates/merges, `resetAppearance` restores defaults. `Service.accentColor`, `glowFactor`, `surfaceAlpha`, `eqIntensity` and `visualizerActive` expose derived values; `EqVisualizer` stops painting when `Style.reduceMotion` is true, uses a 45 ms timer, and is mounted only while the overlay is open or committed. More Settings controls (app/site blocking, goal, day reset, DND, notifications, break overlay, auto audio) are all keyboard reachable.
- Audio library and streams: `Model.SOUND_IDS` lists 16 built-ins. Custom streams are sanitized from YouTube watch/youtu.be/live/shorts/embed URLs to canonical `https://www.youtube.com/watch?v=<id>` (6–20 char ID; 8 max; duplicates rejected; labels sanitized), and stored in `settings.customStreams` with generated IDs `ytN` from `nextId`. `addCustomStream` adds a 60% volume and enables sound; `removeSound` deletes volume/stream or hides a built-in in `hiddenSounds`; `restoreHiddenSounds` clears hidden entries. Built-in cards keep stable order; custom cards append.
- Audio runtime: `Service.audioActive = ready && settings.soundEnabled && audioStarted`. `audioStarted` is set by explicit sound interactions (`setSoundEnabled(true)`, `setSoundVolume > 0`, `addCustomStream`), by auto-start when entering a focus running/paused session if `autoStartAudio` is true and `soundEnabled` is true, and on load only if `autoStartAudio && isFocusSession && soundEnabled`; timer pause/stop/finish/commit never changes it. `stopAllAudio()` calls `setSoundEnabled(false)` (stopping helper and showing Sound off consistently); clicking a card while stopped re-enables/plays its saved volume; `SoundsView.toggleMaster` toggles against `audioActive`. `Service.setAutoStartAudio` does not immediately start audio; entering focus triggers it. Volume changes persist debounced (150 ms) while timer commits persist immediately.
- Audio helper: `bin/omafocus-audio` validates/clamps the mixer message (`master`, `muted`, `sounds`, optional `streams` ≤ 8 with canonical URLs), resolves bundled loops safely under `sounds/` and creates one `mpv` per active sound. Local loops use `--loop-file=inf`. Streams use `--no-video --no-terminal --really-quiet --ytdl=yes --ytdl-format=bestaudio/best --no-resume-playback` plus `--input-ipc-server=<private temp socket>`; volume changes on an existing stream send `set_property volume` JSON over that socket (`send_mpv_volume`, 0.25 s bounded connect retry) and keep the same mpv PID; local loops still restart on volume change. Helper stderr errors surface as `Service.audioError` on the Sounds page. EOF/SIGTERM cleans children and IPC sockets; stale marker processes are reaped by identity on next start. `mpv` + `yt-dlp` are external runtime tools; the plugin itself performs no network calls.
- Commitment is flexible: `Model.setCommitment` arms before start or while
  idle/running/paused and no longer requires a Total Timer target
  (`totalSec == 0` is valid). Once started (`commitment.startedAt > 0`),
  `Service.committed` is true even while the timer is paused or between
  stop/save segments, so shields stay up. Disarming is allowed only before a
  commitment starts; running/paused/started commitments end via hold-Esc.
  Space in a committed session pauses/saves Total Timer (finishing the
  segment, keeping commitment active) or pauses/resumes Pomodoro. The lock
  screen shows study elapsed as today's live total, Pomodoro remaining time,
  PAUSED/FOCUSING state, and notes that time is kept. Hold Esc 10 s abandons:
  active segments' elapsed seconds are credited to Stats as abandoned (pause
  gaps excluded) and Pomodoro cycles are not incremented; if the session was
  already saved between pause segments, no empty session is appended.
  `normalizeCommitment` preserves paused/started commitment across restart.
- `Service.isFocusBlocking` is focus running OR paused OR a started commitment
  even between saved segments; app and site blocking stay active while paused
  and clear on breaks/end. DND follows running focus only (restored while paused).
  DND hold (`state.dndHold`) is persisted before changing DND and restored/cleared
  on startup; controller failures retry with bounded backoff.
- Timer credit caps target/due moments when the shell wakes late (segments are
  trimmed to target before day-splitting); session record endedAt uses the actual
  due time.
- Hard lock: Quickshell `ShortcutInhibitor` on the focused shield + per-monitor
  `WlrLayer.Overlay` shields with `WlrKeyboardFocus.Exclusive`; held Esc for
  10,000 ms calls `abandonCommitment()`. Live config previously had one universal
  `SUPER+SPACE` omacast bind and zero `dont_inhibit` binds; Hyprland skips binds
  while an inhibitor is active. No Hyprland submap, no shared config edits.
- TTY switching (`Ctrl+Alt+F*`), root, another TTY/SSH and power button are outside
  a Wayland client's control; README states this.
- Sites: helper installed once to `/usr/local/bin/omafocus-hosts`; plugin
  invokes `/usr/bin/timeout 120 /usr/bin/pkexec <helper> --set ...|--clear`.
  `/etc/hosts` is bypassed by DoH/VPN/cache; helper writes IPv4+IPv6 entries.
- All QML `Text` uses `textFormat: Text.PlainText`; no hardcoded hex; animations
  use `Style.duration`; `Plain` helper strips controls/`<>&` before host sinks.
- No plugin network/accounts/telemetry/daemon/SQLite/new packages. Root boundary
  is only the optional hosts helper.

## Commands

```bash
cd ~/Work/Plugins/OmaFocus
node --test tests/model.test.mjs tests/qa.test.mjs
PYTHONDONTWRITEBYTECODE=1 python3 -m unittest tests/test_state_helper.py tests/test_audio_helper.py tests/test_hosts_helper.py
omarchy plugin validate .
omarchy agent look plugin . --out /tmp/omafocus-bar.png
```

Install/update installed copy (real directory, not symlink):

```bash
omarchy plugin remove thepathless.omafocus --yes 2>/dev/null || true
cp -r ~/Work/Plugins/OmaFocus ~/.config/omarchy/plugins/thepathless.omafocus
rm -f ~/.config/omarchy/plugins/thepathless.omafocus/AGENTS.md
omarchy-shell shell reloadPlugins
omarchy-restart-shell  # required if a keepLoaded overlay still holds old QML in memory
omarchy bar put thepathless.omafocus --section right
```

Site helper setup (visible terminal, one time):

```bash
sudo install -o root -g root -m 755 bin/omafocus-hosts /usr/local/bin/omafocus-hosts
```

## Boundaries

- Never edit `/usr/share/omarchy/`; read it for API reference only.
- No network calls, no new packages, no background daemon; helpers are literal
  source in `bin/` run with `/usr/bin/python3 -I -S` or fixed bash `PATH`.
  YouTube playback is delegated to the installed `mpv`/`yt-dlp` when the user
  explicitly adds and enables a link.
- Do not write state on every timer tick; no FileView for state; no unbounded
  process output collectors.
- Never send data through shell strings; argv arrays only; validate hex window
  addresses (`^0x[0-9a-f]+$`) before `Hyprland.dispatch`.
- Never install/elevate files from the plugin checkout; only the root-owned
  `/usr/local/bin/omafocus-hosts` may run under pkexec.
- Do not use a Hyprland submap for commitment; universal binds bypass it and a
  crash can trap the keyboard.
- Removal docs must name exact files/root helper and clear command; no `rm -rf`.
