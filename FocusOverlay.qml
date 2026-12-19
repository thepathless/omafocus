import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model
import "components"

// Workspace shell: a large floating card by default, with a full-screen toggle
// persisted in state.ui.fullscreen. All state and side effects live in Service.
Item {
  id: root

  property string omarchyPath: Quickshell.env("OMARCHY_PATH")
  property var shell: null
  property var manifest: null
  property var service: null
  property bool opened: false

  property var strings: Commons.Translations { directory: Qt.resolvedUrl("i18n") }
  readonly property var state: service && service.state ? service.state : Model.defaultState(Date.now())
  readonly property bool fullscreen: state.ui.fullscreen === true
  readonly property string view: state.ui.view
  readonly property string viewUrl: view === "stats" ? "views/StatsView.qml"
    : (view === "tasks" ? "views/TasksView.qml"
    : (view === "habits" ? "views/HabitsView.qml"
    : (view === "sounds" ? "views/SoundsView.qml"
    : (view === "settings" ? "views/SettingsView.qml"
    : (view === "journal" ? "views/JournalView.qml" : "views/RoomView.qml")))))
  readonly property var viewItem: viewLoader.item
  readonly property var todayStats: Model.todayTotals(state, service ? service.nowMs : Date.now())
  readonly property string todayText: strings.t("overlay.today").arg(Model.formatDuration(service ? service.todayFocusSec : Model.liveTodaySeconds(state, Date.now())))
  readonly property bool glass: service ? service.liquidGlass === true : false
  readonly property color foreground: service && service.themeForeground ? service.themeForeground : Commons.Color.foreground
  readonly property color dimForeground: service && service.dimForeground ? service.dimForeground : Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.62)
  readonly property color faintForeground: service && service.faintForeground ? service.faintForeground : Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.16)
  readonly property color panelFill: service && service.panelFill ? service.panelFill : Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.045)
  readonly property color panelBorder: service && service.panelBorder ? service.panelBorder : Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.16)
  readonly property color errorColor: service && service.urgentColor ? service.urgentColor : Commons.Color.urgent
  readonly property color glassBase: service && service.glassBase ? service.glassBase : Commons.Color.background
  readonly property color glassCard: service && service.glassCardColor ? service.glassCardColor : Qt.rgba(Commons.Color.background.r, Commons.Color.background.g, Commons.Color.background.b, root.surfaceAlpha)
  readonly property color glassRim: service && service.glassRim ? service.glassRim : root.panelBorder
  readonly property string uiFont: service && service.uiFontFamily ? service.uiFontFamily : Style.font.family
  readonly property color accentColor: service && service.accentColor ? service.accentColor : Commons.Color.accent
  readonly property real surfaceAlpha: service && service.surfaceAlpha !== undefined ? service.surfaceAlpha : 0.98
  readonly property real glowFactor: service && service.glowFactor !== undefined ? service.glowFactor : 1
  readonly property string shortcutsText: view === "timer" && service && service.state && service.state.session.mode === "study"
    ? strings.t("shortcuts.timerStudy")
    : strings.t("shortcuts." + view)
  readonly property string bannerText: {
    if (!service) return ""
    if (service.errorText && service.errorText.length > 0) return service.errorText
    if (service.saveError && service.saveError.length > 0) return service.saveError
    return ""
  }
  readonly property var navItems: ["timer", "stats", "sounds", "tasks", "habits", "settings", "journal"]

  function open(payloadJson) {
    root.opened = true
    if (root.service && root.service.syncDue) root.service.syncDue()
    if (root.service && root.service.setViewForOverlay) root.service.setViewForOverlay(true, root.view)
    Qt.callLater(function() {
      if (keyCatcher) keyCatcher.forceActiveFocus()
      if (viewLoader.item && viewLoader.item.refresh) viewLoader.item.refresh()
    })
  }

  function disarmIdleCommitment() {
    if (root.service && root.service.commitmentArmed && !root.service.running && root.service.toggleCommitment) {
      root.service.toggleCommitment()
    }
  }

  function close() {
    root.disarmIdleCommitment()
    if (root.service && root.service.flushJournal) root.service.flushJournal()
    root.opened = false
    if (root.service && root.service.setViewForOverlay) root.service.setViewForOverlay(false, root.view)
  }

  function dismiss() {
    root.disarmIdleCommitment()
    if (root.service && root.service.flushJournal) root.service.flushJournal()
    var id = root.manifest && root.manifest.id ? root.manifest.id : "thepathless.omafocus"
    if (root.shell && typeof root.shell.hide === "function") root.shell.hide(id)
    else root.close()
  }

  function selectView(name) {
    if (!root.service) return
    root.service.setView(name)
    Qt.callLater(function() { if (keyCatcher) keyCatcher.forceActiveFocus() })
  }

  function restoreKeyboard() {
    if (keyCatcher) keyCatcher.forceActiveFocus()
  }

  OverlayWindow {
    id: window
    shown: root.opened && !(root.service && root.service.committed)
    WlrLayershell.namespace: "thepathless-omafocus"

    Rectangle {
      anchors.fill: parent
      color: root.glass
        ? Qt.rgba(0, 0, 0, root.fullscreen ? 0 : 0.06)
        : Qt.rgba(Commons.Color.background.r, Commons.Color.background.g, Commons.Color.background.b, root.fullscreen ? root.surfaceAlpha : Math.max(0.28, root.surfaceAlpha - 0.36))
    }

    Rectangle {
      id: card
      anchors.centerIn: parent
      width: root.fullscreen ? parent.width : Math.min(parent.width - Style.space(120), Style.space(1120))
      height: root.fullscreen ? parent.height : Math.min(parent.height - Style.space(110), Style.space(760))
      radius: root.fullscreen ? 0 : Style.space(18)
      color: root.glass
        ? root.glassCard
        : Qt.rgba(Commons.Color.background.r, Commons.Color.background.g, Commons.Color.background.b, root.surfaceAlpha)
      border.width: root.fullscreen ? 0 : Math.max(1, Style.space(1))
      border.color: root.glass ? root.glassRim : root.panelBorder
      clip: true

      Keys.onPressed: function(event) {
        if (!root.opened) return
        if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
          event.accepted = false
          return
        }
        if (event.key === Qt.Key_Escape) {
          root.dismiss()
          event.accepted = true
          return
        }
        if (!root.service) return
        if ((event.modifiers & Qt.ControlModifier) !== 0) {
          var pageIndex = -1
          if (event.key >= Qt.Key_1 && event.key <= Qt.Key_7) pageIndex = event.key - Qt.Key_1
          if (pageIndex >= 0 && pageIndex < root.navItems.length) {
            root.selectView(root.navItems[pageIndex])
            event.accepted = true
            return
          }
        }
        if (event.key === Qt.Key_F && (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) === 0) {
          root.service.toggleFullscreen()
          event.accepted = true
          return
        }
        if ((event.key === Qt.Key_Up || event.key === Qt.Key_Down
             || event.key === Qt.Key_PageUp || event.key === Qt.Key_PageDown)
            && viewLoader.item && typeof viewLoader.item.handleKey === "function") {
          if (viewLoader.item.handleKey(event)) {
            event.accepted = true
          }
        }
      }

      GlassSheen {
        anchors.fill: parent
        service: root.service
        strength: Math.max(0.55, Math.min(1.15, root.glowFactor))
        visible: root.glass
      }

      Canvas {
        id: aurora
        anchors.fill: parent
        opacity: root.glass ? 0 : Math.max(0, Math.min(1, 0.9 * root.glowFactor))
        property color tint: root.accentColor
        onTintChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
          var ctx = getContext("2d")
          ctx.clearRect(0, 0, width, height)
          if (width < 2 || height < 2) return
          function rgba(color, alpha) {
            return "rgba(" + Math.round(color.r * 255) + "," + Math.round(color.g * 255) + ","
              + Math.round(color.b * 255) + "," + alpha + ")"
          }
          function glow(cx, cy, radius, color, alpha) {
            if (!(radius > 0)) return
            var g = ctx.createRadialGradient(cx, cy, 0, cx, cy, radius)
            g.addColorStop(0, rgba(color, alpha))
            g.addColorStop(1, rgba(color, 0))
            ctx.fillStyle = g
            ctx.fillRect(cx - radius, cy - radius, radius * 2, radius * 2)
          }
          var r = Math.max(width, height)
          glow(width * 0.5, height * 0.44, r * 0.52, tint, 0.10)
          glow(width * 0.12, height * 0.05, r * 0.42, tint, 0.06)
          glow(width * 0.9, height * 0.95, r * 0.5, tint, 0.05)
        }
      }

      MouseArea {
        anchors.fill: parent
        onClicked: root.restoreKeyboard()
      }

      Item {
        id: keyCatcher
        anchors.fill: parent
        focus: root.opened
        Keys.onPressed: function(event) {
          if (!root.opened) return
          if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
            event.accepted = false
            return
          }
          if (event.key === Qt.Key_Escape) {
            root.dismiss()
            event.accepted = true
            return
          }
          if (!root.service) return
          if ((event.modifiers & Qt.ControlModifier) !== 0) {
            var pageIndex = -1
            if (event.key >= Qt.Key_1 && event.key <= Qt.Key_7) pageIndex = event.key - Qt.Key_1
            if (pageIndex >= 0 && pageIndex < root.navItems.length) {
              root.selectView(root.navItems[pageIndex])
              event.accepted = true
              return
            }
          }
          if (event.key === Qt.Key_F && (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) === 0) {
            root.service.toggleFullscreen()
            event.accepted = true
            return
          }
          if (viewLoader.item && typeof viewLoader.item.handleKey === "function") {
            if (viewLoader.item.handleKey(event)) {
              event.accepted = true
              return
            }
          }
          if (event.key === Qt.Key_Space && (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier | Qt.ShiftModifier)) === 0) {
            root.service.toggle()
            event.accepted = true
          }
        }
      }

      Item {
        id: topBar
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: Style.space(16)
        anchors.leftMargin: Style.space(root.fullscreen ? 32 : 26)
        anchors.rightMargin: Style.space(root.fullscreen ? 32 : 26)
        height: Style.space(42)

        Row {
          id: brand
          anchors.left: parent.left
          anchors.verticalCenter: parent.verticalCenter
          spacing: Style.space(9)

          Text {
            textFormat: Text.PlainText
            text: "\u{F051F}"
            color: root.accentColor
            font.family: Style.font.family
            font.pixelSize: Style.font.title
            anchors.verticalCenter: parent.verticalCenter
          }
          Text {
            textFormat: Text.PlainText
            text: root.strings.t("app.wordmark")
            color: root.foreground
            font.family: root.uiFont
            font.pixelSize: Style.font.body
            font.bold: true
            font.letterSpacing: 2
            anchors.verticalCenter: parent.verticalCenter
          }
        }

        Item {
          id: navArea
          anchors.left: brand.right
          anchors.right: rightControls.left
          anchors.top: parent.top
          anchors.bottom: parent.bottom
          anchors.leftMargin: Style.space(10)
          anchors.rightMargin: Style.space(10)

          Row {
            id: navRow
            anchors.centerIn: parent
            spacing: Style.space(2)

            Repeater {
              model: root.navItems
              delegate: Item {
                required property string modelData
                readonly property bool active: root.view === modelData
                width: navLabel.implicitWidth + Style.space(18)
                height: Style.space(32)

                Text {
                  id: navLabel
                  anchors.centerIn: parent
                  textFormat: Text.PlainText
                  text: root.strings.t("nav." + modelData)
                  color: active ? root.accentColor : root.dimForeground
                  font.family: root.uiFont
                  font.pixelSize: Style.font.bodySmall
                  font.bold: active
                }
                Rectangle {
                  anchors.horizontalCenter: parent.horizontalCenter
                  anchors.bottom: parent.bottom
                  width: navLabel.implicitWidth
                  height: Math.max(1, Style.space(2))
                  radius: height / 2
                  color: root.accentColor
                  visible: active
                }
                MouseArea {
                  anchors.fill: parent
                  acceptedButtons: Qt.LeftButton
                  onClicked: root.selectView(modelData)
                }
              }
            }
          }
        }

        Row {
          id: rightControls
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          spacing: Style.space(10)

          Text {
            textFormat: Text.PlainText
            text: root.todayText
            color: root.dimForeground
            font.family: root.uiFont
            font.pixelSize: Style.font.caption
            anchors.verticalCenter: parent.verticalCenter
          }
          Button {
            focusable: false
            bordered: true
            fontFamily: root.uiFont
            text: root.fullscreen ? root.strings.t("action.exitFullscreen") : root.strings.t("action.fullscreen")
            fontSize: Style.font.caption
            foreground: root.foreground
            accent: root.accentColor
            onClicked: if (root.service) root.service.toggleFullscreen()
          }
          Button {
            focusable: false
            bordered: true
            fontFamily: root.uiFont
            text: root.strings.t("action.hide")
            fontSize: Style.font.caption
            foreground: root.foreground
            accent: root.accentColor
            onClicked: root.dismiss()
          }
        }
      }

      Loader {
        id: viewLoader
        anchors.top: topBar.bottom
        anchors.topMargin: Style.space(8)
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: shortcutsBar.top
        anchors.leftMargin: Style.space(root.fullscreen ? 32 : 26)
        anchors.rightMargin: Style.space(root.fullscreen ? 32 : 26)
        anchors.bottomMargin: Style.space(4)
        source: root.viewUrl
        asynchronous: false
        onLoaded: {
          if (item && "service" in item) item.service = root.service
          if (item && "returnFocus" in item) item.returnFocus = function() { root.restoreKeyboard() }
          if (item && item.refresh) item.refresh()
        }
      }

      Text {
        id: shortcutsBar
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: Style.space(root.fullscreen ? 32 : 26)
        anchors.rightMargin: Style.space(root.fullscreen ? 32 : 26)
        anchors.bottomMargin: Style.space(root.fullscreen ? 10 : 8)
        height: Style.space(18)
        verticalAlignment: Text.AlignVCenter
        horizontalAlignment: Text.AlignHCenter
        textFormat: Text.PlainText
        text: root.shortcutsText
        color: root.dimForeground
        font.family: root.uiFont
        font.pixelSize: Style.font.caption
        elide: Text.ElideRight
      }

      Connections {
        target: root
        function onServiceChanged() {
          if (viewLoader.item && "service" in viewLoader.item) viewLoader.item.service = root.service
        }
      }

      Connections {
        target: root.service
        function onCommittedChanged() {
          if (root.service && !root.service.committed && root.opened) {
            Qt.callLater(function() { if (keyCatcher) keyCatcher.forceActiveFocus() })
          }
        }
      }

      Connections {
        target: window
        function onContentRevealedChanged() {
          if (!window.contentRevealed || !root.opened) return
          Qt.callLater(function() {
            if (viewLoader.item && typeof viewLoader.item.focusEditor === "function") viewLoader.item.focusEditor()
            else if (keyCatcher) keyCatcher.forceActiveFocus()
          })
        }
      }

      Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: shortcutsBar.top
        anchors.bottomMargin: Style.space(4)
        width: Math.min(parent.width - Style.space(48), Style.space(720))
        height: Style.space(28)
        radius: Style.space(8)
        color: Qt.rgba(root.errorColor.r, root.errorColor.g, root.errorColor.b, 0.14)
        visible: root.bannerText.length > 0
        z: 5
        Text {
          anchors.centerIn: parent
          width: parent.width - Style.space(20)
          textFormat: Text.PlainText
          text: root.bannerText
          color: root.errorColor
          font.family: root.uiFont
          font.pixelSize: Style.font.bodySmall
          horizontalAlignment: Text.AlignHCenter
          elide: Text.ElideRight
        }
      }
    }
  }
}
