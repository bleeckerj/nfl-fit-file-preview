import type { StyleSpecification } from 'maplibre-gl';
import { blackbirdStyle } from './blackbird-style';
import { reliefStyle } from './relief-style';
import { SATELLITE_GLYPHS, SATELLITE_LABEL_SOURCE, satelliteLabelSource, satelliteLabelLayers } from './satellite-labels';
export type MapStyle = 'relief' | 'blackbird' | 'satellite';
export function mapStyle(id: MapStyle, imagery: boolean, reliefHeight = 1): StyleSpecification {
  const style: StyleSpecification = id === 'relief' ? reliefStyle() : id === 'blackbird' ? blackbirdStyle(imagery) : {
    version: 8, name: 'Satellite', glyphs: SATELLITE_GLYPHS,
    sources: imagery ? {
      satellite: { type: 'raster', tileSize: 256,
        url: 'https://api.mapbox.com/v4/mapbox.satellite.json?secure' },
      [SATELLITE_LABEL_SOURCE]: satelliteLabelSource(),
    } : {},
    layers: [{ id: 'background', type: 'background', paint: { 'background-color': '#000000' } },
      ...(imagery ? [{ id: 'satellite', type: 'raster' as const, source: 'satellite', paint: { 'raster-fade-duration': 0 } }, ...satelliteLabelLayers()] : [])],
  };
  if (imagery || id === 'relief') {
    style.sources['route-terrain'] = { type: 'raster-dem', url: 'https://tiles.mapterhorn.com/tilejson.json',
      encoding: 'terrarium', tileSize: 512,
      attribution: '<a href="https://mapterhorn.com/attribution">© Mapterhorn</a>' };
    style.terrain = { source: 'route-terrain', exaggeration: id === 'relief' ? reliefHeight : id === 'satellite' ? 1.15 : 1 };
    if (id === 'relief') {
      style.sources['relief-shade'] = { ...style.sources['route-terrain'] };
      style.layers.splice(style.layers.findIndex(layer => layer.id === 'roads'), 0, {
        id: 'relief-shade', type: 'hillshade', source: 'relief-shade',
        paint: { 'hillshade-exaggeration': 0.42, 'hillshade-accent-color': '#445965' },
      });
    }
  }
  return style;
}
