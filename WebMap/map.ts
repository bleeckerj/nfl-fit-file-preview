import * as ml from 'maplibre-gl';
import { captureMap } from './export';
import { mapStyle, type MapStyle } from './style';
import { placemarkFeatures, routeFeatures, type RoutePayload, type TraceStroke } from './route';
import { installRenderClock } from './render-clock';
import { mapFailure, policyFailure, rasterState, hasImagery, type MapFailure } from './map-diagnostics';
import { installMapResources } from './map-resources';
import { installRouteCamera, MAX_PITCH } from './map-camera';
import { installTerrainPreview } from './terrain-preview';
declare const MAP_WORKER_CODE: string;
const restoreClock = installRenderClock(window);
const resources = installMapResources(ml);
const terrainPreview = installTerrainPreview(resources.loadBytes, report);
(window as any).routeTerrain = terrainPreview;
let map: ml.Map | undefined;
let workerURL: string | undefined;
let markers: ml.Marker[] = [];
let cursorMarker: ml.Marker | undefined;
let generation = 0;
let latest: { route: RoutePayload; pitch: number; imagery: boolean; stroke: TraceStroke } | undefined;
let failedSources = new Set<string>();
let failures: MapFailure[] = [];
let timeout: ReturnType<typeof setTimeout> | undefined;
let camera: ReturnType<typeof installRouteCamera> | undefined;
let reliefHeight: number | undefined;
let heightFrame: number | undefined;
let orbitPoint: ml.LngLatLike | null = null;
let placeNames = true;
let styleReady = false;
let overview = true;
function report(state: string, request = generation, failure?: MapFailure, pitch?: number) {
  (window as any).webkit?.messageHandlers?.mapStatus?.postMessage({ generation: request, state,
    ...(failure ? { failure } : {}), ...(pitch === undefined ? {} : { pitch }) });
}
function recordFailure(failure: MapFailure, request = generation) {
  failures.push(failure);
  if (failures.length > 20) failures.shift();
  report('unavailable', request, failure);
}
function clear() {
  styleReady = false;
  if (heightFrame !== undefined) cancelAnimationFrame(heightFrame);
  heightFrame = undefined;
  reliefHeight = undefined;
  clearTimeout(timeout);
  camera?.dispose(); camera = undefined;
  markers.forEach(m => m.remove()); markers = [];
  cursorMarker?.remove(); cursorMarker = undefined;
  map?.remove(); map = undefined;
  if (workerURL) URL.revokeObjectURL(workerURL);
  workerURL = undefined;
}
function cursor(point: ml.LngLatLike | null, request: number) {
  if (!map || request !== generation) return;
  if (!point) { cursorMarker?.remove(); cursorMarker = undefined; return; }
  if (!cursorMarker) {
    const element = document.createElement('div');
    element.className = 'route-cursor';
    element.setAttribute('aria-label', 'Chart sample');
    cursorMarker = new ml.Marker({ element }).setLngLat(point).addTo(map);
  } else { cursorMarker.setLngLat(point); }
}
function setPlaceNames(visible: boolean) {
  placeNames = visible;
  if (!styleReady) return;
  for (const layer of map?.getStyle()?.layers ?? []) {
    if (layer.type === 'symbol' && layer.id !== 'route-placemark-names') {
      map?.setLayoutProperty(layer.id, 'visibility', visible ? 'visible' : 'none');
    }
  }
}
function fit(preservePitch = false) {
  if (!map || !latest) return;
  if (!preservePitch) {
    orbitPoint = null;
    camera?.orbit(null);
    camera?.tilt(0);
  }
  const margin = Math.min(48, Math.floor(Math.min(map.getContainer().clientWidth, map.getContainer().clientHeight) / 5));
  map.fitBounds(latest.route.bounds as [[number, number], [number, number]],
    { padding: { top: margin, bottom: margin * 1.5, left: margin, right: margin }, pitch: latest.pitch, bearing: 0, maxZoom: 16, duration: 0 });
  overview = true;
}
function overlay() {
  if (!map || !latest) return;
  map.addSource('recorded-route', { type: 'geojson', data: routeFeatures(latest.route) });
  if (latest.route.placemarks?.length) {
    map.addSource('route-placemarks', { type: 'geojson', data: placemarkFeatures(latest.route) });
    map.addLayer({ id: 'route-placemark-dots', type: 'circle', source: 'route-placemarks',
      paint: { 'circle-color': '#755ac5', 'circle-radius': 5, 'circle-stroke-color': '#ffffff', 'circle-stroke-width': 1.5 } });
    map.addLayer({ id: 'route-placemark-names', type: 'symbol', source: 'route-placemarks',
      layout: { 'text-field': ['get', 'name'], 'text-font': ['Noto Sans Bold'], 'text-size': 12,
        'text-anchor': 'left', 'text-offset': [0.8, 0] },
      paint: { 'text-color': '#172a36', 'text-halo-color': '#ffffff', 'text-halo-width': 1.6 } });
  }
  const { stroke } = latest;
  map.addLayer({ id: 'route-outline', type: 'line', source: 'recorded-route',
    layout: { 'line-join': 'round', 'line-cap': 'round' },
    paint: { 'line-color': '#101820', 'line-width': stroke.outline, 'line-width-transition': { duration: 0 } } });
  map.addLayer({ id: 'route-line', type: 'line', source: 'recorded-route',
    layout: { 'line-join': 'round', 'line-cap': 'round' },
    paint: { 'line-color': stroke.color, 'line-width': stroke.width,
      'line-color-transition': { duration: 0 }, 'line-width-transition': { duration: 0 } } });
  const points = latest.route.segments.flat();
  markers.forEach(m => m.remove()); markers = [];
  const endpoints = points.length > 1 ? [[points[0], 'Start', '#008a43'], [points.at(-1), 'Finish', '#d72828']] : [[points[0], 'Start', '#008a43']];
  for (const [point, title, color] of endpoints) {
    if (!point) continue;
    const marker = new ml.Marker({ color: color as string }).setLngLat(point as [number, number]).addTo(map);
    marker.getElement().setAttribute('aria-label', title as string);
    marker.getElement().title = title as string;
    markers.push(marker);
  }
}
function applyHeight() {
  heightFrame = undefined;
  if (!map || reliefHeight === undefined || !styleReady) return;
  const terrain = map.getTerrain();
  if (terrain && terrain.exaggeration !== reliefHeight) map.setTerrain({ ...terrain, exaggeration: reliefHeight });
}
function display(route: RoutePayload, style: MapStyle, pitch: number, imagery: boolean, request: number, stroke: TraceStroke, height = 1) {
  const previous = map ? { center: map.getCenter(), zoom: map.getZoom(), bearing: map.getBearing(), pitch: map.getPitch() } : undefined;
  const sameRoute = latest && JSON.stringify(latest.route) === JSON.stringify(route);
  clear(); generation = request; latest = { route, pitch, imagery, stroke }; failedSources.clear(); failures = [];
  try {
    workerURL = URL.createObjectURL(new Blob([MAP_WORKER_CODE], { type: 'text/javascript' }));
    ml.setWorkerUrl(workerURL);
    if (style === 'relief') reliefHeight = height;
    map = new ml.Map({ container: 'map', style: mapStyle(style, imagery, height),
      center: route.bounds[0] as [number, number], zoom: 1, pitch, maxPitch: MAX_PITCH,
      attributionControl: { compact: false },
      transformRequest: url => ({ url: resources.address(url), referrerPolicy: 'no-referrer' }),
    });
    camera = installRouteCamera(map, value => {
      if (request !== generation || !latest || latest.pitch === value) return;
      overview = false;
      latest.pitch = value;
      report('tilt', request, undefined, value);
    });
    map.addControl(new ml.NavigationControl({ visualizePitch: true }), 'top-right');
    map.on('movestart', event => { if (event.originalEvent) overview = false; });
    if (imagery) map.addControl({ onAdd() {
      const link = document.createElement('a'); link.className = 'mapbox-logo';
      link.href = 'https://www.mapbox.com/'; link.setAttribute('aria-label', 'Mapbox');
      link.append((document.getElementById('mapbox-logo') as HTMLTemplateElement).content.cloneNode(true));
      return link;
    }, onRemove() {} }, 'bottom-left');
    map.on('error', e => {
      if (request !== generation) return;
      const failure = mapFailure(e);
      failedSources.add(failure.source);
      recordFailure(failure, request);
    });
    map.on('idle', () => {
      if (request !== generation || failedSources.size > 0) return;
      if (!map?.getLayer('route-line') || (imagery && !hasImagery(rasterState(map)))) return;
      clearTimeout(timeout); report('rendered');
    });
    map.on('sourcedata', e => {
      if (request === generation && e.sourceDataType === 'content' && e.sourceId) failedSources.delete(e.sourceId);
    });
    map.once('load', () => {
      if (request !== generation) return;
      styleReady = true;
      applyHeight();
      overlay();
      if (sameRoute && previous && !overview) map!.jumpTo({ ...previous, pitch }); else fit(true);
      setPlaceNames(placeNames);
      if (orbitPoint) camera?.orbit(orbitPoint);
    });
    timeout = setTimeout(() => { if (request === generation) report('unavailable'); }, 15000);
  } catch { report('unavailable'); }
}
(window as any).routeMap = {
  capture(width: number, height: number, request: number) {
    const current = map;
    if (!current) throw Error('Loading');
    return captureMap(current, markers, width, height, () => current === map && request === generation &&
      styleReady && failedSources.size === 0 && !!current.getLayer('route-line') &&
      (!latest?.imagery || hasImagery(rasterState(current))));
  },
  display, fit, cursor,
  trace(stroke: TraceStroke, request: number) {
    if (!latest || request !== generation) return;
    latest.stroke = stroke;
    if (!styleReady || !map) return;
    map.setPaintProperty('route-outline', 'line-width', stroke.outline);
    map.setPaintProperty('route-line', 'line-width', stroke.width);
    map.setPaintProperty('route-line', 'line-color', stroke.color);
  },
  tilt(value: number) { overview = false; camera?.tilt(value); },
  height(value: number) {
    if (reliefHeight === undefined || !Number.isFinite(value)) return;
    reliefHeight = Math.max(1, Math.min(3, value));
    if (styleReady && heightFrame === undefined) heightFrame = requestAnimationFrame(applyHeight);
  },
  rotate(delta: number) { overview = false; camera?.rotate(delta); },
  placeNames: setPlaceNames,
  orbit(point: ml.LngLatLike | null) { if (point) overview = false; orbitPoint = point; camera?.orbit(point); },
  reset(request: number) { generation = request; clear(); latest = undefined; orbitPoint = null; },
  diagnostics() { return { generation, pitch: map?.getPitch(), bearing: map?.getBearing(), loaded: map?.loaded() ?? false,
    orbitCentered: !!(map && orbitPoint && map.getCenter().distanceTo(ml.LngLat.convert(orbitPoint)) < 1),
    placeNames, height: map?.getTerrain()?.exaggeration,
    reliefRoads: map?.getLayer('roads') ? map.queryRenderedFeatures({ layers: ['roads'] }).length : 0,
    worker: !!workerURL, points: latest?.route.segments.reduce((n,s) => n + s.length, 0) ?? 0,
    layers: map?.getStyle()?.layers.map(l => l.id) ?? [], failures, visibility: document.visibilityState,
    raster: rasterState(map), zoom: map?.getZoom() }; },
};
addEventListener('securitypolicyviolation', event => recordFailure(policyFailure(event)));
addEventListener('pagehide', () => { clear(); terrainPreview.dispose(); restoreClock(); });
new ResizeObserver(() => {
  if (!map || !map.getContainer().clientWidth || !map.getContainer().clientHeight) return;
  map.resize();
  if (styleReady && overview && !orbitPoint) fit(true);
}).observe(document.getElementById('map')!);
report('ready');
