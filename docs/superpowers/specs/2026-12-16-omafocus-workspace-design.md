---
status: proposal, awaiting approval
updated: 2026-12-16
---

# OmaFocus Room architecture proposal

## Intent

Make OmaFocus the local-first focus workspace for Omarchy: a full-screen room opened
from the bar, exact study timing, Pomodoro and open-ended modes, day/week/month/year
stats, nested tasks, habits, offline ambient sound, app/site blocking, and a hard
commitment mode. Built clean and deep with minimal dependencies, no bloat, no network.

## Approaches considered

1. **Recommended: one QML service owner + pure JS models + two tiny stdlib helpers.**
   - `Service.qml` is the only state owner and the only component that touches side
     effects. Bar widget and overlay receive it through the shell's normal `service`
     injection (confirmed in `shell.qml`: items with a `service` property get
     `shell.serviceFor(pluginId)`).
   - All business logic lives in small pure `.pragma library` JS modules, testable with
     `node --test`. QML views are dumb bindings and inputs.
   - Small helpers only where the OS boundary requires them:
     - `bin/omafocus-state`: Python 3 stdlib helper for safe bounded reads and atomic
       private writes of the state document.
     - `bin/omafocus-audio`: tiny mpv reconcile/stop controller (mpv already ships in
       Omarchy base via owe) so audio failures cannot crash the desktop shell.
     - `bin/omafocus-hosts`: optional root-owned helper for `/etc/hosts` marker-block
       site blocking, installed once to a root-owned path in a visible terminal.
   - Audio runs out-of-process via mpv. QtMultimedia does import and instantiate in
     Quickshell (verified offscreen), but an open Quickshell issue (#1242) reports a
     SIGSEGV in QAudioContext/PipeWire on audio-device unplug that takes down the whole
     shell; keeping audio out of the shell process is the safer default. QtMultimedia
     stays an optional fallback only if the mpv helper is not workable.
   - No daemon, no SQLite, no Python app engine, no IPC socket, no network, no new
     packages.

2. **Python backend engine + QML views** (Better Pomodoro / Focus Must style).
   - Python owns timer/storage/audio, QML speaks JSON lines or reads SQLite.
   - Works and has marketplace precedent, but duplicates state across process
     boundaries, adds startup/error/lifetime handling, and needs an event protocol for
     something a single Quickshell service already does. Rejected: more moving parts
     for no capability gain.

3. **Port or wrap `thepathless/flow`**.
   - Rejected by user: it was an earlier, incomplete project and not a template. It is
     Python/curses with different constraints; porting it would import its structure and
     problems. We keep only useful product ideas (nested todos, habit grid, stats).

## Constraints from research

- **Validator:** `manifest.json` needs `schemaVersion: 1`, `kinds` plus matching
  `entryPoints` (`service`, `barWidget`, `overlay`), relative existing files, no
  symlinks in the repo. `barWidget.defaultSection` must be a valid bar section.
- **Shell injection:** a service plugin is instantiated once by `shell.qml`; bar widgets
  and overlay/panel entries receive it as `item.service` when they declare that
  property. Overlay contract stays `open(payload)` / `close()` / `opened`.
- **Marketplace security review:** every `Text` sets `Text.PlainText`; host components
  and notifications get plain, stripped, capped strings; no data in shell strings; argv
  arrays with fixed executables and minimal env; `FileView` must not preload untrusted
  files or write private state; state files need descriptor-validated helper I/O,
  unpredictable same-dir temp, fsync, atomic rename, owner/mode checks; root only from a
  root-owned installed helper, never from the plugin checkout; Hyprland/Omarchy shared
  config is never rewritten; no network; bounded everything; cleanup on removal.
- **Hyprland 0.57.2 (audited against source):** `hyprctl eval`/`repl` exist and
  `hl.define_submap` exists, but submap matching only filters binds by submap unless
  the bind has `submap_universal = true`; all matching binds are invoked. There is no
  Lua API to list or disable existing binds (`hl.unbind` removes by key globally). The
  live config has one universal bind, `SUPER + SPACE` -> omacast launcher, so a submap
  alone is not a complete lock. Quickshell Wayland exposes `ShortcutInhibitor`
  (verified in QML); Hyprland's `canInvokeNow` skips keybinds while a shortcuts
  inhibitor is active unless a bind has `dont_inhibit` (active count here: 0). VT
  switching is handled before the keybind manager and stays outside client control.
  Focus Must proves `Hyprland.rawEvent` (`openwindow`), per-monitor `WlrLayer.Overlay`
  shields and `WlrKeyboardFocus.Exclusive`. Data into `hyprctl eval`/`dispatch` must be
  constants or validated (`^0x[0-9a-f]+$` addresses).
- **Environment:** Omarchy base has `qt6-multimedia`; `python3` is required by Omarchy;
  `mpv` is pulled in by Omarchy base package `owe`; `pw-play`/`paplay` exist locally.
  Quickshell's `Io.Process` has `command` (string list), `clearEnvironment`,
  `environment`, `stdinEnabled`, and `write(string)`, but no close-stdin call, so
  helper input must be line-framed and bounded rather than read to EOF.

## System shape

```
manifest.json                    kinds: service, bar-widget, overlay
Service.qml                      single owner: state, actions, persistence, controllers
BarWidget.qml                    compact status; click toggles focus overlay
FocusOverlay.qml                 full-screen workspace shell + view router; open/close API
model/
  Schema.js                      version, bounds, normalize, migrate v1 -> v2
  Timer.js                       modes, phases, epoch invariants, completion, abandonment
  Stats.js                       splitting days, week/month/year views, streaks, goals
  Tasks.js                       nested task tree ops and bounds
  Habits.js                      habits, sparse date history, streaks, 7-day grid
  Plain.js                       plain-text stripping/capping for host sinks
controllers/
  LockController.qml             shortcuts inhibitor, shields, window guard, recovery
  BlockController.qml            app class blocking via Hyprland events
  HostsBlock.qml                 site block helper invocation/lifecycle
  AudioController.qml            offline ambient mixer
  NotifyController.qml           DND, chimes, notifications
views/
  RoomView.qml StatsView.qml TasksView.qml HabitsView.qml SoundsView.qml SettingsView.qml
components/                      Ring, Segmented, ActionButton, HoldBar, Shield, BreakScreen
bin/
  omafocus-state                 python3 -I -S stdlib, 0700/0600, bounded, atomic
  omafocus-audio                 mpv reconcile/stop helper with owned-process checks
  omafocus-hosts                 root helper source (installed once to root-owned path)
sounds/                          short offline loops + ATTRIBUTION.md
i18n/en.json
tests/                           node model tests, python helper tests, QA static tests
```

### Data flow

- `Service` loads the one state document through `omafocus-state`, normalizes/migrates
  it with `Schema.js`, then exposes plain properties and named actions to QML.
- UI never reads or writes the state file. It calls `service.<action>()`, and renders
  `service` properties. Bar widget and overlay stay snapshots of the same truth.
- Flow: UI/intent -> `Service` action -> pure model function -> new state assigned ->
  persistence queued -> side-effect controllers reconciled to the new state.
- Tick: one `Timer` runs only while a session/break is active; time is always derived
  from epoch timestamps (`startedAt`, `dueAt`, accumulated seconds). A tick never writes
  to disk. Shell restart or suspend resumes the same second.
- Controllers are idempotent: `apply(state)` compares desired vs active, `release()`
  reverts. On service startup they reconcile stale lock/block/DND/audio state before
  showing UI.

### State document and persistence

- Path: `$XDG_STATE_HOME/omafocus/state.json` (default
  `~/.local/state/omafocus/state.json`), directory 0700, file 0600. One document, one
  schema version, one migration:
  - v1 `~/.config/omarchy/omafocus.json` is read through the safe helper, normalized,
    and written as v2. The old file is left untouched and noted in README/removal.
- Sections: `schemaVersion`, `settings`, `session`, `commitment`, `blocking`, `tasks`,
  `habits`, `days` (`YYYY-MM-DD -> {focusSec, breakSec, sessions}`), `sessions`
  (bounded recent log), `ui`.
- Hard bounds (validated in `Schema.js`, re-checked before save): document <= 1 MiB;
  tasks <= 500 with depth <= 8 and labels <= 200 chars; habits <= 100 with sparse
  completed dates <= 4,000 each; days <= 4,000; session log <= 2,000 entries; domain
  list <= 200; app class list <= 200; every string stripped of control chars and capped.
  Use arrays / null-prototype maps, never attacker-keyed objects.
- Write policy: save on user actions, phase transitions, settings changes, and commitment
  engage/release. Debounce text edits ~150 ms; no timer ticks. Single-flight queue in
  `Service`; `omafocus-state write` receives one bounded line of JSON on stdin
  (`stdinEnabled: true`, `write(JSON.stringify(doc) + "\n")`; Quickshell Process has no
  close-stdin call, so the helper reads one line up to the cap, never to EOF) and
  atomically replaces the file. Load failure (oversize, symlink, malformed, unreadable)
  fails closed: show a plain error, do not overwrite the file. `ENOENT` creates defaults.
- Helper implementation follows the accepted security pattern: `/usr/bin/python3 -I -S`
  (stdlib only), `O_NOFOLLOW | O_NONBLOCK`, `fstat` regular/uid/nlink/mode, bounded read
  `limit + 1`, `mkstemp` in the verified 0700 directory, `fchmod 0600`, write loop,
  fsync, rename, fsync directory, safe error messages.
- Timer/session invariants:
  - `session`: `mode` (`pomodoro` / `study`), `phase` (`focus`/`short`/`long`), `status`
    (`idle`/`running`/`paused`), `preset`, `plannedSec`, `startedAt`/`dueAt`,
    `accumulatedSec`, `taskId`/`intention`, `commitment` flag, `overtimeSec` (Flowtime).
  - Completion is idempotent and derived; elapsed is derived from wall clock, so restart
    cannot cheat. Mid-session pause (non-commitment) stores accumulated time.
  - On session end, real elapsed focus seconds split across local-day boundaries into
    `days`; `sessions` records `{id, mode, startedAt, endedAt, focusSec, task, tag,
    completed|abandoned}`. Pomodoro completion increments cycles; abandoned does not
    count toward the Pomodoro cycle, while real elapsed time is still recorded (default
    proposal, cheap to change).
  - `commitment` section stores `active`, `targetEndsAt`, `startedAt`, pre-lock `dndBefore`,
    site-block active state. It is written before any lock side effect so crash recovery
    knows what to undo.

### Feature mechanics

**Timer modes.** Pomodoro presets (classic/deep/exam + custom durations/cycles) and
Study count-up stopwatch with optional target. Flowtime overtime: when a Pomodoro focus
block expires, count `+MM:SS` until stopped, then credit real elapsed time. Auto-start,
optional daily goal. Keyboard: Space toggles start/pause except during commitment; 1/2/3
presets; R reset; S skip; Esc/H hide only when not committed.

**Stats.** Derived on demand from `days` + `sessions` (no stored aggregates to drift):
Today/Week/Month/Year tabs. Month = calendar heatmap with month navigation and total;
Year = 12 month bars + year total; daily goal progress; streaks from `days`. CSV/JSON
export optional after core, written by helper to a user-chosen directory (no predictable
temp path).

**Tasks and habits.** Pure nested task tree (add sibling/subtask, rename, toggle,
collapse, delete, progress counts), no dates/priorities. Habits: name + sparse set of
completed dates, toggle today, streak allowing today or yesterday anchor, 7-day grid,
grouped in the Habits stats view. Both bounded and sanitized; all state changes through
pure model functions.

**Commitment lock (hard within Hyprland, with a 10-second deliberate escape).**
- Engage order: validate session -> persist `commitment.active` + target -> enable DND
  (record prior state) -> apply site block if configured -> raise full-screen shields on
  all monitors (exclusive keyboard on the focused display) -> activate `ShortcutInhibitor`
  on the focused shield -> start window guard -> log/notify.
- Primary lock is Wayland `ShortcutInhibitor` on the focused shield plus exclusive
  keyboard focus. Hyprland source (`CKeybindManager::canInvokeNow`) skips keybind
  dispatch while an inhibitor is active unless a bind carries `dont_inhibit` (none in the
  current config). This suppresses normal binds and universal binds such as the live
  `SUPER + SPACE` omacast launcher. The inhibitor belongs to the shell surface, so a
  shell crash automatically releases it rather than leaving the compositor stuck in a
  submap. Re-assert keyboard focus when monitors/workspaces/layers change. No Hyprland
  submap and no shared config edits in the primary design.
- Fallback only if the PoC shows the inhibitor fails: an optional submap (with explicit
  user opt-in) still cannot suppress `submap_universal` binds and can trap the keyboard
  if the shell dies; it would require a recovery bind and stale-submap reset. Do not
  promise a hard lock on that path.
- Window guard: listen to `Hyprland.rawEvent`; while committed, any newly opened window
  is closed via `Hyprland.dispatch("hl.dsp.window.close(...)")` with validated address;
  if it refuses close, move to `special:minimized`; shields cover every monitor and
  capture pointer input. Layer-shell surfaces other than our shields (launcher, OSD,
  notifications) are not toplevel windows, so they are not caught by `openwindow`; DND,
  the shortcuts inhibitor and shield stacking must prevent them from stealing focus, and
  the PoC must verify this against omacast and notifications.
- Normal exit: timer completes -> release in reverse order (disable inhibitors/lower
  shields, clear hosts, restore DND, stop/keep audio per setting, restore hidden windows,
  persist). Abandon: hold `Esc` for 10 seconds in the shield/room (visible hold progress)
  -> release and log session `abandoned`. `Space` does not pause while committed;
  skip/reset/hide are disabled.
- Crash recovery: on service startup, if `commitment.active` and target is future,
  re-apply lock; if expired/stale, release and clean leftovers. An inhibitor vanishes with
  the shell, so the desktop does not remain keyboard-trapped; a hung shell is recovered
  with the normal Omarchy shell restart or a TTY. If the fallback submap were ever used,
  document `hyprctl dispatch 'hl.dsp.submap("reset")'` and its recovery bind.
- Honest limit: TTY switching (`Ctrl+Alt+F*`, handled by Hyprland before keybinds), another
  TTY/SSH, root, power button cannot be blocked by a Wayland client; README must say this,
  not overclaim.

**App blocking (no root).** Hyprland window classes are the unit. Users pick from currently
running windows or type a class. During focus, newly opened blocked windows are closed;
existing blocked windows move to `special:minimized` and are restored on break/exit. During
commitment every non-OmaFocus window is blocked (allowlist empty). Event-driven, no
polling, bounded class strings. CLI/TTY launches and processes without windows are out of
scope; shields and ShortcutInhibitor cover the desktop while committed.

**Site blocking (one-time root helper).** Optional, explicit user action. A small root
helper source ships in `bin/omafocus-hosts`; README/Settings show the visible-terminal
install command that copies it to a root-owned path (e.g.
`/usr/local/bin/omafocus-hosts`) and the matching one-line removal command. The helper
validates domains itself (labels, length, no IP/localhost/self), manages one marker block
in `/etc/hosts` (IPv4 mapping plus IPv6 mapping for each domain and `www.`), preserves
every other byte, rejects damaged markers, and exposes `--set <domains...>` / `--clear`;
max 200 domains. Plugin calls the fixed root path with argv arrays through `pkexec`
wrapped in a fixed timeout (e.g. `/usr/bin/timeout 120 ...`) so an unanswered polkit
dialog cannot hang the shell, never through a shell. Crash recovery clears a stale marker
block on next start; removal instructions include `--clear`. Limitations must be stated
plainly in README: `/etc/hosts` blocks hostnames only (no wildcards/URLs), and browsers
with DNS-over-HTTPS/Secure DNS, VPNs, proxies or cached DNS can bypass it; it is friction,
not a firewall. An optional polkit rule scoped to the exact root-owned helper and user may
be documented to avoid a prompt per block change.

**Ambient audio.** Bundle a small offline pack of short OGG loops with an
`ATTRIBUTION.md` (CC0/CC BY/PD sources). Keep loops short to keep the repo lean; the
marketplace baseline scans known script/text formats and does not scan `.ogg` assets
(the 512 KiB per-file limit is for scanned text files, not audio), and total scanned text
must stay under 1,000 files / 8 MiB. Playback goes through the tiny `bin/omafocus-audio`
helper driving `mpv --loop-file=inf` (one process per active sound, owned-process/identity
checks, reconciled on state changes and stopped on release/removal/startup), keeping
audio out of the Quickshell process. Per-sound and master volume; selection/volumes
persist, audio never autostarts unless user opts in; stop on service destruction/removal.
User file import is deferred (path/security surface) unless asked.

**UI/theme.** One full-screen overlay with a compact view rail (Room, Stats, Tasks,
Habits, Sounds, Settings/Block). All colors from Omarchy theme roles, no hardcoded hex,
all animations via `Style.duration()`, every `Text` has `textFormat: Text.PlainText`
(including literal-only ones), static strings pass through `Plain.js` before host
components/notifications. FocusOverlay stays keyboard-first; mouse works. Compose views
from small components instead of growing one file.

### Reliability, security and cleanup summary

- One writer, one document, atomic helper writes, bounded schema, normalized unknown
  input; no per-second writes or polling loops.
- Commands are argv arrays, fixed executables, minimal explicit env; no shell strings;
  `hyprctl` values are validated hex addresses or constant Lua.
- No network, no credentials, no telemetry, no background daemon; only system packages
  already in Omarchy base (`python3`, `mpv` via `owe`); QtMultimedia is not required for
  the primary audio path.
- Root boundary limited to `/usr/local/bin/omafocus-hosts`; helper trusts nothing
  from plugin dir; plugin never elevates bytes from the checkout.
- Release/recovery order is explicit; startup reconciles stale inhibitor/shields, hosts,
  DND, windows, audio. README removal section lists exact state dir, installed root
  helper and clear command, migration leftovers, and what survives removal.

## Testing and acceptance

- `node --test tests/*.test.mjs`: pure models (timer phase/epoch/recovery/midnight split,
  schema/migration/bounds, nested tasks, habits/streaks, stats month/year/streak,
  plain-text helper, action normalization).
- `python3 -m unittest` (or run script): state helper symlink/FIFO/oversize/mode/atomic/
  failure tests; hosts helper domain/marker/refuse/permissions tests.
- QA static tests: manifest validate, plain-text audit, no hex, animation duration,
  no shell strings/network/oversized files/symlinks, attribution present.
- Offscreen QML render previews for each view; `omarchy agent look plugin .`; real
  desktop PoC evidence for shortcuts inhibitor/overlay/guard/hosts/DND/audio.
- Hardening table rows (5-10) to be written before build; independent `review` subagent
  against hardening.md and UI; fix and re-run; no success claims without output.

## PoC first (riskiest assumptions, throwaway)

After memo/architecture approval, before hardening, verify in a small timeboxed spike:
1. Quickshell `ShortcutInhibitor` + multi-monitor `WlrLayer.Overlay` exclusive-keyboard
   shields: prove global shortcuts are blocked, including the live universal
   `SUPER + SPACE` omacast launcher, and that layer surfaces/notifications cannot steal
   focus; prove release on session end and automatic release on shell crash. Also check
   `Hyprland.rawEvent` `openwindow` close/minimize guard. Only if this fails, evaluate a
   submap fallback with its known universal-bind and crash-trap caveats.
2. `mpv` audio helper: playback two loops with volumes, stop/reconcile, kill/reap owned
   processes on release and after a simulated shell restart; verify no leftovers after
   plugin removal.
3. Root hosts helper installed to a root-owned path + marker set/clear + timeout-wrapped
   pkexec + crash cleanup; prove no plugin-dir elevation and correct refusal behavior.
4. State helper with line-framed stdin (no close-stdin), symlink/FIFO/oversize/mode/atomic
   tests; manifest validation via `omarchy plugin validate .`.
Record go/no-go evidence in history; update architecture if a primitive fails. Only then
build production modules.

## Delivery phases

1. **PoC** (above), recorded.
2. **Core**: service owner + schema/persistence helper + v1 migration + pure models +
   bar/overlay room + Pomodoro/Study/Flowtime + exact session log + day/week/month/year
   stats.
3. **Commitment**: ShortcutInhibitor + shields, window guard, hold-10s abandon, DND,
   break overlay, crash/restart reconciliation.
4. **Blocking**: app class blocker + site helper setup/teardown/recovery.
5. **Workspace**: nested tasks, habits, stats integration, optional exports.
6. **Audio + finish**: offline mixer, polish, i18n, security/QA hardening, README/marketplace
   prep, independent review.

## Open decisions for the user

1. **Lock mechanism** - drop the Hyprland submap/emergency chord and use Quickshell
   `ShortcutInhibitor` + exclusive-keyboard shields (recommended: blocks even universal
   binds, no stuck keyboard if the shell dies, one less config surface). If you insist on
   a submap fallback, it needs a recovery chord and cannot block universal binds.
2. **Site blocking one-time root helper** - accept installing a root-owned helper in a
   visible terminal and a timeout-wrapped `pkexec` prompt when the site block changes?
   Alternative is no-root browser-only blocking (weaker, extra moving parts). Note
   `/etc/hosts` is bypassed by browser DoH/VPN/cache.
3. **Abandoned sessions** - default: record real elapsed study time marked abandoned, don't
   count toward Pomodoro cycle. Change to zero credit if you prefer.
4. **Ambient audio** - default: bundled offline loops only, no user file import in v1;
   played via mpv helper (already in Omarchy base). Add local file import later only if
   you want it.

## Explicit non-goals (ponytail cuts)

No daemon or background service, no SQLite, no Python app logic, no network/accounts/
sync, no calendar/due dates/reminders beyond timer, no process killing or firewall/nftables
machinery, no general launcher or habit games, no user sound import in v1, no port of
`thepathless/flow`.
