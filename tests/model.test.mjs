import test from 'node:test'
import assert from 'node:assert/strict'
import { loadModel, loadTheme } from './helpers/load-logic.mjs'

const Model = loadModel()
const Theme = loadTheme()
const T0 = new Date(2026, 11, 16, 10, 0, 0).getTime()
const snap = value => JSON.parse(JSON.stringify(value))

function pomodoroState(t = T0) {
  return Model.setMode(Model.defaultState(t), 'pomodoro', t)
}

function startStudy() {
  return Model.defaultState(T0)
}

test('default state opens Total Timer at zero, ready to count up', () => {
  const s = Model.defaultState(T0)
  assert.equal(s.version, 2)
  assert.equal(s.settings.preset, 'classic')
  assert.equal(s.settings.mode, 'study')
  assert.equal(s.session.mode, 'study')
  assert.equal(s.session.phase, 'focus')
  assert.equal(s.session.status, 'idle')
  assert.equal(s.session.totalSec, 0)
  assert.equal(s.ui.view, 'timer')
  assert.equal(snap(s.session.segments).length, 0)
  assert.equal(s.commitment.active, false)
  assert.equal(s.settings.dailyGoalSec, 7200)
})

test('Total Timer counts up from zero; finish credits elapsed and resets', () => {
  let s = Model.defaultState(T0)
  assert.equal(Model.formatTime(Model.elapsedSeconds(s.session, T0)), '00:00')
  s = Model.start(s, T0)
  assert.equal(s.session.status, 'running')
  assert.equal(Model.elapsedSeconds(s.session, T0 + 65000), 65)
  s = Model.pause(s, T0 + 65000)
  assert.equal(s.session.status, 'paused')
  s = Model.start(s, T0 + 125000)
  s = Model.finishStudy(s, T0 + 130000)
  assert.equal(s.session.status, 'idle')
  assert.equal(s.session.mode, 'study')
  assert.equal(Model.elapsedSeconds(s.session, T0 + 130000), 0)
  assert.equal(s.days['2026-12-16'].focusSec, 70)
  assert.equal(s.sessions.length, 1)
  assert.equal(s.sessions[0].mode, 'study')
  assert.equal(s.sessions[0].focusSec, 70)
})

test('journal is a persisted workspace view and exposes the free OpenCode model constant', () => {
  let s = Model.defaultState(T0)
  assert.equal(Model.JOURNAL_MODEL, 'opencode/deepseek-v4.1-flash-free')
  assert.equal(Model.MAX_JOURNAL_CHARS, 200000)
  assert.equal(Model.MAX_JOURNAL_TAGS, 20)
  s = Model.setView(s, 'journal', T0)
  assert.equal(s.ui.view, 'journal')
  assert.equal(Model.normalizeState(s, T0).ui.view, 'journal')
  s = Model.setView(s, 'not-a-view', T0)
  assert.equal(s.ui.view, 'journal')
})

test('workspace uses one timer page; mode is selected inside it', () => {
  let s = Model.defaultState(T0)
  assert.equal(s.ui.view, 'timer')
  s = Model.setMode(s, 'pomodoro', T0)
  assert.equal(s.ui.view, 'timer')
  assert.equal(s.session.mode, 'pomodoro')
  assert.equal(s.session.totalSec, 1500)
  s = Model.setView(s, 'stats', T0)
  assert.equal(s.ui.view, 'stats')
  assert.equal(s.session.mode, 'pomodoro')
  s = Model.setView(s, 'timer', T0)
  assert.equal(s.ui.view, 'timer')
  assert.equal(s.session.mode, 'pomodoro')
  s = Model.setView(s, 'pomodoro', T0)
  assert.equal(s.ui.view, 'timer')
})

test('v1 state migrates running timer, task and today totals', () => {
  const raw = {
    version: 1, preset: 'deep', phase: 'focus', status: 'running', totalSec: 3000,
    remainingSec: 2900, endsAt: T0 + 2900 * 1000, completedSessions: 2,
    todaySessions: 1, todayFocusSec: 1800, todayKey: '2026-12-16',
    task: '  Read\nchapter  ', autoStart: true
  }
  const s = Model.normalizeState(raw, T0)
  assert.equal(s.session.preset, 'deep')
  assert.equal(s.session.status, 'running')
  assert.equal(s.session.totalSec, 3000)
  assert.equal(s.session.task, 'Read chapter')
  assert.equal(s.settings.autoStart, true)
  assert.equal(s.completedSessions, 2)
  assert.equal(Model.elapsedSeconds(s.session, T0), 100)
  assert.equal(Model.elapsedSeconds(s.session, T0 + 100 * 1000), 200)
  assert.equal(Model.remainingSeconds(s.session, T0 + 100 * 1000), 2800)
  assert.equal(JSON.stringify(s.days['2026-12-16']), JSON.stringify({ focusSec: 1800, sessions: 1 }))
})

test('v2 normalize drops malformed data and caps lists', () => {
  const s = Model.normalizeState({
    version: 2, nextId: -4, completedSessions: -1,
    settings: { preset: 'nope', mode: 'x', masterVolume: 999, blockedDomains: ['ok.com', 'http://bad', 'ok.com'], sounds: { 'Rain': 50, '__bad': 2 } },
    session: { mode: 'pomodoro', phase: 'short', status: 'paused', preset: 'exam', segments: [{ startMs: T0 - 10000, endMs: T0 }], task: '<b>x</b>\u0000' },
    days: { 'bad': { focusSec: 1 }, '2026-12-16': { focusSec: -4, sessions: 2 } },
    tasks: [{ id: 'a', text: 'One', children: [{ id: 'a', text: 'Two' }] }, { id: 'x', text: '' }],
    habits: [{ id: 'h', name: 'Water', done: ['2026-12-16', '2026-12-16', 'nope'] }]
  }, T0)
  assert.equal(s.completedSessions, 0)
  assert.equal(s.settings.preset, 'classic')
  assert.equal(s.settings.masterVolume, 100)
  assert.equal(JSON.stringify(s.settings.blockedDomains), JSON.stringify(['ok.com']))
  assert.equal(JSON.stringify(s.settings.sounds), JSON.stringify({ rain: 50 }))
  assert.equal(s.session.phase, 'short')
  assert.equal(s.session.status, 'paused')
  assert.equal(s.session.task, '<b>x</b>')
  assert.equal(JSON.stringify(Object.keys(s.days)), JSON.stringify(['2026-12-16']))
  assert.equal(s.days['2026-12-16'].focusSec, 0)
  assert.equal(s.days['2026-12-16'].sessions, 2)
  assert.equal(s.tasks.length, 1)
  assert.equal(Model.taskCounts(s.tasks).total, 2)
  assert.notEqual(s.tasks[0].children[0].id, 'a')
  assert.equal(JSON.stringify(s.habits[0].done), JSON.stringify(['2026-12-16']))
})

test('start/pause/resume use segments and exclude paused gaps', () => {
  let s = Model.start(pomodoroState(), T0)
  assert.equal(s.session.status, 'running')
  assert.equal(Model.elapsedSeconds(s.session, T0 + 60000), 60)
  assert.equal(Model.remainingSeconds(s.session, T0 + 60000), 1440)
  s = Model.pause(s, T0 + 60000)
  assert.equal(s.session.status, 'paused')
  assert.equal(Model.elapsedSeconds(s.session, T0 + 3600000), 60)
  s = Model.start(s, T0 + 3600000)
  assert.equal(Model.elapsedSeconds(s.session, T0 + 3660000), 120)
  assert.equal(Model.remainingSeconds(s.session, T0 + 3660000), 1380)
})

test('pomodoro completion credits day, counts cycle and transitions break; autoStart works', () => {
  let s = Model.start(pomodoroState(), T0)
  s = Model.completePhase(s, T0 + 1500 * 1000)
  assert.equal(s.completedSessions, 1)
  assert.equal(s.session.phase, 'short')
  assert.equal(s.session.status, 'idle')
  assert.equal(s.session.totalSec, 300)
  assert.equal(s.days['2026-12-16'].focusSec, 1500)
  assert.equal(s.days['2026-12-16'].sessions, 1)
  assert.equal(s.sessions.length, 1)
  assert.equal(s.sessions[0].focusSec, 1500)
  assert.equal(s.sessions[0].status, 'completed')

  let a = Model.setAutoStart(pomodoroState(), true, T0)
  a = Model.start(a, T0)
  a = Model.completePhase(a, T0 + 1500 * 1000)
  assert.equal(a.session.phase, 'short')
  assert.equal(a.session.status, 'running')
  assert.equal(Model.elapsedSeconds(a.session, T0 + 1500 * 1000 + 5000), 5)
  a = Model.completePhase(a, T0 + 1500 * 1000 + 300 * 1000)
  assert.equal(a.session.phase, 'focus')
  assert.equal(a.session.status, 'running')
})

test('long break follows the longEvery cadence', () => {
  let s = pomodoroState()
  s.completedSessions = 3
  s = Model.start(s, T0)
  s = Model.completePhase(s, T0 + 1500 * 1000)
  assert.equal(s.session.phase, 'long')
  assert.equal(s.session.totalSec, 900)
})

test('reset, skip and preset changes respect running/commitment rules', () => {
  let s = Model.start(pomodoroState(), T0)
  s = Model.pause(s, T0 + 30000)
  const r = Model.reset(s, T0 + 40000)
  assert.equal(r.session.status, 'idle')
  assert.equal(Model.elapsedSeconds(r.session, T0 + 40000), 0)
  const sk = Model.skip(r, T0 + 40000)
  assert.equal(sk.session.phase, 'short')
  assert.equal(sk.completedSessions, 0)
  const presetWhileRunning = Model.setPreset(Model.start(pomodoroState(), T0), 'deep', T0)
  assert.equal(presetWhileRunning.settings.preset, 'classic')
  const p = Model.setPreset(pomodoroState(), 'deep', T0)
  assert.equal(p.session.totalSec, 3000)
})

test('study mode is open-ended count-up; finish credits elapsed and resets', () => {
  let s = startStudy()
  assert.equal(s.session.mode, 'study')
  assert.equal(s.session.totalSec, 0)
  s = Model.start(s, T0)
  assert.equal(Model.elapsedSeconds(s.session, T0 + 125000), 125)
  s = Model.pause(s, T0 + 125000)
  s = Model.start(s, T0 + 200000)
  s = Model.finishStudy(s, T0 + 210000)
  assert.equal(s.session.status, 'idle')
  assert.equal(s.session.mode, 'study')
  assert.equal(s.days['2026-12-16'].focusSec, 135)
  assert.equal(s.sessions[0].mode, 'study')
  assert.equal(s.sessions[0].focusSec, 135)
})

test('open-ended study never auto-completes; explicit finish credits and keeps commitment', () => {
  let s = startStudy()
  s = Model.setCommitment(s, true, T0)
  assert.equal(s.commitment.active, true)
  s = Model.start(s, T0)
  assert.equal(s.commitment.active, true)
  assert.equal(Model.isDue(s, T0 + 60 * 60 * 1000), false)
  const res = Model.syncDue(s, T0 + 60 * 60 * 1000)
  assert.equal(res.event, null)
  assert.equal(res.state.session.status, 'running')
  const done = Model.finishStudy(s, T0 + 60000)
  assert.equal(done.days['2026-12-16'].focusSec, 60)
  assert.equal(done.sessions[0].status, 'completed')
  assert.equal(done.commitment.active, true)
})

test('commitment allows pause; reset/skip stay blocked; finish credits and counts the completed session', () => {
  let s = Model.setCommitment(pomodoroState(), true, T0)
  s = Model.start(s, T0)
  const p = Model.pause(s, T0 + 10000)
  assert.equal(p.session.status, 'paused')
  assert.equal(p.commitment.active, true)
  assert.equal(p.commitment.startedAt, T0)
  assert.equal(Model.reset(p, T0 + 11000).session.status, 'paused')
  assert.equal(Model.skip(p, T0 + 11000).session.status, 'paused')
  const r = Model.start(p, T0 + 20000)
  assert.equal(r.session.status, 'running')
  assert.equal(r.commitment.startedAt, T0)
  const a = Model.finishCommitment(r, T0 + 70000)
  assert.equal(a.commitment.active, false)
  assert.equal(a.completedSessions, 1)
  assert.equal(a.session.phase, 'short')
  assert.equal(a.session.status, 'idle')
  assert.equal(a.days['2026-12-16'].focusSec, 60)
  assert.equal(a.days['2026-12-16'].sessions, 1)
  assert.equal(a.sessions[0].status, 'completed')
  assert.equal(a.sessions[0].focusSec, 60)
})

test('flexible commitment works open-ended, can arm mid-run, pauses and finishes', () => {
  let s = Model.defaultState(T0)
  assert.equal(s.session.mode, 'study')
  assert.equal(s.session.totalSec, 0)
  s = Model.setCommitment(s, true, T0)
  assert.equal(s.commitment.active, true)
  assert.equal(s.commitment.startedAt, 0)
  assert.equal(Model.setCommitment(s, false, T0).commitment.active, false)
  s = Model.start(s, T0)
  assert.equal(s.commitment.active, true)
  assert.equal(s.commitment.startedAt, T0)
  assert.equal(s.commitment.targetEndsAt, 0)
  const p = Model.pause(s, T0 + 10000)
  assert.equal(p.session.status, 'paused')
  assert.equal(p.commitment.active, true)
  assert.equal(Model.setCommitment(p, false, T0 + 10000).commitment.active, true)
  const stopped = Model.finishStudy(p, T0 + 15000)
  assert.equal(stopped.session.status, 'idle')
  assert.equal(stopped.commitment.active, true)
  assert.equal(stopped.commitment.startedAt, T0)
  assert.equal(stopped.days['2026-12-16'].focusSec, 10)
  assert.equal(stopped.sessions[0].status, 'completed')
  const resumed = Model.start(stopped, T0 + 20000)
  assert.equal(resumed.commitment.active, true)
  assert.equal(resumed.commitment.startedAt, T0)
  const a = Model.finishCommitment(resumed, T0 + 30000)
  assert.equal(a.commitment.active, false)
  assert.equal(a.session.status, 'idle')
  assert.equal(a.session.phase, 'focus')
  assert.equal(a.session.totalSec, 0)
  assert.equal(a.days['2026-12-16'].focusSec, 20)
  assert.equal(a.days['2026-12-16'].sessions, 2)
  assert.equal(a.sessions.length, 2)
  assert.equal(a.sessions[1].status, 'completed')
  assert.equal(a.sessions[1].focusSec, 10)

  const idleFinish = Model.finishCommitment(stopped, T0 + 25000)
  assert.equal(idleFinish.commitment.active, false)
  assert.equal(idleFinish.session.status, 'idle')
  assert.equal(idleFinish.sessions.length, 1)
  assert.equal(idleFinish.days['2026-12-16'].sessions, 1)
  assert.equal(idleFinish.days['2026-12-16'].focusSec, 10)

  const zero = Model.start(Model.setCommitment(Model.defaultState(T0), true, T0), T0)
  const zeroDone = Model.finishCommitment(zero, T0)
  assert.equal(zeroDone.commitment.active, false)
  assert.equal(zeroDone.sessions.length, 0)
  assert.equal(zeroDone.days['2026-12-16'], undefined)

  let running = Model.start(Model.defaultState(T0), T0)
  running = Model.setCommitment(running, true, T0 + 5000)
  assert.equal(running.commitment.active, true)
  assert.equal(running.session.status, 'running')
  assert.equal(running.commitment.startedAt, T0 + 5000)
  assert.equal(running.commitment.targetEndsAt, 0)
  const n = Model.normalizeState(JSON.parse(JSON.stringify(running)), T0 + 6000)
  assert.equal(n.commitment.active, true)
  assert.equal(n.commitment.startedAt, T0 + 5000)
})

test('daily reset time controls today totals, live total and day-boundary credit', () => {
  const day = new Date(2026, 11, 17, 2, 0, 0).getTime()
  let s = Model.defaultState(T0)
  assert.equal(s.settings.dayResetMin, 0)
  s = Model.start(s, day)
  const live = Model.liveTodaySeconds(s, day + 90000)
  assert.equal(live, 90)
  s = Model.finishStudy(s, day + 90000)
  assert.equal(Model.todayTotals(s, day).focusSec, 90)
  assert.equal(Model.liveTodaySeconds(s, day + 120000), 90)

  s = Model.setDayResetMin(s, 240, T0)
  assert.equal(s.settings.dayResetMin, 240)
  assert.equal(Model.dateKey(new Date(2026, 11, 17, 3, 59, 59).getTime(), 240), '2026-12-16')
  assert.equal(Model.dateKey(new Date(2026, 11, 17, 4, 0, 0).getTime(), 240), '2026-12-17')
  let early = Model.setDayResetMin(Model.defaultState(day), 240, day)
  early = Model.start(early, new Date(2026, 11, 17, 3, 0, 0).getTime())
  early = Model.finishStudy(early, new Date(2026, 11, 17, 3, 1, 30).getTime())
  assert.equal(Model.todayTotals(early, new Date(2026, 11, 17, 3, 30, 0).getTime()).focusSec, 90)
  assert.equal(Model.todayTotals(early, new Date(2026, 11, 17, 4, 30, 0).getTime()).focusSec, 0)

  const before = new Date(2026, 11, 17, 3, 59, 0).getTime()
  const after = new Date(2026, 11, 17, 4, 1, 0).getTime()
  let cross = Model.setDayResetMin(Model.defaultState(before), 240, before)
  cross = Model.start(cross, before)
  cross = Model.finishStudy(cross, after)
  assert.equal(cross.days['2026-12-16'].focusSec, 60)
  assert.equal(cross.days['2026-12-17'].focusSec, 60)
  assert.equal(Model.setDayResetMin(cross, -5, T0).settings.dayResetMin, 0)
  assert.equal(Model.setDayResetMin(cross, 5000, T0).settings.dayResetMin, 1439)
})
test('midnight crossing splits credited focus seconds across local days', () => {
  const night = new Date(2026, 11, 16, 23, 55, 0).getTime()
  let s = startStudy()
  s = Model.start(s, night)
  s = Model.finishStudy(s, night + 10 * 60 * 1000)
  assert.equal(s.days['2026-12-16'].focusSec, 300)
  assert.equal(s.days['2026-12-17'].focusSec, 300)
})

test('stats: week, month, year and streak', () => {
  let s = Model.defaultState(T0)
  function credit(dateMs, sec) {
    s = Model.start(s, dateMs)
    s = Model.completePhase(s, dateMs + sec * 1000)
  }
  // focus 1-minute? use pomodoro completes 1500 each; do study manually instead
  s = startStudy()
  for (let d = 14; d <= 16; d++) {
    const t = new Date(2026, 11, d, 10, 0, 0).getTime()
    s = Model.start(s, t)
    s = Model.finishStudy(s, t + 600 * 1000)
  }
  const today = new Date(2026, 11, 16, 12, 0, 0)
  assert.equal(Model.todayTotals(s, today).focusSec, 600)
  const week = Model.weekDays(s, today)
  assert.equal(week.length, 7)
  assert.equal(week[6].secs, 600)
  assert.equal(week[5].secs, 600)
  assert.equal(week[4].secs, 600)
  assert.equal(Model.streak(s, today), 3)
  const month = Model.monthCalendar(s, 2026, 12, today)
  assert.equal(month.total, 1800)
  assert.equal(month.days.length, 31)
  assert.equal(month.offset >= 0 && month.offset <= 6, true)
  const yr = Model.yearMonths(s, 2026, today)
  assert.equal(yr.months[11].secs, 1800)
  assert.equal(yr.total, 1800)
})

test('tasks: nested add, collapse visibility, rename, toggle, delete', () => {
  let s = Model.addTask(Model.defaultState(T0), null, 'Root', T0)
  const rootId = s.tasks[0].id
  s = Model.addSubtask(s, rootId, 'Child', T0)
  const childId = s.tasks[0].children[0].id
  assert.equal(Model.visibleTasks(s.tasks).length, 2)
  s = Model.addSubtask(s, childId, 'Grandchild', T0)
  assert.equal(Model.visibleTasks(s.tasks)[2].depth, 2)
  s = Model.toggleCollapse(s, rootId, T0)
  assert.equal(Model.visibleTasks(s.tasks).length, 1)
  s = Model.toggleCollapse(s, rootId, T0)
  s = Model.renameTask(s, childId, 'Renamed', T0)
  assert.equal(s.tasks[0].children[0].text, 'Renamed')
  s = Model.toggleTask(s, childId, T0)
  assert.equal(s.tasks[0].children[0].done, true)
  const counts = Model.taskCounts(s.tasks)
  assert.equal(counts.total, 3)
  assert.equal(counts.done, 1)
  s = Model.deleteTask(s, childId, T0)
  assert.equal(Model.taskCounts(s.tasks).total, 1)
  assert.equal(Model.taskCounts(Model.addTask(s, null, '  ', T0).tasks).total, 1)
})

test('tasks bounds: empty/invalid input and 500 cap', () => {
  let s = Model.defaultState(T0)
  s = Model.addTask(s, null, 'x'.repeat(400), T0)
  assert.equal(s.tasks[0].text.length, Model.MAX_TASK_LENGTH)
  for (let i = 0; i < Model.MAX_TASKS + 5; i++) s = Model.addTask(s, null, 'task ' + i, T0)
  assert.equal(Model.taskCounts(s.tasks).total, Model.MAX_TASKS)
})

test('habits: add, toggle, streak, week grid, rename, delete', () => {
  let s = Model.addHabit(Model.defaultState(T0), 'Read', T0)
  const id = s.habits[0].id
  s = Model.toggleHabit(s, id, new Date(2026, 11, 15, 9, 0, 0))
  s = Model.toggleHabit(s, id, T0)
  assert.equal(Model.habitStreak(s.habits[0], T0), 2)
  const week = Model.habitWeek(s.habits[0], T0)
  assert.equal(week.length, 7)
  assert.equal(week[6].done, true)
  assert.equal(week[5].done, true)
  assert.equal(week[4].done, false)
  s = Model.toggleHabit(s, id, T0)
  assert.equal(Model.habitStreak(s.habits[0], T0), 1)
  s = Model.renameHabit(s, id, 'Deep Read', T0)
  assert.equal(s.habits[0].name, 'Deep Read')
  s = Model.deleteHabit(s, id, T0)
  assert.equal(s.habits.length, 0)
})

test('settings sanitize volumes, apps, domains, sounds and ui', () => {
  let s = Model.defaultState(T0)
  assert.equal(s.settings.cueSounds, true)
  assert.equal(s.settings.cueVolume, 50)
  s = Model.setCueSounds(s, false, T0)
  assert.equal(s.settings.cueSounds, false)
  s = Model.setCueSounds(s, true, T0)
  assert.equal(s.settings.cueSounds, true)
  s = Model.setCueVolume(s, 250, T0)
  assert.equal(s.settings.cueVolume, 100)
  s = Model.setCueVolume(s, -5, T0)
  assert.equal(s.settings.cueVolume, 0)
  s = Model.setCueVolume(s, 42, T0)
  assert.equal(s.settings.cueVolume, 42)
  const defaultCues = Model.normalizeState({ settings: { cueVolume: 'loud' } }, T0).settings
  assert.equal(defaultCues.cueSounds, true)
  assert.equal(defaultCues.cueVolume, 50)
  const clampedCues = Model.normalizeState({ settings: { cueSounds: false, cueVolume: 999 } }, T0).settings
  assert.equal(clampedCues.cueSounds, false)
  assert.equal(clampedCues.cueVolume, 100)
  s = Model.setMasterVolume(s, 250, T0)
  assert.equal(s.settings.masterVolume, 100)
  s = Model.setSoundVolume(s, 'rain', 40, T0)
  assert.equal(s.settings.sounds.rain, 40)
  s = Model.setSoundVolume(s, 'bad id', 40, T0)
  assert.equal(s.settings.sounds['bad id'], undefined)
  s = Model.addBlockedApp(s, '  Firefox  ', T0)
  s = Model.addBlockedApp(s, 'firefox', T0)
  assert.equal(JSON.stringify(s.settings.blockedApps), JSON.stringify(['Firefox']))
  s = Model.addBlockedDomain(s, 'Reddit.com', T0)
  s = Model.addBlockedDomain(s, 'http://bad.com', T0)
  s = Model.addBlockedDomain(s, '127.0.0.1', T0)
  s = Model.addBlockedDomain(s, 'localhost', T0)
  assert.equal(JSON.stringify(s.settings.blockedDomains), JSON.stringify(['reddit.com']))
  s = Model.removeBlockedDomain(s, 'reddit.com', T0)
  assert.equal(JSON.stringify(s.settings.blockedDomains), JSON.stringify([]))
  s = Model.removeBlockedApp(s, 'firefox', T0)
  assert.equal(JSON.stringify(s.settings.blockedApps), JSON.stringify([]))
  s = Model.setView(s, 'nope', T0)
  assert.equal(s.ui.view, 'timer')
  assert.equal(Model.normalizeState({ ui: { view: 'room' } }, T0).ui.view, 'timer')
  assert.equal(Model.normalizeState({ ui: { view: 'pomodoro' } }, T0).ui.view, 'timer')
  s = Model.setStatsTab(s, 'year', T0)
  assert.equal(s.ui.statsTab, 'year')
  s = Model.setFullscreen(s, true, T0)
  assert.equal(s.ui.fullscreen, true)
  assert.equal(Model.normalizeState(JSON.parse(JSON.stringify(s)), T0).ui.fullscreen, true)
  s = Model.setFullscreen(s, false, T0)
  assert.equal(s.ui.fullscreen, false)
  s = Model.setTask(s, '  A\u0007 B\n  ', T0)
  assert.equal(s.session.task, 'A B')
  assert.equal(Model.plain('a <b> & c', 50), 'a b  c')
})

test('formatTime and labels', () => {
  assert.equal(Model.formatTime(0), '00:00')
  assert.equal(Model.formatTime(1500), '25:00')
  assert.equal(Model.formatTime(3661), '1:01:01')
  assert.equal(Model.formatDuration(3660), '1h 1m')
  assert.equal(Model.phaseLabelKey('short'), 'phase.short')
  assert.equal(Model.presetLabelKey('deep'), 'preset.deep')
})

test('source guards: no mutation of input, commitment persists across normalize', () => {
  const s0 = pomodoroState()
  const snapshot = JSON.stringify(s0)
  const s1 = Model.start(s0, T0)
  assert.equal(JSON.stringify(s0), snapshot)
  let c = Model.setCommitment(s0, true, T0)
  c = Model.start(c, T0)
  const n = Model.normalizeState(JSON.parse(JSON.stringify(c)), T0 + 1000)
  assert.equal(n.commitment.active, true)
  assert.equal(n.session.status, 'running')
  assert.equal(n.session.segments.length, 1)
  const paused = Model.pause(c, T0 + 4000)
  const np = Model.normalizeState(JSON.parse(JSON.stringify(paused)), T0 + 5000)
  assert.equal(np.commitment.active, true)
  assert.equal(np.session.status, 'paused')
})

test('Hyprland openwindow parsing and blocked app matching', () => {
  const parsed = Model.parseOpenWindowEvent('0xAbC,2,Firefox,My,Title')
  assert.equal(parsed.address, '0xabc')
  assert.equal(parsed.workspaceName, '2')
  assert.equal(parsed.appClass, 'Firefox')
  assert.equal(parsed.title, 'My,Title')
  assert.equal(Model.parseOpenWindowEvent('bad'), null)
  assert.equal(Model.parseOpenWindowEvent('0xnothex,2,Firefox,Title'), null)
  assert.equal(Model.parseOpenWindowEvent('0xabc,2,Firefox'), null)
  assert.equal(Model.normalizeHexAddress('0xABCD'), '0xabcd')
  assert.equal(Model.normalizeHexAddress('zz'), '')
  assert.equal(Model.matchesBlockedApp(['Firefox', 'discord'], ' firefox '), true)
  assert.equal(Model.matchesBlockedApp(['Firefox'], 'brave'), false)
  assert.equal(Model.matchesBlockedApp(null, 'firefox'), false)
  assert.equal(Model.matchesBlockedApp(['Firefox'], ''), false)
})

test('overdue Pomodoro after suspend credits only the planned focus block to its real day', () => {
  const start = new Date(2026, 11, 16, 23, 0, 0).getTime()
  const wake = new Date(2026, 11, 17, 8, 0, 0).getTime()
  let s = Model.start(pomodoroState(start), start)
  s = Model.completePhase(s, wake)
  assert.equal(s.days['2026-12-16'].focusSec, 1500)
  assert.equal(s.days['2026-12-16'].sessions, 1)
  assert.equal(s.days['2026-12-17'], undefined)
  assert.equal(s.sessions[0].endedAt, start + 1500 * 1000)
  assert.ok(s.sessions[0].endedAt < wake)
})

test('open-ended study started before a suspend stays running until the user finishes', () => {
  const start = new Date(2026, 11, 16, 23, 59, 30).getTime()
  const wake = new Date(2026, 11, 17, 8, 0, 0).getTime()
  let s = Model.start(Model.defaultState(start), start)
  const res = Model.syncDue(s, wake)
  assert.equal(res.event, null)
  assert.equal(res.state.session.status, 'running')
  s = Model.finishStudy(res.state, wake)
  assert.equal(s.days['2026-12-16'].focusSec, 30)
  assert.equal(s.sessions.length, 1)
  assert.equal(s.sessions[0].focusSec, 8 * 3600 + 30)
})

test('finishing a study after a long pause credits only the active segment time', () => {
  const start = new Date(2026, 11, 16, 23, 55, 0).getTime()
  const pause = new Date(2026, 11, 17, 0, 5, 0).getTime()
  const finish = new Date(2026, 11, 17, 8, 0, 0).getTime()
  let s = Model.setMode(Model.defaultState(start), 'study', start)
  s = Model.start(s, start)
  s = Model.pause(s, pause)
  s = Model.finishStudy(s, finish)
  assert.equal(s.days['2026-12-16'].focusSec, 300)
  assert.equal(s.days['2026-12-17'].focusSec, 300)
  assert.equal(s.sessions[0].focusSec, 600)
  assert.equal(s.sessions[0].endedAt, pause)
})

test('mode and preset changes are rejected while paused', () => {
  let s = Model.setMode(Model.defaultState(T0), 'study', T0)
  s = Model.start(s, T0)
  s = Model.pause(s, T0 + 5000)
  const presetChanged = Model.setPreset(s, 'deep', T0 + 6000)
  assert.equal(presetChanged.session.preset, 'classic')
  assert.equal(presetChanged.session.status, 'paused')
  const modeChanged = Model.setMode(s, 'pomodoro', T0 + 6000)
  assert.equal(modeChanged.session.mode, 'study')
})

test('dndHold normalizes and round-trips through state normalization', () => {
  let s = Model.defaultState(T0)
  assert.equal(JSON.stringify(s.dndHold), JSON.stringify({ active: false, before: false }))
  s = Model.setDndHold(s, true, true, T0)
  assert.equal(s.dndHold.active, true)
  assert.equal(s.dndHold.before, true)
  const n = Model.normalizeState(JSON.parse(JSON.stringify(s)), T0)
  assert.equal(n.dndHold.active, true)
  assert.equal(n.dndHold.before, true)
  n.dndHold = ({ active: "yes", before: 1 })
  const bad = Model.normalizeState(JSON.parse(JSON.stringify(n)), T0)
  assert.equal(bad.dndHold.active, false)
  assert.equal(bad.dndHold.before, false)
  const cleared = Model.setDndHold(s, false, true, T0)
  assert.equal(cleared.dndHold.active, false)
})

test('appearance defaults, hex validation and live setters', () => {
  let s = Model.defaultState(T0)
  assert.equal(s.settings.appearance.theme, 'omarchy')
  assert.equal(s.settings.appearance.accent, 'theme')
  assert.equal(s.settings.appearance.glow, 55)
  assert.equal(s.settings.appearance.eqVisualizer, true)
  assert.equal(Model.normalizeHexColor('#AbC'), '#aabbcc')
  assert.equal(Model.normalizeHexColor('#112233'), '#112233')
  assert.equal(Model.normalizeHexColor('red'), '')
  s = Model.setAppearance(s, { theme: 'liquid-glass', accent: 'custom', customAccent: '#4FD6C4', glow: 120, opacity: 10, eqIntensity: 77, eqVisualizer: false }, T0)
  assert.equal(s.settings.appearance.theme, 'liquid-glass')
  assert.equal(s.settings.appearance.accent, 'custom')
  assert.equal(s.settings.appearance.customAccent, '#4fd6c4')
  assert.equal(s.settings.appearance.glow, 100)
  assert.equal(s.settings.appearance.opacity, 55)
  assert.equal(s.settings.appearance.eqIntensity, 77)
  assert.equal(s.settings.appearance.eqVisualizer, false)
  s = Model.setAppearance(s, { theme: 'not-a-theme' }, T0)
  assert.equal(s.settings.appearance.theme, 'omarchy')
  s = Model.setAppearance(s, { theme: 'liquid-glass' }, T0)
  s = Model.resetAppearance(s, T0)
  assert.equal(s.settings.appearance.theme, 'omarchy')
  assert.equal(s.settings.appearance.accent, 'theme')
  assert.equal(s.settings.appearance.glow, 55)
  assert.equal(s.settings.appearance.eqVisualizer, true)
})

test('Theme.js provides neutral Liquid Glass dark/light palettes without accent colors', () => {
  assert.equal(Theme.isLiquid('liquid-glass'), true)
  assert.equal(Theme.isLiquid('omarchy'), false)
  assert.equal(Theme.palette('omarchy', false), null)
  const dark = Theme.palette('liquid-glass', false)
  const light = Theme.palette('liquid-glass', true)
  assert.equal(dark.foreground, '#f5f5f7')
  assert.equal(light.foreground, '#1d1d1f')
  assert.equal(dark.mode, 'dark')
  assert.equal(light.mode, 'light')
  for (const key of ['foreground', 'background', 'base', 'panel', 'panelBorder', 'rim']) {
    assert.match(dark[key], /^#[0-9a-f]{6}$/, `dark palette ${key}`)
    assert.match(light[key], /^#[0-9a-f]{6}$/, `light palette ${key}`)
  }
  for (const key of ['accent', 'red', 'yellow', 'blue', 'indigo', 'purple', 'cyan', 'pink']) {
    assert.equal(dark[key], undefined, `dark palette must not override Omarchy ${key}`)
    assert.equal(light[key], undefined, `light palette must not override Omarchy ${key}`)
  }
  assert.equal(Theme.fontFamily('liquid-glass'), 'Liberation Sans')
  assert.equal(Theme.fontFamily('omarchy'), '')
})

test('custom YouTube streams validate, canonicalize, cap, delete and hide sounds', () => {
  let s = Model.defaultState(T0)
  s = Model.addCustomStream(s, 'https://www.youtube.com/live/jfKfPfyJRdk?si=abc', 'Lofi radio', T0)
  const id = s.settings.customStreams[0].id
  assert.equal(s.settings.customStreams[0].url, 'https://www.youtube.com/watch?v=jfKfPfyJRdk')
  assert.equal(s.settings.customStreams[0].name, 'Lofi radio')
  assert.equal(s.settings.sounds[id], 60)
  assert.equal(s.settings.soundEnabled, true)
  assert.equal(Model.addCustomStream(s, 'https://youtu.be/dQw4w9WgXcQ', '', T0).settings.customStreams.length, 2)
  assert.equal(Model.addCustomStream(s, 'https://example.com/watch?v=jfKfPfyJRdk', '', T0).settings.customStreams.length, 1)
  assert.equal(Model.addCustomStream(s, 'javascript:alert(1)', '', T0).settings.customStreams.length, 1)
  assert.equal(Model.addCustomStream(s, 'https://www.youtube.com/live/jfKfPfyJRdk', '', T0).settings.customStreams.length, 1)
  let bad = Model.addCustomStream(s, 'https://www.youtube.com/watch?v=short', '', T0)
  assert.equal(bad.settings.customStreams.length, 1)
  // Deleting a custom stream removes it and its volume
  let removed = Model.removeSound(s, id, T0)
  assert.equal(removed.settings.customStreams.length, 0)
  assert.equal(removed.settings.sounds[id], undefined)
  // Deleting a built-in hides it until restored
  let hide = Model.removeSound(s, 'thunderstorm', T0)
  assert.equal(hide.settings.hiddenSounds.indexOf('thunderstorm') !== -1, true)
  assert.equal(Model.restoreHiddenSounds(hide, T0).settings.hiddenSounds.length, 0)
  // Cap at eight streams
  let cap = s
  for (let i = 0; i < 10; i++) cap = Model.addCustomStream(cap, 'https://www.youtube.com/watch?v=videoid' + i + 'AAAA', 'S' + i, T0)
  assert.equal(cap.settings.customStreams.length, 8)
  // normalizeCase preserves normalized streams and appearance
  const n = Model.normalizeState(JSON.parse(JSON.stringify(s)), T0)
  assert.equal(n.settings.customStreams[0].url, 'https://www.youtube.com/watch?v=jfKfPfyJRdk')
})

test('yearMonths includes mini-calendar day grids and offsets', () => {
  let s = Model.defaultState(T0)
  s = Model.start(s, new Date(2026, 0, 5, 10, 0, 0).getTime())
  s = Model.finishStudy(s, new Date(2026, 0, 5, 10, 10, 0).getTime())
  const yr = Model.yearMonths(s, 2026, T0)
  assert.equal(yr.months.length, 12)
  assert.equal(yr.months[0].month, 1)
  assert.equal(yr.months[0].secs, 600)
  assert.equal(Array.isArray(yr.months[0].days), true)
  assert.equal(yr.months[0].days.length, 31)
  assert.equal(yr.months[0].days[4].secs, 600)
  assert.equal(typeof yr.months[0].offset, 'number')
  assert.equal(yr.months[1].days.length, 28)
})

test('Reset restarts the Pomodoro cycle, returns from breaks, and never touches study', () => {
  let s = Model.start(pomodoroState(), T0)
  s = Model.completePhase(s, T0 + 1500 * 1000)
  assert.equal(s.session.phase, 'short')
  assert.equal(s.completedSessions, 1)
  const fromBreak = Model.reset(s, T0 + 1500 * 1000)
  assert.equal(fromBreak.session.phase, 'focus')
  assert.equal(fromBreak.session.status, 'idle')
  assert.equal(fromBreak.session.totalSec, 1500)
  assert.equal(fromBreak.completedSessions, 0)
  assert.equal(fromBreak.days['2026-12-16'].focusSec, 1500)
  assert.equal(fromBreak.sessions.length, 1)
  // A running block resets to a clean pending focus block and clears cycle dots.
  let run = Model.start(pomodoroState(), T0)
  run = Model.reset(run, T0 + 120000)
  assert.equal(run.session.status, 'idle')
  assert.equal(run.session.phase, 'focus')
  assert.equal(run.session.totalSec, 1500)
  assert.equal(run.completedSessions, 0)
  assert.equal(Model.reset(pomodoroState(), T0 + 1000).session.status, 'idle')
  // Study mode and active commitment are never reset/discarded by Model.reset.
  const study = Model.start(Model.defaultState(T0), T0)
  const afterStudy = Model.reset(study, T0 + 30000)
  assert.equal(afterStudy.session.status, 'running')
  assert.equal(afterStudy.session.mode, 'study')
  assert.equal(Model.elapsedSeconds(afterStudy.session, T0 + 30000), 30)
  let armed = Model.setCommitment(pomodoroState(), true, T0)
  armed = Model.start(armed, T0)
  const blocked = Model.reset(armed, T0 + 10000)
  assert.equal(blocked.session.status, 'running')
  assert.equal(blocked.commitment.active, true)
})

test('Reset at/after due credits the completed Pomodoro instead of dropping it', () => {
  const s = Model.start(pomodoroState(), T0)
  const r = Model.reset(s, T0 + 1500 * 1000)
  assert.equal(r.days['2026-12-16'].focusSec, 1500)
  assert.equal(r.sessions.length, 1)
  assert.equal(r.sessions[0].status, 'completed')
  assert.equal(r.session.status, 'idle')
  assert.equal(r.session.phase, 'focus')
  assert.equal(r.completedSessions, 0)
})

test('running Pomodoro break time is not counted as focus in live day/stats totals', () => {
  let s = Model.start(pomodoroState(), T0)
  s = Model.completePhase(s, T0 + 1500 * 1000)
  assert.equal(Model.liveTodaySeconds(s, T0 + 1500 * 1000), 1500)
  s = Model.start(s, T0 + 1500 * 1000)
  const duringBreak = T0 + 1560 * 1000
  assert.equal(s.session.phase, 'short')
  assert.equal(Model.liveTodaySeconds(s, duringBreak), 1500)
  assert.equal(Model.weekDays(s, duringBreak)[6].secs, 1500)
  assert.equal(Model.monthCalendar(s, 2026, 12, duringBreak).total, 1500)
  assert.equal(Model.yearMonths(s, 2026, duringBreak).total, 1500)
})

test('live running study time is reflected consistently in day, week, month, year and streak', () => {
  const s = Model.start(Model.defaultState(T0), T0)
  const t = T0 + 300000
  assert.equal(Model.liveTodaySeconds(s, t), 300)
  assert.equal(Model.weekDays(s, t)[6].secs, 300)
  assert.equal(Model.monthCalendar(s, 2026, 12, t).total, 300)
  assert.equal(Model.yearMonths(s, 2026, t).total, 300)
  assert.equal(Model.streak(s, t), 1)
})

test('live totals cap overdue Pomodoro but let open-ended study keep counting', () => {
  const study = Model.start(Model.defaultState(T0), T0)
  assert.equal(Model.liveTodaySeconds(study, T0 + 7200 * 1000), 7200)
  const pomo = Model.start(pomodoroState(), T0)
  assert.equal(Model.liveTodaySeconds(pomo, T0 + 7200 * 1000), 1500)
})

test('normalization reconciles nextId and keeps generated IDs unique', () => {
  const raw = {
    version: 2, nextId: 1,
    settings: { customStreams: [{ id: 'yt1', name: 'Old stream', url: 'https://youtu.be/abcdefghijk' }] },
    session: { mode: 'study', phase: 'focus', status: 'idle', preset: 'classic', totalSec: 0, segments: [] },
    commitment: {}, dndHold: {},
    tasks: [
      { id: 't1', text: 'Existing', done: false, collapsed: false, children: [] },
      { id: 't-import-1', text: 'A', done: false, collapsed: false, children: [] },
      { id: 't-import-1', text: 'B', done: false, collapsed: false, children: [] }
    ],
    habits: [{ id: 'h1', name: 'Habit', done: [] }],
    days: {}, sessions: [], ui: {}
  }
  const s = Model.normalizeState(raw, T0)
  assert.equal(s.nextId, 2)
  const ids = s.tasks.map(t => t.id)
  assert.equal(new Set(ids).size, ids.length)
  const added = Model.addTask(s, null, 'New task', T0)
  assert.equal(added.tasks[added.tasks.length - 1].id, 't2')
  assert.equal(new Set(added.tasks.map(t => t.id)).size, added.tasks.length)
  const habit = Model.addHabit(s, 'New habit', T0)
  assert.notEqual(habit.habits[habit.habits.length - 1].id, 'h1')
  const stream = Model.addCustomStream(s, 'https://www.youtube.com/watch?v=jfKfPfyJRdk', 'Lofi', T0)
  assert.equal(stream.settings.customStreams.length, 2)
  const round = Model.normalizeState(JSON.parse(JSON.stringify(stream)), T0)
  assert.equal(round.settings.customStreams.length, 2)
})

test('ID allocation never collides at MAX_NEXT_ID or exhausted counters', () => {
  const max = 9007199254740990
  const raw = Model.defaultState(T0)
  raw.nextId = max
  raw.tasks = [{ id: 't' + max, text: 'Existing', done: false, collapsed: false, children: [] }]
  raw.habits = [{ id: 'h' + max, name: 'Habit', done: [] }]
  raw.settings.customStreams = [{ id: 'yt' + max, name: 'Stream', url: 'https://www.youtube.com/watch?v=jfKfPfyJRdk' }]
  raw.sessions = [{ id: 's' + max, mode: 'study', startedAt: T0 - 1000, endedAt: T0, focusSec: 1, task: '', status: 'completed' }]
  const s = Model.normalizeState(raw, T0)
  const t = Model.addTask(s, null, 'Next task', T0)
  const ids = t.tasks.map(x => x.id)
  assert.equal(new Set(ids).size, ids.length)
  assert.match(ids[ids.length - 1], /^t[-0-9a-z]+$/)
  const h = Model.addHabit(t, 'Next habit', T0)
  assert.notEqual(h.habits[h.habits.length - 1].id, 'h' + max)
  const st = Model.addCustomStream(h, 'https://youtu.be/abcdefghijk', 'Next', T0)
  assert.notEqual(st.settings.customStreams[st.settings.customStreams.length - 1].id, 'yt' + max)
  const round = Model.normalizeState(JSON.parse(JSON.stringify(st)), T0)
  assert.equal(round.tasks.length, 2)
  assert.equal(round.habits.length, 2)
  assert.equal(round.settings.customStreams.length, 2)
  const again = Model.addTask(round, null, 'Third task', T0)
  const third = again.tasks.map(x => x.id)
  assert.equal(new Set(third).size, third.length)
})

test('segment normalization rejects overlaps, inverted and future ranges', () => {
  const raw = {
    version: 2, settings: {}, commitment: {}, dndHold: {}, tasks: [], habits: [], days: {}, sessions: [],
    ui: {},
    session: {
      mode: 'study', phase: 'focus', status: 'paused', preset: 'classic', totalSec: 0,
      segments: [
        { startMs: T0 - 60000, endMs: T0 },
        { startMs: T0 - 30000, endMs: T0 },
        { startMs: T0 + 1000, endMs: T0 + 90000000 },
        { startMs: T0 + 2000, endMs: T0 }
      ]
    }
  }
  const s = Model.normalizeState(raw, T0)
  assert.ok(Model.elapsedSeconds(s.session, T0) <= 60)
  for (const seg of s.session.segments) {
    if (seg.endMs > 0) assert.ok(seg.endMs >= seg.startMs)
  }
})

test('segments never credit time in the future', () => {
  const raw = {
    version: 2, settings: {}, commitment: {}, dndHold: {}, tasks: [], habits: [], days: {}, sessions: [],
    ui: {},
    session: {
      mode: 'study', phase: 'focus', status: 'paused', preset: 'classic', totalSec: 0,
      segments: [
        { startMs: T0 - 5000, endMs: T0 + 3600000 },
        { startMs: T0, endMs: 0 }
      ]
    }
  }
  const s = Model.normalizeState(raw, T0)
  assert.equal(Model.elapsedSeconds(s.session, T0), 5)
  assert.equal(Model.liveTodaySeconds(s, T0), 5)
  for (const seg of s.session.segments) {
    if (seg.endMs > 0) assert.ok(seg.endMs <= T0)
    assert.ok(seg.startMs <= T0)
  }
})

test('v1 migration anchors overdue running timers to their due time and repairs malformed todayKey', () => {
  const due = new Date(2026, 11, 16, 23, 25, 0).getTime()
  const wake = new Date(2026, 11, 17, 8, 0, 0).getTime()
  const raw = {
    version: 1, preset: 'classic', phase: 'focus', status: 'running', totalSec: 1500,
    endsAt: due, todayKey: '2026-13-99', todayFocusSec: 1800, todaySessions: 2
  }
  const s = Model.normalizeState(raw, wake)
  assert.equal(s.days['2026-12-17'].focusSec, 1800)
  const done = Model.syncDue(s, wake).state
  assert.equal(done.days['2026-12-16'].focusSec, 1500)
  assert.equal(done.sessions[0].endedAt, due)
})

test('YouTube validation accepts uppercase schemes and fragments', () => {
  assert.equal(Model.sanitizeYouTubeUrl('HTTPS://YOUTUBE.COM/watch?v=jfKfPfyJRdk#t=30'), 'https://www.youtube.com/watch?v=jfKfPfyJRdk')
  assert.equal(Model.sanitizeYouTubeUrl('HTTP://youtu.be/jfKfPfyJRdk?t=5'), 'https://www.youtube.com/watch?v=jfKfPfyJRdk')
  assert.equal(Model.sanitizeYouTubeUrl('ftp://youtube.com/watch?v=jfKfPfyJRdk'), '')
})

test('text truncation never splits UTF-16 surrogate pairs or writes unreadable state', () => {
  const s = Model.setTask(Model.defaultState(T0), 'a'.repeat(199) + '😀', T0)
  assert.equal(s.session.task, 'a'.repeat(199))
  assert.doesNotMatch(s.session.task, /[\uD800-\uDFFF]/)
  const round = Model.normalizeState(JSON.parse(JSON.stringify(s)), T0)
  assert.equal(round.session.task, s.session.task)
  const keep = Model.setTask(Model.defaultState(T0), 'a'.repeat(198) + '😀', T0)
  assert.equal(keep.session.task, 'a'.repeat(198) + '😀')
  assert.ok(Model.utf8ByteLength('a😀é') === 7)
})

test('normalized habit history keeps the newest dates and state stays within the 1 MiB budget', () => {
  const done = []
  let cursor = new Date(2015, 0, 1, 12, 0, 0)
  for (let i = 0; i < 4001; i++) {
    const y = cursor.getFullYear()
    const m = String(cursor.getMonth() + 1).padStart(2, '0')
    const d = String(cursor.getDate()).padStart(2, '0')
    done.push(`${y}-${m}-${d}`)
    cursor.setDate(cursor.getDate() + 1)
  }
  const newest = done[done.length - 1]
  const one = Model.normalizeState({ version: 2, habits: [{ id: 'h1', name: 'Read', done }] }, T0)
  assert.equal(one.habits[0].done.length, 4000)
  assert.equal(one.habits[0].done[one.habits[0].done.length - 1], newest)
  assert.equal(one.habits[0].done[0], done[1])

  const habits = []
  for (let i = 0; i < 25; i++) habits.push({ id: 'h' + i, name: 'Habit ' + i, done: done.slice() })
  const big = Model.normalizeState({ version: 2, habits }, T0)
  assert.ok(Model.utf8ByteLength(JSON.stringify(big)) <= 1000000)
  assert.equal(big.habits.length, 25)
  for (const h of big.habits) {
    assert.ok(h.done.length < 4000)
    if (h.done.length > 0) assert.equal(h.done[h.done.length - 1], newest)
  }
})

test('blocked hidden windows persist safely through state normalization', () => {
  let s = Model.setBlockedHidden(Model.defaultState(T0), { '0xABC': 'special:qconsole' }, T0)
  assert.equal(s.blockedHidden['0xabc'], 'special:qconsole')
  const h = Model.normalizeState(JSON.parse(JSON.stringify(s)), T0)
  assert.equal(h.blockedHidden['0xabc'], 'special:qconsole')
  assert.equal(Object.keys(Model.normalizeState({ blockedHidden: { 'zz': '1', '0x1': 'special:ok', '0x2': 'bad workspace!' } }, T0).blockedHidden).join(','), '0x1')
  const cleared = Model.setBlockedHidden(h, {}, T0)
  assert.deepEqual(Object.keys(cleared.blockedHidden), [])
})

test('v1 migration aligns settings.mode, commitment rejects paused, skip credits due and blocked removal normalizes', () => {
  const v1 = Model.normalizeState({ version: 1, preset: 'classic', phase: 'focus', status: 'idle' }, T0)
  assert.equal(v1.session.mode, 'pomodoro')
  assert.equal(v1.settings.mode, 'pomodoro')

  let p = Model.pause(Model.start(Model.setMode(Model.defaultState(T0), 'pomodoro', T0), T0), T0 + 10000)
  p = Model.setCommitment(p, true, T0 + 11000)
  assert.equal(p.commitment.active, false)

  const armed = Model.setCommitment(pomodoroState(), true, T0)
  assert.equal(armed.commitment.active, true)
  assert.equal(Model.setCommitment(armed, false, T0).commitment.active, false)

  const due = Model.start(pomodoroState(), T0)
  const skipped = Model.skip(due, T0 + 1500000)
  assert.equal(skipped.session.phase, 'short')
  assert.equal(skipped.session.status, 'idle')
  assert.equal(skipped.completedSessions, 1)
  assert.equal(skipped.sessions.length, 1)
  assert.equal(skipped.days['2026-12-16'].focusSec, 1500)

  let s = Model.addBlockedApp(Model.defaultState(T0), '  Firefox  ', T0)
  s = Model.removeBlockedApp(s, ' firefox ', T0)
  assert.deepEqual(Array.from(s.settings.blockedApps), [])
  s = Model.addBlockedDomain(s, 'Reddit.com', T0)
  s = Model.removeBlockedDomain(s, '  REDDIT.com ', T0)
  assert.deepEqual(Array.from(s.settings.blockedDomains), [])

  const far = Model.monthCalendar(Model.defaultState(T0), 1969, 12, T0)
  assert.equal(far.year, 1969)
  assert.equal(far.month, 12)
  assert.equal(Model.yearMonths(Model.defaultState(T0), 2126, T0).year, 2126)
})

test('completePhase refuses to complete a timer before it is due', () => {
  const s = Model.start(pomodoroState(), T0)
  const early = Model.completePhase(s, T0 + 10000)
  assert.equal(early.session.status, 'running')
  assert.equal(early.session.phase, 'focus')
  assert.equal(early.days['2026-12-16'], undefined)
})

test('default YouTube stream labels stay unique after deletions', () => {
  let s = Model.defaultState(T0)
  s = Model.addCustomStream(s, 'https://www.youtube.com/watch?v=jfKfPfyJRdk', '', T0)
  s = Model.addCustomStream(s, 'https://www.youtube.com/watch?v=dQw4w9WgXcQ', '', T0)
  assert.deepEqual(Array.from(s.settings.customStreams, x => x.name), ['YouTube live 1', 'YouTube live 2'])
  s = Model.removeSound(s, s.settings.customStreams[0].id, T0)
  s = Model.addCustomStream(s, 'https://youtu.be/abcdefghijk', '', T0)
  const names = s.settings.customStreams.map(x => x.name)
  assert.equal(new Set(names).size, names.length)
  assert.equal(names[names.length - 1], 'YouTube live 3')
})
