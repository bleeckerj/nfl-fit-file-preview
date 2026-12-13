export interface TraceStroke {
  width: number;
  outline: number;
  color: string;
}

export interface RoutePayload {
  segments: number[][][];
  bounds: number[][];
  placemarks?: { name: string; position: number[] }[];
}
export function routeFeatures(route: RoutePayload) {
  return { type: 'FeatureCollection' as const, features: route.segments.filter(s => s.length > 1).map(coordinates => ({
    type: 'Feature' as const, properties: {}, geometry: { type: 'LineString' as const, coordinates },
  })) };
}

export function placemarkFeatures(route: RoutePayload) {
  return { type: 'FeatureCollection' as const, features: (route.placemarks ?? []).map(({name, position}) => ({
    type: 'Feature' as const, properties: { name }, geometry: { type: 'Point' as const, coordinates: position },
  })) };
}
