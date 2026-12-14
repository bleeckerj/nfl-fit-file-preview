import test from 'node:test';
import assert from 'node:assert/strict';
import { build } from 'esbuild';

const result = await build({ entryPoints: ['WebMap/map-camera.ts'], bundle: true, format: 'esm', write: false });
const { installRouteCamera } = await import(`data:text/javascript;base64,${Buffer.from(result.outputFiles[0].text).toString('base64')}`);

function fixture(t) {
  const canvas = new EventTarget();
  globalThis.window = new EventTarget();
  const toggle = { enable() {}, disable() {} };
  const state = { pitch: 30, bearing: 15, pan: true };
  const camera = installRouteCamera({
    getCanvas: () => canvas, on() {}, off() {},
    stop() { return this; }, setCenter(point) { state.center = point; },
    getPitch: () => state.pitch, setPitch(value) { state.pitch = value; },
    getBearing: () => state.bearing, setBearing(value) { state.bearing = value; },
    dragPan: { enable() { state.pan = true; }, disable() { state.pan = false; } },
    keyboard: toggle, doubleClickZoom: toggle, boxZoom: toggle, scrollZoom: toggle, touchZoomRotate: toggle,
  }, value => { state.slider = value; });
  t.after(() => { camera.dispose(); delete globalThis.window; });
  return {
    state, camera,
    down(keys = {}) {
      const event = Object.assign(new Event('mousedown', { cancelable: true }),
        { button: 0, clientX: 100, clientY: 100, ...keys });
      canvas.dispatchEvent(event);
      return event.defaultPrevented;
    },
    move(clientX, clientY) {
      window.dispatchEvent(Object.assign(new Event('mousemove'), { clientX, clientY }));
    },
    up() { window.dispatchEvent(new Event('mouseup')); },
  };
}

for (const orbit of [false, true]) {
  test(`Command-drag tilts without rotating with Orbit Point ${orbit ? 'on' : 'off'}`, t => {
    const { state, camera, down, move, up } = fixture(t);
    if (orbit) camera.orbit([-118, 34]);
    assert.equal(down({ metaKey: true }), true);
    assert.equal(state.pan, false);
    move(160, 60);
    assert.equal(state.pitch, 40);
    assert.equal(state.slider, 40);
    assert.equal(state.bearing, 15);
    move(200, -100);
    assert.equal(state.pitch, 60);
    move(200, 200);
    assert.equal(state.pitch, 0);
    assert.equal(state.slider, 0);
    up();
    assert.equal(state.pan, !orbit);
    assert.deepEqual(state.center, orbit ? [-118, 34] : undefined);
    assert.equal(down(), orbit);
    move(140, 80);
    assert.equal(state.bearing, orbit ? 5 : 15);
    assert.equal(state.pitch, orbit ? 5 : 0);
    up();
  });
}

test('Shift-drag still tilts and losing focus restores panning', t => {
  const { state, down, move } = fixture(t);
  assert.equal(down({ shiftKey: true }), true);
  move(100, 140);
  window.dispatchEvent(new Event('blur'));
  move(100, 60);
  assert.equal(state.pitch, 20);
  assert.equal(state.pan, true);
});
