import { Scene, WebGLRenderer, OrthographicCamera, PerspectiveCamera, Vector3 } from 'three';
import { Line2 } from 'three/addons/lines/Line2.js';
import { LineGeometry } from 'three/addons/lines/LineGeometry.js';
import { LineMaterial } from 'three/addons/lines/LineMaterial.js';
import { createTerrainGround, TERRAIN_BASE } from '../../WebMap/terrain-ground.ts';
import { triangleHeight } from '../../WebMap/terrain-data.ts';
import { terrainOverview } from '../../WebMap/terrain-camera.ts';
import { surface } from './examples.js';

const renderer = new WebGLRenderer({ antialias: true });
renderer.setClearColor(0x090b0e);

export function landscape(ride, terrain) {
  const scene = new Scene();
  const { x, y } = ride;
  const extent = Math.max(x.size, y.size);
  const w = terrain ? x.size : extent * 4, d = terrain ? y.size : extent * 4;
  const scale = Math.max(w, d);
  const grid = surface(w, d, x.center, y.center);
  const { model } = createTerrainGround(grid, w / scale, d / scale, scale);
  scene.add(model);
  model.scale.y = terrain ? 1.5 : 1;
  const vertices = ride.points.flatMap(p => {
    const a = (p.x - x.center) / scale, b = (p.y - y.center) / scale;
    const h = triangleHeight(grid, a * scale / 40075017, 0.5 + b * scale / 40075017);
    return [a, (h - grid.minimum) / scale + 0.001, b];
  });
  const geometry = new LineGeometry().setPositions(vertices);
  const strokes = [0x0b1b22, 0x53e0ff].map((color, i) => {
    const line = new Line2(geometry, new LineMaterial({ color, depthWrite: false, depthTest: terrain }));
    line.renderOrder = i + 1;
    model.add(line);
    return line;
  });

  function cameraFor(aspect, turn) {
    if (!terrain) {
      const height = Math.max(x.size / aspect, y.size) / scale;
      const cam = new OrthographicCamera(-height * aspect / 2, height * aspect / 2, height / 2, -height / 2, 0.01, 10);
      cam.up.set(0, 0, -1);
      cam.position.y = 2;
      cam.lookAt(0, 0, 0);
      return cam;
    }
    const high = (grid.maximum - grid.minimum) / scale * model.scale.y;
    const low = TERRAIN_BASE * model.scale.y;
    const { position, target } = terrainOverview(w / scale, d / scale, low, high, 36, aspect);
    const cam = new PerspectiveCamera(36, aspect, 0.001, 100);
    const dir = position.sub(target).normalize().applyAxisAngle(new Vector3(0, 1, 0), turn);
    cam.position.copy(target).add(dir);
    cam.lookAt(target);
    // Repeat the overview's corner fit after turning around the model.
    let distance = 0;
    const tangent = Math.tan(Math.PI / 10) * 0.88;
    const inverse = cam.quaternion.clone().invert();
    for (const i of [-0.5, 0.5]) for (const j of [-0.5, 0.5]) for (const k of [low, high]) {
      const p = new Vector3(i * w / scale, k, j * d / scale).sub(target).applyQuaternion(inverse);
      distance = Math.max(distance, p.z + Math.max(Math.abs(p.x) / aspect, Math.abs(p.y)) / tangent);
    }
    cam.position.copy(target).addScaledVector(dir, distance);
    return cam;
  }

  return {
    draw(ctx, width, height, turn) {
      const camera = cameraFor(width / height, turn);
      const weight = Math.min(width, height) / 175;
      strokes[0].material.linewidth = Math.max(2, weight * 1.95);
      strokes[1].material.linewidth = Math.max(1.1, weight);
      renderer.setSize(width, height, false);
      renderer.render(scene, camera);
      ctx.drawImage(renderer.domElement, 0, 0);
    },
    dispose() {
      model.traverse(part => {
        part.geometry?.dispose();
        part.material?.dispose();
      });
    },
  };
}
