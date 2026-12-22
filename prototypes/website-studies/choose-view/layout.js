// In the preview console at 1280, 390 and 320 px, run const before = measureView().
// Switch playback modes, focus the slider, then run measureView(before).
function measureView(before) {
  const section = document.querySelector('#choose-view')
  const rect = el => el.getBoundingClientRect()
  const [loop, scrub, scroll, video, play, slider] =
    [...section.querySelectorAll('button,video,input')].map(rect)
  const near = (a, b) => {
    if (Math.abs(a - b) > 1) throw Error('View alignment mismatch: ' + a + ' vs ' + b)
  }
  near(document.documentElement.clientWidth, document.documentElement.scrollWidth)
  near(loop.left, rect(section.querySelector('h2')).left)
  near(loop.top, scrub.top)
  near(loop.top, scroll.top)
  near(video.left, play.left)
  near(video.right, slider.right)
  near(play.top, slider.top)
  if (innerWidth <= 800) {
    near(loop.left, video.left)
    near(scroll.right, video.right)
  }
  const positions = [loop, scrub, scroll, video, play, slider].flatMap(box =>
    [box.left, box.top - rect(section).top, box.width, box.height])
  if (before) positions.forEach((n, i) => near(n, before[i]))
  return positions
}
