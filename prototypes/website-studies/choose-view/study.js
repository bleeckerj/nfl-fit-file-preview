const root = document.querySelector('#choose-view')
const track = root.querySelector('.row')
const figure = track.querySelector('figure')
const canvas = figure.querySelector('canvas')
const context = canvas.getContext('2d')
const sheets = [...figure.querySelectorAll('img[hidden]')]
const video = figure.querySelector('video')
const play = figure.querySelector('button')
const slider = figure.querySelector('input')
const reduced = matchMedia('(prefers-reduced-motion: reduce)')
const hint = root.querySelector('[role=status]')
const scrollHint = hint.textContent
let requested = 0
let playing = false
let animation
let playOrigin
let pin, travel, inset

function paint(position) {
  requested = Math.max(0, Math.min(1, position))
  const index = Math.round(requested * (sheets.length * 12 - 1))
  const sheet = sheets[Math.floor(index / 12)]
  if (!sheet.complete || !sheet.naturalWidth) return
  const {width, height} = canvas
  context.drawImage(sheet, index % 3 * width, Math.floor(index % 12 / 3) * height,
    width, height, 0, 0, width, height)
  slider.value = Math.round(requested * 100)
}
for (const sheet of sheets) {
  sheet.addEventListener('load', () => { if (!playing) paint(requested) })
}

function stopPlayback() {
  playing = false
  cancelAnimationFrame(animation)
  video.pause()
  play.textContent = 'Play'
}
function followScroll() {
  if (reduced.matches || !travel) return
  if (playing && Math.abs(scrollY - playOrigin) < 12) return
  if (playing) stopPlayback()
  paint((pin - root.getBoundingClientRect().top - inset) / travel)
}
function measure() {
  inset = parseFloat(getComputedStyle(root).paddingTop)
  travel = parseFloat(getComputedStyle(root, '::after').height)
  pin = Math.min(innerHeight * 0.04, innerHeight * 0.96 - track.offsetHeight)
  track.style.setProperty('--pin', pin + 'px')
  followScroll()
}
function preferences() {
  hint.textContent = reduced.matches ? 'Drag the slider to tilt the map.' : scrollHint
  measure()
}

// Draw the decoded recording into the same surface used for scroll frames.
// Leave the last frame intact while playback starts or buffers.
function drawVideo() {
  if (!playing) return
  if (video.readyState >= 2 && !video.seeking) {
    context.drawImage(video, 0, 0)
    slider.value = Math.round(video.currentTime / video.duration * 100)
  }
  animation = requestAnimationFrame(drawVideo)
}
play.addEventListener('click', () => {
  if (playing) return stopPlayback()
  playing = true
  playOrigin = scrollY
  play.textContent = 'Pause'
  video.currentTime = 0
  video.play().then(drawVideo).catch(error => {
    if (!playing || error.name === 'AbortError') return
    stopPlayback()
    hint.textContent = 'Video playback is unavailable. Drag the slider to tilt the map.'
  })
})
video.addEventListener('ended', () => {
  stopPlayback()
  paint(1)
})
slider.addEventListener('input', () => {
  stopPlayback()
  paint(slider.valueAsNumber / 100)
})

figure.querySelector('.view-transport').hidden = false
window.addEventListener('scroll', followScroll, {passive:true})
window.addEventListener('resize', measure)
new ResizeObserver(measure).observe(track)
reduced.addEventListener('change', preferences)
preferences()
