# Journal feature research and proposal (2026-12-19, implemented in 0.4.2)

This is a design exploration for the idea of adding a private study/life
journal to OmaFocus, with Hex dictation and optional OpenCode-assisted
reflection. No product code was written for this yet; it should be agreed and
specced before implementation.

> **Implemented in 0.4.2.** See `docs/superpowers/specs/2026-12-19-journal-and-liquid-glass-fixes-design.md` for the final design. Open questions resolved: files live in `~/Documents/Journal`; Journal is the 7th nav page (`Ctrl+7`); mood/tags/search/timeline + OpenCode extraction of NEET PG/GT scores, weak subjects, study hours, questions, to-dos, personal life and relationships plus cumulative profile synthesis are implemented; parsing runs automatically in the background on saved non-empty entries through the local OpenCode CLI with the free DeepSeek V4.1 Flash model; dictation uses the configured Omarchy backend via `omarchy-dictation` and keeps the editor focused for its paste.

## What journaling apps do well

- **Apple Journal**: one obvious capture action, calm single-card entry,
  suggestions/prompts to remove blank-page friction, simple feed, on-device
  processing, accessibility (VoiceOver, larger text, contrast, reduced motion).
- **Day One**: timeline with title/first lines/thumbnail, calendar and media
  views, multiple journals, tags, pins, "On This Day", streaks, multiple entry
  types (text, photo, audio), optional AI title suggestions; criticized for
  dated look, clutter from upsell/AI icons, and subscription cost.
- **Stoic**: morning/evening ritual, quick mood check-in, one clear card to
  start, prompts, reflective trend view; praised for calm typography and
  dark/light restraint; criticized for duplicate prompts and feature creep.
- **Journey / Daylio / TAEONIA / MoodHaven**: mood, tags/activities, calendar
  and mood heatmap, correlations/insights, search, attachment/voice notes,
  local-first/privacy-first storage, PIN/lock options.
- **Papyra**: one plain Markdown file per day
  (`journal/YYYY/YYYY-MM-DD.md`), optional mood 1–5, focused writing mode,
  calendar of moods, "On This Day", voice notes, user-owned files.
- **Wickly / Cairn / Reflect-like tools**: local-first Markdown/JSON storage,
  custom templates, full-text search, timeline + calendar + tags, privacy as a
  feature rather than an upsell.

### Patterns worth adopting in OmaFocus

1. One calm editor page for the selected day, always ready to type, with
   autosave; avoid a busy dashboard inside the writing surface.
2. A quick 5-level mood selector and lightweight tags/subjects; tags become
   filters rather than required metadata.
3. A left timeline/calendar/list on wide screens; "Today" always one key away.
4. Plain-text Markdown files, one per day, user-owned and easy to back up or
   export—not stuffed into the bounded `state.json` (which currently caps at
   1 MiB and is written atomically by `omafocus-state`).
5. Writing prompts/templates for exam prep (daily check-in, mock test
   reflection, weekly review) but never forced.
6. "On This Day" and simple trends (study minutes, questions done, mock score,
   mood) computed locally without AI; privacy and dark/light accessibility.
7. A prominent dictation button, with recording/time state visible and the
   final transcript inserted into the editor (not lost to clipboard timing).

## Hex and Omarchy dictation facts (verified locally)

- Omarchy default dictation backend is `hex`
  (`~/.config/omarchy/defaults/dictation` contains `hex`); `/usr/bin/hex`
  v3.8.1 is installed with the Parakeet Unified English model.
- `hex dictation start`, `hex dictation stop --print`, `hex dictation toggle`,
  `hex dictation cancel` control dictation. `--print` returns the final
  transcript on stdout instead of pasting it; exit 3 = Hex not running, exit 4
  = no speech heard. `hex start` opens Hex if needed.
- `hex history --since 3d --json` returns retained dictations (`entries[]` with
  `timestamp_ms`, `application`, `mode`, `kind`, `final_text`; default
  retention one week). This can recover a transcript or offer recent
  dictations, but is not durable long-term storage.
- `omarchy-dictation-hex` implements Omarchy's global push-to-talk by starting
  Hex and stopping with `hex dictation stop --print`, then pasting the text
  through `omarchy-clipboard-paste-text --universal` (Ctrl+Shift+V in
  terminals). Calling `hex` directly from the Journal page lets us capture the
  transcript and append it to the editor without stealing focus or depending
  on clipboard paste.
- User's live bindings already route dictation separately from the menu (F10/F11
  etc.); the Journal mic button would be a separate explicit control in
  addition to global dictation.

## Proposed implementation (for agreement before building)

### Phase 1 — Local-first Journal tab

- New `Journal` page reachable from top nav and shortcuts (would become the
  7th page / `Ctrl+7`; nav order would need approval, e.g. Timer, Stats,
  Ambient, Journal, Tasks, Habits, Settings).
- Layout on wide screens: left column timeline/calendar with today / past days
  (entries with mood/word count), search field, and "Today" button; right
  column the day page: date header, 5-level mood selector, subject/tag chips,
  optional daily prompt, large plain-text editor with autosave (debounced),
  word count, and a mic button.
- Files: new stdlib-only helper `bin/omafocus-journal` (`/usr/bin/python3 -I -S`,
  owned `0700`/`0600`, bounded line-framed JSON commands) storing one Markdown
  file per day under `$XDG_DATA_HOME/omafocus/journal/YYYY/YYYY-MM-DD.md`
  (default `~/.local/share/omafocus/journal/`). Frontmatter carries date,
  mood, tags/subjects, and optional study metrics; body is free Markdown/plain
  text. No network, no new packages, no daemon; state.json only keeps small
  UI/index settings.
- Hex dictation: mic button starts `hex dictation start` (starting Hex if
  needed), changes to a recording indicator, and a second press runs
  `hex dictation stop --print`; the captured transcript is inserted into the
  editor at the cursor/end and saved. Handle exit 3/4 with short inline
  messages; no audio is uploaded from the plugin (Hex's own local model does
  transcription).
- Search/timeline/On This Day computed by the helper over the private journal
  directory with bounded reads; no filesystem browsing outside that folder.
- Keyboard: `Ctrl+7`/nav to Journal, `N` new/today entry (if editing, normal
  typing), `Ctrl+D` or button for dictation, `Esc` returns to room; Tab works
  through controls. All text is plain text (`Text.PlainText`) and follows the
  active Omarchy/Liquid Glass appearance.

### Phase 2 — Exam personalization (local analytics, no AI required)

- Optional quick fields in the day header/frontmatter: actual study minutes,
  questions done, mock/GT test name + score/accuracy, weak subject tags, energy
  and mood. Could also derive "timer hours" from OmaFocus sessions to compare
  planned timer time with what the user reports in their journal.
- Journal insights card/view: study minutes and questions trend, mock score
  line chart over time, subject frequency/weak-subject list, mood trend and
  simple correlations, all local; NEET PG 2027 countdown/goal in Settings
  (exam date/config) if wanted.
- Quick prompts/templates tailored to NEET PG (daily check-in, mock test
  post-mortem, weekly review, gratitude/relationships), stored locally and
  editable.

### Phase 3 — Optional OpenCode bridge (explicit, opt-in)

- Do not silently send private journal text to a model. Add an explicit
  button/command such as "Summarize with OpenCode" that runs the locally
  installed `opencode` CLI (or writes a review request file) with the selected
  entry, producing a draft summary/structured extraction (mock scores, weak
  subjects, action items) that the user reviews before saving. Network/model
  use and cost would be governed by the user's OpenCode configuration.
- Alternative zero-network option: export a daily/weekly Markdown digest to a
  folder the user's OpenCode/agent session can read on request; the OmaFocus
  plugin itself stays network-free.

## Open questions before implementing

1. Where should journal files live (default `~/.local/share/omafocus/journal/`
   or a user-chosen folder such as `~/Documents/Journal`)? Is encryption/PIN
   needed, or is private `0700` local Markdown enough?
2. Should the Journal be a top-nav page (`Ctrl+7`) as proposed, or a panel
   inside the Timer page ("general tab")?
3. Which structured fields do you want first: mood, subjects/tags, actual study
   hours, questions done, mock test scores/accuracy, energy, relationships?
   Do you want NEET PG 2027 countdown/profile in Settings?
4. Should OpenCode parsing be a manual button (and may it send text to the
   configured model), or should OmaFocus only export local files for OpenCode?
5. Dictation preference: button-only mic (`hex dictation start/stop --print`)
   inserting directly into the editor, plus the existing global shortcut as is?
