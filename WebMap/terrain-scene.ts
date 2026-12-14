import * as THREE from 'three';
import type { OrbitControls } from 'three/addons/controls/OrbitControls.js';
import { Line2 } from 'three/addons/lines/Line2.js';
import { LineGeometry } from 'three/addons/lines/LineGeometry.js';
import { LineMaterial } from 'three/addons/lines/LineMaterial.js';
import { terrainMeterScale, terrainPoint, triangleHeight, type TerrainGrid } from './terrain-data';
import { terrainControls, terrainOverview } from './terrain-camera';
import { createTerrainGround, TERRAIN_BASE, type TerrainSurface } from './terrain-ground';
import type { TraceStroke } from './route';
import type { TerrainPlace } from './terrain-places';
import { TerrainLabels } from './terrain-labels';

export class TerrainScene {
  private readonly renderer: THREE.WebGLRenderer;
  private readonly labels: TerrainLabels;
  private readonly scene = new THREE.Scene();
  private readonly model: THREE.Group;
  private readonly ground: THREE.ShaderMaterial;
  private readonly camera = new THREE.PerspectiveCamera(36, 1, 0.001, 100);
  private readonly controls: OrbitControls;
  private readonly cursor: THREE.Mesh;
  private readonly routeMaterial = new LineMaterial({ depthWrite: false });
  private readonly routeOutline = new LineMaterial({ color: 0x111820, depthWrite: false });
  private readonly observer: ResizeObserver;
  private readonly sceneSize: number;
  private readonly meters: number;
  private readonly width: number;
  private readonly depth: number;
  private imagery?: THREE.CanvasTexture;
  private surface: TerrainSurface = 'relief';
  private overview = true;
  private cursorPoint: number[] | null = null;
  private frame = 0;

  constructor(private readonly host: HTMLElement, private readonly grid: TerrainGrid, routes: number[][][],
    private height: number, stroke: TraceStroke) {
    const { bounds } = grid;
    this.sceneSize = Math.max(bounds.east - bounds.west, bounds.south - bounds.north);
    this.meters = terrainMeterScale(bounds);
    this.width = (bounds.east - bounds.west) / this.sceneSize;
    this.depth = (bounds.south - bounds.north) / this.sceneSize;
    this.renderer = new THREE.WebGLRenderer({ antialias: true, alpha: true });
    this.renderer.setPixelRatio(Math.min(2, devicePixelRatio));
    this.renderer.setClearColor(0x000000, 0);
    host.append(this.renderer.domElement);
    this.labels = new TerrainLabels(host);
    this.renderer.domElement.setAttribute('aria-label',
      'Terrain model. Drag to rotate, Shift-drag or right-drag to pan, and scroll or pinch to zoom.');
    this.controls = terrainControls(this.camera, this.renderer.domElement);
    this.controls.addEventListener('change', this.scheduleDraw);
    this.controls.addEventListener('start', () => { this.overview = false; });
    const ground = createTerrainGround(grid, this.width, this.depth, this.meters);
    this.model = ground.model;
    this.ground = ground.material;
    this.model.scale.y = height;
    this.scene.add(this.model);
    this.addRoutes(routes);
    this.setTrace(stroke);
    this.cursor = new THREE.Mesh(new THREE.SphereGeometry(0.011, 12, 8),
      new THREE.MeshBasicMaterial({ color: 0xff7630 }));
    this.cursor.visible = false;
    this.scene.add(this.cursor);
    this.observer = new ResizeObserver(() => this.resize());
    this.observer.observe(host);
    this.resize();
  }

  private point(x: number, y: number, meters: number) {
    const { bounds, minimum } = this.grid;
    return new THREE.Vector3((x - (bounds.west + bounds.east) / 2) / this.sceneSize,
      (meters - minimum) / this.meters, (y - (bounds.north + bounds.south) / 2) / this.sceneSize);
  }

  get hasImagery() { return this.imagery !== undefined; }

  setPlaces(places: TerrainPlace[]) {
    this.labels.setPlaces(places, (x, y) => this.point(x, y, triangleHeight(this.grid, x, y)));
    this.scheduleDraw();
  }

  setSurface(surface: TerrainSurface, canvas?: HTMLCanvasElement) {
    if (canvas) {
      this.imagery?.dispose();
      this.imagery = new THREE.CanvasTexture(canvas);
      this.imagery.colorSpace = THREE.SRGBColorSpace;
      this.imagery.anisotropy = Math.min(8, this.renderer.capabilities.getMaxAnisotropy());
      this.ground.uniforms.imagery.value = this.imagery;
    }
    this.surface = surface;
    this.ground.uniforms.surfaceMode.value = surface === 'relief' ? 0 : surface === 'blackbird' ? 1 : 2;
    this.scheduleDraw();
  }

  setTrace(stroke: TraceStroke) {
    this.routeMaterial.color.set(stroke.color);
    this.routeMaterial.linewidth = stroke.width;
    this.routeOutline.linewidth = stroke.outline;
    this.scheduleDraw();
  }

  private addRoutes(routes: number[][][]) {
    const stride = Math.max(1, Math.ceil(routes.reduce((total, route) => total + route.length, 0) / 24_000));
    const { bounds, columns, rows } = this.grid;
    const cellX = (bounds.east - bounds.west) / (columns - 1);
    const cellY = (bounds.south - bounds.north) / (rows - 1);
    for (const route of routes) {
      if (route.length < 2) continue;
      const points: number[] = [];
      const append = (x: number, y: number) => {
        const point = this.point(x, y, triangleHeight(this.grid, x, y));
        points.push(point.x, point.y + 0.0009, point.z);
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
      this.labels.addRoute(geometry.attributes.instanceStart);
      const outline = new Line2(geometry, this.routeOutline);
      const line = new Line2(geometry, this.routeMaterial);
      outline.renderOrder = 1;
      line.renderOrder = 2;
      this.model.add(outline, line);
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
    if (this.overview) this.resetView();
    this.setCursor(this.cursorPoint);
  }

  zoom(delta: number) {
    this.overview = false;
    this.camera.position.sub(this.controls.target).multiplyScalar(Math.exp(-delta)).add(this.controls.target);
    this.controls.update();
  }

  resetView() {
    this.overview = true;
    const elevation = (this.grid.maximum - this.grid.minimum) / this.meters * this.height;
    const { position, target, distance } = terrainOverview(this.width, this.depth, TERRAIN_BASE * this.height,
      elevation, this.camera.fov, this.camera.aspect);
    this.controls.maxDistance = Math.max(12, distance * 2);
    this.controls.target.copy(target);
    this.camera.position.copy(position);
    this.controls.update();
    this.scheduleDraw();
  }

  draw() {
    this.renderer.render(this.scene, this.camera);
    const size = this.renderer.getSize(new THREE.Vector2());
    this.labels.draw(this.camera, this.model.matrixWorld, this.surface === 'relief', size.x, size.y,
      this.cursor.visible ? this.cursor.position : undefined);
  }

  rotate(degrees: number) {
    this.overview = false;
    this.camera.position.sub(this.controls.target)
      .applyAxisAngle(this.camera.up, THREE.MathUtils.degToRad(degrees)).add(this.controls.target);
    this.controls.update();
  }

  capture(ctx: CanvasRenderingContext2D) {
    const { width, height } = ctx.canvas;
    const size = this.renderer.getSize(new THREE.Vector2());
    const ratio = this.renderer.getPixelRatio();
    const cursor = this.cursor.visible;
    const line = this.routeMaterial.linewidth, outline = this.routeOutline.linewidth;
    try {
      this.cursor.visible = false;
      this.renderer.setPixelRatio(1);
      this.renderer.setSize(width, height, false);
      this.routeMaterial.linewidth = line * width / size.x;
      this.routeOutline.linewidth = outline * width / size.x;
      this.renderer.render(this.scene, this.camera);
      ctx.drawImage(this.renderer.domElement, 0, 0);
      this.labels.draw(this.camera, this.model.matrixWorld, this.surface === 'relief', size.x, size.y, undefined, ctx);
    } finally {
      this.cursor.visible = cursor;
      this.renderer.setPixelRatio(ratio);
      this.renderer.setSize(size.x, size.y);
      this.routeMaterial.linewidth = line;
      this.routeOutline.linewidth = outline;
      this.draw();
    }
  }

  diagnostics() {
    const { triangles, calls } = this.renderer.info.render;
    return { triangles, calls, height: this.height, cursorVisible: this.cursor.visible,
      relief: this.grid.maximum - this.grid.minimum, width: this.host.clientWidth, viewportHeight: this.host.clientHeight,
      samples: this.grid.heights.length, surface: this.surface, visibleNames: this.labels.count };
  }

  private resize() {
    const width = Math.max(1, this.host.clientWidth), height = Math.max(1, this.host.clientHeight);
    this.renderer.setSize(width, height);
    this.camera.aspect = width / height;
    this.camera.updateProjectionMatrix();
    if (this.overview) this.resetView();
    else this.scheduleDraw();
  }

  private scheduleDraw = () => {
    if (this.frame) return;
    this.frame = requestAnimationFrame(() => { this.frame = 0; this.draw(); });
  };

  dispose() {
    if (this.frame) cancelAnimationFrame(this.frame);
    this.observer.disconnect();
    this.controls.dispose();
    const materials = new Set<THREE.Material>([this.routeMaterial, this.routeOutline]);
    const geometries = new Set<THREE.BufferGeometry>();
    this.scene.traverse(object => {
      if (object instanceof THREE.Mesh) {
        geometries.add(object.geometry);
        for (const material of [object.material].flat()) materials.add(material);
      }
    });
    geometries.forEach(geometry => geometry.dispose());
    materials.forEach(material => material.dispose());
    this.imagery?.dispose();
    this.labels.dispose();
    this.renderer.dispose();
    this.renderer.domElement.remove();
  }
}
