import test from 'node:test';
import assert from 'node:assert/strict';
import { build } from 'esbuild';
const result = await build({ entryPoints: ['WebMap/render-clock.ts'], bundle: true, format: 'esm', write: false });
const { installRenderClock } = await import(`data:text/javascript;base64,${Buffer.from(result.outputFiles[0].text).toString('base64')}`);

function host() {
  let next = 0;
  const frames = new Map();
  const timers = new Map();
  return { frames, timers, performance: { now: () => 123 },
    requestAnimationFrame: callback => { frames.set(++next, callback); return next; },
    cancelAnimationFrame: id => frames.delete(id),
    setTimeout: callback => { timers.set(++next, callback); return next; },
    clearTimeout: id => timers.delete(id),
  };
}
test('a paused native display clock still renders a requested frame', () => {
  const clock = host();
  const restore = installRenderClock(clock);
  const times = [];
  clock.requestAnimationFrame(time => times.push(time));
  [...clock.timers.values()][0]();
  assert.deepEqual(times, [123]);
  assert.equal(clock.frames.size + clock.timers.size, 0);
  restore();
});
test('a native frame cancels its fallback and runs the callback once', () => {
  const clock = host();
  installRenderClock(clock);
  const times = [];
  clock.requestAnimationFrame(time => times.push(time));
  const staleTimer = [...clock.timers.values()][0];
  [...clock.frames.values()][0](42);
  staleTimer();
  assert.deepEqual(times, [42]);
  assert.equal(clock.frames.size + clock.timers.size, 0);
});
test('canceling a frame or disposing the view leaves no pending callbacks', () => {
  const clock = host();
  const restore = installRenderClock(clock);
  const id = clock.requestAnimationFrame(() => assert.fail('Canceled frame ran'));
  clock.cancelAnimationFrame(id);
  clock.requestAnimationFrame(() => assert.fail('Disposed frame ran'));
  restore();
  assert.equal(clock.frames.size + clock.timers.size, 0);
});
