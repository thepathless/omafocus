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
  readonly property double nowMs: service ? service.nowMs : Date.now()
  readonly property int dayResetMin: state.settings ? (state.settings.dayResetMin || 0) : 0
  readonly property string todayKey: Model.dateKey(nowMs, dayResetMin)
  // Stable per-day timestamp: keeps habitCards (and inline editing) from rebuilding on timer ticks.
  readonly property double dayStamp: {
    var parts = todayKey.split("-")
    var base = new Date(Number(parts[0]), Number(parts[1]) - 1, Number(parts[2]), 1, 0, 0, 0).getTime()
    return isFinite(base) ? base + dayResetMin * 60000 : nowMs
  }
  readonly property var habits: state.habits || []
  readonly property var habitCards: {
    var out = []
    var list = state.habits || []
    var today = todayKey
    for (var i = 0; i < list.length; i++) {
      var h = list[i]
      var week = Model.habitWeek(h, dayStamp, dayResetMin)
      var doneToday = false
      for (var k = 0; k < h.done.length; k++) if (h.done[k] === today) doneToday = true
      out.push({
        id: h.id, name: h.name, week: week,
        streak: Model.habitStreak(h, dayStamp, dayResetMin), doneToday: doneToday
      })
    }
    return out
  }
  readonly property color dimForeground: service && service.dimForeground ? service.dimForeground : Qt.rgba(view.foreground.r, view.foreground.g, view.foreground.b, 0.60)
  readonly property color faintForeground: service && service.faintForeground ? service.faintForeground : Qt.rgba(view.foreground.r, view.foreground.g, view.foreground.b, 0.14)
  readonly property color panelFill: service && service.panelFill ? service.panelFill : Qt.rgba(view.foreground.r, view.foreground.g, view.foreground.b, 0.04)
  readonly property color panelBorder: service && service.panelBorder ? service.panelBorder : Qt.rgba(view.foreground.r, view.foreground.g, view.foreground.b, 0.14)

  property var strings: Commons.Translations { directory: Qt.resolvedUrl("../i18n") }
  property string editingId: ""
  property string editDraft: ""
  property int selectedIndex: 0

  onHabitCardsChanged: {
    if (habitCards.length === 0) selectedIndex = 0
    else selectedIndex = Math.max(0, Math.min(habitCards.length - 1, selectedIndex))
  }
  function restoreFocus() {
    if (view.returnFocus) view.returnFocus()
  }
  function focusRoom() {
    if (habitInput.focus) habitInput.focus = false
    view.restoreFocus()
  }
  function ensureSelectedVisible() {
    if (!habitFlick || view.habitCards.length === 0) return
    var top = view.selectedIndex * Style.space(96)
    var bottom = top + Style.space(88)
    var maxY = Math.max(0, habitFlick.contentHeight - habitFlick.height)
    if (top < habitFlick.contentY) habitFlick.contentY = Math.min(top, maxY)
    else if (bottom > habitFlick.contentY + habitFlick.height) habitFlick.contentY = Math.min(bottom - habitFlick.height, maxY)
  }
  function focusNewHabit() {
    habitInput.forceActiveFocus()
    habitInput.selectAll()
  }
  function handleKey(event) {
    if ((event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) !== 0) return false
    if (event.key === Qt.Key_N) { view.focusNewHabit(); return true }
    if (view.habitCards.length === 0) return false
    var item = view.habitCards[view.selectedIndex]
    if (!item) return false
    if (event.key === Qt.Key_Up) { view.selectedIndex = Math.max(0, view.selectedIndex - 1); view.ensureSelectedVisible(); return true }
    if (event.key === Qt.Key_Down) { view.selectedIndex = Math.min(view.habitCards.length - 1, view.selectedIndex + 1); view.ensureSelectedVisible(); return true }
    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { if (view.service) view.service.toggleHabit(item.id); return true }
    if (event.key === Qt.Key_E) { view.startEdit(item.id, item.name); return true }
    if (event.key === Qt.Key_Delete) { if (view.service) view.service.deleteHabit(item.id); return true }
    return false
  }
  function addHabit() {
    if (!view.service) return
    var text = String(habitInput.text || "").trim()
    if (text === "") return
    view.service.addHabit(text)
    habitInput.text = ""
    habitInput.focus = false
    Qt.callLater(view.restoreFocus)
  }
  function startEdit(id, name) {
    view.editingId = id
    view.editDraft = name
  }
  function cancelEdit() {
    view.editingId = ""
    view.editDraft = ""
    view.restoreFocus()
  }
  function saveEdit() {
    if (!view.editingId) return
    if (view.service) view.service.renameHabit(view.editingId, view.editDraft)
    view.editingId = ""
    view.editDraft = ""
    Qt.callLater(view.restoreFocus)
  }

  Column {
    anchors.fill: parent
    spacing: Style.space(12)

    Text {
      textFormat: Text.PlainText
      text: view.strings.t("habits.title")
      color: view.foreground
      font.family: view.uiFont
      font.pixelSize: Style.font.title
      font.bold: true
    }

    Rectangle {
      width: parent.width
      height: Style.space(44)
      radius: Style.cornerRadius
      color: view.panelFill
      border.width: Math.max(1, Style.space(1))
      border.color: view.panelBorder

      Text {
        anchors.left: parent.left
        anchors.leftMargin: Style.space(14)
        anchors.right: addHabitButton.left
        anchors.rightMargin: Style.space(10)
        anchors.verticalCenter: parent.verticalCenter
        textFormat: Text.PlainText
        text: view.strings.t("habits.placeholder")
        visible: habitInput.text.length === 0
        elide: Text.ElideRight
        color: Qt.rgba(view.foreground.r, view.foreground.g, view.foreground.b, 0.42)
        font.family: view.uiFont
        font.pixelSize: Style.font.title
      }

      TextInput {
        id: habitInput
        anchors.left: parent.left
        anchors.leftMargin: Style.space(14)
        anchors.right: addHabitButton.left
        anchors.rightMargin: Style.space(10)
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        verticalAlignment: TextInput.AlignVCenter
        color: view.foreground
        selectionColor: view.accentColor
        selectedTextColor: view.selectionTextColor
        font.family: view.uiFont
        font.pixelSize: Style.font.title
        maximumLength: Model.MAX_LABEL
        selectByMouse: true
        clip: true
        onAccepted: view.addHabit()
        Keys.onEscapePressed: function(event) {
          event.accepted = true
          habitInput.text = ""
          habitInput.focus = false
          view.restoreFocus()
        }
      }

      Button {
        fontFamily: view.uiFont
        id: addHabitButton
        anchors.right: parent.right
        anchors.rightMargin: Style.space(8)
        anchors.verticalCenter: parent.verticalCenter
        focusable: false
        bordered: true
        text: view.strings.t("action.add")
        fontSize: Style.font.bodySmall
        enabled: String(habitInput.text || "").trim().length > 0
        foreground: view.accentColor
        accent: view.accentColor
        onClicked: view.addHabit()
      }
    }

    Flickable {
      id: habitFlick
      width: parent.width
      height: Math.max(Style.space(80), parent.height - y)
      clip: true
      contentWidth: width
      contentHeight: habitColumn.height + Style.space(16)
      boundsBehavior: Flickable.StopAtBounds
      flickableDirection: Flickable.VerticalFlick
      interactive: contentHeight > height

      WheelScroll {
        flickable: habitFlick
        stepHeight: Style.space(96)
      }

      Column {
        id: habitColumn
        width: parent.width
        spacing: Style.space(8)

        Text {
          textFormat: Text.PlainText
          visible: view.habitCards.length === 0
          text: view.strings.t("habits.empty")
          color: view.dimForeground
          font.family: view.uiFont
          font.pixelSize: Style.font.bodySmall
        }

        Repeater {
          model: view.habitCards

          Rectangle {
            id: habitCard
            required property var modelData
            required property int index
            readonly property bool editing: view.editingId === modelData.id
            readonly property bool selected: view.selectedIndex === index

            width: habitColumn.width
            height: Style.space(88)
            radius: Style.cornerRadius
            color: selected || editing
              ? Qt.rgba(view.accentColor.r, view.accentColor.g, view.accentColor.b, 0.07)
              : view.panelFill
            border.width: selected ? Math.max(1, Style.space(2)) : Math.max(1, Style.space(1))
            border.color: selected || habitCard.editing ? view.accentColor : view.panelBorder

            MouseArea {
              anchors.fill: parent
              acceptedButtons: Qt.LeftButton
              onClicked: {
                view.selectedIndex = habitCard.index
                if (view.editingId.length > 0) {
                  if (view.editingId !== habitCard.modelData.id) view.cancelEdit()
                  return
                }
                view.focusRoom()
              }
            }

            Column {
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              anchors.margins: Style.space(14)
              spacing: Style.space(8)

              Item {
                width: parent.width
                height: Style.space(28)

                TextInput {
                  id: habitEditInput
                  objectName: "habitEditInput"
                  visible: habitCard.editing
                  anchors.left: parent.left
                  anchors.right: editButtons.left
                  anchors.rightMargin: Style.space(8)
                  anchors.verticalCenter: parent.verticalCenter
                  color: view.foreground
                  selectionColor: view.accentColor
                  selectedTextColor: view.selectionTextColor
                  font.family: view.uiFont
                  font.pixelSize: Style.font.title
                  font.bold: true
                  maximumLength: Model.MAX_LABEL
                  selectByMouse: true
                  clip: true
                  text: view.editDraft
                  onTextEdited: view.editDraft = text
                  onVisibleChanged: if (visible) Qt.callLater(function() {
                    if (habitEditInput.visible) { habitEditInput.forceActiveFocus(); habitEditInput.selectAll() }
                  })
                  onAccepted: view.saveEdit()
                  Keys.onEscapePressed: function(event) {
                    event.accepted = true
                    view.cancelEdit()
                  }
                }

                Text {
                  visible: !habitCard.editing
                  anchors.left: parent.left
                  anchors.right: habitStreakText.left
                  anchors.rightMargin: Style.space(10)
                  anchors.verticalCenter: parent.verticalCenter
                  textFormat: Text.PlainText
                  text: habitCard.modelData.name
                  color: view.foreground
                  font.family: view.uiFont
                  font.pixelSize: Style.font.title
                  font.bold: true
                  elide: Text.ElideRight
                }

                Text {
                  id: habitStreakText
                  visible: !habitCard.editing
                  anchors.right: habitButtons.left
                  anchors.rightMargin: Style.space(10)
                  anchors.verticalCenter: parent.verticalCenter
                  textFormat: Text.PlainText
                  text: view.strings.t("habits.streak").arg(habitCard.modelData.streak)
                  color: habitCard.modelData.streak > 0 ? view.accentColor : view.dimForeground
                  font.family: view.uiFont
                  font.pixelSize: Style.font.bodySmall
                }

                Row {
                  id: editButtons
                  visible: habitCard.editing
                  anchors.right: parent.right
                  anchors.verticalCenter: parent.verticalCenter
                  spacing: Style.space(4)

                  Button {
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
                  id: habitButtons
                  visible: !habitCard.editing
                  anchors.right: parent.right
                  anchors.verticalCenter: parent.verticalCenter
                  spacing: Style.space(4)

                  Button {
                    fontFamily: view.uiFont
                    focusable: false
                    bordered: true
                    selected: habitCard.modelData.doneToday
                    text: habitCard.modelData.doneToday ? view.strings.t("habits.doneToday") : view.strings.t("habits.markToday")
                    fontSize: Style.font.caption
                    foreground: habitCard.modelData.doneToday ? view.accentColor : view.foreground
                    accent: view.accentColor
                    onClicked: {
                      if (view.service) view.service.toggleHabit(habitCard.modelData.id)
                      view.focusRoom()
                    }
                  }
                  Button {
                    fontFamily: view.uiFont
                    focusable: false
                    bordered: false
                    text: view.strings.t("action.edit")
                    fontSize: Style.font.caption
                    foreground: view.dimForeground
                    accent: view.accentColor
                    onClicked: {
                      if (habitInput.focus) habitInput.focus = false
                      view.startEdit(habitCard.modelData.id, habitCard.modelData.name)
                    }
                  }
                  Button {
                    fontFamily: view.uiFont
                    focusable: false
                    bordered: false
                    text: view.strings.t("action.delete")
                    fontSize: Style.font.caption
                    foreground: view.dimForeground
                    accent: view.accentColor
                    onClicked: {
                      if (view.service) view.service.deleteHabit(habitCard.modelData.id)
                      view.focusRoom()
                    }
                  }
                }
              }

              Row {
                spacing: Style.space(8)
                anchors.left: parent.left

                Text {
                  textFormat: Text.PlainText
                  text: view.strings.t("habits.week")
                  color: view.dimForeground
                  font.family: view.uiFont
                  font.pixelSize: Style.font.caption
                  anchors.verticalCenter: parent.verticalCenter
                }

                Repeater {
                  model: habitCard.modelData.week
                  Rectangle {
                    required property var modelData
                    width: Style.space(20)
                    height: width
                    radius: width / 2
                    anchors.verticalCenter: parent.verticalCenter
                    color: modelData.done ? view.accentColor : view.faintForeground
                    border.width: modelData.isToday ? Math.max(1, Style.space(1)) : 0
                    border.color: modelData.isToday ? view.foreground : "transparent"
                  }
                }
              }
            }
          }
        }
      }
    }
  }
}
