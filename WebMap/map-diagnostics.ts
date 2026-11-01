import type { Map as RouteMap } from 'maplibre-gl';

export type MapFailure = { source: string; reason: string; status?: number; host?: string };

function providerHost(address: string | undefined) {
  try {
    const url = new URL(address ?? '');
    // Custom protocol authorities can contain an encoded provider URL and token.
    return url.protocol === 'https:' ? url.hostname : undefined;
  } catch { return undefined; }
}

export function mapFailure(event: any): MapFailure {
  const error = event.error;
  const host = providerHost(error?.url);
  return { source: event.sourceId ?? 'map', reason: error?.name ?? 'Error',
    ...(typeof error?.status === 'number' ? { status: error.status } : {}), ...(host ? { host } : {}) };
}

export function policyFailure(event: SecurityPolicyViolationEvent): MapFailure {
  const host = providerHost(event.blockedURI);
  return { source: 'policy', reason: `csp:${event.effectiveDirective}`, ...(host ? { host } : {}) };
}

export function rasterState(map?: RouteMap) {
  const canvas = map?.getCanvas();
  // These inspection hooks belong to the pinned MapLibre 6.10.0 tile manager.
  const manager = (map as any)?.style?.tileManagers?.satellite;
  const ids: string[] = manager?.getRenderableIds() ?? [];
  const tiles = ids.map(id => manager.getTileByID(id));
  return { viewportWidth: canvas?.clientWidth ?? 0, viewportHeight: canvas?.clientHeight ?? 0,
    renderableTiles: ids.length,
    texturedTiles: tiles.filter(tile => tile?.state === 'loaded' && tile.texture).length };
}

export function hasImagery(state: ReturnType<typeof rasterState>) {
  return state.viewportWidth > 0 && state.viewportHeight > 0 && state.texturedTiles > 0;
}
