import QtQuick
import qs.Commons
import qs.Commons as Commons

Item {
  id: root
  property string label: ""
  property int value: 0
  property int from: 0
  property int to: 100
  property color accentColor: Commons.Color.accent
  property color foreground: Commons.Color.foreground
  property string fontFamily: Style.font.family
  signal moved(int value)

  width: 320
  height: Style.space(26)
  activeFocusOnTab: true

  function setFromX(x, w) {
    if (w <= 0) return
    var ratio = Math.max(0, Math.min(1, x / w))
    root.setValue(Math.round(root.from + ratio * (root.to - root.from)))
  }
  function setValue(next) {
    var clamped = Math.max(root.from, Math.min(root.to, Math.round(next)))
    if (clamped !== root.value) root.moved(clamped)
  }
  function adjust(delta) { root.setValue(root.value + delta) }

  Keys.onPressed: function(event) {
    var step = (event.modifiers & Qt.ShiftModifier) !== 0 ? 5 : 1
    if (event.key === Qt.Key_Left || event.key === Qt.Key_Down) {
      root.adjust(-step)
      event.accepted = true
    } else if (event.key === Qt.Key_Right || event.key === Qt.Key_Up) {
      root.adjust(step)
      event.accepted = true
    } else if (event.key === Qt.Key_PageDown) {
      root.adjust(-10)
      event.accepted = true
    } else if (event.key === Qt.Key_PageUp) {
      root.adjust(10)
      event.accepted = true
    } else if (event.key === Qt.Key_Home) {
      root.setValue(root.from)
      event.accepted = true
    } else if (event.key === Qt.Key_End) {
      root.setValue(root.to)
      event.accepted = true
    }
  }

  Text {
    anchors.left: parent.left
    anchors.verticalCenter: parent.verticalCenter
    width: Math.min(Style.space(190), parent.width * 0.48)
    textFormat: Text.PlainText
    text: root.label
    color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.62)
    font.family: root.fontFamily
    font.pixelSize: Style.font.caption
    elide: Text.ElideRight
  }

  Rectangle {
    id: track
    anchors.left: parent.left
    anchors.leftMargin: Math.min(Style.space(196), parent.width * 0.50)
    anchors.right: percentText.left
    anchors.rightMargin: Style.space(8)
    anchors.verticalCenter: parent.verticalCenter
    height: Style.space(8)
    radius: height / 2
    color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.14)

    Rectangle {
      width: parent.width * Math.max(0, Math.min(1, (root.value - root.from) / Math.max(1, root.to - root.from)))
      height: parent.height
      radius: parent.radius
      color: root.accentColor
    }
  }

  Text {
    id: percentText
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    width: Style.space(34)
    horizontalAlignment: Text.AlignRight
    textFormat: Text.PlainText
    text: String(root.value)
    color: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.62)
    font.family: root.fontFamily
    font.pixelSize: Style.font.caption
  }

  MouseArea {
    anchors.left: track.left
    anchors.right: track.right
    anchors.top: parent.top
    anchors.bottom: parent.bottom
    onPressed: function(mouse) { root.setFromX(mouse.x, width) }
    onPositionChanged: function(mouse) { if (pressed) root.setFromX(mouse.x, width) }
  }

  Rectangle {
    anchors.fill: parent
    anchors.margins: -Style.space(3)
    radius: Style.space(6)
    color: "transparent"
    border.width: Math.max(1, Style.space(1))
    border.color: root.accentColor
    visible: root.activeFocus
  }
}
