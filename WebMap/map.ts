import * as ml from 'maplibre-gl';
import { mapStyle, type MapStyle } from './style';
import { routeFeatures, type RoutePayload } from './route';
import { installRenderClock } from './render-clock';
import { mapFailure, policyFailure, rasterState, hasImagery, type MapFailure } from './map-diagnostics';
import { installMapResources } from './map-resources';
declare const MAP_WORKER_CODE: string;
const restoreClock = installRenderClock(window);
const resourceURL = installMapResources(ml);
let map: ml.Map | undefined;
let workerURL: string | undefined;
let markers: ml.Marker[] = [];
let generation = 0;
let latest: { route: RoutePayload; style: MapStyle; pitch: number; token: string | null } | undefined;
let failedSources = new Set<string>();
let failures: MapFailure[] = [];
let timeout: ReturnType<typeof setTimeout> | undefined;
function report(state: string, request = generation, failure?: MapFailure) {
  (window as any).webkit?.messageHandlers?.mapStatus?.postMessage({ generation: request, state, ...(failure ? { failure } : {}) });
}
function recordFailure(failure: MapFailure, request = generation) {
  failures.push(failure);
  if (failures.length > 20) failures.shift();
  report('unavailable', request, failure);
}
function clear() {
  clearTimeout(timeout);
  markers.forEach(m => m.remove()); markers = [];
  map?.remove(); map = undefined;
  if (workerURL) URL.revokeObjectURL(workerURL);
  workerURL = undefined;
}
function fit() {
  if (!map || !latest) return;
  map.fitBounds(latest.route.bounds as [[number, number], [number, number]],
    { padding: { top: 48, bottom: 72, left: 48, right: 48 }, pitch: latest.pitch, bearing: 0, maxZoom: 16, duration: 0 });
}
function overlay() {
  if (!map || !latest) return;
  map.addSource('recorded-route', { type: 'geojson', data: routeFeatures(latest.route) });
  map.addLayer({ id: 'route-outline', type: 'line', source: 'recorded-route',
    layout: { 'line-join': 'round', 'line-cap': 'round' }, paint: { 'line-color': '#101820', 'line-width': 7 } });
  map.addLayer({ id: 'route-line', type: 'line', source: 'recorded-route',
    layout: { 'line-join': 'round', 'line-cap': 'round' },
    paint: { 'line-color': latest.style === 'blackbird' ? '#c8ff00' : '#ffdf00', 'line-width': 4 } });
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
function display(route: RoutePayload, style: MapStyle, pitch: number, token: string | null, request: number) {
  const previous = map ? { center: map.getCenter(), zoom: map.getZoom(), bearing: map.getBearing(), pitch: map.getPitch() } : undefined;
  const sameRoute = latest && JSON.stringify(latest.route) === JSON.stringify(route);
  clear(); generation = request; latest = { route, style, pitch, token }; failedSources.clear(); failures = [];
  try {
    workerURL = URL.createObjectURL(new Blob([MAP_WORKER_CODE], { type: 'text/javascript' }));
    ml.setWorkerUrl(workerURL);
    map = new ml.Map({ container: 'map', style: mapStyle(style, token),
      center: route.bounds[0] as [number, number], zoom: 1, pitch, maxPitch: 45,
      attributionControl: { compact: false },
      transformRequest: url => ({ url: resourceURL(url), referrerPolicy: 'no-referrer' }),
    });
    map.addControl(new ml.NavigationControl({ visualizePitch: true }), 'top-right');
    if (token) map.addControl({ onAdd() {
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
      if (!map?.getLayer('route-line') || (token && !hasImagery(rasterState(map)))) return;
      clearTimeout(timeout); report('rendered');
    });
    map.on('sourcedata', e => {
      if (request === generation && e.sourceDataType === 'content' && e.sourceId) failedSources.delete(e.sourceId);
    });
    map.once('load', () => {
      if (request !== generation) return;
      overlay();
      if (sameRoute && previous) map!.jumpTo({ ...previous, pitch }); else fit();
    });
    timeout = setTimeout(() => { if (request === generation) report('unavailable'); }, 15000);
  } catch { report('unavailable'); }
}
(window as any).routeMap = {
  display, fit,
  tilt(pitch: number) { if (latest) latest.pitch = pitch; fit(); },
  reset(request: number) { generation = request; clear(); latest = undefined; },
  diagnostics() { return { generation, pitch: map?.getPitch(), bearing: map?.getBearing(), loaded: map?.loaded() ?? false,
    worker: !!workerURL, points: latest?.route.segments.reduce((n,s) => n + s.length, 0) ?? 0,
    layers: map?.getStyle()?.layers.map(l => l.id) ?? [], failures, visibility: document.visibilityState,
    raster: rasterState(map), zoom: map?.getZoom() }; },
};
addEventListener('securitypolicyviolation', event => recordFailure(policyFailure(event)));
addEventListener('pagehide', () => { clear(); restoreClock(); });
new ResizeObserver(() => map?.resize()).observe(document.getElementById('map')!);
report('ready');
