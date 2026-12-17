import { ids } from './editions.js'

const storageKey = 'fit-preview.studies.v1'
export function parseDraft(json, known) {
  const data = JSON.parse(json)
  if (data?.project !== 'fit-preview' || data.version !== 1 || !data.text ||
      typeof data.text !== 'object' || Array.isArray(data.text)) throw Error('Wrong format')
  const changes = new Map()
  for (const [key, value] of Object.entries(data.text)) {
    const [scope, field] = key.split(':')
    if (!['all', ...ids].includes(scope) || !known.has(field) || key !== scope + ':' + field ||
        typeof value !== 'string' || !value.trim() || value.length > 5000) throw Error('Invalid edit')
    changes.set(key, value)
  }
  return changes
}

export function createDraft(known) {
  let changes = new Map()
  try {
    const data = localStorage.getItem(storageKey)
    if (data) changes = parseDraft(data, known)
  } catch { /* Keep editing available in private browsing. */ }
  const serialize = () => JSON.stringify({
    project: 'fit-preview', version: 1, text: Object.fromEntries(changes)
  }, null, 2)
  function save() {
    try { localStorage.setItem(storageKey, serialize()); return true }
    catch { return false }
  }
  return {
    has: (style, field) => changes.has(style + ':' + field),
    read: (style, field, original) => changes.get(style + ':' + field) ?? changes.get('all:' + field) ?? original,
    update(scope, field, text) {
      const key = scope + ':' + field
      if (text === null) changes.delete(key)
      else changes.set(key, text)
      return save()
    },
    serialize,
    replace(json) {
      const next = parseDraft(json, known)
      return () => { changes = next; return save() }
    }
  }
}
