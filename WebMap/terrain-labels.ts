import { Matrix4, Vector3, type Camera, type BufferAttribute, type InterleavedBufferAttribute } from 'three';
import type { TerrainPlace } from './terrain-places';

type Anchor = { place: TerrainPlace; point: Vector3 };
type Box = { left: number; top: number; right: number; bottom: number };
type Positions = BufferAttribute | InterleavedBufferAttribute;

// Bin the draped line vertices once per frame, instead of scanning the ride for every label.
function routeCoverage(routes: Positions[], camera: Camera, model: Matrix4, width: number, height: number) {
  const cell = 5, columns = Math.ceil(width / cell);
  const bins = new Uint8Array(columns * Math.ceil(height / cell));
  const matrix = new Matrix4().multiplyMatrices(camera.projectionMatrix, camera.matrixWorldInverse).multiply(model);
  const point = new Vector3();
  for (const route of routes) {
    for (let i = 0; i < route.count; i++) {
      point.fromBufferAttribute(route, i).applyMatrix4(matrix);
      if (Math.abs(point.z) > 1) continue;
      const x = (1 + point.x) * width / 2, y = (1 - point.y) * height / 2;
      if (x >= 0 && x < width && y >= 0 && y < height) bins[Math.floor(y / cell) * columns + Math.floor(x / cell)] = 1;
    }
  }
  return (left: number, right: number, y: number) => {
    let cost = 0;
    for (let row = Math.floor((y - 9) / cell); row <= Math.floor((y + 9) / cell); row++) {
      for (let col = Math.floor(left / cell); col < Math.ceil(right / cell); col++) cost += bins[row * columns + col];
    }
    return cost;
  };
}

export function layoutNames(anchors: Anchor[], camera: Camera, model: Matrix4, width: number, height: number,
  measure: (text: string, font: string) => number, cursor?: Vector3, routes: Positions[] = []) {
  if (!anchors.length) return [];
  const coverage = routeCoverage(routes, camera, model, width, height);
  const occupied: Box[] = [];
  const names = new Set<string>();
  const labels = [];
  const projected = new Vector3();
  if (cursor) {
    projected.copy(cursor).project(camera);
    const x = (1 + projected.x) * width / 2, y = (1 - projected.y) * height / 2;
    occupied.push({ left: x - 12, right: x + 12, top: y - 12, bottom: y + 12 });
  }
  const limit = Math.max(5, Math.min(32, Math.round(width * height / 18000)));
  for (const { place: { name, priority }, point } of anchors) {
    if (names.has(name)) continue;
    projected.copy(point).applyMatrix4(model).project(camera);
    if (Math.max(Math.abs(projected.x), Math.abs(projected.y), Math.abs(projected.z)) > 1) continue;
    const x = (1 + projected.x) * width / 2, y = (1 - projected.y) * height / 2;
    const font = priority <= 1 ? 'bold 14px system-ui' : '600 12px system-ui';
    const half = measure(name, font) / 2 + 5;
    if (2 * half > width) continue;
    const above = Math.max(half, Math.min(width - half, x));
    let best;
    for (const [center, baseline] of [[above, y - 14], [above, y + 14], [x + half + 3, y], [x - half - 3, y]]) {
      if (center < half || center > width - half) continue;
      const left = Math.min(x - 4, center - half), right = Math.max(x + 4, center + half);
      const top = Math.min(y - 4, baseline - 10), bottom = Math.max(y + 4, baseline + 10);
      if (top < 0 || bottom > height - 20 || occupied.some(box =>
        left < box.right && right > box.left && top < box.bottom && bottom > box.top)) continue;
      const cost = coverage(center - half, center + half, baseline);
      if (!best || cost < best.cost) best = { center, baseline, cost, box: { left, right, top, bottom } };
      if (!cost) break;
    }
    if (!best) continue;
    occupied.push(best.box);
    names.add(name);
    labels.push({ name, font, x, y, center: best.center, baseline: best.baseline });
    if (labels.length === limit) break;
  }
  return labels;
}

export class TerrainLabels {
  private readonly canvas = document.createElement('canvas');
  private readonly context = this.canvas.getContext('2d');
  private anchors: Anchor[] = [];
  private readonly routes: Positions[] = [];
  count = 0;

  constructor(host: HTMLElement) {
    this.canvas.className = 'terrain-labels';
    host.append(this.canvas);
  }

  addRoute(positions: Positions) { this.routes.push(positions); }

  setPlaces(places: TerrainPlace[], point: (x: number, y: number) => Vector3) {
    this.anchors = places.map(place => ({ place, point: point(place.x, place.y) }));
  }

  draw(camera: Camera, model: Matrix4, relief: boolean, width: number, height: number,
    cursor?: Vector3, output?: CanvasRenderingContext2D) {
    const ctx = output ?? this.context;
    if (!ctx) return;
    if (!output) {
      const ratio = Math.min(2, devicePixelRatio);
      const w = Math.round(width * ratio), h = Math.round(height * ratio);
      if (this.canvas.width !== w) this.canvas.width = w;
      if (this.canvas.height !== h) this.canvas.height = h;
      ctx.clearRect(0, 0, w, h);
    }
    ctx.save();
    ctx.scale(ctx.canvas.width / width, ctx.canvas.height / height);
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.lineJoin = 'round';
    ctx.lineWidth = 3;
    ctx.fillStyle = relief ? '#102833' : '#ffffff';
    ctx.strokeStyle = relief ? '#f6fdff' : '#142026';
    const labels = layoutNames(this.anchors, camera, model, width, height, (text, font) => {
      ctx.font = font;
      return ctx.measureText(text).width;
    }, cursor, this.routes);
    for (const { name, font, x, y, center, baseline } of labels) {
      ctx.beginPath();
      ctx.arc(x, y, 2, 0, 2 * Math.PI);
      ctx.stroke();
      ctx.fill();
      ctx.font = font;
      ctx.strokeText(name, center, baseline);
      ctx.fillText(name, center, baseline);
    }
    ctx.restore();
    if (!output) this.count = labels.length;
  }

  dispose() { this.canvas.remove(); }
}
