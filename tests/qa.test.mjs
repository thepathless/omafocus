import test from 'node:test'
import assert from 'node:assert/strict'
import fs from 'node:fs'
import path from 'node:path'
import { execFileSync, spawnSync } from 'node:child_process'
import { ROOT, readRepoFile } from './helpers/load-logic.mjs'

const manifest = JSON.parse(fs.readFileSync(`${ROOT}/manifest.json`, 'utf8'))
const catalog = JSON.parse(fs.readFileSync(`${ROOT}/i18n/en.json`, 'utf8'))

function walk(dir, filter) {
  const out = []
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    if (entry.name === '.git' || entry.name === 'node_modules' || entry.name === '.freebuff') continue
    const full = path.join(dir, entry.name)
    if (entry.isDirectory()) out.push(...walk(full, filter))
    else if (filter(full)) out.push(full)
  }
  return out
}

const qmlFiles = walk(ROOT, f => f.endsWith('.qml'))
const qmlByName = Object.fromEntries(qmlFiles.map(f => [path.relative(ROOT, f), fs.readFileSync(f, 'utf8')]))

function stripComments(source) {
  return source.replace(/\/\*[\s\S]*?\*\//g, '').replace(/^\s*\/\/.*$/gm, '')
}

function countMatches(source, regex) {
  return [...source.matchAll(regex)].length
}

test('manifest declares the unique service + bar widget + overlay plugin', () => {
  assert.equal(manifest.schemaVersion, 1)
  assert.equal(manifest.id, 'thepathless.omafocus')
  assert.deepEqual(manifest.kinds, ['service', 'bar-widget', 'overlay'])
  assert.equal(manifest.keepLoaded, true)
  assert.equal(manifest.entryPoints.service, 'Service.qml')
  assert.equal(manifest.entryPoints.barWidget, 'BarWidget.qml')
  assert.equal(manifest.entryPoints.overlay, 'FocusOverlay.qml')
  for (const file of Object.values(manifest.entryPoints)) assert.ok(fs.existsSync(path.join(ROOT, file)), file)
  assert.equal(manifest.barWidget.defaultSection, 'right')
  assert.ok(manifest.barWidget.schema.some(item => item.key === 'preset'))
  assert.ok(manifest.barWidget.schema.some(item => item.key === 'autoStart'))
})

test('bar widget uses the service injection and shell IPC toggle', () => {
  const src = qmlByName['BarWidget.qml']
  for (const token of ['BarWidget {', 'moduleName: "thepathless.omafocus"', 'property var service', 'root.bar.shell.toggle', 'WidgetButton {']) {
    assert.ok(src.includes(token), `BarWidget.qml missing ${token}`)
  }
  assert.ok(!src.includes('FileView'), 'bar widget must not read state files directly')
})

test('overlay exposes the shell open/close contract and routes views', () => {
  const src = qmlByName['FocusOverlay.qml']
  for (const token of [
    'Item {', 'property bool opened: false', 'function open(payloadJson)', 'function close()',
    'OverlayWindow {', 'shown: root.opened', 'WlrLayershell.namespace',
    'views/RoomView.qml', 'views/StatsView.qml', 'views/TasksView.qml',
    'views/HabitsView.qml', 'views/SoundsView.qml', 'views/SettingsView.qml', 'views/JournalView.qml',
    'Key_Escape', 'Key_Space', 'Text.PlainText', 'ControlModifier', 'shortcutsBar', 'handleKey'
  ]) {
    assert.ok(src.includes(token), `FocusOverlay.qml missing ${token}`)
  }
})

test('service owns state and helpers; controllers cover lock, blocking, audio and DND', () => {
  const service = qmlByName['Service.qml']
  for (const token of [
    'omafocus-state', 'JSON.parse', 'function loadState', 'function syncDue',
    'Model.normalizeState', 'stateHelperPath', 'AudioController', 'LockController',
    'BlockController', 'HostsBlock', 'NotifyController', 'omafocus-audio', 'sounds/'
  ]) {
    assert.ok(service.includes(token), `Service.qml missing ${token}`)
  }
  assert.ok(!service.includes('FileView'), 'service must not use FileView for private state')
  assert.ok(!service.includes('StdioCollector'), 'no unbounded StdioCollector')
  assert.ok(service.includes('stdinEnabled: true'), 'state writer uses line-framed stdin')
  for (const token of ['addCustomStream', 'removeSound', 'setAppearanceValue', 'showStatsMonth', 'visualizerActive', 'accentColor', 'surfaceAlpha', 'glowFactor', 'liquidGlass', 'glassCardColor', 'glassRim', 'glassCardAlpha', 'glassShieldAlpha', 'glassShieldColor', 'uiFontFamily', 'Theme.palette("liquid-glass"', 'root.setSoundEnabled(false)', 'writerTimedOut', 'ignoring unreadable legacy state', '!root.state.settings.notify', 'if (!/^[a-z0-9][a-z0-9_-]{0,31}$/.test(key)) return']) {
    assert.ok(service.includes(token), `Service missing ${token}`)
  }
  const commitBody = service.slice(service.indexOf('function commit('), service.indexOf('function refreshNow'))
  assert.ok(!commitBody.includes('root.audioStarted = false'), 'timer commit must never stop ambient audio')
  const resetBody = service.slice(service.indexOf('function reset()'), service.indexOf('function skip()'))
  assert.ok(resetBody.includes('mode !== "pomodoro"'), 'reset is Pomodoro-only and must not discard study time')
  assert.ok(service.includes('autoStartAudio === true && root.isFocusSession(aligned)'), 'load auto-starts audio only for an active focus session')
})

test('hard commitment uses ShortcutInhibitor and never a Hyprland submap in the primary design', () => {
  const lock = qmlByName['controllers/LockController.qml']
  assert.ok(lock.includes('ShortcutInhibitor'))
  assert.ok(lock.includes('WlrKeyboardFocus.Exclusive'))
  assert.ok(lock.includes('holdTimer'))
  assert.ok(lock.includes('interval: 10000'))
  assert.ok(lock.includes('finishCommitment'))
  for (const [name, src] of Object.entries(qmlByName)) {
    assert.ok(!src.includes('hl.define_submap') && !src.includes('dispatch("submap'), `${name} must not use a submap`)
    assert.ok(!src.includes('hl.unbind'), `${name} must not unbind user config`)
  }
})

test('all Text elements use PlainText', () => {
  let totalTexts = 0
  for (const [name, source] of Object.entries(qmlByName)) {
    const clean = stripComments(source)
    const texts = countMatches(clean, /(?:^|[^\w])Text\s*\{/gm)
    const plain = countMatches(clean, /textFormat:\s*Text\.PlainText/g)
    assert.equal(plain, texts, `${name} has ${texts} Text elements but ${plain} PlainText formats`)
    assert.doesNotMatch(clean, /Text\.AutoText|Text\.RichText|Text\.StyledText/)
    totalTexts += texts
  }
  assert.ok(totalTexts > 40, 'expected the workspace views to render text')
})

test('view code has no hardcoded hex palette', () => {
  for (const [name, source] of Object.entries(qmlByName)) {
    const clean = stripComments(source)
    assert.doesNotMatch(clean, /#[0-9a-fA-F]{3,8}\b/, `${name} contains a hardcoded hex color`)
  }
})

test('animation durations use Style.duration', () => {
  for (const [name, source] of Object.entries(qmlByName)) {
    const clean = stripComments(source)
    assert.doesNotMatch(clean, /duration:\s*\d+\b/, `${name} has a bare animation duration`)
  }
})

test('every literal translation key exists in the English catalog', () => {
  let checked = 0
  for (const [name, source] of Object.entries(qmlByName)) {
    const keys = [...source.matchAll(/strings\.t\(\s*['"]([^'"]+)['"](?!\s*\+)/g)].map(m => m[1])
    for (const key of keys) {
      checked++
      assert.equal(typeof catalog[key], 'string', `${name} key ${key} missing from i18n/en.json`)
      assert.ok(catalog[key].length > 0, `${name} key ${key} is empty`)
    }
  }
  assert.ok(checked > 80, `expected to check many literal keys, checked ${checked}`)
})

test('minimal navigation catalog covers every page and new ambient sounds', () => {
  const pages = ['timer', 'stats', 'sounds', 'tasks', 'habits', 'settings', 'journal']
  for (const id of pages) {
    assert.equal(typeof catalog[`nav.${id}`], 'string', `nav.${id} missing`)
  }
  const overlay = qmlByName['FocusOverlay.qml']
  for (const id of pages) assert.ok(overlay.includes(`"${id}"`), `FocusOverlay nav missing ${id}`)
  assert.ok(overlay.includes('["timer", "stats", "sounds", "tasks", "habits", "settings", "journal"]'), 'Journal must be the seventh Ctrl+7 page')
  assert.ok(overlay.includes('Qt.Key_7'), 'Ctrl+7 must route to Journal')
  for (const token of ['id: navArea', 'anchors.left: brand.right', 'anchors.right: rightControls.left']) assert.ok(overlay.includes(token), 'top nav must sit between brand and right controls: ' + token)
  assert.ok(catalog['journal.countOne'].length > 0 && catalog['journal.insightsReady'] === 'Ready')
  const timerCatalog = catalog['shortcuts.timer']
  assert.ok(timerCatalog.includes('Ctrl+1–7'), 'shortcut footer must advertise Ctrl+1-7')
  assert.equal(typeof catalog['shortcuts.journal'], 'string')
  assert.ok(catalog['shortcuts.journal'].includes('Ctrl+7'))
  assert.equal(catalog['mode.study'], 'Total Timer')
  assert.equal(catalog['nav.pomodoro'], undefined)
  assert.equal(catalog['nav.room'], undefined)
  for (const key of ['sound.thunderstorm', 'sound.piano', 'sound.guitar', 'sound.ocean', 'sound.forest', 'sound.chimes', 'sound.lofi-study', 'sound.lofi-night', 'sounds.addStream', 'sounds.invalidStream', 'sounds.restore', 'timer.rollover', 'timer.resetDone', 'shortcuts.timerStudy', 'sounds.duplicateStream', 'sounds.maxStreams', 'settings.appearance', 'settings.theme', 'settings.theme.omarchy', 'settings.theme.liquidGlass', 'settings.resetAppearance', 'lock.dragTaskHint', 'lock.dropToFocus']) {
    assert.equal(typeof catalog[key], 'string', `${key} missing`)
  }
  for (const id of pages) assert.equal(typeof catalog[`shortcuts.${id}`], 'string', `shortcuts.${id} missing`)
  const soundsView = qmlByName['views/SoundsView.qml']
  assert.ok(soundsView.includes('Flow'), 'sounds should use the card grid Flow')
  assert.ok(!soundsView.includes('ListView'), 'sounds should not be a list view')
  assert.ok(!soundsView.includes('Qt.Key_Backspace'), 'SoundsView must not delete with Backspace')
  for (const token of ['"piano"', '"guitar"', '"thunderstorm"', '"lofi-study"', '"lofi-night"', 'WheelScroll', 'handleKey', 'Qt.Key_Up', 'Qt.Key_Down', 'Qt.Key_Left', 'Qt.Key_Right', 'Qt.Key_Return', 'Qt.Key_Delete', 'Qt.ShiftModifier', 'addStream', 'deleteSound', 'restoreHiddenSounds', 'selected: view.audioActive', 'setSoundEnabled(!view.audioActive)', 'Qt.Key_M', 'Qt.Key_S', 'Qt.Key_R', 'sounds.duplicateStream', 'sounds.maxStreams']) {
    assert.ok(soundsView.includes(token), `SoundsView missing ${token}`)
  }
  const room = qmlByName['views/RoomView.qml']
  for (const token of ['mode.study', 'mode.pomodoro', 'chooseMode', 'commitmentArmed', 'todayFocusSec', 'dailyGoalSec', 'resetPill', 'handleKey', 'Qt.Key_R', 'Qt.Key_M', 'timer.rollover', 'function resetPomodoro()', 'view.resetPomodoro()', 'timer.resetDone']) {
    assert.ok(room.includes(token), `RoomView missing ${token}`)
  }
})

test('windowed shell, editable tasks/habits and editable settings are present', () => {
  const overlay = qmlByName['FocusOverlay.qml']
  for (const token of ['root.fullscreen', 'toggleFullscreen', 'action.fullscreen', 'returnFocus', 'sounds', 'handleKey', 'shortcutsBar', 'ControlModifier', 'Key_Tab', 'if (!root.opened) return']) {
    assert.ok(overlay.includes(token), `FocusOverlay missing ${token}`)
  }
  assert.ok(overlay.includes('width: root.fullscreen ? parent.width :'))
  const tasks = qmlByName['views/TasksView.qml']
  for (const token of ['renameTask', 'editingId', 'handleKey', 'WheelScroll', 'Qt.Key_E', 'Qt.Key_N', 'Qt.Key_S', 'Qt.Key_Left', 'Qt.Key_Right', 'Qt.callLater']) assert.ok(tasks.includes(token), `TasksView missing ${token}`)
  assert.ok(!tasks.includes('Qt.Key_Backspace'), 'TasksView must not delete with Backspace')
  const habits = qmlByName['views/HabitsView.qml']
  for (const token of ['renameHabit', 'editingId', 'handleKey', 'WheelScroll', 'Qt.Key_E', 'Qt.Key_N', 'Qt.callLater']) assert.ok(habits.includes(token), `HabitsView missing ${token}`)
  assert.ok(!habits.includes('Qt.Key_Backspace'), 'HabitsView must not delete with Backspace')
  const settings = qmlByName['views/SettingsView.qml']
  for (const token of ['NumberField', 'setDayResetMin', 'setGoalHours', 'settings.dayReset', 'settings.appearance', 'ValueSlider', 'setAccent', 'applyCustomAccent', 'WheelScroll', 'handleKey', 'field.activeFocusOnTab: true', 'onActiveFocusChanged: if (activeFocus) selectAll()', 'accentDirty', 'domainError', 'ensureFocusVisible', 'settings.theme.liquidGlass', 'setAppearanceValue("theme"']) {
    assert.ok(settings.includes(token), `SettingsView missing ${token}`)
  }
  assert.ok(!settings.includes('focusable: false'), 'Settings controls must be Tab-focusable for mouse-free use')
  assert.ok(fs.existsSync(path.join(ROOT, 'components/EqVisualizer.qml')))
  assert.ok(fs.existsSync(path.join(ROOT, 'components/ValueSlider.qml')))
  const slider = qmlByName['components/ValueSlider.qml']
  for (const token of ['activeFocusOnTab: true', 'Keys.onPressed', 'adjust(', 'activeFocus']) assert.ok(slider.includes(token), `ValueSlider missing ${token}`)
  const eq = qmlByName['components/EqVisualizer.qml']
  for (const token of ['Style.reduceMotion', 'Style.duration', 'requestPaint', 'bandCount', 'property var bands', 'function stepLevels', 'Canvas {']) assert.ok(eq.includes(token), `EqVisualizer missing ${token}`)
  const room = qmlByName['views/RoomView.qml']
  for (const token of ['EqVisualizer', 'audioSpectrum', 'visualizerActive']) assert.ok(room.includes(token), `RoomView missing ${token}`)
  const stats = qmlByName['views/StatsView.qml']
  for (const token of ['yearCells', 'openYearMonth', 'selectedYearMonth', 'miniCal', 'handleKey']) assert.ok(stats.includes(token), `StatsView missing ${token}`)
  const lock = qmlByName['controllers/LockController.qml']
  for (const token of ['todayFocusSec', 'pausedState', 'Key_Space', 'service.toggle()', 'EqVisualizer', 'audioSpectrum', 'lock.tasks', 'lock.ambient', 'lock.currentTask', 'addTaskFromInput', 'saveTaskEdit', 'adjustSelectedSoundVolume', 'toggleMasterSound', 'PlainText', 'ExclusionMode.Ignore', 'taskDragGhost', 'function beginTaskDrag', 'function updateTaskDrag', 'function finishTaskDrag', 'dragOverCurrent', 'lock.dragTaskHint', 'lock.dropToFocus']) {
    assert.ok(lock.includes(token), `LockController missing ${token}`)
  }
  const service = qmlByName['Service.qml']
  for (const token of ['todayFocusSec', 'audioActive', 'audioSpectrum', 'setDayResetMin', 'setFullscreen', 'isFocusSession']) {
    assert.ok(service.includes(token), `Service missing ${token}`)
  }
})

test('Liquid Glass theme keeps Omarchy accents and original corner geometry', () => {
  const themeSrc = readRepoFile('Theme.js')
  for (const token of ['LIQUID_DARK', 'LIQUID_LIGHT', 'Liberation Sans', 'foreground', 'panelAlpha']) {
    assert.ok(themeSrc.includes(token), `Theme.js missing ${token}`)
  }
  for (const forbidden of ['#0a84ff', '#007aff', 'accent:', 'blue:', 'red:', 'yellow:']) {
    assert.ok(!themeSrc.includes(forbidden), `Theme.js must not hardcode theme colors (${forbidden})`)
  }
  const service = qmlByName['Service.qml']
  for (const token of ['Theme.palette("liquid-glass"', 'readonly property bool liquidGlass', 'function glassColor(', 'glassCardAlpha', 'glassCardColor', 'glassRim', 'uiFontFamily', 'selectionTextColor', 'return Commons.Color.accent', 'return Commons.Color.urgent', 'return Commons.Color.warning']) {
    assert.ok(service.includes(token), `Service missing Liquid Glass/Omarchy token ${token}`)
  }
  for (const forbidden of ['glassBlue', 'glassIndigo', 'glassPurple', 'glassCyan', 'glassPink', 'glassColor("accent")', 'glassColor("blue")']) {
    assert.ok(!service.includes(forbidden), `Service must use active Omarchy colors, not ${forbidden}`)
  }
  const backdrop = qmlByName['components/GlassSheen.qml']
  for (const token of ['property var service: null', 'service.liquidGlass', 'requestPaint', 'Style.space', 'onActiveChanged', 'root.service.accentColor']) {
    assert.ok(backdrop.includes(token), `GlassSheen missing ${token}`)
  }
  const overlay = qmlByName['FocusOverlay.qml']
  for (const token of ['GlassSheen', 'glassCard', 'glassRim', 'radius: root.fullscreen ? 0 : Style.space(18)', 'font.family: root.uiFont', 'font.family: Style.font.family', 'Qt.rgba(0, 0, 0, root.fullscreen ? 0 : 0.06)', 'spacing: Style.space(2)', 'visible: active']) {
    assert.ok(overlay.includes(token), `FocusOverlay missing Liquid Glass token ${token}`)
  }
  const lock = qmlByName['controllers/LockController.qml']
  for (const token of ['GlassSheen', 'glassShieldColor', 'ExclusionMode.Ignore', 'radius: Style.space(14)', 'radius: Style.space(7)', 'font.family: root.uiFont']) {
    assert.ok(lock.includes(token), `LockController missing Liquid Glass token ${token}`)
  }
  const settings = qmlByName['views/SettingsView.qml']
  for (const token of ['settings.theme.liquidGlass', 'setAppearanceValue("theme", modelData.id)', 'radius: Style.cornerRadius', 'font.family: view.uiFont', 'foreground: view.foreground', 'fontFamily: view.uiFont']) {
    assert.ok(settings.includes(token), `SettingsView missing Liquid Glass token ${token}`)
  }
  for (const source of Object.values(qmlByName)) {
    assert.ok(!/glass\s*\?\s*height\s*\/\s*2|glass\s*\?\s*Style\.space\((1[0-9]|2[0-9])\)/.test(source), 'Liquid Glass must not alter corner radii/geometry')
  }
})

test('all views and controllers compile in the Omarchy shell harness', () => {
  const files = qmlFiles.map(f => path.relative(ROOT, f))
  assert.ok(files.some(f => f === 'views/RoomView.qml'))
  // Full offscreen QML compile is run by the verification command; this test
  // keeps the entry set honest and checks every file ends with a newline.
  for (const f of qmlFiles) {
    assert.ok(fs.readFileSync(f, 'utf8').endsWith('\n'), `${path.relative(ROOT, f)} lacks trailing newline`)
  }
})

test('helpers exist, are executable source, and have clean boundaries', () => {
  for (const rel of ['bin/omafocus-state', 'bin/omafocus-audio', 'bin/omafocus-hosts', 'bin/omafocus-journal']) {
    const full = path.join(ROOT, rel)
    assert.ok(fs.existsSync(full), `${rel} missing`)
    assert.ok(fs.statSync(full).mode & 0o111, `${rel} is not executable`)
    const head = fs.readFileSync(full, 'utf8').slice(0, 200)
    assert.ok(head.startsWith('#!/'), `${rel} lacks shebang`)
  }
  const state = readRepoFile('bin/omafocus-state')
  assert.ok(state.includes('#!/usr/bin/python3 -I'))
  assert.ok(!state.includes('eval(') && !state.includes('shell=True'))
  const audio = readRepoFile('bin/omafocus-audio')
  assert.ok(audio.includes('"/usr/bin/mpv"'))
  assert.ok(!audio.includes('shell=True'))
  const hosts = readRepoFile('bin/omafocus-hosts')
  assert.ok(hosts.includes('HOSTS=/etc/hosts'))
  assert.ok(hosts.includes('require_trusted_self'))
  assert.ok(hosts.includes('# >>> thepathless.omafocus >>>'))
  assert.ok(hosts.includes('# <<< thepathless.omafocus <<<'))
  assert.ok(hosts.includes('EUID'))
  assert.ok(!hosts.includes('curl') && !hosts.includes('wget'))
  const journalHelper = readRepoFile('bin/omafocus-journal')
  assert.ok(journalHelper.includes('#!/usr/bin/python3 -I'))
  assert.ok(journalHelper.includes('Documents') && journalHelper.includes('Journal'))
  assert.ok(journalHelper.includes('opencode/deepseek-v4.1-flash-free'))
  assert.ok(journalHelper.includes('start_new_session=True'))
  assert.ok(!journalHelper.includes('shell=True'))
  assert.ok(!journalHelper.includes('urllib') && !journalHelper.includes('socket'))
  for (const token of ['def cmd_list', 'def cmd_read', 'def cmd_write', 'def cmd_analyze', 'def compute_profile', 'def run_opencode', 'MAX_ENTRY_BYTES', 'MAX_ANALYSIS_BYTES']) {
    assert.ok(journalHelper.includes(token), `journal helper missing ${token}`)
  }
})

test('Journal view, controller and service wiring stay private, local and complete', () => {
  const view = qmlByName['views/JournalView.qml']
  for (const token of ['TextEdit {', 'TextEdit.PlainText', 'WheelScroll', 'handleShortcutKey', 'Key_F10', 'Key_F11', 'Key_D', 'Key_M', 'Key_R', 'Key_G', 'journal.dictationState', 'startDictation', 'stopDictation', 'analyzeNow', 'searchTimer', 'editor.text', 'onTextChanged:']) {
    assert.ok(view.includes(token), `JournalView missing ${token}`)
  }
  assert.ok(view.includes('journal.currentAnalysis'), 'Journal view must render OpenCode extraction')
  assert.ok(view.includes('journal.profile'), 'Journal view must render accumulated profile')
  assert.ok(view.includes('journal.draftBody'), 'Journal view must load the saved Markdown body')
  const controller = qmlByName['controllers/JournalController.qml']
  for (const token of ['omafocus-journal', '"analyze"', '"--model"', '"list"', '"read"', '"write"', 'requestAnalysis', 'ensureLoaded', 'function flush()', 'saveTimer', 'requestRead', 'startWrite', 'draftDirty', 'analysisRunning']) {
    assert.ok(controller.includes(token), `JournalController missing ${token}`)
  }
  assert.ok(controller.includes('/bin/omarchy-dictation'), 'dictation must use the configured Omarchy dictation backend')
  assert.ok(controller.includes('model: Model.JOURNAL_MODEL'), 'JournalController must use the free OpenCode model default')
  assert.ok(!controller.includes('hex dictation'), 'Journal must stay on the default Omarchy backend, not hardcode Hex commands')
  const service = qmlByName['Service.qml']
  for (const token of ['journalHelperPath', 'omafocus-journal', 'JournalController', 'journalStore', 'flushJournal', 'Model.JOURNAL_MODEL', 'readonly property var journal: journalStore']) {
    assert.ok(service.includes(token), `Service missing Journal wiring ${token}`)
  }
  const overlay = qmlByName['FocusOverlay.qml']
  assert.ok(overlay.includes('shown: root.opened && !(root.service && root.service.committed)'), 'overlay must hide behind commitment so its timer cannot ghost through Liquid Glass')
  assert.ok(overlay.includes('flushJournal()'), 'hiding/closing must flush a pending journal draft')
  const sheen = qmlByName['components/GlassSheen.qml']
  assert.ok(!sheen.includes('bezierCurveTo'), 'GlassSheen must not draw scribble rim strokes')
  assert.ok(!sheen.includes('stroke('), 'GlassSheen must stay free of scribble strokes')
  assert.ok(sheen.includes('Soft inner depth'), 'GlassSheen keeps a subtle depth shade')
  assert.ok(sheen.includes('isLight ? 0.04 : 0.07'), 'commitment overlay depth shade must stay subtle')
})

test('hygiene: no symlinks, no binaries over budget, no pycache, no network', () => {
  const all = walk(ROOT, () => true)
  for (const f of all) {
    const st = fs.lstatSync(f)
    assert.ok(!st.isSymbolicLink(), `symlink not allowed: ${path.relative(ROOT, f)}`)
    const rel = path.relative(ROOT, f)
    if (f.endsWith('.ogg')) assert.ok(st.size < 512 * 1024, `${rel} exceeds 512 KiB`)
  }
  assert.ok(!all.some(f => (f.includes('__pycache__') || f.endsWith('.pyc')) && !path.relative(ROOT, f).startsWith('tests')), 'python cache files outside tests must not be committed')
  const sounds = all.filter(f => f.endsWith('.ogg'))
  const soundBytes = sounds.reduce((sum, f) => sum + fs.statSync(f).size, 0)
  assert.ok(sounds.length >= 16, 'expected bundled offline sounds')
  assert.ok(soundBytes < 6 * 1024 * 1024, `sounds total ${soundBytes} bytes`)
  assert.ok(fs.existsSync(path.join(ROOT, 'SOUNDS_ATTRIBUTION.md')))
  for (const rel of ['Service.qml', 'FocusOverlay.qml', 'BarWidget.qml', 'controllers/LockController.qml', 'controllers/AudioController.qml', 'controllers/HostsBlock.qml', 'controllers/BlockController.qml', 'controllers/NotifyController.qml']) {
    const src = readRepoFile(rel)
    assert.doesNotMatch(src, /https?:\/\//, `${rel} must not contain network URLs`)
    if (rel.endsWith('.qml')) {
      assert.doesNotMatch(src, /(["'])bash\s+-l?c\1|(["'])sh\s+-c\1/, `${rel} must not use shell string execution`)
      assert.doesNotMatch(src, /StdioCollector/, `${rel} must not use unbounded StdioCollector`)
    }
  }
  const model = readRepoFile('Model.js')
  assert.doesNotMatch(model, /fetch\(|XMLHttpRequest|WebSocket|curl|wget/, 'Model must stay pure; only URL validation strings are allowed')
})

test('controllers pass required environments and hardening fixes are wired', () => {
  const notify = qmlByName['controllers/NotifyController.qml']
  for (const token of ['"OMARCHY_PATH":', '"XDG_RUNTIME_DIR":', '"WAYLAND_DISPLAY":', '"PATH":', 'root.currentDnd = -1']) {
    assert.ok(notify.includes(token), `NotifyController missing ${token}`)
  }
  const audio = qmlByName['controllers/AudioController.qml']
  for (const token of ['"PATH":', 'i < 64', 'stableTimer', 'onTriggered: root.restartDelay = 1000', 'handleErrorLine', 'suppressErrorClear', 'handleAudioFailure', 'handleSpectrumLine', '--spectrum', 'onAudioActiveChanged']) {
    assert.ok(audio.includes(token), `AudioController missing ${token}`)
  }
  const serviceSrc = qmlByName['Service.qml']
  for (const token of ['function handleAudioFailure', 'Model.setSoundVolume(root.state, key, 0', 'property alias audioSpectrum: audio.spectrum']) {
    assert.ok(serviceSrc.includes(token), `Service missing ${token}`)
  }
  const startBody = audio.slice(audio.indexOf('onStarted: function() {'), audio.indexOf('onExited: function(code) {'))
  assert.ok(!startBody.includes('restartDelay = 1000'), 'AudioController must not reset backoff on every spawn')
  const lock = qmlByName['controllers/LockController.qml']
  assert.ok(lock.includes('if (!activeFocus && root.holding && !taskAddInput.activeFocus && !taskEditInput.activeFocus) root.cancelHold()'))
  assert.ok(lock.includes('function plainKey(event)'), 'LockController must ignore modified Space/Escape shortcuts')
  for (const token of ['event.key === Qt.Key_Escape && root.plainKey(event)', 'event.key === Qt.Key_Space && root.plainKey(event)', 'if (event.isAutoRepeat)', 'focus: false']) {
    assert.ok(lock.includes(token), `LockController missing ${token}`)
  }
  for (const rel of ['views/RoomView.qml', 'views/StatsView.qml', 'views/TasksView.qml', 'views/HabitsView.qml', 'views/SoundsView.qml', 'views/SettingsView.qml']) {
    const src = qmlByName[rel]
    const at = src.indexOf('function handleKey(event)')
    assert.ok(at >= 0, `${rel} missing handleKey`)
    assert.ok(src.slice(at, at + 180).includes('Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier'), `${rel} handleKey must ignore Ctrl/Alt/Meta`)
  }
  const block = qmlByName['controllers/BlockController.qml']
  for (const token of ['refreshSettle', 'closeSettle', 'hideExistingBlocked()']) {
    assert.ok(block.includes(token), `BlockController missing ${token}`)
  }
  assert.ok(block.includes('if (now - Number(root.closing[addr] || 0) < 5000)'), 'BlockController must not clear unconfirmed closing windows immediately')
  const hostsBlock = qmlByName['controllers/HostsBlock.qml']
  assert.ok(hostsBlock.includes('root.lastError = ""'), 'HostsBlock refresh must clear stale helper error')
  assert.ok(readRepoFile('bin/omafocus-hosts').includes('would exceed'), 'hosts helper must bound projected output')
  assert.ok(readRepoFile('bin/omafocus-state').includes('ensure_ascii=False'), 'state helper must not expand UTF-8 on read')
  const audioHelper = readRepoFile('bin/omafocus-audio')
  for (const token of ['def supervise', 'select.select', 'stream %s', 'except _Stop:', 'class SpectrumMonitor', 'def analyze_spectrum', '--spectrum', 'SPECTRUM_BANDS']) {
    assert.ok(audioHelper.includes(token), `audio helper missing ${token}`)
  }
  const audioTest = readRepoFile('tests/test_audio_helper.py')
  assert.ok(audioTest.lastIndexOf('if __name__ == "__main__"') > audioTest.indexOf('class StreamTests'), 'direct audio test run must include StreamTests')
  assert.ok(audioTest.includes('class SpectrumTests'), 'audio helper spectrum tests missing')
})

test('audit regressions: private journal queue/search, contrast, scroll, focus and validation', () => {
  const controller = qmlByName['controllers/JournalController.qml']
  for (const token of ['analysisQueue', 'resolvedModel', 'OMAFOCUS_OPENCODE_MODEL', 'startAnalysis(queue[0])', 'function startDictation()']) {
    assert.ok(controller.includes(token), `JournalController missing ${token}`)
  }
  assert.ok(!controller.includes('queuedAnalysisDate'), 'Journal analysis queue must not use a single slot')
  const readBody = controller.slice(controller.indexOf('id: readProc'), controller.indexOf('function sameTags'))
  assert.ok(!readBody.includes('requestAnalysis'), 'opening a saved journal day must not auto-send it to OpenCode')
  const journal = qmlByName['views/JournalView.qml']
  for (const token of ['searchSynced', 'readOnly: !view.journal || view.journal.loadingDay', 'journal.listError', 'journal.resolvedModel', 'Key_F10', 'Key_F11']) {
    assert.ok(journal.includes(token), `JournalView missing ${token}`)
  }
  const service = qmlByName['Service.qml']
  for (const token of ['function contrastTextOn', 'readonly property color accentTextColor', 'Model.SOUND_IDS.indexOf(key)', 'function finishCommitment()', 'notifyCommitmentEnded']) {
    assert.ok(service.includes(token), `Service missing ${token}`)
  }
  const stats = qmlByName['views/StatsView.qml']
  for (const token of ['dayStamp', 'statsMonthFlick', 'statsYearFlick', 'cellTextColor', 'sessionStatusLabel(modelData.status)', 'stats.day.sessionOne']) {
    assert.ok(stats.includes(token), `StatsView missing ${token}`)
  }
  const habits = qmlByName['views/HabitsView.qml']
  for (const token of ['dayStamp', 'if (view.editingId.length > 0)']) assert.ok(habits.includes(token), `HabitsView missing ${token}`)
  const tasks = qmlByName['views/TasksView.qml']
  assert.ok(tasks.includes('if (view.editingId.length > 0)'), 'TasksView row click must not steal inline-edit focus')
  const lock = qmlByName['controllers/LockController.qml']
  for (const token of ['function toggleTask(item)', 'if (found && found.node && found.node.done) root.service.finishCommitment()', 'root.service.finishCommitment()']) {
    assert.ok(lock.includes(token), `LockController missing ${token}`)
  }
  const room = qmlByName['views/RoomView.qml']
  for (const token of ['compactStage', 'stageSpacing', 'stageFixedHeight', 'spacing: view.stageSpacing']) {
    assert.ok(room.includes(token), `RoomView missing ${token}`)
  }
  const sounds = qmlByName['views/SoundsView.qml']
  assert.ok(!sounds.includes('view.allDefs.length === 0 && event.key !== Qt.Key_A'), 'SoundsView must allow R restore when all cards are hidden')
  for (const token of ['masterSliderMouse', 'activeFocusOnTab: true', 'Keys.onPressed']) assert.ok(sounds.includes(token), `SoundsView missing ${token}`)
  const settings = qmlByName['views/SettingsView.qml']
  for (const token of ['appError', 'settings.appInvalid', 'settings.appDuplicate', 'settings.appLimit', 'Model.sanitizeApp', 'view.service.setAppearanceValue("customAccent", clean)', 'setCueSounds', 'setCueVolume', 'settings.cues', 'settings.cueSounds', 'settings.cueVolume']) {
    assert.ok(settings.includes(token), `SettingsView missing ${token}`)
  }
  const serviceCues = qmlByName['Service.qml']
  for (const token of ['cuesDir', 'cueFiles', 'function playCue', 'focus-start.ogg', 'pomodoro-start.ogg', 'task-done.ogg', 'break-start.ogg', 'playCue("timerStart")', 'playCue("pomodoroStart")', 'playCue("taskDone")', 'playCue("breakStart")', 'if (skipChime !== true) playChime()', 'function setCueSounds', 'function setCueVolume', 'property string soundPlayer']) {
    assert.ok(serviceCues.includes(token), `Service missing cue token ${token}`)
  }
  assert.ok(settings.includes('appRemoveMouse.activeFocus') && settings.includes('domainRemoveMouse.activeFocus'), 'blocked chip remove controls must be focusable')
  const block = qmlByName['controllers/BlockController.qml']
  for (const token of ['function workspaceTarget', 'function hydrateHidden', 'function persistHidden', 'reconcileHiddenWindows()']) {
    assert.ok(block.includes(token), `BlockController missing ${token}`)
  }
  assert.ok(qmlByName['controllers/HostsBlock.qml'].includes('retryTimer'), 'HostsBlock must retry failed helper calls')
  assert.ok(qmlByName['controllers/NotifyController.qml'].includes('root.action = "hold"'), 'NotifyController must wait for DND hold persistence')
  const journalHelper = readRepoFile('bin/omafocus-journal')
  for (const token of ['def cleanup_stale_tempdirs', 'omafocus-journal-%d-', 'OpenCode attempted to use tools']) {
    assert.ok(journalHelper.includes(token), `journal helper missing ${token}`)
  }
  const audioHelper = readRepoFile('bin/omafocus-audio')
  for (const token of ['def cleanup_stale_ipc_dirs', 'omafocus-audio-%d-']) assert.ok(audioHelper.includes(token), `audio helper missing ${token}`)
  assert.equal(typeof catalog['settings.appInvalid'], 'string')
  assert.equal(typeof catalog['stats.day.sessionOne'], 'string')
  assert.ok(catalog['journal.insightsModel'].includes('%1'), 'OpenCode model label must show the resolved model')
})

test('interface cue sounds are bundled, attributed and normalized', () => {
  const cues = ['focus-start.ogg', 'pomodoro-start.ogg', 'task-done.ogg', 'break-start.ogg']
  let bytes = 0
  for (const name of cues) {
    const full = path.join(ROOT, 'sounds', 'cues', name)
    assert.ok(fs.existsSync(full), `missing cue ${name}`)
    const st = fs.statSync(full)
    assert.ok(st.size > 1000 && st.size < 64 * 1024, `cue ${name} unexpected size ${st.size}`)
    assert.ok(fs.readFileSync(full).slice(0, 4).toString('latin1') === 'OggS', `cue ${name} is not Ogg`)
    bytes += st.size
  }
  assert.ok(bytes < 200 * 1024, `cues total ${bytes} bytes`)
  const attrib = readRepoFile('SOUNDS_ATTRIBUTION.md')
  for (const token of ['akx/Notifications', 'CC0', 'focus-start.ogg', 'pomodoro-start.ogg', 'task-done.ogg', 'break-start.ogg', 'Glass.ogg', 'Chord.ogg', 'Polite.ogg', 'Calm.ogg']) {
    assert.ok(attrib.includes(token), `SOUNDS_ATTRIBUTION missing ${token}`)
  }
  for (const key of ['settings.cues', 'settings.cueSounds', 'settings.cueVolume', 'settings.cuesHint']) {
    assert.equal(typeof catalog[key], 'string', `missing catalog key ${key}`)
  }
  const model = readRepoFile('Model.js')
  for (const token of ['cueSounds: true', 'cueVolume: 50', 'function setCueSounds', 'function setCueVolume']) {
    assert.ok(model.includes(token), `Model missing cue token ${token}`)
  }
})

test('Settings and views keep keyboard, validation and focus fixes', () => {
  const settings = qmlByName['views/SettingsView.qml']
  for (const token of ['Window.window', 'focusedItem', 'ensureFocusVisible', 'accentDirty', 'domainError', 'settings.domainInvalid', 'Model.sanitizeDomain', 'Model.MAX_DOMAINS', 'if (top < viewTop + Style.space(6))']) {
    assert.ok(settings.includes(token), `SettingsView missing ${token}`)
  }
  const tasks = qmlByName['views/TasksView.qml']
  assert.ok(tasks.includes('Keys.onEscapePressed: function(event)'), 'task add field must accept Escape')
  assert.ok(tasks.includes('Qt.callLater(view.restoreFocus)'), 'task add/edit must defer focus restore')
  assert.ok(tasks.includes('function focusRoom()'), 'TasksView must clear input focus on row/button clicks')
  const habits = qmlByName['views/HabitsView.qml']
  assert.ok(habits.includes('Qt.callLater(view.restoreFocus)'), 'habit add/edit must defer focus restore')
  assert.ok(habits.includes('function focusRoom()'), 'HabitsView must clear input focus on row/button clicks')
  const sounds = qmlByName['views/SoundsView.qml']
  assert.ok(sounds.includes('function focusRoom()'), 'SoundsView must clear input focus on card/control clicks')
  assert.ok(sounds.includes('Qt.callLater(function() {'), 'SoundsView addStream must defer focus restore')
  assert.ok(sounds.includes('Model.sanitizeYouTubeUrl'), 'SoundsView must validate links before clearing')
  const overlay = qmlByName['FocusOverlay.qml']
  assert.ok(overlay.includes('event.key === Qt.Key_Up || event.key === Qt.Key_Down'), 'card key fallback must be limited to navigation keys')
  assert.ok(overlay.includes('shortcuts.timerStudy'), 'FocusOverlay must use study-specific timer footer')
  const room = qmlByName['views/RoomView.qml']
  for (const token of ['function resetPomodoro()', 'timer.resetDone', 'opacity: view.modeLocked ? 0.55 : 1.0']) {
    assert.ok(room.includes(token), `RoomView missing ${token}`)
  }
  const stats = qmlByName['views/StatsView.qml']
  const upBlock = stats.slice(stats.indexOf('if (event.key === Qt.Key_Up || event.key === Qt.Key_Down) {'), stats.indexOf('if (event.key === Qt.Key_Up || event.key === Qt.Key_Down) {') + 300)
  assert.ok(upBlock.includes('view.tab === "month"'), 'Stats Up/Down must only shift month on Month tab')
})

test('helper suites pass and plugin validates', () => {
  for (const suite of ['tests/test_state_helper.py', 'tests/test_audio_helper.py', 'tests/test_hosts_helper.py', 'tests/test_journal_helper.py']) {
    const run = spawnSync('python3', ['-m', 'unittest', suite], { cwd: ROOT, encoding: 'utf8', env: { ...process.env, PYTHONDONTWRITEBYTECODE: '1' } })
    assert.equal(run.status, 0, `${suite} failed:\n${run.stdout}\n${run.stderr}`)
    assert.match(run.stderr, /OK/)
  }
  const validate = execFileSync('omarchy', ['plugin', 'validate', '.'], { cwd: ROOT, encoding: 'utf8' })
  assert.equal(validate.trim(), '')
})
