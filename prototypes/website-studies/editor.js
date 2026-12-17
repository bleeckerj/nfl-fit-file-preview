import { editions } from './editions.js'
import { createDraft } from './drafts.js'

const byId = id => document.getElementById(id)

export function setupEditor(product, style, originals, refresh) {
  const panel = byId('editor'), edit = byId('edit'), input = byId('wording')
  const field = byId('field'), scope = byId('scope'), load = byId('import')
  const draft = createDraft(originals())
  const message = text => { byId('feedback').textContent = text }
  const status = ok => message(ok ? 'Saved in this browser.' : 'Tab only. Save a file to keep your edits.')
  const targets = () => [...product.querySelectorAll('[data-field]')]
  const selected = () => targets().find(node => node.dataset.field === field.value)
  const value = node => draft.read(style(), node.dataset.field, originals().get(node.dataset.field))
  const show = node => {
    node.textContent = value(node)
    node.classList.toggle('revised', node.textContent !== originals().get(node.dataset.field))
  }
  function select(key, reveal = true) {
    const node = targets().find(item => item.dataset.field === key) || targets()[0]
    if (!node) return
    field.value = node.dataset.field
    for (const item of targets()) item.classList.toggle('selected', item === node && !panel.hidden)
    const local = draft.has(style(),field.value) || field.value.startsWith('cover.')
    scope.replaceChildren(new Option('All designs','all'), new Option('Only ' + editions[style()].name,style()))
    scope.value = local ? style() : 'all'
    input.value = value(node)
    if (!panel.hidden && reveal) {
      const caption = node.closest('[data-caption]')
      if (caption?.hidden) {
        const gallery = caption.closest('.gallery')
        gallery.querySelector('[data-view="' + caption.dataset.caption + '"]')?.click()
      }
      const disclosure = node.closest('details')
      if (disclosure && !node.closest('summary')) disclosure.open = true
      node.scrollIntoView({block:'center'})
      input.focus({preventScroll:true})
      input.select()
    }
  }
  function bind() {
    const key = field.value
    const nodes = targets()
    for (const node of nodes) show(node)
    field.replaceChildren(...nodes.map(node => new Option(node.dataset.label, node.dataset.field)))
    select(key, !panel.hidden)
    refresh()
  }
  function close() {
    panel.hidden = true
    edit.setAttribute('aria-expanded','false')
    document.body.classList.remove('editing')
    selected()?.classList.remove('selected')
    edit.focus({preventScroll:true})
  }
  edit.onclick = () => {
    if (!panel.hidden) return close()
    const place = byId('jump').value
    const area = place === 'top' ? product.querySelector('.cover') : byId(place)
    const visible = node => {
      const r = node.getBoundingClientRect()
      return r.height && r.top >= 44 && r.top < innerHeight
    }
    const current = targets().find(node => area?.contains(node) && visible(node)) ||
      targets().find(visible) || area?.querySelector('[data-field]')
    panel.hidden = false
    edit.setAttribute('aria-expanded','true')
    document.body.classList.add('editing')
    message('Choose outlined text to edit.')
    position()
    select(current?.dataset.field)
  }
  product.addEventListener('click', event => {
    if (panel.hidden) return
    const node = event.target.closest('[data-field]')
    if (!node) return
    event.preventDefault()
    event.stopPropagation()
    select(node.dataset.field)
  }, true)
  field.onchange = () => select(field.value)
  function effective() {
    const node = selected()
    input.value = draft.read(scope.value,field.value, originals().get(field.value))
    if (scope.value === 'all' && draft.has(style(),field.value)) {
      message('This design has its own edit. Restore it to see shared text.')
    } else message('Editing ' + node.dataset.label)
  }
  scope.onchange = effective
  function update(text) {
    if (text !== null && !text.trim()) return message('Type some text or choose Restore.')
    const saved = draft.update(scope.value,field.value,text)
    show(selected())
    refresh()
    status(saved)
    if (scope.value === 'all' && draft.has(style(),field.value)) message('Shared edit saved. This design keeps its own wording.')
  }
  input.oninput = () => update(input.value)
  byId('restore').onclick = () => { update(null); effective() }
  byId('done').onclick = close
  document.addEventListener('keydown', event => {
    if (!panel.hidden && event.key === 'Escape' && !byId('viewer').open) close()
  })
  byId('copy').onclick = async () => {
    try { await navigator.clipboard.writeText(input.value); message('Copied.') }
    catch { input.select(); message('Press Command-C to copy.') }
  }
  byId('save').onclick = () => {
    const a = document.createElement('a')
    a.href = URL.createObjectURL(new Blob([draft.serialize()],{type:'application/json'}))
    a.download = 'FIT-Preview-text.json'
    document.body.append(a)
    a.click()
    a.remove()
    setTimeout(() => URL.revokeObjectURL(a.href),30000)
    message('Exported text for all four designs.')
  }
  byId('load').onclick = () => load.click()
  load.onchange = async () => {
    const file = load.files[0]
    load.value = ''
    if (!file) return
    try {
      if (file.size > 3000000) throw Error()
      const apply = draft.replace(await file.text())
      if (!window.confirm('Replace your FIT Preview text edits in this browser with the selected file?')) return
      const saved = apply()
      bind()
      status(saved)
    } catch { message('Choose a valid FIT Preview text file. No edits changed.') }
  }
  function position() {
    const port = window.visualViewport
    const inset = port && port.scale === 1 ? Math.max(0,innerHeight - port.height - port.offsetTop) : 0
    panel.style.bottom = inset + 'px'
    document.documentElement.style.setProperty('--editor-height', panel.offsetHeight + inset + 'px')
  }
  new ResizeObserver(position).observe(panel)
  window.visualViewport?.addEventListener('resize',position)
  window.visualViewport?.addEventListener('scroll',position)
  return { bind, draft }
}
