import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

// Whole-screen focus room. The overlay owns the timer state file and session
// transitions; BarWidget.qml only reads the same file for its compact timer.
Item {
  id: root

  property string omarchyPath: Quickshell.env("OMARCHY_PATH")
  property var shell: null
  property var manifest: null
  property bool opened: false

  property var strings: Commons.Translations { directory: Qt.resolvedUrl("i18n") }
  readonly property string statePath: Quickshell.env("HOME") + "/.config/omarchy/omafocus.json"
  property var session: Model.defaultState(Date.now())
  property double nowMs: Date.now()
  property bool stateLoaded: false
  property bool saving: false
  property string lastWritten: ""

  readonly property bool running: session.status === "running"
  readonly property int remainingSec: Model.remainingSeconds(session, nowMs)
  readonly property real progressValue: Model.progress(session, nowMs)
  readonly property string timeText: Model.formatTime(remainingSec)
  readonly property color phaseColor: session.phase === "short" ? Commons.Color.warning
    : (session.phase === "long" ? Commons.Color.foreground : Commons.Color.accent)
  readonly property color dimForeground: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g,
    Commons.Color.foreground.b, 0.62)
  readonly property color faintForeground: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g,
    Commons.Color.foreground.b, 0.18)
  readonly property string phaseIcon: session.phase === "short" ? "\u{F0176}"
    : (session.phase === "long" ? "\u{F032A}" : "\u{F09D1}")
  readonly property string phaseLabel: strings.t(Model.phaseLabelKey(session.phase))
  readonly property string phaseHint: session.phase === "short" ? strings.t("phase.shortHint")
    : (session.phase === "long" ? strings.t("phase.longHint") : strings.t("phase.focusHint"))
  readonly property string statusLabel: session.status === "running" ? strings.t("status.running")
    : (session.status === "paused" ? strings.t("status.paused") : strings.t("status.idle"))
  readonly property string primaryLabel: root.running ? strings.t("action.pause")
    : (session.status === "paused" ? strings.t("action.resume") : strings.t("action.start"))
  readonly property string primaryIcon: root.running ? "\u{F03E5}" : "\u{F040C}"
  readonly property string upNextText: strings.t("upNext").arg(
    strings.t(Model.phaseLabelKey(Model.nextPhase(session))))
  readonly property string todayText: strings.t("stats.today").arg(session.todaySessions).arg(
    Math.round(session.todayFocusSec / 60))

  function parseState(raw) {
    if (!raw || String(raw).trim() === "") return null
    try { return JSON.parse(String(raw)) } catch (e) { return null }
  }

  function loadState(raw) {
    root.nowMs = Date.now()
    root.session = Model.normalizeState(root.parseState(raw), root.nowMs)
    root.stateLoaded = true
    Qt.callLater(root.syncDue)
  }

  function persist(next, now) {
    var stamp = now || Date.now()
    root.session = next
    root.nowMs = stamp
    var encoded = JSON.stringify(next)
    root.lastWritten = encoded
    root.saving = true
    stateFile.setText(encoded)
    saveCooldown.restart()
  }

  function syncDue() {
    if (!root.stateLoaded) return
    var now = Date.now()
    if (!Model.isDue(root.session, now)) return
    var previous = root.session
    var next = Model.completePhase(previous, now)
    root.persist(next, now)
    root.notifyComplete(previous.phase, next.phase)
  }

  function notifyComplete(previousPhase, nextPhase) {
    var title = previousPhase === "focus" ? strings.t("notification.focusDone") : strings.t("notification.breakDone")
    var body = previousPhase === "focus"
      ? strings.t("notification.focusBody").arg(nextPhase === "long" ? strings.t("phase.long") : strings.t("phase.short"))
      : strings.t("notification.breakBody")
    var bin = (root.omarchyPath || "/usr/share/omarchy") + "/bin/omarchy-notification-send"
    Quickshell.execDetached([bin, title, body])
  }

  function toggleSession() {
    var now = Date.now()
    root.persist(Model.toggle(root.session, now), now)
  }

  function resetSession() {
    var now = Date.now()
    root.persist(Model.reset(root.session, now), now)
  }

  function skipPhase() {
    var now = Date.now()
    root.persist(Model.skip(root.session, now), now)
  }

  function choosePreset(preset) {
    if (root.running) return
    var now = Date.now()
    var next = Model.setPreset(root.session, preset, now)
    if (next.preset !== root.session.preset || next.remainingSec !== root.session.remainingSec) root.persist(next, now)
  }

  function toggleAutoStart() {
    var now = Date.now()
    root.persist(Model.setAutoStart(root.session, !root.session.autoStart, now), now)
  }

  function updateTask(text) {
    var now = Date.now()
    var next = Model.setTask(root.session, text, now)
    if (next.task !== root.session.task) root.persist(next, now)
  }

  function open(payloadJson) {
    root.opened = true
    root.nowMs = Date.now()
    if (stateFile) stateFile.reload()
    Qt.callLater(function() {
      root.syncDue()
      keyCatcher.forceActiveFocus()
    })
  }

  function close() {
    if (taskInput && taskInput.activeFocus) root.updateTask(taskInput.text)
    root.opened = false
    keyCatcher.focus = false
  }

  function dismiss() {
    var id = root.manifest && root.manifest.id ? root.manifest.id : "thepathless.omafocus"
    if (root.shell && typeof root.shell.hide === "function") root.shell.hide(id)
    else root.close()
  }

  FileView {
    id: stateFile
    path: root.statePath
    watchChanges: true
    atomicWrites: true
    printErrors: false
    onLoaded: {
      if (root.saving) return
      var incoming = text()
      if (incoming === root.lastWritten) return
      root.loadState(incoming)
    }
    onLoadFailed: if (!root.stateLoaded) root.loadState("")
    onFileChanged: if (!root.saving) reload()
    onSaved: saveCooldown.restart()
    onSaveFailed: saveCooldown.restart()
  }

  Timer {
    id: saveCooldown
    interval: 250
    onTriggered: root.saving = false
  }

  Timer {
    id: tick
    interval: 1000
    repeat: true
    running: root.running
    onTriggered: {
      root.nowMs = Date.now()
      if (Model.isDue(root.session, root.nowMs)) root.syncDue()
    }
  }

  OverlayWindow {
    id: window
    shown: root.opened
    WlrLayershell.namespace: "thepathless-omafocus"

    Rectangle {
      anchors.fill: parent
      color: Qt.rgba(Commons.Color.background.r, Commons.Color.background.g, Commons.Color.background.b, 0.95)
    }

    Canvas {
      id: aurora
      anchors.fill: parent
      opacity: 0.95
      property color tint: root.phaseColor
      onTintChanged: requestPaint()
      onWidthChanged: requestPaint()
      onHeightChanged: requestPaint()
      onPaint: {
        var ctx = getContext("2d")
        ctx.clearRect(0, 0, width, height)
        function rgba(color, alpha) {
          return "rgba(" + Math.round(color.r * 255) + "," + Math.round(color.g * 255) + ","
            + Math.round(color.b * 255) + "," + alpha + ")"
        }
        function glow(cx, cy, radius, color, alpha) {
          var g = ctx.createRadialGradient(cx, cy, 0, cx, cy, radius)
          g.addColorStop(0, rgba(color, alpha))
          g.addColorStop(1, rgba(color, 0))
          ctx.fillStyle = g
          ctx.fillRect(cx - radius, cy - radius, radius * 2, radius * 2)
        }
        var r = Math.max(width, height)
        glow(width * 0.18, height * 0.22, r * 0.55, tint, 0.13)
        glow(width * 0.84, height * 0.78, r * 0.60, tint, 0.09)
        glow(width * 0.50, height * 0.50, r * 0.38, Commons.Color.foreground, 0.035)
      }
    }

    Item {
      id: keyCatcher
      anchors.fill: parent
      focus: root.opened
      Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Escape) {
          root.dismiss()
          event.accepted = true
        } else if (event.key === Qt.Key_Space) {
          root.toggleSession()
          event.accepted = true
        } else if (event.key === Qt.Key_R) {
          root.resetSession()
          event.accepted = true
        } else if (event.key === Qt.Key_S) {
          root.skipPhase()
          event.accepted = true
        }
      }
    }

    Item {
      id: topBar
      anchors.top: parent.top
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.margins: Style.space(28)
      height: Style.space(36)

      Row {
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(10)

        Text {
          textFormat: Text.PlainText
          text: "\u{F051F}"
          color: root.phaseColor
          font.family: Style.font.family
          font.pixelSize: Style.font.heading
        }
        Text {
          textFormat: Text.PlainText
          text: strings.t("app.wordmark")
          color: Commons.Color.foreground
          font.family: Style.font.family
          font.pixelSize: Style.font.title
          font.bold: true
          font.letterSpacing: 2
        }
        Rectangle {
          width: Math.max(1, Style.space(1))
          height: Style.space(16)
          color: root.faintForeground
          anchors.verticalCenter: parent.verticalCenter
        }
        Text {
          textFormat: Text.PlainText
          text: root.phaseLabel
          color: root.phaseColor
          font.family: Style.font.family
          font.pixelSize: Style.font.title
        }
      }

      Row {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(14)

        Text {
          textFormat: Text.PlainText
          text: root.todayText
          color: root.dimForeground
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
          anchors.verticalCenter: parent.verticalCenter
        }

        Button {
          focusable: true
          bordered: true
          iconText: "\u{F0156}"
          text: strings.t("action.hide")
          fontSize: Style.font.bodySmall
          foreground: Commons.Color.foreground
          accent: root.phaseColor
          onClicked: root.dismiss()
        }
      }
    }

    Column {
      id: mainColumn
      anchors.centerIn: parent
      width: Math.min(parent.width - Style.space(96), Style.space(880))
      spacing: Style.space(18)

      Item {
        id: ringWrap
        width: Math.min(mainColumn.width, Math.min(window.height * 0.44, window.width * 0.36, Style.space(420)))
        height: width
        anchors.horizontalCenter: parent.horizontalCenter

        Rectangle {
          id: pulseRing
          anchors.centerIn: parent
          width: parent.width * 0.965
          height: width
          radius: width / 2
          color: "transparent"
          border.color: root.phaseColor
          border.width: 1
          opacity: 0.15

          SequentialAnimation on scale {
            running: root.running && !Style.reduceMotion
            loops: Animation.Infinite
            NumberAnimation { from: 0.985; to: 1.02; duration: Style.duration(2400); easing.type: Easing.OutCubic }
            NumberAnimation { from: 1.02; to: 0.985; duration: Style.duration(2400); easing.type: Easing.OutCubic }
          }
        }

        Canvas {
          id: ringCanvas
          anchors.fill: parent
          property real progress: root.progressValue
          property color tint: root.phaseColor
          Behavior on progress {
            NumberAnimation { duration: Style.duration(380); easing.type: Easing.OutCubic }
          }
          onProgressChanged: requestPaint()
          onTintChanged: requestPaint()
          onWidthChanged: requestPaint()
          onHeightChanged: requestPaint()
          onPaint: {
            var ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            var cx = width / 2
            var cy = height / 2
            var radius = Math.min(width, height) / 2 - Math.max(12, width * 0.045)
            var line = Math.max(6, radius * 0.058)
            function rgba(color, alpha) {
              return "rgba(" + Math.round(color.r * 255) + "," + Math.round(color.g * 255) + ","
                + Math.round(color.b * 255) + "," + alpha + ")"
            }
            ctx.beginPath()
            ctx.arc(cx, cy, radius, 0, Math.PI * 2)
            ctx.strokeStyle = rgba(Commons.Color.foreground, 0.10)
            ctx.lineWidth = line
            ctx.stroke()
            var start = -Math.PI / 2
            var end = start + Math.PI * 2 * Math.max(0, Math.min(1, progress))
            if (progress > 0.001) {
              ctx.beginPath()
              ctx.arc(cx, cy, radius, start, end)
              ctx.strokeStyle = rgba(tint, 0.16)
              ctx.lineWidth = line * 2.3
              ctx.lineCap = "round"
              ctx.stroke()
              ctx.beginPath()
              ctx.arc(cx, cy, radius, start, end)
              ctx.strokeStyle = rgba(tint, 1)
              ctx.lineWidth = line
              ctx.lineCap = "round"
              ctx.stroke()
            }
          }
        }

        Column {
          anchors.centerIn: parent
          width: parent.width * 0.74
          spacing: Style.space(6)

          Item {
            width: parent.width
            height: Style.space(30)

            Row {
              anchors.centerIn: parent
              spacing: Style.space(8)

              Text {
                textFormat: Text.PlainText
                text: root.phaseIcon
                color: root.phaseColor
                font.family: Style.font.family
                font.pixelSize: Style.font.heading
                anchors.verticalCenter: parent.verticalCenter
              }
              Text {
                textFormat: Text.PlainText
                text: root.phaseLabel
                color: root.phaseColor
                font.family: Style.font.family
                font.pixelSize: Style.font.title
                font.bold: true
                anchors.verticalCenter: parent.verticalCenter
              }
            }
          }

          Text {
            width: parent.width
            textFormat: Text.PlainText
            text: root.timeText
            horizontalAlignment: Text.AlignHCenter
            color: Commons.Color.foreground
            font.family: Style.font.family
            font.pixelSize: Math.max(Style.font.displayLarge, Math.round(ringWrap.width * 0.23))
            font.bold: true
          }

          Text {
            width: parent.width
            textFormat: Text.PlainText
            text: root.statusLabel
            horizontalAlignment: Text.AlignHCenter
            color: root.phaseColor
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
            font.bold: true
          }

          Text {
            width: parent.width
            textFormat: Text.PlainText
            text: root.phaseHint
            horizontalAlignment: Text.AlignHCenter
            color: root.dimForeground
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
          }

          Item {
            width: parent.width
            height: dotsRow.height

            Row {
              id: dotsRow
              anchors.centerIn: parent
              spacing: Style.space(7)

              Repeater {
                model: Model.presetConfig(root.session.preset).longEvery

                Rectangle {
                  required property int index
                  width: Style.space(7)
                  height: width
                  radius: width / 2
                  color: index < Model.cycleDots(root.session) ? root.phaseColor : root.faintForeground
                }
              }
            }
          }
        }
      }

      Rectangle {
        width: Math.min(mainColumn.width, Style.space(480))
        height: Style.space(48)
        anchors.horizontalCenter: parent.horizontalCenter
        radius: Style.cornerRadius
        color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.04)
        border.width: Math.max(1, Style.space(1))
        border.color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g, Commons.Color.foreground.b, 0.22)

        Text {
          anchors.centerIn: parent
          width: parent.width - Style.space(32)
          textFormat: Text.PlainText
          text: root.running ? strings.t("task.none") : strings.t("task.placeholder")
          visible: taskInput.text.length === 0
          horizontalAlignment: Text.AlignHCenter
          elide: Text.ElideRight
          color: Qt.rgba(Commons.Color.foreground.r, Commons.Color.foreground.g,
            Commons.Color.foreground.b, 0.42)
          font.family: Style.font.family
          font.pixelSize: Style.font.title
        }

        TextInput {
          id: taskInput
          anchors.fill: parent
          anchors.leftMargin: Style.space(16)
          anchors.rightMargin: Style.space(16)
          verticalAlignment: TextInput.AlignVCenter
          horizontalAlignment: TextInput.AlignHCenter
          color: Commons.Color.foreground
          selectionColor: Commons.Color.accent
          selectedTextColor: Commons.Color.background
          font.family: Style.font.family
          font.pixelSize: Style.font.title
          text: root.session.task
          readOnly: root.running
          selectByMouse: true
          clip: true
          onEditingFinished: {
            root.updateTask(text)
            keyCatcher.forceActiveFocus()
          }
          onActiveFocusChanged: if (!activeFocus) {
            root.updateTask(text)
            if (root.opened) Qt.callLater(function() { keyCatcher.forceActiveFocus() })
          }

          Binding {
            target: taskInput
            property: "text"
            value: root.session.task
            when: !taskInput.activeFocus
          }
        }
      }

      Item {
        width: parent.width
        height: controlsRow.height

        Row {
          id: controlsRow
          anchors.centerIn: parent
          spacing: Style.space(10)

          Button {
            focusable: true
            bordered: true
            selected: true
            iconText: root.primaryIcon
            text: root.primaryLabel
            fontSize: Style.font.title
            horizontalPadding: Style.space(22)
            verticalPadding: Style.space(10)
            foreground: root.phaseColor
            accent: root.phaseColor
            onClicked: root.toggleSession()
          }
          Button {
            focusable: true
            bordered: true
            iconText: "\u{F0450}"
            text: strings.t("action.reset")
            foreground: Commons.Color.foreground
            accent: root.phaseColor
            onClicked: root.resetSession()
          }
          Button {
            focusable: true
            bordered: true
            iconText: "\u{F04AD}"
            text: strings.t("action.skip")
            foreground: Commons.Color.foreground
            accent: root.phaseColor
            onClicked: root.skipPhase()
          }
        }
      }

      Item {
        width: parent.width
        height: presetsColumn.height

        Column {
          id: presetsColumn
          anchors.horizontalCenter: parent.horizontalCenter
          spacing: Style.space(8)

          Text {
            width: parent.width
            textFormat: Text.PlainText
            text: strings.t("preset.label")
            horizontalAlignment: Text.AlignHCenter
            color: root.dimForeground
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
            font.letterSpacing: 1
          }

          Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Style.space(8)

            Repeater {
              model: Model.presetOrder()

              Button {
                required property string modelData
                focusable: true
                bordered: true
                selected: root.session.preset === modelData
                enabled: !root.running
                opacity: enabled ? 1.0 : (root.session.preset === modelData ? 0.68 : 0.42)
                text: strings.t(Model.presetLabelKey(modelData))
                fontSize: Style.font.bodySmall
                foreground: root.session.preset === modelData ? root.phaseColor : Commons.Color.foreground
                accent: root.phaseColor
                onClicked: root.choosePreset(modelData)
              }
            }
          }
        }
      }

      Item {
        width: parent.width
        height: autoStartRow.height

        Row {
          id: autoStartRow
          anchors.centerIn: parent
          spacing: Style.space(14)

          Button {
            focusable: true
            bordered: true
            selected: root.session.autoStart
            iconText: root.session.autoStart ? "\u{F05E0}" : "\u{F0130}"
            text: root.session.autoStart ? strings.t("action.autoStartOn") : strings.t("action.autoStartOff")
            fontSize: Style.font.bodySmall
            foreground: root.session.autoStart ? root.phaseColor : Commons.Color.foreground
            accent: root.phaseColor
            onClicked: root.toggleAutoStart()
          }

          Text {
            textFormat: Text.PlainText
            text: root.upNextText
            color: root.dimForeground
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
            anchors.verticalCenter: parent.verticalCenter
          }
        }
      }
    }

    Text {
      anchors.bottom: parent.bottom
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.bottomMargin: Style.space(20)
      width: parent.width - Style.space(64)
      textFormat: Text.PlainText
      text: strings.t("hint.keys")
      horizontalAlignment: Text.AlignHCenter
      color: root.dimForeground
      font.family: Style.font.family
      font.pixelSize: Style.font.bodySmall
    }
  }
}
