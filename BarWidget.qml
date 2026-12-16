import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

// Bar entry point. The focus room itself lives in FocusOverlay.qml; this
// widget is the always-visible timer and the way back into the room.
BarWidget {
  id: root
  moduleName: "thepathless.omafocus"

  property var strings: Commons.Translations { directory: Qt.resolvedUrl("i18n") }
  readonly property string statePath: Quickshell.env("HOME") + "/.config/omarchy/omafocus.json"
  property var session: Model.defaultState(Date.now())
  property double nowMs: Date.now()

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  readonly property bool running: session.status === "running"
  readonly property bool active: running || session.status === "paused"
  readonly property int remainingSec: Model.remainingSeconds(session, nowMs)
  readonly property string timeText: Model.formatTime(remainingSec)
  readonly property string phaseIcon: session.phase === "short" ? "\u{F0176}"
    : (session.phase === "long" ? "\u{F032A}" : "\u{F051F}")
  readonly property string idleIcon: "\u{F051B}"
  readonly property string barText: root.vertical ? "" : (root.active ? (root.phaseIcon + " " + root.timeText) : root.idleIcon)
  readonly property string phaseLabel: session.phase === "short" ? strings.t("phase.short")
    : (session.phase === "long" ? strings.t("phase.long") : strings.t("phase.focus"))
  readonly property string tooltip: root.active
    ? (root.phaseLabel + " - " + root.timeText + "\n" + strings.t("bar.activeTooltip"))
    : strings.t("bar.idleTooltip")

  function loadState(raw) {
    var parsed = null
    if (raw && String(raw).trim() !== "") {
      try { parsed = JSON.parse(String(raw)) } catch (e) { parsed = null }
    }
    root.nowMs = Date.now()
    root.session = Model.normalizeState(parsed, root.nowMs)
  }

  function openFocus() {
    if (root.bar && root.bar.shell && typeof root.bar.shell.toggle === "function") {
      root.bar.shell.toggle(root.moduleName, JSON.stringify(root.settings || {}))
    }
  }

  FileView {
    id: stateFile
    path: root.statePath
    watchChanges: true
    atomicWrites: true
    printErrors: false
    onLoaded: root.loadState(text())
    onLoadFailed: root.loadState("")
    onFileChanged: reload()
  }

  Timer {
    id: tick
    interval: 1000
    repeat: true
    running: root.running
    onTriggered: root.nowMs = Date.now()
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.barText
    labelVisible: !root.vertical
    hasVisualContent: true
    tooltipText: root.tooltip
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.LeftButton || mouseButton === Qt.RightButton) root.openFocus()
    }
  }
}
