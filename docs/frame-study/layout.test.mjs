import test from 'node:test';
import assert from 'node:assert/strict';
import { frames, layout } from './layout.js';

const keys = ['name', 'date', 'distance', 'elapsed', 'ascent', 'descent', 'graph'];
for (const [ratio, [width, height]] of Object.entries(frames)) {
  test(ratio + ' preserves view or output for every combination of fields', () => {
    const [x, y] = ratio.split(':').map(Number);
    for (let mask = 0; mask < 128; mask++) {
      const fields = Object.fromEntries(keys.map((key, i) => [key, Boolean(mask & (1 << i))]));
      const image = layout(ratio, fields, false);
      const view = layout(ratio, fields, true);
      assert.equal(width * y, height * x);
      assert.equal(image.height, height);
      assert.equal(view.viewHeight, height);
      assert.equal(image.height - image.viewHeight, view.height - view.viewHeight);
      assert.equal(image.viewHeight < height, mask !== 0);
      assert.ok(image.viewHeight >= height * 0.69);
      assert.deepEqual(view.stats, keys.slice(2, 6).filter(key => fields[key]));
      assert.equal(view.graph, fields.graph);
      assert.equal(view.title, fields.name || fields.date);
      assert.equal(view.beside, ratio === '16:9' && fields.graph && view.stats.length > 0);
    }
  });
}
