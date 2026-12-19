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

  readonly property var state: service && service.state ? service.state : Model.defaultState(Date.now())
  readonly property var settings: state.settings
  readonly property bool soundEnabled: settings.soundEnabled === true
  readonly property bool audioActive: service ? service.audioActive === true : false
  readonly property int masterVolume: settings.masterVolume || 0
  readonly property string audioError: service && service.audioError ? String(service.audioError) : ""
  readonly property var hiddenSounds: settings.hiddenSounds || []
  readonly property var customStreams: settings.customStreams || []
  readonly property color accentColor: service && service.accentColor ? service.accentColor : Commons.Color.accent
  readonly property color dimForeground: service && service.dimForeground ? service.dimForeground : Qt.rgba(view.foreground.r, view.foreground.g, view.foreground.b, 0.58)
  readonly property color faintForeground: service && service.faintForeground ? service.faintForeground : Qt.rgba(view.foreground.r, view.foreground.g, view.foreground.b, 0.14)
  readonly property color panelFill: service && service.panelFill ? service.panelFill : Qt.rgba(view.foreground.r, view.foreground.g, view.foreground.b, 0.035)
  readonly property color panelBorder: service && service.panelBorder ? service.panelBorder : Qt.rgba(view.foreground.r, view.foreground.g, view.foreground.b, 0.13)
  readonly property real gridGap: Style.space(12)

  property int selectedIndex: 0
  property string addError: ""

  readonly property var builtInDefs: [
    { id: "rain", key: "sound.rain", cat: "sounds.cat.weather" },
    { id: "thunderstorm", key: "sound.thunderstorm", cat: "sounds.cat.weather" },
    { id: "ocean", key: "sound.ocean", cat: "sounds.cat.water" },
    { id: "stream", key: "sound.stream", cat: "sounds.cat.water" },
    { id: "forest", key: "sound.forest", cat: "sounds.cat.nature" },
    { id: "birds", key: "sound.birds", cat: "sounds.cat.nature" },
    { id: "wind", key: "sound.wind", cat: "sounds.cat.nature" },
    { id: "summer-night", key: "sound.summer-night", cat: "sounds.cat.nature" },
    { id: "chimes", key: "sound.chimes", cat: "sounds.cat.music" },
    { id: "fireplace", key: "sound.fireplace", cat: "sounds.cat.places" },
    { id: "cafe", key: "sound.cafe", cat: "sounds.cat.places" },
    { id: "boat", key: "sound.boat", cat: "sounds.cat.water" },
    { id: "piano", key: "sound.piano", cat: "sounds.cat.music" },
    { id: "guitar", key: "sound.guitar", cat: "sounds.cat.music" },
    { id: "lofi-study", key: "sound.lofi-study", cat: "sounds.cat.music" },
    { id: "lofi-night", key: "sound.lofi-night", cat: "sounds.cat.music" }
  ]
  readonly property var allDefs: {
    var out = []
    var hidden = view.hiddenSounds
    for (var i = 0; i < view.builtInDefs.length; i++) {
      var d = view.builtInDefs[i]
      if (hidden.indexOf(d.id) === -1) out.push(d)
    }
    var streams = view.customStreams
    for (var j = 0; j < streams.length; j++) {
      var item = streams[j]
      out.push({ id: item.id, name: item.name, cat: "sounds.cat.stream", custom: true, url: item.url })
    }
    return out
  }
  readonly property int columns: {
    var n = allDefs.length
    var c = Math.max(3, Math.min(6, Math.floor(width / Style.space(230))))
    if (n > c && n % c === 1 && c > 3) c -= 1
    return c
  }
  readonly property int rows: Math.max(1, Math.ceil(allDefs.length / columns))
  readonly property real cardWidth: (width - gridGap * (columns - 1)) / columns
  readonly property real cardHeight: Math.max(Style.space(102), Math.min(Style.space(142),
    (gridFlick.height - gridGap * (rows - 1)) / rows))

  property var strings: Commons.Translations { directory: Qt.resolvedUrl("../i18n") }

  onAllDefsChanged: {
    if (allDefs.length === 0) {
      selectedIndex = 0
      return
    }
    if (selectedIndex >= allDefs.length) selectedIndex = allDefs.length - 1
    if (selectedIndex < 0) selectedIndex = 0
  }

  function volumeOf(id) {
    var v = view.settings.sounds ? view.settings.sounds[id] : 0
    return Number(v) || 0
  }
  function selectIndex(index) {
    var n = view.allDefs.length
    if (n <= 0) return
    view.selectedIndex = Math.max(0, Math.min(n - 1, index))
    view.ensureVisible()
  }
  function ensureVisible() {
    if (!gridFlick || view.allDefs.length === 0) return
    var row = Math.floor(view.selectedIndex / view.columns)
    var top = row * (view.cardHeight + view.gridGap)
    var bottom = top + view.cardHeight
    var maxY = Math.max(0, gridFlick.contentHeight - gridFlick.height)
    if (top < gridFlick.contentY) gridFlick.contentY = Math.min(top, maxY)
    else if (bottom > gridFlick.contentY + gridFlick.height) gridFlick.contentY = Math.min(bottom - gridFlick.height, maxY)
  }
  function toggleSound(id) { if (view.service) view.service.toggleSound(id) }
  function focusRoom() {
    if (streamInput.focus) streamInput.focus = false
    if (view.returnFocus) view.returnFocus()
  }
  function setSoundFromX(id, x, width) {
    if (!view.service || width <= 0) return
    var next = Math.max(0, Math.min(100, Math.round(x / width * 100)))
    view.service.setSoundVolume(id, next)
  }
  function adjustSelected(delta) {
    if (view.allDefs.length === 0) return
    var item = view.allDefs[view.selectedIndex]
    var next = Math.max(0, Math.min(100, view.volumeOf(item.id) + delta))
    if (view.service) view.service.setSoundVolume(item.id, next)
  }
  function deleteSound(id) {
    if (!view.service) return
    view.service.removeSound(id)
    view.addError = ""
  }
  function addStream() {
    if (!view.service) return
    var text = String(streamInput.text || "").trim()
    if (text === "") return
    var clean = Model.sanitizeYouTubeUrl(text)
    if (!clean) {
      view.addError = view.strings.t("sounds.invalidStream")
      return
    }
    if (view.customStreams.length >= Model.MAX_CUSTOM_STREAMS) {
      view.addError = view.strings.t("sounds.maxStreams").arg(Model.MAX_CUSTOM_STREAMS)
      return
    }
    for (var i = 0; i < view.customStreams.length; i++) {
      if (view.customStreams[i].url === clean) {
        view.addError = view.strings.t("sounds.duplicateStream")
        return
      }
    }
    var ok = view.service.addCustomStream(text, "")
    if (ok) {
      streamInput.text = ""
      view.addError = ""
      Qt.callLater(function() {
        view.selectIndex(view.allDefs.length - 1)
        if (view.returnFocus) view.returnFocus()
      })
    } else {
      view.addError = view.strings.t("sounds.invalidStream")
    }
  }
  function focusAddStream() {
    streamInput.forceActiveFocus()
    streamInput.selectAll()
  }
  function handleKey(event) {
    if ((event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) !== 0) return false
    var n = view.allDefs.length
    if (event.key === Qt.Key_A) {
      view.focusAddStream()
      return true
    }
    if (event.key === Qt.Key_Delete) {
      if (n > 0) view.deleteSound(view.allDefs[view.selectedIndex].id)
      return true
    }
    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
      if (n > 0) view.toggleSound(view.allDefs[view.selectedIndex].id)
      return true
    }
    if (event.key === Qt.Key_M) {
      view.toggleMaster()
      return true
    }
    if (event.key === Qt.Key_S) {
      view.stopAll()
      return true
    }
    if (event.key === Qt.Key_R) {
      if (view.hiddenSounds.length > 0) {
        if (view.service) view.service.restoreHiddenSounds()
        view.addError = ""
        return true
      }
      return false
    }
    var shift = (event.modifiers & Qt.ShiftModifier) !== 0
    if (event.key === Qt.Key_Up) {
      if (shift) view.adjustSelected(5)
      else view.selectIndex(view.selectedIndex - view.columns)
      return true
    }
    if (event.key === Qt.Key_Down) {
      if (shift) view.adjustSelected(-5)
      else view.selectIndex(view.selectedIndex + view.columns)
      return true
    }
    if (event.key === Qt.Key_Left) {
      view.selectIndex(view.selectedIndex - 1)
      return true
    }
    if (event.key === Qt.Key_Right) {
      view.selectIndex(view.selectedIndex + 1)
      return true
    }
    if (event.text === "+" || event.text === "=") {
      view.adjustSelected(5)
      return true
    }
    if (event.text === "-" || event.text === "_") {
      view.adjustSelected(-5)
      return true
    }
    return false
  }
  function setMasterFromX(x, width) {
    if (!view.service || width <= 0) return
    var next = Math.max(0, Math.min(100, Math.round(x / width * 100)))
    view.service.setMasterVolume(next)
  }
  function toggleMaster() { if (view.service) view.service.setSoundEnabled(!view.audioActive) }
  function toggleAutoStart() { if (view.service) view.service.setAutoStartAudio(!view.settings.autoStartAudio) }
  function stopAll() { if (view.service) view.service.stopAllAudio() }

  Item {
    id: header
    anchors.top: parent.top
    anchors.left: parent.left
    anchors.right: parent.right
    height: Style.space(54)

    Column {
      anchors.left: parent.left
      anchors.right: headerControls.left
      anchors.rightMargin: Style.space(16)
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.space(2)

      Text {
        textFormat: Text.PlainText
        text: view.strings.t("sounds.title")
        color: view.foreground
        font.family: view.uiFont
        font.pixelSize: Style.font.title
        font.bold: true
      }
      Text {
        width: parent.width
        textFormat: Text.PlainText
        text: view.strings.t("sounds.subtitle")
        color: view.dimForeground
        font.family: view.uiFont
        font.pixelSize: Style.font.caption
        elide: Text.ElideRight
      }
    }

    Row {
      id: headerControls
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.space(8)

      Button {
        fontFamily: view.uiFont
        focusable: true
        bordered: true
        selected: view.audioActive
        text: view.audioActive ? view.strings.t("sounds.master") : view.strings.t("sounds.masterOff")
        fontSize: Style.font.caption
        foreground: view.audioActive ? view.accentColor : view.foreground
        accent: view.accentColor
        onClicked: {
          view.toggleMaster()
          view.focusRoom()
        }
      }
      Item {
        width: Style.space(104)
        height: Style.space(26)
        anchors.verticalCenter: parent.verticalCenter
        Rectangle {
          anchors.verticalCenter: parent.verticalCenter
          width: parent.width
          height: Style.space(7)
          radius: height / 2
          color: view.faintForeground
          border.width: masterSliderMouse.activeFocus ? Math.max(1, Style.space(1)) : 0
          border.color: view.accentColor
          Rectangle {
            width: parent.width * (view.masterVolume / 100)
            height: parent.height
            radius: parent.radius
            color: view.accentColor
          }
        }
        MouseArea {
          id: masterSliderMouse
          anchors.fill: parent
          activeFocusOnTab: true
          onPressed: function(mouse) {
            masterSliderMouse.forceActiveFocus()
            view.setMasterFromX(mouse.x, width)
          }
          onPositionChanged: function(mouse) { if (pressed) view.setMasterFromX(mouse.x, width) }
          Keys.onPressed: function(event) {
            if (event.key === Qt.Key_Left || event.key === Qt.Key_Down) {
              view.service.setMasterVolume(Math.max(0, view.masterVolume - 5))
              event.accepted = true
            } else if (event.key === Qt.Key_Right || event.key === Qt.Key_Up) {
              view.service.setMasterVolume(Math.min(100, view.masterVolume + 5))
              event.accepted = true
            } else if (event.key === Qt.Key_Escape) {
              masterSliderMouse.focus = false
              view.focusRoom()
              event.accepted = true
            }
          }
        }
      }
      Text {
        textFormat: Text.PlainText
        text: view.masterVolume + "%"
        color: view.dimForeground
        font.family: view.uiFont
        font.pixelSize: Style.font.caption
        width: Style.space(32)
        horizontalAlignment: Text.AlignRight
        anchors.verticalCenter: parent.verticalCenter
      }
      Button {
        fontFamily: view.uiFont
        focusable: true
        bordered: true
        selected: view.settings.autoStartAudio === true
        text: view.strings.t("sounds.autoShort")
        tooltipText: view.strings.t("sounds.autoStart")
        fontSize: Style.font.caption
        foreground: view.settings.autoStartAudio ? view.accentColor : view.foreground
        accent: view.accentColor
        onClicked: {
          view.toggleAutoStart()
          view.focusRoom()
        }
      }
      Button {
        fontFamily: view.uiFont
        focusable: true
        bordered: true
        text: view.strings.t("action.stopAll")
        fontSize: Style.font.caption
        foreground: view.foreground
        accent: view.accentColor
        onClicked: {
          view.stopAll()
          view.focusRoom()
        }
      }
    }
  }

  Row {
    id: streamRow
    anchors.top: header.bottom
    anchors.topMargin: Style.space(8)
    anchors.left: parent.left
    anchors.right: parent.right
    height: Style.space(34)
    spacing: Style.space(8)

    Rectangle {
      width: parent.width - addStreamButton.width - (restoreButton.visible ? restoreButton.width + Style.space(8) : 0) - Style.space(8)
      height: parent.height
      radius: Style.space(8)
      color: view.panelFill
      border.width: Math.max(1, Style.space(1))
      border.color: streamInput.activeFocus ? view.accentColor : view.panelBorder

      Text {
        anchors.left: parent.left
        anchors.leftMargin: Style.space(10)
        anchors.right: parent.right
        anchors.rightMargin: Style.space(10)
        anchors.verticalCenter: parent.verticalCenter
        textFormat: Text.PlainText
        text: view.strings.t("sounds.addStreamPlaceholder")
        visible: streamInput.text.length === 0
        elide: Text.ElideRight
        color: Qt.rgba(view.foreground.r, view.foreground.g, view.foreground.b, 0.42)
        font.family: view.uiFont
        font.pixelSize: Style.font.caption
      }
      TextInput {
        id: streamInput
        anchors.left: parent.left
        anchors.leftMargin: Style.space(10)
        anchors.right: parent.right
        anchors.rightMargin: Style.space(10)
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        verticalAlignment: TextInput.AlignVCenter
        color: view.foreground
        selectionColor: view.accentColor
        selectedTextColor: view.selectionTextColor
        font.family: view.uiFont
        font.pixelSize: Style.font.caption
        maximumLength: 500
        selectByMouse: true
        clip: true
        onTextEdited: view.addError = ""
        onAccepted: view.addStream()
        Keys.onEscapePressed: function(event) {
          event.accepted = true
          streamInput.text = ""
          streamInput.focus = false
          if (view.returnFocus) view.returnFocus()
        }
      }
    }
    Button {
      fontFamily: view.uiFont
      id: addStreamButton
      focusable: true
      bordered: true
      text: view.strings.t("sounds.addStream")
      fontSize: Style.font.caption
      enabled: String(streamInput.text || "").trim().length > 0
      foreground: view.accentColor
      accent: view.accentColor
      onClicked: view.addStream()
    }
    Button {
      fontFamily: view.uiFont
      id: restoreButton
      visible: view.hiddenSounds.length > 0
      focusable: true
      bordered: true
      text: view.strings.t("sounds.restore")
      fontSize: Style.font.caption
      foreground: view.foreground
      accent: view.accentColor
      onClicked: {
        if (view.service) view.service.restoreHiddenSounds()
        view.addError = ""
        view.focusRoom()
      }
    }
  }

  Text {
    id: messageBar
    anchors.top: streamRow.bottom
    anchors.topMargin: Style.space(4)
    anchors.left: parent.left
    anchors.right: parent.right
    height: text.length > 0 ? Style.space(16) : 0
    visible: text.length > 0
    textFormat: Text.PlainText
    text: view.addError.length > 0 ? view.addError
      : (view.audioError.length > 0 ? view.strings.t("sounds.audioError").arg(view.audioError) : "")
    color: view.urgentColor
    font.family: view.uiFont
    font.pixelSize: Style.font.caption
    elide: Text.ElideRight
  }

  Flickable {
    id: gridFlick
    anchors.top: messageBar.bottom
    anchors.topMargin: Style.space(6)
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    clip: true
    contentWidth: width
    contentHeight: soundFlow.height + Style.space(4)
    boundsBehavior: Flickable.StopAtBounds
    flickableDirection: Flickable.VerticalFlick
    interactive: contentHeight > height

    WheelScroll {
      flickable: gridFlick
      stepHeight: Style.space(52)
    }

    Text {
      anchors.centerIn: parent
      visible: view.allDefs.length === 0
      textFormat: Text.PlainText
      text: view.strings.t("sounds.none")
      color: view.dimForeground
      font.family: view.uiFont
      font.pixelSize: Style.font.bodySmall
    }

    Flow {
      id: soundFlow
      width: parent.width
      spacing: view.gridGap

      Repeater {
        model: view.allDefs

        Rectangle {
          id: soundCard
          required property var modelData
          required property int index
          readonly property int vol: view.volumeOf(modelData.id)
          readonly property bool active: vol > 0 && view.audioActive && view.masterVolume > 0
          readonly property bool selected: index === view.selectedIndex
          readonly property string displayName: modelData.name !== undefined ? modelData.name : view.strings.t(modelData.key)

          width: view.cardWidth
          height: view.cardHeight
          radius: Style.space(12)
          color: active
            ? Qt.rgba(view.accentColor.r, view.accentColor.g, view.accentColor.b, 0.07)
            : view.panelFill
          border.width: selected ? Math.max(1, Style.space(2)) : Math.max(1, Style.space(1))
          border.color: selected
            ? view.accentColor
            : (active ? Qt.rgba(view.accentColor.r, view.accentColor.g, view.accentColor.b, 0.40) : view.panelBorder)

          MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            onClicked: {
              view.selectedIndex = soundCard.index
              view.toggleSound(soundCard.modelData.id)
              view.focusRoom()
            }
          }

          Column {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: Style.space(14)
            anchors.rightMargin: Style.space(14)
            spacing: Style.space(7)

            Row {
              width: parent.width - Style.space(22)
              spacing: Style.space(8)

              Rectangle {
                width: Style.space(7)
                height: width
                radius: width / 2
                color: soundCard.active ? view.accentColor : view.faintForeground
                anchors.verticalCenter: parent.verticalCenter
              }
              Text {
                textFormat: Text.PlainText
                text: soundCard.displayName
                color: soundCard.active ? view.foreground : view.dimForeground
                font.family: view.uiFont
                font.pixelSize: Style.font.body
                font.bold: soundCard.active
                elide: Text.ElideRight
                width: parent.width - Style.space(7) - Style.space(8)
                anchors.verticalCenter: parent.verticalCenter
              }
            }

            Row {
              width: parent.width
              spacing: Style.space(8)
              Text {
                textFormat: Text.PlainText
                text: view.strings.t(soundCard.modelData.cat)
                color: view.dimForeground
                font.family: view.uiFont
                font.pixelSize: Style.font.caption
                elide: Text.ElideRight
                width: parent.width - volumeLabel.width - Style.space(8)
                anchors.verticalCenter: parent.verticalCenter
              }
              Text {
                id: volumeLabel
                textFormat: Text.PlainText
                text: soundCard.vol > 0 ? soundCard.vol + "%" : "—"
                color: soundCard.active ? view.accentColor : view.dimForeground
                font.family: view.uiFont
                font.pixelSize: Style.font.caption
                width: Style.space(36)
                horizontalAlignment: Text.AlignRight
                anchors.verticalCenter: parent.verticalCenter
              }
            }

            Item {
              width: parent.width
              height: Style.space(22)

              Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: Style.space(7)
                radius: height / 2
                color: view.faintForeground
                Rectangle {
                  width: parent.width * (soundCard.vol / 100)
                  height: parent.height
                  radius: parent.radius
                  color: soundCard.active
                    ? view.accentColor
                    : Qt.rgba(view.foreground.r, view.foreground.g, view.foreground.b, 0.34)
                }
              }
              MouseArea {
                anchors.fill: parent
                onPressed: function(mouse) {
                  view.selectedIndex = soundCard.index
                  view.focusRoom()
                  view.setSoundFromX(soundCard.modelData.id, mouse.x, width)
                }
                onPositionChanged: function(mouse) {
                  if (pressed) view.setSoundFromX(soundCard.modelData.id, mouse.x, width)
                }
              }
            }
          }

          Rectangle {
            width: Style.space(22)
            height: width
            radius: width / 2
            color: deleteArea.containsMouse
              ? Qt.rgba(view.urgentColor.r, view.urgentColor.g, view.urgentColor.b, 0.18)
              : "transparent"
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.rightMargin: Style.space(6)
            anchors.topMargin: Style.space(6)
            Text {
              anchors.centerIn: parent
              textFormat: Text.PlainText
              text: "×"
              color: deleteArea.containsMouse ? view.urgentColor : view.dimForeground
              font.family: view.uiFont
              font.pixelSize: Style.font.bodySmall
            }
            MouseArea {
              id: deleteArea
              anchors.fill: parent
              hoverEnabled: true
              acceptedButtons: Qt.LeftButton
              onClicked: {
                view.selectedIndex = soundCard.index
                view.deleteSound(soundCard.modelData.id)
                view.focusRoom()
              }
            }
          }
        }
      }
    }
  }
}
