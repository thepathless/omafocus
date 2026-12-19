import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "../Model.js" as Model

// Private local-first Journal: one Markdown day file under ~/Documents/Journal,
// calm editor, timeline, Omarchy dictation backend and background OpenCode
// extraction/profile synthesis. All I/O lives in JournalController/helper.
Item {
  id: view
  objectName: "journalView"
  property var service: null
  property var returnFocus: null
  readonly property var journal: service && service.journal ? service.journal : null
  readonly property bool glass: service ? service.liquidGlass === true : false
  readonly property color foreground: service && service.themeForeground ? service.themeForeground : Commons.Color.foreground
  readonly property color dimForeground: service && service.dimForeground ? service.dimForeground : Qt.rgba(view.foreground.r, view.foreground.g, view.foreground.b, 0.60)
  readonly property color faintForeground: service && service.faintForeground ? service.faintForeground : Qt.rgba(view.foreground.r, view.foreground.g, view.foreground.b, 0.14)
  readonly property color panelFill: service && service.panelFill ? service.panelFill : Qt.rgba(view.foreground.r, view.foreground.g, view.foreground.b, 0.04)
  readonly property color panelBorder: service && service.panelBorder ? service.panelBorder : Qt.rgba(view.foreground.r, view.foreground.g, view.foreground.b, 0.14)
  readonly property color accentColor: service && service.accentColor ? service.accentColor : Commons.Color.accent
  readonly property color urgentColor: service && service.urgentColor ? service.urgentColor : Commons.Color.urgent
  readonly property color selectionTextColor: service && service.selectionTextColor ? service.selectionTextColor : Commons.Color.background
  readonly property color placeholderColor: service && service.placeholderColor ? service.placeholderColor : Qt.rgba(view.foreground.r, view.foreground.g, view.foreground.b, 0.42)
  readonly property string uiFont: service && service.uiFontFamily ? service.uiFontFamily : Style.font.family

  property var strings: Commons.Translations { directory: Qt.resolvedUrl("../i18n") }
  property string searchDraft: ""
  property bool searchSynced: false
  property string tagDraft: ""
  property string tagError: ""
  property bool syncingEditor: false
  property int lastSyncRevision: -1
  property int wordCount: 0

  property string todayDate: Model.dateKey(Date.now(), 0)
  readonly property string activeDate: view.journal && view.journal.currentDate ? view.journal.currentDate : view.todayDate
  readonly property bool isToday: view.activeDate === view.todayDate
  readonly property var analysis: view.journal ? view.journal.currentAnalysis : null
  readonly property var profile: view.journal ? view.journal.profile : null
  readonly property bool analyzing: view.journal ? view.journal.currentAnalyzing === true : false
  readonly property bool analysisError: view.journal ? (view.journal.analysisState === "error" && view.journal.analysisDate === view.journal.currentDate) : false
  readonly property var draftTags: view.journal && Array.isArray(view.journal.draftTags) ? view.journal.draftTags : []
  readonly property int draftMood: view.journal ? view.journal.draftMood : 0
  readonly property string dictationState: view.journal ? view.journal.dictationState : "idle"
  readonly property string dictationError: view.journal ? view.journal.dictationError : ""
  readonly property string gap: Style.space(14)
  readonly property real timelineWidth: Math.max(Style.space(220), Math.min(Style.space(300), width * 0.25))
  readonly property real insightsWidth: Math.max(Style.space(225), Math.min(Style.space(310), width * 0.27))

  readonly property var profileTags: view.profile && Array.isArray(view.profile.tags) ? view.profile.tags : []
  readonly property var profileWeak: view.profile && Array.isArray(view.profile.weakSubjects) ? view.profile.weakSubjects : []
  readonly property var profileScores: view.profile && Array.isArray(view.profile.scores) ? view.profile.scores.slice(-8).reverse() : []
  readonly property var profileTodos: view.profile && Array.isArray(view.profile.todos) ? view.profile.todos.slice(0, 8) : []
  readonly property var profilePersonal: view.profile && Array.isArray(view.profile.personalLife) ? view.profile.personalLife.slice(0, 6) : []
  readonly property var profileRelationships: view.profile && Array.isArray(view.profile.relationships) ? view.profile.relationships.slice(0, 6) : []

  function refresh() {
    if (!view.journal) return
    view.todayDate = Model.dateKey(Date.now(), 0)
    if (!view.searchSynced) {
      view.searchSynced = true
      view.searchDraft = String(view.journal.query || "")
      if (searchInput) searchInput.text = view.searchDraft
    }
    view.journal.ensureLoaded()
    if (view.journal.loadRevision !== view.lastSyncRevision) view.syncEditorFromJournal()
    else {
      view.focusEditor()
      Qt.callLater(view.focusEditor)
    }
  }

  function focusEditor() {
    if (editor) {
      editor.forceActiveFocus()
      view.ensureCursorVisible()
    }
  }

  function syncEditorFromJournal() {
    if (!view.journal || !editor) return
    view.syncingEditor = true
    editor.text = view.journal.draftBody || ""
    view.syncingEditor = false
    view.lastSyncRevision = view.journal.loadRevision
    view.tagDraft = ""
    view.tagError = ""
    view.updateWordCount()
    Qt.callLater(function() {
      if (!editor) return
      editor.cursorPosition = editor.text.length
      view.focusEditor()
      Qt.callLater(view.focusEditor)
    })
  }

  function updateWordCount() {
    var text = editor ? String(editor.text || "").trim() : ""
    view.wordCount = text.length === 0 ? 0 : text.split(/\s+/).length
  }

  function ensureCursorVisible() {
    if (!editor || !editorFlick) return
    var rect = editor.cursorRectangle
    var margin = Style.space(20)
    var maxY = Math.max(0, editorFlick.contentHeight - editorFlick.height)
    var top = rect.y
    var bottom = rect.y + Math.max(rect.height, Style.space(20))
    if (top < editorFlick.contentY + margin) {
      editorFlick.contentY = Math.max(0, Math.min(maxY, top - margin))
    } else if (bottom > editorFlick.contentY + editorFlick.height - margin) {
      editorFlick.contentY = Math.max(0, Math.min(maxY, bottom - editorFlick.height + margin))
    }
  }

  function dateObject(dateKey) {
    if (!/^\d{4}-\d{2}-\d{2}$/.test(String(dateKey || ""))) return new Date()
    return new Date(Number(dateKey.slice(0, 4)), Number(dateKey.slice(5, 7)) - 1, Number(dateKey.slice(8, 10)), 12, 0, 0)
  }

  function dateTitle() {
    var d = view.dateObject(view.activeDate)
    if (view.isToday) return view.strings.t("journal.todayHeading")
    return Qt.formatDate(d, "dddd, MMMM d")
  }

  function countText() {
    var count = view.journal && view.journal.days ? view.journal.days.length : 0
    if (count === 1) return view.strings.t("journal.countOne")
    return view.strings.t("journal.count").arg(count)
  }

  function listDateLabel(dateKey) {
    var d = view.dateObject(dateKey)
    if (dateKey === view.todayDate) return view.strings.t("journal.today")
    if (d.getFullYear() !== new Date().getFullYear()) return Qt.formatDate(d, "MMM d, yyyy")
    return Qt.formatDate(d, "ddd, MMM d")
  }

  function statusText() {
    var j = view.journal
    if (!j) return ""
    if (j.loadError && j.loadError.length > 0) return view.strings.t("journal.status.readError").arg(j.loadError)
    if (j.saveState === "error") return view.strings.t("journal.status.error").arg(j.saveError || view.strings.t("journal.status.saveFailed"))
    if (j.loadingDay) return view.strings.t("journal.status.loading")
    if (j.saveState === "saving") return view.strings.t("journal.status.saving")
    if (j.draftDirty || j.saveState === "editing") return view.strings.t("journal.status.editing")
    if (j.currentExists) return view.strings.t("journal.status.saved")
    return view.strings.t("journal.status.new")
  }

  function statusIsError() {
    var j = view.journal
    return !!j && ((j.loadError && j.loadError.length > 0) || j.saveState === "error")
  }

  function formatNumber(value) {
    if (value === null || value === undefined || value === "") return view.strings.t("journal.missing")
    var n = Number(value)
    return isFinite(n) ? String(Math.round(n * 100) / 100) : String(value)
  }

  function hoursValue(value) {
    if (value === null || value === undefined) return view.strings.t("journal.missing")
    return view.strings.t("journal.hoursValue").arg(view.formatNumber(value))
  }

  function moodValue(value) {
    if (value === null || value === undefined) return view.strings.t("journal.missing")
    return view.strings.t("journal.moodOfFive").arg(value)
  }

  function textValue(value) {
    return value === null || value === undefined || String(value).trim() === ""
      ? view.strings.t("journal.missing") : String(value)
  }

  function scoreText(item) {
    var parts = []
    if (item && item.neetPgScore) parts.push(view.strings.t("journal.neetShort") + " " + item.neetPgScore)
    if (item && item.gtScore) parts.push(view.strings.t("journal.gtShort") + " " + item.gtScore)
    return parts.length > 0 ? parts.join(" · ") : view.strings.t("journal.missing")
  }

  function profileDaysText() {
    if (!view.profile) return ""
    return view.strings.t("journal.profileDays")
      .arg(Number(view.profile.daysAnalyzed) || 0)
      .arg(view.formatNumber(view.profile.studyHours))
      .arg(view.formatNumber(view.profile.questionsDone))
  }

  function insightsStatusText() {
    if (!view.journal) return ""
    if (view.analyzing) return view.strings.t("journal.insightsAnalyzing")
    if (view.analysisError) return view.strings.t("journal.insightsError")
    if (view.analysis) return view.strings.t("journal.insightsReady")
    return view.strings.t("journal.insightsWaiting")
  }

  function dictationLabel() {
    if (view.dictationState === "recording") return view.strings.t("journal.dictating")
    if (view.dictationState === "starting") return view.strings.t("journal.dictationStarting")
    if (view.dictationState === "stopping") return view.strings.t("journal.dictationStopping")
    return view.strings.t("journal.dictate")
  }

  function setMood(value) {
    if (!view.journal) return
    var next = Number(value)
    view.journal.setMood(view.draftMood === next ? 0 : next)
    view.focusEditor()
  }

  function cycleMood() {
    if (!view.journal) return
    view.journal.setMood((view.draftMood + 1) % 6)
  }

  function selectDay(date) {
    if (!view.journal || !date) return
    if (view.journal.currentDate === date) {
      view.focusEditor()
      return
    }
    view.tagDraft = ""
    view.tagError = ""
    view.journal.openDay(date)
  }

  function stepDay(delta) {
    if (!view.journal) return
    view.selectDay(Model.shiftDateKey(view.activeDate, delta))
  }

  function goToday() {
    view.todayDate = Model.dateKey(Date.now(), 0)
    view.selectDay(view.todayDate)
  }

  function focusTagInput() {
    if (tagInput) {
      tagInput.forceActiveFocus()
      tagInput.selectAll()
    }
  }

  function focusSearch() {
    if (searchInput) {
      searchInput.forceActiveFocus()
      searchInput.selectAll()
    }
  }

  function addTagFromInput() {
    if (!view.journal) return
    var text = String(tagDraft || "").trim()
    if (!view.journal.addTag(text)) {
      view.tagError = view.strings.t("journal.tagError")
      return
    }
    view.tagDraft = ""
    view.tagError = ""
    view.focusEditor()
  }

  function removeTag(text) {
    if (view.journal) view.journal.removeTag(text)
  }

  function focusEditorFromTag() {
    view.tagDraft = ""
    view.tagError = ""
    view.focusEditor()
  }

  function toggleDictation() {
    if (!view.journal) return
    view.focusEditor()
    if (view.dictationState === "recording" || view.dictationState === "starting") view.journal.stopDictation()
    else if (view.dictationState !== "stopping") view.journal.toggleDictation()
  }

  function startDictationFromKey() {
    if (!view.journal) return
    view.focusEditor()
    if (view.dictationState !== "starting" && view.dictationState !== "stopping") view.journal.startDictation()
  }

  function stopDictationFromKey() {
    if (!view.journal) return
    view.focusEditor()
    if (view.dictationState !== "stopping") view.journal.stopDictation()
  }

  function analyzeNow() {
    if (!view.journal || String(view.journal.draftBody || "").trim().length === 0) return
    if (view.journal.draftDirty) view.journal.flush()
    else view.journal.retryAnalysis()
  }

  function handleShortcutKey(event) {
    if (!view.journal) return false
    var mods = event.modifiers
    var ctrl = (mods & Qt.ControlModifier) !== 0
    var alt = (mods & Qt.AltModifier) !== 0
    var meta = (mods & Qt.MetaModifier) !== 0
    var shift = (mods & Qt.ShiftModifier) !== 0
    if (!ctrl && !alt && !meta && !shift) {
      if (event.key === Qt.Key_F10) { view.startDictationFromKey(); return true }
      if (event.key === Qt.Key_F11) { view.stopDictationFromKey(); return true }
    }
    if (ctrl && !alt && !meta && !shift && event.key === Qt.Key_D) {
      view.toggleDictation()
      return true
    }
    if (ctrl && !alt && !meta && !shift && event.key === Qt.Key_S) {
      view.journal.flush()
      return true
    }
    if (alt && !ctrl && !meta) {
      if (event.key === Qt.Key_Left) { view.stepDay(-1); return true }
      if (event.key === Qt.Key_Right) { view.stepDay(1); return true }
      if (event.key === Qt.Key_T) { view.goToday(); return true }
      if (event.key === Qt.Key_M) { view.cycleMood(); return true }
      if (event.key === Qt.Key_R) { view.analyzeNow(); return true }
      if (event.key === Qt.Key_G) { view.focusTagInput(); return true }
      if (event.key === Qt.Key_F) { view.focusSearch(); return true }
    }
    return false
  }

  function handleKey(event) {
    return view.handleShortcutKey(event)
  }

  Timer {
    id: searchTimer
    interval: 260
    repeat: false
    onTriggered: if (view.journal) view.journal.refresh(view.searchDraft)
  }

  Timer {
    interval: 60000
    repeat: true
    running: true
    onTriggered: {
      var current = Model.dateKey(Date.now(), 0)
      if (view.todayDate !== current) view.todayDate = current
    }
  }

  Connections {
    target: view.journal
    function onLoadRevisionChanged() {
      view.todayDate = Model.dateKey(Date.now(), 0)
      view.syncEditorFromJournal()
    }
  }

  Component.onCompleted: view.refresh()

  Item {
    anchors.fill: parent

    // ---- Left: timeline + search ------------------------------------------

    Item {
      id: timeline
      anchors.left: parent.left
      anchors.top: parent.top
      anchors.bottom: parent.bottom
      width: view.timelineWidth

      Row {
        id: timelineHeader
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: Style.space(28)
        spacing: Style.space(8)

        Text {
          textFormat: Text.PlainText
          text: view.strings.t("journal.title")
          color: view.foreground
          font.family: view.uiFont
          font.pixelSize: Style.font.heading
          font.bold: true
          anchors.verticalCenter: parent.verticalCenter
        }
        Text {
          textFormat: Text.PlainText
          text: view.countText()
          color: view.dimForeground
          font.family: view.uiFont
          font.pixelSize: Style.font.caption
          anchors.verticalCenter: parent.verticalCenter
        }
      }

      Rectangle {
        id: searchBox
        anchors.top: timelineHeader.bottom
        anchors.topMargin: Style.space(8)
        anchors.left: parent.left
        anchors.right: parent.right
        height: Style.space(32)
        radius: Style.cornerRadius
        color: view.panelFill
        border.width: Math.max(1, Style.space(1))
        border.color: searchInput.activeFocus ? view.accentColor : view.panelBorder

        Text {
          anchors.left: parent.left
          anchors.leftMargin: Style.space(10)
          anchors.right: parent.right
          anchors.rightMargin: Style.space(10)
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: view.strings.t("journal.searchPlaceholder")
          visible: searchInput.text.length === 0
          color: view.placeholderColor
          font.family: view.uiFont
          font.pixelSize: Style.font.bodySmall
          elide: Text.ElideRight
        }
        TextInput {
          id: searchInput
          objectName: "journalSearchInput"
          anchors.fill: parent
          anchors.leftMargin: Style.space(10)
          anchors.rightMargin: Style.space(10)
          verticalAlignment: TextInput.AlignVCenter
          color: view.foreground
          selectionColor: view.accentColor
          selectedTextColor: view.selectionTextColor
          font.family: view.uiFont
          font.pixelSize: Style.font.bodySmall
          clip: true
          selectByMouse: true
          activeFocusOnTab: true
          maximumLength: 120
          onTextEdited: {
            view.searchDraft = text
            searchTimer.restart()
          }
          onActiveFocusChanged: if (activeFocus) selectAll()
          Keys.onPressed: function(event) {
            if (event.key === Qt.Key_Escape) {
              if (text.length > 0) {
                text = ""
                view.searchDraft = ""
                view.journal.refresh("")
              } else {
                searchInput.focus = false
                view.focusEditor()
              }
              event.accepted = true
              return
            }
            if (view.handleShortcutKey(event)) event.accepted = true
          }
        }
      }

      Flickable {
        id: timelineFlick
        anchors.top: searchBox.bottom
        anchors.topMargin: Style.space(8)
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: journalPathText.top
        anchors.bottomMargin: Style.space(6)
        clip: true
        contentWidth: width
        contentHeight: timelineColumn.height
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick
        interactive: contentHeight > height

        WheelScroll {
          flickable: timelineFlick
          stepHeight: Style.space(58)
        }

        Column {
          id: timelineColumn
          width: timelineFlick.width
          spacing: Style.space(4)

          Text {
            width: parent.width
            visible: !!(view.journal && view.journal.listError && view.journal.listError.length > 0)
            textFormat: Text.PlainText
            text: view.journal && view.journal.listError ? view.journal.listError : ""
            color: view.urgentColor
            font.family: view.uiFont
            font.pixelSize: Style.font.bodySmall
            wrapMode: Text.WordWrap
          }

          Text {
            width: parent.width
            visible: !(view.journal && view.journal.listError && view.journal.listError.length > 0)
              && !(view.journal && view.journal.days && view.journal.days.length > 0)
            textFormat: Text.PlainText
            text: view.journal && view.journal.listLoading ? view.strings.t("journal.status.loading")
              : (view.searchDraft.length > 0 ? view.strings.t("journal.noSearchResults") : view.strings.t("journal.noEntries"))
            color: view.dimForeground
            font.family: view.uiFont
            font.pixelSize: Style.font.bodySmall
            wrapMode: Text.WordWrap
          }

          Repeater {
            model: view.journal && view.journal.days ? view.journal.days : []
            delegate: Rectangle {
              id: dayRow
              required property var modelData
              readonly property bool selected: !!view.journal && view.journal.currentDate === modelData.date

              width: timelineColumn.width
              height: Style.space(58)
              radius: Style.cornerRadius
              color: selected
                ? Qt.rgba(view.accentColor.r, view.accentColor.g, view.accentColor.b, 0.14)
                : (dayMouse.containsMouse ? Qt.rgba(view.foreground.r, view.foreground.g, view.foreground.b, 0.055) : "transparent")
              border.width: selected ? Math.max(1, Style.space(1)) : 0
              border.color: selected ? view.accentColor : "transparent"

              Text {
                anchors.left: parent.left
                anchors.leftMargin: Style.space(9)
                anchors.top: parent.top
                anchors.topMargin: Style.space(7)
                textFormat: Text.PlainText
                text: view.listDateLabel(dayRow.modelData.date)
                color: dayRow.selected ? view.accentColor : view.foreground
                font.family: view.uiFont
                font.pixelSize: Style.font.bodySmall
                font.bold: dayRow.selected
              }
              Text {
                anchors.right: parent.right
                anchors.rightMargin: Style.space(9)
                anchors.top: parent.top
                anchors.topMargin: Style.space(7)
                textFormat: Text.PlainText
                text: view.strings.t("journal.wordsShort").arg(Number(dayRow.modelData.words) || 0)
                color: view.dimForeground
                font.family: view.uiFont
                font.pixelSize: Style.font.caption
              }
              Text {
                anchors.left: parent.left
                anchors.leftMargin: Style.space(9)
                anchors.right: parent.right
                anchors.rightMargin: Style.space(9)
                anchors.top: parent.top
                anchors.topMargin: Style.space(26)
                textFormat: Text.PlainText
                text: dayRow.modelData.preview && String(dayRow.modelData.preview).length > 0
                  ? String(dayRow.modelData.preview) : view.strings.t("journal.emptyPreview")
                color: view.dimForeground
                font.family: view.uiFont
                font.pixelSize: Style.font.caption
                elide: Text.ElideRight
                maximumLineCount: 1
              }
              MouseArea {
                id: dayMouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton
                onClicked: view.selectDay(dayRow.modelData.date)
              }
            }
          }
        }
      }

      Text {
        id: journalPathText
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        textFormat: Text.PlainText
        text: view.strings.t("journal.location")
        color: view.dimForeground
        font.family: view.uiFont
        font.pixelSize: Style.font.caption
        elide: Text.ElideMiddle
      }
    }

    // ---- Center: day editor ------------------------------------------------

    Item {
      id: center
      anchors.left: timeline.right
      anchors.leftMargin: view.gap
      anchors.top: parent.top
      anchors.bottom: parent.bottom
      width: Math.max(Style.space(220), parent.width - view.timelineWidth - view.insightsWidth - view.gap * 2)

      Row {
        id: dayHeader
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: Style.space(34)
        spacing: Style.space(6)

        Text {
          width: Math.max(0, dayHeader.width - dayActions.width - Style.space(6))
          height: dayHeader.height
          verticalAlignment: Text.AlignVCenter
          textFormat: Text.PlainText
          text: view.dateTitle()
          color: view.foreground
          font.family: view.uiFont
          font.pixelSize: Style.font.heading
          font.bold: true
          elide: Text.ElideRight
        }

        Row {
          id: dayActions
          spacing: Style.space(6)
          anchors.verticalCenter: parent.verticalCenter

          Button {
            id: micButton
            focusable: false
            bordered: true
            selected: view.dictationState === "recording" || view.dictationState === "starting"
            enabled: view.dictationState !== "starting" && view.dictationState !== "stopping"
            text: view.dictationLabel()
            fontFamily: view.uiFont
            fontSize: Style.font.caption
            foreground: view.dictationState === "recording" ? view.accentColor : view.foreground
            accent: view.accentColor
            onClicked: view.toggleDictation()
          }
          Button {
            id: todayButton
            focusable: false
            bordered: true
            text: view.strings.t("journal.todayButton")
            fontFamily: view.uiFont
            fontSize: Style.font.caption
            foreground: view.foreground
            accent: view.accentColor
            onClicked: view.goToday()
          }
        }
      }

      Item {
        id: controls
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: dayHeader.bottom
        anchors.topMargin: Style.space(8)
        height: tagRow.y + tagRow.height

        Row {
          id: moodRow
          anchors.left: parent.left
          anchors.top: parent.top
          height: Style.space(26)
          spacing: Style.space(5)

          Text {
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: view.strings.t("journal.mood")
            color: view.dimForeground
            font.family: view.uiFont
            font.pixelSize: Style.font.bodySmall
          }
          Repeater {
            model: [1, 2, 3, 4, 5]
            delegate: Rectangle {
              id: moodChip
              required property int modelData
              readonly property bool selected: view.draftMood === modelData
              anchors.verticalCenter: parent.verticalCenter
              width: Style.space(24)
              height: width
              radius: width / 2
              color: selected
                ? Qt.rgba(view.accentColor.r, view.accentColor.g, view.accentColor.b, 0.18)
                : view.panelFill
              border.width: Math.max(1, Style.space(1))
              border.color: selected ? view.accentColor : view.panelBorder
              Text {
                anchors.centerIn: parent
                textFormat: Text.PlainText
                text: String(moodChip.modelData)
                color: moodChip.selected ? view.accentColor : view.dimForeground
                font.family: view.uiFont
                font.pixelSize: Style.font.caption
                font.bold: moodChip.selected
              }
              MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton
                onClicked: view.setMood(moodChip.modelData)
              }
            }
          }
          Text {
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            visible: view.draftMood > 0
            text: view.moodValue(view.draftMood)
            color: view.accentColor
            font.family: view.uiFont
            font.pixelSize: Style.font.caption
          }
        }

        Item {
          id: tagRow
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: moodRow.bottom
          anchors.topMargin: Style.space(7)
          height: Math.max(Style.space(30), tagFlow.height) + (view.tagError.length > 0 ? Style.space(16) : 0)

          Text {
            id: tagLabel
            anchors.left: parent.left
            anchors.verticalCenter: tagInputBox.verticalCenter
            textFormat: Text.PlainText
            text: view.strings.t("journal.tags")
            color: view.dimForeground
            font.family: view.uiFont
            font.pixelSize: Style.font.bodySmall
          }
          Rectangle {
            id: tagInputBox
            anchors.left: tagLabel.right
            anchors.leftMargin: Style.space(7)
            anchors.top: parent.top
            width: Style.space(130)
            height: Style.space(30)
            radius: Style.cornerRadius
            color: view.panelFill
            border.width: Math.max(1, Style.space(1))
            border.color: tagInput.activeFocus ? view.accentColor : view.panelBorder

            Text {
              anchors.left: parent.left
              anchors.leftMargin: Style.space(9)
              anchors.right: parent.right
              anchors.rightMargin: Style.space(9)
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: view.strings.t("journal.tagPlaceholder")
              visible: tagInput.text.length === 0
              color: view.placeholderColor
              font.family: view.uiFont
              font.pixelSize: Style.font.caption
              elide: Text.ElideRight
            }
            TextInput {
              id: tagInput
              anchors.fill: parent
              anchors.leftMargin: Style.space(9)
              anchors.rightMargin: Style.space(9)
              verticalAlignment: TextInput.AlignVCenter
              color: view.foreground
              selectionColor: view.accentColor
              selectedTextColor: view.selectionTextColor
              font.family: view.uiFont
              font.pixelSize: Style.font.caption
              clip: true
              selectByMouse: true
              activeFocusOnTab: true
              maximumLength: Model.MAX_JOURNAL_TAG_LENGTH
              onTextEdited: view.tagError = ""
              onAccepted: view.addTagFromInput()
              Keys.onPressed: function(event) {
                if (event.key === Qt.Key_Escape) {
                  view.focusEditorFromTag()
                  event.accepted = true
                  return
                }
                if (event.key === Qt.Key_Backspace && (event.modifiers & (Qt.AltModifier | Qt.ControlModifier)) !== 0) {
                  if (view.draftTags.length > 0) view.removeTag(view.draftTags[view.draftTags.length - 1])
                  event.accepted = true
                  return
                }
                if (view.handleShortcutKey(event)) event.accepted = true
              }
            }
          }
          Flow {
            id: tagFlow
            anchors.left: tagInputBox.right
            anchors.leftMargin: Style.space(7)
            anchors.right: parent.right
            anchors.top: parent.top
            spacing: Style.space(5)

            Repeater {
              model: view.draftTags
              delegate: Rectangle {
                id: tagChip
                required property string modelData
                width: tagChipRow.implicitWidth + Style.space(14)
                height: Style.space(25)
                radius: Style.cornerRadius
                color: Qt.rgba(view.accentColor.r, view.accentColor.g, view.accentColor.b, 0.12)
                border.width: Math.max(1, Style.space(1))
                border.color: Qt.rgba(view.accentColor.r, view.accentColor.g, view.accentColor.b, 0.45)
                Row {
                  id: tagChipRow
                  anchors.centerIn: parent
                  spacing: Style.space(5)
                  Text {
                    anchors.verticalCenter: parent.verticalCenter
                    textFormat: Text.PlainText
                    text: tagChip.modelData
                    color: view.foreground
                    font.family: view.uiFont
                    font.pixelSize: Style.font.caption
                  }
                  Text {
                    anchors.verticalCenter: parent.verticalCenter
                    textFormat: Text.PlainText
                    text: "x"
                    color: view.dimForeground
                    font.family: view.uiFont
                    font.pixelSize: Style.font.caption
                    MouseArea {
                      anchors.fill: parent
                      anchors.margins: -Style.space(4)
                      onClicked: view.removeTag(tagChip.modelData)
                    }
                  }
                }
              }
            }
          }
          Text {
            anchors.left: tagInputBox.left
            anchors.top: tagInputBox.bottom
            anchors.topMargin: Style.space(2)
            anchors.right: parent.right
            textFormat: Text.PlainText
            visible: view.tagError.length > 0
            text: view.tagError
            color: view.urgentColor
            font.family: view.uiFont
            font.pixelSize: Style.font.caption
            elide: Text.ElideRight
          }
        }
      }

      Rectangle {
        id: editorCard
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: controls.bottom
        anchors.topMargin: Style.space(8)
        anchors.bottom: editorFooter.top
        anchors.bottomMargin: Style.space(8)
        radius: Style.cornerRadius
        color: view.panelFill
        border.width: Math.max(1, Style.space(1))
        border.color: editor.activeFocus ? Qt.rgba(view.accentColor.r, view.accentColor.g, view.accentColor.b, 0.55) : view.panelBorder
        clip: true

        Flickable {
          id: editorFlick
          anchors.fill: parent
          anchors.leftMargin: Style.space(14)
          anchors.rightMargin: Style.space(14)
          anchors.topMargin: Style.space(12)
          anchors.bottomMargin: Style.space(10)
          clip: true
          contentWidth: width
          contentHeight: editor.height
          boundsBehavior: Flickable.StopAtBounds
          flickableDirection: Flickable.VerticalFlick
          interactive: contentHeight > height

          WheelScroll {
            flickable: editorFlick
            stepHeight: Style.space(70)
          }

          TextEdit {
            id: editor
            objectName: "journalEditor"
            width: editorFlick.width
            height: Math.max(editor.contentHeight + Style.space(24), editorFlick.height)
            wrapMode: TextEdit.Wrap
            textFormat: TextEdit.PlainText
            selectByMouse: true
            activeFocusOnTab: true
            readOnly: !view.journal || view.journal.loadingDay || String(view.journal.currentDate || "").length === 0
            color: view.foreground
            selectionColor: view.accentColor
            selectedTextColor: view.selectionTextColor
            font.family: view.uiFont
            font.pixelSize: Style.font.heading
            onTextChanged: {
              if (view.syncingEditor || !view.journal) return
              view.journal.editDraft(editor.text, view.draftMood, view.draftTags)
              view.updateWordCount()
              view.ensureCursorVisible()
            }
            onCursorRectangleChanged: if (editor.activeFocus) view.ensureCursorVisible()
            Keys.onPressed: function(event) {
              if (view.handleShortcutKey(event)) event.accepted = true
            }
          }

          Text {
            x: 0
            y: 0
            width: editorFlick.width
            visible: editor.text.length === 0
            textFormat: Text.PlainText
            text: view.strings.t("journal.editorPlaceholder")
            color: view.placeholderColor
            font.family: view.uiFont
            font.pixelSize: Style.font.heading
            wrapMode: Text.WordWrap
          }
        }
      }

      Item {
        id: editorFooter
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: Style.space(22)

        Text {
          anchors.left: parent.left
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: view.strings.t("journal.words").arg(view.wordCount) + " · " + view.statusText()
          color: view.statusIsError() ? view.urgentColor : view.dimForeground
          font.family: view.uiFont
          font.pixelSize: Style.font.caption
          elide: Text.ElideRight
          width: Math.min(implicitWidth, parent.width - footerRight.width - Style.space(10))
        }
        Text {
          id: footerRight
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          visible: text.length > 0
          text: view.dictationError.length > 0
            ? view.strings.t("journal.dictationError").arg(view.dictationError)
            : view.strings.t("journal.dictationHint")
          color: view.dictationError.length > 0 ? view.urgentColor
            : (view.dictationState === "recording" ? view.accentColor : view.dimForeground)
          font.family: view.uiFont
          font.pixelSize: Style.font.caption
          elide: Text.ElideRight
          width: Math.min(implicitWidth, parent.width * 0.55)
        }
      }
    }

    // ---- Right: OpenCode insights + accumulated profile --------------------

    Item {
      id: insights
      anchors.right: parent.right
      anchors.top: parent.top
      anchors.bottom: parent.bottom
      width: view.insightsWidth

      Item {
        id: insightsHeader
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: Style.space(28)

        Text {
          id: insightsTitle
          anchors.left: parent.left
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: view.strings.t("journal.insights")
          color: view.foreground
          font.family: view.uiFont
          font.pixelSize: Style.font.body
          font.bold: true
        }
        Text {
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: view.insightsStatusText()
          color: view.analysisError ? view.urgentColor : (view.analyzing ? view.accentColor : view.dimForeground)
          font.family: view.uiFont
          font.pixelSize: Style.font.caption
          elide: Text.ElideRight
          width: Math.min(implicitWidth, Math.max(0, parent.width - insightsTitle.width - Style.space(8)))
        }
      }

      Rectangle {
        id: insightsCard
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: insightsHeader.bottom
        anchors.topMargin: Style.space(8)
        anchors.bottom: parent.bottom
        radius: Style.cornerRadius
        color: view.panelFill
        border.width: Math.max(1, Style.space(1))
        border.color: view.panelBorder
        clip: true

        Flickable {
          id: insightFlick
          anchors.fill: parent
          anchors.margins: Style.space(11)
          clip: true
          contentWidth: width
          contentHeight: insightColumn.height
          boundsBehavior: Flickable.StopAtBounds
          flickableDirection: Flickable.VerticalFlick
          interactive: contentHeight > height

          WheelScroll {
            flickable: insightFlick
            stepHeight: Style.space(70)
          }

          Column {
            id: insightColumn
            width: insightFlick.width
            spacing: Style.space(8)

            Text {
              width: parent.width
              textFormat: Text.PlainText
              text: view.strings.t("journal.insightsModel").arg(view.journal ? view.journal.resolvedModel : Model.JOURNAL_MODEL)
              color: view.dimForeground
              font.family: view.uiFont
              font.pixelSize: Style.font.caption
              elide: Text.ElideRight
            }

            Text {
              width: parent.width
              visible: view.analyzing
              textFormat: Text.PlainText
              text: view.strings.t("journal.insightsAnalyzing")
              color: view.accentColor
              font.family: view.uiFont
              font.pixelSize: Style.font.caption
              wrapMode: Text.WordWrap
            }

            Text {
              width: parent.width
              visible: view.analysisError
              textFormat: Text.PlainText
              text: view.strings.t("journal.insightsErrorDetail").arg(view.journal && view.journal.analysisError ? view.journal.analysisError : "")
              color: view.urgentColor
              font.family: view.uiFont
              font.pixelSize: Style.font.caption
              wrapMode: Text.WordWrap
            }

            Button {
              focusable: false
              bordered: true
              visible: !view.analyzing
              enabled: !!view.journal && String(view.journal.draftBody || "").trim().length > 0
              text: view.analysisError ? view.strings.t("journal.insightsRetry") : view.strings.t("journal.insightsAnalyzeNow")
              fontFamily: view.uiFont
              fontSize: Style.font.caption
              foreground: view.accentColor
              accent: view.accentColor
              onClicked: view.analyzeNow()
            }

            Text {
              width: parent.width
              visible: !view.analysis && !view.analyzing && !view.analysisError
              textFormat: Text.PlainText
              text: view.strings.t("journal.insightsEmpty")
              color: view.dimForeground
              font.family: view.uiFont
              font.pixelSize: Style.font.caption
              wrapMode: Text.WordWrap
            }

            Column {
              width: parent.width
              spacing: Style.space(7)
              visible: !!view.analysis

              Text {
                width: parent.width
                textFormat: Text.PlainText
                text: view.analysis ? String(view.analysis.summary || "") : ""
                color: view.foreground
                font.family: view.uiFont
                font.pixelSize: Style.font.bodySmall
                wrapMode: Text.WordWrap
              }

              Grid {
                width: parent.width
                columns: 2
                columnSpacing: Style.space(8)
                rowSpacing: Style.space(5)

                Item {
                  width: (parent.width - Style.space(8)) / 2
                  height: Style.space(32)
                  Text {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    textFormat: Text.PlainText
                    text: view.strings.t("journal.studyHours")
                    color: view.dimForeground
                    font.family: view.uiFont
                    font.pixelSize: Style.font.caption
                  }
                  Text {
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    textFormat: Text.PlainText
                    text: view.analysis ? view.hoursValue(view.analysis.studyHours) : view.strings.t("journal.missing")
                    color: view.foreground
                    font.family: view.uiFont
                    font.pixelSize: Style.font.bodySmall
                    font.bold: true
                  }
                }
                Item {
                  width: (parent.width - Style.space(8)) / 2
                  height: Style.space(32)
                  Text {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    textFormat: Text.PlainText
                    text: view.strings.t("journal.questions")
                    color: view.dimForeground
                    font.family: view.uiFont
                    font.pixelSize: Style.font.caption
                  }
                  Text {
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    textFormat: Text.PlainText
                    text: view.analysis ? view.formatNumber(view.analysis.questionsDone) : view.strings.t("journal.missing")
                    color: view.foreground
                    font.family: view.uiFont
                    font.pixelSize: Style.font.bodySmall
                    font.bold: true
                  }
                }
                Item {
                  width: (parent.width - Style.space(8)) / 2
                  height: Style.space(32)
                  Text {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    textFormat: Text.PlainText
                    text: view.strings.t("journal.neetPgScore")
                    color: view.dimForeground
                    font.family: view.uiFont
                    font.pixelSize: Style.font.caption
                  }
                  Text {
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    anchors.right: parent.right
                    textFormat: Text.PlainText
                    text: view.analysis ? view.textValue(view.analysis.neetPgScore) : view.strings.t("journal.missing")
                    color: view.foreground
                    font.family: view.uiFont
                    font.pixelSize: Style.font.bodySmall
                    font.bold: true
                    elide: Text.ElideRight
                  }
                }
                Item {
                  width: (parent.width - Style.space(8)) / 2
                  height: Style.space(32)
                  Text {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    textFormat: Text.PlainText
                    text: view.strings.t("journal.gtScore")
                    color: view.dimForeground
                    font.family: view.uiFont
                    font.pixelSize: Style.font.caption
                  }
                  Text {
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    anchors.right: parent.right
                    textFormat: Text.PlainText
                    text: view.analysis ? view.textValue(view.analysis.gtScore) : view.strings.t("journal.missing")
                    color: view.foreground
                    font.family: view.uiFont
                    font.pixelSize: Style.font.bodySmall
                    font.bold: true
                    elide: Text.ElideRight
                  }
                }
                Item {
                  width: (parent.width - Style.space(8)) / 2
                  height: Style.space(32)
                  Text {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    textFormat: Text.PlainText
                    text: view.strings.t("journal.mood")
                    color: view.dimForeground
                    font.family: view.uiFont
                    font.pixelSize: Style.font.caption
                  }
                  Text {
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    textFormat: Text.PlainText
                    text: view.analysis ? view.moodValue(view.analysis.mood) : view.strings.t("journal.missing")
                    color: view.foreground
                    font.family: view.uiFont
                    font.pixelSize: Style.font.bodySmall
                    font.bold: true
                  }
                }
              }

              Text {
                width: parent.width
                visible: view.analysis && Array.isArray(view.analysis.weakSubjects) && view.analysis.weakSubjects.length > 0
                textFormat: Text.PlainText
                text: view.strings.t("journal.weakSubjects")
                color: view.dimForeground
                font.family: view.uiFont
                font.pixelSize: Style.font.caption
              }
              Flow {
                width: parent.width
                spacing: Style.space(5)
                visible: view.analysis && Array.isArray(view.analysis.weakSubjects) && view.analysis.weakSubjects.length > 0
                Repeater {
                  model: view.analysis && Array.isArray(view.analysis.weakSubjects) ? view.analysis.weakSubjects : []
                  delegate: Rectangle {
                    required property string modelData
                    width: weakText.implicitWidth + Style.space(14)
                    height: Style.space(24)
                    radius: Style.cornerRadius
                    color: view.panelFill
                    border.width: Math.max(1, Style.space(1))
                    border.color: view.panelBorder
                    Text {
                      id: weakText
                      anchors.centerIn: parent
                      textFormat: Text.PlainText
                      text: modelData
                      color: view.foreground
                      font.family: view.uiFont
                      font.pixelSize: Style.font.caption
                    }
                  }
                }
              }

              Text {
                width: parent.width
                visible: view.analysis && Array.isArray(view.analysis.todos) && view.analysis.todos.length > 0
                textFormat: Text.PlainText
                text: view.strings.t("journal.todos")
                color: view.dimForeground
                font.family: view.uiFont
                font.pixelSize: Style.font.caption
              }
              Column {
                width: parent.width
                spacing: Style.space(2)
                visible: view.analysis && Array.isArray(view.analysis.todos) && view.analysis.todos.length > 0
                Repeater {
                  model: view.analysis && Array.isArray(view.analysis.todos) ? view.analysis.todos : []
                  delegate: Text {
                    required property string modelData
                    width: parent.width
                    textFormat: Text.PlainText
                    text: "• " + modelData
                    color: view.foreground
                    font.family: view.uiFont
                    font.pixelSize: Style.font.caption
                    wrapMode: Text.WordWrap
                  }
                }
              }

              Text {
                width: parent.width
                visible: view.analysis && Array.isArray(view.analysis.personalLife) && view.analysis.personalLife.length > 0
                textFormat: Text.PlainText
                text: view.strings.t("journal.personalLife")
                color: view.dimForeground
                font.family: view.uiFont
                font.pixelSize: Style.font.caption
              }
              Column {
                width: parent.width
                spacing: Style.space(2)
                visible: view.analysis && Array.isArray(view.analysis.personalLife) && view.analysis.personalLife.length > 0
                Repeater {
                  model: view.analysis && Array.isArray(view.analysis.personalLife) ? view.analysis.personalLife : []
                  delegate: Text {
                    required property string modelData
                    width: parent.width
                    textFormat: Text.PlainText
                    text: "• " + modelData
                    color: view.foreground
                    font.family: view.uiFont
                    font.pixelSize: Style.font.caption
                    wrapMode: Text.WordWrap
                  }
                }
              }

              Text {
                width: parent.width
                visible: view.analysis && Array.isArray(view.analysis.relationships) && view.analysis.relationships.length > 0
                textFormat: Text.PlainText
                text: view.strings.t("journal.relationships")
                color: view.dimForeground
                font.family: view.uiFont
                font.pixelSize: Style.font.caption
              }
              Column {
                width: parent.width
                spacing: Style.space(2)
                visible: view.analysis && Array.isArray(view.analysis.relationships) && view.analysis.relationships.length > 0
                Repeater {
                  model: view.analysis && Array.isArray(view.analysis.relationships) ? view.analysis.relationships : []
                  delegate: Text {
                    required property string modelData
                    width: parent.width
                    textFormat: Text.PlainText
                    text: "• " + modelData
                    color: view.foreground
                    font.family: view.uiFont
                    font.pixelSize: Style.font.caption
                    wrapMode: Text.WordWrap
                  }
                }
              }

              Text {
                width: parent.width
                visible: view.analysis && Array.isArray(view.analysis.tags) && view.analysis.tags.length > 0
                textFormat: Text.PlainText
                text: view.strings.t("journal.insightTags")
                color: view.dimForeground
                font.family: view.uiFont
                font.pixelSize: Style.font.caption
              }
              Flow {
                width: parent.width
                spacing: Style.space(5)
                visible: view.analysis && Array.isArray(view.analysis.tags) && view.analysis.tags.length > 0
                Repeater {
                  model: view.analysis && Array.isArray(view.analysis.tags) ? view.analysis.tags : []
                  delegate: Rectangle {
                    required property string modelData
                    width: insightTagText.implicitWidth + Style.space(14)
                    height: Style.space(24)
                    radius: Style.cornerRadius
                    color: Qt.rgba(view.accentColor.r, view.accentColor.g, view.accentColor.b, 0.12)
                    border.width: Math.max(1, Style.space(1))
                    border.color: Qt.rgba(view.accentColor.r, view.accentColor.g, view.accentColor.b, 0.40)
                    Text {
                      id: insightTagText
                      anchors.centerIn: parent
                      textFormat: Text.PlainText
                      text: modelData
                      color: view.foreground
                      font.family: view.uiFont
                      font.pixelSize: Style.font.caption
                    }
                  }
                }
              }
            }

            Rectangle {
              width: parent.width
              height: Math.max(1, Style.space(1))
              color: view.panelBorder
            }

            Text {
              width: parent.width
              textFormat: Text.PlainText
              text: view.strings.t("journal.overTime")
              color: view.foreground
              font.family: view.uiFont
              font.pixelSize: Style.font.bodySmall
              font.bold: true
            }

            Text {
              width: parent.width
              visible: !view.profile || !(view.profile.daysAnalyzed > 0)
              textFormat: Text.PlainText
              text: view.strings.t("journal.profileEmpty")
              color: view.dimForeground
              font.family: view.uiFont
              font.pixelSize: Style.font.caption
              wrapMode: Text.WordWrap
            }

            Column {
              width: parent.width
              spacing: Style.space(6)
              visible: !!view.profile && view.profile.daysAnalyzed > 0

              Text {
                width: parent.width
                textFormat: Text.PlainText
                text: view.profileDaysText()
                color: view.dimForeground
                font.family: view.uiFont
                font.pixelSize: Style.font.caption
                wrapMode: Text.WordWrap
              }
              Text {
                width: parent.width
                visible: text.length > 0
                textFormat: Text.PlainText
                text: view.profile && view.profile.profileNote ? String(view.profile.profileNote) : ""
                color: view.foreground
                font.family: view.uiFont
                font.pixelSize: Style.font.caption
                wrapMode: Text.WordWrap
              }
              Text {
                width: parent.width
                visible: view.profileWeak.length > 0
                textFormat: Text.PlainText
                text: view.strings.t("journal.weakOverTime")
                color: view.dimForeground
                font.family: view.uiFont
                font.pixelSize: Style.font.caption
              }
              Flow {
                width: parent.width
                spacing: Style.space(5)
                visible: view.profileWeak.length > 0
                Repeater {
                  model: view.profileWeak
                  delegate: Rectangle {
                    required property var modelData
                    width: weakProfileText.implicitWidth + Style.space(14)
                    height: Style.space(24)
                    radius: Style.cornerRadius
                    color: view.panelFill
                    border.width: Math.max(1, Style.space(1))
                    border.color: view.panelBorder
                    Text {
                      id: weakProfileText
                      anchors.centerIn: parent
                      textFormat: Text.PlainText
                      text: String(modelData.name || "") + (modelData.count > 1 ? " ×" + modelData.count : "")
                      color: view.foreground
                      font.family: view.uiFont
                      font.pixelSize: Style.font.caption
                    }
                  }
                }
              }
              Text {
                width: parent.width
                visible: view.profileTags.length > 0
                textFormat: Text.PlainText
                text: view.strings.t("journal.tagsOverTime")
                color: view.dimForeground
                font.family: view.uiFont
                font.pixelSize: Style.font.caption
              }
              Flow {
                width: parent.width
                spacing: Style.space(5)
                visible: view.profileTags.length > 0
                Repeater {
                  model: view.profileTags
                  delegate: Rectangle {
                    required property var modelData
                    width: profileTagText.implicitWidth + Style.space(14)
                    height: Style.space(24)
                    radius: Style.cornerRadius
                    color: Qt.rgba(view.accentColor.r, view.accentColor.g, view.accentColor.b, 0.10)
                    border.width: Math.max(1, Style.space(1))
                    border.color: Qt.rgba(view.accentColor.r, view.accentColor.g, view.accentColor.b, 0.34)
                    Text {
                      id: profileTagText
                      anchors.centerIn: parent
                      textFormat: Text.PlainText
                      text: String(modelData.name || "") + (modelData.count > 1 ? " ×" + modelData.count : "")
                      color: view.foreground
                      font.family: view.uiFont
                      font.pixelSize: Style.font.caption
                    }
                  }
                }
              }
              Text {
                width: parent.width
                visible: view.profileScores.length > 0
                textFormat: Text.PlainText
                text: view.strings.t("journal.scoresOverTime")
                color: view.dimForeground
                font.family: view.uiFont
                font.pixelSize: Style.font.caption
              }
              Column {
                width: parent.width
                spacing: Style.space(2)
                visible: view.profileScores.length > 0
                Repeater {
                  model: view.profileScores
                  delegate: Text {
                    required property var modelData
                    width: parent.width
                    textFormat: Text.PlainText
                    text: String(modelData.date || "") + " · " + view.scoreText(modelData)
                    color: view.foreground
                    font.family: view.uiFont
                    font.pixelSize: Style.font.caption
                    elide: Text.ElideRight
                  }
                }
              }
              Text {
                width: parent.width
                visible: view.profileTodos.length > 0
                textFormat: Text.PlainText
                text: view.strings.t("journal.todosOverTime")
                color: view.dimForeground
                font.family: view.uiFont
                font.pixelSize: Style.font.caption
              }
              Column {
                width: parent.width
                spacing: Style.space(2)
                visible: view.profileTodos.length > 0
                Repeater {
                  model: view.profileTodos
                  delegate: Text {
                    required property var modelData
                    width: parent.width
                    textFormat: Text.PlainText
                    text: "• " + String(modelData.text || "")
                    color: view.foreground
                    font.family: view.uiFont
                    font.pixelSize: Style.font.caption
                    wrapMode: Text.WordWrap
                  }
                }
              }
              Text {
                width: parent.width
                visible: view.profilePersonal.length > 0 || view.profileRelationships.length > 0
                textFormat: Text.PlainText
                text: view.strings.t("journal.personalOverTime")
                color: view.dimForeground
                font.family: view.uiFont
                font.pixelSize: Style.font.caption
              }
              Column {
                width: parent.width
                spacing: Style.space(2)
                visible: view.profilePersonal.length > 0
                Repeater {
                  model: view.profilePersonal
                  delegate: Text {
                    required property var modelData
                    width: parent.width
                    textFormat: Text.PlainText
                    text: "• " + String(modelData.text || "")
                    color: view.foreground
                    font.family: view.uiFont
                    font.pixelSize: Style.font.caption
                    wrapMode: Text.WordWrap
                  }
                }
              }
              Column {
                width: parent.width
                spacing: Style.space(2)
                visible: view.profileRelationships.length > 0
                Repeater {
                  model: view.profileRelationships
                  delegate: Text {
                    required property var modelData
                    width: parent.width
                    textFormat: Text.PlainText
                    text: "• " + String(modelData.text || "")
                    color: view.foreground
                    font.family: view.uiFont
                    font.pixelSize: Style.font.caption
                    wrapMode: Text.WordWrap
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
