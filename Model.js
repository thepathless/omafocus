.pragma library

// OmaFocus pure session model. All functions return fresh state objects so the
// bar widget and overlay can share one JSON state file without hidden mutation.

var VERSION = 1
var PRESET_ORDER = ["classic", "deep", "exam"]
var PRESETS = {
  classic: { focusSec: 1500, shortSec: 300, longSec: 900, longEvery: 4 },
  deep: { focusSec: 3000, shortSec: 600, longSec: 1200, longEvery: 3 },
  exam: { focusSec: 2700, shortSec: 600, longSec: 1200, longEvery: 4 }
}
var PHASES = ["focus", "short", "long"]
var STATUSES = ["idle", "running", "paused"]
var MAX_TASK_LENGTH = 120

function toMs(now) {
  if (now instanceof Date) return now.getTime()
  var n = Number(now)
  return isFinite(n) ? n : Date.now()
}

function dateKey(now) {
  var date = now instanceof Date ? now : new Date(toMs(now))
  var y = date.getFullYear()
  var m = String(date.getMonth() + 1).padStart(2, "0")
  var d = String(date.getDate()).padStart(2, "0")
  return y + "-" + m + "-" + d
}

function clamp(value, min, max) {
  if (!isFinite(value)) return min
  return Math.max(min, Math.min(max, value))
}

function safeNumber(value, fallback) {
  return typeof value === "number" && isFinite(value) ? value : fallback
}

function sanitizeTask(value) {
  return String(value === undefined || value === null ? "" : value)
    .replace(/[\u0000-\u001f\u007f]/g, " ")
    .replace(/\s+/g, " ")
    .trim()
    .slice(0, MAX_TASK_LENGTH)
}

function presetOrder() {
  return PRESET_ORDER.slice()
}

function presetConfig(preset) {
  return PRESETS[preset] || PRESETS.classic
}

function phaseDurationFor(state, phase) {
  var config = presetConfig(state && state.preset)
  if (phase === "short") return config.shortSec
  if (phase === "long") return config.longSec
  return config.focusSec
}

function defaultState(now) {
  var key = dateKey(now)
  return {
    version: VERSION,
    preset: "classic",
    phase: "focus",
    status: "idle",
    totalSec: PRESETS.classic.focusSec,
    remainingSec: PRESETS.classic.focusSec,
    endsAt: 0,
    completedSessions: 0,
    todaySessions: 0,
    todayFocusSec: 0,
    todayKey: key,
    task: "",
    autoStart: false
  }
}

function ensureDay(state, now) {
  var next = {}
  for (var key in state) next[key] = state[key]
  var today = dateKey(now)
  if (next.todayKey !== today) {
    next.todayKey = today
    next.todaySessions = 0
    next.todayFocusSec = 0
  }
  return next
}

function normalizeState(raw, now) {
  var base = defaultState(now)
  if (!raw || typeof raw !== "object" || Array.isArray(raw)) return base

  var state = {}
  state.version = VERSION
  state.preset = PRESETS[raw.preset] ? raw.preset : base.preset
  state.phase = PHASES.indexOf(raw.phase) !== -1 ? raw.phase : base.phase
  state.status = STATUSES.indexOf(raw.status) !== -1 ? raw.status : base.status
  var rawTotal = safeNumber(raw.totalSec, 0)
  state.totalSec = clamp(Math.floor(rawTotal), 1, 86400)
  if (!(rawTotal > 0)) state.totalSec = phaseDurationFor(state, state.phase)
  var rawRemaining = safeNumber(raw.remainingSec, state.totalSec)
  state.remainingSec = rawRemaining < 0
    ? state.totalSec : clamp(Math.ceil(rawRemaining), 0, state.totalSec)
  var rawEndsAt = safeNumber(raw.endsAt, 0)
  state.endsAt = rawEndsAt > 0 ? rawEndsAt : 0
  if (state.status === "running" && state.endsAt <= 0) state.status = "paused"
  if (state.status !== "running") state.endsAt = 0

  state.completedSessions = Math.max(0, Math.floor(safeNumber(raw.completedSessions, 0)))
  state.todaySessions = Math.max(0, Math.floor(safeNumber(raw.todaySessions, 0)))
  state.todayFocusSec = Math.max(0, Math.floor(safeNumber(raw.todayFocusSec, 0)))
  state.todayKey = typeof raw.todayKey === "string" && raw.todayKey !== "" ? raw.todayKey : dateKey(now)
  state.task = sanitizeTask(raw.task)
  state.autoStart = raw.autoStart === true
  return ensureDay(state, now)
}

function remainingSeconds(state, now) {
  var safe = state || defaultState(now)
  var total = clamp(Number(safe.totalSec) || 0, 1, 86400)
  if (safe.status === "running" && Number(safe.endsAt) > 0) {
    return clamp(Math.ceil((Number(safe.endsAt) - toMs(now)) / 1000), 0, total)
  }
  return clamp(Math.ceil(Number(safe.remainingSec) || 0), 0, total)
}

function isDue(state, now) {
  return !!state && state.status === "running" && Number(state.endsAt) > 0 && toMs(now) >= Number(state.endsAt)
}

function progress(state, now) {
  var total = Number(state && state.totalSec) || 0
  if (total <= 0) return 0
  return clamp((total - remainingSeconds(state, now)) / total, 0, 1)
}

function start(state, now) {
  var next = normalizeState(state, now)
  if (next.status === "running") return next
  if (next.remainingSec <= 0) next.remainingSec = next.totalSec
  next.status = "running"
  next.endsAt = toMs(now) + next.remainingSec * 1000
  return next
}

function pause(state, now) {
  var current = normalizeState(state, now)
  if (current.status !== "running") return current
  if (isDue(current, now)) return completePhase(current, now)
  var next = {}
  for (var key in current) next[key] = current[key]
  next.remainingSec = remainingSeconds(current, now)
  next.status = "paused"
  next.endsAt = 0
  return next
}

function toggle(state, now) {
  var current = normalizeState(state, now)
  return current.status === "running" ? pause(current, now) : start(current, now)
}

function reset(state, now) {
  var next = normalizeState(state, now)
  next.status = "idle"
  next.totalSec = phaseDurationFor(next, next.phase)
  next.remainingSec = next.totalSec
  next.endsAt = 0
  return next
}

function skip(state, now) {
  var current = ensureDay(normalizeState(state, now), now)
  var next = {}
  for (var key in current) next[key] = current[key]
  next.phase = current.phase === "focus" ? "short" : "focus"
  next.status = "idle"
  next.totalSec = phaseDurationFor(next, next.phase)
  next.remainingSec = next.totalSec
  next.endsAt = 0
  return next
}

function completePhase(state, now) {
  var current = ensureDay(normalizeState(state, now), now)
  var config = presetConfig(current.preset)
  var next = {}
  for (var key in current) next[key] = current[key]
  if (current.phase === "focus") {
    next.completedSessions = current.completedSessions + 1
    next.todaySessions = current.todaySessions + 1
    next.todayFocusSec = current.todayFocusSec + current.totalSec
    next.phase = next.completedSessions % config.longEvery === 0 ? "long" : "short"
  } else {
    next.phase = "focus"
  }
  next.totalSec = phaseDurationFor(next, next.phase)
  next.remainingSec = next.totalSec
  next.status = current.autoStart ? "running" : "idle"
  next.endsAt = current.autoStart ? toMs(now) + next.totalSec * 1000 : 0
  return next
}

function setPreset(state, preset, now) {
  var current = normalizeState(state, now)
  if (!PRESETS[preset] || current.status === "running") return current
  var next = {}
  for (var key in current) next[key] = current[key]
  next.preset = preset
  next.phase = "focus"
  next.status = "idle"
  next.totalSec = phaseDurationFor(next, "focus")
  next.remainingSec = next.totalSec
  next.endsAt = 0
  return next
}

function setTask(state, text, now) {
  var next = normalizeState(state, now)
  next.task = sanitizeTask(text)
  return next
}

function setAutoStart(state, value, now) {
  var next = normalizeState(state, now)
  next.autoStart = value === true
  return next
}

function formatTime(seconds) {
  var total = Math.max(0, Math.floor(Number(seconds) || 0))
  var h = Math.floor(total / 3600)
  var m = Math.floor((total % 3600) / 60)
  var s = total % 60
  var mm = String(m).padStart(2, "0")
  var ss = String(s).padStart(2, "0")
  return h > 0 ? h + ":" + mm + ":" + ss : mm + ":" + ss
}

function cycleDots(state) {
  var current = state || defaultState(Date.now())
  var every = presetConfig(current.preset).longEvery
  var count = Math.max(0, Math.floor(Number(current.completedSessions) || 0))
  return count % every
}

function nextPhase(state) {
  var current = state || defaultState(Date.now())
  if (current.phase !== "focus") return "focus"
  var every = presetConfig(current.preset).longEvery
  var nextCount = Math.max(0, Math.floor(Number(current.completedSessions) || 0)) + 1
  return nextCount % every === 0 ? "long" : "short"
}

function phaseLabelKey(phase) {
  if (phase === "short") return "phase.short"
  if (phase === "long") return "phase.long"
  return "phase.focus"
}

function presetLabelKey(preset) {
  if (preset === "deep") return "preset.deep"
  if (preset === "exam") return "preset.exam"
  return "preset.classic"
}
