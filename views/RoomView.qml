import QtQuick
import Quickshell
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "../Model.js" as Model
import "../components"

// Minimal focus timer page. Space (handled by FocusOverlay) or clicking the
// clock starts/stops. Total Timer is default; Pomodoro is a mode switch here.
Item {
  id: view
  property var service: null
  readonly property bool glass: service ? service.liquidGlass === true : false
  readonly property color foreground: service && service.themeForeground ? service.themeForeground : Commons.Color.foreground
  readonly property color urgentColor: service && service.urgentColor ? service.urgentColor : Commons.Color.urgent
  readonly property color warningColor: service && service.warningColor ? service.warningColor : Commons.Color.warning
  readonly property color selectionTextColor: service && service.selectionTextColor ? service.selectionTextColor : Commons.Color.background
  readonly property string uiFont: service && service.uiFontFamily ? service.uiFontFamily : Style.font.family

  readonly property var state: service && service.state ? service.state : Model.defaultState(Date.now())
  readonly property var session: state.session
  readonly property var settings: state.settings
  readonly property double nowMs: service ? service.nowMs : Date.now()
  readonly property bool study: session.mode === "study"
  readonly property bool running: session.status === "running"
  readonly property bool paused: session.status === "paused"
  readonly property bool commitmentArmed: state.commitment.active === true
  readonly property bool locked: commitmentArmed && running
  readonly property int todaySec: service ? service.todayFocusSec : Model.liveTodaySeconds(state, nowMs)
  readonly property int displaySec: study ? todaySec : Model.remainingSeconds(session, nowMs)
  readonly property string timeText: Model.formatTime(displaySec)
  readonly property int goalSec: settings.dailyGoalSec || 0
  readonly property string rolloverText: {
    var m = Math.max(0, Math.min(1439, Number(settings.dayResetMin) || 0))
    var hh = Math.floor(m / 60)
    var mm = m % 60
    return (hh < 10 ? "0" : "") + hh + ":" + (mm < 10 ? "0" : "") + mm
  }
  readonly property real progressValue: study
    ? (goalSec > 0 ? Math.max(0, Math.min(1, todaySec / goalSec)) : 0)
    : Model.progress(state, nowMs)
  readonly property string phaseLabel: study ? strings.t("timer.todayLabel") : strings.t(Model.phaseLabelKey(session.phase))
  readonly property string statusLine: {
    if (locked) return strings.t("timer.lockedHint")
    if (commitmentArmed && session.status === "idle") return strings.t("commit.armedHint")
    if (!study && resetFlash && session.status === "idle") {
      return strings.t("timer.resetDone").arg(Model.formatTime(Model.presetConfig(session.preset).focusSec))
    }
    if (study) {
      if (running || paused) return strings.t("timer.stopSaveHint")
      if (service && service.savedNotice && service.savedNotice.length > 0) return service.savedNotice
      return strings.t("timer.startHint")
    }
    if (running) return strings.t("timer.pauseHint")
    if (paused) return strings.t("timer.resumeHint")
    return strings.t("timer.startHint")
  }
  readonly property bool showingSaved: !study ? false : (!running && !paused && !commitmentArmed
    && service && service.savedNotice && service.savedNotice.length > 0)
  readonly property color dimForeground: service && service.dimForeground ? service.dimForeground : Qt.rgba(view.foreground.r, view.foreground.g, view.foreground.b, 0.58)
  readonly property color faintForeground: service && service.faintForeground ? service.faintForeground : Qt.rgba(view.foreground.r, view.foreground.g, view.foreground.b, 0.14)
  readonly property color panelFill: service && service.panelFill ? service.panelFill : Qt.rgba(view.foreground.r, view.foreground.g, view.foreground.b, 0.04)
  readonly property color panelBorder: service && service.panelBorder ? service.panelBorder : Qt.rgba(view.foreground.r, view.foreground.g, view.foreground.b, 0.14)
  readonly property color themeAccent: service && service.accentColor ? service.accentColor : Commons.Color.accent
  readonly property color accentColor: study ? view.themeAccent
    : (session.phase === "short" ? view.warningColor : (session.phase === "long" ? view.foreground : view.themeAccent))
  readonly property color statusColor: locked ? view.urgentColor : (showingSaved ? view.themeAccent : (running ? view.accentColor : dimForeground))
  readonly property bool modeLocked: session.status !== "idle" || commitmentArmed
  readonly property bool canArmCommit: session.phase === "focus" && !locked
    && (commitmentArmed ? !running : (session.status === "idle" || session.status === "running"))
  readonly property bool compactStage: height > 0 && height < Style.space(340)
  readonly property real stageSpacing: Style.space(compactStage ? 12 : 20)
  readonly property real stageFixedHeight: (study ? Style.space(68) : Style.space(100))
    + stageSpacing * (study ? 2 : 3) + Style.space(compactStage ? 8 : 16)
  readonly property real ringSize: Math.max(Style.space(compactStage ? 110 : 150),
    Math.min(width * 0.48, height - stageFixedHeight))
  readonly property real timePixelSize: ringSize * (timeText.length > 5 ? 0.19 : 0.27)

  property bool resetFlash: false
  property var strings: Commons.Translations { directory: Qt.resolvedUrl("../i18n") }

  onStudyChanged: resetFlash = false
  onSessionChanged: if (view.study) resetFlash = false

  function toggleTimer() { if (view.service) view.service.toggle() }
  function chooseMode(mode) {
    if (view.service && !view.modeLocked) view.service.chooseMode(mode)
  }
  function choosePreset(preset) {
    if (view.service && view.session.status === "idle" && !view.commitmentArmed) view.service.choosePreset(preset)
  }
  function toggleCommitment() {
    if (view.service && view.canArmCommit) view.service.toggleCommitment()
  }
  function resetPomodoro() {
    if (!view.service || view.study || view.commitmentArmed) return
    view.service.reset()
    view.resetFlash = true
    resetFlashTimer.restart()
  }
  function handleKey(event) {
    if ((event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) !== 0) return false
    if (!view.service) return false
    if (event.key === Qt.Key_M) {
      if (!view.modeLocked) view.chooseMode(view.study ? "pomodoro" : "study")
      return true
    }
    if (event.key === Qt.Key_R) {
      if (!view.study) view.resetPomodoro()
      return true
    }
    if (event.key === Qt.Key_C) {
      view.toggleCommitment()
      return true
    }
    if (event.key >= Qt.Key_1 && event.key <= Qt.Key_3) {
      var order = Model.presetOrder()
      var idx = event.key - Qt.Key_1
      if (!view.study && idx < order.length) view.choosePreset(order[idx])
      return true
    }
    return false
  }

  Item {
    id: stage
    anchors.fill: parent

    Column {
      anchors.centerIn: parent
      width: parent.width
      spacing: view.stageSpacing

      Rectangle {
        id: modeSwitch
        anchors.horizontalCenter: parent.horizontalCenter
        width: modeRow.width + Style.space(8)
        height: Style.space(36)
        radius: height / 2
        color: view.panelFill
        border.width: Math.max(1, Style.space(1))
        border.color: view.panelBorder
        opacity: view.modeLocked ? 0.55 : 1.0

        Row {
          id: modeRow
          anchors.centerIn: parent
          spacing: Style.space(2)

          Repeater {
            model: [
              { id: "study", key: "mode.study" },
              { id: "pomodoro", key: "mode.pomodoro" }
            ]
            Item {
              id: modeOption
              required property var modelData
              readonly property bool active: view.session.mode === modelData.id
              width: modeLabel.implicitWidth + Style.space(22)
              height: Style.space(28)

              Rectangle {
                anchors.fill: parent
                radius: height / 2
                color: modeOption.active
                  ? Qt.rgba(view.themeAccent.r, view.themeAccent.g, view.themeAccent.b, 0.16)
                  : "transparent"
              }
              Text {
                id: modeLabel
                anchors.centerIn: parent
                textFormat: Text.PlainText
                text: view.strings.t(modeOption.modelData.key)
                color: modeOption.active ? view.themeAccent : view.dimForeground
                font.family: view.uiFont
                font.pixelSize: Style.font.bodySmall
                font.bold: modeOption.active
              }
              MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton
                onClicked: view.chooseMode(modeOption.modelData.id)
              }
            }
          }
        }
      }

      Item {
        id: ringWrap
        anchors.horizontalCenter: parent.horizontalCenter
        width: view.ringSize
        height: width

        Canvas {
          id: ringCanvas
          anchors.fill: parent
          property real progress: view.progressValue
          property color tint: view.accentColor
          onProgressChanged: requestPaint()
          onTintChanged: requestPaint()
          onWidthChanged: requestPaint()
          onHeightChanged: requestPaint()
          onPaint: {
            var ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            var cx = width / 2
            var cy = height / 2
            var radius = Math.min(width, height) / 2 - Math.max(3, width * 0.014)
            var line = Math.max(2, radius * 0.012)
            function rgba(color, alpha) {
              return "rgba(" + Math.round(color.r * 255) + "," + Math.round(color.g * 255) + ","
                + Math.round(color.b * 255) + "," + alpha + ")"
            }
            ctx.beginPath()
            ctx.arc(cx, cy, radius, 0, Math.PI * 2)
            ctx.strokeStyle = rgba(view.foreground, 0.16)
            ctx.lineWidth = line
            ctx.stroke()
            var start = -Math.PI / 2
            var end = start + Math.PI * 2 * Math.max(0, Math.min(1, progress))
            if (progress > 0.0005) {
              ctx.beginPath()
              ctx.arc(cx, cy, radius, start, end)
              ctx.strokeStyle = rgba(tint, 0.16)
              ctx.lineWidth = line * 3.2
              ctx.lineCap = "round"
              ctx.stroke()
              ctx.beginPath()
              ctx.arc(cx, cy, radius, start, end)
              ctx.strokeStyle = rgba(tint, 0.95)
              ctx.lineWidth = line * 1.3
              ctx.lineCap = "round"
              ctx.stroke()
            }
            if (view.commitmentArmed) {
              ctx.beginPath()
              ctx.arc(cx, cy, radius - line * 4.5, 0, Math.PI * 2)
              ctx.strokeStyle = rgba(view.urgentColor, 0.55)
              ctx.lineWidth = Math.max(1, line * 0.6)
              ctx.stroke()
            }
          }
        }

        Column {
          anchors.centerIn: parent
          width: parent.width * 0.84
          spacing: Style.space(10)

          Text {
            width: parent.width
            textFormat: Text.PlainText
            text: view.phaseLabel
            horizontalAlignment: Text.AlignHCenter
            color: view.accentColor
            font.family: view.uiFont
            font.pixelSize: Style.font.bodySmall
            font.letterSpacing: 3
          }

          Text {
            width: parent.width
            visible: view.study
            textFormat: Text.PlainText
            text: view.strings.t("timer.rollover").arg(view.rolloverText)
            horizontalAlignment: Text.AlignHCenter
            color: view.dimForeground
            font.family: view.uiFont
            font.pixelSize: Style.font.caption
          }

          Text {
            width: parent.width
            textFormat: Text.PlainText
            text: view.timeText
            horizontalAlignment: Text.AlignHCenter
            color: view.foreground
            font.family: view.uiFont
            font.pixelSize: view.timePixelSize
            font.bold: true
            font.letterSpacing: -1
          }

          Text {
            width: parent.width
            textFormat: Text.PlainText
            text: view.statusLine
            horizontalAlignment: Text.AlignHCenter
            color: view.statusColor
            font.family: view.uiFont
            font.pixelSize: Style.font.bodySmall
            wrapMode: Text.WordWrap
          }

          EqVisualizer {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(parent.width * 0.8, Style.space(460))
            height: Math.max(Style.space(18), Math.min(Style.space(64), view.ringSize * 0.095))
            active: view.service ? view.service.visualizerActive === true : false
            tint: view.themeAccent
            intensity: view.service ? view.service.eqIntensity / 100 : 0.55
            bands: view.service && view.service.audioSpectrum ? view.service.audioSpectrum : []
          }

          Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Style.space(7)
            visible: !view.study

            Repeater {
              model: view.study ? 0 : Model.presetConfig(view.session.preset).longEvery
              Rectangle {
                required property int index
                width: Style.space(6)
                height: width
                radius: width / 2
                color: index < Model.cycleDots(view.state) ? view.accentColor : view.faintForeground
              }
            }
          }
        }

        MouseArea {
          anchors.fill: parent
          acceptedButtons: Qt.LeftButton
          onClicked: view.toggleTimer()
        }
      }

      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Style.space(8)
        visible: !view.study

        Repeater {
          model: Model.presetOrder()
          Rectangle {
            id: presetChip
            required property string modelData
            readonly property bool active: view.session.preset === modelData
            readonly property bool enabled: view.session.status === "idle" && !view.commitmentArmed

            width: presetLabel.implicitWidth + Style.space(24)
            height: Style.space(32)
            radius: height / 2
            color: active
              ? Qt.rgba(view.themeAccent.r, view.themeAccent.g, view.themeAccent.b, 0.14)
              : "transparent"
            border.width: Math.max(1, Style.space(1))
            border.color: active ? view.themeAccent : view.panelBorder
            opacity: enabled || active ? 1.0 : 0.5

            Text {
              id: presetLabel
              anchors.centerIn: parent
              textFormat: Text.PlainText
              text: view.strings.t(Model.presetLabelKey(presetChip.modelData))
              color: presetChip.active ? view.themeAccent : view.dimForeground
              font.family: view.uiFont
              font.pixelSize: Style.font.caption
            }
            MouseArea {
              anchors.fill: parent
              acceptedButtons: Qt.LeftButton
              onClicked: view.choosePreset(presetChip.modelData)
            }
          }
        }
      }

      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Style.space(10)

        Rectangle {
          id: resetPill
          visible: !view.study
          width: resetRow.width + Style.space(22)
          height: Style.space(32)
          radius: height / 2
          color: view.panelFill
          border.width: Math.max(1, Style.space(1))
          border.color: view.panelBorder
          opacity: view.commitmentArmed ? 0.45 : 1.0

          Row {
            id: resetRow
            anchors.centerIn: parent
            spacing: Style.space(7)

            Text {
              textFormat: Text.PlainText
              text: "\u{F0450}"
              color: view.dimForeground
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
              anchors.verticalCenter: parent.verticalCenter
            }
            Text {
              textFormat: Text.PlainText
              text: view.strings.t("action.reset")
              color: view.dimForeground
              font.family: view.uiFont
              font.pixelSize: Style.font.caption
              anchors.verticalCenter: parent.verticalCenter
            }
          }
          MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            onClicked: view.resetPomodoro()
          }
        }

        Rectangle {
          id: commitPill
          width: commitRow.width + Style.space(24)
          height: Style.space(32)
          radius: height / 2
          color: view.commitmentArmed
            ? Qt.rgba(view.urgentColor.r, view.urgentColor.g, view.urgentColor.b, 0.13)
            : view.panelFill
          border.width: Math.max(1, Style.space(1))
          border.color: view.commitmentArmed ? view.urgentColor : view.panelBorder
          opacity: view.canArmCommit ? 1.0 : 0.55

          Row {
            id: commitRow
            anchors.centerIn: parent
            spacing: Style.space(8)

            Text {
              textFormat: Text.PlainText
              text: view.locked ? "\u{F023}" : (view.commitmentArmed ? "\u{F023}" : "\u{F0130}")
              color: view.commitmentArmed ? view.urgentColor : view.dimForeground
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
              anchors.verticalCenter: parent.verticalCenter
            }
            Text {
              textFormat: Text.PlainText
              text: view.locked ? view.strings.t("commit.pillLocked")
                : (view.commitmentArmed ? view.strings.t("commit.pillArmed") : view.strings.t("commit.pill"))
              color: view.commitmentArmed ? view.urgentColor : view.dimForeground
              font.family: view.uiFont
              font.pixelSize: Style.font.caption
              anchors.verticalCenter: parent.verticalCenter
            }
          }
          MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            onClicked: view.toggleCommitment()
          }
        }
      }
    }
  }

  Timer {
    id: resetFlashTimer
    interval: 1800
    repeat: false
    onTriggered: view.resetFlash = false
  }
}
