import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import "Model.js" as Model
import "Theme.js" as Theme
import "controllers"

// Single owner of persistent workspace state and side effects. BarWidget and
// FocusOverlay receive this object via Omarchy's plugin service injection.
Item {
  id: root

  property string omarchyPath: Quickshell.env("OMARCHY_PATH")
  property var shell: null
  property var manifest: null

  property var state: Model.defaultState(Date.now())
  property double nowMs: Date.now()
  property bool ready: false
  property bool storageHealthy: true
  property string errorText: ""
  property string saveError: ""
  property bool breakDismissed: false
  property string savedNotice: ""
  property bool audioStarted: false
  property bool readOverflow: false
  property string loadedLine: ""
  property string readError: ""
  property bool writeQueued: false
  property string pendingWrite: ""
  property string writeError: ""
  property bool writerTimedOut: false
  property var writeCallbacks: []
  property bool alive: true

  readonly property string helperEnvHome: Quickshell.env("HOME") || ""
  readonly property var helperEnv: ({
    "HOME": helperEnvHome,
    "XDG_STATE_HOME": Quickshell.env("XDG_STATE_HOME") || ""
  })
  readonly property string stateHelperPath: decodeURIComponent(String(Qt.resolvedUrl("bin/omafocus-state")).replace(/^file:\/\//, ""))
  readonly property string audioHelperPath: decodeURIComponent(String(Qt.resolvedUrl("bin/omafocus-audio")).replace(/^file:\/\//, ""))
  readonly property string hostsSourcePath: decodeURIComponent(String(Qt.resolvedUrl("bin/omafocus-hosts")).replace(/^file:\/\//, ""))
  readonly property string journalHelperPath: decodeURIComponent(String(Qt.resolvedUrl("bin/omafocus-journal")).replace(/^file:\/\//, ""))
  readonly property string hostsInstalledPath: "/usr/local/bin/omafocus-hosts"
  readonly property string soundsDir: decodeURIComponent(String(Qt.resolvedUrl("sounds/")).replace(/^file:\/\//, "")).replace(/\/$/, "")
  readonly property string cuesDir: decodeURIComponent(String(Qt.resolvedUrl("sounds/cues/")).replace(/^file:\/\//, "")).replace(/\/$/, "")
  readonly property string omarchyRoot: omarchyPath && omarchyPath.length > 0 ? omarchyPath : "/usr/share/omarchy"
  property string soundPlayer: "/usr/bin/pw-play"

  readonly property var session: state.session
  readonly property bool running: state.session.status === "running"
  readonly property bool paused: state.session.status === "paused"
  readonly property bool commitmentArmed: state.commitment.active === true
  readonly property bool committed: state.commitment.active === true
    && (state.session.status !== "idle" || Number(state.commitment.startedAt || 0) > 0)
  readonly property bool isFocusActive: ready && running && state.session.phase === "focus"
  readonly property bool isFocusBlocking: ready && state.session.phase === "focus"
    && (state.session.status === "running" || state.session.status === "paused"
      || (state.commitment.active === true && Number(state.commitment.startedAt || 0) > 0))
  readonly property bool isBreakPhase: state.session.mode === "pomodoro" && state.session.phase !== "focus"
  readonly property bool breakOverlayVisible: ready && !committed && state.settings.breakOverlay && isBreakPhase && !breakDismissed
  readonly property int elapsedSec: Model.elapsedSeconds(state.session, nowMs)
  readonly property int remainingSec: Model.remainingSeconds(state.session, nowMs)
  readonly property int todayFocusSec: Model.liveTodaySeconds(state, nowMs)
  readonly property int displaySec: state.session.mode === "study" ? todayFocusSec : remainingSec
  readonly property bool audioActive: ready && state.settings.soundEnabled === true
    && root.audioStarted && Number(state.settings.masterVolume) > 0
  readonly property var appearance: state.settings && state.settings.appearance ? state.settings.appearance : Model.defaultAppearance()
  readonly property bool liquidGlass: root.appearance.theme === "liquid-glass"
  readonly property bool lightMode: {
    var c = Commons.Color.background
    return (0.299 * c.r + 0.587 * c.g + 0.114 * c.b) > 0.55
  }
  readonly property var glassPalette: Theme.palette("liquid-glass", root.lightMode)
  function glassColor(key, alpha) {
    var p = root.glassPalette
    var raw = p && typeof p[key] === "string" ? p[key] : ""
    if (!raw || raw.length < 7) return Qt.rgba(0, 0, 0, alpha === undefined ? 1 : alpha)
    return Qt.rgba(
      parseInt(raw.slice(1, 3), 16) / 255,
      parseInt(raw.slice(3, 5), 16) / 255,
      parseInt(raw.slice(5, 7), 16) / 255,
      alpha === undefined ? 1 : Math.max(0, Math.min(1, Number(alpha) || 0))
    )
  }
  function alphaColor(color, alpha) {
    return Qt.rgba(color.r, color.g, color.b, Math.max(0, Math.min(1, Number(alpha) || 0)))
  }
  readonly property color accentColor: {
    var a = root.appearance
    if (a.accent === "warning") return Commons.Color.warning
    if (a.accent === "urgent") return Commons.Color.urgent
    if (a.accent === "custom") return root.colorFromHex(a.customAccent)
    return Commons.Color.accent
  }
  readonly property color urgentColor: Commons.Color.urgent
  readonly property color warningColor: Commons.Color.warning
  readonly property color themeForeground: root.liquidGlass ? root.glassColor("foreground") : Commons.Color.foreground
  readonly property color themeBackground: root.liquidGlass ? root.glassColor("background") : Commons.Color.background
  readonly property color dimForeground: root.liquidGlass
    ? root.alphaColor(root.themeForeground, root.glassPalette.dimAlpha)
    : Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.60)
  readonly property color faintForeground: root.liquidGlass
    ? root.alphaColor(root.themeForeground, root.glassPalette.faintAlpha)
    : Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.14)
  readonly property color panelFill: root.liquidGlass
    ? root.glassColor("panel", root.glassPalette.panelAlpha)
    : Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.04)
  readonly property color panelBorder: root.liquidGlass
    ? root.glassColor("panelBorder", root.glassPalette.panelBorderAlpha)
    : Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.14)
  readonly property color faintFill: root.liquidGlass
    ? root.alphaColor(root.themeForeground, root.glassPalette.faintAlpha)
    : Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.10)
  readonly property color placeholderColor: root.liquidGlass
    ? root.alphaColor(root.themeForeground, 0.42)
    : Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.42)
  function linearChannel(value) {
    var v = Math.max(0, Math.min(1, Number(value) || 0))
    return v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4)
  }
  function contrastText(color) {
    if (!color) return Commons.Color.foreground
    var lum = 0.2126 * root.linearChannel(color.r)
      + 0.7152 * root.linearChannel(color.g)
      + 0.0722 * root.linearChannel(color.b)
    return lum > 0.179 ? Qt.rgba(0, 0, 0, 1) : Qt.rgba(1, 1, 1, 1)
  }
  function contrastTextOn(bg, fg, alpha) {
    var a = Math.max(0, Math.min(1, Number(alpha) || 0))
    var b = bg || root.themeBackground
    var f = fg || root.accentColor
    var mix = function(x, y) { return Math.max(0, Math.min(1, x * (1 - a) + y * a)) }
    return root.contrastText(Qt.rgba(mix(b.r, f.r), mix(b.g, f.g), mix(b.b, f.b), 1))
  }
  readonly property color accentTextColor: root.contrastText(root.accentColor)
  readonly property color selectionTextColor: root.accentTextColor
  readonly property color glassRim: root.liquidGlass ? root.glassColor("rim", root.glassPalette.rimAlpha) : root.panelBorder
  readonly property color glassBase: root.liquidGlass ? root.glassColor("base") : Commons.Color.background
  readonly property string uiFontFamily: root.liquidGlass ? Theme.fontFamily("liquid-glass") : Style.font.family
  readonly property real glowFactor: Math.max(0, Math.min(1.8, (Number(root.appearance.glow) || 0) / 55))
  readonly property real surfaceAlpha: Math.max(0.55, Math.min(1, (Number(root.appearance.opacity) || 98) / 100))
  readonly property real glassOpacityRatio: Math.max(0, Math.min(1, ((Number(root.appearance.opacity) || 98) - 55) / 45))
  readonly property real glassCardAlpha: root.liquidGlass
    ? 0.10 + 0.26 * root.glassOpacityRatio
    : root.surfaceAlpha
  readonly property real glassShieldAlpha: root.liquidGlass
    ? 0.16 + 0.28 * root.glassOpacityRatio
    : root.surfaceAlpha
  readonly property color glassCardColor: root.alphaColor(root.glassBase, root.glassCardAlpha)
  readonly property color glassShieldColor: root.alphaColor(root.glassBase, root.glassShieldAlpha)
  readonly property int eqIntensity: Math.max(0, Math.min(100, Number(root.appearance.eqIntensity) || 0))
  readonly property bool visualizerActive: root.appearance.eqVisualizer !== false && (root.running || root.committed)
  readonly property real progressValue: state.session.mode === "study" && state.session.totalSec <= 0
    ? 0 : Model.progress(state, nowMs)
  readonly property bool canResumeCommitment: state.commitment.active === true && state.session.status === "running"

  property alias hostsInstalled: hosts.installed
  property alias hostsStatus: hosts.statusText
  property alias hostsBusy: hosts.busy
  property alias hostsError: hosts.lastError
  property alias audioError: audio.lastError
  property alias audioSpectrum: audio.spectrum
  property alias runningApps: blocker.runningAppClasses
  property alias blockerHiddenCount: blocker.hiddenCount
  readonly property var journal: journalStore

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  // ---- Loading and persistence ---------------------------------------------

  Process {
    id: stateReader
    command: ["/usr/bin/python3", "-I", "-S", root.stateHelperPath, "read"]
    clearEnvironment: true
    environment: root.helperEnv
    stdout: SplitParser {
      onRead: function(line) {
        if (line.length > 1048576) {
          root.readOverflow = true
          return
        }
        root.loadedLine = line
      }
    }
    stderr: SplitParser {
      onRead: function(line) {
        if (root.readError.length < 500) root.readError += String(line).slice(0, 240)
      }
    }
    onExited: function(code) {
      root.handleReadResult(code, false)
    }
  }

  Process {
    id: legacyReader
    command: ["/usr/bin/python3", "-I", "-S", root.stateHelperPath, "read-legacy"]
    clearEnvironment: true
    environment: root.helperEnv
    stdout: SplitParser {
      onRead: function(line) {
        if (line.length > 1048576) {
          root.readOverflow = true
          return
        }
        root.loadedLine = line
      }
    }
    stderr: SplitParser {
      onRead: function(line) {
        if (root.readError.length < 500) root.readError += String(line).slice(0, 240)
      }
    }
    onExited: function(code) {
      root.handleReadResult(code, true)
    }
  }

  Process {
    id: stateWriter
    command: ["/usr/bin/python3", "-I", "-S", root.stateHelperPath, "write"]
    stdinEnabled: true
    clearEnvironment: true
    environment: root.helperEnv
    stdout: SplitParser {
      onRead: function(line) {
        // helper prints "ok"; ignore bounded reply
      }
    }
    stderr: SplitParser {
      onRead: function(line) {
        if (root.writeError.length < 400) root.writeError += String(line).slice(0, 200)
      }
    }
    onStarted: function() {
      root.writerTimedOut = false
      root.writeError = ""
      writerWatchdog.restart()
      if (root.pendingWrite.length > 0) stateWriter.write(root.pendingWrite)
    }
    onExited: function(code) {
      writerWatchdog.stop()
      var ok = code === 0
      if (ok) {
        root.saveError = ""
      } else if (root.writerTimedOut) {
        root.saveError = strings.t("error.saveTimeout")
      } else {
        root.saveError = root.writeError.length > 0 ? root.writeError : strings.t("error.saveFailed")
      }
      root.writerTimedOut = false
      root.writeError = ""
      root.pendingWrite = ""
      if (root.writeQueued) {
        root.writeQueued = false
        root.queueWrite()
        if (!stateWriter.running) root.finishWriteCallbacks(false)
        return
      }
      root.finishWriteCallbacks(ok)
    }
  }

  Timer {
    id: writerWatchdog
    interval: 4000
    repeat: false
    onTriggered: {
      if (stateWriter.running) {
        root.writerTimedOut = true
        stateWriter.signal(9)
        root.saveError = strings.t("error.saveTimeout")
      }
    }
  }

  Timer {
    id: saveDebounce
    interval: 150
    repeat: false
    onTriggered: root.queueWrite()
  }

  Timer {
    id: savedNoticeTimer
    interval: 4000
    repeat: false
    onTriggered: root.savedNotice = ""
  }

  function loadState() {
    root.readError = ""
    root.loadedLine = ""
    root.readOverflow = false
    stateReader.running = true
  }

  function handleReadResult(code, legacy) {
    if (!root.alive) return
    if (root.readOverflow || code !== 0) {
      if (legacy) {
        console.warn("OmaFocus: ignoring unreadable legacy state: " + String(root.readError || "read failed").slice(0, 160))
        applyLoaded(Model.defaultState(Date.now()), false)
        return
      }
      failLoad(root.readError.length > 0 ? root.readError : strings.t("error.loadFailed"))
      return
    }
    if (root.loadedLine.trim() === "") {
      if (!legacy) {
        root.readError = ""
        root.loadedLine = ""
        root.readOverflow = false
        legacyReader.running = true
        return
      }
      applyLoaded(Model.defaultState(Date.now()), false)
      return
    }
    var parsed = null
    try {
      parsed = JSON.parse(root.loadedLine)
    } catch (e) {
      failLoad(strings.t("error.stateInvalid"))
      return
    }
    var migrated = legacy
    var normalized = Model.normalizeState(parsed, Date.now())
    applyLoaded(normalized, migrated)
  }

  function applyLoaded(next, migrated) {
    var viewBefore = next.ui.view
    var modeBefore = next.session.mode
    var statusBefore = next.session.status
    var totalBefore = next.session.totalSec
    var aligned = Model.setView(next, next.ui.view, Date.now())
    root.state = aligned
    root.nowMs = Date.now()
    root.ready = true
    root.storageHealthy = true
    root.errorText = ""
    root.breakDismissed = false
    root.audioStarted = aligned.settings.autoStartAudio === true && root.isFocusSession(aligned) && aligned.settings.soundEnabled === true
    var changed = aligned.ui.view !== viewBefore || aligned.session.mode !== modeBefore
      || aligned.session.status !== statusBefore || aligned.session.totalSec !== totalBefore
    if (migrated || changed) root.persist(true)
    if (aligned.session.status === "running") Qt.callLater(root.syncDue)
    hosts.refreshStatus()
  }

  function failLoad(message) {
    root.ready = true
    root.storageHealthy = false
    root.errorText = Model.plain(message, 240)
    if (root.errorText.length === 0) root.errorText = strings.t("error.loadFailed")
  }

  function persist(immediate) {
    if (!root.ready || !root.storageHealthy || !root.alive) return
    if (immediate === true) {
      saveDebounce.stop()
      queueWrite()
    } else {
      saveDebounce.restart()
    }
  }

  function finishWriteCallbacks(ok) {
    if (!root.writeCallbacks || root.writeCallbacks.length === 0) return
    var callbacks = root.writeCallbacks
    root.writeCallbacks = []
    for (var i = 0; i < callbacks.length; i++) {
      try { callbacks[i](ok === true) } catch (error) {
        console.warn("OmaFocus: write callback failed: " + String(error).slice(0, 120))
      }
    }
  }

  function queueWrite() {
    if (!root.ready || !root.storageHealthy || !root.alive) return
    var line = JSON.stringify(root.state) + "\n"
    if (Model.utf8ByteLength(line) > 1048576) {
      root.saveError = strings.t("error.stateTooLarge")
      root.finishWriteCallbacks(false)
      return
    }
    root.pendingWrite = line
    if (stateWriter.running) {
      root.writeQueued = true
      return
    }
    root.writeError = ""
    stateWriter.running = true
  }

  function commit(next, immediate) {
    if (!next) return
    if (next.session.phase !== root.state.session.phase || next.session.mode !== root.state.session.mode) {
      root.breakDismissed = false
    }
    var wasAudioFocus = root.isFocusSession(root.state)
    root.state = next
    root.nowMs = Date.now()
    if (next.settings.autoStartAudio === true) {
      var nowAudioFocus = root.isFocusSession(next)
      if (!wasAudioFocus && nowAudioFocus && next.settings.soundEnabled) root.audioStarted = true
    }
    persist(immediate === true)
  }

  function refreshNow() {
    root.nowMs = Date.now()
  }

  function isFocusSession(st) {
    return !!st && st.session.phase === "focus"
      && (st.session.status === "running" || st.session.status === "paused")
  }

  function colorFromHex(hex) {
    var h = Model.normalizeHexColor(hex)
    if (!h) return Commons.Color.accent
    return Qt.rgba(parseInt(h.slice(1, 3), 16) / 255, parseInt(h.slice(3, 5), 16) / 255, parseInt(h.slice(5, 7), 16) / 255, 1)
  }

  function syncDue() {
    if (!root.ready) return
    var now = Date.now()
    root.nowMs = now
    if (!Model.isDue(root.state, now)) return
    var result = Model.syncDue(root.state, now)
    if (result.event) {
      var previousPhase = result.event.previousPhase
      var mode = result.event.mode
      var nextState = result.state
      var skipChime = false
      root.breakDismissed = false
      root.commit(nextState, true)
      if (mode === "pomodoro" && previousPhase === "focus") {
        skipChime = root.playCue("breakStart")
      } else if (mode === "pomodoro" && nextState.session.phase === "focus" && nextState.session.status === "running") {
        skipChime = root.playCue("pomodoroStart")
      }
      root.notifyComplete(previousPhase, mode, skipChime)
    }
  }

  Timer {
    id: ticker
    interval: 250
    repeat: true
    running: root.ready && root.running
    onTriggered: root.syncDue()
  }

  Timer {
    id: clockTicker
    interval: 1000
    repeat: true
    running: root.ready && !root.running
    onTriggered: root.nowMs = Date.now()
  }

  // ---- Actions -------------------------------------------------------------

  function toggle() {
    if (!root.ready) return
    var now = Date.now()
    var before = root.state
    if (before.session.mode === "study") {
      if (before.session.status === "idle") {
        savedNoticeTimer.stop()
        root.savedNotice = ""
        commit(Model.start(before, now), true)
        root.playCue("timerStart")
        return
      }
      root.finishStudy()
      return
    }
    var next = Model.toggle(before, now)
    commit(next, true)
    if (before.session.status === "idle" && next.session.status === "running" && next.session.phase === "focus") {
      root.playCue("pomodoroStart")
    }
  }

  function reset() {
    if (!root.ready || root.committed || root.commitmentArmed || root.state.session.mode !== "pomodoro") return
    commit(Model.reset(root.state, Date.now()), true)
  }

  function skip() {
    if (!root.ready || root.committed) return
    var before = root.state
    var next = Model.skip(before, Date.now())
    commit(next, true)
    if (before.session.mode === "pomodoro" && before.session.phase === "focus" && next.session.phase !== "focus") {
      root.playCue("breakStart")
    } else if (before.session.mode === "pomodoro" && before.session.phase !== "focus"
               && next.session.phase === "focus" && next.session.status === "running") {
      root.playCue("pomodoroStart")
    }
  }

  function finishStudy() {
    if (!root.ready) return
    var stamp = Date.now()
    var wasActive = root.state.session.status === "running" || root.state.session.status === "paused"
    var beforeSec = wasActive ? Math.min(Model.elapsedSeconds(root.state.session, stamp), root.state.session.totalSec > 0 ? root.state.session.totalSec : Model.MAX_SESSION_SECONDS) : 0
    var next = Model.finishStudy(root.state, stamp)
    commit(next, true)
    if (next.session.status === "idle" && wasActive) {
      if (beforeSec >= 1) {
        root.savedNotice = strings.t("timer.saved").arg(Model.formatDuration(beforeSec))
        savedNoticeTimer.restart()
      }
    }
  }

  function chooseMode(mode) {
    if (!root.ready) return
    savedNoticeTimer.stop()
    root.savedNotice = ""
    commit(Model.setMode(root.state, mode, Date.now()), true)
  }

  function choosePreset(preset) {
    if (!root.ready) return
    commit(Model.setPreset(root.state, preset, Date.now()), true)
  }

  function setTask(text) {
    if (!root.ready) return
    var next = Model.setTask(root.state, text, Date.now())
    if (next.session.task !== root.state.session.task) commit(next, false)
  }

  function toggleAutoStart() {
    if (!root.ready) return
    commit(Model.setAutoStart(root.state, !root.state.settings.autoStart, Date.now()), true)
  }

  function toggleCommitment() {
    if (!root.ready) return
    var now = Date.now()
    if (root.commitmentArmed) {
      if (root.committed || root.running || root.state.session.status === "paused") return
      commit(Model.setCommitment(root.state, false, now), true)
      return
    }
    var next = Model.setCommitment(root.state, true, now)
    if (!next.commitment.active) return
    commit(next, true)
  }

  function finishCommitment() {
    if (!root.ready || !root.state.commitment.active) return
    var stamp = Date.now()
    var wasActive = root.state.session.status === "running" || root.state.session.status === "paused"
    var beforeSec = wasActive
      ? Math.min(Model.elapsedSeconds(root.state.session, stamp),
        root.state.session.totalSec > 0 ? root.state.session.totalSec : Model.MAX_SESSION_SECONDS)
      : 0
    var before = root.state
    var next = Model.finishCommitment(before, stamp)
    commit(next, true)
    if (before.session.mode === "pomodoro" && before.session.phase === "focus" && next.session.phase !== "focus") {
      root.playCue("breakStart")
    }
    if (beforeSec >= 1) {
      root.savedNotice = strings.t("timer.saved").arg(Model.formatDuration(beforeSec))
      savedNoticeTimer.restart()
    }
    root.notifyCommitmentEnded()
  }

  function dismissBreakOverlay() {
    if (root.breakOverlayVisible) root.breakDismissed = true
  }

  function setDnd(value) { commit(Model.setDnd(root.state, value, Date.now()), true) }
  function setBreakOverlay(value) { commit(Model.setBreakOverlay(root.state, value, Date.now()), true) }
  function setNotify(value) { commit(Model.setNotify(root.state, value, Date.now()), true) }
  function setSoundEnabled(value) {
    var enabled = value === true
    root.audioStarted = enabled
    var next = Model.setSoundEnabled(root.state, enabled, Date.now())
    if (enabled && Number(next.settings.masterVolume) <= 0) next = Model.setMasterVolume(next, 60, Date.now())
    commit(next, true)
  }
  function setAutoStartAudio(value) {
    commit(Model.setAutoStartAudio(root.state, value, Date.now()), true)
  }
  function setCueSounds(value) {
    commit(Model.setCueSounds(root.state, value === true, Date.now()), true)
  }
  function setCueVolume(value) {
    commit(Model.setCueVolume(root.state, value, Date.now()), false)
  }
  function setMasterVolume(value) {
    commit(Model.setMasterVolume(root.state, value, Date.now()), false)
  }
  function setSoundVolume(id, value) {
    var key = String(id === undefined || id === null ? "" : id).toLowerCase()
    if (!/^[a-z0-9][a-z0-9_-]{0,31}$/.test(key)) return
    var known = Model.SOUND_IDS.indexOf(key) !== -1
    var streams = root.state.settings.customStreams || []
    for (var i = 0; !known && i < streams.length; i++) known = streams[i].id === key
    if (!known) return
    var next = root.state
    var vol = Number(value) || 0
    if (vol > 0) {
      root.audioStarted = true
      if (!next.settings.soundEnabled) next = Model.setSoundEnabled(next, true, Date.now())
      if (Number(next.settings.masterVolume) <= 0) next = Model.setMasterVolume(next, 60, Date.now())
    }
    next = Model.setSoundVolume(next, key, vol, Date.now())
    commit(next, false)
  }
  function toggleSound(id) {
    var vol = root.state.settings.sounds[id] || 0
    if (vol > 0 && root.audioActive) {
      root.setSoundVolume(id, 0)
    } else {
      root.setSoundVolume(id, vol > 0 ? vol : 60)
    }
  }
  function stopAllAudio() {
    root.setSoundEnabled(false)
  }

  function addCustomStream(url, name) {
    if (!root.ready) return false
    var next = Model.addCustomStream(root.state, url, name || "", Date.now())
    if (JSON.stringify(next) === JSON.stringify(root.state)) return false
    root.audioStarted = true
    commit(next, true)
    return true
  }
  function removeSound(id) {
    if (!root.ready) return
    var next = Model.removeSound(root.state, id, Date.now())
    if (JSON.stringify(next) === JSON.stringify(root.state)) return
    commit(next, true)
  }
  function restoreHiddenSounds() {
    if (!root.ready) return
    commit(Model.restoreHiddenSounds(root.state, Date.now()), true)
  }
  function handleAudioFailure(id) {
    if (!root.ready) return
    var key = String(id === undefined || id === null ? "" : id).toLowerCase()
    if (!/^[a-z0-9][a-z0-9_-]{0,31}$/.test(key)) return
    var volume = root.state.settings.sounds ? Number(root.state.settings.sounds[key] || 0) : 0
    if (!(volume > 0)) return
    commit(Model.setSoundVolume(root.state, key, 0, Date.now()), true)
  }
  function setAppearanceValue(key, value) {
    if (!root.ready) return
    var patch = {}
    patch[key] = value
    commit(Model.setAppearance(root.state, patch, Date.now()), false)
  }
  function resetAppearance() {
    if (!root.ready) return
    commit(Model.resetAppearance(root.state, Date.now()), true)
  }
  function showStatsMonth(year, month) {
    if (!root.ready) return
    var d = Model.logicalDate(root.state, Date.now())
    var offset = (d.getFullYear() * 12 + d.getMonth()) - (year * 12 + (month - 1))
    var next = Model.setMonthOffset(root.state, offset, Date.now())
    next = Model.setStatsTab(next, "month", Date.now())
    commit(next, true)
  }
  function setDailyGoal(seconds) { commit(Model.setDailyGoal(root.state, seconds, Date.now()), true) }
  function setDayResetMin(minutes) { commit(Model.setDayResetMin(root.state, minutes, Date.now()), true) }
  function setFullscreen(value) { commit(Model.setFullscreen(root.state, value, Date.now()), false) }
  function toggleFullscreen() { root.setFullscreen(!(root.state.ui.fullscreen === true)) }
  function addBlockedApp(appClass) { commit(Model.addBlockedApp(root.state, appClass, Date.now()), true) }
  function removeBlockedApp(appClass) { commit(Model.removeBlockedApp(root.state, appClass, Date.now()), true) }
  function addBlockedDomain(domain) { commit(Model.addBlockedDomain(root.state, domain, Date.now()), true) }
  function removeBlockedDomain(domain) { commit(Model.removeBlockedDomain(root.state, domain, Date.now()), true) }
  function setSiteBlock(value) {
    commit(Model.setSiteBlock(root.state, value, Date.now()), true)
    hosts.reconcile()
  }
  function setBlockedHidden(hidden) {
    if (!root.ready) return
    var next = Model.setBlockedHidden(root.state, hidden, Date.now())
    if (JSON.stringify(next) === JSON.stringify(root.state)) return
    commit(next, true)
  }
  function setView(view) {
    if (!root.ready) return
    var next = Model.setView(root.state, view, Date.now())
    if (JSON.stringify(next) === JSON.stringify(root.state)) return
    commit(next, next.session.mode !== root.state.session.mode || next.session.totalSec !== root.state.session.totalSec)
  }
  function setStatsTab(tab) {
    if (!root.ready) return
    commit(Model.setStatsTab(root.state, tab, Date.now()), false)
  }
  function setMonthOffset(offset) {
    if (!root.ready) return
    commit(Model.setMonthOffset(root.state, offset, Date.now()), false)
  }
  function shiftMonth(delta) { root.setMonthOffset(root.state.ui.monthOffset + delta) }

  function addTask(parentId, text) {
    if (!root.ready) return
    var trimmed = String(text || "").trim()
    if (trimmed === "") return
    var next = Model.addTask(root.state, parentId || null, trimmed, Date.now())
    if (JSON.stringify(next) !== JSON.stringify(root.state)) commit(next, true)
  }
  function addSubtask(parentId, text) { root.addTask(parentId, text) }
  function toggleTask(id) {
    if (!ready) return
    var before = Model.findTask(root.state.tasks, id)
    var next = Model.toggleTask(root.state, id, Date.now())
    commit(next, true)
    var after = Model.findTask(next.tasks, id)
    if (before && after && !before.node.done && after.node.done) root.playCue("taskDone")
  }
  function deleteTask(id) { if (ready) commit(Model.deleteTask(root.state, id, Date.now()), true) }
  function toggleCollapse(id) { if (ready) commit(Model.toggleCollapse(root.state, id, Date.now()), true) }
  function renameTask(id, text) {
    if (!ready) return
    var next = Model.renameTask(root.state, id, text, Date.now())
    if (JSON.stringify(next) !== JSON.stringify(root.state)) commit(next, true)
  }

  function addHabit(name) {
    if (!root.ready) return
    var trimmed = String(name || "").trim()
    if (trimmed === "") return
    var next = Model.addHabit(root.state, trimmed, Date.now())
    if (JSON.stringify(next) !== JSON.stringify(root.state)) commit(next, true)
  }
  function toggleHabit(id) { if (ready) commit(Model.toggleHabit(root.state, id, Date.now()), true) }
  function deleteHabit(id) { if (ready) commit(Model.deleteHabit(root.state, id, Date.now()), true) }
  function renameHabit(id, name) {
    if (!ready) return
    var next = Model.renameHabit(root.state, id, name, Date.now())
    if (JSON.stringify(next) !== JSON.stringify(root.state)) commit(next, true)
  }

  function setViewForOverlay(open, view) {
    if (open === true) root.syncDue()
  }

  function flushJournal() {
    if (journalStore) journalStore.flush()
  }

  // ---- Notifications -------------------------------------------------------

  function sendNotification(title, body) {
    if (!root.ready || !root.state.settings.notify) return
    var bin = root.omarchyRoot + "/bin/omarchy-notification-send"
    Quickshell.execDetached([bin, Model.plain(title, 120), Model.plain(body, 220)])
  }

  readonly property var cueFiles: ({
    timerStart: "focus-start.ogg",
    pomodoroStart: "pomodoro-start.ogg",
    taskDone: "task-done.ogg",
    breakStart: "break-start.ogg"
  })

  function playCue(name) {
    if (!root.ready || root.state.settings.cueSounds === false) return false
    var volume = Math.max(0, Math.min(100, Number(root.state.settings.cueVolume) || 0))
    if (!(volume > 0)) return false
    var file = root.cueFiles[name]
    if (!file) return false
    Quickshell.execDetached([root.soundPlayer, "--volume=" + (volume / 100).toFixed(2), root.cuesDir + "/" + file])
    return true
  }

  function playChime() {
    if (!root.ready || !root.state.settings.notify) return
    Quickshell.execDetached([root.soundPlayer, "--volume=0.8", "/usr/share/sounds/freedesktop/stereo/complete.oga"])
  }

  function notifyComplete(previousPhase, mode, skipChime) {
    var title = ""
    var body = ""
    if (mode === "study") {
      title = strings.t("notification.studyDone")
      body = strings.t("notification.studyBody")
    } else if (previousPhase === "focus") {
      title = strings.t("notification.focusDone")
      var nextPhase = root.state.session.phase
      body = strings.t("notification.focusBody").arg(nextPhase === "long" ? strings.t("phase.long") : strings.t("phase.short"))
    } else {
      title = strings.t("notification.breakDone")
      body = strings.t("notification.breakBody")
    }
    sendNotification(title, body)
    if (skipChime !== true) playChime()
  }

  function notifyStudyFinished() {
    sendNotification(strings.t("notification.studyDone"), strings.t("notification.studyBody"))
    playChime()
  }

  function noteDndBefore(value) {
    if (!root.ready || !root.committed) return
    var next = Model.setCommitmentPreDnd(root.state, value, Date.now())
    if (JSON.stringify(next) !== JSON.stringify(root.state)) commit(next, true)
  }

  function noteDndHold(before, callback) {
    if (!root.ready) {
      if (typeof callback === "function") callback(false)
      return
    }
    var next = Model.setDndHold(root.state, true, before === true, Date.now())
    if (!next.dndHold.active) {
      if (typeof callback === "function") callback(false)
      return
    }
    if (typeof callback === "function") root.writeCallbacks.push(callback)
    commit(next, true)
    if (!stateWriter.running) root.finishWriteCallbacks(false)
  }

  function clearDndHold() {
    if (!root.ready) return
    if (!root.state.dndHold || root.state.dndHold.active !== true) return
    commit(Model.setDndHold(root.state, false, false, Date.now()), true)
  }

  function refreshHosts() {
    hosts.refreshStatus()
  }

  function notifyCommitmentEnded() {
    sendNotification(strings.t("notification.commitmentEnded"), strings.t("notification.commitmentEndedBody"))
  }

  // ---- Controllers ---------------------------------------------------------

  NotifyController {
    id: notify
    service: root
  }

  LockController {
    id: lock
    service: root
  }

  BlockController {
    id: blocker
    service: root
  }

  HostsBlock {
    id: hosts
    service: root
    installedHelperPath: root.hostsInstalledPath
  }

  AudioController {
    id: audio
    service: root
    helperPath: root.audioHelperPath
    soundsDir: root.soundsDir
  }

  JournalController {
    id: journalStore
    service: root
    helperPath: root.journalHelperPath
    model: Model.JOURNAL_MODEL
  }

  Component.onCompleted: {
    root.alive = true
    root.loadState()
  }

  Component.onDestruction: {
    root.alive = false
    if (stateWriter.running) stateWriter.signal(15)
  }
}
