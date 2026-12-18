import { editions, ids, defaultDesign } from './editions.js'
import { sections } from './content.js'
import { productMarkup } from './product.js'
import { attachGalleries } from './gallery.js'
import { setupEditor } from './editor.js'

const byId = id => document.getElementById(id)
const product = byId('product'), design = byId('design'), jump = byId('jump')
const links = ids.map(id => {
  const {name,number} = editions[id]
  const link = document.createElement('a')
  link.href = '#' + id
  link.dataset.number = number
  link.textContent = name
  byId('studies').append(link)
  design.add(new Option(name,id))
  return link
})
const address = (id,place) => '#' + id + (place === 'top' ? '' : '/' + place)
function route() {
  const [id, section] = location.hash.slice(1).split('/')
  return [ids.includes(id) ? id : defaultDesign, Object.hasOwn(sections,section) ? section : 'top']
}
let current, defaults, editor
const restoreViews = attachGalleries(product)
function labels() {
  for (const option of jump.options) {
    const title = byId(option.value).querySelector(':scope > h2, :scope > .words h2')
    option.textContent = title?.textContent || sections[option.value]
  }
}
function render() {
  if (location.hash === '#main' && current) {
    byId('main').focus({preventScroll:true})
    byId('main').scrollIntoView()
    return
  }
  const [id,place] = route()
  if (id !== current) {
    const expanded = [...product.querySelectorAll('details')].map(el=>el.open)
    current = design.value = document.body.dataset.style = id
    document.title = 'FIT Preview for Mac · ' + editions[id].name
    links.forEach((a,i) => i === ids.indexOf(id) ? a.setAttribute('aria-current','page') : a.removeAttribute('aria-current'))
    // Remote previews omit the installer. Use the same release on GitHub there.
    const local = location.protocol === 'http:' && /^(?:localhost|127\.0\.0\.1|192\.168\.\d+\.\d+|10\.\d+\.\d+\.\d+|172\.(?:1[6-9]|2\d|3[01])\.\d+\.\d+)$/.test(location.hostname)
    defaults = new Map()
    product.innerHTML = productMarkup(editions[id], {prefix:id+'/',local,originals:defaults})
    jump.replaceChildren(...[...product.querySelectorAll('[data-place]')].map(el => new Option(sections[el.id],el.id)))
    product.querySelectorAll('details').forEach((el,i)=> { el.open = expanded[i] || false })
    editor ??= setupEditor(product,()=>current,()=>defaults,labels)
    restoreViews()
    editor.bind()
  }
  jump.value = place
  if (place === 'top') window.scrollTo(0,0)
  else byId(place).scrollIntoView({block:'start'})
  updateLinks(place)
}
function updateLinks(place) {
  links.forEach((link,i) => {link.hash = address(ids[i],place)})
  jump.value = place
}
function visible() {
  if (scrollY < 60) return 'top'
  if (scrollY + innerHeight >= document.documentElement.scrollHeight - 2) return 'video'
  const mark = innerHeight * .24 + 44
  return [...product.querySelectorAll('[data-place]')].filter(el => el.getBoundingClientRect().top <= mark).at(-1)?.id || 'top'
}
function navigate(hash) {
  if (hash === location.hash) render()
  else location.hash = hash
}
function change(step) {
  const index = (ids.indexOf(current) + step + ids.length) % ids.length
  navigate(address(ids[index], jump.value))
}
byId('previous').onclick = () => change(-1)
byId('next').onclick = () => change(1)
design.onchange = () => navigate(address(design.value,jump.value))
jump.onchange = () => navigate(address(current,jump.value))
window.addEventListener('hashchange',render)
let queued = false
window.addEventListener('scroll', () => {
  if (queued) return
  queued = true
  requestAnimationFrame(() => {
    queued = false
    const place = route()[1]
    updateLinks(Math.abs(byId(place).getBoundingClientRect().top - 44) < 2 ? place : visible())
  })
},{passive:true})
product.addEventListener('click', event => {
  const a = event.target.closest('a')
  if (!a || !a.getAttribute('href').startsWith('#') || event.metaKey || event.ctrlKey) return
  event.preventDefault()
  navigate(a.hash)
})
render()
