// Run from the repository root after npm ci.
// npm install --prefix .build/SiteChecks --ignore-scripts html-validate@9 jsdom@26
// node prototypes/website-studies/checks/site.mjs
import '../build.mjs'
import { readFile, writeFile } from 'node:fs/promises'
import assert from 'node:assert/strict'
import { createRequire } from 'node:module'
import { file, download, title, version } from '../release.js'
import { verifyChecksum } from '../package.mjs'
import { ids } from '../editions.js'
import { solar } from '../solar.js'
import { productMarkup } from '../product.js'
import { sections } from '../content.js'
import { photos } from '../media.js'
import { createDraft } from '../drafts.js'

const base = new URL('../../../.build/',import.meta.url)
const local = createRequire(new URL('SiteChecks/package.json',base))
const { HtmlValidate } = local('html-validate')
const { JSDOM } = local('jsdom')
const validate = new HtmlValidate({extends:['html-validate:standard']})
async function check(name, html) {
  const report = await validate.validateString(html)
  if (!report.valid) {
    for (const problem of report.results.flatMap(r=>r.messages).slice(0,8)) {
      console.error(name,problem.line,problem.ruleId,problem.message)
    }
    process.exitCode = 1
  } else console.log(name, 'valid HTML')
}
const read = name => readFile(new URL(name,base),'utf8')
const html = await read('FITWebsite/index.html')
const script = await read('FITWebsite/review.js')
await check('Source', await readFile(new URL('../index.html',import.meta.url),'utf8'))
await check('Preview',html)
assert.throws(()=>verifyChecksum(Buffer.from('bad download'),''),/checksum/)
const prose = new Set()
const served = await readFile(new URL('FITWebsite/' + download,base))
verifyChecksum(served,await readFile(new URL('../../../releases/' + version + '/SHA256SUMS.txt',import.meta.url),'utf8'))
function mount(url) {
  const dom = new JSDOM(html,{url,runScripts:'outside-only'})
  const win = dom.window
  win.HTMLElement.prototype.scrollIntoView = win.scrollTo = () => {}
  win.ResizeObserver = class { observe() {} }
  win.eval(script)
  return dom
}

function checkDownloads(doc, local = false) {
  const blocks = [...doc.querySelectorAll('#main > section:not(.products)')]
  const expected = blocks.filter((section, index) => index % 2 === 0 || section.id === 'origin')
  assert.equal(expected.length, 5)
  for (const selector of ['.tour', '.tip']) {
    assert.deepEqual([...doc.querySelectorAll(selector)].map(a => a.closest('section').id),
      expected.map(section => section.id))
  }
  for (const section of expected) {
    const a = section.querySelector('.download-pair > .tour')
    assert(a, 'Missing download in ' + section.id)
    if (local) {
      assert.equal(a.getAttribute('href'), download)
      assert.equal(a.download, file)
    } else {
      assert.equal(a.href, 'https://github.com/bleeckerj/nfl-fit-file-preview/releases/download/v'+version+'/'+file)
    }
  }
  assert.equal(doc.querySelectorAll('[download]').length, local ? expected.length : 0)
  const tips = doc.querySelectorAll('.download-pair > .tip, footer a[href*="ko-fi.com"]')
  assert.equal(tips.length, expected.length + 1)
  for (const tip of tips) {
    assert.equal(tip.href,'https://ko-fi.com/nearfuturelaboratory')
    assert.match(tip.textContent,/Leave a tip on Ko-fi/)
  }
}

const publicPage = JSDOM.fragment(productMarkup(solar))
checkDownloads(publicPage)
const features = ['map', 'finder', 'chart', 'export', 'browse']
const links = [...publicPage.querySelectorAll('.directory a')]
assert.equal(links.length, features.length)
assert.equal(publicPage.querySelectorAll('.story').length, features.length)
assert.equal(publicPage.querySelector('#terrain, a[href="#terrain"]'), null)
features.forEach((id, index) => {
  const number = String(index + 1).padStart(2, '0')
  assert.equal(links[index].getAttribute('href'), '#' + id)
  assert.equal(links[index].querySelector('b').textContent, number)
  assert.equal(publicPage.querySelector('#' + id + ' .folio b').textContent, number)
})
const guide = publicPage.querySelector('#map .mapbox-guide')
assert.match(publicPage.querySelector('#map').textContent, /free personal key from Mapbox/)
assert.equal(guide.querySelectorAll('ol li').length, 3)
assert.equal(guide.querySelector('a').href, 'https://console.mapbox.com/account/access-tokens/')
assert.match(guide.textContent, /pk\.[\s\S]+Test Connection[\s\S]+Save/)
assert(guide.querySelector('a[href="https://www.mapbox.com/pricing/"]'))
assert(publicPage.querySelector('#browse img').src.includes(photos.browse.id))
assert.match(photos.browse.alt, /thin cyan lines/i)
assert.doesNotMatch(publicPage.textContent, /Julian Bleecker/i)
assert.doesNotMatch(publicPage.querySelector('#setup').textContent, /Developer ID|Apple notarized/i)
const story = publicPage.querySelectorAll('#origin p')
assert.equal(story.length, 2)
assert.match(story[0].textContent, /^When I was working on OMATA,/)
assert.match(story[1].textContent, /^So I created FIT Preview,/)
for (const key of ['elevation', 'power', 'heart']) {
  assert.match(photos[key].caption, /^WildernessRoute\.gpx /)
  assert.match(photos[key].alt, /WildernessRoute\.gpx/)
}
const steps = publicPage.querySelectorAll('#setup ol > li')
assert.equal(steps.length, 3)
for (const step of steps) assert.ok(step.textContent.trim())
for (const a of publicPage.querySelectorAll('a[href^="#"]')) assert(publicPage.getElementById(a.hash.slice(1)))
assert.equal(publicPage.querySelectorAll('dialog,button img,a img,[data-field],[download]').length,0)

for (const id of ids) {
  const hosted = mount('https://preview.example.org/#'+id)
  checkDownloads(hosted.window.document)
  await check(id+' remote', hosted.serialize())
  hosted.window.close()
  const dom = mount('http://localhost/#'+id)
  const win = dom.window
  const doc = win.document
  const get = selector => doc.querySelector(selector)
  const all = selector => [...doc.querySelectorAll(selector)]
  assert.equal(doc.body.dataset.style,id)
  checkDownloads(doc, true)
  assert.equal(all('h1').length,1)
  assert(get('.panel-title').textContent.includes(title))
  assert.equal(all('[data-place]').length,Object.keys(sections).length)
  assert.equal(all('[data-field]').length,new Set(all('[data-field]').map(el=>el.dataset.field)).size)
  for (const a of all('#product a[href^="#"]')) {
    const [design,section] = a.hash.slice(1).split('/')
    assert.equal(design,id)
    assert(doc.getElementById(section),'Missing '+a.hash)
  }
  await check(id, dom.serialize())
  for (const node of all('#product [data-field], #product img')) prose.add(node.alt || node.textContent)
  for (const button of all('[data-view]')) {
    button.click()
    const figure = button.closest('figure')
    const key = button.dataset.view
    assert.equal(button.getAttribute('aria-pressed'),'true')
    assert(figure.querySelector('.screen img').src.includes(photos[key].id))
    assert.equal(figure.querySelector('[data-caption]:not([hidden])').dataset.caption,key)
  }

  assert.equal(all('dialog, button img, a img, [aria-haspopup="dialog"]').length,0)
  for (const [id,url] of [['fargo','https://fargofile.com/'],['video','https://overlandtraces.com/']]) {
    for (const link of ['h3 a','.product-link']) assert.equal(get('#'+id+' '+link).href,url)
  }
  assert(get('#video a[href="https://overlandtraces.com/samples#explore"]'))
  const clip = get('#video .trace-video iframe')
  const player = new URL(clip.src)
  assert.equal(player.origin + player.pathname, 'https://player.mux.com/isbSsT7IPWTnCmWFn201y8GLEDoroxJ00Hf01LbPZFNLRE')
  for (const setting of ['autoplay', 'muted', 'loop']) assert.equal(player.searchParams.get(setting), 'true')
  assert(clip.getAttribute('allow').split(/;\s*/).includes('autoplay'))
  const poster = get('#video .trace-video img')
  assert.equal(poster.src, player.searchParams.get('poster'))
  assert.equal(poster.width/poster.height, 4/5)
  assert.equal(clip.width/clip.height,4/5)
  assert(clip.title.includes('Pacific to the Left'))
  get('#edit').click()
  function choose(key) {
    get('#field').value = key
    get('#field').onchange()
  }
  choose('chart.power')
  assert(!get('[data-caption="power"]').hidden)
  choose('cover.title')
  const headline = get('h1').textContent
  const text = '<strong>My title</strong>'
  get('#wording').value = text
  get('#wording').oninput()
  assert.equal(get('h1').textContent,text)
  assert(!get('h1 strong'))
  get('#restore').click()
  assert.equal(get('h1').textContent,headline)
  get('#done').click()
  assert(get('#editor').hidden)
  get('#edit').click()
  doc.dispatchEvent(new win.KeyboardEvent('keydown',{key:'Escape'}))
  assert(get('#editor').hidden)
  win.close()
}
// Exercise the draft fallback when the browser blocks access to storage.
Object.defineProperty(globalThis, 'localStorage', {value:undefined, configurable:true})
const draft = createDraft(new Set(['title']))
draft.update('all','title','Shared')
draft.update('six','title','Specific')
const saved = draft.serialize()
draft.update('all','title','New')
draft.replace(saved)()
assert.equal(draft.read('solar','title'),'Shared')
assert.equal(draft.read('six','title'),'Specific')
assert.throws(()=>draft.replace(saved.replace('all:title','all:bad')))
assert.equal(draft.serialize(),saved)
await writeFile(new URL('SiteChecks/text.txt',base),[...prose].join('\n\n'))
console.log('Passed section links, inline screenshots, product links, editor and JSON checks.')
