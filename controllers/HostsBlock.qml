import QtQuick
import Quickshell
import Quickshell.Io

// Optional /etc/hosts site blocking through the root-owned helper. The helper
// is installed once in a visible terminal; this controller only ever calls the
// fixed root-owned path through timeout-wrapped pkexec with argv arrays.
Item {
  id: root

  property var service: null
  property string installedHelperPath: "/usr/local/bin/omafocus-hosts"

  property bool installed: false
  property bool busy: false
  property bool checkedInstalled: false
  property bool checkedMarker: false
  property bool markerPresent: false
  property bool applied: false
  property string appliedKey: ""
  property string failedKey: ""
  property string lastError: ""
  property string statusText: ""
  property string currentKey: ""
  property bool currentWant: false
  property int retrySteps: 0

  readonly property string marker: "# >>> thepathless.omafocus >>>"
  readonly property var helperEnv: ({ "HOME": Quickshell.env("HOME") || "" })

  function cleanError(text) {
    return String(text || "").replace(/[\u0000-\u001f\u007f]/g, " ").replace(/\s+/g, " ").trim().slice(0, 220)
  }

  function wantDesired() {
    if (!root.service || !root.service.ready) return false
    var st = root.service.state
    return st.settings.siteBlock === true && root.service.isFocusBlocking === true
      && Array.isArray(st.settings.blockedDomains) && st.settings.blockedDomains.length > 0
  }

  function reconcile(force) {
    if (!root.service || !root.service.ready) return
    if (root.busy) return
    if (!root.checkedInstalled || !root.checkedMarker) return
    var want = root.wantDesired()
    var domains = want ? root.service.state.settings.blockedDomains.slice().sort() : []
    var key = want ? ("set:" + domains.join(",")) : "clear"
    root.currentWant = want
    root.currentKey = key
    if (root.failedKey && root.failedKey !== key) {
      root.failedKey = ""
      root.retrySteps = 0
      retryTimer.stop()
    }
    if (!force && root.failedKey === key) return
    if (want) {
      if (!root.installed) {
        root.statusText = "setup-needed"
        return
      }
      if (root.applied && root.appliedKey === key) return
      root.runHelper(["--set"].concat(domains), key, true)
    } else {
      if (!(root.applied || root.markerPresent)) return
      if (!root.installed) {
        root.lastError = "helper-missing"
        return
      }
      root.runHelper(["--clear"], key, false)
    }
  }

  function runHelper(args, key, isSet) {
    if (root.busy) return
    root.busy = true
    root.lastError = ""
    helperProc.command = ["/usr/bin/timeout", "120", "/usr/bin/pkexec", root.installedHelperPath].concat(args)
    helperProc.exitKey = key
    helperProc.exitIsSet = isSet
    helperProc.running = true
  }

  Process {
    id: testProc
    command: ["/usr/bin/test", "-x", root.installedHelperPath]
    clearEnvironment: true
    environment: root.helperEnv
    onExited: function(code) {
      root.installed = code === 0
      root.checkedInstalled = true
      root.afterCheck()
    }
  }

  Process {
    id: grepProc
    command: ["/usr/bin/grep", "-F", "-c", "--", root.marker, "/etc/hosts"]
    clearEnvironment: true
    environment: root.helperEnv
    property int count: -1
    stdout: SplitParser {
      onRead: function(line) {
        var n = parseInt(String(line || "0").trim(), 10)
        grepProc.count = isFinite(n) ? n : -1
      }
    }
    stderr: SplitParser {
      onRead: function(line) { /* ignore bounded error */ }
    }
    onExited: function(code) {
      root.markerPresent = code === 0
      root.checkedMarker = true
      root.afterCheck()
    }
  }

  Process {
    id: helperProc
    property string exitKey: ""
    property bool exitIsSet: false
    command: ["/usr/bin/timeout", "120", "/usr/bin/pkexec", root.installedHelperPath]
    clearEnvironment: true
    environment: root.helperEnv
    property string errLine: ""
    stdout: SplitParser {
      onRead: function(line) { /* ignore bounded success text */ }
    }
    stderr: SplitParser {
      onRead: function(line) {
        if (helperProc.errLine.length < 300) helperProc.errLine += String(line).slice(0, 160)
      }
    }
    onExited: function(code) {
      root.busy = false
      if (code === 0) {
        root.applied = helperProc.exitIsSet
        root.markerPresent = helperProc.exitIsSet
        root.appliedKey = helperProc.exitIsSet ? helperProc.exitKey : ""
        root.failedKey = ""
        root.retrySteps = 0
        retryTimer.stop()
        root.lastError = ""
        root.statusText = root.installed ? "ready" : "setup-needed"
      } else {
        root.lastError = helperProc.errLine.length > 0 ? root.cleanError(helperProc.errLine) : "helper-failed"
        root.failedKey = helperProc.exitKey
        root.statusText = "error"
        root.scheduleRetry()
      }
      helperProc.errLine = ""
      root.reconcile(false)
    }
  }

  function afterCheck() {
    if (!root.checkedInstalled || !root.checkedMarker) return
    if (!root.installed) root.statusText = "setup-needed"
    else if (root.lastError.length === 0) root.statusText = "ready"
    root.reconcile(true)
  }

  function scheduleRetry() {
    root.retrySteps = Math.min(4, root.retrySteps + 1)
    retryTimer.interval = Math.min(60000, 5000 * Math.pow(2, root.retrySteps - 1))
    retryTimer.restart()
  }

  Timer {
    id: retryTimer
    interval: 5000
    repeat: false
    onTriggered: {
      if (root.busy) {
        retryTimer.restart()
        return
      }
      root.failedKey = ""
      root.reconcile(false)
    }
  }

  function refreshStatus() {
    if (testProc.running || grepProc.running) return
    root.checkedInstalled = false
    root.checkedMarker = false
    root.failedKey = ""
    root.retrySteps = 0
    retryTimer.stop()
    root.lastError = ""
    testProc.running = true
    grepProc.running = true
  }

  Connections {
    target: root.service
    function onStateChanged() { root.reconcile(false) }
    function onReadyChanged() { root.reconcile(false) }
    function onIsFocusBlockingChanged() { root.reconcile(false) }
  }

  Component.onCompleted: refreshStatus()
}
