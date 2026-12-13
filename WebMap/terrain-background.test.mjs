import test from 'node:test';
import assert from 'node:assert/strict';
import { build } from 'esbuild';

const result = await build({
  stdin: {
    resolveDir: process.cwd(),
    contents: `export * from './WebMap/terrain-sky.ts';
      export * from './WebMap/terrain-background.ts';
      export * from './WebMap/render-clock.ts';`,
  },
  bundle: true, format: 'esm', write: false,
});
const { drawClouds, drawStars, TerrainBackdrop, installRenderClock } =
  await import(`data:text/javascript;base64,${Buffer.from(result.outputFiles[0].text).toString('base64')}`);

function paint(draw, width, height, seconds) {
  const pixels = new Uint32Array(width * height);
  draw({
    canvas: { width, height },
    fillRect(x, y, w, h) {
      assert.ok([x, y, w, h].every(Number.isInteger));
      const color = Number.parseInt(this.fillStyle.slice(1), 16);
      const left = Math.max(x, 0), right = Math.min(width, x + w);
      if (left >= right) return;
      for (let row = Math.max(0, y); row < Math.min(y + h, height); row++) {
        pixels.fill(color, row * width + left, row * width + right);
      }
    },
  }, seconds);
  return pixels;
}

test('clouds scroll left at eight pixels per second and wrap cleanly at the edges', () => {
  for (const width of [900, 360]) {
    const start = paint(drawClouds, width, 400, 0);
    const next = paint(drawClouds, width, 400, 10);
    assert.ok(start.includes(0xffffff));
    assert.ok(start.includes(0x5c94fc));
    for (let i = 0; i < next.length; i++) {
      assert.equal(next[i], start[i + (i % width < width - 80 ? 80 : 80 - width)]);
    }
    assert.deepEqual(paint(drawClouds, width, 400, width / 8), start);
  }
});

test('stars twinkle in place, with a stable field across resizing', () => {
  const start = paint(drawStars, 600, 320, 0);
  const next = paint(drawStars, 600, 320, 1);
  const wide = paint(drawStars, 900, 320, 0);
  let steady = 0, changed = 0;
  start.forEach((color, i) => {
    assert.equal(wide[Math.floor(i / 600) * 900 + i % 600], color);
    if (color !== next[i]) changed++;
    else if (color !== 0x060d29) steady++;
  });
  assert.ok(changed > 0 && changed < steady);
});

test('hidden WebKit frames advance, but Void, inactive previews, Reduce Motion and disposal stop work', t => {
  const timers = new Map(), frames = new Map();
  let id = 0, paints = 0;
  const motion = Object.assign(new EventTarget(), { matches: false });
  const canvas = {
    clientWidth: 600, clientHeight: 300,
    getContext: () => ({ canvas, fillRect() { paints++; } }),
  };
  const host = {
    window: globalThis,
    matchMedia: () => motion,
    ResizeObserver: class { observe() {} disconnect() {} },
    requestAnimationFrame: f => { frames.set(++id, f); return id; },
    cancelAnimationFrame: key => frames.delete(key),
    setTimeout: f => { timers.set(++id, f); return id; },
    clearTimeout: key => timers.delete(key),
  };
  const previous = Object.getOwnPropertyDescriptors(globalThis);
  Object.assign(globalThis, host);
  const restore = installRenderClock(globalThis);
  t.after(() => {
    restore();
    for (const key of Object.keys(host)) {
      if (previous[key]) Object.defineProperty(globalThis, key, previous[key]);
      else delete globalThis[key];
    }
  });
  function tick() {
    const [key, run] = timers.entries().next().value;
    timers.delete(key);
    run();
  }

  const sky = new TerrainBackdrop(canvas, 'clouds', true);
  const initial = paints;
  tick();
  assert.equal(frames.size, 1);
  tick(); // Fallback for a suspended WebKit frame
  assert.ok(paints > initial);
  assert.equal(frames.size, 0);
  const beforeVoid = paints;
  sky.setBackground('void');
  assert.equal(canvas.hidden, false);
  assert.equal(paints, beforeVoid + 1);
  assert.equal(timers.size + frames.size, 0);
  sky.setBackground('stars');
  assert.equal(canvas.hidden, false);
  sky.setActive(false);
  assert.equal(timers.size + frames.size, 0);
  sky.setActive(true);
  tick();
  motion.matches = true;
  motion.dispatchEvent(new Event('change'));
  sky.setBackground('clouds');
  assert.equal(canvas.hidden, false);
  assert.equal(timers.size + frames.size, 0);
  motion.matches = false;
  motion.dispatchEvent(new Event('change'));
  assert.equal(timers.size, 1);
  tick();
  sky.dispose();
  motion.dispatchEvent(new Event('change'));
  assert.equal(timers.size + frames.size, 0);
  assert.equal(canvas.hidden, true);
});
