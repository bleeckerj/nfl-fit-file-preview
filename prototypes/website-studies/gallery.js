import { photos, delivery } from './media.js'

export function attachGalleries(root, signal) {
  const choices = new Map()
  function choose(button) {
    const gallery = button.closest('[data-series]')
    const key = button.dataset.view
    const img = gallery.querySelector('img')
    const item = photos[key]
    for (const el of gallery.querySelectorAll('[data-view]')) {
      el.setAttribute('aria-pressed', String(el === button))
    }
    img.src = delivery(item.id)
    img.alt = item.alt
    img.width = item.width
    img.height = item.height
    for (const caption of gallery.querySelectorAll('[data-caption]')) caption.hidden = caption.dataset.caption !== key
    choices.set(gallery.dataset.series, key)
  }
  root.addEventListener('click', e => {
    const button = e.target.closest('[data-view]')
    if (button) choose(button)
  }, { signal })
  root.addEventListener('keydown', e => {
    const button = e.target.closest('[data-view]')
    if (!button) return
    const buttons = [...button.parentElement.querySelectorAll('button')]
    const index = buttons.indexOf(button)
    const n = buttons.length
    const next = {Home:0, End:n-1, ArrowRight:(index+1)%n, ArrowLeft:(index+n-1)%n}[e.key]
    if (next === undefined) return
    e.preventDefault()
    choose(buttons[next])
    buttons[next].focus({preventScroll:true})
  }, { signal })
  return () => {
    for (const gallery of root.querySelectorAll('[data-series]')) {
      const key = choices.get(gallery.dataset.series)
      const choice = [...gallery.querySelectorAll('[data-view]')].find(b => b.dataset.view === key)
      if (choice) choose(choice)
    }
  }
}
