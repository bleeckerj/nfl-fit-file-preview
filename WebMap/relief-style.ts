import type { StyleSpecification } from 'maplibre-gl';
import { SATELLITE_GLYPHS, SATELLITE_LABEL_SOURCE, satelliteLabelLayers, satelliteLabelSource } from './satellite-labels';

export function reliefStyle(): StyleSpecification {
  const source = SATELLITE_LABEL_SOURCE;
  return {
    version: 8,
    name: 'Relief',
    glyphs: SATELLITE_GLYPHS,
    sources: { [source]: satelliteLabelSource() },
    layers: [
      { id: 'ground', type: 'background', paint: { 'background-color': '#dce9e7' } },
      { id: 'vegetation', type: 'fill', source, 'source-layer': 'landcover',
        paint: { 'fill-color': '#9ebcb2', 'fill-opacity': 0.65 } },
      { id: 'water', type: 'fill', source, 'source-layer': 'water', paint: { 'fill-color': '#70a5be' } },
      { id: 'roads', type: 'line', source, 'source-layer': 'transportation', minzoom: 8,
        paint: { 'line-color': '#f8fbff', 'line-width': ['interpolate', ['linear'], ['zoom'], 8, 0.5, 15, 2.5] } },
      ...satelliteLabelLayers().map(label => ({
        ...label, paint: { 'text-color': '#102833', 'text-halo-color': '#f6fdff', 'text-halo-width': 1.4 },
      })),
    ],
  };
}
