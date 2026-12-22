// At 1280, 582 and 390 px run const before = measureView() in the preview console.
// While the map is pinned, scroll in both directions and run measureView(before).
function measureView(before) {
  const section = document.querySelector('#choose-view')
  const rect = node => node.getBoundingClientRect()
  if (section.querySelector('button, input, video')) throw Error('Unexpected playback controls')
  const [image, canvas] = [...section.querySelectorAll('.view-frame img, canvas')].map(rect)
  const near = (a,b) => {
    if (Math.abs(a-b) > 1) throw Error('View alignment mismatch: ' + a + ' vs ' + b)
  }
  near(document.documentElement.clientWidth, document.documentElement.scrollWidth)
  near(image.left, canvas.left)
  near(image.right, canvas.right)
  near(image.height, canvas.height)
  near(image.top, canvas.top)
  if (innerWidth <= 800) near(canvas.left, rect(section.querySelector('h2')).left)
  const positions = [canvas.left, canvas.top, canvas.width, canvas.height]
  if (before) positions.forEach((n, i) => near(n, before[i]))
  return positions
}
