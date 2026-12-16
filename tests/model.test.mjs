import test from 'node:test'
import assert from 'node:assert/strict'
import { loadModel } from './helpers/load-logic.mjs'

const Model = loadModel()

test('defaults to a 25-minute classic focus session', () => {
  const now = new Date(2026, 11, 16, 10, 0, 0)
  const state = Model.defaultState(now)
  assert.equal(state.preset, 'classic')
  assert.equal(state.phase, 'focus')
  assert.equal(state.status, 'idle')
  assert.equal(state.totalSec, 1500)
  assert.equal(state.remainingSec, 1500)
  assert.equal(state.endsAt, 0)
  assert.equal(state.todayKey, '2026-12-16')
  assert.equal(state.todaySessions, 0)
  assert.equal(state.todayFocusSec, 0)
  assert.equal(state.autoStart, false)
  assert.equal(state.task, '')
})

test('formatTime clamps and formats minutes and hours', () => {
  assert.equal(Model.formatTime(0), '00:00')
  assert.equal(Model.formatTime(-5), '00:00')
  assert.equal(Model.formatTime(59), '00:59')
  assert.equal(Model.formatTime(1500), '25:00')
  assert.equal(Model.formatTime(3661), '1:01:01')
})

test('start sets endsAt and remainingSeconds counts down', () => {
  const t0 = new Date(2026, 11, 16, 10, 0, 0).getTime()
  let state = Model.start(Model.defaultState(t0), t0)
  assert.equal(state.status, 'running')
  assert.equal(state.endsAt, t0 + 1500 * 1000)
  assert.equal(Model.remainingSeconds(state, t0 + 25000), 1475)
  assert.equal(Model.remainingSeconds(state, t0 + 1500 * 1000), 0)
  assert.equal(Model.isDue(state, t0 + 1499 * 1000), false)
  assert.equal(Model.isDue(state, t0 + 1500 * 1000), true)
})

test('pause stores remaining seconds and resume continues from there', () => {
  const t0 = new Date(2026, 11, 16, 10, 0, 0).getTime()
  let state = Model.start(Model.defaultState(t0), t0)
  state = Model.pause(state, t0 + 60000)
  assert.equal(state.status, 'paused')
  assert.equal(state.remainingSec, 1440)
  assert.equal(state.endsAt, 0)
  assert.equal(Model.remainingSeconds(state, t0 + 3600000), 1440)
  const resumed = Model.start(state, t0 + 3600000)
  assert.equal(resumed.status, 'running')
  assert.equal(resumed.endsAt, t0 + 3600000 + 1440 * 1000)
})

test('reset returns the current phase to idle at full duration', () => {
  const t0 = new Date(2026, 11, 16, 10, 0, 0).getTime()
  let state = Model.start(Model.defaultState(t0), t0)
  state = Model.pause(state, t0 + 60000)
  state = Model.reset(state, t0 + 70000)
  assert.equal(state.status, 'idle')
  assert.equal(state.phase, 'focus')
  assert.equal(state.remainingSec, 1500)
  assert.equal(state.endsAt, 0)
})

test('focus completion counts the session and moves to a short break', () => {
  const t0 = new Date(2026, 11, 16, 10, 0, 0).getTime()
  let state = Model.start(Model.defaultState(t0), t0)
  const done = Model.completePhase(state, t0 + 1500 * 1000)
  assert.equal(done.phase, 'short')
  assert.equal(done.status, 'idle')
  assert.equal(done.completedSessions, 1)
  assert.equal(done.todaySessions, 1)
  assert.equal(done.todayFocusSec, 1500)
  assert.equal(done.totalSec, 300)
  assert.equal(done.remainingSec, 300)
  assert.equal(done.endsAt, 0)
})

test('fourth focus session leads to a long break; long break returns to focus', () => {
  const t0 = new Date(2026, 11, 16, 10, 0, 0).getTime()
  let state = Model.defaultState(t0)
  state.completedSessions = 3
  state.phase = 'focus'
  state.totalSec = 1500
  state.remainingSec = 1500
  state = Model.start(state, t0)
  let done = Model.completePhase(state, t0 + 1500 * 1000)
  assert.equal(done.phase, 'long')
  assert.equal(done.totalSec, 900)
  assert.equal(done.completedSessions, 4)
  done = Model.start(done, t0 + 1600 * 1000)
  done = Model.completePhase(done, t0 + 1600 * 1000 + 900 * 1000)
  assert.equal(done.phase, 'focus')
  assert.equal(done.totalSec, 1500)
  assert.equal(done.completedSessions, 4)
})

test('autoStart starts the next phase automatically', () => {
  const t0 = new Date(2026, 11, 16, 10, 0, 0).getTime()
  let state = Model.setAutoStart(Model.defaultState(t0), true)
  state = Model.start(state, t0)
  const done = Model.completePhase(state, t0 + 1500 * 1000)
  assert.equal(done.phase, 'short')
  assert.equal(done.status, 'running')
  assert.equal(done.endsAt, t0 + 1500 * 1000 + 300 * 1000)
})

test('skip advances without counting a focus session', () => {
  const t0 = new Date(2026, 11, 16, 10, 0, 0).getTime()
  let state = Model.start(Model.defaultState(t0), t0)
  state = Model.skip(state, t0 + 10000)
  assert.equal(state.phase, 'short')
  assert.equal(state.status, 'idle')
  assert.equal(state.completedSessions, 0)
  assert.equal(state.todaySessions, 0)
  assert.equal(state.totalSec, 300)
  state = Model.skip(state, t0 + 20000)
  assert.equal(state.phase, 'focus')
  assert.equal(state.totalSec, 1500)
})

test('presets change durations only when not running', () => {
  const t0 = new Date(2026, 11, 16, 10, 0, 0).getTime()
  let state = Model.setPreset(Model.defaultState(t0), 'deep', t0)
  assert.equal(state.preset, 'deep')
  assert.equal(state.totalSec, 3000)
  assert.equal(state.remainingSec, 3000)
  assert.equal(Model.presetConfig(state.preset).shortSec, 600)
  const running = Model.start(state, t0)
  const unchanged = Model.setPreset(running, 'exam', t0)
  assert.equal(unchanged.preset, 'deep')
  assert.equal(unchanged.status, 'running')
})

test('day rollover resets today counters but keeps total sessions', () => {
  const day1 = new Date(2026, 11, 16, 23, 0, 0).getTime()
  let state = Model.start(Model.defaultState(day1), day1)
  state = Model.completePhase(state, day1 + 1500 * 1000)
  assert.equal(state.todaySessions, 1)
  const day2 = new Date(2026, 11, 17, 9, 0, 0).getTime()
  state = Model.start(state, day2)
  assert.equal(state.todayKey, '2026-12-17')
  assert.equal(state.todaySessions, 0)
  assert.equal(state.todayFocusSec, 0)
  assert.equal(state.completedSessions, 1)
})

test('normalizeState rejects malformed values and strips task control characters', () => {
  const now = new Date(2026, 11, 16, 10, 0, 0)
  const state = Model.normalizeState({
    preset: 'nope', phase: 'break', status: 'weird', remainingSec: -10,
    totalSec: 'x', endsAt: 'y', completedSessions: -2, todaySessions: '3',
    todayFocusSec: 1.8, task: '  Study\n\t<script>x</script>  ' + 'a'.repeat(200),
    autoStart: 'yes', todayKey: 123
  }, now)
  assert.equal(state.preset, 'classic')
  assert.equal(state.phase, 'focus')
  assert.equal(state.status, 'idle')
  assert.equal(state.remainingSec, 1500)
  assert.equal(state.totalSec, 1500)
  assert.equal(state.endsAt, 0)
  assert.equal(state.completedSessions, 0)
  assert.equal(state.todaySessions, 0)
  assert.equal(state.todayFocusSec, 1)
  assert.equal(state.todayKey, '2026-12-16')
  assert.equal(state.autoStart, false)
  assert.ok(!/[\n\t]/.test(state.task))
  assert.ok(state.task.length <= 120)
  assert.ok(state.task.startsWith('Study'))
})

test('setTask caps length and removes control characters', () => {
  const state = Model.setTask(Model.defaultState(new Date(2026, 11, 16)), '  Read\u0007 chapter\n  ')
  assert.equal(state.task, 'Read chapter')
  const long = Model.setTask(state, 'x'.repeat(500))
  assert.equal(long.task.length, 120)
})

test('progress is clamped between 0 and 1', () => {
  const t0 = new Date(2026, 11, 16, 10, 0, 0).getTime()
  let state = Model.defaultState(t0)
  assert.equal(Model.progress(state, t0), 0)
  state = Model.start(state, t0)
  assert.ok(Math.abs(Model.progress(state, t0 + 750 * 1000) - 0.5) < 0.001)
  assert.equal(Model.progress(state, t0 + 5000 * 1000), 1)
})

test('cycleDots reports completed focus sessions in the current cycle', () => {
  const state = Model.defaultState(new Date(2026, 11, 16))
  assert.equal(Model.cycleDots(state), 0)
  state.completedSessions = 2
  assert.equal(Model.cycleDots(state), 2)
  state.completedSessions = 4
  assert.equal(Model.cycleDots(state), 0)
})

test('phaseLabelKey and presetLabelKey return translation keys', () => {
  assert.equal(Model.phaseLabelKey('focus'), 'phase.focus')
  assert.equal(Model.phaseLabelKey('short'), 'phase.short')
  assert.equal(Model.phaseLabelKey('long'), 'phase.long')
  assert.equal(Model.presetLabelKey('classic'), 'preset.classic')
  assert.equal(Model.presetLabelKey('deep'), 'preset.deep')
  assert.equal(Model.presetLabelKey('exam'), 'preset.exam')
})
