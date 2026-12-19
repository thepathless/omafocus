import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import "../Model.js" as Model
import "../components"

// Full-screen commitment lock and optional break overlay. The lock uses
// Quickshell's ShortcutInhibitor plus exclusive-keyboard layer surfaces rather
// than a Hyprland submap, so it blocks universal binds and releases cleanly if
// the shell dies.
Item {
  id: root

  property var service: null
  property bool holding: false
  property double holdProgress: 0
  property double holdStartMs: 0
  property string holdScreen: ""

  readonly property bool committed: service ? service.committed === true : false
  readonly property bool breakVisible: service ? service.breakOverlayVisible === true : false
  readonly property bool anyShield: committed || breakVisible
  readonly property string focusedScreen: {
    var mon = Hyprland.focusedMonitor
    return mon && mon.name ? String(mon.name) : ""
  }
  readonly property int shieldTimeSec: service ? (service.state.session.mode === "study" ? service.todayFocusSec : service.remainingSec) : 0
  readonly property bool pausedState: root.committed && !!service && (service.session.status === "paused" || service.session.status === "idle")
  readonly property color accentColor: service && service.accentColor ? service.accentColor : Commons.Color.accent

  onFocusedScreenChanged: if (root.holding) root.cancelHold()

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("../i18n")
  }

  function startHold(screenName) {
    if (root.holding && root.holdScreen === screenName) return
    root.holding = true
    root.holdScreen = screenName
    root.holdStartMs = Date.now()
    root.holdProgress = 0
    holdTimer.restart()
    holdAnim.restart()
  }

  function cancelHold() {
    if (!root.holding) return
    root.holding = false
    root.holdStartMs = 0
    root.holdProgress = 0
    root.holdScreen = ""
    holdTimer.stop()
    holdAnim.stop()
  }

  Timer {
    id: holdTimer
    interval: 10000
    repeat: false
    onTriggered: {
      root.holdProgress = 1
      var screenNow = root.holdScreen
      root.holding = false
      root.holdScreen = ""
      holdAnim.stop()
      if (root.service && root.committed) root.service.abandonCommitment()
      root.holdProgress = 0
      root.holdStartMs = 0
    }
  }

  Timer {
    id: holdAnim
    interval: 50
    repeat: true
    onTriggered: {
      if (!root.holding) return
      var elapsed = Date.now() - root.holdStartMs
      root.holdProgress = Math.max(0, Math.min(1, elapsed / 10000))
    }
  }

  Connections {
    target: root.service
    function onStateChanged() {
      if (!root.committed) root.cancelHold()
    }
    function onCommittedChanged() {
      if (!root.committed) root.cancelHold()
    }
  }

  Variants {
    model: Quickshell.screens

    delegate: PanelWindow {
      id: shieldWin
      required property var modelData

      readonly property string screenName: modelData && modelData.name ? String(modelData.name) : ""
      readonly property bool ownsKeyboard: root.anyShield && root.committed ? screenName === root.focusedScreen : false
      readonly property bool ownsBreakKeys: root.anyShield && !root.committed && root.breakVisible && screenName === root.focusedScreen

      screen: modelData
      visible: root.anyShield
      color: "transparent"
      exclusionMode: ExclusionMode.Normal
      WlrLayershell.namespace: "thepathless-omafocus-shield"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: (ownsKeyboard || ownsBreakKeys) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

      anchors {
        top: true
        bottom: true
        left: true
        right: true
      }

      onOwnsKeyboardChanged: {
        if (!ownsKeyboard && root.holding && root.holdScreen === screenName) root.cancelHold()
      }

      ShortcutInhibitor {
        window: shieldWin
        enabled: root.committed && shieldWin.ownsKeyboard
      }

      Rectangle {
        anchors.fill: parent
        color: Commons.Color.background
      }

      Rectangle {
        anchors.fill: parent
        color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.03)
      }

      Item {
        id: keyCatcher
        anchors.fill: parent
        focus: shieldWin.ownsKeyboard || shieldWin.ownsBreakKeys
        onActiveFocusChanged: if (!activeFocus && root.holding) root.cancelHold()

        function plainKey(event) {
          return (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier | Qt.ShiftModifier)) === 0
        }

        Keys.onPressed: function(event) {
          if (event.isAutoRepeat) {
            event.accepted = true
            return
          }
          if (root.committed) {
            if (event.key === Qt.Key_Escape && plainKey(event)) {
              root.startHold(shieldWin.screenName)
            } else if (event.key === Qt.Key_Space && plainKey(event) && root.service) {
              root.service.toggle()
            }
            event.accepted = true
            return
          }
          if (root.breakVisible) {
            if (event.key === Qt.Key_Escape && plainKey(event)) {
              root.service.dismissBreakOverlay()
            } else if (event.key === Qt.Key_Space && plainKey(event)) {
              if (root.service) root.service.toggle()
            }
            event.accepted = true
          }
        }

        Keys.onReleased: function(event) {
          if (event.isAutoRepeat) {
            event.accepted = true
            return
          }
          if (root.committed && event.key === Qt.Key_Escape) {
            if (root.holdScreen === shieldWin.screenName) root.cancelHold()
            event.accepted = true
            return
          }
          if (root.breakVisible) event.accepted = true
        }
      }

      Timer {
        interval: 300
        repeat: true
        running: shieldWin.ownsKeyboard || shieldWin.ownsBreakKeys
        onTriggered: {
          if (root.holding && !keyCatcher.activeFocus) root.cancelHold()
          if (!keyCatcher.activeFocus && (shieldWin.ownsKeyboard || shieldWin.ownsBreakKeys)) {
            keyCatcher.forceActiveFocus()
          }
        }
      }

      EqVisualizer {
        anchors.fill: parent
        active: root.committed && root.service && root.service.visualizerActive === true
        tint: root.accentColor
        intensity: root.service ? root.service.eqIntensity / 100 : 0.55
      }

      Column {
        anchors.centerIn: parent
        width: Math.min(parent.width - Style.space(80), Style.space(760))
        spacing: Style.space(18)

        Text {
          width: parent.width
          textFormat: Text.PlainText
          text: root.committed ? strings.t("lock.eyebrow") : strings.t("break.eyebrow")
          horizontalAlignment: Text.AlignHCenter
          color: root.committed ? Commons.Color.urgent : root.accentColor
          font.family: Style.font.family
          font.pixelSize: Style.font.title
          font.bold: true
          font.letterSpacing: 2
        }

        Text {
          width: parent.width
          textFormat: Text.PlainText
          text: root.committed
            ? (root.service.state.session.mode === "study" ? strings.t("mode.study") : strings.t(Model.phaseLabelKey(root.service.state.session.phase)))
            : strings.t(Model.phaseLabelKey(root.service.state.session.phase))
          horizontalAlignment: Text.AlignHCenter
          color: Commons.Color.foreground
          font.family: Style.font.family
          font.pixelSize: Style.font.heading
        }

        Text {
          width: parent.width
          visible: root.committed
          textFormat: Text.PlainText
          text: root.pausedState ? strings.t("lock.paused") : strings.t("lock.focusing")
          horizontalAlignment: Text.AlignHCenter
          color: root.pausedState ? root.accentColor : Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.65)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
          font.letterSpacing: 1
        }

        Text {
          width: parent.width
          textFormat: Text.PlainText
          text: Model.formatTime(root.shieldTimeSec)
          horizontalAlignment: Text.AlignHCenter
          color: root.committed ? Commons.Color.urgent : root.accentColor
          font.family: Style.font.family
          font.pixelSize: Math.max(Style.font.displayLarge, Math.round(parent.width * 0.28))
          font.bold: true
        }

        Text {
          width: parent.width
          textFormat: Text.PlainText
          text: root.service.state.session.task.length > 0
            ? root.service.state.session.task
            : (root.committed ? strings.t("lock.noTask") : strings.t("break.noTask"))
          horizontalAlignment: Text.AlignHCenter
          color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.72)
          font.family: Style.font.family
          font.pixelSize: Style.font.title
          elide: Text.ElideRight
          wrapMode: Text.WordWrap
          maximumLineCount: 2
        }

        Text {
          width: parent.width
          textFormat: Text.PlainText
          text: root.committed ? (root.pausedState ? strings.t("lock.hintPaused") : strings.t("lock.hint")) : strings.t("break.hint")
          horizontalAlignment: Text.AlignHCenter
          color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.55)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
          wrapMode: Text.WordWrap
        }

        Rectangle {
          width: Math.min(parent.width, Style.space(420))
          height: Style.space(8)
          anchors.horizontalCenter: parent.horizontalCenter
          radius: height / 2
          color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.14)

          Rectangle {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: parent.width * Math.max(0, Math.min(1, root.holdProgress))
            radius: parent.radius
            color: Commons.Color.urgent
            visible: root.holding
          }
        }

        Text {
          width: parent.width
          textFormat: Text.PlainText
          text: root.holding ? strings.t("lock.holding") : strings.t("lock.holdPrompt")
          horizontalAlignment: Text.AlignHCenter
          color: root.holding ? Commons.Color.urgent : Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.45)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
          visible: root.committed
        }
      }

      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        hoverEnabled: true
        preventStealing: true
        onPressed: function(mouse) { mouse.accepted = true }
        onWheel: function(wheel) { wheel.accepted = true }
      }
    }
  }
}
