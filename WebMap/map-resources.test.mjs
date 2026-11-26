import test from 'node:test';
import assert from 'node:assert/strict';
import { build } from 'esbuild';
const built = await build({ entryPoints: ['WebMap/map-resources.ts'], bundle: true, format: 'esm', write: false });
const { installMapResources } = await import(`data:text/javascript;base64,${Buffer.from(built.outputFiles[0].text).toString('base64')}`);

function fixture() {
  const messages = [];
  let handler;
  const target = { webkit: { messageHandlers: { mapResource: { postMessage: value => messages.push(value) } } } };
  const resources = installMapResources({ addProtocol: (name, callback) => { assert.equal(name, 'fit-resource'); handler = callback; } }, target);
  return { target, messages, resources, request: (url, type = 'arrayBuffer', controller = new AbortController()) =>
    handler({ url: resources.address(url), type }, controller) };
}

test('map resource bridge preserves metadata URLs and decodes JSON', async () => {
  const f = fixture();
  const address = 'https://api.mapbox.com/v4/mapbox.satellite.json?access_token=pk.fixture&secure';
  const result = f.request(address, 'json');
  assert.equal(f.messages[0].url, address);
  f.target.mapResources.receive(f.messages[0].id, Buffer.from('{"tiles":["https://a.tiles.mapbox.com/tile"]}').toString('base64'), 200, 0);
  assert.deepEqual(await result, { data: { tiles: ['https://a.tiles.mapbox.com/tile'] } });
});

test('raster, terrain, vector, and font responses retain their exact bytes', async () => {
  const f = fixture();
  const result = f.request('https://tiles.mapterhorn.com/0/0/0.webp');
  f.target.mapResources.receive(f.messages[0].id, Buffer.from([0, 1, 127, 128, 255]).toString('base64'), 200, 0);
  assert.deepEqual([...new Uint8Array((await result).data)], [0, 1, 127, 128, 255]);
});

test('aborting a superseded map cancels the native request and ignores late replies', async () => {
  const f = fixture();
  const controller = new AbortController();
  const result = f.request('https://tiles.mapterhorn.com/tilejson.json', 'json', controller);
  controller.abort();
  await assert.rejects(result, { name: 'AbortError' });
  assert.deepEqual(f.messages[1], { id: f.messages[0].id, cancel: true });
  f.target.mapResources.receive(f.messages[0].id, null, 200, 0);
});

test('provider and transport failures expose a status without request URLs or tokens', async () => {
  const f = fixture();
  const result = f.request('https://api.mapbox.com/v4/mapbox.satellite.json?access_token=pk.fixture', 'json');
  f.target.mapResources.receive(f.messages[0].id, null, 403, -1011);
  await assert.rejects(result, error => error.status === 403 && !/pk\.|access_token/.test(error.message));
});

test('standalone WebKit tests and ordinary browsers keep direct resource loading', () => {
  const resources = installMapResources({ addProtocol: () => assert.fail('No native handler exists') }, {});
  assert.equal(resources.address('https://tiles.openfreemap.org/planet'), 'https://tiles.openfreemap.org/planet');
});

test('the terrain scene can read exact bytes and cancel without MapLibre', async () => {
  const f = fixture();
  const controller = new AbortController();
  const address = 'https://tiles.mapterhorn.com/0/0/0.webp';
  const result = f.resources.loadBytes(address, controller.signal);
  assert.equal(f.messages[0].url, address);
  f.target.mapResources.receive(f.messages[0].id, Buffer.from([128, 1, 2]).toString('base64'), 200, 0);
  assert.deepEqual([...new Uint8Array(await result)], [128, 1, 2]);
  const superseded = f.resources.loadBytes(address, controller.signal);
  controller.abort();
  await assert.rejects(superseded, { name: 'AbortError' });
});
