# Journal and Liquid Glass feedback fixes design (2026-12-19)

## Request

Follow-up to 0.4.1: add the private Journal tab from the earlier research,
using `~/Documents/Journal`, the configured Omarchy dictation backend and
automatic background OpenCode parsing/synthesis with the free DeepSeek V4.1
Flash model; remove the unwanted scribble art visible in Liquid Glass; stop
the commitment-mode timer ghost/shadow behind the transparent shield.

## Approaches

- **Journal storage:** SQLite/state.json was rejected (state is capped at 1 MiB
  and user-owned Markdown is portable); plain one-file-per-day Markdown in
  `~/Documents/Journal/YYYY/YYYY-MM-DD.md` plus derived `.omafocus/analysis/`
  JSON was chosen. `bin/omafocus-journal` is a bounded stdlib-only helper
  (0700 dirs, 0600 files, atomic writes, symlink/FIFO/oversize refusal).
- **Dictation:** hardcoding Hex was rejected because the research asked for the
  configured Omarchy backend. The mic button, `Ctrl+D`, in-app F10/F11 and the
  existing global F10/F11 binds all go through `omarchy-dictation start|stop`;
  the editor stays focused so the backend's paste lands at the cursor. On this
  machine that adapter is `omarchy-dictation-hex` (Parakeet local model).
- **OpenCode bridge:** manual-only/export-only was rejected because the request
  says every new entry is parsed in the background. After a saved non-empty
  entry, a bounded background process runs the installed OpenCode CLI with
  `--agent plan --model opencode/deepseek-v4.1-flash-free --format json
  --archived` and a 90 s timeout. Only the entry text, manual mood/tags and a
  derived profile excerpt are sent. Output is validated JSON and stored under
  `.omafocus/analysis/YYYY-MM-DD.json`; helper code recomputes the cumulative
  profile (tags, weak subjects, totals, scores, notes, recent personal facts)
  deterministically so a model failure never loses earlier data. Saving and
  editing work offline; errors show with Retry/Analyze now.
- **Visual fixes:** the scribble was the four Bezier strokes in `GlassSheen`;
  removed them and kept soft specular falloff, subtle top rim and a lighter
  depth shade. The commitment ghost was the still-visible workspace overlay
  seen through the transparent shield; `FocusOverlay` now unmaps its window
  while `service.committed` is true and returns with keyboard focus restored
  afterward. The top nav moved into a center area between wordmark and right
  controls so seven items never overlap.

## Resulting UI/runtime

- 7th top-nav page `Journal` (`Ctrl+7`); Timeline/search/mood/tags/editor with
  autosave; right OpenCode insights panel with extracted fields and cumulative
  profile; footer hints and tooltips.
- No global Hyprland restyle; original corners/radii and Omarchy accent roles
  stay. No new packages, daemon or direct plugin HTTP/network code; OpenCode
  and mpv/yt-dlp network use is explicit in docs.
