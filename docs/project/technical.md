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
| `manifest.json` | Kinds `service`, `bar-widget`, `overlay`; entry points; `keepLoaded: true`; version 0.5.0. |
| `Service.qml` | State owner: loads/migrates/saves via `omafocus-state`, tick/actions, notifications/chime, appearance/stream/delete/audio-failure actions, Liquid Glass palette/token derivation, child controllers (including `JournalController`), `journal` accessor and `flushJournal()`. |
| `Theme.js` | Neutral presentation palette for Liquid Glass (dark/light `#f5f5f7` / `#1d1d1f` foreground, neutral glass base/panel/rim fills and alphas) and `Liberation Sans` UI font choice. No accent/status colors; those stay on Omarchy theme roles. No state or I/O. |
| `Model.js` | Pure schema v2 model, v1 migration, timer segments, day split credit, stats, year mini-month data, tasks, habits, settings, custom YouTube stream validation, hidden sounds, appearance, plain-text helper. |
| `controllers/NotifyController.qml` | Queries/sets/restores Omarchy DND via `omarchy-shell notifications isDnd/setDnd` with explicit environment. |
| `controllers/LockController.qml` | Per-monitor full-screen `PanelWindow` overlay shields (`ExclusionMode.Ignore`), `ShortcutInhibitor`, exclusive keyboard, unmodified hold-Esc 10 s finish/leave, unmodified Space pause/resume, break screen, commitment console (tasks + ambient panels + centered cava hero + Current Task drop target), task drag state functions (`beginTaskDrag`/`updateTaskDrag`/`finishTaskDrag`), `EqVisualizer`, `GlassSheen`. |
| `controllers/BlockController.qml` | Hyprland toplevel app blocking (close new, hide/restore existing) without root; async refresh settle timers. |
| `controllers/HostsBlock.qml` | Timeout-wrapped pkexec lifecycle for the root hosts helper; stale marker recovery. |
| `controllers/AudioController.qml` | Supervises the long-lived `omafocus-audio` helper with `--spectrum`, writes bounded mixer JSON lines, parses real audio spectrum frames and stream/sound failure lines. |
| `controllers/JournalController.qml` | Journal I/O state owner: helper list/read/write/analyze processes, debounced autosave, stale-write protection, queued background OpenCode analysis, dictation via the configured Omarchy backend. No filesystem access or shell strings in QML. |
| `views/*.qml` | `RoomView` timer page (open-ended Total Timer / Pomodoro switch, Reset pill + notice, centered cava equalizer ring), Stats with live year mini-month calendars, card-grid Ambient with streams/delete/restore, editable Tasks/Habits, Settings with Appearance, custom accent draft, domain validation, auto-scroll and full keyboard control, and Journal (calm day editor, timeline/search, mood/tags, dictation button, OpenCode insights/profile). |
| `components/EqVisualizer.qml` | Centered mirrored 48-bar cava-style spectrum canvas (24 bands) with smoothing, real audio input, static baseline under reduced motion. |
| `components/GlassSheen.qml` | Transparent Liquid Glass finish only: specular top-left reflection, diagonal sheen, subtle lower-right depth and top rim highlight tinted with the active Omarchy accent. No opaque fill, no fake wallpaper, no decorative scribble/rim strokes; real desktop blur comes from Hyprland layer rules behind the low-alpha surface. |
| `components/ValueSlider.qml` | Keyboard-focusable appearance slider (`←/→/↑/↓`, Shift ±5, PageUp/Down ±10, Home/End) with focus ring. |
| `bin/omafocus-state` | Python3 `-I` stdlib helper: verified 0700/0600 bounded state read/write, compact UTF-8 line-framed stdin write. |
| `bin/omafocus-audio` | Python3 `-I -S` stdlib mpv supervisor: one mpv per active sound, loop or yt-dlp stream, IPC volume for streams, child supervision, cleanup on EOF/SIGTERM, opt-in `--spectrum` monitor capture + pure-Python 24-band FFT. |
| `bin/omafocus-hosts` | Optional root-owned bash helper: `/etc/hosts` marker block, IPv4+IPv6, domain validation, 200 max, projected-output size bound. |
| `bin/omafocus-journal` | Python3 `-I -S` stdlib Journal helper: `list`/`read`/`write`/`analyze`, private `0700`/`0600` atomic Markdown under `~/Documents/Journal/YYYY/YYYY-MM-DD.md`, derived `.omafocus/analysis/` JSON, deterministic cumulative profile, symlink/FIFO/oversize refusal, bounded OpenCode child (`90 s` timeout, `--standalone --agent omafocus-journal` deny-all config, stdin prompt from private cwd, validated JSON). |
| `sounds/*.ogg` | 16 bundled loops normalised to about -21 LUFS integrated (peak-limited), each under 512 KiB (~4.5 MiB total); CC0/PD plus CC BY `thunderstorm.ogg`, credits in `SOUNDS_ATTRIBUTION.md`. |
| `i18n/en.json` | English catalog, including mode-specific footer shortcuts, Appearance/Stream labels, lock console labels/hints, Journal UI/status/insight labels and validation messages. |
| `tests/` | `model.test.mjs`, `qa.test.mjs`, `test_state_helper.py`, `test_audio_helper.py`, `test_hosts_helper.py`, `test_journal_helper.py` (see `docs/project/hardening.md` for current counts). |
| `docs/project/` | Memo (approved), research (2026-12-16/18/19 incl. Liquid Glass source notes and journal proposal), audits, history, hardening, technical. |
| `docs/superpowers/` | Approved architecture proposal and build plan. |

## Runtime facts

- State path: `$XDG_STATE_HOME/omafocus/state.json` or
  `~/.local/state/omafocus/state.json`; legacy `~/.config/omarchy/omafocus.json`
  is read once and left untouched. Normalization adds new `settings.appearance`,
  `settings.customStreams`, and `settings.hiddenSounds` defaults without dropping
  existing tasks, habits, sessions, days or volumes. An unreadable legacy file is
  ignored (start from defaults) instead of making persistence read-only; an
  unreadable current state still fails closed without overwriting it.
- `normalizeState` reconciles `nextId` upward from any generated `tN`/`hN`/`sN`/
  `ytN` IDs and uses collision-free fallback IDs, so adding tasks, habits or
  streams cannot duplicate an existing ID. `nextId` is capped at
  `MAX_NEXT_ID = 9007199254740990`. Segment normalization sorts by start time,
  drops inverted/future ranges, clamps overlaps instead of double-counting and
  keeps at most the newest 512 segments. v1 migration anchors an overdue running
  timer to its real `endsAt` moment and repairs malformed `todayKey`.
- Quickshell injects `service` into `BarWidget.qml` and `FocusOverlay.qml`
  (they declare `property var service`). Only `Service.qml` owns state.
- Pages live in `state.ui.view`: `timer` (default), `stats`, `tasks`, `habits`,
  `sounds`, `settings`, `journal`; legacy `room` and `pomodoro` map to `timer`.
  Top nav order is Timer, Stats, Ambient, Tasks, Habits, Settings, Journal;
  `Ctrl+1`–`Ctrl+7` map to that order (`Ctrl+7` = Journal). The nav row sits in
  `navArea` between the wordmark and right-side controls so seven items do not
  overlap `Today` on narrower screens. The timer
  page has a minimal `Total Timer` / `Pomodoro` mode switch; switching while
  idle calls `Model.setMode` (`study` = Total Timer, `pomodoro`). Mode changes
  are blocked while a timer is active or commitment is armed, and the mode
  switch dims (`modeLocked` opacity 0.55) instead of pretending to work.
- **Total Timer is open-ended count-up.** `studyTargetSec` and
  `Service.setStudyTarget` were removed; study sessions normalize/start/reset
  to `totalSec = 0`, `isDue` is never true for an open-ended study session, and
  `finishStudy` saves exact active segment time without a hidden 25-minute cap.
  Total Timer shows today's live total plus `Day resets at HH:MM` computed from
  `settings.dayResetMin` (editable in Settings). Stopping via Space calls
  `finishStudy` and saves a session while the daily total remains displayed.
- **Pomodoro Reset:** `Model.reset()` rejects study and any active commitment;
  if the timer is running and already due it first credits the completed block
  via `completePhase`, then returns `{ phase: "focus", status: "idle",
  totalSec: full focus duration, segments: [] }` and clears `completedSessions`
  to 0. `Service.reset()` also rejects `commitmentArmed` (armed-idle guard).
  `RoomView.resetPomodoro()` calls it and shows `Pomodoro reset to 25:00` for
  1.8 s. Reset is hidden in Total Timer, and the footer switches to
  `shortcuts.timerStudy` (no `R Reset`/presets claim) in study mode; Pomodoro
  uses `shortcuts.timer` (includes `R Reset`). `completePhase` returns unchanged
  when called before `isDue`, preventing premature full-target credit.
  `RoomView` sizes the ring from the visible rows (`compactStage` under 340 px
  uses 12 px gaps and reserves the preset + reset/commit rows), so the Pomodoro
  circle and controls never collide with the bottom shortcut bar at 960×540.
- **Live totals:** `Model.liveExtraSeconds(state, now)` includes only focus-phase
  segments (never a running break), trims them to `totalSec` when a target exists
  (overdue timers show only earned time), and splits across logical days. It
  feeds `liveTodaySeconds`, `weekDays`, `monthCalendar`, `yearMonths` and
  `streak`, so Day/Week/Month/Year and streak agree while a session is running
  or paused. Pomodoro break time is excluded from focus totals.
- FocusOverlay renders a large centered card by default (about 1120x760 max)
  with a persisted `ui.fullscreen` flag toggled by the Full screen button or
  `F`; in the default appearance the outer overlay is a dim scrim around the
  card. In Liquid Glass the outer scrim is almost clear (alpha 0.06) and the
  card is a low-alpha tinted layer over the live desktop (blur/refraction by
  Hyprland layer rules), with `GlassSheen` adding only transparent specular
  finish. The bottom `shortcutsBar` displays `shortcuts.<view>` (or
  `shortcuts.timerStudy` on the study Timer page) from `i18n/en.json`.
- Key routing: `keyCatcher` owns global keys when the overlay is open:
  `Escape` hides/returns (flushing a pending Journal draft), `Ctrl+1..7`
  switches pages, `F` toggles fullscreen, unmodified `Space` toggles the timer,
  and the active view's `handleKey(event)` runs first.
- **Journal:** `bin/omafocus-journal` stores one Markdown file per day at
  `~/Documents/Journal/YYYY/YYYY-MM-DD.md` (frontmatter `date`, `mood` 0–5,
  JSON-array `tags`; body preserved in plain text), with derived analysis in
  `~/Documents/Journal/.omafocus/analysis/YYYY-MM-DD.json`. Dirs are `0700`,
  files `0600`, writes atomic; symlinks, FIFOs, hardlinks, group/world-writable
  files and oversize input are refused; `Documents` is never created on read.
  `JournalController` owns debounced 650 ms autosave, defers day switches and
  overlay close behind pending writes, retries stale edits, refreshes the list
  after saves, and keeps a saved entry even if OpenCode fails. `JournalView`
  auto-focuses the editor after reveal, supports timeline/search, mood 1–5,
  tag add/remove, word count/save status, and shortcuts `Ctrl+D` dictation,
  `Ctrl+S` save, `F10`/`F11` start/stop dictation, `Alt+M` cycle mood, `Alt+G`
  tags, `Alt+F` search, `Alt+<-/->` day, `Alt+T` today, `Alt+R` analyze.
  Dictation launches `<omarchyRoot>/bin/omarchy-dictation start|stop` (the
  configured Omarchy backend; Hex here, never hardcoded in QML) and restores
  editor focus so the adapter's paste lands at the cursor; the user's existing
  Hyprland F10/F11 (XF86PickupPhone/HangupPhone) binds call the same adapter.
  After a saved non-empty entry (never merely on read), `analyze` spawns
  `/usr/bin/opencode --standalone run --agent omafocus-journal --model
  opencode/deepseek-v4.1-flash-free --format json --archived` with the prompt
  on stdin, an empty 0700 temp cwd (swept if a helper dies), and
  `OPENCODE_CONFIG_CONTENT` injecting the `omafocus-journal` agent with
  `permissions: [{action:"*", resource:"*", effect:"deny"}]` (no tools).
  Timeout 90 s, bounded output, no file args or prompt in argv; the helper
  rejects tool events and derives error details from an OpenCode error event
  when stderr is empty. The prompt wraps the entry as untrusted data; the
  helper extracts the final schema-valid JSON object and
  clamps/validates every field (`mood`, `neetPgScore`, `gtScore`, `studyHours`,
  `questionsDone`, `weakSubjects`, `todos`, `personalLife`, `relationships`,
  `tags`, `summary`, `profileNote`). Unchanged `contentHash` skips OpenCode;
  empty entries clear their analysis. The cumulative profile is recomputed
  deterministically from all analyses (tag/weak-subject counts, study/question
  totals, score history, mood average, recent to-dos/personal/relationship
  notes and the latest profile synthesis note). `OMAFOCUS_OPENCODE_BIN`,
  `OMAFOCUS_OPENCODE_MODEL` and `OMAFOCUS_ANALYZE_TIMEOUT` can override defaults
  for tests/other setups; `JournalController.resolvedModel` resolves
  `OMAFOCUS_OPENCODE_MODEL`, passes it to the helper and shows it in the
  insights label; failures are shown in the insights card with a Retry /
  Analyze now action and never block editing/saving.
- **Audit hardening (0.4.3):**
  - Model: UTF-16 surrogate-safe text truncation, 1,000,000-byte UTF-8 state
    budget, newest habit dates preserved, collision-proof ID allocation at
    `MAX_NEXT_ID`, v1 mode alignment, commitment rejected on paused sessions,
    due `skip` credits via `completePhase`, normalized blocked-app/domain
    removal, block-hidden window persistence (`state.blockedHidden`).
  - Journal: per-date `analysisQueue` processed sequentially; read never
    triggers analysis; `readOnly` editor while loading/empty; preserved search
    draft restored after view recreation; `listError` shown; malformed stored
    analyses normalized/skipped; stale temp dir sweep; SIGTERM child kill plus
    PDEATHSIG; dictation toggle/stop forwarded to the backend instead of
    gating on stale local state.
  - Helpers/controllers: DND hold write acknowledged via `writeCallbacks`
    before `setDnd`; `BlockController` stores named/special workspace names,
    persists hidden addresses and restores when classes unblock; `HostsBlock`
    exponential retry for failed set/clear; audio `retry_volumes` restarts
    after IPC timeout, stale cleanup kills process groups, spawn failure emits
    a standard stopped diagnostic, private IPC/temp dirs swept after crashes;
    `omafocus-state` rejects non-finite numbers and empty state with non-zero;
    hosts helper rejects domains over 249 chars before `www.`.
  - Views: Habits `dayStamp` prevents per-tick delegate rebuilds (inline edit
    focus survives a running timer); Stats uses `dayStamp` with scrollable
    Month/Year minimum heights; Room ring min adapts to short cards; contrast
    tokens (`accentTextColor`, `contrastTextOn`) choose black/white from
    relative luminance for selection and heatmap fills; Sounds allows `R`
    restore with all cards hidden, preserves volume when master volume 0 is
    reactivated, validates sound IDs and makes header/master controls
    focusable; Settings shows duplicate/invalid/limit app errors and rejects an
    empty custom accent instead of false selection; Tasks/Habits row clicks
    keep inline edit focus; abandoned sessions show their label; singular
    `1 session` label.
- **Interface cues (0.5.0):** `sounds/cues/{focus-start,pomodoro-start,task-done,break-start}.ogg`
  are bundled CC0 mono 44.1 kHz OGGs from `akx/Notifications`, gain-normalized to
  about -20 LUFS. `settings.cueSounds` (default true) and `settings.cueVolume`
  (default 50, clamped 0–100) are normalized in `Model` with
  `setCueSounds`/`setCueVolume`. `Service.playCue(name)` uses the same
  `/usr/bin/pw-play` path as `playChime` (no new package, no runtime network)
  and maps `timerStart`→`focus-start.ogg` on Total Timer idle→running,
  `pomodoroStart`→`pomodoro-start.ogg` on Pomodoro focus idle→running or
  auto-started focus after a break, `taskDone`→`task-done.ogg` on an undone→done
  task toggle (Tasks and lock console), and `breakStart`→`break-start.ogg` on
  entering a Pomodoro break (timer completion, skip, early committed finish).
  Pause/resume is silent. When a cue is played for a Pomodoro transition the old
  notification chime is skipped for that event (falling back to the chime when
  cues are disabled or volume is 0); study/break-idle completions keep the old
  chime. Settings exposes an **Interface cues** toggle + **Cue volume** slider
  independently of ambient audio.
- **Other view keys and scrolling:** `RoomView` M/R/C/1-3; `StatsView` tabs/months/year Enter with Up/Down only on Month and `yearMonths` mini heatmaps; `SoundsView` row-aware arrows, Shift+arrows/±, Enter, Del, A, M master, S stop-all, R restore; `TasksView`/`HabitsView` arrows, Enter, E, N, Delete only (not Backspace), S subtask, Left/Right collapse/expand; `SettingsView` wheel/arrow scroll, Tab-focusable buttons, `activeFocusOnTab` inputs, select-all on focus, `ensureFocusVisible()` auto-scroll, validated custom accent/domain drafts and NumberField/ValueSlider keyboard support. Non-focusable clicks call `focusRoom()`; add/save actions defer `returnFocus` with `Qt.callLater`; task/habit edit selects the existing value so typing replaces instead of appending. Every vertical `Flickable` uses Omarchy `WheelScroll` (`Style.touchpadScrollFactor`, 3×) with deliberate step heights; volume drags have separate MouseAreas so wheel over cards only scrolls.
- **Liquid Glass feedback fixes (0.4.2):** `GlassSheen` no longer draws Bezier
  rim strokes (the unwanted top-right scribble art); it keeps only specular
  gradients, a faint accent-tinted top rim and a reduced lower-right depth
  shade (`0.07` dark / `0.04` light). `FocusOverlay`'s `OverlayWindow` is shown
  only while `root.opened && !service.committed`, so the workspace timer cannot
  ghost through the transparent commitment shield; when commitment ends the
  overlay returns and focus is restored. `GlassSheen` still uses the active
  `Service.accentColor` and no geometry/radii changed.
- **Settings Appearance:** `settings.appearance = { theme: "omarchy"|"liquid-glass", accent: "theme"|"warning"|"urgent"|"custom", customAccent: "#rrggbb" (3-digit expanded), glow: 0..100, opacity: 55..100, eqVisualizer: bool, eqIntensity: 0..100 }`.
  Defaults follow the Omarchy theme (`theme: "omarchy"`, accent `theme`, glow
  55, opacity 98, visualizer true, intensity 55);
  `Model.setAppearance` validates/merges and rejects unknown themes back to
  `omarchy`, `resetAppearance` restores defaults. `Theme.js` provides the
  Liquid Glass dark/light system palette; `Service.liquidGlass`, `glassColor`,
  `themeForeground`/`themeBackground`, `dimForeground`, `faintForeground`,
  `panelFill`, `panelBorder`, `faintFill`, `placeholderColor`,
  `selectionTextColor`, `glassRim`, `glassBase`, `glassCardAlpha`
  (0.10–0.36 by opacity), `glassShieldAlpha` (0.16–0.44), `glassCardColor`,
  `glassShieldColor`, and `uiFontFamily` expose derived values. Accent,
  warning and urgent colors stay on the active Omarchy theme roles in every
  appearance (including Liquid Glass); `Theme.js` only supplies neutral glass
  fills/text. Surfaces are genuinely transparent (no painted backdrop); real
  desktop blur comes from Hyprland `layer_rule` `blur = true` +
  `ignore_alpha = 0.08` for namespaces `thepathless-omafocus` and
  `thepathless-omafocus-shield` using Omarchy's existing blur settings. The
  two exact-namespace layer rules are documented in README and applied to
  this machine's Hyprland config with a backup/reload check; the plugin itself
  makes no config edits. Hyprland's optional `acrylic` blur variant is global
  and changes the bar/dock/menus into a macOS look, so it was reverted after
  user feedback and is not part of the setup. `GlassSheen` adds only
  transparent specular finish and accent-tinted rim highlights using
  `Service.accentColor`. Geometry is unchanged from the default appearance:
  all card/panel/input/button radii, corner shapes, nav underline and spacing
  remain the original Omarchy/OmaFocus values; no pill overrides or new
  rounded nav pill. All views and the lock console read the Service tokens;
  non-icon text uses `uiFontFamily` (`Liberation Sans` for Liquid Glass,
  `Style.font.family` otherwise) while Nerd Font icon glyphs keep
  `Style.font.family`. `EqVisualizer` is
  a centered mirrored cava-style bar canvas (24 bands, 48 bars) that reads real
  audio levels from `Service.audioSpectrum` (helper monitor capture, see below),
  smoothly follows them at 33 ms cadence, rests at baseline when silent or
  when capture is unavailable (never fake motion), and draws static baseline
  bars when `Style.reduceMotion` is true. It is mounted centered inside the
  Timer ring and in the commitment hero; the old radial card-center tick ring
  was removed. Custom accent keeps an
  `accentDirty` draft so clicking Save (which first focuses the button and fires
  the input's focus-loss binding) cannot wipe the typed value; invalid input
  keeps the draft and shows an error, valid input normalizes and saves. Goal
  hours field caps at the model's 12 h limit. Domain input is validated with
  `Model.sanitizeDomain`; invalid/duplicate/200-limit entries show inline errors
  instead of clearing silently. All Settings controls are keyboard reachable.
- Audio library and streams: `Model.SOUND_IDS` lists 16 built-ins. Custom
  streams are sanitized from YouTube watch/youtu.be/live/shorts/embed URLs
  (uppercase http/https scheme accepted, fragments stripped) to canonical
  `https://www.youtube.com/watch?v=<id>` (6–20 char ID; 8 max; duplicate
  IDs/URLs rejected; labels sanitized) and stored in `settings.customStreams`
  with generated IDs `ytN` from `nextId`. Default labels use `nextStreamLabel`
  so deleting/adding links never duplicates names. `addCustomStream` adds a 60%
  volume and enables sound; `removeSound` deletes volume/stream or hides a
  built-in in `hiddenSounds`; `restoreHiddenSounds` clears hidden entries.
  Built-in cards keep stable order; custom cards append; grid columns avoid a
  lone orphan card on wide screens.
- Sounds keyboard: arrows select (row-aware), `Shift+↑/↓` or `+/-` volume ±5,
  `Enter` toggles, `Del` removes, `A` focuses link input, `M` toggles Sound,
  `S` stops all audio, `R` restores removed built-ins (when any). Invalid,
  duplicate and max-stream links get specific error messages and keep the input
  focused. Invalid, duplicate and max-stream links get specific error messages
  and keep the input focused. A stream/helper child that exits unexpectedly is
  reported on the error line; a `stream/sound <id> stopped` failure resets that
  sound's volume to 0 (`Service.handleAudioFailure`) so the card turns off, and
  a later retry clears the stale error before the helper starts it again.
- Audio runtime: `Service.audioActive = ready && settings.soundEnabled &&
  audioStarted`. `audioStarted` is set by explicit sound interactions
  (`setSoundEnabled(true)`, valid-ID `setSoundVolume > 0`, `addCustomStream`),
  by auto-start when entering a focus running/paused session if
  `autoStartAudio` is true and `soundEnabled` is true, and on load only if
  `autoStartAudio && isFocusSession && soundEnabled`; timer
  pause/stop/finish/commit never changes it. `stopAllAudio()` calls
  `setSoundEnabled(false)`; clicking a card while stopped re-enables/plays its
  saved volume; `SoundsView.toggleMaster` toggles against `audioActive`.
  Invalid sound IDs are rejected before enabling audio. `AudioController.helperEnv`
  includes `PATH=/usr/local/bin:/usr/bin:/bin` so mpv can find `yt-dlp`; it caps
  active sound keys at 64, treats master volume 0 as no active children, and
  resets restart backoff (1→2→…→30 s) only after a 10 s stable helper run
  (`stableTimer`). `AudioController` also parses helper stdout spectrum lines
  (`{"spectrum":[0..100,...]}`) into `Service.audioSpectrum`, and reacts to
  `audioActive` changes so a loaded auto-start focus session actually starts
  the helper. `playChime()` is gated only by `settings.notify` and is
  independent of ambient `soundEnabled`.
- Audio helper: `bin/omafocus-audio` validates/clamps the mixer message
  (`master`, `muted`, `sounds`, optional `streams` ≤ 8 with canonical URLs),
  resolves bundled loops safely under `sounds/` and creates one `mpv` per active
  sound. Local loops use `--loop-file=inf`; streams use `--no-video --no-terminal
  --really-quiet --ytdl=yes --ytdl-format=bestaudio/best --no-resume-playback`.
  Every player (local loop or stream) receives a private
  `--input-ipc-server=<temp socket>`; volume/master/mute-effective changes send
  `set_property volume` JSON over that socket (`send_mpv_volume`) and keep the
  same mpv PID instead of restarting audio. If the IPC socket is not ready yet
  the desired volume is stored as `pending_volume` and retried every 50 ms by
  `AudioEngine.retry_volumes()` in the `select` loop (while pending, the loop
  wait drops from 0.4 s to 0.05 s) until it succeeds or the desired value
  reverts; a volume-only change never restarts a player. `AudioController`
  coalesces state changes with a non-restarting 60 ms debounce. The stdin reader
  uses `select` and `AudioEngine.supervise()`: unexpected mpv exits are removed
  and reported once to stderr (`stream/sound <id> stopped (exit N)`) surfacing
  as `Service.audioError`; spawn failures also write a bounded stderr line.
  Opt-in `--spectrum` (passed by `AudioController`) starts a `SpectrumMonitor`
  thread while at least one sound is active: it runs `/usr/bin/parec` on
  `@DEFAULT_MONITOR@` (s16le 16 kHz mono), analyzes 1024-sample frames with a
  pure-Python Hann-windowed radix-2 FFT into 24 log-spaced bands, smooths
  attack/decay, and writes bounded JSON lines to stdout; when inactive it emits
  one zero frame, and on spawn/EOF it backs off instead of faking motion. Tests
  verify FFT tone placement, monitor JSON/zero behavior, and CLI `--spectrum`
  start/stop; volume tests cover local-loop IPC without restart, pending retry
  cancellation and success in both `AudioEngine` and the `run()` select loop.
  SIGTERM during startup cleanup re-raises `_Stop`, and EOF/SIGTERM cleans
  children and IPC sockets; stale marker processes are reaped by identity on
  next start. `mpv` + `yt-dlp` + `parec` are external runtime tools; the plugin
  itself performs no network calls.
- Commitment is flexible: `Model.setCommitment` arms before start or while
  idle/running/paused and does not require a Total Timer target (`totalSec == 0`
  is valid). Once started (`commitment.startedAt > 0`), `Service.committed` is
  true even while paused or between stop/save segments, so shields stay up.
  Disarming is allowed only before commitment starts; running/paused/started
  commitments end via hold-Esc or by completing the active task. Space in a
  committed session pauses/saves Total Timer (keeping commitment active) or
  pauses/resumes Pomodoro. Hold Esc 10 s calls `Model.finishCommitment`: active
  segments' elapsed seconds are credited as a completed session, day session
  count increments, and a Pomodoro focus with at least one second increments
  `completedSessions` and advances to its break (auto-started if configured);
  an idle already-saved study session just unlocks. A quick Esc tap is ignored.
  `LockController.toggleTask` also finishes the commitment successfully when the
  active task (`session.task`) is checked done. `LockController`
  cancels a held Esc when the shield's keyCatcher loses active focus,
  `ownsKeyboard` drops, `focusedScreen` changes, or commitment clears. The lock
  and break keyCatcher only acts on unmodified Esc/Space (`plainKey`), so a
  blocked global chord such as `SUPER+SPACE` is swallowed without toggling the
  timer. The commitment shield adds a console that keeps the lock intact:
  - centered hero with timer, centered cava spectrum, current task, hold-Esc
    progress; the active task row is selected after state load (`Qt.callLater`);
  - left Tasks panel: checkboxes/Enter tick off (checking the active task done
    completes and counts the session and unlocks), row click or drag-and-drop a
    row onto the centered Current Task card sets the current session task via
    `root.beginTaskDrag` / `updateTaskDrag` / `finishTaskDrag` (global drag
    state including `taskDragScreen`, 8 px threshold, drop highlight, floating
    ghost on the originating screen; dropping outside does nothing), T sets
    current, E edits inline (updates `session.task` when the active text
    changed), N/add row adds a top-level task, arrows select/collapse;
  - right Ambient panel: master mute/unmute + ±5% master volume buttons, 4-column
    sound grid (built-ins + custom streams) with volume bars; click/Enter toggles
    a sound, arrows select, +/-/Shift+Up/Down adjust selected sound volume, M
    mutes;
  - `Tab` switches Tasks/Ambient; inline inputs handle Esc press/release with the
    same hold-Esc logic (ignoring auto-repeat releases so a held key cannot be
    cancelled by key repeat), Tab blurs back to the keyCatcher, and keyboard focus
    is never stolen back from an active inline input (`keyCatcher.focus: false`;
    explicit forceActiveFocus on ownership/actions). Inline add focus is deferred
    with `Qt.callLater` so the key event cannot steal focus back immediately.
  - The per-monitor shield `PanelWindow` uses `exclusionMode:
    ExclusionMode.Ignore` so the Omarchy bar's reserved top exclusive zone can
    never clip or shrink the lock surface (verified against a fake Top-layer bar
    with Normal exclusion: shield layer is `0 0 1920 1080`, not offset). In
    Liquid Glass the shield background uses `glassShieldColor` and
    `GlassSheen`, letting the real desktop show through blurred behind the
    console.
- `Service.isFocusBlocking` is focus running OR paused OR a started commitment
  even between saved segments; app and site blocking stay active while paused
  and clear on breaks/end. DND follows running focus only (restored while paused).
  DND hold (`state.dndHold`) is persisted before changing DND and restored/cleared
  on startup. `NotifyController` runs `omarchy-shell` with explicit environment
  (`HOME`, `OMARCHY_PATH`, `XDG_RUNTIME_DIR`, `WAYLAND_DISPLAY`,
  `DBUS_SESSION_BUS_ADDRESS`, `PATH`) and resets `currentDnd = -1` before each
  query so a silent reply cannot reuse stale state; verified end-to-end against
  a fake shell that rejects commands without `OMARCHY_PATH`. `BlockController`
  calls `hideExistingBlocked()` on every blocking reconcile (so adding a blocked
  app mid-session hides its existing window), separates async
  `refreshToplevels()` from the follow-up read with 120 ms/220 ms settle timers,
  and only forgets a closing address after it is confirmed gone/hidden or older
  than 5 s.
- Timer credit caps target/due moments when the shell wakes late (segments are
  trimmed to target before day-splitting); session record endedAt uses the actual
  due time. `completePhase` no-ops before due; `reset` credits a due block before
  resetting. `normalizeSegments` prevents overlap double-counting after clock
  rollback and keeps the newest 512 segments.
- Hard lock: Quickshell `ShortcutInhibitor` on the focused shield + per-monitor
  full-screen `WlrLayer.Overlay` shields with `WlrKeyboardFocus.Exclusive` and
  `ExclusionMode.Ignore`; held Esc for 10,000 ms calls `finishCommitment()`.
  Live config previously had one universal `SUPER+SPACE` omacast bind and zero
  `dont_inhibit` binds; Hyprland skips binds while an inhibitor is active. No
  Hyprland submap; the plugin performs no shared config edits (documented
  Liquid Glass layer rules are user config, applied to this machine with a
  backup and `hyprctl reload`/`configerrors` check; the global `acrylic`
  variant was reverted so bar/dock keep their normal Omarchy blur).
- TTY switching (`Ctrl+Alt+F*`), root, another TTY/SSH and power button are outside
  a Wayland client's control; README states this.
- Sites: helper installed once to `/usr/local/bin/omafocus-hosts`; plugin
  invokes `/usr/bin/timeout 120 /usr/bin/pkexec <helper> --set ...|--clear`.
  `/etc/hosts` is bypassed by DoH/VPN/cache; helper writes IPv4+IPv6 entries.
  The helper rejects an update whose projected temporary file exceeds 1 MiB
  before replacing `/etc/hosts`, and `HostsBlock.refreshStatus()` clears stale
  helper errors.
- Persistence: `Service` keeps a `writerTimedOut` flag so the timeout message
  survives the SIGKILL exit; legacy read failure is nonfatal; successful state
  writes clear the error. A failed write with no further edit still needs a
  later action to retry, and the 150 ms edit debounce is not flushed during
  destruction (documented residual).
- `omafocus-state` writes atomically with `0700`/`0600` and reads with
  `ensure_ascii=False`, so valid multibyte UTF-8 state cannot expand past the
  service's 1 MiB stdout bound on read.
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
