import test from 'node:test';
import assert from 'node:assert/strict';
import { build } from 'esbuild';
import { validateStyleMin } from '@maplibre/maplibre-gl-style-spec';
import { publicToken, readConfiguration } from '../scripts/maplibre-config.mjs';
const result = await build({ entryPoints: ['WebMap/style.ts'], bundle: true, format: 'esm', write: false });
const { mapStyle } = await import(`data:text/javascript;base64,${Buffer.from(result.outputFiles[0].text).toString('base64')}`);
for (const id of ['blackbird', 'satellite']) test(`${id} validates and retains provider attribution sources`, () => {
  const style = mapStyle(id, 'pk.test.fixture');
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
test('missing configuration has no provider requests; secret tokens are rejected', () => {
  assert.deepEqual(mapStyle('blackbird', null).sources, {});
  assert.deepEqual(readConfiguration('.build/definitely-missing-map-config.json'), {});
  for (const value of ['sk.secret', '', null, 'pk.token with spaces']) assert.throws(() => publicToken(value));
});

test('Release builds never read local developer credentials', () => {
  assert.deepEqual(readConfiguration('Configuration/MapLibre.local.json', 'Release'), {});
});

test('Relief uses open providers without a Mapbox token', () => {
  const style = mapStyle('relief', null);
  assert.deepEqual(validateStyleMin(style).map(e => e.message), []);
  assert.equal(style.sources['satellite-labels'].url, 'https://tiles.openfreemap.org/planet');
  assert.equal(style.sources['route-terrain'].url, 'https://tiles.mapterhorn.com/tilejson.json');
  assert.equal(style.terrain.source, 'route-terrain');
  assert.ok(style.layers.some(layer => layer.type === 'hillshade'));
  assert.ok(style.layers.some(layer => layer.type === 'symbol'));
  assert.equal(style.sources.satellite, undefined);
});
