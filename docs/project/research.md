# OmaFocus Room research

Updated 2026-12-16. Research for the memo revision requested by Suva: a Flow-inspired
full-screen study/Pomodoro room with exact study-time tracking and a commitment mode.
No product code is changed while the memo is draft.

## What exists today (v0.1.0)

- Bar widget toggles a full-screen `OverlayWindow`; `Space` starts/pauses; presets
  classic 25/5, deep 50/10, exam 45/10; cycle dots; task intention; auto-start; today's
  completed sessions and focus minutes; state in `~/.config/omarchy/omafocus.json`.
- Missing vs. the new intent: no exact per-session history or stopwatch/flow mode, no
  commitment mode (pause/skip/reset/Esc all still work while running), no weekly stats,
  no DND or forced break screen.

## Omarchy Marketplace scan

Source: `omacom/omarchy-plugin-marketplace` registry (`registry.json`, 7,562 sources,
fetched 2026-12-16). I checked 59 candidate repositories matching focus/pomodoro/timer/
study terms; 44 manifests were focus, study, timer or blocker plugins, including ~30
named Pomodoro or focus-timer plugins. The basic "Pomodoro countdown in the bar" is
saturated. Standouts and what they prove:

| Plugin | Repo | Notable features |
| --- | --- | --- |
| `sphyr.pomodoro` (Pomodoro) | https://github.com/minto-green/sphyr-pomodoro | Timed and Freedom (count-up indefinite) modes, full-screen break overlay, DND integration, repeating chime, streak freezes, 16-week heatmap, tagged taskpad, 30-day stats, `Space`/`Enter` keys |
| `myfryll.better-pomodoro` | https://github.com/myfryll/better-pomodoro | Flow overtime (`+MM:SS` after focus), 16-week heatmap, 30 achievements, streak freeze, daily goals, quotes, EN/RU |
| `io.github.sersah.study-tracker` | https://github.com/sersah/Study-Tracker | Pomodoro + stopwatch, subjects, full-year heatmap, daily goals, session depth (Deep/Focused/Shallow), optional Notion sync |
| `io.github.cretu.focus-must` | https://github.com/Cretu/omarchy-focus-must | Task-first sessions, app whitelist, full-screen `WlrLayer.Overlay` shield on each monitor with exclusive keyboard focus, closes newly launched non-whitelisted windows, app-usage ranking, configurable pause/end rules |
| `omarchy-focus-gate` | https://github.com/codebyvimal/omarchy-focus-gate | Study time unlocks gaming allowance; hard-kills blocked games after 5 AM reset |
| `jvb.omafocus` | https://github.com/jvanbaarsen/omafocus | SelfControl-style domain blocker via root nftables service; survives restart; explicit escape hatch |
| `local.focus` (Bouncer) | https://github.com/BennetMC2/omarchy-focus | To-do list blocks sites/apps until an agent verifies tasks; four strictness modes including lockdown |
| `bottelet.focus-modes` | https://github.com/Bottelet/omarchy-focus-modes | Named modes: DND, `/etc/hosts` site block, quarantines apps, theme switch, keep-awake, hooks |
| `alltopafi.break-timer` | https://github.com/alltopafi/omarchy-break-timer-plugin | 20-20-20-style breaks; full-screen break overlay |
| `cj.focus-garden` | https://github.com/sjdsjadjajdjsa/focus-garden | Gamified timer: a plant grows during focus and reacts to breaks |
| `gruut.zenflow` | https://github.com/Morganczech/omarchy-zenflow | Breathing, meditation, local soundscapes, mindful break reminders |

Also seen: `jvb.omafocus` (timed reboot-resistant blocker, already noted in earlier
research), `io.github.xshubhamg.omafocus` (ambient focus mixer) and `omafocus` (bar
timer) — the name remains crowded; keep `thepathless.omafocus`.

**Gap:** no plugin pairs a deliberately atmospheric full-screen room with a commitment
session that refuses pause/skip/leave, exact study-time logging, and both Pomodoro and
open-ended/Flowtime modes in one keyboard-first flow.

## GitHub and app landscape

- **Pomatez** (https://github.com/zidoro/pomatez, ~4,938 stars): strict mode blocks
  pausing, skipping and resetting a running timer; optional full-screen breaks;
  customizable rules; task list; Extra notifications 60 s before a break; one-monitor
  limitation for full-screen breaks. (README + 2026 reviews)
- **Flow** (https://apps.apple.com/app/flow-focus-pomodoro-timer/id1423210932): the
  inspiration's feature list: Pomodoro timer, session statistics, break notifications,
  app/web blocking, **commitment mode** that makes quitting early harder, custom
  session titles, quotes, calendar/health sync, iCloud sync. Reviews emphasize custom
  session labels, stats stacking up by day/week/month, and a low-ceremony start.
- **Opal** (https://www.getfaithlock.com/resources/opal-app-review): **Deep Focus** is
  non-cancellable once started; Focus Score, reports, schedules, rewards/streaks.
- **Forest** (https://forestapp.cc): Deep Focus blocks non-allowlisted apps and cannot
  be toggled off mid-session; countdown + stopwatch; "Give Up" kills the tree; visible
  history of sessions.
- **Goodtime** (https://github.com/adrcotfas/goodtime, ~1,971 stars): Pomodoro plus a
  count-up **Flow Timer** that accumulates a break budget; detailed stats, DND.
- **Super Productivity** (https://github.com/super-productivity/super-productivity,
  ~24,665 stars): Pomodoro, Flowtime and countdown sessions with break reminders.
- **Flowtime concept** (e.g. Super Productivity issue
  https://github.com/super-productivity/super-productivity/issues/7581): work until
  finished, then take proportional breaks — the pattern behind "Flowmodoro" and
  Goodtime's timer.
- **thepathless/flow** (https://github.com/thepathless/flow): existing local terminal
  app by Suva: Pomodoro, nested todos, habits, ambient mixer, app blocker, daily/month/
  year stats. Useful reference, not the target of this plugin.

## Community signal (last30days, 2026-11-16 to 2026-12-16)

Run: local last30days engine, sources Reddit, GitHub, Hacker News, YouTube, TikTok,
Instagram, podcasts; X was not enabled. Saved raw file:
`~/Documents/Last30Days/pomodoro-timer-app-strict-mode-commitment-features-study-focus-tracking-raw-v3.md`.
Evidence caveats: recent evidence was thin (13 of 38 dated items in the last 7 days);
TikTok/Instagram results were mostly app-promo posts; Reddit returned 15 threads, some
off-topic (r/GTA6unmoderated noise from "focus mode"); YouTube returned one 3-hour
"deep work" Pomodoro video (86k views). Treat social signal as directional.

What surfaced:
- r/GetStudying, "the pomodoro technique has one flaw" (1,404 pts, 48 comments):
  commenters describe reaching flow at ~25 min and not wanting a forced break; ADHD
  users say Pomodoro does not fit everyone. Top comment suggests non-screen breaks.
  https://www.reddit.com/r/GetStudying/comments/1xyj5af/the_pomodoro_technique_has_one_flaw/
- r/productivity, "Favourite pomodoro extension/app/etc?" (12 pts, 22 comments):
  the timer itself is interchangeable; people say switching intervals (50/10) matters
  more, and one mentions Flowmodoro/PotatoTimer.
  https://www.reddit.com/r/productivity/comments/1yl6fni/favourite_pomodoro_extensionappetc/
- r/productivity, "Physical (Pomodoro) Timer with sync to an app?" (15 pts, 16
  comments): desire for timer state that surfaces where you are, not only inside one
  app. https://www.reddit.com/r/productivity/comments/1y2n88p/physical_pomodoro_timer_with_sync_to_an_app/
- r/studytips posts (small, self-promotional): animal study buddy timer; app that
  tests you after each session; both point at accountability and outcome, not more
  timer chrome. https://www.reddit.com/r/studytips/comments/1yenys2/studying_next_to_a_buddy_helps_me_focus_so_we/
  https://www.reddit.com/r/studytips/comments/1yhraat/pomodoro_made_me_feel_productive_but_i_still/
- Hacker News Show HN: PotatoTimer (time tracker, 3.1k hours), LarpLess (open-source
  study tracker detecting distractions locally). https://www.potatotimer.com/ ,
  https://larpless.app/
- TikTok/Instagram app ads show the same axes users are sold on: lock distracting apps
  until the timer ends, earn screen time, rain/ambient sounds, lofi companions,
  streaks and study groups.
- GitHub recent activity was mostly generated PRs, but the recurring feature sets were
  task tracker + analytics dashboard, progress ring, keyboard shortcuts, reminder that
  keeps beeping until acknowledged, locked sessions, and app/site blocking.

## Feature shortlist and recommendation

### P0 — matches the user's stated picture
1. **Room-first flow**: click the bar icon to enter the full-screen room; `Space` starts
   or resumes the timer. Existing shell is a good base.
2. **Mode switch: Pomodoro / Study**
   - Pomodoro keeps the existing presets and cycles.
   - Study is a count-up timer (stopwatch): start with `Space`, stop to finish, log
     exact focused seconds. This directly answers "track exactly how much time I
     studied" and covers the Flowtime/flow-state complaint from r/GetStudying and
     Goodtime/Super Productivity.
3. **Exact session log and study totals**: append each session (start, end, elapsed
   seconds, mode, task/intention, completed/abandoned) so today's total is real elapsed
   time rather than only completed Pomodoro blocks. Show today's exact time in the room
   and bar.
4. **Commitment mode**: toggle before starting. While running: pause, skip, reset and
   `Esc` exit are disabled; the overlay stays full-screen; the timer is derived from
   `endsAt`/start epoch so shell restarts or sleep cannot cheat it. Leaving requires a
   deliberate hold-to-abandon (e.g., hold `Esc` for 3 seconds) which logs the session as
   abandoned instead of completed. This mirrors Pomatez strict mode, Flow commitment
   mode, Opal Deep Focus and Forest Deep Focus at application level.
   - Be explicit: a Wayland client cannot prevent compositor-level shortcuts
     (`SUPER+...` workspace switch, TTY switch, killing the shell) without risky global
     configuration/root hooks. Commitment mode should be honest about being an
     app-level commitment, with optional distraction/exit markers rather than claiming
     an unbreakable OS lock.
5. **Full-screen break overlay + DND**: when a Pomodoro focus block ends, cover the
   screen with the break countdown (already present in `sphyr.pomodoro`,
   `techywilbur.pomodoro`, `alltopafi.break-timer`, Pomatez); silence notifications
   during focus using Omarchy's notification/DND path (as done by `sphyr.pomodoro`).
   Keep it optional and dependency-free.

### P1 — strong evidence, small scope
6. **Weekly stats**: 7-day bars or 16-week heatmap plus daily goal and streak. The
   marketplace leaders (sphyr, better-pomodoro, Study Tracker) all ship this; it makes
   exact study time visible over time without becoming a habit tracker.
7. **Flowtime overtime**: after a Pomodoro focus block ends, count `+MM:SS` overtime
   until you stop, then credit real elapsed time. Seen in Better Pomodoro, Goodtime,
   Super Productivity; addresses the "don't break my flow" complaint.
8. **Keyboard-first controls**: `Space` start/pause; `1/2/3` presets; `M` mode switch;
   `Esc`/`H` hide only when not committed. Helps a full-screen room stay fast.
9. **Session finish cues**: chime and desktop notification; optional repeating alert
   until acknowledged (seen in Pomatez and `sphyr.pomodoro`, and a GitHub request to
   keep beeping until clicked).

### P2 — consider later, only if asked
10. Subject/tags per session and breakdown (Study Tracker does this well; could be
    added to the session log later).
11. Keep-awake during focus and optional theme tint for commitment (Focus Modes).
12. Achievements or plant growth (Better Pomodoro, Focus Garden) - delightful but not
    core; would drift toward a habit game.
13. Notion sync, calendar sync, cloud sync, ambient audio, app/site blocking, root
    helpers, task manager: **out of scope** per memo anti-goals and to avoid duplicating
    `sphyr.pomodoro`, `jvb.omafocus`, `Study Tracker`, `Bottelet.focus-modes`.

## Open questions before build

- Should an abandoned commitment session still count its real elapsed time in "time
  studied" (with a separate failed/abandoned mark), or count zero? Current leaning:
  record real elapsed time but mark it abandoned and do not count it toward Pomodoro
  cycle completion.
- Should Study (count-up) mode have no target, or an optional target duration for
  commitments (needed if commitment is "cannot exit until timer runs out")? Likely a
  target field defaults to 25 min for Pomodoro and requires a target when commitment is
  on.
- Weekly stats: simple 7-day bars + today's total first, or full 16-week heatmap?

## Process note

Artifacts for this research: this file, updated draft `docs/project/memo.md`, and a
`docs/project/history.md` entry. No product code changes while memo is draft; next step
after approval is a small PoC for the commitment session state machine and session log,
then hardening rows and tests.

## Scope expansion (2026-12-16): Flow-style workspace and hard commitment

User expanded intent after the initial research: wants week, month and year stats;
app/site blocking; ambient audio; task manager and habits; and a real OS-level
commitment mode that prevents opening other apps or doing something else until the
timer ends. Reference: https://github.com/thepathless/flow. Memo updated to draft with
the new intent.

### thepathless/flow feature inventory (cloned 2026-12-16)
- Single Python/curses app, plain JSON in `~/.config/flow/`: `config.json`,
  `tasks.json`, `habits.json`, sounds folder.
- Pomodoro (work / short / long breaks, cycles, auto-start, optional session target and
  named countdown to a big date), daily goal (`daily_goal_seconds`, default 2h), and
  persistent `study_total` + `daily_study` map keyed by `YYYY-MM-DD`.
- Stats views: Daily, Habits, Month (calendar heatmap with month navigation and month
  total), Year (monthly bars and year total), plus CSV/JSON export. Current code names
  tabs Daily / Habits / Month / Year; prior README says Daily / Habits / Month-Year.
- Nested to-dos: unlimited subtasks, collapse/expand, progress counts, edit/delete by
  path, sibling/subtask add; no due dates or priorities.
- Habits: name + per-date boolean history, toggle today, streak computed allowing today
  or yesterday as the streak anchor, 7-day grid.
- Ambient audio: mpv one process per active sound with JSON IPC socket, multi-sound
  mixer, volumes; synthesized white/pink/brown/rain/storm/alpha WAVs; downloads CC0 /
  public-domain recordings on first run (rain, thunder, ocean, fireplace, birds, cafe,
  wind) from Wikimedia/archive.org; bundled Krishna flute MP3; optional cava visualizer.
- App blocker: process-name token matching, kills blocked apps during focus, allows them
  during breaks, keeps blocking while paused; `blocked_apps` list in config. Note: the
  current flow script strips legacy `block_web` / `blocked_domains`, so it no longer
  does website blocking itself.

### Hard commitment feasibility on Omarchy / Hyprland
- Host is Hyprland 0.57.2 with Lua config (`hl` API). `/usr/share/hypr/stubs/hl.meta.lua`
  documents `hl.define_submap(name, reset_or_fn, fn)`, `hl.dsp.submap(...)`,
  `hl.get_current_submap()`, and `hyprctl eval <lua>` is available. Existing user config
  already uses `hl.define_submap("omacast", ...)` and the `submap = reset` pattern.
- Hyprland submaps ignore non-universal global binds while active, so a dedicated
  `omafocus` submap can block workspace switching, launcher, terminal and other
  SUPER/ALT shortcuts during a committed session. It can also expose a recovery bind.
- `io.github.cretu.focus-must` proves the in-plugin no-root enforcement primitives:
  full-screen `WlrLayer.Overlay` per monitor, `WlrKeyboardFocus.Exclusive` on the
  focused display, listening to Hyprland `openwindow` events, closing newly launched
  non-whitelisted windows (`hl.dsp.window.close`), moving blocked windows to
  `special:minimized`, and app usage tracking. Needs fallback when a window ignores
  close (move/minimize/shield).
- Limits that cannot be fixed without root/kernel hooks: TTY switching
  (Ctrl+Alt+F*), killing the shell from another TTY/SSH, power button, or network login.
  "Hard lock" = Hyprland global binds blocked + all monitors covered by an input-hungry
  fullscreen overlay + newly opened windows blocked/closed + stale state recovered on
  startup, with an explicit emergency recovery path for crashes. Do not claim it
  survives root or TTY interference.
- Crash safety: if the shell/plugin dies while the submap is active, global keys stay
  captured by that submap until reset. Need a recovery chord defined in the submap
  (e.g. reset dispatcher), startup reconciliation (`hyprctl getoption`/Lua eval or
  `hyprctl dispatch submap reset`), and instructions for `hyprctl dispatch submap reset`.
  Submap can only be defined/loaded by Hyprland config or runtime `hyprctl eval`; verify
  runtime definition in a PoC before committing to the design.

### Site blocking options
- `Bottelet/omarchy-focus-modes` uses a root-owned `/usr/local/bin/focus-modes-hosts`
  helper (pkexec) that rewrites only a marker block in `/etc/hosts`, validates domains,
  rejects malformed marker blocks, caps 200 domains. One-time install, explicit consent.
- `jvb.omafocus` uses a root-owned systemd service + nftables table resolving domains to
  IPv4, refreshes every minute, survives shell restart; has an explicit escape hatch.
- `/etc/hosts` helper is simpler and proven; nftables is stronger and survives shell
  death but more privileged machinery. Either needs a one-time password/install step;
  no-root option is browser-level only (not system-wide). Restore marker block on
  normal exit, crash recovery on next plugin start.

### Ambient audio options
- `xshubhamg/omafocus` (existing OmaFocus ambient mixer) bundles 15 OGGs from Blanket
  sound sources with `SOUNDS_ATTRIBUTION.md` (CC0 / Public Domain / CC BY / CC BY-SA),
  plays one `mpv --loop-file=inf` per active sound via a rootless helper with PID/cmdline
  verification and no autostart. `mpv`, `pw-play`, `paplay` and `ffmpeg` are present here.
- Flow generates noise/rain procedurally and downloads CC0 recordings on first run; for
  a marketplace plugin, bundling offline loops (with attribution) plus optional local
  folder import avoids network calls at runtime. Visualizer needs cava (optional,
  present in flow, not bundled by default).

### Task and habit scope
- Flow parity: nested task outline + habits streaks + 7-day grid + daily/month/year
  study stats + CSV/JSON export. No due dates/reminders/calendar in Flow; those are not
  requested.
- Storage should move beyond the single v1 state file: keep backward-readable state plus
  separate local JSON files (e.g. tasks, habits, history) under the omarchy config dir;
  sanitize all input, bounded tasks/habits, atomic writes, migration from v1.

### Proposed delivery order (after memo approval)
1. PoC: hard commitment lock (runtime submap + multi-monitor overlay + new-window
   guard/crash recovery) and site-block helper lifecycle; verify on real Hyprland.
2. Core: Pomodoro + open study timer, exact session log, day/week/month/year stats,
   commitment mode UI, DND + fullscreen breaks.
3. Workspace: nested tasks, habits, keyboard/mouse UI, exports.
4. Ambient audio mixer (bundled offline sounds + optional local files), polish,
   tests, validation, independent review.

## Architecture research (2026-12-16)

- **Omarchy shell plugin model:** `omarchy-plugin-validate` requires `schemaVersion: 1`, non-empty
  `kinds`, one entry point per kind (`barWidget`, `overlay`, `service`, `panel`, `menu`, `bar`),
  and no symlinks in the plugin tree. `shell.qml` loads a `service` entry point once per enabled
  plugin and injects it into matching bar widgets and panels/overlays when the item declares a
  `service` property (`if ("service" in item) item.service = ...`); `kinds` can include
  `service`, `bar-widget`, and `overlay` together. Current OmaFocus has no service, so both
  widgets write the file directly.
- **Marketplace security guidance** (`wbso-ai/omarchy-plugin-security-skill` SKILL.md, derived
  from 5,130 marketplace submissions): every `Text` needs `textFormat: Text.PlainText`; host
  components/notifications need plain-text stripping/caps; never pass data into shell strings,
  use argv arrays and fixed absolute executables with a clear environment; `FileView` preload and
  `atomicWrites` are unsafe for private state (follows symlinks, 0644 temps); state files need a
  small descriptor-validated helper (O_NOFOLLOW/O_NONBLOCK, fstat, owner/nlink/mode checks, byte
  caps, mkstemp same-dir temp, fsync, rename, fsync dir); root helpers must be installed to a
  root-owned path in a visible terminal, never pkexec a file from the plugin checkout; do not
  rewrite shared Hyprland/Omarchy config; reset submap/block/audio on removal or crash; no
  network/TLS/credential surface in this plugin.
- **Hyprland 0.57.2 primitives:** `/usr/share/hypr/stubs/hl.meta.lua` documents
  `hl.define_submap`, `hl.dsp.submap`, `hl.get_current_submap`; `hyprctl eval <lua>` exists;
  local `~/.config/hypr/bindings.lua` already uses `hl.define_submap`. Focus Must's Service.qml
  shows the accepted pattern for listening to `Hyprland.rawEvent`, handling `openwindow`,
  closing/moving windows with `Hyprland.dispatch("hl.dsp.window.close(...)")`, and per-monitor
  `WlrLayer.Overlay` shields with `WlrKeyboardFocus.Exclusive`. Reviewers require any value fed
  to `hyprctl eval` to be fixed/validated; our submap Lua will be a constant.
- **State/UI patterns:** Study Tracker uses a single QML Singleton store with a persistence
  helper and history/session records; Focus Must splits pure `Model.js` + `Service.qml` +
  `storage.py`; Better Pomodoro spins a Python/SQLite engine (more moving parts than needed).
  Quickshell's own `service` plugin facility means OmaFocus does not need a Singleton hack or an
  external daemon.
- **Audio options:** Quickshell has no built-in media player module; `qt6-multimedia` and `mpv`
  are in the Omarchy base environment here. `qml6` loads `QtMultimedia` MediaPlayer/AudioOutput
  successfully offscreen; xshubhamg/omafocus uses a `mpv` helper and 15 vendored OGGs (some over
  512 KiB, a marketplace scanner caution). Decide in PoC whether Quickshell loads QtMultimedia
  directly; if yes, pure QML playback is fewer moving parts; otherwise use a bounded mpv helper.
- **Site blocking:** Bottelet focus-modes' root-owned `/usr/local/bin/focus-modes-hosts` helper
  is the accepted reference for marker-blocked `/etc/hosts` edits (domain validation, marker
  integrity, root ownership checks); janhesters omarchy-focus uses pkexec edits; jvb.omafocus
  uses a root nftables service. `/etc/hosts` + one-time root-owned helper is the smallest
  dependency footprint; needs explicit user consent and a setup command in a visible terminal.
- **Environment:** `python3` is installed as an Omarchy dependency (`pacman -Qi python`), so a
  stdlib-only state/hosts helper adds no new package; `qt6-multimedia` is in
  `/usr/share/omarchy/install/omarchy-base.packages`; `mpv`, `pw-play`, `paplay`, `ffmpeg` are
  present locally. Plugin js tests run with `node --test`; plugin validation with
  `omarchy plugin validate .`.

## Audit follow-up (2026-12-16)

A full audit of the memo and architecture is in `docs/project/audit-2026-12-16.md`.
Key corrected facts: live Hyprland config has one `submap_universal` bind
(`SUPER+SPACE` omacast) so a submap alone is not a complete lock; Quickshell exposes
`ShortcutInhibitor` and Hyprland source (`canInvokeNow`) suppresses keybinds while it is
active (0 active `dont_inhibit` binds); Quickshell `Process` has no close-stdin so the
state helper must use line-framed stdin; Quickshell issue #1242 makes out-of-process mpv
audio (already in Omarchy base via owe) safer than in-shell QtMultimedia; `/etc/hosts`
site blocking is bypassed by browser DoH/VPN/cache and needs timeout-wrapped pkexec; the
512 KiB marketplace limit applies to scanned text, not `.ogg` assets. Architecture and
memo wording updated accordingly; no product code changed.
