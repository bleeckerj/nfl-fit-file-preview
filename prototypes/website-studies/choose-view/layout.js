// At 1280, 582 and 390 px run const before = measureView() in the preview console.
// Focus the slider and toggle playback, then run measureView(before).
function measureView(before) {
  const section = document.querySelector('#choose-view')
  const rect = node => node.getBoundingClientRect()
  const [image, canvas, play, slider] =
    [...section.querySelectorAll('.view-frame img, canvas, button, input')].map(rect)
  const near = (a,b) => {
    if (Math.abs(a-b) > 1) throw Error('View alignment mismatch: ' + a + ' vs ' + b)
  }
  near(document.documentElement.clientWidth, document.documentElement.scrollWidth)
  near(image.left, canvas.left)
  near(image.right, canvas.right)
  near(image.height, canvas.height)
  near(canvas.left, play.left)
  near(canvas.right, slider.right)
  near(play.top, slider.top)
  near(play.height, slider.height)
  if (innerWidth <= 800) near(canvas.left, rect(section.querySelector('h2')).left)
  const positions = [canvas, play, slider].flatMap(box =>
    [box.left, box.top - canvas.top, box.width, box.height])
  if (before) positions.forEach((n, i) => near(n, before[i]))
  return positions
}
