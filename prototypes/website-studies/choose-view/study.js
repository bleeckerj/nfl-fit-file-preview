const root = document.querySelector('#choose-view')
const track = root.querySelector('.row')
const canvas = track.querySelector('canvas')
const context = canvas.getContext('2d')
const sheets = [...track.querySelectorAll('img[hidden]')]
const reduced = matchMedia('(prefers-reduced-motion: reduce)')
let pin, travel, inset
let displayed = -1

function followScroll() {
  if (reduced.matches || !travel) return
  const position = (pin - root.getBoundingClientRect().top - inset) / travel
  const index = Math.round(Math.max(0, Math.min(1, position)) * (sheets.length * 12 - 1))
  if (index === displayed) return

  // Keep the last visible frame while the next sheet loads.
  const sheet = sheets[Math.floor(index / 12)]
  if (!sheet.complete || !sheet.naturalWidth) return
  const {width, height} = canvas
  context.drawImage(sheet, index % 3 * width, Math.floor(index % 12 / 3) * height,
    width, height, 0, 0, width, height)
  displayed = index
}

function measure() {
  inset = parseFloat(getComputedStyle(root).paddingTop)
  travel = parseFloat(getComputedStyle(root, '::after').height)
  pin = Math.min(innerHeight * 0.04, innerHeight * 0.96 - track.offsetHeight)
  track.style.setProperty('--pin', pin + 'px')
  followScroll()
}

for (const sheet of sheets) sheet.addEventListener('load', followScroll)
window.addEventListener('scroll', followScroll, {passive:true})
window.addEventListener('resize', measure)
new ResizeObserver(measure).observe(track)
reduced.addEventListener('change', measure)
measure()
