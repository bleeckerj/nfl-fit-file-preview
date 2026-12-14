import test from 'node:test';
import assert from 'node:assert/strict';
import { build } from 'esbuild';
import { PbfWriter } from 'pbf';
import { Float32BufferAttribute, Matrix4, PerspectiveCamera, Vector3 } from 'three';

const built = await build({
  stdin: { resolveDir: process.cwd(), contents: `
    export { layoutNames } from './WebMap/terrain-labels';
    export { loadTerrainPlaces } from './WebMap/terrain-places';
  ` },
  bundle: true, format: 'esm', write: false,
});
const { layoutNames, loadTerrainPlaces } =
  await import(`data:text/javascript;base64,${Buffer.from(built.outputFiles[0].text).toString('base64')}`);

function pointTile() {
  const writer = new PbfWriter();
  for (const [layer, properties, x] of [
    ['mountain_peak', { name: 'Summit' }, 1024],
    ['place', { class: 'town', name: 'Local', 'name:en': 'Town' }, 2048],
    ['water_name', { name: 'Outside' }, 4000],
  ]) {
    writer.writeMessage(3, (_, data) => {
      data.writeVarintField(15, 2);
      data.writeStringField(1, layer);
      data.writeMessage(2, (_, feature) => {
        feature.writePackedVarint(2, Object.keys(properties).flatMap((_, i) => [i, i]));
        feature.writeVarintField(3, 1);
        feature.writePackedVarint(4, [9, 2 * x, 4096]);
      });
      for (const [key, value] of Object.entries(properties)) {
        data.writeStringField(3, key);
        data.writeMessage(4, (_, property) => property.writeStringField(1, value));
      }
    });
  }
  return writer.finish();
}

const index = new TextEncoder().encode(JSON.stringify({
  tiles: ['https://tiles.openfreemap.org/planet/test/{z}/{x}/{y}.pbf'], maxzoom: 2,
}));
const bounds = { west: 0.9, east: 1.2, north: 0.25, south: 0.5 };

test('place tiles wrap at the date line, skip missing tiles and filter to the model', async () => {
  const requests = [];
  const places = await loadTerrainPlaces(bounds, async url => {
    if (url.endsWith('/planet')) return index;
    requests.push(url.split('/').slice(-3).join('/'));
    if (url.endsWith('/3/1.pbf')) throw Error('missing tile');
    return pointTile();
  }, new AbortController().signal);
  assert.deepEqual(requests, ['2/3/1.pbf', '2/0/1.pbf']);
  assert.deepEqual(places.map(p => [p.name, p.x, p.y]), [['Town', 1.125, 0.375], ['Summit', 1.0625, 0.375]]);
});

test('canceling a previous preview discards delayed tile data', async () => {
  const task = new AbortController();
  await assert.rejects(loadTerrainPlaces(bounds, async url => {
    if (url.endsWith('/planet')) return index;
    task.abort();
    return pointTile();
  }, task.signal), { name: 'AbortError' });
});

test('a route crossing above the town moves the text below its anchor', () => {
  const camera = new PerspectiveCamera(36, 1, 0.001, 100);
  camera.position.set(0, 0, 2);
  camera.updateMatrixWorld();
  const town = { place: { name: 'Town', priority: 1 }, point: new Vector3() };
  const route = new Float32BufferAttribute([0, 0.045, 0], 3);
  const [label] = layoutNames([town], camera, new Matrix4(), 400, 400, () => 40, undefined, [route]);
  assert.equal(label.y, 200);
  assert.ok(label.baseline > label.y);
});

test('labels follow height and rotation while skipping duplicates, collisions and points behind the camera', () => {
  for (const width of [716, 360]) {
    const camera = new PerspectiveCamera(36, width / 411, 0.001, 100);
    camera.position.set(0, 0, 2);
    camera.updateMatrixWorld();
    const anchor = (name, x, y, z = 0) => ({ place: { name, priority: 1 }, point: new Vector3(x, y, z) });
    const anchors = [anchor('Town', 0, 0.1), anchor('Town', 0.3, 0.1), anchor('Crowded', 0, 0.1),
      anchor('Behind', 0, 0, 4), anchor('Peak', -0.3, -0.1)];
    const layout = model => layoutNames(anchors, camera, model, width, 411, name => name.length * 7);
    const first = layout(new Matrix4());
    const changed = layout(new Matrix4().makeRotationY(0.6).scale(new Vector3(1, 2, 1)));
    assert.deepEqual(first.map(x => x.name), ['Town', 'Peak']);
    assert.equal(first[0].x, width / 2);
    assert.ok(changed[0].y < first[0].y);
    assert.ok(Math.abs(changed[1].x - first[1].x) > 1);
  }
});
