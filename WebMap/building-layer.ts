import type { FillExtrusionLayerSpecification } from 'maplibre-gl';

/** Building volumes use the provider's footprints and heights in meters. */
export function buildingLayer(source: string): FillExtrusionLayerSpecification {
  return {
    id: 'blackbird-buildings', type: 'fill-extrusion', source, 'source-layer': 'building', minzoom: 14,
    filter: ['!=', ['get', 'hide_3d'], true],
    paint: {
      'fill-extrusion-color': '#b8b8b8',
      'fill-extrusion-height': ['coalesce', ['get', 'render_height'], 0],
      'fill-extrusion-base': ['coalesce', ['get', 'render_min_height'], 0],
      'fill-extrusion-opacity': 0.88,
      'fill-extrusion-vertical-gradient': true,
    },
  };
}
