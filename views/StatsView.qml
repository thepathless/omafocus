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
  readonly property color accentTextColor: service && service.accentTextColor ? service.accentTextColor : view.foreground
  readonly property string uiFont: service && service.uiFontFamily ? service.uiFontFamily : Style.font.family

  readonly property var state: service && service.state ? service.state : Model.defaultState(Date.now())
  readonly property double nowMs: service ? service.nowMs : Date.now()
  readonly property int dayResetMin: state.settings ? (state.settings.dayResetMin || 0) : 0
  // Day-granularity stamp keeps derived stats and delegates stable across timer ticks.
  readonly property string todayKey: Model.dateKey(nowMs, dayResetMin)
  readonly property double dayStamp: {
    var parts = todayKey.split("-")
    var base = new Date(Number(parts[0]), Number(parts[1]) - 1, Number(parts[2]), 1, 0, 0, 0).getTime()
    return isFinite(base) ? base + dayResetMin * 60000 : nowMs
  }
  readonly property string tab: state.ui.statsTab
  readonly property int goalSec: state.settings.dailyGoalSec
  readonly property color accentColor: service && service.accentColor ? service.accentColor : Commons.Color.accent
  readonly property color dimForeground: service && service.dimForeground ? service.dimForeground : Qt.rgba(view.foreground.r, view.foreground.g, view.foreground.b, 0.60)
  readonly property color faintForeground: service && service.faintForeground ? service.faintForeground : Qt.rgba(view.foreground.r, view.foreground.g, view.foreground.b, 0.12)
  readonly property color panelFill: service && service.panelFill ? service.panelFill : Qt.rgba(view.foreground.r, view.foreground.g, view.foreground.b, 0.035)
  readonly property color panelBorder: service && service.panelBorder ? service.panelBorder : Qt.rgba(view.foreground.r, view.foreground.g, view.foreground.b, 0.13)

  property var strings: Commons.Translations { directory: Qt.resolvedUrl("../i18n") }

  readonly property var today: Model.todayTotals(state, dayStamp)
  readonly property int todayLive: Model.liveTodaySeconds(state, nowMs)
  readonly property int streakDays: Model.streak(state, dayStamp)
  readonly property var weekData: Model.weekDays(state, dayStamp)
  readonly property int weekTotal: {
    var total = 0
    for (var i = 0; i < weekData.length; i++) total += weekData[i].secs
    return total
  }
  readonly property int weekMax: {
    var max = 1
    for (var i = 0; i < weekData.length; i++) if (weekData[i].secs > max) max = weekData[i].secs
    return max
  }
  readonly property var weekdayShort: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
  readonly property var weekDays: {
    var out = []
    for (var i = 0; i < weekData.length; i++) {
      var item = weekData[i]
      var d = new Date(item.date + "T12:00:00")
      var wd = weekdayShort[(d.getDay() + 6) % 7]
      out.push({ date: item.date, secs: item.secs, isToday: item.isToday, wd: wd, day: Number(item.date.slice(8)) })
    }
    return out
  }
  readonly property int weekAverage: Math.round(weekTotal / 7)
  readonly property var weekBest: {
    var best = { secs: 0, label: "—" }
    for (var i = 0; i < weekDays.length; i++) if (weekDays[i].secs >= best.secs && weekDays[i].secs > 0) best = { secs: weekDays[i].secs, label: weekDays[i].wd + " " + weekDays[i].day }
    return best
  }
  readonly property var monthInfo: {
    var d = Model.logicalDate(state, dayStamp)
    var totalMonths = (d.getFullYear() * 12 + d.getMonth()) - (Number(state.ui.monthOffset) || 0)
    var year = Math.floor(totalMonths / 12)
    var month = totalMonths - year * 12 + 1
    return { year: year, month: month }
  }
  readonly property var monthData: Model.monthCalendar(state, monthInfo.year, monthInfo.month, dayStamp)
  readonly property var monthCells: {
    var data = monthData
    var cells = []
    for (var i = 0; i < data.offset; i++) cells.push({ blank: true, key: "blank-" + i })
    for (var j = 0; j < data.days.length; j++) {
      var day = data.days[j]
      cells.push({ blank: false, key: day.date, day: day.day, secs: day.secs, isToday: day.isToday })
    }
    return cells
  }
  readonly property int monthRows: Math.max(1, Math.ceil(monthCells.length / 7))
  readonly property int monthActiveDays: {
    var count = 0
    for (var i = 0; i < monthData.days.length; i++) if (monthData.days[i].secs > 0) count++
    return count
  }
  readonly property int monthAverage: Math.round(monthData.total / Math.max(1, monthData.days.length))
  readonly property var monthBest: {
    var best = { secs: 0, key: "" }
    for (var i = 0; i < monthData.days.length; i++) if (monthData.days[i].secs > best.secs) best = { secs: monthData.days[i].secs, key: monthData.days[i].date }
    return best
  }
  readonly property var yearData: Model.yearMonths(state, Model.logicalDate(state, dayStamp).getFullYear(), dayStamp)
  readonly property int yearMax: {
    var max = 1
    for (var i = 0; i < yearData.months.length; i++) if (yearData.months[i].secs > max) max = yearData.months[i].secs
    return max
  }
  readonly property var monthTopDays: {
    var list = []
    for (var i = 0; i < monthData.days.length; i++) if (monthData.days[i].secs > 0) list.push(monthData.days[i])
    list.sort(function (a, b) { return b.secs - a.secs })
    return list.slice(0, 4)
  }
  readonly property int yearAverage: Math.round(yearData.total / 12)
  readonly property var yearBest: {
    var best = { secs: 0, month: 0 }
    for (var i = 0; i < yearData.months.length; i++) if (yearData.months[i].secs > best.secs) best = { secs: yearData.months[i].secs, month: yearData.months[i].month }
    return best
  }
  readonly property var recentSessions: {
    var list = Array.isArray(state.sessions) ? state.sessions.slice() : []
    list.reverse()
    return list.slice(0, 16)
  }
  readonly property var monthNames: ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
  readonly property var dayNames: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
  readonly property var tabs: ["day", "week", "month", "year"]

  property int selectedYearMonth: 0
  onTabChanged: if (tab === "year") selectedYearMonth = Model.logicalDate(state, dayStamp).getMonth()
  Component.onCompleted: selectedYearMonth = Model.logicalDate(state, dayStamp).getMonth()
  function setTab(next) { if (view.service) view.service.setStatsTab(next) }
  function shiftMonth(delta) { if (view.service) view.service.shiftMonth(delta) }
  function yearCells(monthObj) {
    var cells = []
    if (!monthObj || !monthObj.days) return cells
    for (var i = 0; i < monthObj.offset; i++) cells.push({ blank: true, key: "b-" + i })
    for (var j = 0; j < monthObj.days.length; j++) {
      var d = monthObj.days[j]
      cells.push({ blank: false, day: d.day, secs: d.secs, isToday: d.isToday, key: d.date })
    }
    while (cells.length < 42) cells.push({ blank: true, key: "pad-" + cells.length })
    return cells
  }
  function openYearMonth(year, month) {
    if (view.service && view.service.showStatsMonth) view.service.showStatsMonth(year, month)
  }
  function handleKey(event) {
    if ((event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) !== 0) return false
    if (event.key >= Qt.Key_1 && event.key <= Qt.Key_4) {
      var idx = event.key - Qt.Key_1
      if (idx < view.tabs.length) view.setTab(view.tabs[idx])
      return true
    }
    if (view.tab === "year") {
      if (event.key === Qt.Key_Left) { view.selectedYearMonth = Math.max(0, view.selectedYearMonth - 1); return true }
      if (event.key === Qt.Key_Right) { view.selectedYearMonth = Math.min(11, view.selectedYearMonth + 1); return true }
      if (event.key === Qt.Key_Up) { view.selectedYearMonth = Math.max(0, view.selectedYearMonth - 4); return true }
      if (event.key === Qt.Key_Down) { view.selectedYearMonth = Math.min(11, view.selectedYearMonth + 4); return true }
      if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
        view.openYearMonth(view.yearData.year, view.selectedYearMonth + 1)
        return true
      }
    }
    if (event.key === Qt.Key_Left || event.key === Qt.Key_Right) {
      var current = view.tabs.indexOf(view.tab)
      var next = (current + (event.key === Qt.Key_Left ? -1 : 1) + view.tabs.length) % view.tabs.length
      view.setTab(view.tabs[next])
      return true
    }
    if (event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
      if (view.tab === "month") {
        view.shiftMonth(event.key === Qt.Key_Up ? 1 : -1)
        return true
      }
      return false
    }
    return false
  }
  function fmtClock(sec) { return Model.formatDuration(sec) }
  function fmtDayKey(key) {
    if (!key) return "—"
    return Number(key.slice(8)) + " " + view.monthNames[Number(key.slice(5, 7)) - 1]
  }
  function fmtSessionDate(ms) {
    var d = new Date(ms)
    var hh = String(d.getHours()).padStart(2, "0")
    var mm = String(d.getMinutes()).padStart(2, "0")
    return (d.getMonth() + 1) + "/" + d.getDate() + " " + hh + ":" + mm
  }
  function sessionStatusLabel(status) {
    return status === "abandoned" ? view.strings.t("stats.session.abandoned") : view.strings.t("stats.session.completed")
  }
  function sessionModeLabel(mode) {
    return mode === "study" ? view.strings.t("mode.study") : view.strings.t("mode.pomodoro")
  }
  function cellColor(secs) {
    if (!(secs > 0)) return "transparent"
    var ratio = view.goalSec > 0 ? Math.min(1, secs / view.goalSec) : 0.6
    return Qt.rgba(view.accentColor.r, view.accentColor.g, view.accentColor.b, 0.12 + ratio * 0.55)
  }
  function cellTextColor(secs) {
    if (!(secs > 0)) return view.foreground
    var ratio = view.goalSec > 0 ? Math.min(1, secs / view.goalSec) : 0.6
    var alpha = 0.12 + ratio * 0.55
    if (service && typeof service.contrastTextOn === "function") {
      return service.contrastTextOn(service.themeBackground, view.accentColor, alpha)
    }
    return view.accentTextColor
  }

  Row {
    id: tabsRow
    anchors.top: parent.top
    anchors.left: parent.left
    height: Style.space(32)
    spacing: Style.space(22)

    Repeater {
      model: view.tabs
      Item {
        id: tabItem
        required property string modelData
        readonly property bool active: view.tab === modelData
        width: tabLabel.implicitWidth
        height: parent.height

        Text {
          id: tabLabel
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: view.strings.t("stats.tab." + tabItem.modelData)
          color: tabItem.active ? view.accentColor : view.dimForeground
          font.family: view.uiFont
          font.pixelSize: Style.font.bodySmall
          font.bold: tabItem.active
        }
        Rectangle {
          anchors.horizontalCenter: parent.horizontalCenter
          anchors.bottom: parent.bottom
          width: parent.width
          height: Math.max(1, Style.space(2))
          radius: height / 2
          color: view.accentColor
          visible: tabItem.active
        }
        MouseArea {
          anchors.fill: parent
          acceptedButtons: Qt.LeftButton
          onClicked: view.setTab(tabItem.modelData)
        }
      }
    }
  }

  Item {
    id: pageArea
    anchors.top: tabsRow.bottom
    anchors.topMargin: Style.space(16)
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.bottom: parent.bottom

    // ---- Day ---------------------------------------------------------------
    Item {
      anchors.fill: parent
      visible: view.tab === "day"

      Column {
        anchors.fill: parent
        spacing: Style.space(16)

        Row {
          id: dayCards
          width: parent.width
          height: Style.space(122)
          spacing: Style.space(14)

          Rectangle {
            width: (parent.width - Style.space(28)) / 3
            height: parent.height
            radius: Style.space(14)
            color: view.panelFill
            border.width: Math.max(1, Style.space(1))
            border.color: view.panelBorder

            Column {
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              anchors.margins: Style.space(18)
              spacing: Style.space(5)

              Text {
                textFormat: Text.PlainText
                text: view.strings.t("stats.day.focus")
                color: view.dimForeground
                font.family: view.uiFont
                font.pixelSize: Style.font.caption
                font.letterSpacing: 1
              }
              Text {
                textFormat: Text.PlainText
                text: view.fmtClock(view.todayLive)
                color: view.foreground
                font.family: view.uiFont
                font.pixelSize: Style.font.heading
                font.bold: true
              }
              Text {
                textFormat: Text.PlainText
                text: view.today.sessions === 1 ? view.strings.t("stats.day.sessionOne")
                  : view.strings.t("stats.day.sessions").arg(view.today.sessions)
                color: view.dimForeground
                font.family: view.uiFont
                font.pixelSize: Style.font.bodySmall
              }
            }
          }

          Rectangle {
            width: (parent.width - Style.space(28)) / 3
            height: parent.height
            radius: Style.space(14)
            color: view.panelFill
            border.width: Math.max(1, Style.space(1))
            border.color: view.panelBorder

            Column {
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              anchors.margins: Style.space(18)
              spacing: Style.space(5)

              Text {
                textFormat: Text.PlainText
                text: view.strings.t("settings.goal")
                color: view.dimForeground
                font.family: view.uiFont
                font.pixelSize: Style.font.caption
                font.letterSpacing: 1
              }
              Text {
                textFormat: Text.PlainText
                text: view.goalSec > 0 ? Math.min(100, Math.round(view.todayLive * 100 / view.goalSec)) + "%" : "—"
                color: view.accentColor
                font.family: view.uiFont
                font.pixelSize: Style.font.heading
                font.bold: true
              }
              Rectangle {
                width: parent.width
                height: Math.max(4, Style.space(5))
                radius: height / 2
                color: view.faintForeground
                Rectangle {
                  width: parent.width * (view.goalSec > 0 ? Math.min(1, view.todayLive / view.goalSec) : 0)
                  height: parent.height
                  radius: parent.radius
                  color: view.accentColor
                }
              }
              Text {
                textFormat: Text.PlainText
                text: view.goalSec > 0 ? view.strings.t("stats.day.goalSub").arg(view.fmtClock(view.todayLive)).arg(view.fmtClock(view.goalSec)) : view.strings.t("stats.day.noGoal")
                color: view.dimForeground
                font.family: view.uiFont
                font.pixelSize: Style.font.caption
                elide: Text.ElideRight
                width: parent.width
              }
            }
          }

          Rectangle {
            width: (parent.width - Style.space(28)) / 3
            height: parent.height
            radius: Style.space(14)
            color: view.panelFill
            border.width: Math.max(1, Style.space(1))
            border.color: view.panelBorder

            Column {
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              anchors.margins: Style.space(18)
              spacing: Style.space(5)

              Text {
                textFormat: Text.PlainText
                text: view.strings.t("stats.day.streakLabel")
                color: view.dimForeground
                font.family: view.uiFont
                font.pixelSize: Style.font.caption
                font.letterSpacing: 1
                elide: Text.ElideRight
                width: parent.width
              }
              Text {
                textFormat: Text.PlainText
                text: String(view.streakDays)
                color: view.foreground
                font.family: view.uiFont
                font.pixelSize: Style.font.heading
                font.bold: true
              }
              Text {
                textFormat: Text.PlainText
                text: view.strings.t("stats.day.streakUnit")
                color: view.dimForeground
                font.family: view.uiFont
                font.pixelSize: Style.font.bodySmall
                elide: Text.ElideRight
                width: parent.width
              }
            }
          }
        }

        Row {
          width: parent.width
          height: parent.height - dayCards.height - Style.space(16)
          spacing: Style.space(16)

          Rectangle {
            id: daySessionsPanel
            width: parent.width * 0.58
            height: parent.height
            radius: Style.space(14)
            color: view.panelFill
            border.width: Math.max(1, Style.space(1))
            border.color: view.panelBorder

            Column {
              anchors.fill: parent
              anchors.margins: Style.space(18)
              spacing: Style.space(10)

              Text {
                textFormat: Text.PlainText
                text: view.strings.t("stats.day.recent")
                color: view.dimForeground
                font.family: view.uiFont
                font.pixelSize: Style.font.bodySmall
                font.bold: true
              }

              Flickable {
                id: sessionFlick
                width: parent.width
                height: parent.height - y
                clip: true
                contentWidth: width
                contentHeight: sessionList.height
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.VerticalFlick
                interactive: contentHeight > height

                WheelScroll {
                  flickable: sessionFlick
                  stepHeight: Style.space(46)
                }

                Column {
                  id: sessionList
                  width: parent.width
                  spacing: Style.space(2)

                  Text {
                    textFormat: Text.PlainText
                    visible: view.recentSessions.length === 0
                    text: view.strings.t("stats.day.empty")
                    color: view.dimForeground
                    font.family: view.uiFont
                    font.pixelSize: Style.font.bodySmall
                  }

                  Repeater {
                    model: view.recentSessions
                    Item {
                      required property var modelData
                      width: sessionList.width
                      height: Style.space(42)

                      Row {
                        anchors.fill: parent
                        spacing: Style.space(12)

                        Text {
                          textFormat: Text.PlainText
                          text: view.fmtSessionDate(modelData.endedAt)
                          color: view.dimForeground
                          font.family: view.uiFont
                          font.pixelSize: Style.font.bodySmall
                          width: Style.space(96)
                          anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                          textFormat: Text.PlainText
                          text: view.fmtClock(modelData.focusSec)
                          color: view.foreground
                          font.family: view.uiFont
                          font.pixelSize: Style.font.bodySmall
                          font.bold: true
                          width: Style.space(68)
                          anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                          textFormat: Text.PlainText
                          text: view.sessionModeLabel(modelData.mode)
                            + (modelData.status === "abandoned" ? " · " + view.sessionStatusLabel(modelData.status) : "")
                          color: modelData.status === "abandoned" ? view.urgentColor : view.dimForeground
                          font.family: view.uiFont
                          font.pixelSize: Style.font.caption
                          elide: Text.ElideRight
                          width: Style.space(160)
                          anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                          textFormat: Text.PlainText
                          text: modelData.task.length > 0 ? modelData.task : view.strings.t("task.none")
                          color: view.dimForeground
                          font.family: view.uiFont
                          font.pixelSize: Style.font.caption
                          elide: Text.ElideRight
                          anchors.verticalCenter: parent.verticalCenter
                          width: Math.max(0, parent.width - Style.space(96) - Style.space(68) - Style.space(160) - Style.space(36))
                        }
                      }
                      Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: Math.max(1, Style.space(1))
                        color: view.panelBorder
                      }
                    }
                  }
                }
              }
            }
          }

          Rectangle {
            width: parent.width - daySessionsPanel.width - Style.space(16)
            height: parent.height
            radius: Style.space(14)
            color: view.panelFill
            border.width: Math.max(1, Style.space(1))
            border.color: view.panelBorder

            Column {
              anchors.fill: parent
              anchors.margins: Style.space(18)
              spacing: Style.space(8)

              Text {
                textFormat: Text.PlainText
                text: view.strings.t("stats.week.title")
                color: view.dimForeground
                font.family: view.uiFont
                font.pixelSize: Style.font.bodySmall
                font.bold: true
              }
              Text {
                textFormat: Text.PlainText
                text: view.fmtClock(view.weekTotal)
                color: view.foreground
                font.family: view.uiFont
                font.pixelSize: Style.font.title
                font.bold: true
              }
              Item {
                width: parent.width
                height: parent.height - y
                Row {
                  anchors.fill: parent
                  anchors.bottomMargin: Style.space(20)
                  spacing: Style.space(6)
                  Repeater {
                    model: view.weekDays
                    Item {
                      required property var modelData
                      width: (parent.width - Style.space(6) * 6) / 7
                      height: parent.height
                      Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        width: Math.min(parent.width * 0.62, Style.space(28))
                        height: Math.max(2, parent.height * (modelData.secs / view.weekMax))
                        radius: width / 2
                        color: modelData.isToday ? view.accentColor : Qt.rgba(view.accentColor.r, view.accentColor.g, view.accentColor.b, 0.45)
                      }
                      Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: -Style.space(18)
                        textFormat: Text.PlainText
                        text: modelData.wd
                        color: modelData.isToday ? view.foreground : view.dimForeground
                        font.family: view.uiFont
                        font.pixelSize: Style.font.caption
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

    // ---- Week --------------------------------------------------------------
    Item {
      anchors.fill: parent
      visible: view.tab === "week"

      Column {
        anchors.fill: parent
        spacing: Style.space(16)

        Row {
          id: weekCards
          width: parent.width
          height: Style.space(112)
          spacing: Style.space(14)

          Rectangle {
            width: (parent.width - Style.space(28)) / 3
            height: parent.height
            radius: Style.space(14)
            color: view.panelFill
            border.width: Math.max(1, Style.space(1))
            border.color: view.panelBorder
            Column {
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              anchors.margins: Style.space(18)
              spacing: Style.space(5)
              Text {
                textFormat: Text.PlainText
                text: view.strings.t("stats.week.title")
                color: view.dimForeground
                font.family: view.uiFont
                font.pixelSize: Style.font.caption
                font.letterSpacing: 1
              }
              Text {
                textFormat: Text.PlainText
                text: view.fmtClock(view.weekTotal)
                color: view.foreground
                font.family: view.uiFont
                font.pixelSize: Style.font.heading
                font.bold: true
              }
            }
          }
          Rectangle {
            width: (parent.width - Style.space(28)) / 3
            height: parent.height
            radius: Style.space(14)
            color: view.panelFill
            border.width: Math.max(1, Style.space(1))
            border.color: view.panelBorder
            Column {
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              anchors.margins: Style.space(18)
              spacing: Style.space(5)
              Text {
                textFormat: Text.PlainText
                text: view.strings.t("stats.week.average")
                color: view.dimForeground
                font.family: view.uiFont
                font.pixelSize: Style.font.caption
                font.letterSpacing: 1
              }
              Text {
                textFormat: Text.PlainText
                text: view.fmtClock(view.weekAverage)
                color: view.foreground
                font.family: view.uiFont
                font.pixelSize: Style.font.heading
                font.bold: true
              }
            }
          }
          Rectangle {
            width: (parent.width - Style.space(28)) / 3
            height: parent.height
            radius: Style.space(14)
            color: view.panelFill
            border.width: Math.max(1, Style.space(1))
            border.color: view.panelBorder
            Column {
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              anchors.margins: Style.space(18)
              spacing: Style.space(5)
              Text {
                textFormat: Text.PlainText
                text: view.strings.t("stats.week.best")
                color: view.dimForeground
                font.family: view.uiFont
                font.pixelSize: Style.font.caption
                font.letterSpacing: 1
              }
              Text {
                textFormat: Text.PlainText
                text: view.weekBest.secs > 0 ? view.weekBest.label + " · " + view.fmtClock(view.weekBest.secs) : "—"
                color: view.foreground
                font.family: view.uiFont
                font.pixelSize: Style.font.title
                font.bold: true
              }
            }
          }
        }

        Rectangle {
          width: parent.width
          height: parent.height - weekCards.height - Style.space(16)
          radius: Style.space(14)
          color: view.panelFill
          border.width: Math.max(1, Style.space(1))
          border.color: view.panelBorder

          Item {
            anchors.fill: parent
            anchors.margins: Style.space(22)

            Row {
              anchors.fill: parent
              spacing: Style.space(12)

              Repeater {
                model: view.weekDays
                Item {
                  required property var modelData
                  width: (parent.width - Style.space(12) * 6) / 7
                  height: parent.height

                  Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    textFormat: Text.PlainText
                    text: modelData.secs > 0 ? view.fmtClock(modelData.secs) : "0m"
                    color: modelData.isToday ? view.foreground : view.dimForeground
                    font.family: view.uiFont
                    font.pixelSize: Style.font.caption
                  }

                  Rectangle {
                    id: weekBar
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: dayLabel.top
                    anchors.bottomMargin: Style.space(10)
                    width: Math.min(parent.width * 0.56, Style.space(60))
                    height: Math.max(3, (parent.height - Style.space(56)) * (modelData.secs / view.weekMax))
                    radius: Style.space(8)
                    color: modelData.secs > 0
                      ? (modelData.isToday ? view.accentColor : Qt.rgba(view.accentColor.r, view.accentColor.g, view.accentColor.b, 0.48))
                      : view.faintForeground
                  }

                  Text {
                    id: dayLabel
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    textFormat: Text.PlainText
                    text: modelData.wd + " " + modelData.day
                    color: modelData.isToday ? view.accentColor : view.dimForeground
                    font.family: view.uiFont
                    font.pixelSize: Style.font.bodySmall
                    font.bold: modelData.isToday
                  }
                }
              }
            }
          }
        }
      }
    }

    // ---- Month -------------------------------------------------------------
    Item {
      anchors.fill: parent
      visible: view.tab === "month"

      Flickable {
        id: monthFlick
        objectName: "statsMonthFlick"
        anchors.fill: parent
        clip: true
        contentWidth: width
        contentHeight: monthColumn.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick
        interactive: contentHeight > height

        WheelScroll {
          flickable: monthFlick
          stepHeight: Style.space(90)
        }

      Column {
        id: monthColumn
        width: monthFlick.width
        spacing: Style.space(16)

        Item {
          id: monthHeader
          width: parent.width
          height: Style.space(36)

          Row {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(12)

            Button {
              fontFamily: view.uiFont
              focusable: false
              bordered: true
              text: view.strings.t("stats.month.prev")
              fontSize: Style.font.caption
              foreground: view.foreground
              accent: view.accentColor
              onClicked: view.shiftMonth(1)
            }
            Text {
              textFormat: Text.PlainText
              text: view.monthNames[view.monthData.month - 1] + " " + view.monthData.year
              color: view.foreground
              font.family: view.uiFont
              font.pixelSize: Style.font.title
              font.bold: true
              anchors.verticalCenter: parent.verticalCenter
            }
            Button {
              fontFamily: view.uiFont
              focusable: false
              bordered: true
              text: view.strings.t("stats.month.next")
              fontSize: Style.font.caption
              foreground: view.foreground
              accent: view.accentColor
              onClicked: view.shiftMonth(-1)
            }
          }
          Text {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: view.strings.t("stats.month.total").arg(view.fmtClock(view.monthData.total))
            color: view.accentColor
            font.family: view.uiFont
            font.pixelSize: Style.font.title
            font.bold: true
          }
        }

        Row {
          width: parent.width
          height: Math.max(Style.space(430), monthFlick.height - monthHeader.height - Style.space(16))
          spacing: Style.space(16)

          Rectangle {
            id: calendarPanel
            width: parent.width - monthRight.width - Style.space(16)
            height: parent.height
            radius: Style.space(14)
            color: view.panelFill
            border.width: Math.max(1, Style.space(1))
            border.color: view.panelBorder

            Item {
              id: calContent
              anchors.fill: parent
              anchors.margins: Style.space(18)
              readonly property real gap: Style.space(8)
              readonly property real cellW: (width - gap * 6) / 7
              readonly property real cellH: Math.max(Style.space(38), (height - Style.space(24) - Style.space(10) - gap * (view.monthRows - 1)) / view.monthRows)

              Row {
                id: calWeekdays
                width: parent.width
                height: Style.space(24)
                spacing: calContent.gap
                Repeater {
                  model: view.dayNames
                  Text {
                    required property string modelData
                    width: calContent.cellW
                    textFormat: Text.PlainText
                    text: modelData
                    horizontalAlignment: Text.AlignHCenter
                    color: view.dimForeground
                    font.family: view.uiFont
                    font.pixelSize: Style.font.caption
                  }
                }
              }

              Grid {
                anchors.top: calWeekdays.bottom
                anchors.topMargin: Style.space(10)
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                columns: 7
                columnSpacing: calContent.gap
                rowSpacing: calContent.gap

                Repeater {
                  model: view.monthCells
                  Rectangle {
                    required property var modelData
                    width: calContent.cellW
                    height: Math.min(calContent.cellH, Style.space(140))
                    radius: Style.space(10)
                    color: modelData.blank ? "transparent"
                      : (modelData.secs > 0 ? view.cellColor(modelData.secs) : Qt.rgba(view.foreground.r, view.foreground.g, view.foreground.b, 0.055))
                    border.width: !modelData.blank && modelData.isToday ? Math.max(1, Style.space(1)) : 0
                    border.color: !modelData.blank && modelData.isToday ? view.foreground : "transparent"
                    opacity: modelData.blank ? 0 : 1

                    Column {
                      anchors.centerIn: parent
                      spacing: Style.space(2)
                      Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        textFormat: Text.PlainText
                        text: modelData.blank ? "" : String(modelData.day)
                        color: modelData.isToday ? view.cellTextColor(modelData.secs) : (modelData.secs > 0 ? view.cellTextColor(modelData.secs) : view.dimForeground)
                        font.family: view.uiFont
                        font.pixelSize: Style.font.bodySmall
                        font.bold: modelData.blank ? false : modelData.isToday === true
                      }
                      Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: !modelData.blank && modelData.secs > 0
                        textFormat: Text.PlainText
                        text: modelData.blank || !(modelData.secs > 0) ? "" : view.fmtClock(modelData.secs)
                        color: view.cellTextColor(modelData.secs)
                        font.family: view.uiFont
                        font.pixelSize: Style.font.caption
                        opacity: 0.85
                      }
                    }
                  }
                }
              }
            }
          }

          Item {
            id: monthRight
            width: Math.min(Style.space(340), parent.width * 0.32)
            height: parent.height

            Column {
              width: parent.width
              spacing: Style.space(16)

              Rectangle {
                id: summaryPanel
                width: parent.width
                height: summaryCol.implicitHeight + Style.space(40)
                radius: Style.space(14)
                color: view.panelFill
                border.width: Math.max(1, Style.space(1))
                border.color: view.panelBorder

                Column {
                  id: summaryCol
                  anchors.left: parent.left
                  anchors.right: parent.right
                  anchors.top: parent.top
                  anchors.margins: Style.space(20)
                  spacing: Style.space(16)

                  Text {
                    textFormat: Text.PlainText
                    text: view.strings.t("stats.month.total").arg(view.fmtClock(view.monthData.total))
                    color: view.foreground
                    font.family: view.uiFont
                    font.pixelSize: Style.font.title
                    font.bold: true
                    elide: Text.ElideRight
                    width: parent.width
                  }

                  Row {
                    width: parent.width
                    Text {
                      width: parent.width * 0.58
                      textFormat: Text.PlainText
                      text: view.strings.t("stats.month.activeDays")
                      color: view.dimForeground
                      font.family: view.uiFont
                      font.pixelSize: Style.font.bodySmall
                    }
                    Text {
                      width: parent.width * 0.42
                      textFormat: Text.PlainText
                      text: view.monthActiveDays + " / " + view.monthData.days.length
                      horizontalAlignment: Text.AlignRight
                      color: view.foreground
                      font.family: view.uiFont
                      font.pixelSize: Style.font.bodySmall
                      font.bold: true
                    }
                  }
                  Row {
                    width: parent.width
                    Text {
                      width: parent.width * 0.58
                      textFormat: Text.PlainText
                      text: view.strings.t("stats.month.average")
                      color: view.dimForeground
                      font.family: view.uiFont
                      font.pixelSize: Style.font.bodySmall
                    }
                    Text {
                      width: parent.width * 0.42
                      textFormat: Text.PlainText
                      text: view.fmtClock(view.monthAverage)
                      horizontalAlignment: Text.AlignRight
                      color: view.foreground
                      font.family: view.uiFont
                      font.pixelSize: Style.font.bodySmall
                      font.bold: true
                    }
                  }
                  Row {
                    width: parent.width
                    Text {
                      width: parent.width * 0.48
                      textFormat: Text.PlainText
                      text: view.strings.t("stats.month.best")
                      color: view.dimForeground
                      font.family: view.uiFont
                      font.pixelSize: Style.font.bodySmall
                    }
                    Text {
                      width: parent.width * 0.52
                      textFormat: Text.PlainText
                      text: view.monthBest.secs > 0 ? view.fmtDayKey(view.monthBest.key) + " · " + view.fmtClock(view.monthBest.secs) : "—"
                      horizontalAlignment: Text.AlignRight
                      color: view.foreground
                      font.family: view.uiFont
                      font.pixelSize: Style.font.bodySmall
                      font.bold: true
                      elide: Text.ElideRight
                    }
                  }

                  Rectangle {
                    width: parent.width
                    height: Math.max(1, Style.space(1))
                    color: view.panelBorder
                  }

                  Text {
                    textFormat: Text.PlainText
                    text: view.strings.t("stats.month.legend")
                    color: view.dimForeground
                    font.family: view.uiFont
                    font.pixelSize: Style.font.caption
                  }
                  Row {
                    spacing: Style.space(6)
                    Repeater {
                      model: [0.12, 0.26, 0.42, 0.58, 0.74]
                      Rectangle {
                        required property real modelData
                        width: Style.space(18)
                        height: width
                        radius: Style.space(4)
                        color: Qt.rgba(view.accentColor.r, view.accentColor.g, view.accentColor.b, modelData)
                      }
                    }
                  }
                }
              }

              Rectangle {
                width: parent.width
                height: Math.max(Style.space(120), monthRight.height - summaryPanel.height - Style.space(16))
                radius: Style.space(14)
                color: view.panelFill
                border.width: Math.max(1, Style.space(1))
                border.color: view.panelBorder

                Column {
                  anchors.left: parent.left
                  anchors.right: parent.right
                  anchors.top: parent.top
                  anchors.margins: Style.space(20)
                  spacing: Style.space(12)

                  Text {
                    textFormat: Text.PlainText
                    text: view.strings.t("stats.month.topDays")
                    color: view.dimForeground
                    font.family: view.uiFont
                    font.pixelSize: Style.font.bodySmall
                    font.bold: true
                  }
                  Text {
                    visible: view.monthTopDays.length === 0
                    textFormat: Text.PlainText
                    text: view.strings.t("stats.day.empty")
                    color: view.dimForeground
                    font.family: view.uiFont
                    font.pixelSize: Style.font.caption
                  }
                  Repeater {
                    model: view.monthTopDays
                    Item {
                      required property var modelData
                      width: parent.width
                      height: Style.space(34)

                      Row {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        spacing: Style.space(8)
                        Text {
                          textFormat: Text.PlainText
                          text: view.fmtDayKey(modelData.date)
                          color: view.dimForeground
                          font.family: view.uiFont
                          font.pixelSize: Style.font.caption
                          width: Style.space(72)
                        }
                        Text {
                          textFormat: Text.PlainText
                          text: view.fmtClock(modelData.secs)
                          color: view.foreground
                          font.family: view.uiFont
                          font.pixelSize: Style.font.caption
                          font.bold: true
                          horizontalAlignment: Text.AlignRight
                          width: Math.max(0, parent.width - Style.space(72) - Style.space(8))
                        }
                      }
                      Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: Math.max(3, Style.space(4))
                        radius: height / 2
                        color: view.faintForeground
                        Rectangle {
                          width: parent.width * (view.monthBest.secs > 0 ? modelData.secs / view.monthBest.secs : 0)
                          height: parent.height
                          radius: parent.radius
                          color: view.accentColor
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
      }
    }

    // ---- Year --------------------------------------------------------------
    Item {
      anchors.fill: parent
      visible: view.tab === "year"

      Flickable {
        id: yearFlick
        objectName: "statsYearFlick"
        anchors.fill: parent
        clip: true
        contentWidth: width
        contentHeight: yearColumn.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick
        interactive: contentHeight > height

        WheelScroll {
          flickable: yearFlick
          stepHeight: Style.space(90)
        }

      Column {
        id: yearColumn
        width: yearFlick.width
        spacing: Style.space(16)

        Row {
          id: yearCards
          width: parent.width
          height: Style.space(112)
          spacing: Style.space(14)

          Rectangle {
            width: (parent.width - Style.space(28)) / 3
            height: parent.height
            radius: Style.space(14)
            color: view.panelFill
            border.width: Math.max(1, Style.space(1))
            border.color: view.panelBorder
            Column {
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              anchors.margins: Style.space(18)
              spacing: Style.space(5)
              Text {
                textFormat: Text.PlainText
                text: view.strings.t("stats.year.totalLabel")
                color: view.dimForeground
                font.family: view.uiFont
                font.pixelSize: Style.font.caption
                font.letterSpacing: 1
              }
              Text {
                textFormat: Text.PlainText
                text: view.yearData.year + " · " + view.fmtClock(view.yearData.total)
                color: view.foreground
                font.family: view.uiFont
                font.pixelSize: Style.font.heading
                font.bold: true
              }
            }
          }
          Rectangle {
            width: (parent.width - Style.space(28)) / 3
            height: parent.height
            radius: Style.space(14)
            color: view.panelFill
            border.width: Math.max(1, Style.space(1))
            border.color: view.panelBorder
            Column {
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              anchors.margins: Style.space(18)
              spacing: Style.space(5)
              Text {
                textFormat: Text.PlainText
                text: view.strings.t("stats.year.average")
                color: view.dimForeground
                font.family: view.uiFont
                font.pixelSize: Style.font.caption
                font.letterSpacing: 1
              }
              Text {
                textFormat: Text.PlainText
                text: view.fmtClock(view.yearAverage)
                color: view.foreground
                font.family: view.uiFont
                font.pixelSize: Style.font.heading
                font.bold: true
              }
            }
          }
          Rectangle {
            width: (parent.width - Style.space(28)) / 3
            height: parent.height
            radius: Style.space(14)
            color: view.panelFill
            border.width: Math.max(1, Style.space(1))
            border.color: view.panelBorder
            Column {
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              anchors.margins: Style.space(18)
              spacing: Style.space(5)
              Text {
                textFormat: Text.PlainText
                text: view.strings.t("stats.year.best")
                color: view.dimForeground
                font.family: view.uiFont
                font.pixelSize: Style.font.caption
                font.letterSpacing: 1
              }
              Text {
                textFormat: Text.PlainText
                text: view.yearBest.secs > 0 ? view.monthNames[view.yearBest.month - 1] + " · " + view.fmtClock(view.yearBest.secs) : "—"
                color: view.foreground
                font.family: view.uiFont
                font.pixelSize: Style.font.title
                font.bold: true
              }
            }
          }
        }

        Item {
          id: yearArea
          width: parent.width
          height: Math.max(Style.space(420), yearFlick.height - yearCards.height - Style.space(16))
          readonly property real gap: Style.space(12)
          readonly property real cellW: (width - gap * 3) / 4
          readonly property real cellH: (height - gap * 2) / 3

          Grid {
            anchors.fill: parent
            columns: 4
            columnSpacing: yearArea.gap
            rowSpacing: yearArea.gap

            Repeater {
              model: view.yearData.months
              Rectangle {
                id: yearTile
                required property var modelData
                readonly property bool selected: view.selectedYearMonth === modelData.month - 1
                readonly property var cells: view.yearCells(modelData)

                width: yearArea.cellW
                height: yearArea.cellH
                radius: Style.space(12)
                color: selected
                  ? Qt.rgba(view.accentColor.r, view.accentColor.g, view.accentColor.b, 0.08)
                  : view.panelFill
                border.width: selected ? Math.max(1, Style.space(2)) : Math.max(1, Style.space(1))
                border.color: selected
                  ? view.accentColor
                  : (modelData.secs > 0 ? Qt.rgba(view.accentColor.r, view.accentColor.g, view.accentColor.b, 0.28) : view.panelBorder)

                MouseArea {
                  anchors.fill: parent
                  acceptedButtons: Qt.LeftButton
                  onClicked: {
                    view.selectedYearMonth = yearTile.modelData.month - 1
                    view.openYearMonth(view.yearData.year, yearTile.modelData.month)
                  }
                }

                Item {
                  anchors.fill: parent
                  anchors.margins: Style.space(12)

                  Row {
                    id: tileHeader
                    width: parent.width
                    height: Style.space(20)
                    Text {
                      textFormat: Text.PlainText
                      text: view.monthNames[yearTile.modelData.month - 1]
                      color: yearTile.modelData.secs > 0 ? view.foreground : view.dimForeground
                      font.family: view.uiFont
                      font.pixelSize: Style.font.bodySmall
                      font.bold: true
                      width: parent.width * 0.35
                      anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                      textFormat: Text.PlainText
                      text: yearTile.modelData.secs > 0 ? view.fmtClock(yearTile.modelData.secs) : view.strings.t("stats.year.empty")
                      color: yearTile.modelData.secs > 0 ? view.accentColor : view.dimForeground
                      font.family: view.uiFont
                      font.pixelSize: Style.font.caption
                      horizontalAlignment: Text.AlignRight
                      width: parent.width * 0.65
                      anchors.verticalCenter: parent.verticalCenter
                      elide: Text.ElideRight
                    }
                  }

                  Item {
                    id: miniCal
                    anchors.top: tileHeader.bottom
                    anchors.topMargin: Style.space(6)
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    readonly property real gap: Style.space(2)
                    readonly property real cw: (width - gap * 6) / 7
                    readonly property real ch: (height - gap * 5) / 6

                    Grid {
                      anchors.fill: parent
                      columns: 7
                      columnSpacing: miniCal.gap
                      rowSpacing: miniCal.gap
                      Repeater {
                        model: yearTile.cells
                        Rectangle {
                          required property var modelData
                          width: miniCal.cw
                          height: miniCal.ch
                          radius: Math.max(2, Math.min(Style.space(4), miniCal.ch * 0.22))
                          color: modelData.blank ? "transparent"
                            : (modelData.secs > 0 ? view.cellColor(modelData.secs)
                              : Qt.rgba(view.foreground.r, view.foreground.g, view.foreground.b, 0.055))
                          border.width: !modelData.blank && modelData.isToday ? Math.max(1, Style.space(1)) : 0
                          border.color: !modelData.blank && modelData.isToday ? view.foreground : "transparent"
                          opacity: modelData.blank ? 0 : 1
                          Text {
                            anchors.centerIn: parent
                            textFormat: Text.PlainText
                            text: modelData.blank ? "" : String(modelData.day)
                            color: modelData.isToday ? view.cellTextColor(modelData.secs) : (modelData.secs > 0 ? view.cellTextColor(modelData.secs) : view.dimForeground)
                            font.family: view.uiFont
                            font.pixelSize: Math.max(6, Math.min(Style.font.caption, miniCal.ch * 0.62))
                            font.bold: modelData.isToday === true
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
      }
      }
    }
  }
}
