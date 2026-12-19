.pragma library

// Pure state model for OmaFocus Room v2. No QML, filesystem or side effects.
// Every function returns a fresh state object; callers replace their state.

var VERSION = 2
var PRESET_ORDER = ["classic", "deep", "exam"]
var PRESETS = {
  classic: { focusSec: 1500, shortSec: 300, longSec: 900, longEvery: 4 },
  deep: { focusSec: 3000, shortSec: 600, longSec: 1200, longEvery: 3 },
  exam: { focusSec: 2700, shortSec: 600, longSec: 1200, longEvery: 4 }
}
var PHASES = ["focus", "short", "long"]
var STATUSES = ["idle", "running", "paused"]
var MODES = ["pomodoro", "study"]
var MAX_STATE_BYTES = 1000000

function enforceStateBudget(state) {
  function over() { return utf8ByteLength(JSON.stringify(state)) > MAX_STATE_BYTES }
  if (!over()) return state
  var habitCaps = [1000, 365, 90, 0]
  for (var i = 0; i < habitCaps.length; i++) {
    var keep = habitCaps[i]
    for (var h = 0; h < state.habits.length; h++) {
      var done = state.habits[h].done
      if (done.length > keep) state.habits[h].done = keep > 0 ? done.slice(done.length - keep) : []
    }
    if (!over()) return state
  }
  var dayCaps = [2000, 1000, 365, 90]
  for (var j = 0; j < dayCaps.length; j++) {
    var keys = Object.keys(state.days).sort()
    var keepDays = dayCaps[j]
    if (keys.length > keepDays) {
      var nextDays = {}
      for (var k = Math.max(0, keys.length - keepDays); k < keys.length; k++) nextDays[keys[k]] = state.days[keys[k]]
      state.days = nextDays
    }
    if (!over()) return state
  }
  var sessionCaps = [1000, 500, 200, 50]
  for (var n = 0; n < sessionCaps.length; n++) {
    if (state.sessions.length > sessionCaps[n]) state.sessions = state.sessions.slice(state.sessions.length - sessionCaps[n])
    if (!over()) return state
  }
  if (over()) state.sessions = []
  if (over()) state.days = {}
  return state
}

var VIEWS = ["timer", "stats", "tasks", "habits", "sounds", "settings", "journal"]
var SOUND_IDS = ["rain", "thunderstorm", "ocean", "stream", "forest", "birds", "wind", "summer-night", "chimes", "fireplace", "cafe", "boat", "piano", "guitar", "lofi-study", "lofi-night"]
var ACCENT_ROLES = ["theme", "warning", "urgent", "custom"]
var APPEARANCE_THEMES = ["omarchy", "liquid-glass"]
var STATS_TABS = ["day", "week", "month", "year"]

var MAX_TASK_LENGTH = 200
var MAX_TASKS = 500
var MAX_TASK_DEPTH = 8
var MAX_HABITS = 100
var MAX_HABIT_DATES = 4000
var MAX_DAYS = 4000
var MAX_SESSIONS = 2000
var MAX_SEGMENTS = 512
var MAX_NEXT_ID = 9007199254740990
var MAX_LABEL = 120
var MAX_DOMAINS = 200
var MAX_APPS = 200
var MAX_BLOCKED_HIDDEN = 200
var WORKSPACE_RE = /^[A-Za-z0-9][A-Za-z0-9:_-]{0,63}$/
var MAX_CUSTOM_STREAMS = 8
var JOURNAL_MODEL = "opencode/deepseek-v4.1-flash-free"
var MAX_JOURNAL_CHARS = 200000
var MAX_JOURNAL_TAGS = 20
var MAX_JOURNAL_TAG_LENGTH = 40
var MAX_DAY_SECONDS = 86400 * 7
var MAX_SESSION_SECONDS = 86400 * 7
var MAX_TARGET_SECONDS = 43200
var DATE_RE = /^\d{4}-\d{2}-\d{2}$/
var ID_RE = /^[a-z0-9][a-z0-9_-]{0,31}$/

function toMs(now) {
  if (now instanceof Date) {
    var t = now.getTime()
    return isFinite(t) ? t : Date.now()
  }
  var n = Number(now)
  return isFinite(n) ? n : Date.now()
}

function clamp(value, min, max) {
  if (!isFinite(value)) return min
  return Math.max(min, Math.min(max, value))
}

function safeNumber(value, fallback) {
  return typeof value === "number" && isFinite(value) ? value : fallback
}

function safeInt(value, fallback, min, max) {
  var n = typeof value === "number" && isFinite(value) ? Math.floor(value) : fallback
  return clamp(n, min, max)
}

function clone(value) {
  return JSON.parse(JSON.stringify(value))
}

function resetMinFor(state) {
  var m = state && state.settings ? Number(state.settings.dayResetMin) : 0
  return isFinite(m) ? Math.max(0, Math.min(1439, Math.floor(m))) : 0
}

function logicalDate(state, now) {
  return new Date(toMs(now) - resetMinFor(state) * 60000)
}

function dateKey(now, resetMin) {
  var r = Number(resetMin) || 0
  if (!isFinite(r)) r = 0
  var stamp = toMs(now) - Math.max(0, Math.min(1439, Math.floor(r))) * 60000
  var date = new Date(stamp)
  var y = date.getFullYear()
  var m = String(date.getMonth() + 1).padStart(2, "0")
  var d = String(date.getDate()).padStart(2, "0")
  return y + "-" + m + "-" + d
}

function dateFromKey(key) {
  if (!DATE_RE.test(String(key || ""))) return null
  var parts = key.split("-")
  var date = new Date(Number(parts[0]), Number(parts[1]) - 1, Number(parts[2]), 12, 0, 0, 0)
  if (date.getFullYear() !== Number(parts[0]) || date.getMonth() !== Number(parts[1]) - 1 || date.getDate() !== Number(parts[2])) return null
  return date
}

function shiftDateKey(key, delta) {
  var date = dateFromKey(key)
  if (!date) return key
  date.setDate(date.getDate() + delta)
  return dateKey(date)
}

function stripControls(value) {
  return String(value === undefined || value === null ? "" : value)
    .replace(/[\u0000-\u001f\u007f-\u009f\u202a-\u202e\u2066-\u2069]/g, " ")
}

function sliceSafe(value, maxLen) {
  var s = String(value === undefined || value === null ? "" : value)
  if (!(maxLen > 0) || s.length <= maxLen) return s
  var end = maxLen
  var code = s.charCodeAt(end - 1)
  if (code >= 0xD800 && code <= 0xDBFF) end--
  return s.slice(0, end)
}

function utf8ByteLength(value) {
  var s = String(value === undefined || value === null ? "" : value)
  var bytes = 0
  for (var i = 0; i < s.length; i++) {
    var code = s.charCodeAt(i)
    if (code < 0x80) bytes += 1
    else if (code < 0x800) bytes += 2
    else if (code >= 0xD800 && code <= 0xDBFF && i + 1 < s.length) {
      var low = s.charCodeAt(i + 1)
      if (low >= 0xDC00 && low <= 0xDFFF) {
        bytes += 4
        i++
      } else bytes += 3
    } else bytes += 3
  }
  return bytes
}

function sanitizeText(value, maxLen) {
  var out = stripControls(value).replace(/\s+/g, " ").trim()
  return maxLen > 0 ? sliceSafe(out, maxLen) : out
}

function plain(value, maxLen) {
  return sanitizeText(value, maxLen).replace(/[<>&]/g, "")
}

function sanitizeDomain(value) {
  var d = stripControls(value).trim().toLowerCase()
  if (d.length > 253 || d.length < 3) return ""
  if (d.indexOf("://") !== -1 || d.indexOf("/") !== -1) return ""
  if (d.indexOf(".") <= 0 || d.indexOf("..") !== -1) return ""
  if (d.charAt(0) === "." || d.charAt(d.length - 1) === ".") return ""
  var labels = d.split(".")
  for (var i = 0; i < labels.length; i++) {
    if (!/^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$/.test(labels[i])) return ""
  }
  var tld = labels[labels.length - 1]
  if (!/[a-z]/.test(tld)) return ""
  if (d === "localhost" || d.slice(-10) === ".localhost" || d.slice(-6) === ".local" || d.slice(-12) === ".localdomain") return ""
  return d
}

function sanitizeApp(value) {
  var s = sanitizeText(value, MAX_LABEL)
  if (!s || /[\u0000-\u001f]/.test(s)) return ""
  return s
}

function safeId(value, fallbackPrefix) {
  var s = String(value === undefined || value === null ? "" : value)
  if (/^[A-Za-z0-9_-]{1,48}$/.test(s)) return s
  return fallbackPrefix === undefined ? "x" : String(fallbackPrefix)
}

function presetOrder() { return PRESET_ORDER.slice() }

function presetConfig(preset) {
  return PRESETS[preset] || PRESETS.classic
}

function presetLabelKey(preset) {
  if (preset === "deep") return "preset.deep"
  if (preset === "exam") return "preset.exam"
  return "preset.classic"
}

function phaseLabelKey(phase) {
  if (phase === "short") return "phase.short"
  if (phase === "long") return "phase.long"
  return "phase.focus"
}

function phaseDurationFor(state, phase) {
  var config = presetConfig(state && state.session ? state.session.preset : (state && state.preset))
  if (phase === "short") return config.shortSec
  if (phase === "long") return config.longSec
  return config.focusSec
}

function defaultCommitment() {
  return { active: false, startedAt: 0, targetEndsAt: 0, preDnd: null, siteBlocked: false }
}

function defaultAppearance() {
  return {
    theme: "omarchy",
    accent: "theme",
    customAccent: "",
    glow: 55,
    opacity: 98,
    eqVisualizer: true,
    eqIntensity: 55
  }
}

function defaultSettings() {
  return {
    preset: "classic",
    mode: "study",
    autoStart: false,
    dailyGoalSec: 7200,
    dayResetMin: 0,
    dnd: true,
    breakOverlay: true,
    notify: true,
    soundEnabled: true,
    autoStartAudio: false,
    cueSounds: true,
    cueVolume: 50,
    masterVolume: 60,
    sounds: {},
    customStreams: [],
    hiddenSounds: [],
    appearance: defaultAppearance(),
    blockedApps: [],
    blockedDomains: [],
    siteBlock: false
  }
}

function defaultSession(now, settings) {
  var s = settings || defaultSettings()
  var preset = PRESETS[s.preset] ? s.preset : "classic"
  return {
    mode: s.mode === "study" ? "study" : "pomodoro",
    phase: "focus",
    status: "idle",
    preset: preset,
    totalSec: s.mode === "study" ? 0 : PRESETS[preset].focusSec,
    task: "",
    segments: []
  }
}

function defaultState(now) {
  var settings = defaultSettings()
  return {
    version: VERSION,
    nextId: 1,
    completedSessions: 0,
    settings: settings,
    session: defaultSession(now, settings),
    commitment: defaultCommitment(),
    blockedHidden: {},
    dndHold: { active: false, before: false },
    tasks: [],
    habits: [],
    days: {},
    sessions: [],
    ui: { view: "timer", statsTab: "week", monthOffset: 0, fullscreen: false }
  }
}

function normalizeSegments(raw, now) {
  if (!Array.isArray(raw)) return []
  var stamp = toMs(now)
  var items = []
  for (var i = 0; i < raw.length && items.length < MAX_SEGMENTS * 2; i++) {
    var seg = raw[i]
    if (!seg || typeof seg !== "object") continue
    var start = Math.floor(safeNumber(seg.startMs, 0))
    var end = Math.floor(safeNumber(seg.endMs, 0))
    if (start <= 0 || start > stamp) continue
    if (end > stamp) end = Math.floor(stamp)
    if (end > 0 && end < start) continue
    items.push({ startMs: start, endMs: end > 0 ? end : 0 })
  }
  items.sort(function (a, b) {
    if (a.startMs !== b.startMs) return a.startMs - b.startMs
    if (a.endMs === 0 && b.endMs !== 0) return 1
    if (b.endMs === 0 && a.endMs !== 0) return -1
    return a.endMs - b.endMs
  })
  var out = []
  var lastEnd = 0
  for (var j = 0; j < items.length; j++) {
    var item = items[j]
    var s = Math.max(item.startMs, lastEnd)
    var e = item.endMs
    if (e > 0 && e <= s) continue
    if (out.length > 0 && out[out.length - 1].endMs === 0) out[out.length - 1].endMs = s
    out.push({ startMs: s, endMs: e > 0 ? Math.max(e, s) : 0 })
    lastEnd = e > 0 ? Math.max(e, s) : s
  }
  if (out.length > MAX_SEGMENTS) out = out.slice(out.length - MAX_SEGMENTS)
  return out
}

function closeOpenSegments(segments, now) {
  var out = []
  for (var i = 0; i < segments.length; i++) {
    var seg = segments[i]
    out.push({ startMs: seg.startMs, endMs: seg.endMs > 0 ? seg.endMs : Math.max(seg.startMs, now) })
  }
  return out
}

function trimSegmentsToLimit(segments, now, limitMs) {
  var remaining = Math.floor(limitMs)
  if (!(remaining > 0)) return closeOpenSegments(segments, now)
  var stamp = toMs(now)
  var out = []
  for (var i = 0; i < segments.length && remaining > 0; i++) {
    var seg = segments[i]
    var start = Math.floor(seg.startMs)
    var end = seg.endMs > 0 ? Math.floor(seg.endMs) : Math.max(start, stamp)
    if (end <= start) continue
    var keep = Math.min(end - start, remaining)
    out.push({ startMs: start, endMs: start + keep })
    remaining -= keep
  }
  return out
}

function lastSegmentEnd(segments, fallback) {
  if (!segments || segments.length === 0) return fallback
  var end = segments[segments.length - 1].endMs
  return end > 0 ? end : fallback
}

function normalizeSession(raw, settings, now) {
  var base = defaultSession(now, settings)
  var s = raw && typeof raw === "object" ? raw : {}
  var mode = MODES.indexOf(s.mode) !== -1 ? s.mode : base.mode
  var preset = PRESETS[s.preset] ? s.preset : base.preset
  var phase = PHASES.indexOf(s.phase) !== -1 ? s.phase : "focus"
  if (mode === "study") phase = "focus"
  var status = STATUSES.indexOf(s.status) !== -1 ? s.status : "idle"
  var totalSec = mode === "study" ? 0 : phaseDurationFor({ session: { preset: preset } }, phase)
  var segments = normalizeSegments(s.segments, now)
  if (status === "idle") {
    segments = []
  } else if (status === "paused") {
    segments = closeOpenSegments(segments, now)
  } else if (status === "running") {
    if (segments.length === 0) segments.push({ startMs: now, endMs: 0 })
    else if (segments[segments.length - 1].endMs > 0) segments.push({ startMs: segments[segments.length - 1].endMs, endMs: 0 })
  }
  return {
    mode: mode,
    phase: phase,
    status: status,
    preset: preset,
    totalSec: totalSec,
    task: sanitizeText(s.task, MAX_TASK_LENGTH),
    segments: segments
  }
}

function normalizeHexColor(value) {
  var s = String(value === undefined || value === null ? "" : value).trim().toLowerCase()
  if (/^#[0-9a-f]{6}$/.test(s)) return s
  if (/^#[0-9a-f]{3}$/.test(s)) return "#" + s.charAt(1) + s.charAt(1) + s.charAt(2) + s.charAt(2) + s.charAt(3) + s.charAt(3)
  return ""
}

function normalizeAppearance(raw) {
  var out = defaultAppearance()
  var r = raw && typeof raw === "object" ? raw : {}
  out.theme = APPEARANCE_THEMES.indexOf(r.theme) !== -1 ? r.theme : "omarchy"
  out.accent = ACCENT_ROLES.indexOf(r.accent) !== -1 ? r.accent : "theme"
  out.customAccent = normalizeHexColor(r.customAccent)
  out.glow = safeInt(r.glow, 55, 0, 100)
  out.opacity = safeInt(r.opacity, 98, 55, 100)
  out.eqVisualizer = r.eqVisualizer !== false
  out.eqIntensity = safeInt(r.eqIntensity, 55, 0, 100)
  return out
}

function sanitizeYouTubeUrl(raw) {
  var v = stripControls(raw).trim()
  if (!v || v.length > 500) return ""
  if (/[\s"'`<>\\]/.test(v)) return ""
  var hash = v.indexOf("#")
  if (hash !== -1) v = v.slice(0, hash)
  if (v.indexOf("//") === 0) v = "https:" + v
  else if (v.indexOf("://") === -1) v = "https://" + v
  var scheme = v.match(/^[A-Za-z][A-Za-z0-9+.-]*:\/\//)
  if (!scheme) return ""
  var name = scheme[0].slice(0, -3).toLowerCase()
  if (name !== "https" && name !== "http") return ""
  v = "https://" + v.slice(scheme[0].length)
  if (!v) return ""
  var rest = v.slice(8)
  var slash = rest.indexOf("/")
  var host = (slash === -1 ? rest : rest.slice(0, slash)).toLowerCase()
  if (host.indexOf(":") !== -1) return ""
  var allowed = ["youtube.com", "www.youtube.com", "m.youtube.com", "music.youtube.com", "youtu.be"]
  if (allowed.indexOf(host) === -1) return ""
  var path = slash === -1 ? "/" : rest.slice(slash)
  var q = ""
  var qi = path.indexOf("?")
  if (qi !== -1) { q = path.slice(qi + 1); path = path.slice(0, qi) }
  var id = ""
  var m = null
  if (host === "youtu.be") {
    m = /^\/([A-Za-z0-9_-]{6,20})(?:\/|$)/.exec(path)
    if (m) id = m[1]
  } else if (path === "/watch") {
    var params = q.split("&")
    for (var i = 0; i < params.length; i++) {
      if (params[i].indexOf("v=") === 0) {
        var cand = params[i].slice(2)
        if (/^[A-Za-z0-9_-]{6,20}$/.test(cand)) { id = cand; break }
      }
    }
  } else {
    m = /^\/(?:live|shorts|embed)\/([A-Za-z0-9_-]{6,20})(?:\/|$)/.exec(path)
    if (m) id = m[1]
  }
  if (!id) return ""
  return "https://www.youtube.com/watch?v=" + id
}

function nextStreamLabel(streams) {
  var used = Object.create(null)
  for (var i = 0; i < streams.length; i++) {
    used[String(streams[i] && streams[i].name || "").toLowerCase()] = true
  }
  var n = streams.length + 1
  while (used[("youtube live " + n).toLowerCase()]) n++
  return "YouTube live " + n
}

function normalizeCustomStreams(raw) {
  var out = []
  if (!Array.isArray(raw)) return out
  var seen = Object.create(null)
  var seenUrls = Object.create(null)
  for (var i = 0; i < raw.length && out.length < MAX_CUSTOM_STREAMS; i++) {
    var item = raw[i]
    if (!item || typeof item !== "object") continue
    var id = String(item.id || "").toLowerCase()
    if (!ID_RE.test(id) || seen[id] || SOUND_IDS.indexOf(id) !== -1) continue
    var url = sanitizeYouTubeUrl(item.url)
    if (!url || seenUrls[url]) continue
    var name = sanitizeText(item.name, MAX_LABEL)
    if (!name) name = nextStreamLabel(out)
    seen[id] = true
    seenUrls[url] = true
    out.push({ id: id, name: name, url: url })
  }
  return out
}

function normalizeSettings(raw) {
  var out = defaultSettings()
  var r = raw && typeof raw === "object" ? raw : {}
  out.preset = PRESETS[r.preset] ? r.preset : out.preset
  out.mode = MODES.indexOf(r.mode) !== -1 ? r.mode : out.mode
  out.autoStart = r.autoStart === true
  out.dailyGoalSec = safeInt(r.dailyGoalSec, 7200, 0, MAX_TARGET_SECONDS)
  out.dayResetMin = safeInt(r.dayResetMin, 0, 0, 1439)
  out.dnd = r.dnd !== false
  out.breakOverlay = r.breakOverlay !== false
  out.notify = r.notify !== false
  out.soundEnabled = r.soundEnabled !== false
  out.autoStartAudio = r.autoStartAudio === true
  out.cueSounds = r.cueSounds !== false
  out.cueVolume = safeInt(r.cueVolume, 50, 0, 100)
  out.masterVolume = safeInt(r.masterVolume, 60, 0, 100)
  out.sounds = {}
  if (r.sounds && typeof r.sounds === "object" && !Array.isArray(r.sounds)) {
    var keys = Object.keys(r.sounds).slice(0, 64)
    for (var i = 0; i < keys.length; i++) {
      var k = String(keys[i]).toLowerCase()
      if (!ID_RE.test(k)) continue
      out.sounds[k] = safeInt(r.sounds[keys[i]], 0, 0, 100)
    }
  }
  out.customStreams = normalizeCustomStreams(r.customStreams)
  out.hiddenSounds = normalizeStringList(r.hiddenSounds, SOUND_IDS.length, function(v) {
    var k = String(v === undefined || v === null ? "" : v).toLowerCase()
    return SOUND_IDS.indexOf(k) !== -1 ? k : ""
  })
  out.appearance = normalizeAppearance(r.appearance)
  out.blockedApps = normalizeStringList(r.blockedApps, MAX_APPS, sanitizeApp)
  out.blockedDomains = normalizeStringList(r.blockedDomains, MAX_DOMAINS, sanitizeDomain)
  out.siteBlock = r.siteBlock === true
  return out
}

function normalizeStringList(raw, max, fn) {
  var out = []
  var seen = Object.create(null)
  if (!Array.isArray(raw)) return out
  for (var i = 0; i < raw.length && out.length < max; i++) {
    var value = fn(raw[i])
    if (!value) continue
    var key = value.toLowerCase()
    if (seen[key]) continue
    seen[key] = true
    out.push(value)
  }
  return out
}

function normalizeDays(raw) {
  var out = {}
  if (!raw || typeof raw !== "object" || Array.isArray(raw)) return out
  var keys = Object.keys(raw)
  var valid = []
  for (var i = 0; i < keys.length; i++) {
    if (DATE_RE.test(keys[i]) && dateFromKey(keys[i])) valid.push(keys[i])
  }
  valid.sort()
  if (valid.length > MAX_DAYS) valid = valid.slice(valid.length - MAX_DAYS)
  for (var j = 0; j < valid.length; j++) {
    var key = valid[j]
    var entry = raw[key] && typeof raw[key] === "object" ? raw[key] : {}
    out[key] = {
      focusSec: safeInt(entry.focusSec, 0, 0, MAX_DAY_SECONDS),
      sessions: safeInt(entry.sessions, 0, 0, 10000)
    }
  }
  return out
}

function normalizeSessions(raw) {
  var out = []
  if (!Array.isArray(raw)) return out
  var seen = Object.create(null)
  var fallback = 0
  for (var i = 0; i < raw.length; i++) {
    var item = raw[i]
    if (!item || typeof item !== "object") continue
    var start = safeNumber(item.startedAt, 0)
    var end = safeNumber(item.endedAt, 0)
    if (start <= 0 || end < start) continue
    var mode = MODES.indexOf(item.mode) !== -1 ? item.mode : "pomodoro"
    var status = item.status === "abandoned" ? "abandoned" : "completed"
    var id = safeId(item.id, "")
    if (!id || seen[id]) {
      do { fallback++; id = "s-import-" + fallback } while (seen[id])
    }
    seen[id] = true
    out.push({
      id: id,
      mode: mode,
      startedAt: Math.floor(start),
      endedAt: Math.floor(end),
      focusSec: safeInt(item.focusSec, 0, 0, MAX_SESSION_SECONDS),
      task: sanitizeText(item.task, MAX_TASK_LENGTH),
      status: status
    })
  }
  out.sort(function (a, b) { return a.endedAt - b.endedAt })
  if (out.length > MAX_SESSIONS) out = out.slice(out.length - MAX_SESSIONS)
  return out
}

function normalizeTasks(raw) {
  var out = []
  var count = 0
  var seenIds = Object.create(null)
  var fallback = 0
  function nextFallback() {
    fallback++
    return "t-import-" + fallback
  }
  function walk(list, depth) {
    if (!Array.isArray(list) || depth > MAX_TASK_DEPTH) return []
    var result = []
    for (var i = 0; i < list.length && count < MAX_TASKS; i++) {
      var item = list[i]
      if (!item || typeof item !== "object") continue
      var text = sanitizeText(item.text, MAX_TASK_LENGTH)
      if (!text) continue
      var id = safeId(item.id, "")
      if (!id || seenIds[id]) {
        do { id = nextFallback() } while (seenIds[id])
      }
      seenIds[id] = true
      count++
      var node = {
        id: id,
        text: text,
        done: item.done === true,
        collapsed: item.collapsed === true,
        children: depth < MAX_TASK_DEPTH ? walk(item.children, depth + 1) : []
      }
      result.push(node)
      if (count >= MAX_TASKS) break
    }
    return result
  }
  out = walk(raw, 1)
  return out
}

function normalizeHabits(raw) {
  var out = []
  var seen = Object.create(null)
  if (!Array.isArray(raw)) return out
  for (var i = 0; i < raw.length && out.length < MAX_HABITS; i++) {
    var item = raw[i]
    if (!item || typeof item !== "object") continue
    var name = sanitizeText(item.name, MAX_LABEL)
    if (!name) continue
    var id = safeId(item.id, "")
    if (!id || seen[id]) id = "h-import-" + (out.length + 1)
    while (seen[id]) id = id + "x"
    seen[id] = true
    var dates = []
    var dateSeen = {}
    if (Array.isArray(item.done)) {
      for (var j = 0; j < item.done.length; j++) {
        var d = String(item.done[j] || "")
        if (!DATE_RE.test(d) || !dateFromKey(d) || dateSeen[d]) continue
        dateSeen[d] = true
        dates.push(d)
      }
    }
    dates.sort()
    if (dates.length > MAX_HABIT_DATES) dates = dates.slice(dates.length - MAX_HABIT_DATES)
    out.push({ id: id, name: name, done: dates })
  }
  return out
}

function normalizeUi(raw) {
  var r = raw && typeof raw === "object" ? raw : {}
  var view = r.view === "room" || r.view === "pomodoro" ? "timer" : r.view
  return {
    view: VIEWS.indexOf(view) !== -1 ? view : "timer",
    statsTab: STATS_TABS.indexOf(r.statsTab) !== -1 ? r.statsTab : "week",
    monthOffset: safeInt(r.monthOffset, 0, -1200, 1200),
    fullscreen: r.fullscreen === true
  }
}

function normalizeBlockedHidden(raw) {
  var out = {}
  if (!raw || typeof raw !== "object" || Array.isArray(raw)) return out
  var keys = Object.keys(raw)
  for (var i = 0; i < keys.length && Object.keys(out).length < MAX_BLOCKED_HIDDEN; i++) {
    var address = normalizeHexAddress(keys[i])
    if (!address) continue
    var ws = String(raw[keys[i]] === undefined || raw[keys[i]] === null ? "" : raw[keys[i]]).trim()
    if (!WORKSPACE_RE.test(ws)) continue
    out[address] = ws
  }
  return out
}

function normalizeDndHold(raw) {
  var r = raw && typeof raw === "object" ? raw : {}
  if (r.active !== true) return { active: false, before: false }
  return { active: true, before: r.before === true }
}

function normalizeCommitment(raw, session, now) {
  var r = raw && typeof raw === "object" ? raw : {}
  var active = r.active === true
  if (!active) return defaultCommitment()
  if (!session || session.phase !== "focus") return defaultCommitment()
  if (session.status !== "idle" && session.status !== "running" && session.status !== "paused") return defaultCommitment()
  var startedAt = Math.max(0, safeNumber(r.startedAt, 0))
  if (startedAt <= 0 && session.status !== "idle") startedAt = now
  var targetEndsAt = Math.max(0, safeNumber(r.targetEndsAt, 0))
  if (targetEndsAt <= 0 && startedAt > 0 && session.totalSec > 0) targetEndsAt = startedAt + session.totalSec * 1000
  return {
    active: true,
    startedAt: Math.floor(startedAt),
    targetEndsAt: Math.floor(targetEndsAt),
    preDnd: r.preDnd === true ? true : (r.preDnd === false ? false : null),
    siteBlocked: r.siteBlocked === true
  }
}

function isV1(raw) {
  if (!raw || typeof raw !== "object" || Array.isArray(raw)) return false
  if (raw.version === VERSION) return false
  if (raw.version === 1) return true
  return !("settings" in raw) && ("preset" in raw || "remainingSec" in raw || "todayFocusSec" in raw)
}

function migrateV1(raw, now) {
  var base = defaultState(now)
  var preset = PRESETS[raw.preset] ? raw.preset : "classic"
  base.settings.preset = preset
  base.settings.autoStart = raw.autoStart === true
  base.settings.mode = "pomodoro"
  base.completedSessions = safeInt(raw.completedSessions, 0, 0, 1000000)
  var phase = PHASES.indexOf(raw.phase) !== -1 ? raw.phase : "focus"
  var totalSec = clamp(safeInt(raw.totalSec, phaseDurationFor({ preset: preset }, phase), 1, 86400), 1, 86400)
  if (phase === "focus" && preset) totalSec = PRESETS[preset].focusSec
  var status = STATUSES.indexOf(raw.status) !== -1 ? raw.status : "idle"
  var segments = []
  if (status === "running") {
    var endsAt = safeNumber(raw.endsAt, 0)
    if (endsAt > 0) {
      segments = [{ startMs: Math.max(0, Math.floor(endsAt) - totalSec * 1000), endMs: 0 }]
    } else {
      status = "paused"
      var rem = clamp(safeInt(raw.remainingSec, totalSec, 0, totalSec), 0, totalSec)
      var el = totalSec - rem
      if (el > 0) segments = [{ startMs: Math.max(0, now - el * 1000), endMs: now }]
    }
  } else if (status === "paused") {
    var rem2 = clamp(safeInt(raw.remainingSec, totalSec, 0, totalSec), 0, totalSec)
    var el2 = totalSec - rem2
    if (el2 > 0) segments = [{ startMs: Math.max(0, now - el2 * 1000), endMs: now }]
  }
  base.session = {
    mode: "pomodoro",
    phase: phase,
    status: status,
    preset: preset,
    totalSec: totalSec,
    task: sanitizeText(raw.task, MAX_TASK_LENGTH),
    segments: status === "idle" ? [] : normalizeSegments(segments, now)
  }
  if (status === "running" && base.session.segments.length === 0) {
    base.session.segments = [{ startMs: now, endMs: 0 }]
  }
  var dayKey = dateFromKey(String(raw.todayKey || "")) ? String(raw.todayKey) : dateKey(now)
  var focusSec = safeInt(raw.todayFocusSec, 0, 0, MAX_DAY_SECONDS)
  var sessions = safeInt(raw.todaySessions, 0, 0, 10000)
  if (focusSec > 0 || sessions > 0) {
    base.days[dayKey] = { focusSec: focusSec, sessions: sessions }
  }
  return base
}

function generatedNumber(id, prefix) {
  var s = String(id || "")
  if (s.indexOf(prefix) !== 0 || s.length <= prefix.length) return 0
  var rest = s.slice(prefix.length)
  if (!/^[0-9]{1,16}$/.test(rest)) return 0
  var n = Number(rest)
  return isFinite(n) && n >= 1 && n <= MAX_NEXT_ID ? Math.floor(n) : 0
}

function maxGeneratedNumber(state) {
  var max = 0
  function take(id, prefix) {
    var n = generatedNumber(id, prefix)
    if (n > max) max = n
  }
  function walkTasks(list) {
    if (!Array.isArray(list)) return
    for (var i = 0; i < list.length; i++) {
      take(list[i].id, "t")
      walkTasks(list[i].children)
    }
  }
  walkTasks(state.tasks)
  for (var h = 0; h < state.habits.length; h++) take(state.habits[h].id, "h")
  for (var j = 0; j < state.sessions.length; j++) take(state.sessions[j].id, "s")
  for (var k = 0; k < state.settings.customStreams.length; k++) take(state.settings.customStreams[k].id, "yt")
  return max
}

function normalizeState(raw, now) {
  var stamp = toMs(now)
  if (isV1(raw)) return normalizeState(migrateV1(raw, stamp), stamp)
  if (!raw || typeof raw !== "object" || Array.isArray(raw)) return defaultState(stamp)
  var base = defaultState(stamp)
  var settings = normalizeSettings(raw.settings)
  var session = normalizeSession(raw.session, settings, stamp)
  var out = {
    version: VERSION,
    nextId: safeInt(raw.nextId, 1, 1, MAX_NEXT_ID),
    completedSessions: safeInt(raw.completedSessions, 0, 0, 1000000),
    settings: settings,
    session: session,
    commitment: normalizeCommitment(raw.commitment, session, stamp),
    blockedHidden: normalizeBlockedHidden(raw.blockedHidden),
    dndHold: normalizeDndHold(raw.dndHold),
    tasks: normalizeTasks(raw.tasks),
    habits: normalizeHabits(raw.habits),
    days: normalizeDays(raw.days),
    sessions: normalizeSessions(raw.sessions),
    ui: normalizeUi(raw.ui)
  }
  if (!PRESETS[out.settings.preset]) out.settings.preset = base.settings.preset
  var maxGenerated = maxGeneratedNumber(out)
  if (maxGenerated >= out.nextId && maxGenerated < MAX_NEXT_ID) out.nextId = maxGenerated + 1
  if (out.nextId < 1) out.nextId = 1
  // Keep session/settings mode and preset consistent with persisted state.
  out.session.preset = PRESETS[out.session.preset] ? out.session.preset : out.settings.preset
  out.settings.mode = out.session.mode
  return enforceStateBudget(out)
}

// ---- Time and session timing -------------------------------------------------

function segmentDurationMs(seg, now) {
  var end = seg.endMs > 0 ? seg.endMs : now
  if (end < seg.startMs) return 0
  return end - seg.startMs
}

function elapsedMs(session, now) {
  if (!session || !Array.isArray(session.segments)) return 0
  var total = 0
  var stamp = toMs(now)
  for (var i = 0; i < session.segments.length; i++) {
    total += segmentDurationMs(session.segments[i], stamp)
    if (total > MAX_SESSION_SECONDS * 1000) return MAX_SESSION_SECONDS * 1000
  }
  return total
}

function elapsedSeconds(session, now) {
  return Math.floor(elapsedMs(session, now) / 1000)
}

function remainingSeconds(session, now) {
  if (!session) return 0
  var total = clamp(Number(session.totalSec) || 0, 0, MAX_TARGET_SECONDS)
  if (total <= 0) return 0
  return Math.max(0, Math.min(total, total - elapsedSeconds(session, now)))
}

function isDue(state, now) {
  if (!state || !state.session) return false
  var s = state.session
  if (s.status !== "running") return false
  if (s.totalSec <= 0) return false
  return elapsedSeconds(s, now) >= s.totalSec
}

function progress(state, now) {
  var s = state && state.session
  if (!s || s.totalSec <= 0) return 0
  return clamp(elapsedSeconds(s, now) / s.totalSec, 0, 1)
}

function cycleDots(state) {
  var current = state || defaultState(Date.now())
  var every = presetConfig(current.session ? current.session.preset : current.preset).longEvery
  var count = safeInt(current.completedSessions, 0, 0, 1000000)
  return count % every
}

function nextPhase(state) {
  if (!state || !state.session) return "focus"
  var s = state.session
  if (s.phase !== "focus") return "focus"
  var every = presetConfig(s.preset).longEvery
  var nextCount = Math.max(0, Math.floor(Number(state.completedSessions) || 0)) + 1
  return nextCount % every === 0 ? "long" : "short"
}

function makeInto(state, fn) {
  var next = clone(state)
  fn(next)
  return next
}

function openSegment(session, now) {
  session.segments = Array.isArray(session.segments) ? session.segments : []
  var last = session.segments.length ? session.segments[session.segments.length - 1] : null
  if (last && last.endMs <= 0) return
  session.segments.push({ startMs: Math.floor(now), endMs: 0 })
  if (session.segments.length > MAX_SEGMENTS) session.segments = session.segments.slice(session.segments.length - MAX_SEGMENTS)
}

function closeOpenSegment(session, now) {
  if (!Array.isArray(session.segments) || session.segments.length === 0) return
  var last = session.segments[session.segments.length - 1]
  if (last.endMs <= 0) last.endMs = Math.max(last.startMs, Math.floor(now))
}

function start(state, now) {
  var next = normalizeState(state, now)
  var stamp = toMs(now)
  if (next.session.status === "running") return next
  if (next.session.phase !== "focus" && next.session.mode === "study") next.session.phase = "focus"
  if (next.session.status === "idle") {
    next.session.segments = []
    next.session.totalSec = next.session.mode === "study" ? 0 : phaseDurationFor(next, next.session.phase)
  }
  var output = clone(next)
  openSegment(output.session, stamp)
  output.session.status = "running"
  if (output.commitment.active) {
    if (!(output.commitment.startedAt > 0)) output.commitment.startedAt = Math.floor(stamp)
    if (!(output.commitment.targetEndsAt > 0) && output.session.totalSec > 0) {
      var rem = Math.max(0, output.session.totalSec - elapsedSeconds(output.session, stamp))
      output.commitment.targetEndsAt = Math.floor(stamp + rem * 1000)
    }
  }
  return output
}

function pause(state, now) {
  var current = normalizeState(state, now)
  if (current.session.status !== "running") return current
  if (isDue(current, now)) return completePhase(current, now)
  var next = clone(current)
  closeOpenSegment(next.session, toMs(now))
  next.session.status = "paused"
  return next
}

function toggle(state, now) {
  var current = normalizeState(state, now)
  if (current.session.status === "running") return pause(current, now)
  return start(current, now)
}

function reset(state, now) {
  var current = normalizeState(state, now)
  if (current.commitment.active) return current
  if (current.session.mode !== "pomodoro") return current
  var base = current
  if (base.session.status === "running" && isDue(base, now)) base = completePhase(base, now)
  var next = clone(base)
  next.session.status = "idle"
  next.session.segments = []
  next.session.phase = "focus"
  next.session.totalSec = phaseDurationFor(next, "focus")
  next.completedSessions = 0
  return next
}

function skip(state, now) {
  var current = normalizeState(state, now)
  if (current.commitment.active) return current
  if (current.session.status === "running" && isDue(current, now)) return completePhase(current, now)
  var next = clone(current)
  next.session.segments = []
  next.session.status = "idle"
  if (next.session.mode === "study") {
    next.session.phase = "focus"
    next.session.totalSec = 0
    return next
  }
  if (next.session.phase === "focus") {
    next.session.phase = "short"
  } else {
    next.session.phase = "focus"
  }
  next.session.totalSec = phaseDurationFor(next, next.session.phase)
  return next
}

function setMode(state, mode, now) {
  var current = normalizeState(state, now)
  if (MODES.indexOf(mode) === -1) return current
  if (current.session.status !== "idle" || current.commitment.active) return current
  var next = clone(current)
  next.settings.mode = mode
  next.session.mode = mode
  next.session.phase = "focus"
  next.session.status = "idle"
  next.session.segments = []
  next.session.totalSec = mode === "study" ? 0 : phaseDurationFor(next, "focus")
  return next
}

function setPreset(state, preset, now) {
  var current = normalizeState(state, now)
  if (!PRESETS[preset] || current.session.status !== "idle" || current.commitment.active) return current
  var next = clone(current)
  next.settings.preset = preset
  next.session.preset = preset
  if (next.session.mode === "pomodoro") {
    next.session.phase = "focus"
    next.session.status = "idle"
    next.session.segments = []
    next.session.totalSec = phaseDurationFor(next, "focus")
  }
  return next
}


function setTask(state, text, now) {
  var next = normalizeState(state, now)
  next.session.task = sanitizeText(text, MAX_TASK_LENGTH)
  return next
}

function setAutoStart(state, value, now) {
  var next = normalizeState(state, now)
  next.settings.autoStart = value === true
  return next
}

function setCommitment(state, enabled, now) {
  var current = normalizeState(state, now)
  if (enabled === true) {
    if (current.commitment.active) return current
    if (current.session.phase !== "focus") return current
    if (current.session.status !== "idle" && current.session.status !== "running") return current
    var next = clone(current)
    var stamp = toMs(now)
    var started = current.session.status !== "idle"
    var targetEndsAt = 0
    if (started && current.session.totalSec > 0) {
      var remaining = Math.max(0, current.session.totalSec - elapsedSeconds(current.session, stamp))
      targetEndsAt = Math.floor(stamp + remaining * 1000)
    }
    next.commitment = {
      active: true,
      startedAt: started ? Math.floor(stamp) : 0,
      targetEndsAt: targetEndsAt,
      preDnd: null,
      siteBlocked: false
    }
    return next
  }
  if (!current.commitment.active) return current
  if (current.session.status === "running" || current.commitment.startedAt > 0) return current
  var cleared = clone(current)
  cleared.commitment = defaultCommitment()
  return cleared
}

function setCommitmentPreDnd(state, value, now) {
  var next = normalizeState(state, now)
  if (!next.commitment.active) return next
  next.commitment.preDnd = value === true ? true : (value === false ? false : null)
  return next
}

function setCommitmentSiteBlocked(state, value, now) {
  var next = normalizeState(state, now)
  if (!next.commitment.active) return next
  next.commitment.siteBlocked = value === true
  return next
}

function setDndHold(state, active, before, now) {
  var next = normalizeState(state, now)
  if (active === true) {
    next.dndHold = { active: true, before: before === true }
  } else {
    next.dndHold = { active: false, before: false }
  }
  return next
}

// ---- Sessions, day credit and stats helpers --------------------------------

function idInCollection(state, prefix, id) {
  function includesId(list) {
    if (!Array.isArray(list)) return false
    for (var i = 0; i < list.length; i++) {
      if (list[i] && list[i].id === id) return true
    }
    return false
  }
  if (prefix === "t") {
    function walk(list) {
      if (!Array.isArray(list)) return false
      for (var i = 0; i < list.length; i++) {
        if (!list[i]) continue
        if (list[i].id === id) return true
        if (walk(list[i].children)) return true
      }
      return false
    }
    return walk(state.tasks)
  }
  if (prefix === "h") return includesId(state.habits)
  if (prefix === "s") return includesId(state.sessions)
  if (prefix === "yt") return includesId(state.settings && state.settings.customStreams)
  return false
}

function allocateId(state, prefix) {
  var base = String(prefix || "x")
  var n = safeInt(state.nextId, 1, 1, MAX_NEXT_ID)
  var id = base + String(n)
  if (idInCollection(state, base, id)) {
    while (n < MAX_NEXT_ID) {
      n++
      id = base + String(n)
      if (!idInCollection(state, base, id)) break
    }
    if (idInCollection(state, base, id)) {
      var k = 1
      do { id = base + "-max-" + String(k); k++ } while (idInCollection(state, base, id))
      state.nextId = MAX_NEXT_ID
      return id
    }
  }
  state.nextId = n < MAX_NEXT_ID ? n + 1 : MAX_NEXT_ID
  return id
}

function addDayCredit(days, date, focusSec, sessions) {
  if (!DATE_RE.test(date) || !dateFromKey(date)) return
  var entry = days[date] && typeof days[date] === "object" ? days[date] : { focusSec: 0, sessions: 0 }
  entry.focusSec = clamp(Math.floor((Number(entry.focusSec) || 0) + Math.max(0, focusSec)), 0, MAX_DAY_SECONDS)
  entry.sessions = clamp(Math.floor((Number(entry.sessions) || 0) + Math.max(0, sessions)), 0, 10000)
  days[date] = entry
  var keys = Object.keys(days)
  if (keys.length > MAX_DAYS) {
    keys.sort()
    var removeCount = keys.length - MAX_DAYS
    for (var i = 0; i < removeCount; i++) delete days[keys[i]]
  }
}

function splitSegmentsByDay(segments, now, resetMin) {
  var msByDay = {}
  var stamp = toMs(now)
  var r = Math.max(0, Math.min(1439, Math.floor(Number(resetMin) || 0)))
  for (var i = 0; i < segments.length; i++) {
    var seg = segments[i]
    var start = Math.floor(seg.startMs)
    var end = seg.endMs > 0 ? Math.floor(seg.endMs) : Math.max(start, stamp)
    if (end <= start) continue
    var cursor = start
    var guard = 0
    while (cursor < end && guard < MAX_DAYS) {
      guard++
      var shifted = new Date(cursor - r * 60000)
      var nextBoundary = new Date(shifted.getFullYear(), shifted.getMonth(), shifted.getDate() + 1, 0, 0, 0, 0).getTime() + r * 60000
      var sliceEnd = Math.min(end, nextBoundary)
      var key = dateKey(cursor, r)
      msByDay[key] = (msByDay[key] || 0) + (sliceEnd - cursor)
      cursor = sliceEnd
    }
  }
  return msByDay
}

function distributeSeconds(msByDay, focusSec) {
  var keys = Object.keys(msByDay).sort()
  var totalMs = 0
  for (var i = 0; i < keys.length; i++) totalMs += msByDay[keys[i]]
  var out = {}
  if (totalMs <= 0 || focusSec <= 0) return out
  var assigned = 0
  var fracs = []
  for (var j = 0; j < keys.length; j++) {
    var exact = focusSec * msByDay[keys[j]] / totalMs
    var base = Math.floor(exact)
    out[keys[j]] = base
    assigned += base
    fracs.push({ key: keys[j], frac: exact - base })
  }
  var remainder = focusSec - assigned
  fracs.sort(function (a, b) { if (b.frac !== a.frac) return b.frac - a.frac; return a.key < b.key ? 1 : -1 })
  var idx = 0
  while (remainder > 0 && idx < fracs.length) {
    out[fracs[idx].key] += 1
    remainder--
    idx++
  }
  if (remainder > 0 && keys.length > 0) out[keys[keys.length - 1]] += remainder
  return out
}

function creditFocus(state, segments, focusSec, endedAt, mode, task, status, countSession) {
  var stamp = toMs(endedAt)
  var total = clamp(Math.floor(focusSec), 0, MAX_SESSION_SECONDS)
  var closed = closeOpenSegments(segments, stamp)
  var resetMin = resetMinFor(state)
  var msByDay = splitSegmentsByDay(closed, stamp, resetMin)
  var perDay = {}
  if (total > 0) {
    var distributed = distributeSeconds(msByDay, total)
    if (Object.keys(distributed).length === 0) {
      distributed[dateKey(stamp, resetMin)] = total
    }
    perDay = distributed
    var keys = Object.keys(perDay)
    for (var i = 0; i < keys.length; i++) {
      addDayCredit(state.days, keys[i], perDay[keys[i]], 0)
    }
  }
  if (countSession) {
    var today = dateKey(stamp, resetMin)
    if (state.days[today]) state.days[today].sessions = Math.min(10000, (state.days[today].sessions || 0) + 1)
    else addDayCredit(state.days, today, 0, 1)
  }
  var start = closed.length > 0 ? closed[0].startMs : Math.max(0, stamp - total * 1000)
  state.sessions.push({
    id: allocateId(state, "s"),
    mode: mode === "study" ? "study" : "pomodoro",
    startedAt: Math.floor(start),
    endedAt: Math.floor(stamp),
    focusSec: total,
    task: sanitizeText(task, MAX_TASK_LENGTH),
    status: status === "abandoned" ? "abandoned" : "completed"
  })
  if (state.sessions.length > MAX_SESSIONS) state.sessions = state.sessions.slice(state.sessions.length - MAX_SESSIONS)
}

function completePhase(state, now) {
  var current = normalizeState(state, now)
  if (current.session.status !== "running") return current
  if (!isDue(current, now)) return current
  var stamp = toMs(now)
  var next = clone(current)
  var prevPhase = next.session.phase
  var mode = next.session.mode
  closeOpenSegment(next.session, stamp)
  if (prevPhase === "focus") {
    var plannedSec = mode === "pomodoro" ? next.session.totalSec : clamp(next.session.totalSec, 0, MAX_TARGET_SECONDS)
    var plannedMs = plannedSec > 0 ? plannedSec * 1000 : 0
    var creditedSegments = plannedMs > 0
      ? trimSegmentsToLimit(next.session.segments, stamp, plannedMs)
      : next.session.segments
    var completedAt = lastSegmentEnd(creditedSegments, stamp)
    var actual = Math.floor(elapsedMs({ segments: creditedSegments }, stamp) / 1000)
    if (mode === "pomodoro") {
      creditFocus(next, creditedSegments, plannedSec, completedAt, mode, next.session.task, "completed", true)
      next.completedSessions = Math.min(1000000, next.completedSessions + 1)
      var every = presetConfig(next.session.preset).longEvery
      next.session.phase = next.completedSessions % every === 0 ? "long" : "short"
      next.session.totalSec = phaseDurationFor(next, next.session.phase)
      next.commitment = defaultCommitment()
      if (next.settings.autoStart) {
        next.session.segments = []
        openSegment(next.session, stamp)
        next.session.status = "running"
      } else {
        next.session.segments = []
        next.session.status = "idle"
      }
    } else {
      var focusSec = Math.max(0, actual)
      creditFocus(next, creditedSegments, focusSec, completedAt, mode, next.session.task, "completed", focusSec >= 1)
      next.commitment = defaultCommitment()
      next.session.phase = "focus"
      next.session.totalSec = 0
      next.session.segments = []
      next.session.status = "idle"
    }
  } else {
    next.session.phase = "focus"
    next.session.totalSec = phaseDurationFor(next, "focus")
    next.commitment = defaultCommitment()
    if (next.settings.autoStart) {
      next.session.segments = []
      openSegment(next.session, stamp)
      next.session.status = "running"
    } else {
      next.session.segments = []
      next.session.status = "idle"
    }
  }
  return next
}

function syncDue(state, now) {
  var current = normalizeState(state, now)
  if (!isDue(current, now)) return { state: current, event: null }
  var previousPhase = current.session.phase
  var mode = current.session.mode
  var next = completePhase(current, now)
  return { state: next, event: { type: "complete", previousPhase: previousPhase, mode: mode } }
}

function finishCommitment(state, now) {
  var current = normalizeState(state, now)
  if (!current.commitment.active) return current
  var stamp = toMs(now)
  var next = clone(current)
  var session = next.session
  var active = session.status === "running" || session.status === "paused"
  var focusSec = 0
  if (active) {
    closeOpenSegment(session, stamp)
    var limitMs = session.totalSec > 0 ? session.totalSec * 1000 : 0
    var creditedSegments = limitMs > 0
      ? trimSegmentsToLimit(session.segments, stamp, limitMs)
      : session.segments
    var completedAt = lastSegmentEnd(creditedSegments, stamp)
    focusSec = Math.min(MAX_SESSION_SECONDS, Math.floor(elapsedMs({ segments: creditedSegments }, stamp) / 1000))
    if (focusSec >= 1) {
      creditFocus(next, creditedSegments, focusSec, completedAt, session.mode, session.task, "completed", true)
    }
  }
  if (session.mode === "pomodoro" && focusSec >= 1) {
    next.completedSessions = Math.min(1000000, next.completedSessions + 1)
    var every = presetConfig(session.preset).longEvery
    session.phase = next.completedSessions % every === 0 ? "long" : "short"
    session.totalSec = phaseDurationFor(next, session.phase)
    session.segments = []
    if (next.settings.autoStart) {
      openSegment(session, stamp)
      session.status = "running"
    } else {
      session.status = "idle"
    }
  } else if (session.mode === "pomodoro") {
    session.phase = "focus"
    session.totalSec = phaseDurationFor(next, "focus")
    session.segments = []
    session.status = "idle"
  } else {
    session.phase = "focus"
    session.totalSec = 0
    session.segments = []
    session.status = "idle"
  }
  next.commitment = defaultCommitment()
  return next
}

function finishStudy(state, now) {
  var current = normalizeState(state, now)
  if (current.session.mode !== "study") return current
  if (current.session.status !== "running" && current.session.status !== "paused") return current
  var next = clone(current)
  var stamp = toMs(now)
  closeOpenSegment(next.session, stamp)
  var limitMs = next.session.totalSec > 0 ? next.session.totalSec * 1000 : 0
  var creditedSegments = limitMs > 0
    ? trimSegmentsToLimit(next.session.segments, stamp, limitMs)
    : next.session.segments
  var completedAt = lastSegmentEnd(creditedSegments, stamp)
  var focusSec = Math.min(MAX_SESSION_SECONDS, Math.floor(elapsedMs({ segments: creditedSegments }, stamp) / 1000))
  if (focusSec >= 1) creditFocus(next, creditedSegments, focusSec, completedAt, "study", next.session.task, "completed", true)
  next.session.status = "idle"
  next.session.phase = "focus"
  next.session.segments = []
  next.session.totalSec = 0
  return next
}

function formatTime(seconds) {
  var n = Number(seconds)
  var total = Math.max(0, Math.floor(isFinite(n) ? n : 0))
  var h = Math.floor(total / 3600)
  var m = Math.floor((total % 3600) / 60)
  var s = total % 60
  var mm = String(m).padStart(2, "0")
  var ss = String(s).padStart(2, "0")
  return h > 0 ? h + ":" + mm + ":" + ss : mm + ":" + ss
}

function formatDuration(seconds) {
  var n = Number(seconds)
  var total = Math.max(0, Math.floor(isFinite(n) ? n : 0))
  if (total < 60) return total + "s"
  var h = Math.floor(total / 3600)
  var m = Math.floor((total % 3600) / 60)
  if (h > 0) return m > 0 ? h + "h " + m + "m" : h + "h"
  return m + "m"
}

// ---- Stats ------------------------------------------------------------------

function dayTotals(state, key) {
  var entry = state && state.days && state.days[key] ? state.days[key] : null
  return {
    focusSec: entry ? safeInt(entry.focusSec, 0, 0, MAX_DAY_SECONDS) : 0,
    sessions: entry ? safeInt(entry.sessions, 0, 0, 10000) : 0
  }
}

function todayTotals(state, now) {
  return dayTotals(state, dateKey(now, resetMinFor(state)))
}

function liveExtraSeconds(state, now) {
  var out = Object.create(null)
  if (!state || !state.session) return out
  var session = state.session
  if (session.status === "idle" || session.phase !== "focus") return out
  if (!Array.isArray(session.segments) || session.segments.length === 0) return out
  var stamp = toMs(now)
  var resetMin = resetMinFor(state)
  var total = clamp(Number(session.totalSec) || 0, 0, MAX_TARGET_SECONDS)
  var segs = total > 0
    ? trimSegmentsToLimit(session.segments, stamp, total * 1000)
    : closeOpenSegments(session.segments, stamp)
  var msByDay = splitSegmentsByDay(segs, stamp, resetMin)
  var keys = Object.keys(msByDay)
  for (var i = 0; i < keys.length; i++) {
    out[keys[i]] = Math.max(0, Math.floor((msByDay[keys[i]] || 0) / 1000))
  }
  return out
}

function liveTodaySeconds(state, now) {
  if (!state) return 0
  var todayKey = dateKey(now, resetMinFor(state))
  var base = dayTotals(state, todayKey).focusSec
  var extra = liveExtraSeconds(state, now)
  return base + (extra[todayKey] || 0)
}

function weekDays(state, now) {
  var today = dateKey(now, resetMinFor(state))
  var extra = liveExtraSeconds(state, now)
  var out = []
  for (var i = 6; i >= 0; i--) {
    var key = shiftDateKey(today, -i)
    out.push({ date: key, secs: dayTotals(state, key).focusSec + (extra[key] || 0), isToday: key === today })
  }
  return out
}

function monthCalendar(state, year, month, now) {
  var y = safeInt(year, new Date(toMs(now)).getFullYear(), 1900, 2200)
  var m = safeInt(month, 1, 1, 12)
  if (m < 1) m = 1
  if (m > 12) m = 12
  var daysIn = new Date(y, m, 0).getDate()
  var first = new Date(y, m - 1, 1, 12, 0, 0, 0)
  var offset = (first.getDay() + 6) % 7 // Monday = 0
  var today = dateKey(now, resetMinFor(state))
  var extra = liveExtraSeconds(state, now)
  var days = []
  var total = 0
  for (var d = 1; d <= daysIn; d++) {
    var key = String(y).padStart(4, "0") + "-" + String(m).padStart(2, "0") + "-" + String(d).padStart(2, "0")
    var secs = dayTotals(state, key).focusSec + (extra[key] || 0)
    total += secs
    days.push({ date: key, day: d, secs: secs, isToday: key === today })
  }
  return { year: y, month: m, offset: offset, days: days, total: total }
}

function yearMonths(state, year, now) {
  var y = safeInt(year, new Date(toMs(now)).getFullYear(), 1900, 2200)
  var months = []
  var total = 0
  for (var m = 1; m <= 12; m++) {
    var cal = monthCalendar(state, y, m, now)
    total += cal.total
    months.push({ month: m, secs: cal.total, offset: cal.offset, days: cal.days })
  }
  return { year: y, months: months, total: total }
}

function streak(state, now) {
  var key = dateKey(now, resetMinFor(state))
  var extra = liveExtraSeconds(state, now)
  function secsOn(k) { return dayTotals(state, k).focusSec + (extra[k] || 0) }
  if (secsOn(key) <= 0) key = shiftDateKey(key, -1)
  var count = 0
  var guard = 0
  while (guard < MAX_DAYS) {
    guard++
    if (secsOn(key) <= 0) break
    count++
    key = shiftDateKey(key, -1)
  }
  return count
}

// ---- Tasks ------------------------------------------------------------------

function taskCounts(tasks) {
  var total = 0
  var done = 0
  function walk(list) {
    if (!Array.isArray(list)) return
    for (var i = 0; i < list.length; i++) {
      total++
      if (list[i].done) done++
      walk(list[i].children)
    }
  }
  walk(tasks)
  return { total: total, done: done }
}

function visibleTasks(tasks) {
  var out = []
  function walk(list, depth, parentId) {
    if (!Array.isArray(list)) return
    for (var i = 0; i < list.length; i++) {
      var node = list[i]
      var counts = taskCounts([node])
      out.push({
        id: node.id,
        text: node.text,
        done: node.done === true,
        collapsed: node.collapsed === true,
        depth: depth,
        parentId: parentId || "",
        childCount: Array.isArray(node.children) ? node.children.length : 0,
        doneCount: counts.done,
        totalCount: counts.total
      })
      if (!node.collapsed) walk(node.children, depth + 1, node.id)
    }
  }
  walk(tasks, 0, "")
  return out
}

function findTask(tasks, id) {
  if (!Array.isArray(tasks)) return null
  for (var i = 0; i < tasks.length; i++) {
    if (tasks[i].id === id) return { node: tasks[i], list: tasks, index: i }
    var found = findTask(tasks[i].children, id)
    if (found) return found
  }
  return null
}

function taskDepth(tasks, id) {
  function walk(list, depth) {
    if (!Array.isArray(list)) return -1
    for (var i = 0; i < list.length; i++) {
      if (list[i].id === id) return depth
      var found = walk(list[i].children, depth + 1)
      if (found !== -1) return found
    }
    return -1
  }
  return walk(tasks, 1)
}

function addTask(state, parentId, text, now) {
  var current = normalizeState(state, now)
  var label = sanitizeText(text, MAX_TASK_LENGTH)
  if (!label) return current
  var counts = taskCounts(current.tasks)
  if (counts.total >= MAX_TASKS) return current
  var next = clone(current)
  var parent = null
  if (parentId) {
    var found = findTask(next.tasks, parentId)
    if (!found) return current
    if (taskDepth(next.tasks, parentId) >= MAX_TASK_DEPTH) return current
    parent = found.node
  }
  var node = { id: allocateId(next, "t"), text: label, done: false, collapsed: false, children: [] }
  if (parent) {
    if (!Array.isArray(parent.children)) parent.children = []
    parent.children.push(node)
  } else {
    next.tasks.push(node)
  }
  return next
}

function addSubtask(state, parentId, text, now) {
  return addTask(state, parentId, text, now)
}

function renameTask(state, id, text, now) {
  var current = normalizeState(state, now)
  var label = sanitizeText(text, MAX_TASK_LENGTH)
  if (!label) return current
  var next = clone(current)
  var found = findTask(next.tasks, id)
  if (!found) return current
  found.node.text = label
  return next
}

function toggleTask(state, id, now) {
  var current = normalizeState(state, now)
  var next = clone(current)
  var found = findTask(next.tasks, id)
  if (!found) return current
  found.node.done = !found.node.done
  return next
}

function deleteTask(state, id, now) {
  var current = normalizeState(state, now)
  var next = clone(current)
  var found = findTask(next.tasks, id)
  if (!found) return current
  found.list.splice(found.index, 1)
  return next
}

function toggleCollapse(state, id, now) {
  var current = normalizeState(state, now)
  var next = clone(current)
  var found = findTask(next.tasks, id)
  if (!found) return current
  if (!found.node.children || found.node.children.length === 0) return current
  found.node.collapsed = !found.node.collapsed
  return next
}

// ---- Habits -----------------------------------------------------------------

function findHabit(habits, id) {
  if (!Array.isArray(habits)) return null
  for (var i = 0; i < habits.length; i++) if (habits[i].id === id) return habits[i]
  return null
}

function addHabit(state, name, now) {
  var current = normalizeState(state, now)
  var label = sanitizeText(name, MAX_LABEL)
  if (!label || current.habits.length >= MAX_HABITS) return current
  var next = clone(current)
  next.habits.push({ id: allocateId(next, "h"), name: label, done: [] })
  return next
}

function renameHabit(state, id, name, now) {
  var current = normalizeState(state, now)
  var label = sanitizeText(name, MAX_LABEL)
  if (!label) return current
  var next = clone(current)
  var habit = findHabit(next.habits, id)
  if (!habit) return current
  habit.name = label
  return next
}

function deleteHabit(state, id, now) {
  var current = normalizeState(state, now)
  var next = clone(current)
  var before = next.habits.length
  next.habits = next.habits.filter(function (h) { return h.id !== id })
  return next.habits.length === before ? current : next
}

function toggleHabit(state, id, now) {
  var current = normalizeState(state, now)
  var next = clone(current)
  var habit = findHabit(next.habits, id)
  if (!habit) return current
  var key = dateKey(now, resetMinFor(current))
  var idx = habit.done.indexOf(key)
  if (idx !== -1) {
    habit.done.splice(idx, 1)
  } else {
    habit.done.push(key)
    habit.done.sort()
    if (habit.done.length > MAX_HABIT_DATES) habit.done = habit.done.slice(habit.done.length - MAX_HABIT_DATES)
  }
  return next
}

function habitStreak(habit, now, resetMin) {
  if (!habit || !Array.isArray(habit.done)) return 0
  var set = {}
  for (var i = 0; i < habit.done.length; i++) set[habit.done[i]] = true
  var key = dateKey(now, resetMin || 0)
  if (!set[key]) key = shiftDateKey(key, -1)
  var count = 0
  var guard = 0
  while (guard < MAX_HABIT_DATES) {
    guard++
    if (!set[key]) break
    count++
    key = shiftDateKey(key, -1)
  }
  return count
}

function habitWeek(habit, now, resetMin) {
  var set = {}
  if (habit && Array.isArray(habit.done)) {
    for (var i = 0; i < habit.done.length; i++) set[habit.done[i]] = true
  }
  var today = dateKey(now, resetMin || 0)
  var out = []
  for (var d = 6; d >= 0; d--) {
    var key = shiftDateKey(today, -d)
    out.push({ date: key, done: !!set[key], isToday: key === today })
  }
  return out
}

// ---- Hyprland event helpers --------------------------------------------------

function normalizeHexAddress(addr) {
  var s = String(addr || "").trim().toLowerCase()
  if (!s) return ""
  if (s.indexOf("0x") !== 0) s = "0x" + s
  return /^0x[0-9a-f]{1,32}$/.test(s) ? s : ""
}

function parseOpenWindowEvent(data) {
  var raw = String(data === undefined || data === null ? "" : data)
  if (!raw) return null
  var first = raw.indexOf(",")
  if (first < 0) return null
  var second = raw.indexOf(",", first + 1)
  if (second < 0) return null
  var third = raw.indexOf(",", second + 1)
  if (third < 0) return null
  var address = normalizeHexAddress(raw.slice(0, first))
  if (!address) return null
  return {
    address: address,
    workspaceName: sanitizeText(raw.slice(first + 1, second), MAX_LABEL),
    appClass: sanitizeText(raw.slice(second + 1, third), MAX_LABEL),
    title: sanitizeText(raw.slice(third + 1), MAX_TASK_LENGTH)
  }
}

function matchesBlockedApp(list, cls) {
  var key = String(cls === undefined || cls === null ? "" : cls).trim().toLowerCase()
  if (!key || !Array.isArray(list)) return false
  for (var i = 0; i < list.length; i++) {
    if (String(list[i] || "").trim().toLowerCase() === key) return true
  }
  return false
}

// ---- Settings / preferences --------------------------------------------------

function setDnd(state, value, now) {
  var next = normalizeState(state, now)
  next.settings.dnd = value === true
  return next
}
function setBreakOverlay(state, value, now) {
  var next = normalizeState(state, now)
  next.settings.breakOverlay = value === true
  return next
}
function setNotify(state, value, now) {
  var next = normalizeState(state, now)
  next.settings.notify = value === true
  return next
}
function setSoundEnabled(state, value, now) {
  var next = normalizeState(state, now)
  next.settings.soundEnabled = value === true
  return next
}
function setAutoStartAudio(state, value, now) {
  var next = normalizeState(state, now)
  next.settings.autoStartAudio = value === true
  return next
}
function setCueSounds(state, value, now) {
  var next = normalizeState(state, now)
  next.settings.cueSounds = value === true
  return next
}
function setCueVolume(state, value, now) {
  var next = normalizeState(state, now)
  next.settings.cueVolume = safeInt(value, 50, 0, 100)
  return next
}
function setMasterVolume(state, value, now) {
  var next = normalizeState(state, now)
  next.settings.masterVolume = safeInt(value, 60, 0, 100)
  return next
}
function setSoundVolume(state, id, value, now) {
  var next = normalizeState(state, now)
  var key = String(id || "").toLowerCase()
  if (!ID_RE.test(key)) return next
  next.settings.sounds[key] = safeInt(value, 0, 0, 100)
  return next
}
function setDailyGoal(state, seconds, now) {
  var next = normalizeState(state, now)
  next.settings.dailyGoalSec = safeInt(seconds, 7200, 0, MAX_TARGET_SECONDS)
  return next
}
function setDayResetMin(state, minutes, now) {
  var next = normalizeState(state, now)
  next.settings.dayResetMin = safeInt(minutes, 0, 0, 1439)
  return next
}

function addCustomStream(state, url, name, now) {
  var current = normalizeState(state, now)
  var clean = sanitizeYouTubeUrl(url)
  if (!clean) return current
  var next = clone(current)
  if (next.settings.customStreams.length >= MAX_CUSTOM_STREAMS) return current
  for (var i = 0; i < next.settings.customStreams.length; i++) {
    if (next.settings.customStreams[i].url === clean) return current
  }
  var id = allocateId(next, "yt")
  var label = sanitizeText(name, MAX_LABEL)
  if (!label) label = nextStreamLabel(next.settings.customStreams)
  next.settings.customStreams.push({ id: id, name: label, url: clean })
  next.settings.sounds[id] = 60
  next.settings.soundEnabled = true
  return next
}

function removeSound(state, id, now) {
  var current = normalizeState(state, now)
  var key = String(id === undefined || id === null ? "" : id).toLowerCase()
  if (!ID_RE.test(key)) return current
  var next = clone(current)
  var removedCustom = false
  var kept = []
  for (var i = 0; i < next.settings.customStreams.length; i++) {
    if (next.settings.customStreams[i].id === key) removedCustom = true
    else kept.push(next.settings.customStreams[i])
  }
  next.settings.customStreams = kept
  if (!removedCustom && SOUND_IDS.indexOf(key) !== -1) {
    if (next.settings.hiddenSounds.indexOf(key) === -1) next.settings.hiddenSounds.push(key)
  } else if (!removedCustom) {
    return current
  }
  delete next.settings.sounds[key]
  return next
}

function restoreHiddenSounds(state, now) {
  var next = normalizeState(state, now)
  next.settings.hiddenSounds = []
  return next
}

function setAppearance(state, values, now) {
  var current = normalizeState(state, now)
  if (!values || typeof values !== "object") return current
  var next = clone(current)
  var merged = clone(next.settings.appearance)
  var keys = ["theme", "accent", "customAccent", "glow", "opacity", "eqVisualizer", "eqIntensity"]
  for (var i = 0; i < keys.length; i++) {
    var k = keys[i]
    if (Object.prototype.hasOwnProperty.call(values, k)) merged[k] = values[k]
  }
  next.settings.appearance = normalizeAppearance(merged)
  return next
}

function resetAppearance(state, now) {
  var next = normalizeState(state, now)
  next.settings.appearance = defaultAppearance()
  return next
}
function setFullscreen(state, value, now) {
  var next = normalizeState(state, now)
  next.ui.fullscreen = value === true
  return next
}
function addBlockedApp(state, appClass, now) {
  var next = normalizeState(state, now)
  var value = sanitizeApp(appClass)
  if (!value) return next
  var list = next.settings.blockedApps.slice()
  var key = value.toLowerCase()
  for (var i = 0; i < list.length; i++) if (list[i].toLowerCase() === key) return next
  if (list.length >= MAX_APPS) return next
  list.push(value)
  next.settings.blockedApps = list
  return next
}
function removeBlockedApp(state, appClass, now) {
  var next = normalizeState(state, now)
  var key = String(sanitizeApp(appClass) || "").toLowerCase()
  if (!key) return next
  next.settings.blockedApps = next.settings.blockedApps.filter(function (item) { return item.toLowerCase() !== key })
  return next
}
function addBlockedDomain(state, domain, now) {
  var next = normalizeState(state, now)
  var value = sanitizeDomain(domain)
  if (!value) return next
  var list = next.settings.blockedDomains.slice()
  if (list.indexOf(value) !== -1) return next
  if (list.length >= MAX_DOMAINS) return next
  list.push(value)
  list.sort()
  next.settings.blockedDomains = list
  return next
}
function removeBlockedDomain(state, domain, now) {
  var next = normalizeState(state, now)
  var key = sanitizeDomain(domain)
  if (!key) return next
  next.settings.blockedDomains = next.settings.blockedDomains.filter(function (item) { return item !== key })
  return next
}
function setBlockedHidden(state, hidden, now) {
  var next = normalizeState(state, now)
  next.blockedHidden = normalizeBlockedHidden(hidden)
  return next
}
function setSiteBlock(state, value, now) {
  var next = normalizeState(state, now)
  next.settings.siteBlock = value === true
  return next
}
function setView(state, view, now) {
  var current = normalizeState(state, now)
  var target = view === "room" || view === "pomodoro" ? "timer" : view
  if (VIEWS.indexOf(target) === -1) return current
  var next = clone(current)
  next.ui.view = target
  return next
}
function setStatsTab(state, tab, now) {
  var next = normalizeState(state, now)
  if (STATS_TABS.indexOf(tab) !== -1) next.ui.statsTab = tab
  return next
}
function setMonthOffset(state, offset, now) {
  var next = normalizeState(state, now)
  next.ui.monthOffset = safeInt(offset, 0, -1200, 1200)
  return next
}
