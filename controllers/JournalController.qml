import QtQuick
import Quickshell
import Quickshell.Io
import "../Model.js" as Model

// Owns private Journal I/O: day loading/autosave, background OpenCode
// analysis through bin/omafocus-journal, and the configured Omarchy dictation
// backend. No filesystem access in QML and no long-lived daemon.
Item {
  id: root

  property var service: null
  property string helperPath: ""
  property string model: Model.JOURNAL_MODEL
  property bool alive: true
  property bool initialized: false

  property var days: []
  property bool listLoading: false
  property string query: ""
  property string listError: ""

  property var profile: emptyProfile()
  property string currentDate: ""
  property bool currentExists: false
  property var currentAnalysis: null
  property double currentUpdatedAt: 0
  property int loadRevision: 0
  property bool loadingDay: false
  property string loadError: ""

  property string draftDate: ""
  property string draftBody: ""
  property int draftMood: 0
  property var draftTags: []
  property bool draftDirty: false
  property int draftRevision: 0
  property string saveState: ""
  property string saveError: ""
  property double savedAt: 0

  property string dictationState: "idle"
  property string dictationError: ""
  property string dictationCommand: ""
  property bool dictationPendingStop: false

  property bool analysisRunning: false
  property string analysisDate: ""
  property string analysisState: "idle"
  property string analysisError: ""
  readonly property bool currentAnalyzing: root.analysisRunning && root.analysisDate === root.currentDate

  property string pendingOpenDate: ""
  property string pendingReadDate: ""
  property string readTarget: ""
  property string readLine: ""
  property string readError: ""
  property bool readOverflow: false

  property bool listQueued: false
  property string pendingQuery: ""
  property string listLine: ""
  property bool listOverflow: false
  property string listStderr: ""

  property bool writeQueued: false
  property string writingDate: ""
  property int writingRevision: -1
  property string writingPayload: ""
  property string writeLine: ""
  property string writeError: ""

  property string analyzeLine: ""
  property string analyzeError: ""
  property bool analyzeOverflow: false
  property var analysisQueue: []

  readonly property string resolvedModel: {
    var configured = String(Quickshell.env("OMAFOCUS_OPENCODE_MODEL") || "").trim().slice(0, 120)
    return configured.length > 0 ? configured : root.model
  }

  readonly property string dictationCmd: (service && service.omarchyRoot ? service.omarchyRoot : "/usr/share/omarchy")
    + "/bin/omarchy-dictation"

  function emptyProfile() {
    return {
      updatedAt: 0, daysAnalyzed: 0, tags: [], weakSubjects: [],
      studyHours: 0, questionsDone: 0, scores: [], todos: [],
      personalLife: [], relationships: [], moodAverage: null, profileNote: ""
    }
  }

  function cleanError(text) {
    var value = String(text || "").replace(/[\u0000-\u001f\u007f]/g, " ").replace(/\s+/g, " ").trim()
    return value.slice(0, 300)
  }

  function todayKey() {
    return Model.dateKey(Date.now(), 0)
  }

  function validDate(value) {
    if (!/^\d{4}-\d{2}-\d{2}$/.test(String(value || ""))) return false
    var d = Model.dateFromKey(value)
    return !!d
  }

  function dateLabel(date) {
    if (!root.validDate(date)) return date
    var d = new Date(Number(date.slice(0, 4)), Number(date.slice(5, 7)) - 1, Number(date.slice(8, 10)), 12, 0, 0)
    return Qt.formatDate(d, "ddd, MMM d")
  }

  function ensureLoaded() {
    if (root.initialized || !root.service || !root.service.ready || root.helperPath.length === 0) return
    root.initialized = true
    root.refresh("")
    if (root.currentDate.length === 0) root.openDay(root.todayKey())
  }

  // ---- Day list / search ---------------------------------------------------

  function refresh(queryText) {
    if (!root.alive || root.helperPath.length === 0) return
    var q = String(queryText === undefined || queryText === null ? root.query : queryText).trim().slice(0, 120)
    root.query = q
    if (listProc.running) {
      root.pendingQuery = q
      root.listQueued = true
      return
    }
    root.startList(q)
  }

  function startList(q) {
    root.listQueued = false
    root.pendingQuery = ""
    root.listLoading = true
    root.listError = ""
    root.listStderr = ""
    root.listLine = ""
    root.listOverflow = false
    var cmd = ["/usr/bin/python3", "-I", "-S", root.helperPath, "list"]
    if (q.length > 0) cmd.push("--query", q)
    listProc.command = cmd
    listProc.running = true
  }

  Process {
    id: listProc
    stdout: SplitParser {
      onRead: function(line) {
        if (line.length > 600000) root.listOverflow = true
        else root.listLine = line
      }
    }
    stderr: SplitParser {
      onRead: function(line) {
        if (root.listStderr.length < 400) root.listStderr += String(line).slice(0, 200)
      }
    }
    onExited: function(code) {
      root.listLoading = false
      if (!root.alive) return
      if (code === 0 && !root.listOverflow) {
        var parsed = null
        try { parsed = JSON.parse(root.listLine) } catch (error) { parsed = null }
        if (parsed && Array.isArray(parsed.days)) {
          root.days = parsed.days
          root.listError = ""
        } else {
          root.listError = root.stringsInvalidList()
        }
      } else {
        root.listError = root.listOverflow ? root.stringsInvalidList()
          : (root.cleanError(root.listStderr) || root.stringsListFailed())
      }
      if (root.listQueued) {
        var q = root.pendingQuery
        root.startList(q)
      }
    }
  }

  function stringsInvalidList() { return "Journal index could not be read." }
  function stringsListFailed() { return "Could not list journal entries." }

  // ---- Read day ------------------------------------------------------------

  function openDay(date) {
    if (!root.alive || !root.validDate(date)) return
    if (root.draftDirty && root.draftDate.length > 0) {
      root.pendingOpenDate = date
      root.flush()
      return
    }
    if (writeProc.running) {
      root.pendingOpenDate = date
      return
    }
    root.requestRead(date)
  }

  function requestRead(date) {
    if (!root.validDate(date) || root.helperPath.length === 0) return
    if (readProc.running) {
      root.pendingReadDate = date
      return
    }
    root.pendingReadDate = ""
    root.readTarget = date
    root.loadingDay = true
    root.loadError = ""
    root.readLine = ""
    root.readError = ""
    root.readOverflow = false
    readProc.command = ["/usr/bin/python3", "-I", "-S", root.helperPath, "read", "--date", date]
    readProc.running = true
  }

  Process {
    id: readProc
    stdout: SplitParser {
      onRead: function(line) {
        if (line.length > 600000) root.readOverflow = true
        else root.readLine = line
      }
    }
    stderr: SplitParser {
      onRead: function(line) {
        if (root.readError.length < 400) root.readError += String(line).slice(0, 200)
      }
    }
    onExited: function(code) {
      if (!root.alive) return
      if (code !== 0 || root.readOverflow) {
        root.loadingDay = false
        root.loadError = root.readOverflow ? "Journal entry is too large."
          : (root.cleanError(root.readError) || "Could not read the journal entry.")
        root.pendingReadDate = ""
        return
      }
      var parsed = null
      try { parsed = JSON.parse(root.readLine) } catch (error) { parsed = null }
      if (!parsed || !parsed.ok || !root.validDate(parsed.date)) {
        root.loadingDay = false
        root.loadError = "Journal entry could not be read."
        root.pendingReadDate = ""
        return
      }
      if (root.pendingReadDate.length > 0) {
        var next = root.pendingReadDate
        root.pendingReadDate = ""
        root.requestRead(next)
        return
      }
      root.loadingDay = false
      root.loadError = ""
      root.currentDate = parsed.date
      root.currentExists = parsed.exists === true
      root.currentUpdatedAt = Number(parsed.updatedAt) || 0
      root.currentAnalysis = parsed.analysis && typeof parsed.analysis === "object" ? parsed.analysis : null
      root.profile = parsed.profile && typeof parsed.profile === "object" ? parsed.profile : root.emptyProfile()
      root.draftDate = parsed.date
      root.draftBody = parsed.exists === true ? String(parsed.body || "") : ""
      root.draftMood = parsed.exists === true ? Math.max(0, Math.min(5, Math.round(Number(parsed.mood) || 0))) : 0
      root.draftTags = parsed.exists === true && Array.isArray(parsed.tags) ? parsed.tags.slice(0, Model.MAX_JOURNAL_TAGS) : []
      root.draftDirty = false
      root.saveState = parsed.exists === true ? "saved" : "new"
      root.saveError = ""
      root.analysisError = ""
      root.analysisState = root.analysisRunning ? "analyzing" : "idle"
      root.loadRevision += 1
    }
  }

  // ---- Draft / autosave ----------------------------------------------------

  function sameTags(a, b) {
    if (!Array.isArray(a) || !Array.isArray(b) || a.length !== b.length) return false
    for (var i = 0; i < a.length; i++) if (a[i] !== b[i]) return false
    return true
  }

  function editDraft(bodyText, moodValue, tagsValue) {
    if (!root.alive || root.currentDate.length === 0 || root.loadingDay) return
    var nextBody = String(bodyText === undefined || bodyText === null ? root.draftBody : bodyText)
    var nextMood = Math.max(0, Math.min(5, Math.round(Number(moodValue) || 0)))
    var nextTags = Array.isArray(tagsValue) ? tagsValue.slice(0, Model.MAX_JOURNAL_TAGS) : root.draftTags
    var changed = nextBody !== root.draftBody || nextMood !== root.draftMood || !root.sameTags(nextTags, root.draftTags)
    if (!changed) return
    root.draftBody = nextBody
    root.draftMood = nextMood
    root.draftTags = nextTags
    root.draftDirty = true
    root.draftRevision += 1
    if (root.saveState !== "saving") root.saveState = "editing"
    root.saveError = ""
    saveTimer.restart()
  }

  function addTag(raw) {
    var text = String(raw || "").replace(/[\u0000-\u001f\u007f]/g, " ").replace(/\s+/g, " ").trim()
    if (text.charAt(0) === "#") text = text.slice(1).trim()
    if (text.length === 0) return false
    if (text.length > Model.MAX_JOURNAL_TAG_LENGTH) return false
    var next = (root.draftTags || []).slice()
    for (var i = 0; i < next.length; i++) if (String(next[i]).toLowerCase() === text.toLowerCase()) return false
    if (next.length >= Model.MAX_JOURNAL_TAGS) return false
    next.push(text)
    root.editDraft(root.draftBody, root.draftMood, next)
    return true
  }

  function removeTag(text) {
    var next = []
    var key = String(text || "").toLowerCase()
    var tags = root.draftTags || []
    for (var i = 0; i < tags.length; i++) if (String(tags[i]).toLowerCase() !== key) next.push(tags[i])
    root.editDraft(root.draftBody, root.draftMood, next)
  }

  function setMood(value) {
    var next = Math.max(0, Math.min(5, Math.round(Number(value) || 0)))
    root.editDraft(root.draftBody, next, root.draftTags)
  }

  function flush() {
    if (saveTimer.running) saveTimer.stop()
    if (!root.draftDirty || root.draftDate.length === 0) return
    if (writeProc.running) {
      root.writeQueued = true
      return
    }
    root.startWrite()
  }

  function startWrite() {
    if (!root.draftDirty || root.draftDate.length === 0) return
    var payload = {
      "date": root.draftDate,
      "mood": root.draftMood,
      "tags": (root.draftTags || []).slice(),
      "body": String(root.draftBody || "")
    }
    var line = JSON.stringify(payload) + "\n"
    if (line.length > 700 * 1024) {
      root.saveState = "error"
      root.saveError = "Journal entry is too large to save."
      return
    }
    root.writingDate = payload.date
    root.writingRevision = root.draftRevision
    root.writingPayload = line
    root.writeQueued = false
    root.writeLine = ""
    root.writeError = ""
    root.saveState = "saving"
    root.saveError = ""
    writeProc.running = true
  }

  Timer {
    id: saveTimer
    interval: 650
    repeat: false
    onTriggered: root.flush()
  }

  Process {
    id: writeProc
    command: ["/usr/bin/python3", "-I", "-S", root.helperPath, "write"]
    stdinEnabled: true
    stdout: SplitParser {
      onRead: function(line) {
        if (line.length < 2000) root.writeLine = line
      }
    }
    stderr: SplitParser {
      onRead: function(line) {
        if (root.writeError.length < 400) root.writeError += String(line).slice(0, 200)
      }
    }
    onStarted: function() {
      if (root.writingPayload.length > 0) writeProc.write(root.writingPayload)
    }
    onExited: function(code) {
      if (!root.alive) return
      var ok = false
      if (code === 0) {
        try {
          var parsed = JSON.parse(root.writeLine)
          ok = parsed && parsed.ok === true
        } catch (error) { ok = false }
      }
      if (!ok) {
        root.saveState = "error"
        root.saveError = root.cleanError(root.writeError) || "Could not save the journal entry."
        root.pendingOpenDate = ""
        return
      }
      var sameDraft = root.draftDate === root.writingDate && root.draftRevision === root.writingRevision
      if (sameDraft) {
        root.draftDirty = false
        root.saveState = "saved"
      }
      root.currentExists = true
      root.savedAt = Date.now()
      root.saveError = ""
      root.refresh(root.query)
      if (!root.draftDirty) root.requestAnalysis(root.writingDate)
      if (root.pendingOpenDate.length > 0) {
        if (!root.draftDirty) {
          var nextDate = root.pendingOpenDate
          root.pendingOpenDate = ""
          root.requestRead(nextDate)
        } else {
          root.flush()
        }
        return
      }
      if (root.draftDirty) {
        if (root.writeQueued) {
          root.writeQueued = false
          root.flush()
        } else if (!saveTimer.running) {
          saveTimer.restart()
        }
      } else {
        root.writeQueued = false
      }
    }
  }

  // ---- Background OpenCode analysis ---------------------------------------

  function requestAnalysis(date) {
    if (!root.alive || !root.validDate(date) || root.helperPath.length === 0) return
    if (analyzeProc.running) {
      var queue = (root.analysisQueue || []).slice()
      if (queue.indexOf(date) === -1) {
        queue.push(date)
        while (queue.length > 32) queue.shift()
        root.analysisQueue = queue
      }
      return
    }
    root.startAnalysis(date)
  }

  function retryAnalysis() {
    if (root.currentDate.length > 0 && String(root.draftBody || "").trim().length > 0) root.requestAnalysis(root.currentDate)
  }

  function startAnalysis(date) {
    root.analysisRunning = true
    root.analysisDate = date
    root.analysisState = "analyzing"
    root.analysisError = ""
    root.analyzeLine = ""
    root.analyzeError = ""
    root.analyzeOverflow = false
    analyzeProc.command = [
      "/usr/bin/python3", "-I", "-S", root.helperPath, "analyze",
      "--date", date, "--model", root.resolvedModel
    ]
    analyzeProc.running = true
  }

  Process {
    id: analyzeProc
    stdout: SplitParser {
      onRead: function(line) {
        if (line.length > 600000) root.analyzeOverflow = true
        else root.analyzeLine = line
      }
    }
    stderr: SplitParser {
      onRead: function(line) {
        if (root.analyzeError.length < 400) root.analyzeError += String(line).slice(0, 200)
      }
    }
    onExited: function(code) {
      if (!root.alive) return
      var analyzedDate = root.analysisDate
      var parsed = null
      if (code === 0 && !root.analyzeOverflow) {
        try { parsed = JSON.parse(root.analyzeLine) } catch (error) { parsed = null }
      }
      if (code === 0 && parsed && parsed.ok === true) {
        if (parsed.profile && typeof parsed.profile === "object") root.profile = parsed.profile
        if (root.currentDate === analyzedDate) {
          if (parsed.skipped === true) root.currentAnalysis = null
          else if (parsed.analysis && typeof parsed.analysis === "object") root.currentAnalysis = parsed.analysis
        }
        root.analysisError = ""
        root.analysisState = parsed.skipped === true ? "idle" : "done"
      } else {
        root.analysisState = "error"
        if (root.analyzeOverflow) root.analysisError = "OpenCode response was too large."
        else root.analysisError = root.cleanError(root.analyzeError) || "OpenCode analysis failed."
      }
      root.analysisRunning = false
      var queue = (root.analysisQueue || []).slice()
      if (queue.length > 0) {
        root.analysisQueue = queue.slice(1)
        root.startAnalysis(queue[0])
      }
    }
  }

  // ---- Omarchy dictation backend ------------------------------------------

  function toggleDictation() {
    if (root.dictationState === "starting" || root.dictationState === "stopping") return
    if (root.dictationState === "recording") root.stopDictation()
    else root.runDictation("toggle")
  }

  function startDictation() {
    if (root.dictationState === "starting" || root.dictationState === "stopping") return
    root.dictationError = ""
    root.dictationState = "starting"
    root.dictationPendingStop = false
    root.runDictation("start")
  }

  function stopDictation() {
    if (root.dictationState === "starting") {
      root.dictationPendingStop = true
      return
    }
    if (root.dictationState === "stopping") return
    root.dictationState = "stopping"
    root.runDictation("stop")
  }

  function runDictation(action) {
    root.dictationCommand = action
    root.dictationError = ""
    dictationProc.command = [root.dictationCmd, action]
    dictationProc.running = true
  }

  Process {
    id: dictationProc
    stdout: SplitParser {
      onRead: function(line) { /* adapter pastes into the focused editor */ }
    }
    stderr: SplitParser {
      onRead: function(line) {
        if (root.dictationError.length < 300) root.dictationError += String(line).slice(0, 160)
      }
    }
    onExited: function(code) {
      if (!root.alive) return
      if (code !== 0) {
        root.dictationState = "error"
        root.dictationError = root.cleanError(root.dictationError) || "Dictation failed."
        root.dictationPendingStop = false
        return
      }
      if (root.dictationCommand === "start") {
        root.dictationState = "recording"
        if (root.dictationPendingStop) {
          root.dictationPendingStop = false
          root.stopDictation()
        }
      } else if (root.dictationCommand === "toggle") {
        root.dictationState = "idle"
        root.dictationError = ""
      } else {
        root.dictationState = "idle"
        root.dictationError = ""
      }
    }
  }

  // ---- Lifecycle -----------------------------------------------------------

  Connections {
    target: root.service
    function onReadyChanged() {
      if (root.service && root.service.ready) root.ensureLoaded()
    }
  }

  Component.onCompleted: {
    root.alive = true
  }

  Component.onDestruction: {
    root.alive = false
    if (listProc.running) listProc.running = false
    if (readProc.running) readProc.running = false
    if (writeProc.running) writeProc.running = false
    if (analyzeProc.running) analyzeProc.running = false
    if (dictationProc.running) dictationProc.running = false
  }
}
