import QtQuick
import Quickshell
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "../Model.js" as Model

Item {
  id: view
  property var service: null
  readonly property bool glass: service ? service.liquidGlass === true : false
  readonly property color foreground: service && service.themeForeground ? service.themeForeground : Commons.Color.foreground
  readonly property color urgentColor: service && service.urgentColor ? service.urgentColor : Commons.Color.urgent
  readonly property color warningColor: service && service.warningColor ? service.warningColor : Commons.Color.warning
  readonly property color selectionTextColor: service && service.selectionTextColor ? service.selectionTextColor : Commons.Color.background
  readonly property string uiFont: service && service.uiFontFamily ? service.uiFontFamily : Style.font.family
  property var returnFocus: null
  readonly property color accentColor: service && service.accentColor ? service.accentColor : Commons.Color.accent

  readonly property var state: service && service.state ? service.state : Model.defaultState(Date.now())
  readonly property var flat: Model.visibleTasks(state.tasks)
  readonly property var counts: Model.taskCounts(state.tasks)
  readonly property color dimForeground: service && service.dimForeground ? service.dimForeground : Qt.rgba(view.foreground.r, view.foreground.g, view.foreground.b, 0.60)
  readonly property color panelFill: service && service.panelFill ? service.panelFill : Qt.rgba(view.foreground.r, view.foreground.g, view.foreground.b, 0.04)
  readonly property color panelBorder: service && service.panelBorder ? service.panelBorder : Qt.rgba(view.foreground.r, view.foreground.g, view.foreground.b, 0.14)

  property var strings: Commons.Translations { directory: Qt.resolvedUrl("../i18n") }
  property string parentId: ""
  property string draft: ""
  property string editingId: ""
  property string editDraft: ""
  property int selectedIndex: 0

  readonly property string parentText: {
    if (!parentId) return strings.t("tasks.addingRoot")
    for (var i = 0; i < flat.length; i++) {
      if (flat[i].id === parentId) return strings.t("tasks.addingTo").arg(flat[i].text)
    }
    return strings.t("tasks.addingRoot")
  }
  readonly property bool parentValid: {
    if (!parentId) return true
    for (var i = 0; i < flat.length; i++) if (flat[i].id === parentId) return true
    return false
  }

  onStateChanged: if (parentId && !parentValid) parentId = ""
  onFlatChanged: {
    if (flat.length === 0) selectedIndex = 0
    else selectedIndex = Math.max(0, Math.min(flat.length - 1, selectedIndex))
  }

  function restoreFocus() {
    if (view.returnFocus) view.returnFocus()
  }
  function focusRoom() {
    if (taskInput.focus) taskInput.focus = false
    view.restoreFocus()
  }
  function addTask() {
    if (!view.service) return
    var text = String(taskInput.text || "").trim()
    if (text === "") return
    view.service.addTask(parentId && parentValid ? parentId : null, text)
    taskInput.text = ""
    view.draft = ""
    taskInput.focus = false
    Qt.callLater(view.restoreFocus)
  }
  function startEdit(id, text) {
    view.editingId = id
    view.editDraft = text
  }
  function ensureSelectedVisible() {
    if (!taskFlick || view.flat.length === 0) return
    var top = view.selectedIndex * Style.space(43)
    var bottom = top + Style.space(40)
    var maxY = Math.max(0, taskFlick.contentHeight - taskFlick.height)
    if (top < taskFlick.contentY) taskFlick.contentY = Math.min(top, maxY)
    else if (bottom > taskFlick.contentY + taskFlick.height) taskFlick.contentY = Math.min(bottom - taskFlick.height, maxY)
  }
  function focusNewTask() {
    taskInput.forceActiveFocus()
    taskInput.selectAll()
  }
  function handleKey(event) {
    if ((event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) !== 0) return false
    if (event.key === Qt.Key_N) { view.focusNewTask(); return true }
    if (view.flat.length === 0) return false
    var item = view.flat[view.selectedIndex]
    if (!item) return false
    if (event.key === Qt.Key_Up) { view.selectedIndex = Math.max(0, view.selectedIndex - 1); view.ensureSelectedVisible(); return true }
    if (event.key === Qt.Key_Down) { view.selectedIndex = Math.min(view.flat.length - 1, view.selectedIndex + 1); view.ensureSelectedVisible(); return true }
    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { if (view.service) view.service.toggleTask(item.id); return true }
    if (event.key === Qt.Key_E) { view.startEdit(item.id, item.text); return true }
    if (event.key === Qt.Key_S) {
      view.parentId = view.parentId === item.id ? "" : item.id
      if (view.parentId) view.focusNewTask()
      return true
    }
    if (event.key === Qt.Key_Delete) { if (view.service) view.service.deleteTask(item.id); return true }
    if (event.key === Qt.Key_Left && item.childCount > 0 && !item.collapsed) { if (view.service) view.service.toggleCollapse(item.id); return true }
    if (event.key === Qt.Key_Right && item.childCount > 0 && item.collapsed) { if (view.service) view.service.toggleCollapse(item.id); return true }
    return false
  }
  function cancelEdit() {
    view.editingId = ""
    view.editDraft = ""
    view.restoreFocus()
  }
  function saveEdit() {
    if (!view.editingId) return
    if (view.service) view.service.renameTask(view.editingId, view.editDraft)
    view.editingId = ""
    view.editDraft = ""
    Qt.callLater(view.restoreFocus)
  }

  Column {
    anchors.fill: parent
    spacing: Style.space(12)

    Row {
      width: parent.width
      spacing: Style.space(12)

      Text {
        textFormat: Text.PlainText
        text: view.strings.t("tasks.title")
        color: view.foreground
        font.family: view.uiFont
        font.pixelSize: Style.font.title
        font.bold: true
      }
      Text {
        anchors.verticalCenter: parent.verticalCenter
        textFormat: Text.PlainText
        text: view.strings.t("tasks.doneCount").arg(view.counts.done).arg(view.counts.total)
        color: view.dimForeground
        font.family: view.uiFont
        font.pixelSize: Style.font.bodySmall
      }
    }

    Rectangle {
      width: parent.width
      height: Style.space(44)
      radius: view.glass ? Style.space(20) : Style.cornerRadius
      color: view.panelFill
      border.width: Math.max(1, Style.space(1))
      border.color: view.panelBorder

      Text {
        anchors.left: parent.left
        anchors.leftMargin: Style.space(14)
        anchors.right: addButton.left
        anchors.rightMargin: Style.space(10)
        anchors.verticalCenter: parent.verticalCenter
        textFormat: Text.PlainText
        text: view.strings.t("tasks.placeholder")
        visible: taskInput.text.length === 0
        elide: Text.ElideRight
        color: Qt.rgba(view.foreground.r, view.foreground.g, view.foreground.b, 0.42)
        font.family: view.uiFont
        font.pixelSize: Style.font.title
      }

      TextInput {
        id: taskInput
        anchors.left: parent.left
        anchors.leftMargin: Style.space(14)
        anchors.right: addButton.left
        anchors.rightMargin: Style.space(10)
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        verticalAlignment: TextInput.AlignVCenter
        color: view.foreground
        selectionColor: view.accentColor
        selectedTextColor: view.selectionTextColor
        font.family: view.uiFont
        font.pixelSize: Style.font.title
        maximumLength: Model.MAX_TASK_LENGTH
        selectByMouse: true
        clip: true
        onTextChanged: view.draft = text
        onAccepted: view.addTask()
        Keys.onEscapePressed: function(event) {
          event.accepted = true
          taskInput.text = ""
          taskInput.focus = false
          view.parentId = ""
          view.restoreFocus()
        }
      }

      Button {
        radius: view.glass ? height / 2 : Style.cornerRadius
        fontFamily: view.uiFont
        id: addButton
        anchors.right: parent.right
        anchors.rightMargin: Style.space(8)
        anchors.verticalCenter: parent.verticalCenter
        focusable: false
        bordered: true
        text: view.strings.t("action.add")
        fontSize: Style.font.bodySmall
        enabled: String(taskInput.text || "").trim().length > 0
        foreground: view.accentColor
        accent: view.accentColor
        onClicked: view.addTask()
      }
    }

    Row {
      width: parent.width
      spacing: Style.space(8)
      Text {
        textFormat: Text.PlainText
        text: view.parentText
        color: view.parentId && view.parentValid ? view.accentColor : view.dimForeground
        font.family: view.uiFont
        font.pixelSize: Style.font.caption
        anchors.verticalCenter: parent.verticalCenter
        elide: Text.ElideRight
        width: Math.min(implicitWidth, parent.width - clearParentButton.width - Style.space(8))
      }
      Button {
        radius: view.glass ? height / 2 : Style.cornerRadius
        fontFamily: view.uiFont
        id: clearParentButton
        visible: view.parentId.length > 0
        focusable: false
        bordered: true
        text: view.strings.t("action.clearParent")
        fontSize: Style.font.caption
        foreground: view.foreground
        accent: view.accentColor
        onClicked: {
          view.parentId = ""
          view.focusRoom()
        }
      }
    }

    Flickable {
      id: taskFlick
      width: parent.width
      height: Math.max(Style.space(80), parent.height - y)
      clip: true
      contentWidth: width
      contentHeight: taskColumn.height + Style.space(16)
      boundsBehavior: Flickable.StopAtBounds
      flickableDirection: Flickable.VerticalFlick
      interactive: contentHeight > height

      WheelScroll {
        flickable: taskFlick
        stepHeight: Style.space(46)
      }

      Column {
        id: taskColumn
        width: parent.width
        spacing: Style.space(3)

        Text {
          textFormat: Text.PlainText
          visible: view.flat.length === 0
          text: view.strings.t("tasks.empty")
          color: view.dimForeground
          font.family: view.uiFont
          font.pixelSize: Style.font.bodySmall
        }

        Repeater {
          model: view.flat
          Rectangle {
            id: taskRow
            required property var modelData
            required property int index
            readonly property bool editing: view.editingId === modelData.id
            readonly property bool selectedParent: view.parentId === modelData.id
            readonly property bool selected: view.selectedIndex === index
            width: taskColumn.width
            height: Style.space(40)
            radius: view.glass ? Style.space(11) : Style.space(7)
            color: selectedParent
              ? Qt.rgba(view.accentColor.r, view.accentColor.g, view.accentColor.b, 0.12)
              : (selected || editing ? Qt.rgba(view.accentColor.r, view.accentColor.g, view.accentColor.b, 0.075) : (editing ? view.panelFill : "transparent"))
            border.width: selected ? Math.max(1, Style.space(1)) : 0
            border.color: selected ? view.accentColor : "transparent"

            MouseArea {
              anchors.fill: parent
              acceptedButtons: Qt.LeftButton
              onClicked: {
                view.selectedIndex = taskRow.index
                view.focusRoom()
              }
            }

            Row {
              id: leftControls
              anchors.left: parent.left
              anchors.leftMargin: Style.space(6) + taskRow.modelData.depth * Style.space(20)
              anchors.verticalCenter: parent.verticalCenter
              spacing: Style.space(6)

              Button {
                radius: view.glass ? height / 2 : Style.cornerRadius
                fontFamily: view.uiFont
                visible: taskRow.modelData.childCount > 0
                focusable: false
                bordered: false
                text: taskRow.modelData.collapsed ? "+" : "-"
                fontSize: Style.font.caption
                foreground: view.dimForeground
                accent: view.accentColor
                onClicked: {
                  if (view.service) view.service.toggleCollapse(taskRow.modelData.id)
                  view.focusRoom()
                }
              }
              Item {
                visible: taskRow.modelData.childCount === 0
                width: Style.space(18)
                height: Style.space(1)
              }
              Button {
                radius: view.glass ? height / 2 : Style.cornerRadius
                fontFamily: view.uiFont
                focusable: false
                bordered: true
                text: taskRow.modelData.done ? "[x]" : "[ ]"
                fontSize: Style.font.caption
                foreground: taskRow.modelData.done ? view.accentColor : view.foreground
                accent: view.accentColor
                onClicked: {
                  if (view.service) view.service.toggleTask(taskRow.modelData.id)
                  view.focusRoom()
                }
              }
            }

            Row {
              id: editButtons
              visible: taskRow.editing
              anchors.right: parent.right
              anchors.rightMargin: Style.space(6)
              anchors.verticalCenter: parent.verticalCenter
              spacing: Style.space(4)

              Button {
                radius: view.glass ? height / 2 : Style.cornerRadius
                fontFamily: view.uiFont
                focusable: false
                bordered: false
                text: view.strings.t("action.cancel")
                fontSize: Style.font.caption
                foreground: view.dimForeground
                accent: view.accentColor
                onClicked: view.cancelEdit()
              }
              Button {
                radius: view.glass ? height / 2 : Style.cornerRadius
                fontFamily: view.uiFont
                focusable: false
                bordered: true
                text: view.strings.t("action.save")
                fontSize: Style.font.caption
                foreground: view.accentColor
                accent: view.accentColor
                onClicked: view.saveEdit()
              }
            }

            Row {
              id: rowActions
              visible: !taskRow.editing
              anchors.right: parent.right
              anchors.rightMargin: Style.space(6)
              anchors.verticalCenter: parent.verticalCenter
              spacing: Style.space(2)

              Button {
                radius: view.glass ? height / 2 : Style.cornerRadius
                fontFamily: view.uiFont
                focusable: false
                bordered: false
                text: view.strings.t("action.edit")
                fontSize: Style.font.caption
                foreground: view.dimForeground
                accent: view.accentColor
                onClicked: {
                  if (taskInput.focus) taskInput.focus = false
                  view.startEdit(taskRow.modelData.id, taskRow.modelData.text)
                }
              }
              Button {
                radius: view.glass ? height / 2 : Style.cornerRadius
                fontFamily: view.uiFont
                focusable: false
                bordered: false
                text: view.strings.t("action.subtask")
                fontSize: Style.font.caption
                foreground: taskRow.selectedParent ? view.accentColor : view.dimForeground
                accent: view.accentColor
                onClicked: {
                  view.parentId = view.parentId === taskRow.modelData.id ? "" : taskRow.modelData.id
                  view.focusRoom()
                }
              }
              Button {
                radius: view.glass ? height / 2 : Style.cornerRadius
                fontFamily: view.uiFont
                focusable: false
                bordered: false
                text: view.strings.t("action.delete")
                fontSize: Style.font.caption
                foreground: view.dimForeground
                accent: view.accentColor
                onClicked: {
                  if (view.service) view.service.deleteTask(taskRow.modelData.id)
                  view.focusRoom()
                }
              }
            }

            TextInput {
              id: editInput
              visible: taskRow.editing
              anchors.left: leftControls.right
              anchors.leftMargin: Style.space(8)
              anchors.right: editButtons.left
              anchors.rightMargin: Style.space(8)
              anchors.top: parent.top
              anchors.bottom: parent.bottom
              verticalAlignment: TextInput.AlignVCenter
              color: view.foreground
              selectionColor: view.accentColor
              selectedTextColor: view.selectionTextColor
              font.family: view.uiFont
              font.pixelSize: Style.font.body
              maximumLength: Model.MAX_TASK_LENGTH
              selectByMouse: true
              clip: true
              text: view.editDraft
              onTextEdited: view.editDraft = text
              onVisibleChanged: if (visible) Qt.callLater(function() {
                if (editInput.visible) { editInput.forceActiveFocus(); editInput.selectAll() }
              })
              onAccepted: view.saveEdit()
              Keys.onEscapePressed: function(event) {
                event.accepted = true
                view.cancelEdit()
              }
            }

            Text {
              visible: !taskRow.editing
              anchors.left: leftControls.right
              anchors.leftMargin: Style.space(8)
              anchors.right: rowActions.left
              anchors.rightMargin: Style.space(8)
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: taskRow.modelData.text
              color: taskRow.modelData.done ? view.dimForeground : view.foreground
              font.family: view.uiFont
              font.pixelSize: Style.font.body
              font.strikeout: taskRow.modelData.done
              elide: Text.ElideRight
            }
          }
        }
      }
    }
  }
}
