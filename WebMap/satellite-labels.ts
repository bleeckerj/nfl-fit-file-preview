import type { SymbolLayerSpecification, VectorSourceSpecification } from 'maplibre-gl';

export const SATELLITE_LABEL_SOURCE = 'satellite-labels';
export const LABEL_TILEJSON = 'https://tiles.openfreemap.org/planet';
export const SATELLITE_GLYPHS = 'https://tiles.openfreemap.org/fonts/{fontstack}/{range}.pbf';

/** Retains OpenFreeMap's TileJSON attribution alongside the imagery credits. */
export function satelliteLabelSource(): VectorSourceSpecification {
  return { type: 'vector', url: LABEL_TILEJSON };
}

/** Text-only OpenMapTiles labels; no road fills or land colors cover the imagery. */
export function satelliteLabelLayers(): SymbolLayerSpecification[] {
  const label = (
    id: string,
    sourceLayer: string,
    minzoom: number,
    options: Partial<SymbolLayerSpecification> = {},
  ): SymbolLayerSpecification => ({
    id: `satellite-${id}`,
    type: 'symbol',
    source: SATELLITE_LABEL_SOURCE,
    'source-layer': sourceLayer,
    minzoom,
    ...options,
    layout: {
      'text-field': ['coalesce', ['get', 'name:en'], ['get', 'name_en'], ['get', 'name']],
      'text-font': ['Noto Sans Regular'],
      'text-size': 12,
      'text-max-width': 9,
      'text-padding': 3,
      'text-pitch-alignment': 'viewport',
      ...options.layout,
    },
    paint: {
      'text-color': '#ffffff',
      'text-halo-color': '#142026',
      'text-halo-width': 1.6,
      'text-halo-blur': 0.5,
    },
  });
  const line = { 'symbol-placement': 'line', 'symbol-spacing': 350 } as const;
  const place = (kind: string, minzoom: number, size: number, maxzoom = 24) => label(kind, 'place', minzoom, {
    maxzoom,
    filter: ['==', ['get', 'class'], kind],
    layout: { 'text-size': size, 'text-font': ['Noto Sans Bold'] },
  });
  return [
    label('facilities', 'poi', 15, {
      layout: { 'symbol-sort-key': ['coalesce', ['get', 'rank'], 100] },
    }),
    label('airports', 'aerodrome_label', 11),
    label('roads', 'transportation_name', 12, {
      filter: ['in', ['get', 'class'], ['literal', ['motorway', 'trunk', 'primary', 'secondary', 'tertiary']]],
      layout: line,
    }),
    label('streets-trails', 'transportation_name', 14, {
      filter: ['!', ['in', ['get', 'class'], ['literal', ['motorway', 'trunk', 'primary', 'secondary', 'tertiary']]]],
      layout: line,
    }),
    label('rivers', 'waterway', 11, { layout: line }),
    label('water-lines', 'water_name', 4, {
      filter: ['==', ['geometry-type'], 'LineString'], layout: line,
    }),
    label('water-points', 'water_name', 4, { filter: ['==', ['geometry-type'], 'Point'] }),
    label('peaks', 'mountain_peak', 10),
    label('neighborhoods', 'place', 12, {
      filter: ['in', ['get', 'class'], ['literal', ['suburb', 'quarter', 'neighbourhood', 'hamlet', 'isolated_dwelling']]],
    }),
    place('village', 10, 13),
    place('town', 7, 15),
    place('city', 4, 18),
    place('state', 5, 15, 10),
    place('country', 1, 18, 9),
  ];
}
