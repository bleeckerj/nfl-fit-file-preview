import * as THREE from 'three';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';
import { Line2 } from 'three/addons/lines/Line2.js';
import { LineGeometry } from 'three/addons/lines/LineGeometry.js';
import { LineMaterial } from 'three/addons/lines/LineMaterial.js';
import { terrainMeterScale, terrainPoint, triangleHeight, type TerrainGrid } from './terrain-data';

const VIEW_DIRECTION = new THREE.Vector3(0.86, 0.82, 1).normalize();

export class TerrainScene {
  private readonly renderer: THREE.WebGLRenderer;
  private readonly scene = new THREE.Scene();
  private readonly model = new THREE.Group();
  private readonly camera = new THREE.PerspectiveCamera(34, 1, 0.001, 100);
  private readonly controls: OrbitControls;
  private readonly cursor: THREE.Mesh;
  private readonly observer: ResizeObserver;
  private readonly sceneSize: number;
  private readonly meters: number;
  private cursorPoint: number[] | null = null;
  private frame = 0;
  private height = 1;

  constructor(private readonly host: HTMLElement, private readonly grid: TerrainGrid, routes: number[][][]) {
    const { bounds } = grid;
    this.sceneSize = Math.max(bounds.east - bounds.west, bounds.south - bounds.north);
    this.meters = terrainMeterScale(bounds);
    this.renderer = new THREE.WebGLRenderer({ antialias: true, alpha: false });
    this.renderer.setPixelRatio(Math.min(2, devicePixelRatio));
    this.renderer.setClearColor(0x101824);
    host.append(this.renderer.domElement);
    this.renderer.domElement.setAttribute('aria-label', 'Terrain model. Drag to rotate and scroll to zoom.');
    this.controls = new OrbitControls(this.camera, this.renderer.domElement);
    this.controls.enablePan = false;
    this.controls.minPolarAngle = 0.12;
    this.controls.maxPolarAngle = Math.PI / 2;
    this.controls.minDistance = 0.12;
    this.controls.maxDistance = 12;
    this.controls.addEventListener('change', this.scheduleDraw);
    this.scene.add(new THREE.HemisphereLight(0xe7f8ff, 0x29313f, 1.35));
    const sun = new THREE.DirectionalLight(0xfcfcff, 2);
    sun.position.set(-2, 3, -1);
    this.scene.add(sun, this.model);
    this.addGround();
    this.addRoutes(routes);
    this.cursor = new THREE.Mesh(new THREE.SphereGeometry(0.011, 12, 8),
      new THREE.MeshBasicMaterial({ color: 0xff7630 }));
    this.cursor.visible = false;
    this.scene.add(this.cursor);
    this.observer = new ResizeObserver(() => this.resize());
    this.observer.observe(host);
    this.resize();
    this.resetView();
  }

  private point(x: number, y: number, meters: number) {
    const { bounds, minimum } = this.grid;
    return new THREE.Vector3((x - (bounds.west + bounds.east) / 2) / this.sceneSize,
      (meters - minimum) / this.meters, (y - (bounds.north + bounds.south) / 2) / this.sceneSize);
  }

  private addGround() {
    const { bounds, columns, rows, heights } = this.grid;
    const positions: number[] = [], indices: number[] = [];
    for (let row = 0; row < rows; row++) {
      for (let column = 0; column < columns; column++) {
        const index = row * columns + column;
        const point = this.point(bounds.west + (bounds.east - bounds.west) * column / (columns - 1),
          bounds.north + (bounds.south - bounds.north) * row / (rows - 1), heights[index]);
        positions.push(point.x, point.y, point.z);
        if (row < rows - 1 && column < columns - 1) {
          const bottom = index + columns;
          indices.push(index, bottom, index + 1, index + 1, bottom, bottom + 1);
        }
      }
    }
    const ground = new THREE.BufferGeometry();
    ground.setAttribute('position', new THREE.Float32BufferAttribute(positions, 3));
    ground.setIndex(indices);
    ground.computeVertexNormals();
    this.model.add(new THREE.Mesh(ground, new THREE.MeshStandardMaterial({ color: 0x738f91, roughness: 0.95 })));

    const edge: number[] = [];
    for (let column = 0; column < columns; column++) edge.push(column);
    for (let row = 1; row < rows; row++) edge.push(row * columns + columns - 1);
    for (let column = columns - 2; column >= 0; column--) edge.push((rows - 1) * columns + column);
    for (let row = rows - 2; row > 0; row--) edge.push(row * columns);
    const walls: number[] = [];
    for (let index = 0; index < edge.length; index++) {
      const a = edge[index] * 3, b = edge[(index + 1) % edge.length] * 3;
      const [ax, ay, az] = positions.slice(a, a + 3), [bx, by, bz] = positions.slice(b, b + 3);
      walls.push(ax, ay, az, ax, -0.055, az, bx, by, bz, bx, by, bz, ax, -0.055, az, bx, -0.055, bz);
    }
    const side = new THREE.BufferGeometry();
    side.setAttribute('position', new THREE.Float32BufferAttribute(walls, 3));
    side.computeVertexNormals();
    this.model.add(new THREE.Mesh(side, new THREE.MeshStandardMaterial({ color: 0x3f5663, side: THREE.DoubleSide })));
  }

  private addRoutes(routes: number[][][]) {
    const material = new LineMaterial({ color: 0x6df4ff, linewidth: 3 });
    const stride = Math.max(1, Math.ceil(routes.reduce((total, route) => total + route.length, 0) / 24_000));
    const { bounds, columns, rows } = this.grid;
    const cellX = (bounds.east - bounds.west) / (columns - 1);
    const cellY = (bounds.south - bounds.north) / (rows - 1);
    for (const route of routes) {
      if (route.length < 2) continue;
      const points: number[] = [];
      const append = (x: number, y: number) => {
        const point = this.point(x, y, triangleHeight(this.grid, x, y));
        points.push(point.x, point.y + 0.002, point.z);
      };
      let previous = terrainPoint(this.grid, route[0][0], route[0][1]);
      append(...previous);
      for (let index = stride; ; index += stride) {
        const [longitude, latitude] = route[Math.min(index, route.length - 1)];
        const next = terrainPoint(this.grid, longitude, latitude);
        const dx = next[0] - previous[0], dy = next[1] - previous[1];
        const subdivisions = Math.max(1, Math.ceil(2 * Math.max(Math.abs(dx) / cellX, Math.abs(dy) / cellY)));
        for (let j = 1; j <= subdivisions; j++) append(previous[0] + dx * j / subdivisions, previous[1] + dy * j / subdivisions);
        previous = next;
        if (index >= route.length - 1) break;
      }
      const geometry = new LineGeometry();
      geometry.setPositions(points);
      this.model.add(new Line2(geometry, material));
    }
  }

  setCursor(point: number[] | null) {
    this.cursorPoint = point;
    this.cursor.visible = point !== null;
    if (point) {
      const [x, y] = terrainPoint(this.grid, point[0], point[1]);
      this.cursor.position.copy(this.point(x, y, triangleHeight(this.grid, x, y)));
      this.cursor.position.y = this.cursor.position.y * this.height + 0.012;
    }
    this.scheduleDraw();
  }

  setHeight(height: number) {
    this.height = height;
    this.model.scale.y = height;
    this.setCursor(this.cursorPoint);
  }

  zoom(delta: number) {
    this.camera.position.sub(this.controls.target).multiplyScalar(Math.exp(-delta)).add(this.controls.target);
    this.controls.update();
  }

  resetView() {
    const elevation = (this.grid.maximum - this.grid.minimum) / this.meters * this.height;
    const radius = Math.hypot(Math.SQRT2, elevation + 0.1) / 2;
    const vertical = THREE.MathUtils.degToRad(this.camera.fov / 2);
    const horizontal = Math.atan(Math.tan(vertical) * this.camera.aspect);
    const distance = radius / Math.sin(Math.min(vertical, horizontal)) * 1.08;
    this.controls.maxDistance = Math.max(12, distance * 2);
    this.controls.target.set(0, elevation / 2, 0);
    this.camera.position.copy(VIEW_DIRECTION).multiplyScalar(distance).add(this.controls.target);
    this.controls.update();
    this.scheduleDraw();
  }

  draw() { this.renderer.render(this.scene, this.camera); }

  diagnostics() {
    const { triangles, calls } = this.renderer.info.render;
    return { triangles, calls, height: this.height, cursorVisible: this.cursor.visible,
      relief: this.grid.maximum - this.grid.minimum, width: this.host.clientWidth, viewportHeight: this.host.clientHeight };
  }

  private resize() {
    const width = Math.max(1, this.host.clientWidth), height = Math.max(1, this.host.clientHeight);
    this.renderer.setSize(width, height);
    this.camera.aspect = width / height;
    this.camera.updateProjectionMatrix();
    this.scheduleDraw();
  }

  private scheduleDraw = () => {
    if (this.frame) return;
    this.frame = requestAnimationFrame(() => { this.frame = 0; this.draw(); });
  };

  dispose() {
    if (this.frame) cancelAnimationFrame(this.frame);
    this.observer.disconnect();
    this.controls.dispose();
    const materials = new Set<THREE.Material>();
    this.scene.traverse(object => {
      if (object instanceof THREE.Mesh) {
        object.geometry.dispose();
        for (const material of [object.material].flat()) materials.add(material);
      }
    });
    materials.forEach(material => material.dispose());
    this.renderer.dispose();
    this.renderer.domElement.remove();
  }
}
