export interface RoutePayload {
  segments: number[][][];
  bounds: number[][];
}
export function routeFeatures(route: RoutePayload) {
  return { type: 'FeatureCollection' as const, features: route.segments.filter(s => s.length > 1).map(coordinates => ({
    type: 'Feature' as const, properties: {}, geometry: { type: 'LineString' as const, coordinates },
  })) };
}
