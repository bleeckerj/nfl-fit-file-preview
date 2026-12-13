import { MathUtils, type PerspectiveCamera, Vector3 } from 'three';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';

const UP = new Vector3(0, 1, 0);
const VIEW_MARGIN = 0.88;

export function terrainControls(camera: PerspectiveCamera, canvas: HTMLCanvasElement) {
  const controls = new OrbitControls(camera, canvas);
  controls.enablePan = true;
  controls.screenSpacePanning = true;
  controls.minPolarAngle = 0.12;
  controls.maxPolarAngle = Math.PI / 2;
  controls.minDistance = 0.12;
  controls.maxDistance = 12;
  return controls;
}

export function terrainOverview(width: number, depth: number, floor: number, peak: number, fov: number, aspect: number) {
  const direction = new Vector3(width * 1.8 < depth ? 1 : 0.55, 0.66, width * 1.8 < depth ? 0.55 : 1).normalize();
  const right = new Vector3().crossVectors(UP, direction).normalize();
  const up = new Vector3().crossVectors(direction, right);
  const target = new Vector3(0, (peak + floor) / 2, 0);
  const vertical = Math.tan(MathUtils.degToRad(fov / 2)) * VIEW_MARGIN;
  const horizontal = vertical * aspect;
  let distance = 0;
  const corner = new Vector3();
  for (const x of [-width / 2, width / 2]) {
    for (const y of [floor, peak]) {
      for (const z of [-depth / 2, depth / 2]) {
        corner.set(x, y, z).sub(target);
        distance = Math.max(distance, corner.dot(direction) + Math.max(
          Math.abs(corner.dot(right)) / horizontal, Math.abs(corner.dot(up)) / vertical,
        ));
      }
    }
  }
  return { position: direction.multiplyScalar(distance).add(target), target, distance };
}
