import QtQuick
import QtQuick.Window
import Quickshell
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "../Model.js" as Model
import "../components"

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
  property string accentError: ""
  property string appError: ""
  property string domainError: ""
  property bool accentDirty: false
  readonly property var state: service && service.state ? service.state : Model.defaultState(Date.now())
  readonly property var settings: state.settings
  readonly property bool hostsInstalled: service ? service.hostsInstalled === true : false
  readonly property bool hostsBusy: service ? service.hostsBusy === true : false
  readonly property string hostsStatus: service ? String(service.hostsStatus || "") : ""
  readonly property string hostsError: service ? String(service.hostsError || "") : ""
  readonly property var runningApps: service && service.runningApps ? service.runningApps : []
  readonly property var appearance: state.settings && state.settings.appearance ? state.settings.appearance : Model.defaultAppearance()
  readonly property var hostWindow: Window.window
  readonly property Item focusedItem: hostWindow ? hostWindow.activeFocusItem : null
  onFocusedItemChanged: Qt.callLater(view.ensureFocusVisible)
  readonly property color accentColor: service && service.accentColor ? service.accentColor : Commons.Color.accent
  readonly property color dimForeground: service && service.dimForeground ? service.dimForeground : Qt.rgba(view.foreground.r, view.foreground.g, view.foreground.b, 0.62)
  readonly property color panelFill: service && service.panelFill ? service.panelFill : Qt.rgba(view.foreground.r, view.foreground.g, view.foreground.b, 0.045)
  readonly property color panelBorder: service && service.panelBorder ? service.panelBorder : Qt.rgba(view.foreground.r, view.foreground.g, view.foreground.b, 0.16)
  function shellQuote(value) {
    return "'" + String(value || "").replace(/'/g, "'\\''") + "'"
  }
  readonly property string installCommand: "sudo install -o root -g root -m 755 "
    + shellQuote(service ? service.hostsSourcePath : "")
    + " " + shellQuote(service ? service.hostsInstalledPath : "/usr/local/bin/omafocus-hosts")
  readonly property string statePathDisplay: {
    var base = Quickshell.env("XDG_STATE_HOME") || ""
    if (!base || base.charAt(0) !== "/") base = (Quickshell.env("HOME") || "~") + "/.local/state"
    return base.replace(/\/$/, "") + "/omafocus/state.json"
  }

  property var strings: Commons.Translations { directory: Qt.resolvedUrl("../i18n") }
  property string appDraft: ""
  property string domainDraft: ""

  function refresh() {
    if (view.service && view.service.refreshHosts) view.service.refreshHosts()
  }
  function setDnd(v) { if (view.service) view.service.setDnd(v) }
  function setBreakOverlay(v) { if (view.service) view.service.setBreakOverlay(v) }
  function setNotify(v) { if (view.service) view.service.setNotify(v) }
  function setAutoStartAudio(v) { if (view.service) view.service.setAutoStartAudio(v) }
  function setCueSounds(v) { if (view.service) view.service.setCueSounds(v) }
  function setCueVolume(v) { if (view.service) view.service.setCueVolume(v) }
  function setDailyGoal(sec) { if (view.service) view.service.setDailyGoal(sec) }
  function setGoalHours(v) {
    if (!view.service) return
    var minutes = Math.floor((view.settings.dailyGoalSec % 3600) / 60)
    view.service.setDailyGoal(Math.max(0, Math.floor(v)) * 3600 + minutes * 60)
  }
  function setGoalMinutes(v) {
    if (!view.service) return
    var hours = Math.floor(view.settings.dailyGoalSec / 3600)
    view.service.setDailyGoal(hours * 3600 + Math.max(0, Math.min(59, Math.floor(v))) * 60)
  }
  function setDayResetHours(v) {
    if (!view.service) return
    var minutes = view.settings.dayResetMin % 60
    view.service.setDayResetMin(Math.max(0, Math.min(23, Math.floor(v))) * 60 + minutes)
  }
  function setDayResetMinutes(v) {
    if (!view.service) return
    var hours = Math.floor(view.settings.dayResetMin / 60)
    view.service.setDayResetMin(hours * 60 + Math.max(0, Math.min(59, Math.floor(v))))
  }
  function setSiteBlock(v) { if (view.service) view.service.setSiteBlock(v) }
  function setAccent(role) {
    if (!view.service) return
    if (role === "custom") {
      var clean = Model.normalizeHexColor(String(customAccentInput.text || "").trim())
      if (!clean) clean = Model.normalizeHexColor(view.appearance.customAccent)
      if (!clean) {
        view.accentDirty = true
        view.accentError = view.strings.t("settings.accentInvalid")
        if (customAccentInput) customAccentInput.forceActiveFocus()
        return
      }
      view.accentError = ""
      view.accentDirty = false
      if (customAccentInput) customAccentInput.text = clean
      view.service.setAppearanceValue("customAccent", clean)
    }
    view.accentError = ""
    view.service.setAppearanceValue("accent", role)
  }
  function applyCustomAccent() {
    var raw = String(customAccentInput.text || "").trim()
    var clean = Model.normalizeHexColor(raw)
    if (clean === "") {
      view.accentDirty = true
      view.accentError = view.strings.t("settings.accentInvalid")
      return
    }
    view.accentError = ""
    view.accentDirty = false
    if (customAccentInput.activeFocus) customAccentInput.text = clean
    if (view.service) {
      view.service.setAppearanceValue("customAccent", clean)
      view.service.setAppearanceValue("accent", "custom")
    }
    if (view.returnFocus) view.returnFocus()
  }
  function setAppearanceValue(key, value) { if (view.service) view.service.setAppearanceValue(key, value) }
  function resetAppearance() {
    if (view.service) view.service.resetAppearance()
    view.accentError = ""
    view.accentDirty = false
  }
  function ensureFocusVisible() {
    var item = view.focusedItem
    if (!item || !settingsFlick || settingsFlick.height <= 0) return
    var p = item
    var inside = false
    while (p) {
      if (p === settingsFlick) { inside = true; break }
      p = p.parent
    }
    if (!inside) return
    var pos = item.mapToItem(settingsColumn, 0, 0)
    if (!pos) return
    var top = pos.y
    var h = item.height > 0 && isFinite(item.height) ? item.height : Style.space(28)
    var bottom = top + h
    var viewTop = settingsFlick.contentY
    var viewH = settingsFlick.height
    var maxY = Math.max(0, settingsFlick.contentHeight - viewH)
    if (top < viewTop + Style.space(6)) {
      settingsFlick.contentY = Math.max(0, Math.min(maxY, top - Style.space(10)))
    } else if (bottom > viewTop + viewH - Style.space(6)) {
      settingsFlick.contentY = Math.max(0, Math.min(maxY, bottom - viewH + Style.space(10)))
    }
  }
  function handleKey(event) {
    if ((event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) !== 0) return false
    if (event.key === Qt.Key_Up) {
      settingsFlick.contentY = Math.max(0, settingsFlick.contentY - Style.space(150))
      return true
    }
    if (event.key === Qt.Key_Down) {
      var maxY = Math.max(0, settingsFlick.contentHeight - settingsFlick.height)
      settingsFlick.contentY = Math.min(maxY, settingsFlick.contentY + Style.space(150))
      return true
    }
    if (event.key === Qt.Key_PageUp) { settingsFlick.contentY = 0; return true }
    if (event.key === Qt.Key_PageDown) {
      var maxY2 = Math.max(0, settingsFlick.contentHeight - settingsFlick.height)
      settingsFlick.contentY = Math.min(maxY2, settingsFlick.contentY + settingsFlick.height * 0.9)
      return true
    }
    return false
  }
  function addApp() {
    if (!view.service) return
    var value = String(appInput.text || "").trim()
    if (value === "") return
    var clean = Model.sanitizeApp(value)
    if (!clean) {
      view.appError = view.strings.t("settings.appInvalid")
      return
    }
    var list = view.settings.blockedApps || []
    for (var i = 0; i < list.length; i++) {
      if (String(list[i]).toLowerCase() === clean.toLowerCase()) {
        view.appError = view.strings.t("settings.appDuplicate")
        return
      }
    }
    if (list.length >= Model.MAX_APPS) {
      view.appError = view.strings.t("settings.appLimit")
      return
    }
    view.appError = ""
    view.service.addBlockedApp(clean)
    appInput.text = ""
    appInput.focus = false
    if (view.returnFocus) view.returnFocus()
  }
  function addDomain() {
    if (!view.service) return
    var value = String(domainInput.text || "").trim()
    if (value === "") return
    var clean = Model.sanitizeDomain(value)
    if (!clean) {
      view.domainError = view.strings.t("settings.domainInvalid")
      return
    }
    var list = view.settings.blockedDomains || []
    if (list.indexOf(clean) !== -1) {
      view.domainError = view.strings.t("settings.domainDuplicate")
      return
    }
    if (list.length >= Model.MAX_DOMAINS) {
      view.domainError = view.strings.t("settings.domainLimit")
      return
    }
    view.domainError = ""
    view.service.addBlockedDomain(clean)
    domainInput.text = ""
    domainInput.focus = false
    if (view.returnFocus) view.returnFocus()
  }

  Flickable {
    id: settingsFlick
    anchors.fill: parent
    clip: true
    contentWidth: width
    contentHeight: settingsColumn.height + Style.space(24)
    boundsBehavior: Flickable.StopAtBounds
    flickableDirection: Flickable.VerticalFlick
    interactive: contentHeight > height

    WheelScroll {
      flickable: settingsFlick
      stepHeight: Style.space(90)
    }

    Column {
      id: settingsColumn
      width: parent.width
      spacing: Style.space(14)

      Text {
        textFormat: Text.PlainText
        text: view.strings.t("settings.title")
        color: view.foreground
        font.family: view.uiFont
        font.pixelSize: Style.font.title
        font.bold: true
      }

      // Focus preferences
      Column {
        width: parent.width
        spacing: Style.space(8)
        Text {
          textFormat: Text.PlainText
          text: view.strings.t("settings.focus")
          color: view.dimForeground
          font.family: view.uiFont
          font.pixelSize: Style.font.bodySmall
          font.letterSpacing: 1
        }
        Row {
          spacing: Style.space(8)
          Button {
            fontFamily: view.uiFont
            focusable: true
            bordered: true
            selected: view.settings.dnd === true
            text: view.strings.t("settings.dnd")
            fontSize: Style.font.bodySmall
            foreground: view.settings.dnd ? view.accentColor : view.foreground
            accent: view.accentColor
            onClicked: view.setDnd(!view.settings.dnd)
          }
          Button {
            fontFamily: view.uiFont
            focusable: true
            bordered: true
            selected: view.settings.breakOverlay === true
            text: view.strings.t("settings.breakOverlay")
            fontSize: Style.font.bodySmall
            foreground: view.settings.breakOverlay ? view.accentColor : view.foreground
            accent: view.accentColor
            onClicked: view.setBreakOverlay(!view.settings.breakOverlay)
          }
          Button {
            fontFamily: view.uiFont
            focusable: true
            bordered: true
            selected: view.settings.notify === true
            text: view.strings.t("settings.notify")
            fontSize: Style.font.bodySmall
            foreground: view.settings.notify ? view.accentColor : view.foreground
            accent: view.accentColor
            onClicked: view.setNotify(!view.settings.notify)
          }
        }
        Row {
          spacing: Style.space(14)

          Text {
            textFormat: Text.PlainText
            text: view.strings.t("settings.goal")
            color: view.dimForeground
            font.family: view.uiFont
            font.pixelSize: Style.font.bodySmall
            anchors.verticalCenter: parent.verticalCenter
          }
          NumberField {
            id: goalHoursField
            foreground: view.foreground
            accent: view.accentColor
            fontFamily: view.uiFont
            label: view.strings.t("settings.goalHours")
            value: Math.floor(view.settings.dailyGoalSec / 3600)
            from: 0
            to: 12
            stepSize: 1
            fontSize: Style.font.bodySmall
            field.activeFocusOnTab: true
            onModified: function(v) { view.setGoalHours(v) }
          }
          NumberField {
            id: goalMinutesField
            foreground: view.foreground
            accent: view.accentColor
            fontFamily: view.uiFont
            label: view.strings.t("settings.goalMinutes")
            value: Math.floor((view.settings.dailyGoalSec % 3600) / 60)
            from: 0
            to: 59
            stepSize: 5
            fontSize: Style.font.bodySmall
            field.activeFocusOnTab: true
            onModified: function(v) { view.setGoalMinutes(v) }
          }
        }
        Row {
          spacing: Style.space(14)

          Text {
            textFormat: Text.PlainText
            text: view.strings.t("settings.dayReset")
            color: view.dimForeground
            font.family: view.uiFont
            font.pixelSize: Style.font.bodySmall
            anchors.verticalCenter: parent.verticalCenter
          }
          NumberField {
            id: resetHoursField
            foreground: view.foreground
            accent: view.accentColor
            fontFamily: view.uiFont
            label: view.strings.t("settings.goalHours")
            value: Math.floor(view.settings.dayResetMin / 60)
            from: 0
            to: 23
            stepSize: 1
            fontSize: Style.font.bodySmall
            field.activeFocusOnTab: true
            onModified: function(v) { view.setDayResetHours(v) }
          }
          NumberField {
            id: resetMinutesField
            foreground: view.foreground
            accent: view.accentColor
            fontFamily: view.uiFont
            label: view.strings.t("settings.goalMinutes")
            value: view.settings.dayResetMin % 60
            from: 0
            to: 59
            stepSize: 5
            fontSize: Style.font.bodySmall
            field.activeFocusOnTab: true
            onModified: function(v) { view.setDayResetMinutes(v) }
          }
        }
        Text {
          width: parent.width
          textFormat: Text.PlainText
          text: view.strings.t("settings.dayResetHint")
          color: view.dimForeground
          font.family: view.uiFont
          font.pixelSize: Style.font.caption
          wrapMode: Text.WordWrap
        }
      }

      // Appearance / theme
      Column {
        width: parent.width
        spacing: Style.space(8)
        Text {
          textFormat: Text.PlainText
          text: view.strings.t("settings.appearance")
          color: view.dimForeground
          font.family: view.uiFont
          font.pixelSize: Style.font.bodySmall
          font.letterSpacing: 1
        }
        Row {
          spacing: Style.space(8)
          Text {
            textFormat: Text.PlainText
            text: view.strings.t("settings.theme")
            color: view.dimForeground
            font.family: view.uiFont
            font.pixelSize: Style.font.bodySmall
            anchors.verticalCenter: parent.verticalCenter
          }
          Repeater {
            model: [
              { id: "omarchy", key: "settings.theme.omarchy" },
              { id: "liquid-glass", key: "settings.theme.liquidGlass" }
            ]
            Button {
              fontFamily: view.uiFont
              required property var modelData
              focusable: true
              bordered: true
              selected: view.appearance.theme === modelData.id
              text: view.strings.t(modelData.key)
              fontSize: Style.font.caption
              foreground: view.appearance.theme === modelData.id ? view.accentColor : view.foreground
              accent: view.accentColor
              onClicked: view.setAppearanceValue("theme", modelData.id)
            }
          }
        }
        Row {
          spacing: Style.space(8)
          Text {
            textFormat: Text.PlainText
            text: view.strings.t("settings.accent")
            color: view.dimForeground
            font.family: view.uiFont
            font.pixelSize: Style.font.bodySmall
            anchors.verticalCenter: parent.verticalCenter
          }
          Repeater {
            model: ["theme", "warning", "urgent", "custom"]
            Button {
              fontFamily: view.uiFont
              required property string modelData
              focusable: true
              bordered: true
              selected: view.appearance.accent === modelData
              text: view.strings.t("settings.accent." + modelData)
              fontSize: Style.font.caption
              foreground: view.appearance.accent === modelData ? view.accentColor : view.foreground
              accent: view.accentColor
              onClicked: view.setAccent(modelData)
            }
          }
        }
        Row {
          spacing: Style.space(8)
          Rectangle {
            width: Style.space(150)
            height: Style.space(34)
            radius: Style.space(8)
            color: view.panelFill
            border.width: Math.max(1, Style.space(1))
            border.color: customAccentInput.activeFocus ? view.accentColor : view.panelBorder
            Text {
              anchors.left: parent.left
              anchors.leftMargin: Style.space(10)
              anchors.right: parent.right
              anchors.rightMargin: Style.space(10)
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: view.strings.t("settings.customAccent")
              visible: customAccentInput.text.length === 0
              elide: Text.ElideRight
              color: Qt.rgba(view.foreground.r, view.foreground.g, view.foreground.b, 0.42)
              font.family: view.uiFont
              font.pixelSize: Style.font.caption
            }
            TextInput {
              id: customAccentInput
              objectName: "settingsCustomAccentInput"
              anchors.fill: parent
              anchors.leftMargin: Style.space(10)
              anchors.rightMargin: Style.space(10)
              verticalAlignment: TextInput.AlignVCenter
              color: view.foreground
              selectionColor: view.accentColor
              selectedTextColor: view.selectionTextColor
              font.family: view.uiFont
              font.pixelSize: Style.font.caption
              maximumLength: 7
              clip: true
              activeFocusOnTab: true
              text: view.appearance.customAccent
              onTextEdited: {
                view.accentError = ""
                view.accentDirty = true
              }
              onActiveFocusChanged: if (activeFocus) selectAll()
              onAccepted: view.applyCustomAccent()
              Keys.onEscapePressed: function(event) {
                event.accepted = true
                view.accentDirty = false
                customAccentInput.focus = false
                if (view.returnFocus) view.returnFocus()
              }
              Binding {
                target: customAccentInput
                property: "text"
                value: view.appearance.customAccent
                when: !customAccentInput.activeFocus && !view.accentDirty
              }
            }
          }
          Button {
            fontFamily: view.uiFont
            focusable: true
            bordered: true
            text: view.strings.t("action.save")
            fontSize: Style.font.caption
            foreground: view.accentColor
            accent: view.accentColor
            onClicked: view.applyCustomAccent()
          }
          Text {
            visible: view.accentError.length > 0
            textFormat: Text.PlainText
            text: view.accentError
            color: view.urgentColor
            font.family: view.uiFont
            font.pixelSize: Style.font.caption
            anchors.verticalCenter: parent.verticalCenter
          }
        }
        ValueSlider {
          width: Math.min(parent.width, Style.space(480))
          label: view.strings.t("settings.glow")
          value: view.appearance.glow
          foreground: view.foreground
          fontFamily: view.uiFont
          accentColor: view.accentColor
          onMoved: function(v) { view.setAppearanceValue("glow", v) }
        }
        ValueSlider {
          width: Math.min(parent.width, Style.space(480))
          label: view.strings.t("settings.opacity")
          value: view.appearance.opacity
          foreground: view.foreground
          fontFamily: view.uiFont
          from: 55
          to: 100
          accentColor: view.accentColor
          onMoved: function(v) { view.setAppearanceValue("opacity", v) }
        }
        ValueSlider {
          width: Math.min(parent.width, Style.space(480))
          label: view.strings.t("settings.eqIntensity")
          value: view.appearance.eqIntensity
          foreground: view.foreground
          fontFamily: view.uiFont
          accentColor: view.accentColor
          onMoved: function(v) { view.setAppearanceValue("eqIntensity", v) }
        }
        Row {
          spacing: Style.space(8)
          Button {
            fontFamily: view.uiFont
            focusable: true
            bordered: true
            selected: view.appearance.eqVisualizer !== false
            text: view.strings.t("settings.eqVisualizer")
            fontSize: Style.font.bodySmall
            foreground: view.appearance.eqVisualizer !== false ? view.accentColor : view.foreground
            accent: view.accentColor
            onClicked: view.setAppearanceValue("eqVisualizer", view.appearance.eqVisualizer === false)
          }
          Button {
            fontFamily: view.uiFont
            focusable: true
            bordered: true
            text: view.strings.t("settings.resetAppearance")
            fontSize: Style.font.caption
            foreground: view.foreground
            accent: view.accentColor
            onClicked: view.resetAppearance()
          }
        }
        Text {
          width: parent.width
          textFormat: Text.PlainText
          text: view.strings.t("settings.appearanceHint")
          color: view.dimForeground
          font.family: view.uiFont
          font.pixelSize: Style.font.caption
          wrapMode: Text.WordWrap
        }
      }

      // Ambient preferences
      Column {
        width: parent.width
        spacing: Style.space(8)
        Text {
          textFormat: Text.PlainText
          text: view.strings.t("settings.sounds")
          color: view.dimForeground
          font.family: view.uiFont
          font.pixelSize: Style.font.bodySmall
          font.letterSpacing: 1
        }
        Row {
          spacing: Style.space(8)
          Button {
            fontFamily: view.uiFont
            focusable: true
            bordered: true
            selected: view.settings.autoStartAudio === true
            text: view.strings.t("settings.audioAuto")
            fontSize: Style.font.bodySmall
            foreground: view.settings.autoStartAudio ? view.accentColor : view.foreground
            accent: view.accentColor
            onClicked: view.setAutoStartAudio(!view.settings.autoStartAudio)
          }
          Button {
            fontFamily: view.uiFont
            focusable: true
            bordered: true
            text: view.strings.t("action.stopAll")
            fontSize: Style.font.bodySmall
            foreground: view.foreground
            accent: view.accentColor
            onClicked: if (view.service) view.service.stopAllAudio()
          }
        }
      }

      // Interface cue sounds
      Column {
        width: parent.width
        spacing: Style.space(8)
        Text {
          textFormat: Text.PlainText
          text: view.strings.t("settings.cues")
          color: view.dimForeground
          font.family: view.uiFont
          font.pixelSize: Style.font.bodySmall
          font.letterSpacing: 1
        }
        Row {
          spacing: Style.space(8)
          Button {
            fontFamily: view.uiFont
            focusable: true
            bordered: true
            selected: view.settings.cueSounds !== false
            text: view.strings.t("settings.cueSounds")
            fontSize: Style.font.bodySmall
            foreground: view.settings.cueSounds !== false ? view.accentColor : view.foreground
            accent: view.accentColor
            onClicked: view.setCueSounds(view.settings.cueSounds === false)
          }
        }
        ValueSlider {
          width: Math.min(parent.width, Style.space(480))
          label: view.strings.t("settings.cueVolume")
          value: view.settings.cueVolume !== undefined ? Number(view.settings.cueVolume) : 50
          foreground: view.foreground
          fontFamily: view.uiFont
          accentColor: view.accentColor
          from: 0
          to: 100
          onMoved: function(v) { view.setCueVolume(v) }
        }
        Text {
          width: parent.width
          textFormat: Text.PlainText
          text: view.strings.t("settings.cuesHint")
          color: view.dimForeground
          font.family: view.uiFont
          font.pixelSize: Style.font.caption
          wrapMode: Text.WordWrap
        }
      }

      // App blocking
      Rectangle {
        width: parent.width
        height: appSection.height + Style.space(32)
        radius: Style.cornerRadius
        color: view.panelFill
        border.width: Math.max(1, Style.space(1))
        border.color: view.panelBorder

        Column {
          id: appSection
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          anchors.margins: Style.space(16)
          spacing: Style.space(8)

          Text {
            textFormat: Text.PlainText
            text: view.strings.t("settings.apps")
            color: view.foreground
            font.family: view.uiFont
            font.pixelSize: Style.font.title
            font.bold: true
          }
          Text {
            width: parent.width
            textFormat: Text.PlainText
            text: view.strings.t("settings.appsHint")
            color: view.dimForeground
            font.family: view.uiFont
            font.pixelSize: Style.font.caption
            wrapMode: Text.WordWrap
          }

          Row {
            width: parent.width
            spacing: Style.space(8)
            Rectangle {
              width: Math.max(Style.space(180), parent.width - addAppButton.width - Style.space(8))
              height: Style.space(38)
              radius: Style.cornerRadius
              color: view.panelFill
              border.width: Math.max(1, Style.space(1))
              border.color: appInput.activeFocus ? view.accentColor : view.panelBorder
              Text {
                anchors.left: parent.left
                anchors.leftMargin: Style.space(10)
                anchors.right: parent.right
                anchors.rightMargin: Style.space(10)
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                text: view.strings.t("settings.appInput")
                visible: appInput.text.length === 0
                elide: Text.ElideRight
                color: Qt.rgba(view.foreground.r, view.foreground.g, view.foreground.b, 0.42)
                font.family: view.uiFont
                font.pixelSize: Style.font.bodySmall
              }
              TextInput {
                id: appInput
                objectName: "settingsAppInput"
                anchors.fill: parent
                anchors.leftMargin: Style.space(10)
                anchors.rightMargin: Style.space(10)
                verticalAlignment: TextInput.AlignVCenter
                color: view.foreground
                selectionColor: view.accentColor
                selectedTextColor: view.selectionTextColor
                font.family: view.uiFont
                font.pixelSize: Style.font.bodySmall
                maximumLength: 120
                clip: true
                activeFocusOnTab: true
                onTextEdited: view.appError = ""
                onActiveFocusChanged: if (activeFocus) selectAll()
                onAccepted: view.addApp()
                Keys.onEscapePressed: function(event) {
                  event.accepted = true
                  appInput.focus = false
                  if (view.returnFocus) view.returnFocus()
                }
              }
            }
            Button {
              fontFamily: view.uiFont
              id: addAppButton
              focusable: true
              bordered: true
              text: view.strings.t("action.add")
              fontSize: Style.font.bodySmall
              enabled: String(appInput.text || "").trim().length > 0
              foreground: view.accentColor
              accent: view.accentColor
              onClicked: view.addApp()
            }
          }
          Text {
            width: parent.width
            visible: view.appError.length > 0
            textFormat: Text.PlainText
            text: view.appError
            color: view.urgentColor
            font.family: view.uiFont
            font.pixelSize: Style.font.caption
            wrapMode: Text.WordWrap
          }

          Flow {
            width: parent.width
            spacing: Style.space(6)
            Repeater {
              model: view.settings.blockedApps
              Rectangle {
                required property string modelData
                width: blockedAppRow.implicitWidth + Style.space(14)
                height: Style.space(30)
                radius: height / 2
                color: Qt.rgba(view.accentColor.r, view.accentColor.g, view.accentColor.b, 0.14)
                Row {
                  id: blockedAppRow
                  anchors.centerIn: parent
                  spacing: Style.space(6)
                  Text {
                    textFormat: Text.PlainText
                    text: modelData
                    color: view.foreground
                    font.family: view.uiFont
                    font.pixelSize: Style.font.caption
                  }
                  Rectangle {
                    width: Style.space(22)
                    height: Style.space(22)
                    radius: width / 2
                    color: view.panelFill
                    border.width: appRemoveMouse.activeFocus ? Math.max(1, Style.space(1)) : 0
                    border.color: view.accentColor
                    Text {
                      anchors.centerIn: parent
                      textFormat: Text.PlainText
                      text: "x"
                      color: view.dimForeground
                      font.family: view.uiFont
                      font.pixelSize: Style.font.caption
                    }
                    MouseArea {
                      id: appRemoveMouse
                      anchors.fill: parent
                      activeFocusOnTab: true
                      onClicked: if (view.service) view.service.removeBlockedApp(modelData)
                      Keys.onPressed: function(event) {
                        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter
                            || event.key === Qt.Key_Space || event.key === Qt.Key_Delete) {
                          if (view.service) view.service.removeBlockedApp(modelData)
                          event.accepted = true
                        } else if (event.key === Qt.Key_Escape) {
                          appRemoveMouse.focus = false
                          if (view.returnFocus) view.returnFocus()
                          event.accepted = true
                        }
                      }
                    }
                  }
                }
              }
            }
          }
          Text {
            textFormat: Text.PlainText
            visible: !view.settings.blockedApps || view.settings.blockedApps.length === 0
            text: view.strings.t("settings.appsEmpty")
            color: view.dimForeground
            font.family: view.uiFont
            font.pixelSize: Style.font.caption
          }

          Text {
            textFormat: Text.PlainText
            text: view.strings.t("settings.runningApps")
            color: view.dimForeground
            font.family: view.uiFont
            font.pixelSize: Style.font.caption
          }
          Flow {
            width: parent.width
            spacing: Style.space(6)
            Repeater {
              model: view.runningApps
              Rectangle {
                required property string modelData
                width: runningAppText.implicitWidth + Style.space(16)
                height: Style.space(28)
                radius: height / 2
                color: view.panelFill
                border.width: Math.max(1, Style.space(1))
                border.color: view.panelBorder
                Text {
                  id: runningAppText
                  anchors.centerIn: parent
                  textFormat: Text.PlainText
                  text: modelData
                  color: view.foreground
                  font.family: view.uiFont
                  font.pixelSize: Style.font.caption
                }
                MouseArea {
                  anchors.fill: parent
                  onClicked: if (view.service) view.service.addBlockedApp(modelData)
                }
              }
            }
          }
          Text {
            textFormat: Text.PlainText
            visible: view.runningApps.length === 0
            text: view.strings.t("settings.runningAppsEmpty")
            color: view.dimForeground
            font.family: view.uiFont
            font.pixelSize: Style.font.caption
          }
        }
      }

      // Site blocking
      Rectangle {
        width: parent.width
        height: sitesSection.height + Style.space(32)
        radius: Style.cornerRadius
        color: view.panelFill
        border.width: Math.max(1, Style.space(1))
        border.color: view.panelBorder

        Column {
          id: sitesSection
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          anchors.margins: Style.space(16)
          spacing: Style.space(8)

          Row {
            spacing: Style.space(10)
            Text {
              textFormat: Text.PlainText
              text: view.strings.t("settings.sites")
              color: view.foreground
              font.family: view.uiFont
              font.pixelSize: Style.font.title
              font.bold: true
              anchors.verticalCenter: parent.verticalCenter
            }
            Button {
              fontFamily: view.uiFont
              focusable: true
              bordered: true
              selected: view.settings.siteBlock === true
              text: view.strings.t("settings.sitesToggle")
              fontSize: Style.font.bodySmall
              foreground: view.settings.siteBlock ? view.accentColor : view.foreground
              accent: view.accentColor
              onClicked: view.setSiteBlock(!view.settings.siteBlock)
            }
            Button {
              fontFamily: view.uiFont
              focusable: true
              bordered: true
              text: view.strings.t("settings.refreshHelper")
              fontSize: Style.font.bodySmall
              foreground: view.foreground
              accent: view.accentColor
              onClicked: view.refresh()
            }
          }
          Text {
            width: parent.width
            textFormat: Text.PlainText
            text: view.strings.t("settings.sitesHint")
            color: view.dimForeground
            font.family: view.uiFont
            font.pixelSize: Style.font.caption
            wrapMode: Text.WordWrap
          }
          Text {
            width: parent.width
            textFormat: Text.PlainText
            text: view.hostsInstalled ? view.strings.t("settings.helperReady")
              : view.strings.t("settings.helperMissing")
            color: view.hostsInstalled ? view.accentColor : view.warningColor
            font.family: view.uiFont
            font.pixelSize: Style.font.bodySmall
            wrapMode: Text.WordWrap
          }
          Text {
            width: parent.width
            visible: !view.hostsInstalled
            textFormat: Text.PlainText
            text: view.installCommand
            color: view.foreground
            font.family: view.uiFont
            font.pixelSize: Style.font.caption
            wrapMode: Text.WrapAnywhere
          }
          Text {
            width: parent.width
            visible: view.hostsError.length > 0
            textFormat: Text.PlainText
            text: view.strings.t("settings.helperError").arg(view.hostsError)
            color: view.urgentColor
            font.family: view.uiFont
            font.pixelSize: Style.font.caption
            wrapMode: Text.WordWrap
          }

          Row {
            width: parent.width
            spacing: Style.space(8)
            Rectangle {
              width: Math.max(Style.space(180), parent.width - addDomainButton.width - Style.space(8))
              height: Style.space(38)
              radius: Style.cornerRadius
              color: view.panelFill
              border.width: Math.max(1, Style.space(1))
              border.color: domainInput.activeFocus ? view.accentColor : view.panelBorder
              Text {
                anchors.left: parent.left
                anchors.leftMargin: Style.space(10)
                anchors.right: parent.right
                anchors.rightMargin: Style.space(10)
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                text: view.strings.t("settings.domainInput")
                visible: domainInput.text.length === 0
                elide: Text.ElideRight
                color: Qt.rgba(view.foreground.r, view.foreground.g, view.foreground.b, 0.42)
                font.family: view.uiFont
                font.pixelSize: Style.font.bodySmall
              }
              TextInput {
                id: domainInput
                objectName: "settingsDomainInput"
                anchors.fill: parent
                anchors.leftMargin: Style.space(10)
                anchors.rightMargin: Style.space(10)
                verticalAlignment: TextInput.AlignVCenter
                color: view.foreground
                selectionColor: view.accentColor
                selectedTextColor: view.selectionTextColor
                font.family: view.uiFont
                font.pixelSize: Style.font.bodySmall
                maximumLength: 253
                clip: true
                activeFocusOnTab: true
                onTextEdited: view.domainError = ""
                onActiveFocusChanged: if (activeFocus) selectAll()
                onAccepted: view.addDomain()
                Keys.onEscapePressed: function(event) {
                  event.accepted = true
                  domainInput.focus = false
                  if (view.returnFocus) view.returnFocus()
                }
              }
            }
            Button {
              fontFamily: view.uiFont
              id: addDomainButton
              focusable: true
              bordered: true
              text: view.strings.t("action.add")
              fontSize: Style.font.bodySmall
              enabled: String(domainInput.text || "").trim().length > 0
              foreground: view.accentColor
              accent: view.accentColor
              onClicked: view.addDomain()
            }
          }

          Text {
            width: parent.width
            visible: view.domainError.length > 0
            textFormat: Text.PlainText
            text: view.domainError
            color: view.urgentColor
            font.family: view.uiFont
            font.pixelSize: Style.font.caption
            wrapMode: Text.WordWrap
          }
          Flow {
            width: parent.width
            spacing: Style.space(6)
            Repeater {
              model: view.settings.blockedDomains
              Rectangle {
                required property string modelData
                width: domainRow.implicitWidth + Style.space(14)
                height: Style.space(30)
                radius: height / 2
                color: view.panelFill
                border.width: Math.max(1, Style.space(1))
                border.color: view.panelBorder
                Row {
                  id: domainRow
                  anchors.centerIn: parent
                  spacing: Style.space(6)
                  Text {
                    textFormat: Text.PlainText
                    text: modelData
                    color: view.foreground
                    font.family: view.uiFont
                    font.pixelSize: Style.font.caption
                  }
                  Rectangle {
                    width: Style.space(22)
                    height: Style.space(22)
                    radius: width / 2
                    color: view.panelFill
                    border.width: domainRemoveMouse.activeFocus ? Math.max(1, Style.space(1)) : 0
                    border.color: view.accentColor
                    Text {
                      anchors.centerIn: parent
                      textFormat: Text.PlainText
                      text: "x"
                      color: view.dimForeground
                      font.family: view.uiFont
                      font.pixelSize: Style.font.caption
                    }
                    MouseArea {
                      id: domainRemoveMouse
                      anchors.fill: parent
                      activeFocusOnTab: true
                      onClicked: if (view.service) view.service.removeBlockedDomain(modelData)
                      Keys.onPressed: function(event) {
                        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter
                            || event.key === Qt.Key_Space || event.key === Qt.Key_Delete) {
                          if (view.service) view.service.removeBlockedDomain(modelData)
                          event.accepted = true
                        } else if (event.key === Qt.Key_Escape) {
                          domainRemoveMouse.focus = false
                          if (view.returnFocus) view.returnFocus()
                          event.accepted = true
                        }
                      }
                    }
                  }
                }
              }
            }
          }
          Text {
            textFormat: Text.PlainText
            visible: !view.settings.blockedDomains || view.settings.blockedDomains.length === 0
            text: view.strings.t("settings.domainsEmpty")
            color: view.dimForeground
            font.family: view.uiFont
            font.pixelSize: Style.font.caption
          }
        }
      }

      // Storage + about
      Column {
        width: parent.width
        spacing: Style.space(5)
        Text {
          textFormat: Text.PlainText
          text: view.strings.t("settings.storage")
          color: view.dimForeground
          font.family: view.uiFont
          font.pixelSize: Style.font.bodySmall
          font.letterSpacing: 1
        }
        Text {
          textFormat: Text.PlainText
          text: view.strings.t("settings.statePath").arg(view.statePathDisplay)
          color: view.dimForeground
          font.family: view.uiFont
          font.pixelSize: Style.font.caption
        }
        Text {
          width: parent.width
          textFormat: Text.PlainText
          text: view.service && view.service.storageHealthy ? view.strings.t("settings.storageHealthy")
            : view.strings.t("settings.storageError").arg(view.service && view.service.errorText ? view.service.errorText : "")
          color: view.service && view.service.storageHealthy ? view.dimForeground : view.urgentColor
          font.family: view.uiFont
          font.pixelSize: Style.font.caption
          wrapMode: Text.WordWrap
        }
        Text {
          width: parent.width
          textFormat: Text.PlainText
          visible: view.service && view.service.saveError && view.service.saveError.length > 0
          text: view.strings.t("settings.saveError").arg(view.service ? view.service.saveError : "")
          color: view.urgentColor
          font.family: view.uiFont
          font.pixelSize: Style.font.caption
          wrapMode: Text.WordWrap
        }
        Text {
          width: parent.width
          textFormat: Text.PlainText
          text: view.strings.t("settings.about")
          color: view.dimForeground
          font.family: view.uiFont
          font.pixelSize: Style.font.caption
          wrapMode: Text.WordWrap
        }
      }
    }
  }
}
