import QtQuick
import Quickshell
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

// Compact bar status for the focus workspace. The service plugin owns state;
// clicking opens FocusOverlay through the normal Omarchy shell IPC bridge.
BarWidget {
  id: root

  moduleName: "thepathless.omafocus"
  property var service: null
  property var strings: Commons.Translations { directory: Qt.resolvedUrl("i18n") }
  property double fallbackNowMs: Date.now()
  readonly property var state: service && service.state ? service.state : Model.defaultState(fallbackNowMs)
  readonly property var session: state.session
  readonly property bool running: session.status === "running"
  readonly property bool paused: session.status === "paused"
  readonly property bool active: running || paused
  readonly property bool studyMode: session.mode === "study"
  readonly property int displaySec: studyMode
    ? (service ? service.elapsedSec : Model.elapsedSeconds(session, fallbackNowMs))
    : (service ? service.remainingSec : Model.remainingSeconds(session, fallbackNowMs))
  readonly property string timeText: Model.formatTime(displaySec)
  readonly property string phaseIcon: state.commitment.active ? "\u{F023}"
    : (studyMode ? "\u{F040C}" : (session.phase === "short" ? "\u{F0176}" : (session.phase === "long" ? "\u{F032A}" : "\u{F09D1}")))
  readonly property string idleIcon: "\u{F051B}"
  readonly property string barText: root.vertical
    ? (root.active ? root.phaseIcon : root.idleIcon)
    : (root.active ? (root.phaseIcon + " " + root.timeText) : root.idleIcon)
  readonly property string tooltip: !root.active ? strings.t("bar.idleTooltip")
    : (state.commitment.active ? strings.t("bar.lockedTooltip") : strings.t("bar.activeTooltip"))

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  function openFocus() {
    if (root.bar && root.bar.shell && typeof root.bar.shell.toggle === "function") {
      root.bar.shell.toggle(root.moduleName, "{}")
    }
  }

  Timer {
    interval: 1000
    repeat: true
    running: !root.service && root.active
    onTriggered: root.fallbackNowMs = Date.now()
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
