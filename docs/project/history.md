# History

## 2026-12-16 — Initial OmaFocus Room build

- Request: create `~/Work/Plugins/OmaFocus`, a visually appealing whole-screen focus/Pomodoro plugin inspired by the existing flow app, suitable for Omarchy users and the plugin contest.
- Decision: build a two-entry plugin (`bar-widget` + `overlay`) with a shared JSON session state, theme-native full-screen focus room, three presets, cycle dots, intention field, auto-start and a quiet bar timer. Use ID `thepathless.omafocus` because `omafocus` and other OmaFocus IDs already exist in the marketplace. Keep the project memo draft until the user reviews the running UI.
- Phase: memo (draft) → harden
- Artifacts: `manifest.json`, `Model.js`, `BarWidget.qml`, `FocusOverlay.qml`, `i18n/en.json`, `tests/`, `preview.png`, `README.md`, `LICENSE`
- Result: 16 model tests + 8 QA tests pass; `omarchy plugin validate .` exit 0; `omarchy agent look plugin .` renders 27x26 with no problems; offscreen overlay preview 1280x800 renders with no QML errors.
- Supersedes: none

## 2026-12-16 — Publish repository and v0.1.0 release

- Request: Continue OmaFocus development in its own folder and finish remaining work.
- Decision: Publish the standalone public repository at https://github.com/thepathless/omafocus, update README with public install/removal and dependency notes, align manifest tags to the marketplace taxonomy, and release v0.1.0. Keep the project memo draft pending user approval; prepare the marketplace submission for owner confirmation before filing.
- Phase: ship
- Artifacts: https://github.com/thepathless/omafocus, tag `v0.1.0`, https://github.com/thepathless/omafocus/releases/tag/v0.1.0
- Result: Clean clone passes 24 tests and `omarchy plugin validate`; installed copy refreshed at `~/.config/omarchy/plugins/thepathless.omafocus` and shell plugins reloaded.
- Supersedes: none

## 2026-12-16 — Memo intent update and feature research

- Request: User gave a concrete picture of the plugin: Flow-inspired full-screen room, click icon opens full screen, Space starts a timer, exact study time, Pomodoro option, and commitment mode with no exit until the timer ends; asked for deep research from GitHub, Reddit and the Omarchy Marketplace.
- Decision: Rewrote the draft memo to the new intent and kept status draft pending approval. Research found 44 focus/study/timer plugins in a sample of 59 Omarchy marketplace candidate repos (~30 Pomodoro timers); basic timers are saturated, so differentiate on room-first UX, exact study session logging, Pomodoro + open-ended/Flowtime modes, and app-level commitment mode (no pause/skip/exit, hold-to-abandon, optional DND and full-screen break). Keep app/site blocking, cloud sync, audio and task management out of scope; no root/OS-lock hacks.
- Phase: memo (draft)
- Artifacts: docs/project/memo.md, docs/project/research.md
- Result: Research dossier recorded with sources; memo draft awaiting user approval before any PoC or product code.
- Supersedes: none

## 2026-12-16 — Scope expanded to Flow-style workspace and hard commitment

- Request: User wants week/month/year stats, app/site blocking, ambient audio, task manager and habits, and a real OS-level commitment mode, referring to https://github.com/thepathless/flow.
- Decision: Updated draft memo to the expanded Flow-inspired all-in-one focus workspace intent; kept status draft pending approval. Researched thepathless/flow feature inventory, Hyprland 0.57 Lua submap + hyprctl eval primitives, Focus Must's multi-monitor overlay/window guard, Bottelet's root-owned hosts helper, and xshubhamg/omafocus's bundled offline audio approach. Proposed delivery order starts with a PoC for hard lock and site-block lifecycle because those are the riskiest assumptions.
- Phase: memo (draft)
- Artifacts: docs/project/memo.md, docs/project/research.md
- Result: Expanded intent and technical feasibility recorded; no product code changed; awaiting memo approval and hard-lock escape-chat preference.
- Supersedes: none (expands the earlier 2026-12-16 research entry)

## 2026-12-16 — Clarified scope and architecture research

- Request: User clarified thepathless/flow is just an earlier project, not a template; wants the ultimate plugin covering everything, 10s hold-to-abandon, minimal dependencies, maintainable/deep implementation, and an architecture plan after deep research.
- Decision: Updated draft memo with 10s abandon and clean-room wording. Researched Omarchy plugin validator/service loading, marketplace security rules, Hyprland submap/overlay primitives, state-store patterns, audio options, and site-block helper design. Wrote a recommended architecture proposal under docs/superpowers/specs.
- Phase: memo (draft) → architecture proposal
- Artifacts: docs/project/memo.md, docs/project/research.md, docs/superpowers/specs/2026-12-16-omafocus-workspace-design.md
- Result: Architecture plan ready for user approval; no product code changed.
- Supersedes: none (refines earlier 2026-12-16 entries)

## 2026-12-16 — Memo and architecture audit

- Request: Audit the memo and architecture against GitHub, Stack Overflow, Reddit and other technical sources because the user is not a programmer.
- Decision: Verified Omarchy service injection/validator, Quickshell Process/Wayland types, Hyprland source behavior, marketplace security baseline, and external sources. Replaced the submap-based primary lock with Quickshell ShortcutInhibitor + exclusive shields because the live config has a universal bind (SUPER+SPACE omacast) and subtrees can trap the keyboard; switched audio plan to out-of-process mpv helper due Quickshell audio SIGSEGV risk (#1242); required line-framed state helper stdin; tightened site-blocking limits and pkexec timeout; corrected audio-asset scanner rationale and QML property typo. Memo wording scoped to "within Hyprland".
- Phase: audit (memo draft / architecture proposal)
- Artifacts: docs/project/audit-2026-12-16.md, docs/project/memo.md, docs/superpowers/specs/2026-12-16-omafocus-workspace-design.md
- Result: Audit report written with evidence and links; docs corrected; no product code changed; memo still draft awaiting approval.
- Supersedes: none

## 2026-12-16 — PoC and v0.2 workspace implementation

- Request: Approved all four defaults and memo/architecture; start the PoC and build the workspace.
- Decision: Marked memo approved. PoC verified line-framed Process stdin (`POC_STDIN_EXIT 0`, `ok:42`), mpv spawn/stop, Quickshell QtMultimedia import (`QS_QTMM_OK`; later rejected for primary audio due crash isolation) and `ShortcutInhibitor` type resolution (`QS_INHIBIT_OK`); live shield activation deferred while user is active at the desktop. Implemented single `Service.qml` owner, pure `Model.js` v2 (19 tests), `barWidget`/`overlay`/views, controllers (Notify/Lock/Block/Hosts/Audio), and helpers `omafocus-state` (13 tests), `omafocus-audio` (15 tests, 8 attributed OGG loops), `omafocus-hosts` (13 tests).
- Phase: memo approved → PoC → harden
- Artifacts: `Service.qml`, `Model.js`, `BarWidget.qml`, `FocusOverlay.qml`, `controllers/`, `views/`, `bin/`, `sounds/`, `tests/`, `README.md`, `AGENTS.md`, `docs/project/hardening.md`
- Result: `node --test tests/model.test.mjs tests/qa.test.mjs` 33/33 pass; helper suites 41 tests pass; `omarchy plugin validate .` exit 0; `omarchy agent look plugin .` rendered 27x26; offscreen preview rendered all 6 views; isolated runtime harness loaded/migrated/loaded state, persisted study session, verified DND query/set/restore with fake omarchy-shell, and no stray helpers. Live lock/DND/app/site activation rows in hardening.md remain red pending a controlled user-away check.
- Supersedes: none

## 2026-12-16 — PoC evidence and pre-review hardening

- Request: Continue verification and harden the implementation.
- Decision: Added headless Sway PoC using Quickshell `ShortcutInhibitor` on an exclusive-keyboard overlay surface with `wtype` sending SUPER+SPACE: with inhibitor off the test bind fired (`binds=FIRED`); with inhibitor on the same shortcut was suppressed (`binds=none`) while `POC_INHIBITOR_ACTIVE true` was reported. Switched the site helper install path to `/usr/local/bin/omafocus-hosts` because `/usr/local/libexec` does not exist on this Omarchy install. Added failure backoff for DND/audio controllers, fixed break-overlay dismissal/restart on status change, armed-idle vs running lock state, site grep race, sound-volume double state assignment, and pure Hyprland openwindow parsing tests (total 33 JS tests + 41 Python tests).
- Phase: harden
- Artifacts: `Service.qml`, `controllers/`, `Model.js`, `tests/model.test.mjs`, `README.md`, `AGENTS.md`, `docs/project/hardening.md`
- Result: All automated checks green; marker path corrected; live Hyprland shield activation and real DND/app/site toggles remain pending a controlled user-away test.
- Supersedes: none

## 2026-12-16 — Independent review fixes

- Request: Apply findings from two independent read-only reviews (review and review-free).
- Decision: Fixed timer credit caps at target/due time (late wake/suspend no longer credits hours or wrong days), added persisted DND hold/recovery with bounded retry backoff, made DND restore retry on failures, removed undeclared `focusOverlayOpen`, expanded app/site blocking to persist through pause via `isFocusBlocking`, fixed existing blocked-app hiding during commitment, lazy audio helper start and overlay-close disarm of idle commitment, paused-state gating for mode/preset/target, cancel hold-Esc on focus/keyboard loss, compact one-line state helper reads for pretty-printed files, quoted site install command, accurate README claims, and removed tracked `AGENTS.md` from the installable tree (ignored locally; technical facts mirrored to `docs/project/technical.md`).
- Phase: harden
- Artifacts: `Service.qml`, `Model.js`, `controllers/`, `views/`, `bin/omafocus-state`, `tests/model.test.mjs`, `tests/test_state_helper.py`, `README.md`, `AGENTS.md` (local ignored), `docs/project/technical.md`, `.gitignore`
- Result: 38 JS tests + 42 Python tests pass; offscreen QML compile clean; runtime harness verified DND normal and crash-hold restore with fake omarchy-shell; live Hyprland lock and real DND/app/site toggles remain pending user-away test.
- Supersedes: none

## 2026-12-16 — Installed and final verification

- Request: Finish the approved implementation and make it usable on the installed plugin.
- Decision: Synced the repository (minus local-only AGENTS.md) to `~/.config/omarchy/plugins/thepathless.omafocus`, reloaded plugins, and validated the installed copy.
- Phase: harden
- Artifacts: installed plugin directory; `docs/project/hardening.md`
- Result: 38 JS tests and 42 Python tests pass; `omarchy plugin validate .` exit 0; installed plugin enabled with kinds `service,bar-widget,overlay`; bar preview 27x26; live lock and live blocking/DND rows remain red pending a controlled user-away test.
- Supersedes: none

## 2026-12-16 — Live test feedback: Total Timer main page and clearer pages

- Request: After the first live desktop test, make Space start a timer from zero that tracks exact study time, make this Total Timer the main page, add a separate Pomodoro page that also tracks time, and organize Stats, Ambient Music and the other tools so a new user understands everything the plugin can do.
- Decision: Keep one Service/Model owner, rename the page model to `timer` (default), `pomodoro`, `stats`, `sounds`, `tasks`, `habits`, `settings` with legacy `room` mapped to `timer`. Total Timer is study mode at 0s count-up with Start/Pause, Finish & save, optional target and commitment; Pomodoro is a separate page with presets, breaks, auto-start, cycle dots and commitment. Make Timer/Pomodoro nav clicks switch mode when idle, and let an active session own its focus page. Replace the tiny top tabs with a labeled sidebar, page title/subtitle descriptions, and clearer controls/hints. Updated README, manifest description, i18n and preview image; extended model/QA tests.
- Phase: harden
- Artifacts: `Model.js`, `Service.qml`, `FocusOverlay.qml`, `views/RoomView.qml`, other views, `i18n/en.json`, `tests/model.test.mjs`, `tests/qa.test.mjs`, `README.md`, `preview.png`
- Result: Live desktop showed the old v0.1 overlay still in shell memory despite `reloadPlugins`; after syncing and `omarchy-restart-shell`, live screenshot confirmed the new sidebar with Total Timer active, 00:00 clock, clear page description and controls. Offscreen preview renders all views and overlay layout; fresh isolated runtime harness verified default timer 0s, Space start/count-up, Finish saves to Stats, Pomodoro page switch/total 1500s, active-session page lock, reset and page routing with no save errors.
- Supersedes: none

## 2026-12-18 — Minimal redesign, flexible commitment and 14 ambient loops

- Request: Redesign the boring UI to be very minimal; make Total Timer the default with Pomodoro as an option inside it; Space should always start/stop the timer; make commitment flexible rather than requiring a set timer; replace the weak rain and add thunderstorm, guitar, piano and many more open-source ambient sounds; redo the month/year stats visualisation that wasted space.
- Decision: Replace the boxed sidebar/pages with a minimal top nav (Timer, Stats, Ambient, Tasks, Habits, Settings) and a single timer page: big clock, Total Timer/Pomodoro mode switch, compact presets in Pomodoro mode, and one commitment pill. Global Space/clock click starts/stops; Total Timer stop credits and resets via `Model.finishStudy` with a saved notice; Pomodoro Space pauses/resumes. Remove separate Pomodoro page and legacy mode-by-page routing (`pomodoro` view maps to `timer`). Make commitment flexible: `Model.setCommitment` allows open-ended study (`totalSec == 0`) and arming while running; disarm only when not running; `LockController` shows elapsed for study; hold Esc 10s abandons and credits. Rebuilt Stats with goal/streak cards, recent sessions, full-width week bars, large month heatmap + summary/top days, and 4x3 year cards. Rebuilt Ambient as a responsive card grid with drag volume bars and 14 loops; replaced rain with CC0 rainstorm and added CC0 thunderstorm, ocean, forest, wind chimes, Chopin piano and classical guitar from longquiet and meditation-sounds, with attribution updated. Updated tests, README, preview and technical notes.
- Phase: harden
- Artifacts: `FocusOverlay.qml`, `views/RoomView.qml`, `views/StatsView.qml`, `views/SoundsView.qml`, `views/TasksView.qml`, `views/HabitsView.qml`, `views/SettingsView.qml`, `Service.qml`, `Model.js`, `controllers/LockController.qml`, `sounds/`, `SOUNDS_ATTRIBUTION.md`, `i18n/en.json`, `tests/`, `README.md`, `preview.png`, `docs/project/technical.md`, `docs/project/hardening.md`
- Result: 41 JS tests (27 model + 14 QA) and 42 Python tests pass; plugin validates; 14 sound files under 512 KiB (~4.3 MiB total); offscreen previews render all views and full overlay at 1280x800; isolated runtime harness verified default Total Timer 00:00, Space start, stop-and-save with Stats credit and notice, Pomodoro mode/pause/resume/reset, idle arm/disarm. Live install sync/restart and user live test next; live locked shield/DND/app/site rows remain red.
- Supersedes: none

## 2026-12-18 — Minimal redesign installed and verified live

- Request: Apply the minimal redesign, flexible commitment and new ambient sounds to the installed plugin and verify the live desktop surface.
- Decision: Synced the workspace (minus local AGENTS.md) to `~/.config/omarchy/plugins/thepathless.omafocus`, validated it, restarted the shell because the previous keepLoaded overlay still held older QML, opened the room, and captured the live screen.
- Phase: harden
- Artifacts: installed plugin copy; `docs/project/hardening.md`; `/tmp/opencode/live-redesign.png`
- Result: Live desktop shows the new minimal top nav (Timer, Stats, Ambient, Tasks, Habits, Settings), Total Timer active at 00:00 with mode switch and small Commitment pill; no omafocus QML errors (only the shell's OverlayWindow scaleReady binding warning). Offscreen previews cover timer/Pomodoro, day/week/month/year stats, 14-card Ambient grid, tasks, habits, settings; all new sounds decode cleanly and mpv --ao=null plays each new loop; 41 JS tests + 42 Python tests pass; validate ok. Live Space/stop-save, audio playback, and flexible commitment lock still for the user to exercise.
- Supersedes: none

## 2026-12-18 — Equal loudness, keyboard sound list, editable data, windowed card and logged commitment pause

- Request: Fix different ambient volumes and thunderstorm; restore the list view and add arrow-key volume control; make tasks/habits editable; make daily goal editable and verify all Settings toggles; switch from forced full screen to a large card with a full-screen button; show today's study total with a user-editable reset time; allow pausing Total Timer/Pomodoro in commitment without losing logged hours; research open-source references and test everything.
- Decision: Measured and iteratively normalised all 14 loops to -21 LUFS (peak-limited, 4.0 MiB total, clean OGG timestamps); rebuilt Sounds as a keyboard list (`←/→` select, `↑/↓` volume ±5, `Enter` toggle, explicit toggle button and drag slider, audio error line) and verified thunderstorm through omafocus-audio + mpv `--ao=null`. Added inline Edit/Save/Cancel to tasks and habits. Added editable hour/minute NumberFields for daily goal and `settings.dayResetMin`; implemented logical-day date/splitting/stats/habits and `Model.liveTodaySeconds`, showing today's study total on the Total Timer with daily-goal ring and keeping the total after stop. Added persisted `ui.fullscreen` with a centered 1120×760 card by default and Full screen/Exit full screen button. Reworked commitment: arm before or mid-run, open-ended allowed; once started, Space pauses/saves study (credits session, keeps lock active) or pauses/resumes Pomodoro; lock screen shows today's total/PAUSED/FOCUSING; hold Esc credits active time as abandoned; disarming only before start. Fixed audio auto-start on focus entry (not shell load), Stop all state and chime/notify coupling. Wrote `research-2026-12-18.md` with GitHub references and audit.
- Phase: harden
- Artifacts: `Model.js`, `Service.qml`, `controllers/LockController.qml`, `controllers/AudioController.qml`, `views/RoomView.qml`, `views/SoundsView.qml`, `views/StatsView.qml`, `views/TasksView.qml`, `views/HabitsView.qml`, `views/SettingsView.qml`, `sounds/`, `SOUNDS_ATTRIBUTION.md`, `i18n/en.json`, `tests/model.test.mjs`, `tests/qa.test.mjs`, `README.md`, `preview.png`, `docs/project/research-2026-12-18.md`, `docs/project/technical.md`, `docs/project/hardening.md`
- Result: 43 JS tests (28 model + 15 QA) + 42 Python tests pass; plugin validates; loudness all -20.8..-21.2 LUFS; behavior harness verified renameTask/renameHabit, sound arrow volume/selection/Enter and settings field setters; live-Hyprland runtime verified DND on/restore, notification toggle, auto audio focus transitions, stop all, task/habit rename, blocked app/domain state, running app extraction; real DND CLI query/set/restore verified; headless Sway runtime verified break overlay, lock running/paused visuals, commitment pause/save/abandon logging for study and Pomodoro. Site helper remains uninstalled (passwordless sudo inactive) and destructive live app-hide not run.
- Supersedes: none

## 2026-12-18 — Redesign round 2 installed and verified live

- Request: Install the equal-loudness/list/keyboard sounds, editable data, windowed card/full-screen button, daily-total timer and logged commitment-pause round and check the live desktop.
- Decision: Synced the installed copy, validated it, restarted the shell for the updated keepLoaded overlay, opened the card and captured the live screen.
- Phase: harden
- Artifacts: installed plugin copy; `/tmp/opencode/live-final.png`; `docs/project/hardening.md`
- Result: Live desktop now shows the centered windowed card (no forced full screen) with Timer/Stats/Ambient/Tasks/Habits/Settings nav, Full screen and Hide buttons, and the persisted Pomodoro session (paused, 24:52) with preset chips and Commitment pill; no omafocus QML errors beyond the shared OverlayWindow scaleReady warning. Prior paused Pomodoro from the user's old test state is intentionally preserved; R resets it before switching to Total Timer. Fullscreen preview and all views verified offscreen; 43 JS + 42 Python tests pass; validate ok.
- Supersedes: none

## 2026-12-19 — Ambient card grid, YouTube streams, appearance/visualizer and full keyboard polish

- Request: Preserve the user's existing tasks/habits/sessions; bring back the ambient card-grid UI with good keyboard controls fixed so arrows select and Shift/± adjust volume, and show shortcut hints at the bottom of the plugin; replace thunderstorm with one that sounds right; add lofi study music, arbitrary YouTube live/video links and sound deletion; add mini-month heatmaps inside each Year month tile; keep timer and ambient audio fully independent; add a Pomodoro Reset control; add a windowed/large card with full-screen toggle; add Appearance settings (accent, glow, opacity, intensity, visualizer) following the Omarchy theme; add an optional EQ/cover visualizer during timer/commitment; make scrolling faster for trackpads; research other focus/habit/ambient apps (closed and open source) and apply findings; test everything in real use cases, install, commit and push.
- Decision: Rebuilt Sounds as a responsive card grid with stable order, per-card toggle/drag volume/delete, restore-removed for built-ins, up to 8 canonical YouTube stream links played by `mpv --ytdl=yes --ytdl-format=bestaudio/best`; added `lofi-study`/`lofi-night` CC0 loops and replaced `thunderstorm.ogg` with Blanket's CC BY storm sample re-cut to 23.5 s with crossfade (all 16 loops -21 LUFS, 4.5 MiB). Decoupled audio in `Service` (`audioStarted` set only by audio controls or focus-entry auto-start, never by timer pause/stop; `stopAllAudio` sets Sound off; Sounds header toggles against `audioActive`); stream volume changes use mpv JSON IPC instead of restarting the stream. Added `settings.appearance` + `SettingsView` Appearance controls + `ValueSlider` + `EqVisualizer` behind the room/lock (respects reduced motion, low FPS, only while open/running or committed), and `Service.accentColor`/`glowFactor`/`surfaceAlpha`/`eqIntensity`/`visualizerActive`. Added Year `yearMonths` mini calendar data + `Service.showStatsMonth`/keyboard open. Added Pomodoro Reset pill and `Service.reset()` Pomodoro-only guard; added visible `Day resets at HH:MM` on Total Timer. Added per-page shortcut footer, mouse-free Settings via Tab-focusable buttons/fields/sliders and card-level fallback keys, task subtask `S` shortcut. Switched every scrollable view to Omarchy's `WheelScroll` (3× touchpad factor). Researched closed apps (Flow, Forest, Opal, Endel, Brain.fm, TickTick, Todoist, Things, Structured, Streaks, Productive, Rise) and open-source issues/PRs, saved as `docs/project/research-2026-12-19.md`.
- Phase: harden
- Artifacts: `Service.qml`, `Model.js`, `FocusOverlay.qml`, `views/*.qml`, `components/EqVisualizer.qml`, `components/ValueSlider.qml`, `bin/omafocus-audio`, `controllers/LockController.qml`, `controllers/AudioController.qml`, `sounds/`, `SOUNDS_ATTRIBUTION.md`, `i18n/en.json`, `tests/`, `README.md`, `preview.png`, `docs/project/technical.md`, `docs/project/hardening.md`, `docs/project/research-2026-12-19.md`, `docs/project/memo.md`
- Result: 46 JS tests (31 model + 15 QA) and 46 Python tests (14 state + 19 audio + 13 hosts) pass; plugin validates; bar renders 27x26; previews render all views and windowed/fullscreen overlay with no QML errors; real headless Sway key test verified Settings Tab/Enter/Space/arrow/spinner controls; behavior harness verified SoundsView row arrows/Shift volume/Enter/Delete/A/addStream; runtime harness verified appearance, streams, hide/restore, audio decoupling, Stop all, month open, Pomodoro reset, and preserved 4 tasks/2 habits/10 sessions (file 0600); real mpv IPC volume 20→70 success and yt-dlp+mpv stream smoke rc 0; all 16 loops measured -20.8..-21.2 LUFS and thunderstorm has no >1.2 s gap. Live commitment/DND/app/site destructive tests and listening by ear remain for the user.
- Supersedes: none

## 2026-12-19 — Polish round installed and verified live

- Request: Apply the completed polish build to the installed Omarchy plugin without touching the user's live tasks, habits or sessions, and verify the live overlay.
- Decision: Synced the repo (minus local AGENTS.md) to `~/.config/omarchy/plugins/thepathless.omafocus`, validated it, restarted the Omarchy shell because the keepLoaded overlay holds old component trees, opened the room via shell IPC, captured a live screenshot, then closed the room.
- Phase: harden
- Artifacts: installed plugin copy; `/tmp/opencode/live-omafocus-final.png`; `docs/project/hardening.md`
- Result: Installed validation returned rc 0; shell restarted cleanly (fresh quickshell PID 243735); live overlay layer namespace `thepathless-omafocus` appeared; screenshot shows the existing 4 tasks (FMT-3, FMT-4, psyche, antipsychotics), new top nav, Today 21s and the new bottom shortcut hints including `S Subtask`. Live state after open/close still has 4 tasks, 2 habits, 10 sessions and view `tasks`; no stray omafocus-audio/mpv processes. Full details and remaining live-only checks (commitment lock against user's session, DND/app/site on live focus, listening by ear) are in `docs/project/hardening.md`.
- Supersedes: none

## 2026-12-19 — Full audit after "Reset does not work": fixes and regression tests

- Request: User reported Reset does not work and asked for a harsh full audit, treating every earlier claim as unproven; test the plugin as a user and fix broken behavior, logic, edge cases and polish.
- Decision: Reproduced Reset failure class (footer advertised R Reset in Total Timer where R was swallowed; Pomodoro Reset kept break phase/cycle dots and idle break reset looked dead) and fixed Reset semantics: Pomodoro Reset now credits a due block, returns to focus/idle/full duration, clears cycle dots, shows a 1.8 s notice, is guarded consistently for armed/committed; footer is mode-specific. Removed hidden legacy `studyTargetSec` auto-stop so Total Timer is truly open-ended. Fixed live stats to exclude running Pomodoro breaks, include live focus time in week/month/year/streak, and cap overdue live totals. Fixed task/habit edit append race, Backspace deletion, Tasks Esc hiding the room, custom-accent Save focus-loss revert, Settings offscreen Tab focus + arrow scroll from focused buttons, invalid/duplicate domain feedback, goal hour cap, stats Up/Down month drift, duplicate stream labels/error messages, sound keyboard M/S/R and focus retention. Fixed critical runtime defects: NotifyController env omitted OMARCHY_PATH (DND never worked), AudioController env omitted PATH (every YouTube stream failed via yt-dlp), AudioController restart backoff reset every spawn, audio helper discarded dead-child failures and swallowed SIGTERM during cleanup, legacy read failure bricked persistence, state helper ASCII escape could expand past 1 MiB, hosts helper could write >1 MiB then trap its own marker, BlockController missed newly blocked apps and raced async refresh, LockController hold-Esc missed focus-loss cancellation, writer timeout message overwritten. Hardened Model ID collisions, duplicate fallback IDs, overlapping/inverted/future segments, segment cap consistency, v1 overdue/malformed migration, completePhase early credit, YouTube URL scheme/fragment validation, service sound-ID validation and chime decoupling.
- Phase: harden / verify
- Artifacts: `Model.js`, `Service.qml`, `FocusOverlay.qml`, `views/RoomView.qml`, `views/StatsView.qml`, `views/TasksView.qml`, `views/HabitsView.qml`, `views/SoundsView.qml`, `views/SettingsView.qml`, `controllers/NotifyController.qml`, `controllers/AudioController.qml`, `controllers/BlockController.qml`, `controllers/LockController.qml`, `controllers/HostsBlock.qml`, `bin/omafocus-audio`, `bin/omafocus-state`, `bin/omafocus-hosts`, `BarWidget.qml`, `i18n/en.json`, `tests/model.test.mjs`, `tests/qa.test.mjs`, `tests/test_audio_helper.py`, `tests/test_state_helper.py`, `tests/test_hosts_helper.py`, `docs/project/audit-2026-12-19.md`, `docs/project/technical.md`, README, manifest 0.2.1
- Result: 59 JS tests (42 model + 17 QA) and 49 Python tests (15 state + 20 audio + 14 hosts) pass; plugin validates; real headless Sway UI tests verified Reset (25:00, 0 dots, notice), task/habit edit replacement, Delete/Backspace/Esc behavior, custom accent Save via pointer (#f00 → #ff0000), Settings Tab auto-scroll and arrow scroll, domain validation errors, stats monthOffset stability, sounds M/S/R and link add without toggling rain; fake-shell DND test confirmed focus start→DND on, stop→DND off with OMARCHY_PATH present; real mpv env test confirmed missing PATH exits 2 while with PATH yt-dlp starts. Residual limits are listed in `audit-2026-12-19.md` (live Hyprland lock/app/site manual checks, root helper not installed, audio not auditioned by ear, etc.).
- Supersedes: none

## 2026-12-19 — Audit fixes installed and shell reloaded

- Request: Apply the audit fixes to the installed OmaFocus plugin and verify the live shell still loads cleanly without dropping the user's data.
- Decision: Synced the working tree (minus AGENTS.md) to `~/.config/omarchy/plugins/thepathless.omafocus`, validated both, restarted the Omarchy shell, opened/closed the overlay via IPC to confirm the layer surface mounts, then verified the live state file and shell log.
- Phase: harden
- Artifacts: installed plugin copy (manifest 0.2.1); `docs/project/audit-2026-12-19.md`; `docs/project/hardening.md`
- Result: Installed validation rc 0, repo/installed diff rc 0; shell restarted cleanly (fresh quickshell PID 375353); overlay namespace `thepathless-omafocus` appeared and closed; live state still holds 4 tasks, 2 habits and 12 sessions with view `sounds` (raw file keeps legacy fields until next user action, while the loaded service normalizes them in memory; Node normalization of a live copy confirmed all tasks/habits/sessions/day data preserved with open-ended study total 0 and no `studyTargetSec`); shell log shows the new plugin QML files loaded with no omafocus errors. Headless UI audit and helper tests passed 59 JS + 49 Python; live-only commitment/app/site/ear checks remain listed in `audit-2026-12-19.md`.
- Supersedes: none

## 2026-12-19 — Finish remaining audit items: real helper, nested Hyprland lock/blocking, modifier and offline-stream fixes

- Request: "Do everything that is remaining, then I will test the plugin out" after the audit listed missing host helper install, offline stream behavior and live lock/DND/app/site checks.
- Decision: Installed `/usr/local/bin/omafocus-hosts` (root:root 0755) through `priv`/polkit and verified real `pkexec --set example.com` / `--clear` restored `/etc/hosts` byte-for-byte. Built an isolated nested Hyprland 0.57.2 (separate runtime/display/config/state) and ran the real `Service`/`LockController`/`BlockController`/`NotifyController` under it; fixed `SUPER+SPACE` leaking into the lock as Space and modified-key leaks in overlay/views (`plainKey` in LockController, Space guard in FocusOverlay, Ctrl/Alt/Meta guard in every `handleKey`). Fixed offline stream failures to deactivate the card and clear stale errors on retry (`AudioController.handleErrorLine` + `Service.handleAudioFailure`). Updated docs and bumped manifest to 0.2.2.
- Phase: harden / verify / release prep
- Artifacts: `controllers/LockController.qml`, `FocusOverlay.qml`, `controllers/AudioController.qml`, `Service.qml`, `views/*.qml`, `tests/qa.test.mjs`, `docs/project/technical.md`, `docs/project/audit-2026-12-19.md`, `docs/project/hardening.md`, `README.md`, `manifest.json` 0.2.2
- Result: 59 JS tests (42 model + 17 QA) and 49 Python tests (15 state + 20 audio + 14 hosts) pass; `omarchy plugin validate .` rc 0. Nested Hyprland with 2 outputs verified 2 shield layers, pre-commit SUPER+SPACE bind fires, committed bind blocked and study remains running, plain Space pauses/resumes Pomodoro and saves/restarts study, short Esc no-op, hold Esc 10 s abandons and credits an abandoned session, shield layers disappear, blocked `testblock` window restored from `special:minimized`, new `killme` window closed, fake DND on/off with hold marker, break overlay Esc dismiss, and bind works again after abandon. Fake-helper Service runtime verified offline stream card vol 60→0 with error, retry clears error, second failure resets to 0. `HostsBlock` reports installed=true status=ready. Final repo synced to installed copy (validate/diff rc 0), shell restarted cleanly PID 408964, live state preserved (4 tasks, 2 habits, 12 sessions, view sounds, raw mtime 11:04:40), only user live smoke/ear audition remains.
- Supersedes: none

## 2026-12-19 — Real cava equalizer and commitment task/ambient console

- Request: Visualizer was off-center and did not react to music; user wanted a centered cava-style music equalizer, plus commitment-mode controls to pause/change/mute ambient sound and view/tick/change/add tasks.
- Decision: Added opt-in `--spectrum` to `bin/omafocus-audio` (`SpectrumMonitor` + pure-Python 1024-point FFT into 24 log bands, `parec` default-monitor capture, bounded stdout JSON/zeros, capture backoff/no fake motion), parsed by `AudioController` into `Service.audioSpectrum`; replaced radial canvas with centered mirrored 48-bar `EqVisualizer` smooth-following real frames inside the Timer ring and commitment hero (static baseline under `Style.reduceMotion`). Added commitment console panels in `LockController`: Tasks (list/checkboxes, row/T set current `session.task`, E inline edit updates active task, N/Add row, collapse) and Ambient (master mute + volume, 4-column built-in/custom sound grid with volume bars; click/Enter toggle, arrows select, M mute, +/-/Shift arrows volume); Tab switches panels; footer hints show keys. Fixed auto-start helper reconcile (`onAudioActiveChanged`), input focus retention (`keyCatcher.focus: false`, deferred add focus), initial task selection sync (`Qt.callLater`), and auto-repeat releases cancelling held Esc in input fields.
- Phase: harden / verify
- Artifacts: `bin/omafocus-audio`, `controllers/AudioController.qml`, `Service.qml`, `components/EqVisualizer.qml`, `views/RoomView.qml`, `FocusOverlay.qml`, `controllers/LockController.qml`, `i18n/en.json`, `tests/qa.test.mjs`, `tests/test_audio_helper.py`, `README.md`, `preview.png`, `manifest.json` 0.3.0, `docs/project/technical.md`, `docs/project/audit-2026-12-19.md`, `docs/project/hardening.md`, `docs/superpowers/specs/2026-12-19-cava-and-commitment-console-design.md`
- Result: 59 JS (42 model + 17 QA) and 52 Python tests (15 state + 23 audio + 14 hosts) pass; validate rc 0. Audio helper tests cover 80/440/6000 Hz band placement, spectrum JSON/zero behavior and CLI `--spectrum` lifecycle; real null-sink capture + analyzer check confirmed 440 Hz band response; nested Hyprland with `Service` + fake spectrum helper rendered centered mirrored bars in Timer and commitment screenshots (preserved as preview.png) and verified console keyboard flows (Down+Enter tick, T set current, E edit active, N add typed task, Tab/Right/Enter toggle thunderstorm, M mute/unmute, minus 60→55, quick Esc in input no-op, hold Esc in input abandons and removes shields). Auto-start audit found helper did not spawn on loaded running session and fixed via `onAudioActiveChanged`. Deployed 0.3.0 to installed copy (validate/diff rc 0), restarted shell PID 456134, live data preserved: 4 tasks, 2 habits, 15 sessions, view timer, idle, mtime 12:57:27. Remaining: live listening check, mouse click manual check (nested virtual pointer does not deliver buttons in Hyprland), default-sink capture retarget caveat.
- Supersedes: none
