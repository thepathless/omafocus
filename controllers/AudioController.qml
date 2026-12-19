import QtQuick
import Quickshell
import Quickshell.Io

// Supervises the long-lived mpv audio helper. The helper keeps mpv children out
// of the shell process and cleans them up when its stdin closes (shell crash).
Item {
  id: root

  property var service: null
  property string helperPath: ""
  property string soundsDir: ""
  property bool started: false
  property bool alive: true
  property bool restartPending: false
  property string lastError: ""
  property string lastSent: ""
  property var spectrum: []
  property bool reconcilePending: false
  property int restartDelay: 1000
  readonly property int maxRestartDelay: 30000

  readonly property var helperEnv: ({
    "HOME": Quickshell.env("HOME") || "",
    "XDG_RUNTIME_DIR": Quickshell.env("XDG_RUNTIME_DIR") || "",
    "PATH": "/usr/local/bin:/usr/bin:/bin"
  })

  function cleanError(text) {
    return String(text || "").replace(/[\u0000-\u001f\u007f]/g, " ").replace(/\s+/g, " ").trim().slice(0, 200)
  }

  property bool suppressErrorClear: false
  function activeSounds() {
    if (!service || !service.ready) return {}
    var st = service.state
    if (!service.audioActive) return {}
    var masterNow = Math.round(Number(st.settings.masterVolume) || 0)
    if (masterNow <= 0) return {}
    var out = {}
    var source = st.settings.sounds || {}
    var keys = Object.keys(source)
    for (var i = 0; i < keys.length && i < 64; i++) {
      var id = String(keys[i]).toLowerCase()
      var vol = Number(source[keys[i]])
      if (!isFinite(vol) || vol <= 0) continue
      out[id] = Math.max(1, Math.min(100, Math.round(vol)))
    }
    return out
  }

  function activeStreams(active) {
    var out = {}
    if (!service || !service.state) return out
    var defs = service.state.settings.customStreams || []
    for (var i = 0; i < defs.length && i < 8; i++) {
      var item = defs[i]
      if (!item || !item.id || active[item.id] === undefined) continue
      if (typeof item.url === "string" && item.url.length > 0) out[item.id] = item.url
    }
    return out
  }

  function syncLine() {
    var sounds = activeSounds()
    if (Object.keys(sounds).length === 0) return "{\"master\":0,\"muted\":true,\"sounds\":{}}\n"
    var master = service && service.state ? service.state.settings.masterVolume : 60
    master = Math.max(0, Math.min(100, Math.round(Number(master) || 0)))
    if (master <= 0) return "{\"master\":0,\"muted\":true,\"sounds\":{}}\n"
    var streams = activeStreams(sounds)
    var payload = { "master": master, "muted": false, "sounds": sounds }
    if (Object.keys(streams).length > 0) payload.streams = streams
    return JSON.stringify(payload) + "\n"
  }

  function flush() {
    if (!root.started || !root.alive) return
    var line = root.syncLine()
    if (line.length > 8192) line = "{\"master\":0,\"muted\":true,\"sounds\":{}}\n"
    if (line === root.lastSent) return
    root.lastSent = line
    if (!root.suppressErrorClear) root.lastError = ""
    root.suppressErrorClear = false
    player.write(line)
  }

  function handleErrorLine(line) {
    var text = String(line || "")
    if (root.lastError.length < 300) root.lastError = root.cleanError(text)
    var match = /(?:sound|stream) ([a-z0-9][a-z0-9_-]{0,31}) stopped/.exec(text)
    if (!match || !root.service || typeof root.service.handleAudioFailure !== "function") return
    var id = match[1]
    var volume = root.service.state && root.service.state.settings && root.service.state.settings.sounds
      ? Number(root.service.state.settings.sounds[id] || 0) : 0
    if (!(volume > 0)) return
    root.suppressErrorClear = true
    root.service.handleAudioFailure(id)
  }

  function hasActiveSounds() {
    return Object.keys(root.activeSounds()).length > 0
  }

  function reconcile() {
    if (!root.service || !root.service.ready) return
    if (!root.hasActiveSounds()) {
      if (root.started) root.flush()
      return
    }
    if (!root.started) {
      if (!player.running && !root.restartPending) player.running = true
      return
    }
    if (!flushDebounce.running) flushDebounce.start()
  }

  function handleSpectrumLine(line) {
    var text = String(line || "")
    if (text.length === 0 || text.length > 2048) return
    var parsed = null
    try {
      parsed = JSON.parse(text)
    } catch (error) {
      return
    }
    if (!parsed || !Array.isArray(parsed.spectrum)) return
    var out = []
    for (var i = 0; i < 24 && i < parsed.spectrum.length; i++) {
      var value = Number(parsed.spectrum[i])
      out.push(isFinite(value) ? Math.max(0, Math.min(100, value)) : 0)
    }
    if (out.length > 0) root.spectrum = out
  }

  Process {
    id: player
    command: ["/usr/bin/python3", "-I", "-S", root.helperPath, root.soundsDir, "--spectrum"]
    stdinEnabled: true
    clearEnvironment: true
    environment: root.helperEnv
    stdout: SplitParser {
      onRead: function(line) { root.handleSpectrumLine(line) }
    }
    stderr: SplitParser {
      onRead: function(line) { root.handleErrorLine(line) }
    }
    onStarted: function() {
      root.started = true
      root.lastSent = ""
      root.lastError = ""
      root.spectrum = []
      stableTimer.restart()
      root.flush()
    }
    onExited: function(code) {
      root.started = false
      root.lastSent = ""
      root.spectrum = []
      stableTimer.stop()
      if (root.alive && root.service && root.service.ready && root.hasActiveSounds() && !root.restartPending) {
        root.restartPending = true
        restartTimer.interval = root.restartDelay
        root.restartDelay = Math.min(root.maxRestartDelay, root.restartDelay * 2)
        restartTimer.restart()
      }
    }
  }

  Timer {
    id: flushDebounce
    interval: 60
    repeat: false
    onTriggered: root.flush()
  }

  Timer {
    id: restartTimer
    interval: 1000
    repeat: false
    onTriggered: {
      root.restartPending = false
      if (root.alive && root.service && root.service.ready && root.hasActiveSounds() && !player.running) player.running = true
    }
  }

  Timer {
    id: stableTimer
    interval: 10000
    repeat: false
    onTriggered: root.restartDelay = 1000
  }

  Connections {
    target: root.service
    function onStateChanged() { root.reconcile() }
    function onReadyChanged() { root.reconcile() }
    function onAudioStartedChanged() { root.reconcile() }
    function onAudioActiveChanged() { root.reconcile() }
  }

  Component.onCompleted: {
    if (root.service && root.service.ready) root.reconcile()
  }

  Component.onDestruction: {
    root.alive = false
    if (player.running) player.running = false
  }
}
