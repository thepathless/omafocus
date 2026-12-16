import test from 'node:test'
import assert from 'node:assert/strict'
import fs from 'node:fs'
import { ROOT, readRepoFile } from './helpers/load-logic.mjs'

const manifest = JSON.parse(fs.readFileSync(`${ROOT}/manifest.json`, 'utf8'))
const barWidget = readRepoFile('BarWidget.qml')
const overlay = readRepoFile('FocusOverlay.qml')
const catalog = JSON.parse(fs.readFileSync(`${ROOT}/i18n/en.json`, 'utf8'))

function stripComments(source) {
  return source.replace(/\/\*[\s\S]*?\*\//g, '').replace(/^\s*\/\/.*$/gm, '')
}

function countMatches(source, regex) {
  return [...source.matchAll(regex)].length
}

test('manifest declares a unique namespaced plugin with bar widget and overlay', () => {
  assert.equal(manifest.id, 'thepathless.omafocus')
  assert.deepEqual(manifest.kinds, ['bar-widget', 'overlay'])
  assert.equal(manifest.keepLoaded, true)
  assert.equal(manifest.entryPoints.barWidget, 'BarWidget.qml')
  assert.equal(manifest.entryPoints.overlay, 'FocusOverlay.qml')
  assert.ok(manifest.barWidget.schema.some(item => item.key === 'preset'))
  assert.ok(manifest.barWidget.schema.some(item => item.key === 'autoStart'))
})

test('bar widget uses the shell IPC bridge and has no panel contract conflict', () => {
  for (const token of ['BarWidget {', 'moduleName: "thepathless.omafocus"', 'root.bar.shell.toggle', 'WidgetButton {']) {
    assert.ok(barWidget.includes(token), `BarWidget.qml is missing ${token}`)
  }
})

test('overlay exposes the shell open/close contract and keyboard controls', () => {
  for (const token of [
    'Item {',
    'property bool opened: false',
    'function open(payloadJson)',
    'function close()',
    'OverlayWindow {',
    'shown: root.opened',
    'WlrLayershell.namespace',
    'Key_Escape',
    'Key_Space',
    'Text.PlainText'
  ]) {
    assert.ok(overlay.includes(token), `FocusOverlay.qml is missing ${token}`)
  }
})

test('all Text elements use PlainText', () => {
  for (const [name, source] of [['BarWidget.qml', barWidget], ['FocusOverlay.qml', overlay]]) {
    const clean = stripComments(source)
    const texts = countMatches(clean, /^\s*Text\s*\{/gm)
    const plain = countMatches(clean, /textFormat:\s*Text\.PlainText/g)
    assert.equal(plain, texts, `${name} has a Text element without textFormat: Text.PlainText`)
    assert.doesNotMatch(clean, /Text\.AutoText|Text\.RichText|Text\.StyledText/)
  }
  assert.ok(countMatches(stripComments(overlay), /^\s*Text\s*\{/gm) > 0, 'overlay should render text')
})

test('view code has no hardcoded theme hex palette', () => {
  for (const [name, source] of [['BarWidget.qml', barWidget], ['FocusOverlay.qml', overlay]]) {
    const clean = stripComments(source)
    assert.doesNotMatch(clean, /#[0-9a-fA-F]{6}\b/, `${name} contains a hardcoded hex color`)
  }
})

test('animation durations use Style.duration', () => {
  for (const [name, source] of [['BarWidget.qml', barWidget], ['FocusOverlay.qml', overlay]]) {
    const clean = stripComments(source)
    assert.doesNotMatch(clean, /duration:\s*\d+\b/, `${name} has a bare animation duration`)
  }
})

test('every literal translation key exists in the English catalog', () => {
  for (const [name, source] of [['BarWidget.qml', barWidget], ['FocusOverlay.qml', overlay]]) {
    const keys = [...source.matchAll(/strings\.t\(\s*['"]([^'"]+)['"]/g)].map(match => match[1])
    for (const key of keys) {
      assert.equal(typeof catalog[key], 'string', `${name} key ${key} is missing from i18n/en.json`)
      assert.ok(catalog[key].length > 0, `${name} key ${key} is empty`)
    }
  }
})

test('bar widget timer stops while idle and overlay uses the shared state file', () => {
  assert.match(barWidget, /session\.status\s*===\s*["']running["']|status\s*===\s*["']running["']/)
  assert.match(overlay, /\.config\/omarchy\/omafocus\.json/)
  assert.match(overlay, /Model\.remainingSeconds/)
})
