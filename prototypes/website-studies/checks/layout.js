// Paste this expression in the browser console on any study. Repeat at 1440,
// 390 and 320 CSS pixels, after opening a disclosure, editing text or changing images.
// Pass a previously returned toolbar array to check stationary control positions.
function measure(previous) {
  const find = selector => [...document.querySelectorAll(selector)]
  const rect = node => node.getBoundingClientRect()
  const errors = []
  const near = (a,b,label) => { if (Math.abs(a-b)>1) errors.push([label,a,b]) }
  const nav = rect(document.querySelector('.product-nav .home'))
  const phone = innerWidth <= 800
  const toolbar = find('.switcher a, .switcher button, .switcher select')
    .filter(node=>rect(node).width)
    .map(node=>[rect(node).x,rect(node).y,rect(node).height])
  toolbar.forEach(([x,y,h],i)=>{
    near(y,toolbar[0][1],'toolbar top')
    near(h,toolbar[0][2],'toolbar height')
    if (previous) {
      near(previous[i][0],x,'toolbar left')
      near(previous[i][1],y,'toolbar top')
    }
  })
  near(document.documentElement.scrollWidth,innerWidth,'viewport')
  for (const story of find('.story, #fargo, #video')) {
    const media = rect(story.querySelector('.gallery,video'))
    near(rect(story.querySelector('.words > p:not(.folio)')).left,nav.left,story.id+' text')
    near(media.right,innerWidth-nav.left,story.id+' right')
    if (phone) near(media.left,nav.left,story.id+' narrow media')
    for (const el of story.querySelectorAll('.choices, .screen, figcaption')) {
      near(rect(el).left,media.left,story.id+' gallery')
    }
  }
  for (const node of find('.screen img,.lead img')) {
    const r = rect(node)
    const ratio = node.width / node.height
    if (node.naturalWidth && Math.abs(node.naturalWidth/node.naturalHeight-ratio)>.01 && getComputedStyle(node).objectFit !== 'contain') errors.push(node.alt)
    if (r.width<1 || r.height<1 || r.x<0 || r.right>innerWidth+1) errors.push(node.alt)
  }
  return { design:document.body.dataset.style, width:innerWidth, toolbar, errors }
}
measure()
