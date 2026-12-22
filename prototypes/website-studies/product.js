import { copyText } from './copy.js'
import { title, file, download, publicDownload } from './release.js'
import { sections, stories, setup, questions } from './content.js'
import { photos, delivery } from './media.js'

function screen(key, priority = false, labeled = false) {
  const item = photos[key]
  const image = `<img width="${item.width}" height="${item.height}" src="${delivery(item.id)}" alt="${item.alt}" ${priority ? 'fetchpriority="high"' : 'loading="lazy"'}>`
  return labeled ? `<div class="chart"><span>${item.label}</span>${image}</div>` : image
}

function traceVideo() {
  const poster = delivery('6af9fda0-c0e2-4366-62e4-d7b371410300')
  const player = 'https://player.mux.com/isbSsT7IPWTnCmWFn201y8GLEDoroxJ00Hf01LbPZFNLRE'
  return `<div class="trace-video">
    <img src="${poster}" alt="" width="1080" height="1350" loading="lazy">
    <iframe title="Pacific to the Left, Pacific to the Right — Overland Traces"
      src="${player}?autoplay=true&amp;muted=true&amp;loop=true&amp;poster=${encodeURIComponent(poster)}"
      width="1080" height="1350" loading="lazy" allow="autoplay; fullscreen; picture-in-picture" allowfullscreen></iframe>
  </div>`
}

function mapboxGuide() {
  return `<details class="mapbox-guide">
    <summary>How do I get a token?</summary>
    <ol>
      <li>Sign in to <a href="https://console.mapbox.com/account/access-tokens/">Mapbox</a> or <a href="https://account.mapbox.com/auth/signup/">create a free account</a>.</li>
      <li>Copy your public token starting with <code>pk.</code> Keep secret tokens beginning with <code>sk.</code> private.</li>
      <li>Open <strong>FIT Preview → Settings</strong>, paste the token and click <strong>Test Connection</strong>. When the test succeeds, click <strong>Save</strong>.</li>
    </ol>
    <p>Free use has limits. With a payment method on file, Mapbox can charge for usage above its <a href="https://www.mapbox.com/pricing/">free tier</a>.</p>
  </details>`
}

// The public page uses ordinary fragment links and the notarized GitHub download.
export function productMarkup(edition, { prefix = '', local = false, originals = null, footer = true, nflOrigin = 'https://nearfuturelaboratory.com' } = {}) {
  const getApp = `<a class="tour" href="${local ? download : publicDownload}"${local ? ' download="'+file+'"' : ''}>Download for Mac <span aria-hidden="true">↓</span></a>`
  const fargo = 'https://fargofile.com/'
  const traces = 'https://overlandtraces.com/'
  const koFi = 'https://ko-fi.com/nearfuturelaboratory'
  const tipLabel = 'Leave a tip on Ko-fi ↗'
  const tip = `<a class="tip" href="${koFi}">${tipLabel}</a>`
  const downloadPair = `<div class="download-pair">${getApp}${tip}</div>`
  const releaseNote = 'Prerelease · macOS 15 or later'
  // All markup here comes from the local catalog. Edits are applied only as text.
  function copy(key, label, text, tag = 'p', cls = '') {
    if (originals) originals.set(key, text)
    const fields = originals ? ` data-field="${key}" data-label="${label}"` : ''
    return `<${tag} class="${cls}"${fields}>${text}</${tag}>`
  }
  const link = (place, title, cls='') => `<a href="#${prefix}${place}" class="${cls}">${title}</a>`
  const nav = (place, label) => link(place,copy('nav.'+place,'Navigation · '+label,label,'span'))
  const shot = (id, keys) => {
    const choices = keys.length > 1 ? `<div class="choices" role="group" aria-label="${sections[id]}">
      ${keys.map((key,i) => `<button type="button" data-view="${key}" aria-pressed="${!i}">${photos[key].label}</button>`).join('')}</div>` : ''
    const captions = keys.map((key,i) => `<span data-caption="${key}" ${i ? 'hidden':''}>${copy(id+'.'+key,sections[id]+' · '+photos[key].label,photos[key].caption,'span')}</span>`).join('')
    const comparison = id === 'chart' ? `<details class="comparison">
      <summary>Compare all three charts</summary>
      <div class="charts">${['plot0','plot1','plot2'].map(key => screen(key, false, true)).join('')}</div>
    </details>` : ''
    return `<figure class="gallery" data-series="${id}">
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
         ${index % 2 === 1 ? downloadPair : ''}
         ${id === 'map' ? mapboxGuide() : ''}
       </div>
       ${shot(id, item.photos[0] === edition.cover && id === first ? [...item.photos].reverse() : item.photos)}
     </section>`
  }
  const guides = setup.map(([title, body],i) => `<li>${copy('step.'+i+'.title','Step '+(i+1)+' · Heading',title,'h3')}${copy('step.'+i+'.body','Step '+(i+1),body)}</li>`).join('')
  const qa = questions.map(([q,a],i) => `<details><summary>${copy('q.'+i,'Question '+(i+1),q,'span')}</summary>${copy('a.'+i,'Answer '+(i+1),a)}</details>`).join('')
  return `
    <header id="top" data-place="top">
      <nav class="product-nav" aria-label="FIT Preview">
        ${link('top','FIT Preview <span>for Mac</span>','home')}
        <div>${nav('finder','Quick Look')}${nav('export','Export')}${nav('setup','Setup')}</div>
      </nav>
    </header>
    <main id="main" tabindex="-1">
      <section class="cover row" aria-label="FIT Preview for Mac">
        <div class="words">
          <p class="eyebrow">Mac · Quick Look</p>
          ${copy('cover.title','Opening headline',edition.title,'h1')}
          ${copy('cover.intro','Opening text',edition.intro,'p','intro')}
          ${copy('cover.formats','File formats',copyText['cover.formats'],'p','formats')}
          <div class="actions">
            ${downloadPair}
            ${link(first,copy('cover.action','Tour button',copyText['cover.action'],'span')+' <span aria-hidden="true">↓</span>','explore')}
          </div>
          <p class="release">${releaseNote}<br>${title}</p>
        </div>
        <figure class="lead">${screen(edition.cover,true)}</figure>
      </section>
      <nav class="directory" aria-label="Explore FIT Preview">
        ${sequence.map((id,i)=>link(id,'<b>0'+(i+1)+'</b> '+stories[id].label)).join('')}
      </nav>
      ${sequence.map(story).join('')}
      <section class="setup panel" id="setup" data-place="setup">
        <div class="panel-title">
          ${copy('setup.title','Setup heading',copyText['setup.title'],'h2')}
          <p>${title}<br>${releaseNote}<br>Apple silicon and Intel</p>
          ${sequence.length % 2 === 1 ? downloadPair : ''}
        </div>
        <div class="instructions"><ol>${guides}</ol>${qa}</div>
      </section>
      <section class="origin panel" id="origin" data-place="origin">
        <div class="words">
          ${copy('origin.title','OMATA heading',copyText['origin.title'],'h2')}
          ${downloadPair}
        </div>
        <div>
          ${copy('origin.body','OMATA story',copyText['origin.body'])}
          ${copy('origin.preview','OMATA story · Quick Look',copyText['origin.preview'])}
          <a href="${nflOrigin}/projects/2026/10/fit-preview/">Read the project notes ↗</a>
        </div>
      </section>
      <section class="products" id="products" data-place="products">
        ${copy('products.title','Other products heading',copyText['products.title'],'h2')}
        <article class="row" id="fargo" data-place="fargo">
          <div class="words">
            <h3><a href="${fargo}">FargoFile</a></h3>
            ${copy('fargo.body','FargoFile introduction',copyText['fargo.body'])}
            <a class="product-link" href="${fargo}">Visit FargoFile ↗</a>
            <details id="more-fargo">
              <summary>${copy('fargo.action','FargoFile details link',copyText['fargo.action'],'span')}</summary>
              ${copy('fargo.more','FargoFile details',copyText['fargo.more'])}
            </details>
          </div>
          ${shot('fargo',['workspace','panes'])}
        </article>
        <article class="row" id="video" data-place="video">
          <div class="words"><h3><a href="${traces}">Overland Traces</a></h3>
            ${copy('video.body','Overland Traces introduction',copyText['video.body'])}
            ${copy('video.note','Overland Traces subscription',copyText['video.note'])}
            <a class="product-link" href="${traces}">Visit Overland Traces ↗</a>
            <a href="https://overlandtraces.com/samples#explore">${copy('video.action','Overland Traces link',copyText['video.action'],'span')}</a>
          </div>
          ${traceVideo()}
        </article>
      </section>
    </main>
    ${footer ? `<footer>
      <a href="${nflOrigin}/">Near Future Laboratory</a>
      <a href="${koFi}">${copy('tip','Ko-fi link',tipLabel,'span')}</a>
      <a href="https://github.com/bleeckerj/nfl-fit-file-preview/issues">Report an issue ↗</a>
      ${link('top','Back to top ↑')}
    </footer>` : ''}`
}
