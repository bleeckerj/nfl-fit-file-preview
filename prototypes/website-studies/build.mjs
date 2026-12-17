import { currentArchive } from './package.mjs'
import { download } from './release.js'
import { build } from 'esbuild'
import { mkdir, readFile, readdir, writeFile } from 'node:fs/promises'
import { fileURLToPath } from 'node:url'

// From the repository root, run node prototypes/website-studies/build.mjs.
// Serve .build/FITWebsite only on the private test network.
const archive = await currentArchive()
const source = new URL('./', import.meta.url)
const target = new URL('../../.build/FITWebsite/', source)
await mkdir(target, { recursive: true })
const allowed = new Set(['index.html','site.css','review.js',download.slice(2)])
for (const file of await readdir(target,{withFileTypes:true})) {
  if (!file.isFile() || !allowed.has(file.name)) throw Error('Unexpected preview file: '+file.name)
}
await build({
  entryPoints: ['review.js','site.css'],
  absWorkingDir: fileURLToPath(source),
  outdir: fileURLToPath(target),
  bundle: true, minify: true, format: 'iife', target: 'es2022'
})
await writeFile(new URL(download, target), archive)
const html = await readFile(new URL('index.html',source),'utf8')
await writeFile(new URL('index.html',target), html.replace('type="module"', 'defer'))
