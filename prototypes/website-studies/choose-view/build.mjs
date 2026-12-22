// node prototypes/website-studies/choose-view/build.mjs /path/to/recording.mp4
import { prepareMedia } from './media.mjs'
import { mkdir, readFile, writeFile } from 'node:fs/promises'
import { fileURLToPath } from 'node:url'
import { build } from 'esbuild'
import { productMarkup } from '../../../../nfl-backoffice/src/components/fit-preview/product.js'
import { solar } from '../../../../nfl-backoffice/src/components/fit-preview/solar.js'

const dir = fileURLToPath(new URL('.', import.meta.url))
const out = fileURLToPath(new URL('../../../.build/ViewStudy/software/fit-preview/', import.meta.url))
await mkdir(out, {recursive:true})
if (process.argv[2]) await prepareMedia(process.argv[2], out)

const sheets = Array.from({length:5}, (_, i) =>
  `<img src="./tilt-${i+1}.webp" alt="" hidden>`).join('')
const section = (await readFile(dir+'section.html','utf8')).replace('<!-- frames -->', sheets)
const finder = '<section class="story row" id="finder"'
const page = productMarkup(solar)
if (!page.includes(finder)) throw Error('Check FIT Preview story order')
// Server Control accepts standalone pages without embedded players.
const content = page.replace(finder, section + finder)
  .replace(/<iframe class="trace-video"[\s\S]*?<\/iframe>/, '')
await build({
  stdin: { contents: `
    import '../designs/solar.css'
    import '../product.css'
    import './study.css'
    import './study.js'
    import { attachGalleries } from '../gallery.js'
    attachGalleries(document.querySelector('#product'))
  `, resolveDir:dir },
  outfile:out+'study.js', bundle:true, minify:true, target:'es2022'
})
await writeFile(out+'index.html', `<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width,initial-scale=1">
  <title>Choose a view · FIT Preview for Mac</title>
  <link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Caprasimo&display=swap">
  <link rel="stylesheet" href="./study.css">
  <script defer src="./study.js"></script>
</head>
<body data-style="solar">
  <a href="#main" class="skip">Skip to content</a>
  <div id="product">${content}</div>
</body></html>`)
