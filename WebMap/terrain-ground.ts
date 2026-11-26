import * as THREE from 'three';
import type { TerrainGrid } from './terrain-data';
import { contourInterval, shadeTerrain } from './terrain-relief';

export const TERRAIN_BASE = -0.028;
export type TerrainSurface = 'relief' | 'blackbird' | 'satellite';

const vertexShader = `
  attribute float reliefShade;
  varying float vShade;
  varying float vHeight;
  varying vec2 vSurface;
  void main() {
    vShade = reliefShade;
    vHeight = position.y;
    vSurface = uv;
    gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
  }
`;

const fragmentShader = `
  uniform sampler2D imagery;
  uniform int surfaceMode;
  uniform float minimum;
  uniform float range;
  uniform float meters;
  uniform float interval;
  uniform vec3 valley;
  uniform vec3 upland;
  uniform vec3 summit;
  varying float vShade;
  varying float vHeight;
  varying vec2 vSurface;

  float contour(float level) {
    float width = max(fwidth(level), 0.00001);
    float distanceFromLine = abs(fract(level + 0.5) - 0.5);
    return (1.0 - smoothstep(width * 0.18, width * 0.72, distanceFromLine))
      * (1.0 - smoothstep(0.35, 0.8, width));
  }

  void main() {
    vec3 color;
    if (surfaceMode > 0) {
      color = texture2D(imagery, vSurface).rgb;
      if (surfaceMode == 1) color = vec3(dot(color, vec3(0.2126, 0.7152, 0.0722)));
      color = min(vec3(1.0), color * 1.25 + vec3(0.016));
    } else {
      float elevation = vHeight * meters;
      float fraction = clamp(elevation / range, 0.0, 1.0);
      color = mix(mix(valley, upland, smoothstep(0.0, 0.63, fraction)), summit, smoothstep(0.6, 1.0, fraction));
      if (interval > 0.0) {
        float level = (minimum + elevation) / interval;
        color *= 1.0 - max(0.22 * contour(level), 0.37 * contour(level / 5.0));
      }
    }
    gl_FragColor = vec4(color * vShade, 1.0);
    #include <colorspace_fragment>
  }
`;

export function createTerrainGround(grid: TerrainGrid, width: number, depth: number, meters: number) {
  const { columns, rows, heights, minimum, maximum } = grid;
  const positions = new Float32Array(heights.length * 3);
  const uv = new Float32Array(heights.length * 2);
  const indices = new Uint32Array((rows - 1) * (columns - 1) * 6);
  let face = 0;
  for (let row = 0; row < rows; row++) {
    const v = row / (rows - 1);
    for (let column = 0; column < columns; column++) {
      const u = column / (columns - 1);
      const index = row * columns + column;
      positions.set([(u - 0.5) * width, (heights[index] - minimum) / meters, (v - 0.5) * depth], index * 3);
      uv.set([u, 1 - v], index * 2);
      if (row < rows - 1 && column < columns - 1) {
        const bottom = index + columns;
        indices.set([index, bottom, index + 1, index + 1, bottom, bottom + 1], face);
        face += 6;
      }
    }
  }
  const geometry = new THREE.BufferGeometry();
  geometry.setAttribute('position', new THREE.BufferAttribute(positions, 3));
  geometry.setAttribute('uv', new THREE.BufferAttribute(uv, 2));
  geometry.setAttribute('reliefShade', new THREE.BufferAttribute(shadeTerrain(grid), 1));
  geometry.setIndex(new THREE.BufferAttribute(indices, 1));
  const material = new THREE.ShaderMaterial({
    vertexShader, fragmentShader,
    uniforms: {
      imagery: { value: null },
      surfaceMode: { value: 0 },
      minimum: { value: minimum },
      range: { value: Math.max(1, maximum - minimum) },
      meters: { value: meters },
      interval: { value: contourInterval(maximum - minimum) },
      valley: { value: new THREE.Color(0x788c83) },
      upland: { value: new THREE.Color(0xa8bbb3) },
      summit: { value: new THREE.Color(0xd8dfe4) },
    },
  });
  const model = new THREE.Group();
  model.add(new THREE.Mesh(geometry, material), terrainWalls(positions, columns, rows));
  return { model, material };
}

function terrainWalls(positions: Float32Array, columns: number, rows: number) {
  const edge: number[] = [];
  for (let column = 0; column < columns; column++) edge.push(column);
  for (let row = 1; row < rows; row++) edge.push(row * columns + columns - 1);
  for (let column = columns - 2; column >= 0; column--) edge.push((rows - 1) * columns + column);
  for (let row = rows - 2; row > 0; row--) edge.push(row * columns);
  const vertices: number[] = [];
  const colors: number[] = [];
  const wallColor = new THREE.Color(0x43505a);
  for (let index = 0; index < edge.length; index++) {
    const a = edge[index] * 3, b = edge[(index + 1) % edge.length] * 3;
    const [ax, ay, az] = positions.subarray(a, a + 3), [bx, by, bz] = positions.subarray(b, b + 3);
    const light = bx > ax || bz < az ? 0.9 : bx < ax ? 0.49 : 0.66;
    const top = [wallColor.r * light, wallColor.g * light, wallColor.b * light];
    const bottom = top.map(channel => channel * 0.58);
    vertices.push(ax, ay, az, bx, by, bz, ax, TERRAIN_BASE, az,
      bx, by, bz, bx, TERRAIN_BASE, bz, ax, TERRAIN_BASE, az);
    colors.push(...top, ...top, ...bottom, ...top, ...bottom, ...bottom);
  }
  const walls = new THREE.BufferGeometry();
  walls.setAttribute('position', new THREE.Float32BufferAttribute(vertices, 3));
  walls.setAttribute('color', new THREE.Float32BufferAttribute(colors, 3));
  return new THREE.Mesh(walls, new THREE.MeshBasicMaterial({ vertexColors: true }));
}
