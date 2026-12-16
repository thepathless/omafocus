import fs from 'node:fs'
import path from 'node:path'
import vm from 'node:vm'
import { fileURLToPath } from 'node:url'

export const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..')

// QML JS libraries start with `.pragma library`, which Node's parser rejects.
// Strip only that directive and evaluate the rest as ordinary JS.
export function loadModel() {
  const source = fs.readFileSync(path.join(ROOT, 'Model.js'), 'utf8')
    .replace(/^\s*\.pragma library\s*$/m, '')
  const context = {
    console, Date, Math, isNaN, isFinite, parseInt, parseFloat, Number, String, Array, Object
  }
  vm.createContext(context)
  vm.runInContext(source, context, { filename: 'Model.js' })
  return context
}

export function readRepoFile(relativePath) {
  return fs.readFileSync(path.join(ROOT, relativePath), 'utf8')
}
