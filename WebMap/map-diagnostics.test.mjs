import test from 'node:test';
import assert from 'node:assert/strict';
import { build } from 'esbuild';
const result = await build({ entryPoints: ['WebMap/map-diagnostics.ts'], bundle: true, format: 'esm', write: false });
const { mapFailure, policyFailure, rasterState, hasImagery } = await import(`data:text/javascript;base64,${Buffer.from(result.outputFiles[0].text).toString('base64')}`);

test('provider diagnostics discard request paths, tokens, and error messages', () => {
  const failure = mapFailure({ sourceId: 'satellite', error: { name: 'AJAXError', status: 403,
    url: 'https://a.tiles.mapbox.com/private/path?access_token=pk.fixture', message: 'pk.fixture' } });
  assert.deepEqual(failure, { source: 'satellite', reason: 'AJAXError', status: 403, host: 'a.tiles.mapbox.com' });
  assert.doesNotMatch(JSON.stringify(failure), /pk\.|private|access_token/);
});
test('policy diagnostics retain the directive and host without the blocked URL', () => {
  assert.deepEqual(policyFailure({ effectiveDirective: 'img-src', blockedURI: 'https://a.tiles.mapbox.com/0/0/0?access_token=pk.fixture' }),
    { source: 'policy', reason: 'csp:img-src', host: 'a.tiles.mapbox.com' });
});
test('custom protocol diagnostics never expose encoded provider addresses', () => {
  const address = 'fit-resource://' + encodeURIComponent('https://api.mapbox.com/private?access_token=pk.fixture');
  const policy = policyFailure({ effectiveDirective: 'connect-src', blockedURI: address });
  const failure = mapFailure({ sourceId: 'satellite', error: { url: address, name: 'Error', status: 0 } });
  assert.equal(policy.host, undefined);
  assert.equal(failure.host, undefined);
  assert.doesNotMatch(JSON.stringify([policy, failure]), /private|pk\.|access_token|https%/);
});
test('loaded metadata or an empty viewport cannot establish visible imagery', () => {
  assert.equal(hasImagery(rasterState()), false);
  const fake = { getCanvas: () => ({ clientWidth: 800, clientHeight: 500 }),
    style: { tileManagers: { satellite: { getRenderableIds: () => ['tile'],
      getTileByID: () => ({ state: 'errored' }) } } } };
  assert.equal(hasImagery(rasterState(fake)), false);
  fake.style.tileManagers.satellite.getTileByID = () => ({ state: 'loaded', texture: {} });
  assert.equal(hasImagery(rasterState(fake)), true);
  fake.getCanvas = () => ({ clientWidth: 0, clientHeight: 0 });
  assert.equal(hasImagery(rasterState(fake)), false);
});
