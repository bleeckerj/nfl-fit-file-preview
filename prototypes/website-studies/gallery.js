import { photos, delivery } from './media.js'

export function attachGalleries(root) {
  const dialog = document.querySelector('#viewer')
  let current = 0, series = [], start = null, origin
  const choices = new Map()
  function render() {
    const item = photos[series[current]]
    const image = new Image(item.width,item.height)
    image.src = delivery(item.id)
    image.alt = item.alt
    document.querySelector('#photo').replaceChildren(image)
    const caption = origin?.querySelector('[data-caption="' + series[current] + '"]')
    document.querySelector('#legend').textContent = caption?.textContent || item.caption
    document.querySelector('#position').textContent = (current + 1) + ' / ' + series.length
    document.querySelector('#original').href = image.src
  }
  function move(step) {
    current = (current + series.length + step) % series.length
    render()
  }
  document.querySelector('#close').onclick = () => dialog.close()
  document.querySelector('#forward').onclick = () => move(1)
  document.querySelector('#back').onclick = () => move(-1)
  dialog.onkeydown = event => {
    if (event.key === 'ArrowRight') move(1)
    if (event.key === 'ArrowLeft') move(-1)
  }
  dialog.ontouchstart = e => { start = e.touches.length === 1 ? e.touches[0] : null }
  dialog.ontouchend = e => {
    if (!start || e.touches.length) return
    const dx = start.clientX - e.changedTouches[0].clientX
    const dy = start.clientY - e.changedTouches[0].clientY
    if (Math.abs(dx) > Math.max(55,Math.abs(dy)*2)) move(Math.sign(dx))
    start = null
  }
  dialog.onclick = event => { if (event.target === dialog) dialog.close() }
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
    gallery.querySelector('.enlarge').setAttribute('aria-label', 'Enlarge ' + item.caption)
    gallery.querySelector('.enlarge').dataset.image = key
    for (const caption of gallery.querySelectorAll('[data-caption]')) caption.hidden = caption.dataset.caption !== key
    choices.set(gallery.dataset.series, key)
  }
  root.addEventListener('click', e => {
    const button = e.target.closest('[data-view]')
    if (button) return choose(button)
    const expand = e.target.closest('.enlarge')
    if (!expand) return
    const keys = [...root.querySelectorAll('[data-image],[data-view]')].map(el => el.dataset.view || el.dataset.image)
    series = [...new Set([...(expand.closest('[data-series]')?.dataset.keys.split(' ') || []),...keys])]
    origin = expand.closest('[data-series]')
    current = series.indexOf(expand.dataset.image)
    render()
    dialog.showModal()
  })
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
  })
  return () => {
    for (const gallery of root.querySelectorAll('[data-series]')) {
      const key = choices.get(gallery.dataset.series)
      const choice = [...gallery.querySelectorAll('[data-view]')].find(b => b.dataset.view === key)
      if (choice) choose(choice)
    }
  }
}
