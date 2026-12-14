const TILE_SIZE = 512;
const MAX_TILES = 16;
const GRID_SIZE = 320;
const EARTH_CIRCUMFERENCE = 40_075_017;
const LATITUDE_LIMIT = 85.051128;

export type TerrainBounds = { west: number; east: number; north: number; south: number };
export type TerrainGrid = {
  bounds: TerrainBounds;
  columns: number;
  rows: number;
  heights: Float32Array;
  minimum: number;
  maximum: number;
};
type Tile = { x: number; y: number };
type TileLoader = (url: string, signal: AbortSignal) => Promise<Uint8ClampedArray>;

export function project(longitude: number, latitude: number): [number, number] {
  const radians = Math.max(-LATITUDE_LIMIT, Math.min(LATITUDE_LIMIT, latitude)) * Math.PI / 180;
  return [(longitude + 180) / 360, (1 - Math.asinh(Math.tan(radians)) / Math.PI) / 2];
}

export function paddedTerrainBounds(bounds: number[][]): TerrainBounds {
  const [west, south] = project(bounds[0][0], bounds[0][1]);
  const [east, north] = project(bounds[1][0], bounds[1][1]);
  const latitude = (bounds[0][1] + bounds[1][1]) / 2 * Math.PI / 180;
  const minimumSpan = 1000 / (EARTH_CIRCUMFERENCE * Math.max(0.08, Math.cos(latitude)));
  const width = Math.min(1, Math.max(minimumSpan, (east - west) * 1.24));
  const height = Math.min(1, Math.max(minimumSpan, (south - north) * 1.24));
  const x = (west + east) / 2;
  const y = Math.min(1 - height / 2, Math.max(height / 2, (south + north) / 2));
  return { west: x - width / 2, east: x + width / 2, north: y - height / 2, south: y + height / 2 };
}

const wrap = (value: number, size: number) => ((value % size) + size) % size;

function tilesInBounds(bounds: TerrainBounds, zoom: number, limit: number): Tile[] | undefined {
  const count = 2 ** zoom;
  const pixels = count * TILE_SIZE;
  const x0 = Math.floor((bounds.west * pixels - 0.5) / TILE_SIZE);
  const x1 = Math.floor(Math.ceil(bounds.east * pixels - 0.5) / TILE_SIZE);
  const y0 = Math.max(0, Math.floor((bounds.north * pixels - 0.5) / TILE_SIZE));
  const y1 = Math.min(count - 1, Math.floor(Math.ceil(bounds.south * pixels - 0.5) / TILE_SIZE));
  if (Math.min(count, x1 - x0 + 1) * (y1 - y0 + 1) > limit) return undefined;
  const tiles: Tile[] = [];
  for (let y = y0; y <= y1; y++) {
    for (let x = x0; x <= Math.min(x1, x0 + count - 1); x++) tiles.push({ x: wrap(x, count), y });
  }
  return tiles;
}

export function terrainTilePlan(bounds: TerrainBounds, maxZoom = 15) {
  const span = Math.max(bounds.east - bounds.west, bounds.south - bounds.north);
  const preferred = Math.min(maxZoom, Math.max(0, Math.ceil(Math.log2(2 * GRID_SIZE / (TILE_SIZE * span)))));
  for (let zoom = preferred; zoom >= 0; zoom--) {
    const tiles = tilesInBounds(bounds, zoom, MAX_TILES);
    if (tiles) return { zoom, tiles };
  }
  throw new Error('Terrain extent unavailable.');
}

export function surfaceTilePlan(bounds: TerrainBounds, maxZoom: number) {
  const span = Math.max(bounds.east - bounds.west, bounds.south - bounds.north);
  const preferred = Math.min(maxZoom, Math.max(0, Math.floor(Math.log2(4 / span))));
  for (let zoom = preferred; zoom >= 0; zoom--) {
    const count = 2 ** zoom;
    const west = Math.floor(bounds.west * count);
    const east = Math.ceil(bounds.east * count);
    const north = Math.max(0, Math.floor(bounds.north * count));
    const south = Math.min(count, Math.ceil(bounds.south * count));
    if ((east - west) * (south - north) > MAX_TILES) continue;
    const tiles = [];
    for (let y = north; y < south; y++) {
      for (let x = west; x < east; x++) tiles.push({ x, y, wrappedX: ((x % count) + count) % count });
    }
    return { zoom, tiles };
  }
  throw new Error('Surface extent unavailable.');
}

export function terrariumHeight(r: number, g: number, b: number) {
  return r * 256 + g + b / 256 - 32768;
}

export async function loadTerrainGrid(bounds: TerrainBounds, load: TileLoader, signal: AbortSignal): Promise<TerrainGrid> {
  for (let maxZoom = 15; maxZoom >= 0;) {
    signal.throwIfAborted();
    const { zoom, tiles } = terrainTilePlan(bounds, maxZoom);
    const request = new AbortController();
    const cancel = () => request.abort();
    signal.addEventListener('abort', cancel, { once: true });
    try {
      const rasters = new Map(await Promise.all(tiles.map(async ({ x, y }) => {
        const pixels = await load(`https://tiles.mapterhorn.com/${zoom}/${x}/${y}.webp`, request.signal);
        if (pixels.length !== TILE_SIZE * TILE_SIZE * 4) throw new Error('Invalid terrain tile.');
        return [`${x}/${y}`, pixels] as const;
      })));
      signal.throwIfAborted();
      const count = 2 ** zoom;
      const size = count * TILE_SIZE;
      const pixel = (x: number, y: number) => {
        x = wrap(x, size);
        y = Math.min(size - 1, Math.max(0, y));
        const tile = rasters.get(`${Math.floor(x / TILE_SIZE)}/${Math.floor(y / TILE_SIZE)}`);
        if (!tile) throw new Error('Missing terrain coverage.');
        const offset = 4 * ((y % TILE_SIZE) * TILE_SIZE + x % TILE_SIZE);
        return terrariumHeight(tile[offset], tile[offset + 1], tile[offset + 2]);
      };
      return sampleGrid(bounds, (x, y) => {
        const px = x * size - 0.5, py = y * size - 0.5;
        const i = Math.floor(px), j = Math.floor(py), u = px - i, v = py - j;
        return (pixel(i, j) * (1 - u) + pixel(i + 1, j) * u) * (1 - v)
          + (pixel(i, j + 1) * (1 - u) + pixel(i + 1, j + 1) * u) * v;
      });
    } catch (error) {
      if ((error as { status?: number }).status !== 404 || zoom === 0) throw error;
      maxZoom = zoom - 1;
    } finally {
      signal.removeEventListener('abort', cancel);
      request.abort();
    }
  }
  throw new Error('Terrain is unavailable.');
}

export function sampleGrid(bounds: TerrainBounds, sample: (x: number, y: number) => number): TerrainGrid {
  const width = bounds.east - bounds.west, height = bounds.south - bounds.north;
  const step = Math.max(width, height) / (GRID_SIZE - 1);
  const columns = Math.max(2, Math.min(GRID_SIZE, Math.ceil(width / step) + 1));
  const rows = Math.max(2, Math.min(GRID_SIZE, Math.ceil(height / step) + 1));
  const heights = new Float32Array(columns * rows);
  let minimum = Infinity, maximum = -Infinity;
  for (let row = 0; row < rows; row++) {
    for (let column = 0; column < columns; column++) {
      const value = sample(bounds.west + width * column / (columns - 1), bounds.north + height * row / (rows - 1));
      minimum = Math.min(minimum, value); maximum = Math.max(maximum, value);
      heights[row * columns + column] = value;
    }
  }
  return { bounds, columns, rows, heights, minimum, maximum };
}

export function triangleHeight(grid: TerrainGrid, x: number, y: number) {
  const { bounds, columns, rows, heights } = grid;
  const cx = Math.min(columns - 1, Math.max(0, (x - bounds.west) / (bounds.east - bounds.west) * (columns - 1)));
  const cy = Math.min(rows - 1, Math.max(0, (y - bounds.north) / (bounds.south - bounds.north) * (rows - 1)));
  const column = Math.min(columns - 2, Math.floor(cx)), row = Math.min(rows - 2, Math.floor(cy));
  const u = cx - column, v = cy - row;
  const i = row * columns + column;
  const a = heights[i], b = heights[i + 1], c = heights[i + columns], d = heights[i + columns + 1];
  return u + v <= 1 ? a + (b - a) * u + (c - a) * v : d + (c - d) * (1 - u) + (b - d) * (1 - v);
}

export function terrainPoint(grid: TerrainGrid, longitude: number, latitude: number): [number, number] {
  const [x, y] = project(longitude, latitude);
  const center = (grid.bounds.west + grid.bounds.east) / 2;
  return [x - Math.round(x - center), y];
}

export function terrainMeterScale(bounds: TerrainBounds) {
  const latitude = Math.atan(Math.sinh(Math.PI * (1 - bounds.north - bounds.south)));
  return EARTH_CIRCUMFERENCE * Math.max(0.08, Math.cos(latitude))
    * Math.max(bounds.east - bounds.west, bounds.south - bounds.north);
}
