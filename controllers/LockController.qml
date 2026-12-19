import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "../Model.js" as Model
import "../components"

// Full-screen commitment lock and optional break overlay. The lock uses
// Quickshell's ShortcutInhibitor plus exclusive-keyboard layer surfaces rather
// than a Hyprland submap, so it blocks universal binds and releases cleanly if
// the shell dies. The commitment console keeps the timer, cava spectrum,
// current task, tasks panel and ambient mixer usable without leaving the lock.
Item {
  id: root

  property var service: null
  property bool holding: false
  property double holdProgress: 0
  property double holdStartMs: 0
  property string holdScreen: ""
  property string focusArea: "tasks"
  property int taskSelectedIndex: 0
  property int soundSelectedIndex: 0
  property string taskEditId: ""
  property string taskEditDraft: ""
  property bool taskDragPending: false
  property bool taskDragging: false
  property bool taskDragOverCurrent: false
  property string taskDragId: ""
  property string taskDragText: ""
  property string taskDragScreen: ""
  property real taskDragStartX: 0
  property real taskDragStartY: 0
  property real taskDragX: 0
  property real taskDragY: 0

  readonly property bool committed: service ? service.committed === true : false
  readonly property bool breakVisible: service ? service.breakOverlayVisible === true : false
  readonly property bool anyShield: committed || breakVisible
  readonly property string focusedScreen: {
    var mon = Hyprland.focusedMonitor
    return mon && mon.name ? String(mon.name) : ""
  }
  readonly property int shieldTimeSec: service ? (service.state.session.mode === "study" ? service.todayFocusSec : service.remainingSec) : 0
  readonly property bool pausedState: root.committed && !!service && (service.session.status === "paused" || service.session.status === "idle")
  readonly property bool glass: service ? service.liquidGlass === true : false
  readonly property color accentColor: service && service.accentColor ? service.accentColor : Commons.Color.accent
  readonly property color foreground: service && service.themeForeground ? service.themeForeground : Commons.Color.foreground
  readonly property color glassBase: service && service.glassBase ? service.glassBase : Commons.Color.background
  readonly property color glassCard: service && service.glassCardColor ? service.glassCardColor : Qt.rgba(Commons.Color.background.r, Commons.Color.background.g, Commons.Color.background.b, 0.96)
  readonly property color urgentColor: service && service.urgentColor ? service.urgentColor : Commons.Color.urgent
  readonly property color selectionTextColor: service && service.selectionTextColor ? service.selectionTextColor : Commons.Color.background
  readonly property string uiFont: service && service.uiFontFamily ? service.uiFontFamily : Style.font.family
  readonly property color dimForeground: service && service.dimForeground ? service.dimForeground : Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.58)
  readonly property color panelFill: service && service.panelFill ? service.panelFill : Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.035)
  readonly property color panelBorder: service && service.panelBorder ? service.panelBorder : Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.14)
  readonly property color faintFill: service && service.faintFill ? service.faintFill : Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.10)

  readonly property var state: service && service.state ? service.state : null
  readonly property var settings: state && state.settings ? state.settings : ({})
  readonly property var tasks: state ? Model.visibleTasks(state.tasks) : []
  readonly property var taskStats: state ? Model.taskCounts(state.tasks) : ({ total: 0, done: 0 })
  readonly property string sessionTask: state && state.session && state.session.task ? String(state.session.task) : ""
  readonly property var hiddenSounds: settings.hiddenSounds || []
  readonly property var customStreams: settings.customStreams || []
  readonly property var soundsMap: settings.sounds || ({})
  readonly property bool audioLive: service ? service.audioActive === true : false
  readonly property int masterVolume: Number(settings.masterVolume) || 0
  readonly property var builtInSoundDefs: [
    { id: "rain", key: "lock.sound.rain" },
    { id: "thunderstorm", key: "lock.sound.thunderstorm" },
    { id: "ocean", key: "lock.sound.ocean" },
    { id: "stream", key: "lock.sound.stream" },
    { id: "forest", key: "lock.sound.forest" },
    { id: "birds", key: "lock.sound.birds" },
    { id: "wind", key: "lock.sound.wind" },
    { id: "summer-night", key: "lock.sound.summer-night" },
    { id: "chimes", key: "lock.sound.chimes" },
    { id: "fireplace", key: "lock.sound.fireplace" },
    { id: "cafe", key: "lock.sound.cafe" },
    { id: "boat", key: "lock.sound.boat" },
    { id: "piano", key: "lock.sound.piano" },
    { id: "guitar", key: "lock.sound.guitar" },
    { id: "lofi-study", key: "lock.sound.lofi-study" },
    { id: "lofi-night", key: "lock.sound.lofi-night" }
  ]
  readonly property var soundDefs: {
    var out = []
    var hidden = root.hiddenSounds
    var master = root.masterVolume
    var live = root.audioLive
    for (var i = 0; i < root.builtInSoundDefs.length; i++) {
      var def = root.builtInSoundDefs[i]
      if (hidden.indexOf(def.id) !== -1) continue
      var vol = Number(root.soundsMap[def.id]) || 0
      out.push({ id: def.id, label: strings.t(def.key), volume: vol, active: vol > 0 && live && master > 0 })
    }
    var streams = root.customStreams
    for (var j = 0; j < streams.length; j++) {
      var item = streams[j]
      if (!item || !item.id) continue
      var sVol = Number(root.soundsMap[item.id]) || 0
      out.push({
        id: item.id,
        label: item.name !== undefined && String(item.name).length > 0 ? String(item.name) : strings.t("sounds.cat.stream"),
        volume: sVol,
        active: sVol > 0 && live && master > 0
      })
    }
    return out
  }

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("../i18n")
  }

  function toIndex(value, count) {
    if (count <= 0) return 0
    return Math.max(0, Math.min(count - 1, Math.floor(Number(value) || 0)))
  }

  function clampInt(value, lo, hi) {
    return Math.max(lo, Math.min(hi, Math.round(Number(value) || 0)))
  }

  function plainKey(event) {
    return (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier | Qt.ShiftModifier)) === 0
  }

  function noCommandKey(event) {
    return (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) === 0
  }

  function switchPanel() {
    root.focusArea = root.focusArea === "tasks" ? "ambient" : "tasks"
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

  function syncCommittedSelection() {
    var list = root.tasks
    root.taskSelectedIndex = 0
    for (var i = 0; i < list.length; i++) {
      if (list[i].text === root.sessionTask) {
        root.taskSelectedIndex = i
        break
      }
    }
    root.soundSelectedIndex = root.toIndex(root.soundSelectedIndex, root.soundDefs.length)
    root.taskEditId = ""
    root.taskEditDraft = ""
    root.focusArea = "tasks"
  }

  function selectedTask() {
    if (root.taskSelectedIndex < 0 || root.taskSelectedIndex >= root.tasks.length) return null
    return root.tasks[root.taskSelectedIndex]
  }

  function moveTask(delta) {
    if (root.tasks.length === 0) return
    root.taskSelectedIndex = root.toIndex(root.taskSelectedIndex + delta, root.tasks.length)
  }

  function toggleSelectedTask() {
    var item = root.selectedTask()
    if (item && root.service) root.service.toggleTask(item.id)
  }

  function focusSelectedTask() {
    var item = root.selectedTask()
    if (item && root.service) root.service.setTask(item.text)
  }

  function setActiveTask(id) {
    if (!root.service) return
    var list = root.tasks
    for (var i = 0; i < list.length; i++) {
      if (list[i].id === id) {
        root.taskSelectedIndex = i
        root.service.setTask(list[i].text)
        return
      }
    }
  }

  function resetTaskDrag() {
    root.taskDragPending = false
    root.taskDragging = false
    root.taskDragOverCurrent = false
    root.taskDragId = ""
    root.taskDragText = ""
    root.taskDragScreen = ""
    root.taskDragStartX = 0
    root.taskDragStartY = 0
    root.taskDragX = 0
    root.taskDragY = 0
  }

  function beginTaskDrag(id, text, screenName, px, py) {
    root.taskDragPending = true
    root.taskDragging = false
    root.taskDragOverCurrent = false
    root.taskDragId = String(id || "")
    root.taskDragText = String(text || "")
    root.taskDragScreen = String(screenName || "")
    root.taskDragStartX = Number(px) || 0
    root.taskDragStartY = Number(py) || 0
    root.taskDragX = root.taskDragStartX
    root.taskDragY = root.taskDragStartY
  }

  function updateTaskDrag(screenName, px, py, cardX, cardY, cardW, cardH) {
    if (!root.taskDragPending || root.taskDragScreen !== String(screenName || "")) return
    if (!root.taskDragging) {
      var dx = px - root.taskDragStartX
      var dy = py - root.taskDragStartY
      if (dx * dx + dy * dy < Style.space(8) * Style.space(8)) return
      root.taskDragging = true
    }
    root.taskDragX = px
    root.taskDragY = py
    root.taskDragOverCurrent = px >= cardX && px <= cardX + cardW
      && py >= cardY && py <= cardY + cardH
  }

  function finishTaskDrag(screenName, clickId) {
    if (root.taskDragScreen !== String(screenName || "")) {
      root.resetTaskDrag()
      return
    }
    var wasDragging = root.taskDragging
    var dropOnCard = root.taskDragOverCurrent
    var dragId = root.taskDragId
    root.resetTaskDrag()
    if (wasDragging) {
      if (dropOnCard && dragId) root.setActiveTask(dragId)
    } else if (clickId) {
      root.setActiveTask(clickId)
    }
  }

  function collapseSelected(collapsed) {
    var item = root.selectedTask()
    if (!item || item.childCount === 0 || !root.service) return
    if ((item.collapsed === true) !== collapsed) root.service.toggleCollapse(item.id)
  }

  function beginEditSelectedTask() {
    var item = root.selectedTask()
    if (!item) return false
    root.taskEditId = item.id
    root.taskEditDraft = item.text
    return true
  }

  function beginEditTaskById(id) {
    var list = root.tasks
    for (var i = 0; i < list.length; i++) {
      if (list[i].id === id) {
        root.taskSelectedIndex = i
        root.taskEditId = list[i].id
        root.taskEditDraft = list[i].text
        return true
      }
    }
    return false
  }

  function cancelTaskEdit() {
    root.taskEditId = ""
    root.taskEditDraft = ""
  }

  function saveTaskEdit() {
    if (!root.service || !root.taskEditId) {
      root.cancelTaskEdit()
      return
    }
    var label = String(root.taskEditDraft || "").trim()
    if (!label) {
      root.cancelTaskEdit()
      return
    }
    var oldText = ""
    var list = root.tasks
    for (var i = 0; i < list.length; i++) {
      if (list[i].id === root.taskEditId) {
        oldText = list[i].text
        break
      }
    }
    root.service.renameTask(root.taskEditId, label)
    if (oldText && root.service.state.session.task === oldText) root.service.setTask(label)
    root.cancelTaskEdit()
  }

  function addTaskFromInput(text) {
    var label = String(text || "").trim()
    if (!root.service || !label) return false
    root.service.addTask(null, label)
    var list = Model.visibleTasks(root.service.state.tasks)
    if (list.length > 0) root.taskSelectedIndex = list.length - 1
    return true
  }

  function moveSound(dx, dy) {
    if (root.soundDefs.length === 0) return
    root.soundSelectedIndex = root.toIndex(root.soundSelectedIndex + dx + dy * 4, root.soundDefs.length)
  }

  function toggleSoundAt(index) {
    if (!root.service || index < 0 || index >= root.soundDefs.length) return
    root.service.toggleSound(root.soundDefs[index].id)
  }

  function toggleSelectedSound() {
    root.toggleSoundAt(root.soundSelectedIndex)
  }

  function adjustSelectedSoundVolume(delta) {
    if (!root.service || root.soundSelectedIndex < 0 || root.soundSelectedIndex >= root.soundDefs.length) return
    var def = root.soundDefs[root.soundSelectedIndex]
    var current = Number(root.soundsMap[def.id]) || 0
    root.service.setSoundVolume(def.id, Math.max(0, Math.min(100, current + delta)))
  }

  function toggleMasterSound() {
    if (root.service) root.service.setSoundEnabled(!root.audioLive)
  }

  function adjustMasterSound(delta) {
    if (root.service) root.service.setMasterVolume(Math.max(0, Math.min(100, root.masterVolume + delta)))
  }

  onSoundDefsChanged: root.soundSelectedIndex = root.toIndex(root.soundSelectedIndex, root.soundDefs.length)
  onTasksChanged: {
    root.taskSelectedIndex = root.toIndex(root.taskSelectedIndex, root.tasks.length)
    if (root.taskEditId) {
      var found = false
      for (var i = 0; i < root.tasks.length; i++) {
        if (root.tasks[i].id === root.taskEditId) { found = true; break }
      }
      if (!found) root.cancelTaskEdit()
    }
  }
  onCommittedChanged: {
    if (root.committed) Qt.callLater(root.syncCommittedSelection)
    else root.cancelHold()
  }

  onFocusedScreenChanged: if (root.holding) root.cancelHold()

  Component.onCompleted: if (root.committed) Qt.callLater(root.syncCommittedSelection)

  Timer {
    id: holdTimer
    interval: 10000
    repeat: false
    onTriggered: {
      root.holdProgress = 1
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
    function onCommittedChanged() { if (!root.committed) root.cancelHold() }
  }

  Variants {
    model: Quickshell.screens

    delegate: PanelWindow {
      id: shieldWin
      required property var modelData

      readonly property string screenName: modelData && modelData.name ? String(modelData.name) : ""
      readonly property bool ownsKeyboard: root.anyShield && root.committed ? screenName === root.focusedScreen : false
      readonly property bool ownsBreakKeys: root.anyShield && !root.committed && root.breakVisible && screenName === root.focusedScreen
      readonly property real marginX: Style.space(24)
      readonly property real panelWidth: Math.min(Style.space(430), Math.max(Style.space(226), (width - Style.space(620)) / 2))
      readonly property real panelHeight: Math.max(Style.space(236), Math.min(height - Style.space(86), Style.space(320)))
      readonly property real heroWidth: Math.max(Style.space(300), Math.min(Style.space(640),
        width - 2 * (panelWidth + marginX) - Style.space(20)))
      readonly property real panelPadding: Style.space(14)
      readonly property real taskRowHeight: Style.space(34)
      readonly property real taskRowStride: Style.space(36)
      readonly property real soundChipHeight: Style.space(28)
      readonly property real soundChipGap: Style.space(5)
      readonly property real soundChipWidth: Math.max(Style.space(40),
        Math.floor((panelWidth - panelPadding * 2 - soundChipGap * 3) / 4))
      readonly property real heroTimerSize: Math.max(Style.font.displayLarge, Math.round(heroWidth * 0.235))
      readonly property bool dragOverCurrent: root.taskDragOverCurrent && root.taskDragScreen === screenName

      screen: modelData
      visible: root.anyShield
      color: "transparent"
      exclusionMode: ExclusionMode.Ignore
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
        if (!ownsKeyboard) root.resetTaskDrag()
        if (ownsKeyboard || ownsBreakKeys) keyCatcher.forceActiveFocus()
      }

      Connections {
        target: root
        function onCommittedChanged() { if (!root.committed) root.resetTaskDrag() }
      }

      ShortcutInhibitor {
        window: shieldWin
        enabled: root.committed && shieldWin.ownsKeyboard
      }

      Rectangle {
        anchors.fill: parent
        color: root.glass
          ? root.service.glassShieldColor
          : Commons.Color.background
      }

      Rectangle {
        anchors.fill: parent
        visible: !root.glass
        color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.03)
      }

      GlassSheen {
        anchors.fill: parent
        service: root.service
        strength: root.service ? Math.max(0.75, Math.min(1.2, root.service.glowFactor)) : 1
        visible: root.glass
      }

      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        hoverEnabled: true
        preventStealing: true
        onPressed: function(mouse) {
          mouse.accepted = true
          if (taskAddInput.activeFocus) taskAddInput.focus = false
          if (taskEditInput.activeFocus) taskEditInput.focus = false
          if (root.committed) keyCatcher.forceActiveFocus()
        }
        onWheel: function(wheel) { wheel.accepted = true }
      }

      Item {
        id: keyCatcher
        anchors.fill: parent
        // Focus is managed explicitly (Timer/ownership/actions): a bound
        // focus:true property steals active focus back from the inline inputs.
        focus: false
        onActiveFocusChanged: if (!activeFocus && root.holding && !taskAddInput.activeFocus && !taskEditInput.activeFocus) root.cancelHold()

        function focusEditInput() {
          Qt.callLater(function() {
            if (!taskEditInput.visible) return
            taskEditInput.forceActiveFocus()
            taskEditInput.selectAll()
          })
        }

        function ensureTaskVisible() {
          if (!taskFlick || root.tasks.length === 0) return
          var top = root.taskSelectedIndex * shieldWin.taskRowStride
          var bottom = top + shieldWin.taskRowHeight
          var maxY = Math.max(0, taskFlick.contentHeight - taskFlick.height)
          if (top < taskFlick.contentY) taskFlick.contentY = Math.min(top, maxY)
          else if (bottom > taskFlick.contentY + taskFlick.height) taskFlick.contentY = Math.min(bottom - taskFlick.height, maxY)
        }

        function ensureSoundVisible() {
          if (!ambientFlick || root.soundDefs.length === 0) return
          var row = Math.floor(root.soundSelectedIndex / 4)
          var stride = shieldWin.soundChipHeight + shieldWin.soundChipGap
          var top = row * stride
          var bottom = top + shieldWin.soundChipHeight
          var maxY = Math.max(0, ambientFlick.contentHeight - ambientFlick.height)
          if (top < ambientFlick.contentY) ambientFlick.contentY = Math.min(top, maxY)
          else if (bottom > ambientFlick.contentY + ambientFlick.height) ambientFlick.contentY = Math.min(bottom - ambientFlick.height, maxY)
        }

        function handleTaskKey(event) {
          if (!root.noCommandKey(event)) return
          if (event.key === Qt.Key_Up) { root.moveTask(-1); ensureTaskVisible(); return }
          if (event.key === Qt.Key_Down) { root.moveTask(1); ensureTaskVisible(); return }
          if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { root.toggleSelectedTask(); return }
          if (event.key === Qt.Key_T) { root.focusSelectedTask(); return }
          if (event.key === Qt.Key_N) {
            Qt.callLater(function() {
              taskAddInput.forceActiveFocus()
              taskAddInput.selectAll()
            })
            return
          }
          if (event.key === Qt.Key_E) { if (root.beginEditSelectedTask()) focusEditInput(); return }
          if (event.key === Qt.Key_Left) { root.collapseSelected(true); return }
          if (event.key === Qt.Key_Right) { root.collapseSelected(false); return }
        }

        function handleAmbientKey(event) {
          if (!root.noCommandKey(event)) return
          var shift = (event.modifiers & Qt.ShiftModifier) !== 0
          if (event.key === Qt.Key_Left) { root.moveSound(-1, 0); ensureSoundVisible(); return }
          if (event.key === Qt.Key_Right) { root.moveSound(1, 0); ensureSoundVisible(); return }
          if (event.key === Qt.Key_Up) {
            if (shift) root.adjustSelectedSoundVolume(5)
            else { root.moveSound(0, -1); ensureSoundVisible() }
            return
          }
          if (event.key === Qt.Key_Down) {
            if (shift) root.adjustSelectedSoundVolume(-5)
            else { root.moveSound(0, 1); ensureSoundVisible() }
            return
          }
          if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { root.toggleSelectedSound(); return }
          if (event.text === "+" || event.text === "=") { root.adjustSelectedSoundVolume(5); return }
          if (event.text === "-" || event.text === "_") { root.adjustSelectedSoundVolume(-5); return }
        }

        Keys.onPressed: function(event) {
          if (event.isAutoRepeat) {
            event.accepted = true
            return
          }
          if (root.committed) {
            if (event.key === Qt.Key_Escape && root.plainKey(event)) {
              root.startHold(shieldWin.screenName)
            } else if (event.key === Qt.Key_Space && root.plainKey(event)) {
              if (root.service) root.service.toggle()
            } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
              root.switchPanel()
            } else if (event.key === Qt.Key_M && root.plainKey(event)) {
              root.toggleMasterSound()
            } else if (root.focusArea === "tasks") {
              handleTaskKey(event)
            } else if (root.focusArea === "ambient") {
              handleAmbientKey(event)
            }
            event.accepted = true
            return
          }
          if (root.breakVisible) {
            if (event.key === Qt.Key_Escape && root.plainKey(event)) {
              if (root.service) root.service.dismissBreakOverlay()
            } else if (event.key === Qt.Key_Space && root.plainKey(event)) {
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
          var inputFocused = taskAddInput.activeFocus || taskEditInput.activeFocus
          if (root.holding && !keyCatcher.activeFocus && !inputFocused) root.cancelHold()
          if (!keyCatcher.activeFocus && !inputFocused && (shieldWin.ownsKeyboard || shieldWin.ownsBreakKeys)) {
            keyCatcher.forceActiveFocus()
          }
        }
      }

      // Break overlay (no commitment console while on a break).
      Column {
        anchors.centerIn: parent
        width: Math.min(parent.width - Style.space(80), Style.space(760))
        spacing: Style.space(18)
        visible: root.breakVisible && !root.committed

        Text {
          width: parent.width
          textFormat: Text.PlainText
          text: strings.t("break.eyebrow")
          horizontalAlignment: Text.AlignHCenter
          color: root.accentColor
          font.family: root.uiFont
          font.pixelSize: Style.font.title
          font.bold: true
          font.letterSpacing: 2
        }

        Text {
          width: parent.width
          textFormat: Text.PlainText
          text: strings.t(Model.phaseLabelKey(root.service.state.session.phase))
          horizontalAlignment: Text.AlignHCenter
          color: root.foreground
          font.family: root.uiFont
          font.pixelSize: Style.font.heading
        }

        Text {
          width: parent.width
          textFormat: Text.PlainText
          text: Model.formatTime(root.shieldTimeSec)
          horizontalAlignment: Text.AlignHCenter
          color: root.accentColor
          font.family: root.uiFont
          font.pixelSize: Math.max(Style.font.displayLarge, Math.round(parent.width * 0.28))
          font.bold: true
        }

        Text {
          width: parent.width
          textFormat: Text.PlainText
          text: root.service.state.session.task.length > 0 ? root.service.state.session.task : strings.t("break.noTask")
          horizontalAlignment: Text.AlignHCenter
          color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.72)
          font.family: root.uiFont
          font.pixelSize: Style.font.title
          elide: Text.ElideRight
          wrapMode: Text.WordWrap
          maximumLineCount: 2
        }

        Text {
          width: parent.width
          textFormat: Text.PlainText
          text: strings.t("break.hint")
          horizontalAlignment: Text.AlignHCenter
          color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.55)
          font.family: root.uiFont
          font.pixelSize: Style.font.bodySmall
          wrapMode: Text.WordWrap
        }
      }

      // Commitment console.
      Item {
        id: consoleRoot
        anchors.fill: parent
        visible: root.committed

        // Tasks panel (left)
        Rectangle {
          id: tasksPanel
          anchors.left: parent.left
          anchors.leftMargin: shieldWin.marginX
          anchors.verticalCenter: parent.verticalCenter
          width: shieldWin.panelWidth
          height: shieldWin.panelHeight
          radius: root.glass ? Style.space(22) : Style.space(14)
          color: root.panelFill
          border.width: Math.max(1, Style.space(1))
          border.color: root.focusArea === "tasks" ? root.accentColor : root.panelBorder

          MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            onClicked: {
              root.focusArea = "tasks"
              if (taskAddInput.activeFocus) taskAddInput.focus = false
              if (taskEditInput.activeFocus) taskEditInput.focus = false
              keyCatcher.forceActiveFocus()
            }
          }

          Text {
            id: tasksTitle
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.topMargin: shieldWin.panelPadding
            anchors.leftMargin: shieldWin.panelPadding
            textFormat: Text.PlainText
            text: strings.t("lock.tasks") + "  " + root.taskStats.done + "/" + root.taskStats.total
            color: root.focusArea === "tasks" ? root.accentColor : root.foreground
            font.family: root.uiFont
            font.pixelSize: Style.font.title
            font.bold: true
          }

          Flickable {
            id: taskFlick
            anchors.top: tasksTitle.bottom
            anchors.topMargin: Style.space(8)
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: taskEditRow.visible ? taskEditRow.top : taskAddRow.top
            anchors.leftMargin: shieldWin.panelPadding
            anchors.rightMargin: shieldWin.panelPadding
            anchors.bottomMargin: Style.space(8)
            clip: true
            contentWidth: width
            contentHeight: Math.max(taskColumn.height, taskEmpty.height)
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.VerticalFlick
            interactive: contentHeight > height

            WheelScroll {
              flickable: taskFlick
              stepHeight: Style.space(38)
            }

            Text {
              id: taskEmpty
              width: parent.width
              visible: root.tasks.length === 0
              textFormat: Text.PlainText
              text: strings.t("lock.noTasks")
              color: root.dimForeground
              font.family: root.uiFont
              font.pixelSize: Style.font.bodySmall
              wrapMode: Text.WordWrap
            }

            Column {
              id: taskColumn
              width: parent.width
              spacing: Style.space(2)

              Repeater {
                model: root.tasks
                Rectangle {
                  id: taskRow
                  required property var modelData
                  required property int index
                  readonly property bool selected: index === root.taskSelectedIndex
                  readonly property bool isCurrent: modelData.text === root.sessionTask

                  width: taskColumn.width
                  height: shieldWin.taskRowHeight
                  radius: root.glass ? Style.space(10) : Style.space(6)
                  color: selected
                    ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.13)
                    : (isCurrent ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.06) : "transparent")
                  border.width: selected ? Math.max(1, Style.space(1)) : 0
                  border.color: selected ? root.accentColor : "transparent"

                  MouseArea {
                    id: taskRowMouse
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton
                    preventStealing: true
                    onPressed: function(mouse) {
                      root.focusArea = "tasks"
                      root.taskSelectedIndex = taskRow.index
                      if (taskAddInput.activeFocus) taskAddInput.focus = false
                      if (taskEditInput.activeFocus) taskEditInput.focus = false
                      var p = taskRow.mapToItem(consoleRoot, mouse.x, mouse.y)
                      root.beginTaskDrag(taskRow.modelData.id, taskRow.modelData.text, shieldWin.screenName, p.x, p.y)
                    }
                    onPositionChanged: function(mouse) {
                      if (!taskRowMouse.pressed || !root.taskDragPending) return
                      var p = taskRow.mapToItem(consoleRoot, mouse.x, mouse.y)
                      var cardPos = currentTaskCard.mapToItem(consoleRoot, 0, 0)
                      root.updateTaskDrag(shieldWin.screenName, p.x, p.y,
                        cardPos.x, cardPos.y, currentTaskCard.width, currentTaskCard.height)
                    }
                    onReleased: function(mouse) {
                      root.finishTaskDrag(shieldWin.screenName, taskRow.modelData.id)
                      keyCatcher.forceActiveFocus()
                    }
                    onCanceled: root.resetTaskDrag()
                  }

                  Rectangle {
                    id: taskCheck
                    anchors.left: parent.left
                    anchors.leftMargin: Style.space(5) + taskRow.modelData.depth * Style.space(12)
                    anchors.verticalCenter: parent.verticalCenter
                    width: Style.space(20)
                    height: Style.space(20)
                    radius: Style.space(4)
                    color: taskRow.modelData.done
                      ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.16)
                      : root.panelFill
                    border.width: Math.max(1, Style.space(1))
                    border.color: taskRow.modelData.done ? root.accentColor : root.panelBorder

                    Text {
                      anchors.centerIn: parent
                      textFormat: Text.PlainText
                      text: taskRow.modelData.done ? "x" : ""
                      color: root.accentColor
                      font.family: root.uiFont
                      font.pixelSize: Style.font.caption
                      font.bold: true
                    }
                    MouseArea {
                      anchors.fill: parent
                      acceptedButtons: Qt.LeftButton
                      onClicked: {
                        root.focusArea = "tasks"
                        root.taskSelectedIndex = taskRow.index
                        if (root.service) root.service.toggleTask(taskRow.modelData.id)
                        if (taskAddInput.activeFocus) taskAddInput.focus = false
                        if (taskEditInput.activeFocus) taskEditInput.focus = false
                        keyCatcher.forceActiveFocus()
                      }
                    }
                  }

                  Text {
                    id: taskCurrentBadge
                    anchors.right: taskEditButton.left
                    anchors.rightMargin: Style.space(5)
                    anchors.verticalCenter: parent.verticalCenter
                    visible: taskRow.isCurrent
                    width: visible ? implicitWidth : 0
                    textFormat: Text.PlainText
                    text: strings.t("lock.taskActive")
                    color: root.accentColor
                    font.family: root.uiFont
                    font.pixelSize: Style.font.caption
                    font.bold: true
                  }

                  Text {
                    anchors.left: taskCheck.right
                    anchors.leftMargin: Style.space(7)
                    anchors.right: taskRow.isCurrent ? taskCurrentBadge.left : taskEditButton.left
                    anchors.rightMargin: Style.space(5)
                    anchors.verticalCenter: parent.verticalCenter
                    textFormat: Text.PlainText
                    text: taskRow.modelData.text
                    color: taskRow.modelData.done ? root.dimForeground : root.foreground
                    font.family: root.uiFont
                    font.pixelSize: Style.font.bodySmall
                    font.strikeout: taskRow.modelData.done
                    elide: Text.ElideRight
                  }

                  Button {
                    radius: root.glass ? height / 2 : Style.cornerRadius
                    fontFamily: root.uiFont
                    id: taskEditButton
                    anchors.right: parent.right
                    anchors.rightMargin: Style.space(4)
                    anchors.verticalCenter: parent.verticalCenter
                    focusable: false
                    bordered: false
                    text: strings.t("action.edit")
                    fontSize: Style.font.caption
                    foreground: root.dimForeground
                    accent: root.accentColor
                    visible: taskRow.selected
                    width: visible ? implicitWidth : 0
                    onClicked: {
                      root.focusArea = "tasks"
                      if (root.service && root.beginEditTaskById(taskRow.modelData.id)) {
                        Qt.callLater(function() {
                          if (!taskEditInput.visible) return
                          taskEditInput.forceActiveFocus()
                          taskEditInput.selectAll()
                        })
                      }
                    }
                  }
                }
              }
            }
          }

          Row {
            id: taskEditRow
            visible: root.taskEditId.length > 0
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: taskAddRow.top
            anchors.leftMargin: shieldWin.panelPadding
            anchors.rightMargin: shieldWin.panelPadding
            anchors.bottomMargin: Style.space(6)
            height: visible ? Style.space(30) : 0
            spacing: Style.space(4)

            Rectangle {
              width: parent.width - taskSaveButton.width - taskCancelButton.width - Style.space(8)
              height: parent.height
              radius: root.glass ? Style.space(12) : Style.space(7)
              color: root.panelFill
              border.width: Math.max(1, Style.space(1))
              border.color: taskEditInput.activeFocus ? root.accentColor : root.panelBorder

              TextInput {
                id: taskEditInput
                anchors.fill: parent
                anchors.leftMargin: Style.space(8)
                anchors.rightMargin: Style.space(8)
                verticalAlignment: TextInput.AlignVCenter
                color: root.foreground
                selectionColor: root.accentColor
                selectedTextColor: root.selectionTextColor
                font.family: root.uiFont
                font.pixelSize: Style.font.bodySmall
                clip: true
                selectByMouse: true
                maximumLength: Model.MAX_TASK_LENGTH
                text: root.taskEditDraft
                onTextEdited: root.taskEditDraft = taskEditInput.text
                onAccepted: {
                  root.saveTaskEdit()
                  keyCatcher.forceActiveFocus()
                }
                onActiveFocusChanged: if (activeFocus) root.focusArea = "tasks"
                Keys.onPressed: function(event) {
                  if (event.key === Qt.Key_Escape) {
                    if (!event.isAutoRepeat) root.startHold(shieldWin.screenName)
                    event.accepted = true
                  } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
                    event.accepted = true
                    taskEditInput.focus = false
                    keyCatcher.forceActiveFocus()
                  }
                }
                Keys.onReleased: function(event) {
                  if (event.isAutoRepeat) {
                    event.accepted = true
                    return
                  }
                  if (event.key === Qt.Key_Escape) {
                    if (root.holdScreen === shieldWin.screenName) root.cancelHold()
                    event.accepted = true
                  }
                }
              }
            }
            Button {
              radius: root.glass ? height / 2 : Style.cornerRadius
              fontFamily: root.uiFont
              id: taskSaveButton
              focusable: false
              bordered: true
              text: strings.t("action.save")
              fontSize: Style.font.caption
              foreground: root.accentColor
              accent: root.accentColor
              onClicked: {
                root.saveTaskEdit()
                keyCatcher.forceActiveFocus()
              }
            }
            Button {
              radius: root.glass ? height / 2 : Style.cornerRadius
              fontFamily: root.uiFont
              id: taskCancelButton
              focusable: false
              bordered: false
              text: strings.t("action.cancel")
              fontSize: Style.font.caption
              foreground: root.dimForeground
              accent: root.accentColor
              onClicked: {
                root.cancelTaskEdit()
                keyCatcher.forceActiveFocus()
              }
            }
          }

          Row {
            id: taskAddRow
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: shieldWin.panelPadding
            anchors.rightMargin: shieldWin.panelPadding
            anchors.bottomMargin: shieldWin.panelPadding
            height: Style.space(30)
            spacing: Style.space(4)

            Rectangle {
              width: parent.width - taskAddButton.width - Style.space(4)
              height: parent.height
              radius: root.glass ? Style.space(12) : Style.space(7)
              color: root.panelFill
              border.width: Math.max(1, Style.space(1))
              border.color: taskAddInput.activeFocus ? root.accentColor : root.panelBorder

              Text {
                anchors.left: parent.left
                anchors.leftMargin: Style.space(8)
                anchors.right: parent.right
                anchors.rightMargin: Style.space(8)
                anchors.verticalCenter: parent.verticalCenter
                visible: taskAddInput.text.length === 0
                textFormat: Text.PlainText
                text: strings.t("lock.addPlaceholder")
                color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.42)
                font.family: root.uiFont
                font.pixelSize: Style.font.bodySmall
                elide: Text.ElideRight
              }
              TextInput {
                id: taskAddInput
                anchors.fill: parent
                anchors.leftMargin: Style.space(8)
                anchors.rightMargin: Style.space(8)
                verticalAlignment: TextInput.AlignVCenter
                color: root.foreground
                selectionColor: root.accentColor
                selectedTextColor: root.selectionTextColor
                font.family: root.uiFont
                font.pixelSize: Style.font.bodySmall
                clip: true
                selectByMouse: true
                maximumLength: Model.MAX_TASK_LENGTH
                onAccepted: {
                  if (root.addTaskFromInput(taskAddInput.text)) {
                    taskAddInput.text = ""
                    taskAddInput.focus = false
                    keyCatcher.forceActiveFocus()
                  }
                }
                onActiveFocusChanged: if (activeFocus) root.focusArea = "tasks"
                Keys.onPressed: function(event) {
                  if (event.key === Qt.Key_Escape) {
                    if (!event.isAutoRepeat) root.startHold(shieldWin.screenName)
                    event.accepted = true
                  } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
                    event.accepted = true
                    taskAddInput.focus = false
                    keyCatcher.forceActiveFocus()
                  }
                }
                Keys.onReleased: function(event) {
                  if (event.isAutoRepeat) {
                    event.accepted = true
                    return
                  }
                  if (event.key === Qt.Key_Escape) {
                    if (root.holdScreen === shieldWin.screenName) root.cancelHold()
                    event.accepted = true
                  }
                }
              }
            }
            Button {
              radius: root.glass ? height / 2 : Style.cornerRadius
              fontFamily: root.uiFont
              id: taskAddButton
              focusable: false
              bordered: true
              text: strings.t("action.add")
              fontSize: Style.font.caption
              enabled: String(taskAddInput.text || "").trim().length > 0
              foreground: root.accentColor
              accent: root.accentColor
              onClicked: {
                if (root.addTaskFromInput(taskAddInput.text)) {
                  taskAddInput.text = ""
                  taskAddInput.focus = false
                  keyCatcher.forceActiveFocus()
                }
              }
            }
          }
        }

        // Ambient mixer panel (right)
        Rectangle {
          id: ambientPanel
          anchors.right: parent.right
          anchors.rightMargin: shieldWin.marginX
          anchors.verticalCenter: parent.verticalCenter
          width: shieldWin.panelWidth
          height: shieldWin.panelHeight
          radius: root.glass ? Style.space(22) : Style.space(14)
          color: root.panelFill
          border.width: Math.max(1, Style.space(1))
          border.color: root.focusArea === "ambient" ? root.accentColor : root.panelBorder

          MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            onClicked: {
              root.focusArea = "ambient"
              if (taskAddInput.activeFocus) taskAddInput.focus = false
              if (taskEditInput.activeFocus) taskEditInput.focus = false
              keyCatcher.forceActiveFocus()
            }
          }

          Text {
            id: ambientTitle
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.topMargin: shieldWin.panelPadding
            anchors.leftMargin: shieldWin.panelPadding
            textFormat: Text.PlainText
            text: strings.t("lock.ambient")
            color: root.focusArea === "ambient" ? root.accentColor : root.foreground
            font.family: root.uiFont
            font.pixelSize: Style.font.title
            font.bold: true
          }

          Flickable {
            id: ambientFlick
            anchors.top: ambientTitle.bottom
            anchors.topMargin: Style.space(8)
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: ambientMasterRow.top
            anchors.leftMargin: shieldWin.panelPadding
            anchors.rightMargin: shieldWin.panelPadding
            anchors.bottomMargin: Style.space(8)
            clip: true
            contentWidth: width
            contentHeight: ambientGrid.height + Style.space(2)
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.VerticalFlick
            interactive: contentHeight > height

            WheelScroll {
              flickable: ambientFlick
              stepHeight: Style.space(32)
            }

            Text {
              anchors.top: parent.top
              width: parent.width
              visible: root.soundDefs.length === 0
              textFormat: Text.PlainText
              text: strings.t("lock.noSounds")
              color: root.dimForeground
              font.family: root.uiFont
              font.pixelSize: Style.font.bodySmall
              wrapMode: Text.WordWrap
            }

            Grid {
              id: ambientGrid
              width: ambientFlick.width
              columns: 4
              columnSpacing: shieldWin.soundChipGap
              rowSpacing: shieldWin.soundChipGap

              Repeater {
                model: root.soundDefs
                Rectangle {
                  id: soundChip
                  required property var modelData
                  required property int index
                  readonly property bool selected: index === root.soundSelectedIndex

                  width: shieldWin.soundChipWidth
                  height: shieldWin.soundChipHeight
                  radius: height / 2
                  color: modelData.active
                    ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.17)
                    : (selected ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.08) : root.panelFill)
                  border.width: Math.max(1, Style.space(1))
                  border.color: selected
                    ? root.accentColor
                    : (modelData.active ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.42) : root.panelBorder)

                  Rectangle {
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: parent.radius
                    anchors.right: parent.right
                    anchors.rightMargin: parent.radius
                    anchors.bottomMargin: Style.space(2)
                    height: Math.max(1, Style.space(1))
                    radius: height / 2
                    color: root.faintFill
                    Rectangle {
                      width: parent.width * Math.max(0, Math.min(100, modelData.volume)) / 100
                      height: parent.height
                      radius: parent.radius
                      color: root.accentColor
                    }
                  }

                  Rectangle {
                    id: soundDot
                    anchors.left: parent.left
                    anchors.leftMargin: Style.space(8)
                    anchors.verticalCenter: parent.verticalCenter
                    width: Style.space(5)
                    height: width
                    radius: width / 2
                    color: modelData.active ? root.accentColor : root.faintFill
                  }

                  Text {
                    anchors.left: soundDot.right
                    anchors.leftMargin: Style.space(4)
                    anchors.right: parent.right
                    anchors.rightMargin: Style.space(7)
                    anchors.verticalCenter: parent.verticalCenter
                    textFormat: Text.PlainText
                    text: modelData.label
                    color: modelData.active || selected ? root.foreground : root.dimForeground
                    font.family: root.uiFont
                    font.pixelSize: Style.font.caption
                    font.bold: modelData.active || selected
                    elide: Text.ElideRight
                  }

                  MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton
                    onClicked: {
                      root.focusArea = "ambient"
                      root.soundSelectedIndex = soundChip.index
                      root.toggleSoundAt(soundChip.index)
                      if (taskAddInput.activeFocus) taskAddInput.focus = false
                      if (taskEditInput.activeFocus) taskEditInput.focus = false
                      keyCatcher.forceActiveFocus()
                    }
                  }
                }
              }
            }
          }

          Row {
            id: ambientMasterRow
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: shieldWin.panelPadding
            anchors.rightMargin: shieldWin.panelPadding
            anchors.bottomMargin: shieldWin.panelPadding
            height: Style.space(30)
            spacing: Style.space(5)

            Button {
              radius: root.glass ? height / 2 : Style.cornerRadius
              fontFamily: root.uiFont
              id: masterMuteButton
              focusable: false
              bordered: true
              selected: root.audioLive
              text: root.audioLive ? strings.t("lock.mute") : strings.t("lock.unmute")
              fontSize: Style.font.caption
              foreground: root.audioLive ? root.accentColor : root.foreground
              accent: root.accentColor
              onClicked: {
                root.focusArea = "ambient"
                root.toggleMasterSound()
                if (taskAddInput.activeFocus) taskAddInput.focus = false
                if (taskEditInput.activeFocus) taskEditInput.focus = false
                keyCatcher.forceActiveFocus()
              }
            }

            Text {
              textFormat: Text.PlainText
              text: root.masterVolume + "%"
              color: root.dimForeground
              font.family: root.uiFont
              font.pixelSize: Style.font.caption
              width: Style.space(34)
              horizontalAlignment: Text.AlignRight
              anchors.verticalCenter: parent.verticalCenter
            }

            Item { width: Style.space(1); height: 1 }

            Button {
              radius: root.glass ? height / 2 : Style.cornerRadius
              fontFamily: root.uiFont
              focusable: false
              bordered: true
              text: "-"
              fontSize: Style.font.caption
              foreground: root.foreground
              accent: root.accentColor
              onClicked: {
                root.focusArea = "ambient"
                root.adjustMasterSound(-5)
                keyCatcher.forceActiveFocus()
              }
            }
            Button {
              radius: root.glass ? height / 2 : Style.cornerRadius
              fontFamily: root.uiFont
              focusable: false
              bordered: true
              text: "+"
              fontSize: Style.font.caption
              foreground: root.foreground
              accent: root.accentColor
              onClicked: {
                root.focusArea = "ambient"
                root.adjustMasterSound(5)
                keyCatcher.forceActiveFocus()
              }
            }
          }
        }

        // Hero timer + centered cava spectrum + current task
        Column {
          anchors.horizontalCenter: parent.horizontalCenter
          anchors.verticalCenter: parent.verticalCenter
          width: shieldWin.heroWidth
          spacing: Style.space(10)

          Text {
            width: parent.width
            textFormat: Text.PlainText
            text: strings.t("lock.eyebrow")
            horizontalAlignment: Text.AlignHCenter
            color: root.urgentColor
            font.family: root.uiFont
            font.pixelSize: Style.font.title
            font.bold: true
            font.letterSpacing: 2
          }

          Text {
            width: parent.width
            textFormat: Text.PlainText
            text: root.state.session.mode === "study" ? strings.t("mode.study") : strings.t(Model.phaseLabelKey(root.state.session.phase))
            horizontalAlignment: Text.AlignHCenter
            color: root.foreground
            font.family: root.uiFont
            font.pixelSize: Style.font.heading
          }

          Text {
            width: parent.width
            textFormat: Text.PlainText
            text: root.pausedState ? strings.t("lock.paused") : strings.t("lock.focusing")
            horizontalAlignment: Text.AlignHCenter
            color: root.pausedState ? root.accentColor : Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.65)
            font.family: root.uiFont
            font.pixelSize: Style.font.bodySmall
            font.letterSpacing: 1
          }

          Text {
            width: parent.width
            textFormat: Text.PlainText
            text: Model.formatTime(root.shieldTimeSec)
            horizontalAlignment: Text.AlignHCenter
            color: root.glass ? root.foreground : root.urgentColor
            font.family: root.uiFont
            font.pixelSize: shieldWin.heroTimerSize
            font.bold: true
          }

          EqVisualizer {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(parent.width, Style.space(430))
            height: Style.space(58)
            active: root.committed && root.service && root.service.visualizerActive === true
            tint: root.accentColor
            intensity: root.service ? root.service.eqIntensity / 100 : 0.55
            bands: root.service && root.service.audioSpectrum ? root.service.audioSpectrum : []
          }

          Rectangle {
            id: currentTaskCard
            width: parent.width
            height: taskHeading.height + currentTaskText.height + taskDropHint.height + Style.space(22)
            radius: root.glass ? Style.space(16) : Style.space(10)
            color: shieldWin.dragOverCurrent
              ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.12)
              : root.panelFill
            border.width: shieldWin.dragOverCurrent ? Math.max(1, Style.space(2)) : Math.max(1, Style.space(1))
            border.color: shieldWin.dragOverCurrent
              ? root.accentColor
              : (root.sessionTask.length > 0
                ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.34)
                : root.panelBorder)

            Text {
              id: taskHeading
              anchors.top: parent.top
              anchors.topMargin: Style.space(9)
              anchors.horizontalCenter: parent.horizontalCenter
              textFormat: Text.PlainText
              text: strings.t("lock.currentTask")
              color: root.accentColor
              font.family: root.uiFont
              font.pixelSize: Style.font.caption
              font.bold: true
              font.letterSpacing: 2
            }

            Text {
              id: currentTaskText
              anchors.top: taskHeading.bottom
              anchors.topMargin: Style.space(4)
              anchors.left: parent.left
              anchors.leftMargin: Style.space(12)
              anchors.right: parent.right
              anchors.rightMargin: Style.space(12)
              textFormat: Text.PlainText
              text: root.sessionTask.length > 0 ? root.sessionTask : strings.t("lock.pickTask")
              horizontalAlignment: Text.AlignHCenter
              color: root.sessionTask.length > 0
                ? root.foreground
                : Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.58)
              font.family: root.uiFont
              font.pixelSize: Style.font.title
              elide: Text.ElideRight
              wrapMode: Text.WordWrap
              maximumLineCount: 2
            }

            Text {
              id: taskDropHint
              anchors.top: currentTaskText.bottom
              anchors.topMargin: Style.space(3)
              anchors.horizontalCenter: parent.horizontalCenter
              textFormat: Text.PlainText
              text: shieldWin.dragOverCurrent ? strings.t("lock.dropToFocus") : strings.t("lock.dragTaskHint")
              color: shieldWin.dragOverCurrent ? root.accentColor : root.dimForeground
              font.family: root.uiFont
              font.pixelSize: Style.font.caption
            }
          }

          Text {
            width: parent.width
            textFormat: Text.PlainText
            text: root.pausedState ? strings.t("lock.hintPaused") : strings.t("lock.hint")
            horizontalAlignment: Text.AlignHCenter
            color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.55)
            font.family: root.uiFont
            font.pixelSize: Style.font.bodySmall
            wrapMode: Text.WordWrap
          }

          Rectangle {
            width: Math.min(parent.width, Style.space(420))
            height: Style.space(8)
            anchors.horizontalCenter: parent.horizontalCenter
            radius: height / 2
            color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.14)

            Rectangle {
              anchors.left: parent.left
              anchors.top: parent.top
              anchors.bottom: parent.bottom
              width: parent.width * Math.max(0, Math.min(1, root.holdProgress))
              radius: parent.radius
              color: root.urgentColor
              visible: root.holding
            }
          }

          Text {
            width: parent.width
            textFormat: Text.PlainText
            text: root.holding ? strings.t("lock.holding") : strings.t("lock.holdPrompt")
            horizontalAlignment: Text.AlignHCenter
            color: root.holding ? root.urgentColor : Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.45)
            font.family: root.uiFont
            font.pixelSize: Style.font.bodySmall
            visible: root.committed
          }
        }

        Text {
          anchors.horizontalCenter: parent.horizontalCenter
          anchors.bottom: parent.bottom
          anchors.bottomMargin: Style.space(14)
          width: Math.min(parent.width - Style.space(48), Style.space(980))
          textFormat: Text.PlainText
          text: strings.t("lock.controlsHint")
          horizontalAlignment: Text.AlignHCenter
          color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.45)
          font.family: root.uiFont
          font.pixelSize: Style.font.caption
          elide: Text.ElideRight
        }

        Rectangle {
          id: taskDragGhost
          visible: root.taskDragging && root.taskDragScreen === shieldWin.screenName
          z: 200
          width: Math.min(Style.space(280),
            Math.max(Style.space(120), taskDragGhostLabel.implicitWidth + Style.space(26)))
          height: Style.space(32)
          radius: height / 2
          x: root.taskDragX - width / 2
          y: root.taskDragY - height / 2
          color: root.glass
            ? Qt.rgba(root.glassBase.r, root.glassBase.g, root.glassBase.b, 0.94)
            : Qt.rgba(Commons.Color.background.r, Commons.Color.background.g, Commons.Color.background.b, 0.96)
          border.width: Math.max(1, Style.space(1))
          border.color: root.accentColor
          opacity: 0.94
          Text {
            id: taskDragGhostLabel
            anchors.centerIn: parent
            width: Math.min(implicitWidth, taskDragGhost.width - Style.space(20))
            textFormat: Text.PlainText
            text: root.taskDragText
            color: root.foreground
            font.family: root.uiFont
            font.pixelSize: Style.font.bodySmall
            font.bold: true
            elide: Text.ElideRight
          }
        }
      }
    }
  }
}
