import { title, file, download } from './release.js'
import { editions } from './editions.js'
import { sections, stories, setup, questions } from './content.js'
import { photos, delivery } from './media.js'

function screen(key, priority = false, labeled = false) {
  const item = photos[key]
  return `<button type="button" class="enlarge" aria-haspopup="dialog" aria-label="Enlarge ${item.caption}" data-image="${key}">
    ${labeled ? '<span>'+item.label+'</span>' : ''}<img width="${item.width}" height="${item.height}" src="${delivery(item.id)}" alt="${item.alt}" ${priority ? 'fetchpriority="high"' : 'loading="lazy"'}>
  </button>`
}

export function renderProduct(product, style) {
  const edition = editions[style]
  // Server Control copies HTML and its display assets. Installers stay on the test network.
  const local = location.protocol === 'http:' && /^(?:localhost|127\.0\.0\.1|192\.168\.\d+\.\d+|10\.\d+\.\d+\.\d+|172\.(?:1[6-9]|2\d|3[01])\.\d+\.\d+)$/.test(location.hostname)
  const getApp = cls => `<a class="${cls}" href="${download}" download="${file}">Download for Mac <span aria-hidden="true">↓</span></a>`
  const releaseNote = 'Private beta · macOS 15 or later'
  const originals = new Map()
  // All markup here comes from the local catalog. Edits are applied only as text.
  function copy(key, label, text, tag = 'p', cls = '') {
    originals.set(key, text)
    return `<${tag} class="${cls}" data-field="${key}" data-label="${label}">${text}</${tag}>`
  }
  const link = (place, title, cls='') => `<a href="#${style}/${place}" class="${cls}">${title}</a>`
  const nav = (place, label) => link(place,copy('nav.'+place,'Navigation · '+label,label,'span'))
  const shot = (id, keys) => {
    const choices = keys.length > 1 ? `<div class="choices" role="group" aria-label="${sections[id]}">
      ${keys.map((key,i) => `<button type="button" data-view="${key}" aria-pressed="${!i}">${photos[key].label}</button>`).join('')}</div>` : ''
    const captions = keys.map((key,i) => `<span data-caption="${key}" ${i ? 'hidden':''}>${copy(id+'.'+key,sections[id]+' · '+photos[key].label,photos[key].caption,'span')}</span>`).join('')
    const comparison = id === 'chart' ? `<details class="comparison">
      <summary>Compare all three charts</summary>
      <div class="charts">${['plot0','plot1','plot2'].map(key => screen(key, false, true)).join('')}</div>
    </details>` : ''
    return `<figure class="gallery" data-series="${id}" data-keys="${keys.join(' ')}">
      ${choices}<div class="screen">${screen(keys[0])}</div>
      ${comparison}<figcaption>${captions}</figcaption></figure>`
  }
  const order = Object.keys(stories)
  const first = edition.feature
  const sequence = [first, ...order.filter(id=>id!==first)]
  const story = (id, index) => {
    const item = stories[id]
    return `<section class="story row" id="${id}" data-place="${id}">
       <div class="words">
         <p class="folio"><b>${String(index+1).padStart(2,'0')}</b>${item.label}</p>
         ${copy(id+'.title',sections[id]+' · Heading',item.title,'h2')}
         ${copy(id+'.body',sections[id]+' · Text',item.body)}
         ${item.detail ? copy(id+'.detail',sections[id]+' · Details',item.detail) : ''}
       </div>
       ${shot(id, item.photos[0] === edition.cover && id === first ? [...item.photos].reverse() : item.photos)}
     </section>`
  }
  const guides = setup.map(([title, body],i) => `<li>${copy('step.'+i+'.title','Step '+(i+1)+' · Heading',title,'h3')}${copy('step.'+i+'.body','Step '+(i+1),body)}</li>`).join('')
  const qa = questions.map(([q,a],i) => `<details><summary>${copy('q.'+i,'Question '+(i+1),q,'span')}</summary>${copy('a.'+i,'Answer '+(i+1),a)}</details>`).join('')
  product.innerHTML = `
    <header id="top" data-place="top">
      <nav class="product-nav" aria-label="FIT Preview">
        ${link('top','FIT Preview <span>for Mac</span>','home')}
        <div>${nav('finder','Quick Look')}${nav('terrain','Terrain')}${nav('export','Export')}${nav('setup','Setup')}</div>
      </nav>
    </header>
    <main id="main" tabindex="-1">
      <section class="cover row" aria-label="FIT Preview for Mac">
        <div class="words">
          <p class="eyebrow">Mac · Quick Look</p>
          ${copy('cover.title','Opening headline',edition.title,'h1')}
          ${copy('cover.intro','Opening text',edition.intro,'p','intro')}
          ${copy('cover.formats','File formats','Explore FIT, GPX, TCX and KML files on your Mac.','p','formats')}
          <div class="actions">
            ${local ? getApp('tour') : ''}
            ${link(first,copy('cover.action','Tour button','Explore FIT Preview','span')+' <span aria-hidden="true">↓</span>',local ? 'explore' : 'tour')}
          </div>
          <p class="release">${releaseNote}<br>${local ? title : link('setup','Get the test build on your Mac')}</p>
        </div>
        <figure class="lead">${screen(edition.cover,true)}</figure>
      </section>
      <nav class="directory" aria-label="Explore FIT Preview">
        ${sequence.map((id,i)=>link(id,'<b>0'+(i+1)+'</b> '+stories[id].label)).join('')}
      </nav>
      ${sequence.map(story).join('')}
      <section class="setup panel" id="setup" data-place="setup">
        <div class="panel-title">
          ${copy('setup.title','Setup heading','Getting started','h2')}
          <p>${title}<br>${releaseNote}<br>Apple silicon and Intel</p>
          ${local ? getApp('tour') : '<p>Open the local or LAN preview on your Mac and choose Download for Mac. The private web preview can’t host the ZIP.</p>'}
          <p>Julian Bleecker signed this build with Developer ID. Apple has not notarized it.</p>
        </div>
        <div class="instructions"><ol>${guides}</ol>${qa}</div>
      </section>
      <section class="origin panel" id="origin" data-place="origin">
        ${copy('origin.title','OMATA heading','How it started','h2')}
        <div>
          ${copy('origin.body','OMATA story','Julian Bleecker built FIT Preview while working on OMATA. He needed a quick way to see the route inside a ride file.')}
          <a href="https://nearfuturelaboratory.com/projects/2026/10/fit-preview/">Read the OMATA story ↗</a>
        </div>
      </section>
      <section class="products" id="products" data-place="products">
        ${copy('products.title','Other products heading','Other products from Near Future Laboratory','h2')}
        <article class="row" id="fargo" data-place="fargo">
          <div class="words">
            <h3>FargoFile</h3>
            ${copy('fargo.body','FargoFile introduction','A Mac file manager that lets you work with several folders in one window. Give each pane its own view and save the arrangement as a workspace.')}
            <details id="more-fargo">
              <summary>${copy('fargo.action','FargoFile details link','More about FargoFile','span')}</summary>
              ${copy('fargo.more','FargoFile details','Keep a folder of rides beside your exported maps. With FIT Preview installed, select a FIT file in Gallery to see the route and elevation profile. Press Space for Quick Look or choose Open with FIT Preview.')}
            </details>
          </div>
          ${shot('fargo',['workspace','panes'])}
        </article>
        <article class="row" id="video" data-place="video">
          <div class="words"><h3>Overland Traces</h3>
            ${copy('video.body','Overland Traces introduction','Turn a ride into a movie. Open a FIT, GPX or TCX file with GPS positions and timestamps in Overland Traces Studio. Choose a map and a camera angle, then download the video.')}
            ${copy('video.note','Overland Traces subscription','Overland Traces is a separate subscription.')}
            <a href="https://overlandtraces.com/samples#explore">${copy('video.action','Overland Traces link','Try a sample ride ↗','span')}</a>
          </div>
          <video controls playsinline muted preload="metadata" width="1920" height="1080"
            aria-label="Overland Traces ride across a topographic map"
            src="https://overlandtraces.com/samples/cover-topographic-landscape.mp4?v=bf093af75534667b">
            <a href="https://overlandtraces.com/samples">Watch sample rides</a>
          </video>
        </article>
      </section>
    </main>
    <footer>
      <a href="https://nearfuturelaboratory.com/">Near Future Laboratory</a>
      <a href="https://ko-fi.com/nearfuturelaboratory">${copy('tip','Ko-fi link','Leave a tip on Ko-fi ↗','span')}</a>
      <a href="https://github.com/bleeckerj/nfl-fit-file-preview/issues">Report an issue ↗</a>
      ${link('top','Back to top ↑')}
    </footer>`
  return originals
}
