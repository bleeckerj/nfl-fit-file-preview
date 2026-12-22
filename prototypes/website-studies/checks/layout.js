// Paste this expression in the browser console on any study. Repeat at 1440,
// 390 and 320 CSS pixels, after opening a disclosure, editing text or changing images.
// Pass a previously returned toolbar array to check stationary control positions.
function measure(previous) {
  const find = selector => [...document.querySelectorAll(selector)]
  const rect = node => node.getBoundingClientRect()
  const errors = []
  const near = (a,b,label) => { if (Math.abs(a-b)>1) errors.push([label,a,b]) }
  const nav = rect(document.querySelector('.product-nav .home'))
  const width = document.documentElement.clientWidth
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
  near(document.documentElement.scrollWidth,width,'viewport')
  const release = document.querySelector('[data-style=solar] .cover .release')
  if (phone && release && getComputedStyle(release).backgroundColor === 'rgba(0, 0, 0, 0)') {
    errors.push('Cover stripes can obscure the release label')
  }
  const blocks = find('#main > section:not(.products)')
  blocks.forEach((block,index)=>{
    const expected = index % 2 === 0 || index === blocks.length-1
    for (const selector of ['.tour','.tip']) {
      const links = block.querySelectorAll(selector)
      if (links.length !== Number(expected)) errors.push([block.id,selector,'count'])
      if (expected && links[0]?.href !== document.querySelector('.cover '+selector).href)
        errors.push([block.id,selector,'destination'])
    }
    if (!expected || !block.querySelector('.tour') || !block.querySelector('.tip')) return
    const button = rect(block.querySelector('.tour'))
    const tip = rect(block.querySelector('.tip'))
    const heading = rect(block.querySelector('h1,h2'))
    near(button.left,heading.left,block.id+' heading')
    near(button.left,tip.left,block.id+' tip')
    near(button.width,rect(document.querySelector('.cover .tour')).width,block.id+' width')
    near(tip.top,button.bottom+8,block.id+' spacing')
    if (tip.right > width+1 || button.right > width+1) errors.push(block.id+' overflow')
  })
  for (const story of find('.story, #fargo, #video')) {
    const media = rect(story.querySelector('.gallery,.trace-video'))
    near(rect(story.querySelector('.words > p:not(.folio)')).left,nav.left,story.id+' text')
    if (story.id === 'video') {
      near(media.height,media.width*5/4,'Overland Traces frame')
      for (const layer of story.querySelectorAll('.trace-video img, .trace-video iframe')) {
        const box = rect(layer)
        for (const edge of ['top','right','bottom','left']) near(box[edge],media[edge],'Overland Traces '+edge)
      }
      const heading = rect(story.querySelector('h3'))
      if (phone) {
        near(heading.left,media.left,'Overland Traces heading left')
        if (heading.bottom > media.top) errors.push('Overland Traces heading overlaps video')
      } else near(heading.top,media.top,'Overland Traces heading top')
      if (media.width < 1) errors.push('Missing video')
    }
    if (story.id === 'export') {
      const image = story.querySelector('.screen img')
      const box = rect(image)
      const style = getComputedStyle(image)
      near(box.left,media.left,'Frame & Save image')
      if (style.objectFit !== 'contain' || !style.objectPosition.startsWith('0%'))
        errors.push('Frame & Save image must be fully visible and left aligned')
      if (phone) near(box.width,media.width,'Frame & Save mobile width')
      for (const button of story.querySelectorAll('.choices button'))
        near(rect(button).height,44,'Frame & Save control height')
    }
    near(media.right,width-nav.left,story.id+' right')
    const visit = story.querySelector('.product-link')
    if (visit) near(rect(visit).left,nav.left,story.id+' link')
    if (phone) near(media.left,nav.left,story.id+' narrow media')
    for (const el of story.querySelectorAll('.choices, .screen, figcaption')) {
      near(rect(el).left,media.left,story.id+' gallery')
    }
  }
  for (const node of find('.screen img,.lead img')) {
    const r = rect(node)
    const ratio = node.width / node.height
    if (node.naturalWidth && Math.abs(node.naturalWidth/node.naturalHeight-ratio)>.01 && getComputedStyle(node).objectFit !== 'contain') errors.push(node.alt)
    if (r.width<1 || r.height<1 || r.x<0 || r.right>width+1) errors.push(node.alt)
  }
  return { design:document.body.dataset.style, width:innerWidth, toolbar, errors }
}
measure()
