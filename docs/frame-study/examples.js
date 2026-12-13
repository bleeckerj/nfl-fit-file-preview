import { CatmullRomCurve3, Vector3 } from 'three';
import { sampleGrid } from '../../WebMap/terrain-data.ts';

// Test geography in local meters. Route, profile and relief use the same surface.
const meter = 1 / 40075017;
const fract = n => n - Math.floor(n);
const hash = (x, y) => fract(Math.sin(x * 127.1 + y * 311.7) * 43758.5453);
const mix = (a, b, t) => a + (b - a) * t * t * (3 - 2 * t);
function noise(x, y) {
  const i = Math.floor(x), j = Math.floor(y);
  return mix(mix(hash(i, j), hash(i + 1, j), x - i),
    mix(hash(i, j + 1), hash(i + 1, j + 1), x - i), y - j);
}

function altitude(x, y) {
  let u = x / 3400 + 7.2, v = y / 3400 + 4.5;
  u += 0.68 * noise(u * 1.8, v * 1.8);
  v += 0.65 * noise(u * 1.8, v * 1.8);
  let z = 0;
  for (let k = 0; k < 7; k++) {
    z += Math.abs(noise(u, v) - 0.5) * 800 * 0.40 ** k;
    [u, v] = [1.7 * u + 1.15 * v, 1.7 * v - 1.15 * u];
  }
  return 180 + z + 340 * Math.cos(x / 2700 - y / 5800) + 0.015 * x + 250;
}

const controls = [
  [-4.5, 2], [-4.1, 1.6], [-4.25, 1.1], [-3.6, 0.6], [-3.3, 0.9], [-2.8, 0.55],
  [-2.75, -0.25], [-3.2, -0.7], [-3, -1.2], [-2, -1.4], [-1.85, -2.1],
  [-0.9, -2.75], [-0.35, -2.52], [0, -2.8], [1.3, -2.46], [1.6, -1.8], [1.2, -1.5],
  [1.85, -1], [2.5, -1.3], [3.45, -1.1], [3.3, -0.35], [4.2, 0.2],
  [3.96, 0.9], [3.4, 1.3], [2.8, 1.18], [2.3, 1.9], [1.1, 2.1], [0.7, 1.6],
  [0.85, 0.5], [0, 0.42], [-0.8, 1.12], [-1.35, 1.15], [-2, 2.05], [-2.72, 1.96],
  [-3.12, 2.42], [-3.8, 2.8], [-4.65, 2.5], [-4.5, 2],
];

export function example(tall) {
  const curve = new CatmullRomCurve3(controls.map(([x, y]) =>
    new Vector3(...(tall ? [y * 840, -x * 1100, 0] : [x * 1000, y * 1000, 0]))));
  curve.arcLengthDivisions = 1200;
  let distance = 0, ascent = 0, descent = 0, previous, anchor;
  const points = curve.getSpacedPoints(640).map(({ x, y }, i) => {
    const jitter = Math.min(i, 640 - i, 1) * 140;
    x += (noise(i / 6, 3) - 0.5) * jitter;
    y += (noise(i / 5, 5) - 0.5) * jitter;
    const z = altitude(x, y);
    if (previous) distance += Math.hypot(x - previous.x, y - previous.y);
    if (!previous || Math.abs(z - anchor) >= 3) {
      if (previous) {
        ascent += Math.max(0, z - anchor);
        descent += Math.max(0, anchor - z);
      }
      anchor = z;
    }
    previous = { x, y };
    return { x, y, z, distance };
  });
  function span(axis) {
    const values = points.map(p => p[axis]);
    const a = Math.min(...values), b = Math.max(...values);
    return { center: (a + b) / 2, size: (b - a) * 1.24 };
  }
  return { points, distance, ascent, descent, x: span('x'), y: span('y'),
    name: tall ? 'North Ridge' : 'Ridge Loop', elapsed: tall ? '3:21:08' : '2:48:16',
    date: tall ? 'Sep 12, 2025' : 'May 18, 2025' };
}

export function surface(width, depth, cx, cy) {
  return sampleGrid({ west: -width * meter / 2, east: width * meter / 2,
    north: 0.5 - depth * meter / 2, south: 0.5 + depth * meter / 2 },
    (x, y) => altitude(cx + x / meter, cy + (y - 0.5) / meter));
}
