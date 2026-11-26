import test from 'node:test';
import assert from 'node:assert/strict';
import { build } from 'esbuild';
import { PerspectiveCamera, Vector3 } from 'three';

const built = await build({
  stdin: {
    resolveDir: process.cwd(),
    contents: `
      export { terrainOverview } from './WebMap/terrain-camera.ts';
      export { shadeTerrain, contourInterval } from './WebMap/terrain-relief.ts';
      export { imageryTilePlan } from './WebMap/terrain-imagery.ts';
    `,
  },
  bundle: true, format: 'esm', write: false,
});
const { terrainOverview, shadeTerrain, contourInterval, imageryTilePlan } =
  await import(`data:text/javascript;base64,${Buffer.from(built.outputFiles[0].text).toString('base64')}`);

test('the opening view fits square, elongated, and steep blocks in wide and narrow previews', () => {
  for (const [width, depth, peak] of [[1, 1, 0.3], [1, 0.12, 0.01], [0.18, 1, 0.11]]) {
    for (const aspect of [0.65, 1, 2.1]) {
      const floor = -0.042;
      const { position, target } = terrainOverview(width, depth, floor, peak, 36, aspect);
      const camera = new PerspectiveCamera(36, aspect, 0.001, 100);
      camera.position.copy(position);
      camera.lookAt(target);
      camera.updateMatrixWorld();
      let coverage = 0;
      for (const x of [-width / 2, width / 2]) {
        for (const y of [floor, peak]) {
          for (const z of [-depth / 2, depth / 2]) {
            const projected = new Vector3(x, y, z).project(camera);
            coverage = Math.max(coverage, Math.abs(projected.x), Math.abs(projected.y));
          }
        }
      }
      assert.ok(coverage >= 0.86 && coverage <= 0.89);
    }
  }
});

test('a high ridge darkens flat ground to its southeast', () => {
  const grid = {
    columns: 6, rows: 6,
    bounds: { west: 0.5, east: 0.500005, north: 0.5, south: 0.500005 },
    heights: new Float32Array(36),
  };
  grid.heights[7] = 200;
  const shaded = shadeTerrain(grid);
  assert.ok(shaded[21] < shaded[18] * 0.65);
  assert.equal(shaded[18], shaded[3]);
  assert.equal(contourInterval(0), 0);
  assert.equal(contourInterval(900), 100);
});

test('satellite imagery wraps tile requests while keeping unwrapped positions for the texture', () => {
  const { zoom, tiles } = imageryTilePlan({ west: 0.997, east: 1.004, north: 0.35, south: 0.36 });
  const count = 2 ** zoom;
  assert.ok(tiles.length <= 16);
  assert.ok(tiles.some(tile => tile.x === count && tile.wrappedX === 0));
  assert.ok(tiles.some(tile => tile.x === count - 1 && tile.wrappedX === count - 1));
});
