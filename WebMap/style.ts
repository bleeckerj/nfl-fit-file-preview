import type { StyleSpecification } from 'maplibre-gl';
import { blackbirdStyle } from './blackbird-style';
import { SATELLITE_GLYPHS, SATELLITE_LABEL_SOURCE, satelliteLabelSource, satelliteLabelLayers } from './satellite-labels';
export type MapStyle = 'blackbird' | 'satellite';
export function mapStyle(id: MapStyle, token: string | null): StyleSpecification {
  const style: StyleSpecification = id === 'blackbird' ? blackbirdStyle(token) : {
    version: 8, name: 'Satellite', glyphs: SATELLITE_GLYPHS,
    sources: token ? {
      satellite: { type: 'raster', tileSize: 256,
        url: `https://api.mapbox.com/v4/mapbox.satellite.json?secure&access_token=${encodeURIComponent(token)}` },
      [SATELLITE_LABEL_SOURCE]: satelliteLabelSource(),
    } : {},
    layers: [{ id: 'background', type: 'background', paint: { 'background-color': '#000000' } },
      ...(token ? [{ id: 'satellite', type: 'raster' as const, source: 'satellite', paint: { 'raster-fade-duration': 0 } }, ...satelliteLabelLayers()] : [])],
  };
  if (token) {
    style.sources['route-terrain'] = { type: 'raster-dem', url: 'https://tiles.mapterhorn.com/tilejson.json',
      encoding: 'terrarium', tileSize: 512,
      attribution: '<a href="https://mapterhorn.com/attribution">© Mapterhorn</a>' };
    style.terrain = { source: 'route-terrain', exaggeration: id === 'blackbird' ? 1 : 1.15 };
  }
  return style;
}
