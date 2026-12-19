import QtQuick
import Quickshell
import Quickshell.Hyprland
import "../Model.js" as Model

// App blocking through Hyprland toplevels. No root, no process killing:
// configured app classes are closed on launch and existing windows are tucked
// into special:minimized and restored after focus. During commitment every new
// window is closed.
Item {
  id: root

  property var service: null
  property var hiddenWindows: ({}) // address -> original workspace name/id
  property var closing: ({}) // address -> timestamp
  property var runningAppClasses: []
  property bool wasBlocking: false
  property bool hydrated: false
  property bool syncingHidden: false
  property int hiddenCount: 0
  property int revision: 0

  function norm(value) {
    return String(value === undefined || value === null ? "" : value).trim().toLowerCase()
  }

  function normalizeHex(addr) {
    var s = String(addr || "").trim().toLowerCase()
    if (!s) return ""
    if (s.indexOf("0x") !== 0) s = "0x" + s
    return /^0x[0-9a-f]{1,32}$/.test(s) ? s : ""
  }

  function parseOpenWindow(data) {
    var parsed = Model.parseOpenWindowEvent(data)
    if (!parsed) return null
    return {
      address: normalizeHex(parsed.address),
      workspaceName: parsed.workspaceName,
      appClass: parsed.appClass
    }
  }

  function workspaceTarget(ws, wsId) {
    var name = ws && ws.name !== undefined && ws.name !== null ? String(ws.name).trim() : ""
    if (Model.WORKSPACE_RE.test(name)) return name
    var id = Math.floor(Number(wsId))
    if (isFinite(id) && id >= 1) return String(id)
    return "1"
  }

  function extractToplevel(t) {
    if (!t) return null
    var ipc = t.lastIpcObject || ({})
    var wl = t.wayland || null
    var appId = String((wl && wl.appId) ? wl.appId : (ipc.class || ipc.initialClass || "")).trim().slice(0, 120)
    if (!appId) return null
    var address = normalizeHex(t.address || ipc.address)
    if (!address) return null
    var ws = t.workspace || ipc.workspace || null
    var wsId = ws && ws.id !== undefined ? Number(ws.id) : -1
    if (!isFinite(wsId)) wsId = -1
    return {
      address: address,
      appId: appId,
      workspace: workspaceTarget(ws, wsId)
    }
  }

  function hydrateHidden() {
    if (root.hydrated) return
    if (!root.service || !root.service.ready) return
    root.hydrated = true
    var persisted = root.service.state && root.service.state.blockedHidden ? root.service.state.blockedHidden : ({})
    var keys = Object.keys(persisted)
    if (keys.length > 0) {
      var restored = {}
      for (var i = 0; i < keys.length; i++) {
        var a = normalizeHex(keys[i])
        var ws = String(persisted[keys[i]] || "")
        if (a && Model.WORKSPACE_RE.test(ws)) restored[a] = ws
      }
      root.hiddenWindows = restored
      root.hiddenCount = Object.keys(restored).length
    }
  }

  function persistHidden() {
    if (!root.service || typeof root.service.setBlockedHidden !== "function") return
    root.syncingHidden = true
    try {
      root.service.setBlockedHidden(root.hiddenWindows)
    } finally {
      root.syncingHidden = false
    }
  }

  function refreshRunningApps() {
    var vals = Hyprland.toplevels ? Hyprland.toplevels.values : []
    var seen = {}
    var out = []
    for (var i = 0; i < vals.length && out.length < 100; i++) {
      var info = extractToplevel(vals[i])
      if (!info) continue
      var key = norm(info.appId)
      if (!key || seen[key]) continue
      seen[key] = true
      out.push(info.appId)
    }
    out.sort(function (a, b) { return a.toLowerCase() < b.toLowerCase() ? -1 : 1 })
    root.runningAppClasses = out
    root.revision++
  }

  function isBlockedClass(cls, committed) {
    if (!root.service || !root.service.ready) return false
    if (committed) return true
    return Model.matchesBlockedApp(root.service.state.settings.blockedApps || [], cls)
  }

  function dispatchClose(addr) {
    var a = normalizeHex(addr)
    if (!a) return
    Hyprland.dispatch("hl.dsp.window.close({ window = \"address:" + a + "\" })")
  }

  function dispatchMove(addr, workspace) {
    var a = normalizeHex(addr)
    if (!a) return
    var ws = String(workspace).replace(/[^A-Za-z0-9:_-]/g, "")
    if (!ws) return
    Hyprland.dispatch("hl.dsp.window.move({ workspace = \"" + ws + "\", follow = false, window = \"address:" + a + "\" })")
  }

  function hideWindow(addr, workspace, alreadyClosing) {
    var a = normalizeHex(addr)
    if (!a) return
    if (root.hiddenWindows[a] !== undefined) return
    var ws = String(workspace === undefined || workspace === null ? "" : workspace).trim()
    if (!Model.WORKSPACE_RE.test(ws)) ws = "1"
    var nextHidden = Object.assign({}, root.hiddenWindows)
    nextHidden[a] = ws
    root.hiddenWindows = nextHidden
    root.hiddenCount = Object.keys(nextHidden).length
    root.persistHidden()
    dispatchMove(a, "special:minimized")
  }

  function hideExistingBlocked() {
    if (!root.service || !root.service.ready) return
    var blocked = root.service.state.settings.blockedApps || []
    if (blocked.length === 0) return
    var vals = Hyprland.toplevels ? Hyprland.toplevels.values : []
    for (var i = 0; i < vals.length; i++) {
      var info = extractToplevel(vals[i])
      if (!info) continue
      if (!isBlockedClass(info.appId, false)) continue
      if (root.hiddenWindows[info.address] !== undefined) continue
      hideWindow(info.address, info.workspace, false)
    }
  }

  function reconcileHiddenWindows() {
    var addrs = Object.keys(root.hiddenWindows)
    if (addrs.length === 0) return
    var vals = Hyprland.toplevels ? Hyprland.toplevels.values : []
    var present = {}
    for (var i = 0; i < vals.length; i++) {
      var info = extractToplevel(vals[i])
      if (info) present[info.address] = info
    }
    var next = Object.assign({}, root.hiddenWindows)
    var changed = false
    var committed = root.service && root.service.committed === true
    for (var j = 0; j < addrs.length; j++) {
      var a = addrs[j]
      var current = present[a]
      if (!current) continue
      if (!root.isBlockedClass(current.appId, committed)) {
        dispatchMove(a, root.hiddenWindows[a])
        delete next[a]
        changed = true
      }
    }
    if (changed) {
      root.hiddenWindows = next
      root.hiddenCount = Object.keys(next).length
      root.persistHidden()
    }
  }

  function restoreHidden() {
    var addrs = Object.keys(root.hiddenWindows)
    if (addrs.length === 0) {
      if (root.hiddenCount !== 0) root.hiddenCount = 0
      return
    }
    for (var i = 0; i < addrs.length; i++) {
      var addr = normalizeHex(addrs[i])
      var ws = String(root.hiddenWindows[addrs[i]] === undefined || root.hiddenWindows[addrs[i]] === null ? "" : root.hiddenWindows[addrs[i]])
      if (!addr || !Model.WORKSPACE_RE.test(ws)) continue
      dispatchMove(addr, ws)
    }
    root.hiddenWindows = ({})
    root.hiddenCount = 0
    root.persistHidden()
  }

  function hideStillClosing() {
    var addrs = Object.keys(root.closing)
    if (addrs.length === 0) return
    var vals = Hyprland.toplevels ? Hyprland.toplevels.values : []
    var present = {}
    for (var i = 0; i < vals.length; i++) {
      var info = extractToplevel(vals[i])
      if (info) present[info.address] = info
    }
    var remaining = {}
    var retry = false
    var now = Date.now()
    for (var j = 0; j < addrs.length; j++) {
      var addr = addrs[j]
      if (present[addr]) {
        if (root.isBlockedClass(present[addr].appId, root.service.committed)) {
          hideWindow(addr, present[addr].workspace, true)
        }
      } else if (now - Number(root.closing[addr] || 0) < 5000) {
        remaining[addr] = root.closing[addr]
        retry = true
      }
    }
    root.closing = remaining
    if (retry) closeFallback.restart()
  }

  function onOpenWindow(data) {
    if (!root.service || !root.service.isFocusBlocking) return
    var parsed = parseOpenWindow(data)
    if (!parsed) return
    var committed = root.service.committed === true
    if (!isBlockedClass(parsed.appClass, committed)) return
    if (root.closing[parsed.address]) return
    var nextClosing = Object.assign({}, root.closing)
    nextClosing[parsed.address] = Date.now()
    root.closing = nextClosing
    dispatchClose(parsed.address)
    closeFallback.restart()
    refreshLater.restart()
  }

  function reconcile() {
    if (!root.service || !root.service.ready) return
    root.hydrateHidden()
    refreshRunningApps()
    var blocking = root.service.isFocusBlocking === true
    if (!blocking) {
      if (root.wasBlocking || root.hiddenCount > 0) {
        root.restoreHidden()
        root.closing = ({})
      }
      root.wasBlocking = false
      return
    }
    if (!root.wasBlocking) root.wasBlocking = true
    root.reconcileHiddenWindows()
    hideExistingBlocked()
  }

  Timer {
    id: refreshLater
    interval: 120
    repeat: false
    onTriggered: {
      Hyprland.refreshToplevels()
      refreshSettle.restart()
    }
  }

  Timer {
    id: refreshSettle
    interval: 220
    repeat: false
    onTriggered: {
      root.refreshRunningApps()
      root.reconcile()
    }
  }

  Timer {
    id: closeFallback
    interval: 1800
    repeat: false
    onTriggered: {
      Hyprland.refreshToplevels()
      closeSettle.restart()
    }
  }

  Timer {
    id: closeSettle
    interval: 220
    repeat: false
    onTriggered: root.hideStillClosing()
  }

  Connections {
    target: Hyprland
    function onRawEvent(event) {
      var name = event ? String(event.name || "") : ""
      if (name === "openwindow") {
        root.onOpenWindow(event.data)
        refreshLater.restart()
      } else if (name === "closewindow" || name === "window.close" || name === "window.active"
                 || name === "workspace" || name === "workspacev2" || name === "focusedmon") {
        refreshLater.restart()
      }
    }
  }

  Connections {
    target: root.service
    function onStateChanged() {
      if (root.syncingHidden) return
      root.reconcile()
      if (root.service.isFocusBlocking || root.hiddenCount > 0) refreshLater.restart()
    }
    function onReadyChanged() { root.reconcile() }
    function onIsFocusBlockingChanged() { root.reconcile() }
  }

  Component.onCompleted: refreshRunningApps()

  Component.onDestruction: {
    if (root.hiddenCount > 0) root.restoreHidden()
  }
}
