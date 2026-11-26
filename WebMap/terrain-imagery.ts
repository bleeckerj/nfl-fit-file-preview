import type { TerrainBounds } from './terrain-data';

const MAX_TILES = 16;
const MAX_TEXTURE_SIZE = 1536;

export function imageryTilePlan(bounds: TerrainBounds) {
  const span = Math.max(bounds.east - bounds.west, bounds.south - bounds.north);
  const preferred = Math.min(17, Math.max(0, Math.floor(Math.log2(4 / span))));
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
  throw new Error('Imagery extent unavailable.');
}

export async function loadTerrainImagery(bounds: TerrainBounds, token: string,
  load: (url: string, signal: AbortSignal) => Promise<ArrayBuffer>, signal: AbortSignal) {
  const { zoom, tiles } = imageryTilePlan(bounds);
  const scale = 2 ** zoom;
  const width = bounds.east - bounds.west, height = bounds.south - bounds.north;
  const resolution = Math.min(scale * 512, MAX_TEXTURE_SIZE / Math.max(width, height));
  const canvas = document.createElement('canvas');
  canvas.width = Math.max(1, Math.ceil(width * resolution));
  canvas.height = Math.max(1, Math.ceil(height * resolution));
  const context = canvas.getContext('2d', { alpha: false });
  if (!context) throw new Error('Imagery could not be decoded.');
  await Promise.all(tiles.map(async ({ x, y, wrappedX }) => {
    const url = `https://api.mapbox.com/v4/mapbox.satellite/${zoom}/${wrappedX}/${y}@2x.jpg90?access_token=${encodeURIComponent(token)}`;
    const bytes = await load(url, signal);
    const bitmap = await createImageBitmap(new Blob([bytes], { type: 'image/jpeg' }));
    try {
      signal.throwIfAborted();
      const west = Math.max(bounds.west, x / scale), east = Math.min(bounds.east, (x + 1) / scale);
      const north = Math.max(bounds.north, y / scale), south = Math.min(bounds.south, (y + 1) / scale);
      const left = Math.round((west - bounds.west) / width * canvas.width);
      const right = Math.round((east - bounds.west) / width * canvas.width);
      const top = Math.round((north - bounds.north) / height * canvas.height);
      const bottom = Math.round((south - bounds.north) / height * canvas.height);
      if (right > left && bottom > top) {
        context.drawImage(bitmap, (west * scale - x) * bitmap.width, (north * scale - y) * bitmap.height,
          (east - west) * scale * bitmap.width, (south - north) * scale * bitmap.height,
          left, top, right - left, bottom - top);
      }
    } finally { bitmap.close(); }
  }));
  return canvas;
}
