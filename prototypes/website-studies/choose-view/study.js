const root = document.querySelector('#choose-view')
const video = root.querySelector('video')
const modes = root.querySelectorAll('[data-mode]')
const play = root.querySelector('.view-transport button')
const slider = root.querySelector('input')
const hint = root.querySelector('[role=status]')
const reduced = matchMedia('(prefers-reduced-motion: reduce)')
const descriptions = {
  auto: 'Move left or right across the map to take control.',
  scrub: 'Move left or right across the map, or drag the slider.',
  scroll: 'Scroll down to tilt the map. Scroll up to reverse.'
}

let visible = false
let mode
let target
function flushSeek() {
  if (target == null || video.seeking || !Number.isFinite(video.duration)) return
  // Keep the last frame visible without hitting the loop boundary.
  video.currentTime = target * Math.max(0, video.duration - 0.02)
  target = null
}
function seek(fraction) {
  const position = Math.max(0, Math.min(1, fraction))
  if (target === position) return
  target = position
  slider.value = Math.round(target * 100)
  flushSeek()
}
video.addEventListener('seeked', flushSeek)
video.addEventListener('loadedmetadata', flushSeek)
video.addEventListener('timeupdate', () => {
  if (mode === 'auto' && video.duration) slider.value = Math.round(100 * video.currentTime / video.duration)
})

function followScroll() {
  if (mode !== 'scroll') return
  const { top, height } = video.getBoundingClientRect()
  seek(0.5 + (innerHeight / 2 - top - height / 2) / (innerHeight * 0.58))
}
window.addEventListener('scroll', followScroll, { passive:true })
window.addEventListener('resize', followScroll)

function syncPlayback() {
  if (mode !== 'auto' || !visible || document.hidden) {
    video.pause()
    return
  }
  video.play().catch(error => {
    if (error.name !== 'AbortError' && mode === 'auto') select('scrub')
  })
}
function select(next) {
  mode = root.dataset.mode = next
  for (const button of modes) button.setAttribute('aria-pressed', String(button.dataset.mode === mode))
  play.textContent = mode === 'auto' ? 'Pause' : 'Play'
  hint.textContent = descriptions[mode]
  if (mode === 'auto') target = null
  syncPlayback()
  followScroll()
}
for (const button of modes) button.addEventListener('click', () => select(button.dataset.mode))
play.addEventListener('click', () => select(mode === 'auto' ? 'scrub' : 'auto'))
function scrub(fraction) {
  if (mode !== 'scrub') select('scrub')
  seek(fraction)
}
slider.addEventListener('input', () => scrub(slider.valueAsNumber / 100))

function point(event) {
  if (mode === 'scroll' || !event.isPrimary) return
  const {left, width} = video.getBoundingClientRect()
  scrub((event.clientX - left) / width)
}
let touchStart
video.addEventListener('pointerdown', event => {
  if (mode === 'scroll' || !event.isPrimary) return
  video.setPointerCapture(event.pointerId)
  if (event.pointerType === 'touch') {
    touchStart = event
    return
  }
  point(event)
})
video.addEventListener('pointermove', event => {
  if (touchStart?.pointerId === event.pointerId) {
    const dx = Math.abs(event.clientX - touchStart.clientX)
    if (dx < 6 || dx <= Math.abs(event.clientY - touchStart.clientY)) return
    touchStart = null
  }
  if (event.pointerType === 'mouse' && !event.buttons && !event.movementX) return
  point(event)
})
video.addEventListener('lostpointercapture', event => {
  if (touchStart?.pointerId === event.pointerId) touchStart = null
})

video.controls = false
video.muted = true
root.querySelectorAll('[hidden]').forEach(el => { el.hidden = false })
select(reduced.matches ? 'scrub' : 'auto')
reduced.addEventListener('change', () => { if (reduced.matches) select('scrub') })
document.addEventListener('visibilitychange', syncPlayback)
new IntersectionObserver(([entry]) => {
  visible = entry.isIntersecting
  syncPlayback()
}, {threshold:0.15}).observe(video)
