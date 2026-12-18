# OmaFocus Workspace Build Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the v0.1 bar Pomodoro with a local-first Flow-style focus workspace (service owner, exact study logging, stats, tasks, habits, offline audio, app/site blocking, hard Hyprland commitment lock).

**Architecture:** One Quickshell `service` plugin owns a single JSON state document and all side effects; pure JS `Model.js` handles timer/stats/tasks/habits/schema; small helpers (`omafocus-state`, `omafocus-audio`, root `omafocus-hosts`) touch OS boundaries; `BarWidget.qml`, `FocusOverlay.qml`, `views/*`, and controllers render/apply state. Spec: `docs/superpowers/specs/2026-12-16-omafocus-workspace-design.md` and audit `docs/project/audit-2026-12-16.md`.

**Tech Stack:** Quickshell/QML (Qt 6.12), JavaScript pure model, Python 3 stdlib state/audio helpers, bash root hosts helper, Omarchy shell/Hyprland IPC, mpv, node tests.

## Global Constraints

- No network, accounts, telemetry, new packages, daemons, SQLite, or elevated plugin-checkout code.
- `manifest.json`: `thepathless.omafocus`, kinds `service`, `bar-widget`, `overlay`; no symlinks; every `Text` has `textFormat: Text.PlainText`; no hardcoded hex; animations via `Style.duration`.
- State path `~/.local/state/omafocus/state.json` (0700 dir, 0600 file, atomic helper); migrate v1 `~/.config/omarchy/omafocus.json`.
- Hard lock uses Quickshell `ShortcutInhibitor` + full-screen exclusive shields; hold `Esc` 10s abandons; no submap primary; TTY/root limit stated in README.
- Site block: root-owned `/usr/local/bin/omafocus-hosts`, visible-terminal install, `timeout 120 pkexec`, `/etc/hosts` marker block, DoH/VPN limits documented.
- Audio: bundled offline OGG loops with attribution, mpv helper; no autostart unless opted in.
- Abandoned sessions: credit real elapsed seconds in stats, mark abandoned, do not count toward Pomodoro cycles.

## Interfaces

- `Model.js` exports: `VERSION`, `PRESETS`, `defaultState(now)`, `normalizeState(raw, now)`, `migrateV1(raw, now)`, `formatTime`, `parseState`, session actions `start/pause/toggle/reset/skip/setMode/setPreset/setStudyTarget/setTask/setAutoStart/abandonCommitment/completePhase/syncDue/elapsedSeconds/remainingSeconds/progress/isDue/nextPhase/phaseLabelKey/presetLabelKey`, stats `dayTotals/weekDays/monthCalendar/yearMonths/streak`, tasks `addTask/addSubtask/renameTask/toggleTask/deleteTask/toggleCollapse/visibleTasks/taskCounts`, habits `addHabit/renameHabit/deleteHabit/toggleHabit/habitStreak/habitWeek`, settings `setDnd/setBreakOverlay/setSoundEnabled/setMasterVolume/setSoundVolume/addBlockedApp/removeBlockedApp/addBlockedDomain/removeBlockedDomain/setSiteBlockEnabled/setView/setStatsTab/setMonthOffset`, `plain`.
- `Service.qml`: `ready`, `state`, `nowMs`, `errorText`, actions `toggle/pause/reset/skip/chooseMode/choosePreset/setTask/...`, `engageCommitment`, `abandonCommitment`, `persist()`, computed `session`, `running`, `isFocusActive`. Child controllers: `LockController`, `BlockController`, `HostsBlock`, `AudioController`, `NotifyController`.
- Helpers: `omafocus-state read|read-legacy|write` (one-line JSON stdin for write), `omafocus-audio` (long-lived stdin JSON sync -> mpv), `omafocus-hosts --set <domains...>|--clear` (root helper).
- Views under `views/`: `RoomView`, `StatsView`, `TasksView`, `HabitsView`, `SoundsView`, `SettingsView`; shared `components/`.

## Tasks

### Task 1: PoC evidence
- [ ] Offscreen Quickshell `Process` line-framed stdin round trip; mpv spawn/reconcile/stop; `ShortcutInhibitor` type resolution; record go/no-go and pending live-lock test in `history.md`.

### Task 2: Pure model + tests
- [ ] Rewrite `Model.js` v2 with schema/migration, timer invariants (segments, study/pomodoro, commitment, abandon, day split), stats, tasks, habits, settings, plain sanitization. Tests in `tests/model.test.mjs` with Node; must fail-first where practical.

### Task 3: Safe state helper
- [ ] Implement `bin/omafocus-state` (Python3 `-I -S`) with `read`, `read-legacy`, `write`; 0700 dir, 0600 atomic writes, O_NOFOLLOW/O_NONBLOCK, bounded line input; unittest `tests/test_state_helper.py`.

### Task 4: Service owner + persistence + controllers
- [ ] `Service.qml` loads/migrates state, debounced single-flight save, 1s tick only while running, action API.
- [ ] `NotifyController` (DND via `omarchy-shell notifications`, notifications), `LockController` (shortcut inhibitor + per-monitor shields + 10s hold abandon + break overlay), `BlockController` (Hyprland window class block/close/restore), `HostsBlock` (helper lifecycle + setup status), `AudioController` (mpv helper).

### Task 5: Audio helper + assets
- [ ] `bin/omafocus-audio` supervised mpv controller with tests; add small attributed offline OGG loops under `sounds/` + `SOUNDS_ATTRIBUTION.md`.

### Task 6: Site helper
- [ ] `bin/omafocus-hosts` root-owned helper based on accepted marker-block pattern (IPv4+IPv6, validation, 200 max); unprivileged validation tests; README setup/removal commands.

### Task 7: Bar + overlay + views
- [ ] Update `manifest.json` kinds/entry points; rewrite `BarWidget.qml` to bind service/session; `FocusOverlay.qml` shell/router; views for Room, Stats (Day/Week/Month/Year), Tasks (nested), Habits (7-day/streak), Sounds (mixer), Settings (blocking/DND/break overlay/study target/audio).
- [ ] i18n/en.json keys; theme roles only; PlainText everywhere; Style.duration animations; keyboard (Space/1/2/3/M/R/S/Esc).

### Task 8: QA/docs/hardening
- [ ] QA static tests updated; preview offscreen render; `node --test`, python tests, `omarchy plugin validate .`, `omarchy agent look plugin .`.
- [ ] README + AGENTS update, hardening.md rows/evidence, history entry, independent review.

## Review Focus
- Commitment cannot be bypassed by pause/skip/reset/Esc nor by `SUPER+SPACE` universal bind; shell crash releases inhibitor; restart reconciles active commitment.
- State file symlink/FIFO/oversize/corrupt/legacy migration cannot corrupt or hang; writes only on transitions/actions.
- Midnight/pause/abandon credit seconds exactly once; abandoned excludes cycle count but includes elapsed study time.
- Blocking restores DND/hosts/windows/audio on break/exit/crash; no secret/argv/stdout unbounded issues.
- UI Text sinks PlainText/no hex/valid i18n; all views bounded and interactive with nested tasks/habits.
