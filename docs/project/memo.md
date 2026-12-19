---
status: approved
updated: 2026-12-19
---

# OmaFocus Room memo

## What I want it to be
A Flow-inspired, local-first focus workspace for Omarchy that feels polished and ready to use all day, built clean and deep with as few dependencies as possible. Clicking the bar icon opens a big floating card (with a Full screen button) where Total Timer is the default and Space starts/stops; today's study total and the day-rollover time are visible and user-editable, with exact day, week, month and year stats (including mini-month heatmaps inside each month of Year). It includes a Pomodoro mode with reset, editable nested tasks, editable daily habits, a configurable daily goal, and a flexible commitment mode that locks the desktop within Hyprland while still allowing pause/save and always keeps logged time (hold Esc 10 seconds to end). Ambient sound is independent of the timer: an equal-loudness card-grid mixer with keyboard controls and visible shortcut hints at the bottom, lofi study loops, the ability to add YouTube live/video links and delete sounds. It includes a private Journal tab with one local Markdown file per day in `~/Documents/Journal`, calm writing, timeline/search, mood/tags, Omarchy dictation, F10/F11 dictation compatibility, and automatic background OpenCode parsing using the free DeepSeek V4.1 Flash model to extract NEET PG/GT scores, weak subjects, study hours, questions done, to-dos, mood, personal life and relationships while synthesizing tags and insights over time. The whole plugin follows the active Omarchy theme by default and includes Appearance settings for accent, glow, opacity, visual intensity and an optional EQ/cover visualizer during running timers and commitment, with smooth trackpad scrolling, complete mouse-free navigation, and optional interface cue sounds for timer/Pomodoro starts, task completion and Pomodoro breaks.

## Who it is for
Suva's daily Omarchy desktop, and Omarchy users who want a local, polished, Flow-style focus workspace with real commitment, keyboard-first control and ambient sound that stays out of the timer's way.

## What it is not
Not a cloud service, account system, telemetry client, or team collaboration tool; the Journal is private local Markdown, not a hosted sync service, and it sends no text anywhere except through the user's configured local OpenCode CLI/model when an entry is saved; not a forced full-screen-only plugin; not hardcoded to a single theme; not a port or copy of thepathless/flow or another OmaFocus plugin; not a stack of unnecessary dependencies or bloat; timer controls and ambient audio must never stop or fight each other.
