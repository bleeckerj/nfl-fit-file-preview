import { build } from 'esbuild';
import { readFile, mkdir, writeFile, readdir, copyFile, rm } from 'node:fs/promises';
import { resolve, join } from 'node:path';
const root = resolve(import.meta.dirname, '..');
const output = process.argv[2] || join(root, '.build/MapLibre');
const worker = await build({ entryPoints: [join(root, 'node_modules/maplibre-gl/dist/maplibre-gl-worker.mjs')],
  bundle: true, format: 'esm', minify: true, write: false, legalComments: 'inline' });
const app = await build({ entryPoints: [join(root, 'WebMap/map.ts')], bundle: true,
  format: 'iife', minify: true, write: false, legalComments: 'inline',
  define: { MAP_WORKER_CODE: JSON.stringify(worker.outputFiles[0].text) } });
const css = await readFile(join(root, 'node_modules/maplibre-gl/dist/maplibre-gl.css'), 'utf8');
const script = app.outputFiles[0].text.replace(/<\/script/gi, '<\\/script');
const logo = await readFile(join(root, 'WebMap/mapbox-logo.svg'), 'utf8');
const html = `<!doctype html><html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; worker-src blob:; img-src data: blob:; connect-src https://api.mapbox.com https://a.tiles.mapbox.com https://b.tiles.mapbox.com https://tiles.openfreemap.org https://tiles.mapterhorn.com">
<style>${css}
html,body,#map,#terrain,#terrain-surface{margin:0;width:100%;height:100%}
html,body,#map{background:#000}
[hidden]{display:none!important} .mapbox-logo{display:block;width:88px;margin:0 0 6px 8px}
.mapbox-logo svg{display:block;width:88px;height:auto}
.maplibregl-ctrl-attrib{max-width:calc(100vw - 110px)}
.maplibregl-ctrl-attrib,.terrain-credit{transform-origin:bottom right;scale:.3}
:is(.maplibregl-ctrl-attrib,.terrain-credit):is(:hover,:focus-within){scale:1}
.route-cursor{width:12px;height:12px;background:#f87516;border:2px solid #fff;border-radius:50%;box-sizing:border-box;pointer-events:none}
#terrain{position:relative;overflow:hidden;background:#090b0e} #terrain canvas{display:block}
#terrain-background{position:absolute;inset:0;width:100%;height:100%;image-rendering:pixelated;pointer-events:none}
#terrain-surface{position:relative;overflow:hidden}
.terrain-labels{position:absolute;inset:0;width:100%;height:100%;pointer-events:none}
.terrain-credit{position:absolute;right:8px;bottom:7px;font:11px system-ui;color:#fff;background:#090b0ecc;padding:2px 5px;border-radius:3px;max-width:calc(100% - 122px);text-align:right}
.terrain-credit a{color:inherit} #terrain-provider-logo{position:absolute;bottom:0;left:0}
#terrain-notice{position:absolute;top:8px;left:8px;color:#e5ebf0;background:#111820;padding:5px 8px;border-radius:4px;font:12px system-ui}
</style>
<title>Recorded route map</title></head><body><div id="map" aria-label="Recorded route map"></div>
<div id="terrain" hidden><canvas id="terrain-background" aria-hidden="true" hidden></canvas>
<div id="terrain-surface"></div><span id="terrain-notice" role="status" hidden></span>
<a id="terrain-provider-logo" class="mapbox-logo" href="https://www.mapbox.com/" aria-label="Mapbox" hidden></a>
<div class="terrain-credit"><span id="terrain-imagery-credit" hidden><a href="https://www.mapbox.com/about/maps/">© Mapbox</a> ·
<a href="https://www.maxar.com/">© Maxar</a> · </span><span id="terrain-names-credit" hidden><a href="https://openfreemap.org/">OpenFreeMap</a> © OpenMapTiles Data from <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a> · </span><a href="https://mapterhorn.com/attribution">© Mapterhorn</a></div></div>
<template id="mapbox-logo">${logo}</template><script>${script}</script></body></html>`;
await mkdir(output, { recursive: true });
// Clean up the former Debug resource in incremental builds.
await rm(join(output, 'MapLibreConfiguration.json'), { force: true });
await writeFile(join(output, 'MapLibre.html'), html);
await copyFile(join(root, 'node_modules/maplibre-gl/LICENSE.txt'), join(output, 'MapLibre-LICENSE.txt'));
const licenses = join(output, 'MapLibreLicenses');
await mkdir(licenses, { recursive: true });
const lock = JSON.parse(await readFile(join(root, 'package-lock.json'), 'utf8'));
for (const path of Object.keys(lock.packages).filter(p => p.startsWith('node_modules/'))) {
  let files;
  try { files = await readdir(join(root, path)); } catch { continue; }
  for (const name of files.filter(n => /^(license|licence|notice|copying)(\.|$)/i.test(n))) {
    try { await copyFile(join(root, path, name), join(licenses, path.replaceAll('/', '_') + '-' + name)); } catch { /* Some packages use a license directory. */ }
  }
}
console.log('Bundled MapLibre 6.10.0, worker, styles and logo.');
