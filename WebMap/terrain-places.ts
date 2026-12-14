import { VectorTile } from '@mapbox/vector-tile';
import { PbfReader } from 'pbf';
import { LABEL_TILEJSON } from './satellite-labels';
import { surfaceTilePlan, type TerrainBounds } from './terrain-data';

export type TerrainPlace = { x: number; y: number; name: string; priority: number; rank: number };
type Load = (url: string, signal: AbortSignal) => Promise<ArrayBuffer>;

// Prefer settlements, then landmarks that can orient a rider away from towns.
const priorities = new Map([
  ['city', 0], ['town', 1], ['village', 2], ['hamlet', 3], ['mountain_peak', 4],
  ['water_name', 5], ['suburb', 6], ['quarter', 7], ['neighbourhood', 7],
  ['locality', 8], ['isolated_dwelling', 8],
]);

function tilePlaces(bytes: ArrayBuffer, bounds: TerrainBounds, zoom: number, tileX: number, tileY: number) {
  const { layers } = new VectorTile(new PbfReader(bytes));
  const places: TerrainPlace[] = [];
  for (const source of ['place', 'mountain_peak', 'water_name']) {
    const layer = layers[source];
    if (!layer) continue;
    for (let i = 0; i < layer.length; i++) {
      const feature = layer.feature(i);
      if (feature.type !== 1) continue;
      const p = feature.properties;
      const priority = priorities.get(source === 'place' ? String(p.class) : source);
      if (priority === undefined) continue;
      const name = [p['name:en'], p.name_en, p.name].find(
        (value): value is string => typeof value === 'string' && !!value.trim())?.trim();
      const point = feature.loadGeometry()[0]?.[0];
      if (!name || !point || !feature.extent) continue;
      const x = (tileX + point.x / feature.extent) / 2 ** zoom;
      const y = (tileY + point.y / feature.extent) / 2 ** zoom;
      if (x < bounds.west || x > bounds.east || y < bounds.north || y > bounds.south) continue;
      places.push({ x, y, name, priority, rank: Number(p.rank) || 100 });
    }
  }
  return places;
}

export async function loadTerrainPlaces(bounds: TerrainBounds, load: Load, signal: AbortSignal) {
  const index = JSON.parse(new TextDecoder().decode(await load(LABEL_TILEJSON, signal)));
  const template = index.tiles?.[0];
  if (typeof template !== 'string' || !template.startsWith(LABEL_TILEJSON + '/') ||
      !template.includes('/{z}/{x}/{y}')) throw Error('Invalid label tile source');
  const { zoom, tiles } = surfaceTilePlan(bounds, Math.min(14, index.maxzoom ?? 14));
  signal.throwIfAborted();
  const results = await Promise.allSettled(tiles.map(async ({ x, y, wrappedX }) => {
    const url = template.replace('{z}', String(zoom)).replace('{x}', String(wrappedX)).replace('{y}', String(y));
    const bytes = await load(url, signal);
    signal.throwIfAborted();
    return tilePlaces(bytes, bounds, zoom, x, y);
  }));
  signal.throwIfAborted();
  const places = results.flatMap(result => result.status === 'fulfilled' ? result.value : []);
  return places.sort((a, b) => a.priority - b.priority || a.rank - b.rank).slice(0, 512);
}
