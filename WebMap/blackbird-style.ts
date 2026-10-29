import type { StyleSpecification, SymbolLayerSpecification } from 'maplibre-gl';
import { SATELLITE_GLYPHS, SATELLITE_LABEL_SOURCE, satelliteLabelSource } from './satellite-labels';
import { buildingLayer } from './building-layer';

/** Field Trace's label recipe, kept independent of the satellite color treatment. */
export function blackbirdLabels(): SymbolLayerSpecification[] {
  return ([['places', 'place', 4, 14], ['roads', 'transportation_name', 13, 11],
    ['peaks', 'mountain_peak', 10, 12]] as const).map(([id, sourceLayer, minzoom, size]) => ({
    id: `blackbird-${id}`, type: 'symbol', source: SATELLITE_LABEL_SOURCE, 'source-layer': sourceLayer, minzoom,
    layout: {
      'text-field': ['coalesce', ['get', 'name:en'], ['get', 'name_en'], ['get', 'name']],
      'text-font': ['Noto Sans Regular'], 'text-size': size, 'text-max-width': 9, 'text-padding': 4,
      ...(id === 'roads' ? { 'symbol-placement': 'line' as const, 'symbol-spacing': 350 } : {}),
    },
    paint: { 'text-color': '#ffffff', 'text-halo-color': '#101820', 'text-halo-width': 1.5 },
  }));
}

/** Reproduces Field Trace's raster treatment and adds neutral building volumes. */
export function blackbirdStyle(token: string | null): StyleSpecification {
  return {
    version: 8, name: 'Blackbird', glyphs: SATELLITE_GLYPHS,
    light: { anchor: 'map', color: '#ffffff', intensity: 0.35, position: [1.15, 210, 40] },
    sources: token ? {
      satellite: { type: 'raster', tileSize: 256,
        url: `https://api.mapbox.com/v4/mapbox.satellite.json?secure&access_token=${encodeURIComponent(token)}` },
      [SATELLITE_LABEL_SOURCE]: satelliteLabelSource(),
    } : {},
    layers: [
      { id: 'background', type: 'background', paint: { 'background-color': '#000000' } },
      ...(token ? [
        { id: 'satellite', type: 'raster' as const, source: 'satellite',
          paint: { 'raster-saturation': -1, 'raster-contrast': 0.15, 'raster-fade-duration': 0 } },
        buildingLayer(SATELLITE_LABEL_SOURCE), ...blackbirdLabels(),
      ] : []),
    ],
  };
}
