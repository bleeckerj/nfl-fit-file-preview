import test from 'node:test';
import assert from 'node:assert/strict';
import { build } from 'esbuild';

const built = await build({ entryPoints: ['WebMap/terrain-data.ts'], bundle: true, format: 'esm', write: false });
const { paddedTerrainBounds, terrainTilePlan, terrainPoint, terrainMeterScale, terrariumHeight,
  triangleHeight, loadTerrainGrid } = await import(`data:text/javascript;base64,${Buffer.from(built.outputFiles[0].text).toString('base64')}`);

test('terrain extents wrap at the date line and keep the request budget bounded', () => {
  const bounds = paddedTerrainBounds([[179.8, 28], [180.1, 28.1]]);
  assert.ok(bounds.east - bounds.west < 0.01);
  const { zoom, tiles } = terrainTilePlan(bounds);
  assert.ok(tiles.length > 0 && tiles.length <= 16);
  assert.ok(tiles.every(({ x, y }) => x >= 0 && x < 2 ** zoom && y >= 0 && y < 2 ** zoom));
  const grid = { bounds };
  assert.ok(Math.abs(terrainPoint(grid, -179.95, 28)[0] - terrainPoint(grid, 180.05, 28)[0]) < 1e-12);
  const longRoute = terrainTilePlan(paddedTerrainBounds([[-125, 24], [-65, 49]]));
  assert.ok(longRoute.zoom <= zoom && longRoute.tiles.length <= 16);
  assert.ok(terrainMeterScale(bounds) > 1000);
});

test('draping samples the same triangle faces as the rendered mesh', () => {
  const grid = { bounds: { west: 0, east: 1, north: 0, south: 1 }, columns: 2, rows: 2,
    heights: new Float32Array([0, 10, 20, 80]) };
  assert.equal(triangleHeight(grid, 0.25, 0.25), 7.5);
  assert.equal(triangleHeight(grid, 0.75, 0.75), 47.5);
  assert.equal(triangleHeight(grid, 1, 1), 80);
  assert.equal(terrariumHeight(128, 15, 128), 15.5);
});

test('missing detailed tiles fall back to a coarser grid and cancellation exits early', async () => {
  const bounds = paddedTerrainBounds([[-71.32, 44.25], [-71.30, 44.27]]);
  const requested = new Set();
  const initialZoom = terrainTilePlan(bounds).zoom;
  const pixels = new Uint8ClampedArray(512 * 512 * 4);
  for (let i = 0; i < pixels.length; i += 4) { pixels[i] = 128; pixels[i + 1] = 80; pixels[i + 3] = 255; }
  const controller = new AbortController();
  const grid = await loadTerrainGrid(bounds, async (address, signal) => {
    signal.throwIfAborted();
    const zoom = Number(new URL(address).pathname.split('/')[1]);
    requested.add(zoom);
    if (zoom === initialZoom) throw Object.assign(new Error('Missing tile'), { status: 404 });
    return pixels;
  }, controller.signal);
  assert.deepEqual([...requested], [initialZoom, initialZoom - 1]);
  assert.equal(grid.minimum, 80);
  assert.equal(grid.maximum, 80);
  assert.ok(grid.rows <= 320 && grid.columns <= 320 && Math.max(grid.rows, grid.columns) === 320);
  controller.abort();
  await assert.rejects(loadTerrainGrid(bounds, () => assert.fail('aborted requests should not fetch tiles'), controller.signal),
    { name: 'AbortError' });
});
