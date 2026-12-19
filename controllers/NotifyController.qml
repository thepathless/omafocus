import QtQuick
import Quickshell
import Quickshell.Io

// Restores the notification DND state when focus ends. The hold marker is
// persisted before DND is changed so a shell crash/restart can still restore
// the user's own preference. Failures retry with bounded backoff.
Item {
  id: root

  property var service: null
  property bool dndApplied: false
  property bool dndBefore: false
  property int currentDnd: -1 // -1 unknown, 0 off, 1 on
  property bool busy: false
  property string action: "" // "query" | "setOn" | "restore"
  property string failedKey: ""
  property bool lastWant: false
  property int retrySteps: 0

  readonly property string shellCmd: service && service.omarchyRoot ? service.omarchyRoot + "/bin/omarchy-shell" : "/usr/share/omarchy/bin/omarchy-shell"
  readonly property var helperEnv: ({
    "HOME": Quickshell.env("HOME") || "",
    "OMARCHY_PATH": service && service.omarchyRoot ? service.omarchyRoot : (Quickshell.env("OMARCHY_PATH") || "/usr/share/omarchy"),
    "XDG_RUNTIME_DIR": Quickshell.env("XDG_RUNTIME_DIR") || "",
    "WAYLAND_DISPLAY": Quickshell.env("WAYLAND_DISPLAY") || "",
    "DBUS_SESSION_BUS_ADDRESS": Quickshell.env("DBUS_SESSION_BUS_ADDRESS") || "",
    "PATH": "/usr/local/bin:/usr/bin:/bin"
  })

  function holdActive() {
    return !!(service && service.state && service.state.dndHold && service.state.dndHold.active === true)
  }

  function holdBefore() {
    return !!(service && service.state && service.state.dndHold && service.state.dndHold.before === true)
  }

  function wantDnd() {
    if (!service || !service.ready) return false
    return service.state.settings.dnd === true && service.isFocusActive === true
  }

  function scheduleRetry() {
    root.retrySteps = Math.min(4, root.retrySteps + 1)
    retryTimer.interval = Math.min(60000, 5000 * Math.pow(2, root.retrySteps - 1))
    retryTimer.restart()
  }

  Process {
    id: queryProc
    command: [root.shellCmd, "notifications", "isDnd"]
    clearEnvironment: true
    environment: root.helperEnv
    stdout: SplitParser {
      onRead: function(line) {
        var v = String(line || "").trim().toLowerCase()
        if (v === "on") root.currentDnd = 1
        else if (v === "off") root.currentDnd = 0
      }
    }
    stderr: SplitParser {
      onRead: function(line) { /* bounded no-op */ }
    }
    onExited: function(code) {
      root.action = ""
      if (code !== 0 || root.currentDnd < 0) {
        root.busy = false
        root.failedKey = "on"
        root.scheduleRetry()
        return
      }
      root.afterQuery()
    }
  }

  Process {
    id: setProc
    command: [root.shellCmd, "notifications", "setDnd", "off"]
    clearEnvironment: true
    environment: root.helperEnv
    stdout: SplitParser {
      onRead: function(line) { /* ignore */ }
    }
    stderr: SplitParser {
      onRead: function(line) { /* bounded no-op */ }
    }
    onExited: function(code) {
      var wasAction = root.action
      root.busy = false
      root.action = ""
      if (code === 0) {
        root.failedKey = ""
        root.retrySteps = 0
        retryTimer.stop()
        if (wasAction === "setOn") {
          root.dndApplied = true
        } else if (wasAction === "restore") {
          root.dndApplied = false
          if (root.service && root.service.clearDndHold) root.service.clearDndHold()
        }
      } else {
        root.failedKey = wasAction === "setOn" ? "on" : "off"
        root.scheduleRetry()
      }
      root.reconcile()
    }
  }

  function reconcile() {
    if (!service || !service.ready) return
    if (root.busy) return
    var want = root.wantDnd()
    if (want !== root.lastWant) {
      root.lastWant = want
      root.failedKey = ""
      root.retrySteps = 0
      retryTimer.stop()
    }
    if (want) {
      if (root.dndApplied) return
      if (root.failedKey === "on") return
      if (root.holdActive()) {
        root.dndBefore = root.holdBefore()
        root.applyDnd(true, "setOn")
        return
      }
      root.busy = true
      root.action = "query"
      root.currentDnd = -1
      queryProc.running = true
    } else {
      if (!root.dndApplied && !root.holdActive()) {
        root.failedKey = ""
        return
      }
      if (root.failedKey === "off") return
      if (!root.dndApplied) root.dndBefore = root.holdBefore()
      root.applyDnd(root.dndBefore, "restore")
    }
  }

  function afterQuery() {
    if (!root.wantDnd()) {
      root.busy = false
      root.reconcile()
      return
    }
    root.dndBefore = root.currentDnd === 1
    if (!root.service || typeof root.service.noteDndHold !== "function") {
      root.busy = false
      root.failedKey = "on"
      root.scheduleRetry()
      root.reconcile()
      return
    }
    root.action = "hold"
    root.service.noteDndHold(root.dndBefore, function(persisted) {
      if (root.action !== "hold") return
      if (!persisted) {
        root.action = ""
        root.busy = false
        root.failedKey = "on"
        root.scheduleRetry()
        root.reconcile()
        return
      }
      if (!root.wantDnd()) {
        root.action = ""
        root.busy = false
        root.reconcile()
        return
      }
      root.action = "setOn"
      setProc.command = [root.shellCmd, "notifications", "setDnd", "on"]
      setProc.running = true
    })
  }

  function applyDnd(on, actionName) {
    root.busy = true
    root.action = actionName
    setProc.command = [root.shellCmd, "notifications", "setDnd", on ? "on" : "off"]
    setProc.running = true
  }

  function cleanup() {
    if (!service) return
    if (root.dndApplied) {
      Quickshell.execDetached([root.shellCmd, "notifications", "setDnd", root.dndBefore ? "on" : "off"])
    } else if (root.holdActive()) {
      Quickshell.execDetached([root.shellCmd, "notifications", "setDnd", root.holdBefore() ? "on" : "off"])
    }
    root.dndApplied = false
  }

  Timer {
    id: retryTimer
    interval: 5000
    repeat: false
    onTriggered: {
      if (!root.aliveBusy()) {
        root.failedKey = ""
        root.reconcile()
      }
    }
  }

  function aliveBusy() { return root.busy }

  Connections {
    target: root.service
    function onStateChanged() { root.reconcile() }
    function onReadyChanged() { root.reconcile() }
    function onIsFocusActiveChanged() { root.reconcile() }
  }

  Component.onCompleted: {
    if (root.service && root.service.ready) root.reconcile()
  }

  Component.onDestruction: root.cleanup()
}
