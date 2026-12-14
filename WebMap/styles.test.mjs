import test from 'node:test';
import assert from 'node:assert/strict';
import { build } from 'esbuild';
import { validateStyleMin } from '@maplibre/maplibre-gl-style-spec';
const result = await build({ entryPoints: ['WebMap/style.ts'], bundle: true, format: 'esm', write: false });
const { mapStyle } = await import(`data:text/javascript;base64,${Buffer.from(result.outputFiles[0].text).toString('base64')}`);
for (const id of ['blackbird', 'satellite']) test(`${id} validates and retains provider attribution sources`, () => {
  const style = mapStyle(id, true);
  assert.deepEqual(validateStyleMin(style).map(e => e.message), []);
  assert.equal(style.sources.satellite.tileSize, 256);
  assert.match(style.sources.satellite.url, /^https:\/\/api.mapbox.com\/v4\/mapbox.satellite.json/);
  assert.equal(style.sources['satellite-labels'].url, 'https://tiles.openfreemap.org/planet');
  assert.equal(style.sources['route-terrain'].encoding, 'terrarium');
  assert.match(style.sources['route-terrain'].attribution, /Mapterhorn/);
  assert.equal(style.terrain.exaggeration, id === 'blackbird' ? 1 : 1.15);
  const raster = style.layers.find(l => l.id === 'satellite');
  assert.equal(raster.paint['raster-saturation'], id === 'blackbird' ? -1 : undefined);
  assert.equal(raster.paint['raster-contrast'], id === 'blackbird' ? 0.15 : undefined);
  if (id === 'blackbird') {
    assert.ok(style.layers.findIndex(l => l.type === 'fill-extrusion') < style.layers.findIndex(l => l.type === 'symbol'));
    assert.equal(style.layers.filter(l => l.type === 'symbol').length, 3);
  }
});
test('satellite styles require availability and never carry credentials', () => {
  for (const id of ['blackbird', 'satellite']) {
    assert.deepEqual(mapStyle(id, false).sources, {});
    assert.doesNotMatch(JSON.stringify(mapStyle(id, true)), /access_token|pk\./);
  }
});

test('Relief uses open providers without a Mapbox token', () => {
  const style = mapStyle('relief', false);
  assert.deepEqual(validateStyleMin(style).map(e => e.message), []);
  assert.equal(style.sources['satellite-labels'].url, 'https://tiles.openfreemap.org/planet');
  assert.equal(style.sources['route-terrain'].url, 'https://tiles.mapterhorn.com/tilejson.json');
  assert.equal(style.terrain.source, 'route-terrain');
  assert.equal(style.terrain.exaggeration, 1);
  assert.ok(style.layers.some(layer => layer.type === 'hillshade'));
  assert.ok(style.layers.some(layer => layer.type === 'symbol'));
  assert.equal(style.sources.satellite, undefined);
});

test('Relief height changes the terrain scale independently of the imagery styles', () => {
  for (const height of [1, 1.7, 3]) {
    const relief = mapStyle('relief', false, height);
    assert.deepEqual(validateStyleMin(relief).map(e => e.message), []);
    assert.equal(relief.terrain.exaggeration, height);
    assert.equal(mapStyle('blackbird', true, height).terrain.exaggeration, 1);
    assert.equal(mapStyle('satellite', true, height).terrain.exaggeration, 1.15);
  }
});
