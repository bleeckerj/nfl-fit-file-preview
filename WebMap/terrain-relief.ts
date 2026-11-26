import { terrainMeterScale, type TerrainGrid } from './terrain-data';

const SUN_ALTITUDE = 28 * Math.PI / 180;
const SUN_UP = Math.sin(SUN_ALTITUDE);
const SUN_HORIZONTAL = Math.cos(SUN_ALTITUDE);

export function shadeTerrain(grid: TerrainGrid) {
  const { bounds, columns, rows, heights } = grid;
  const span = Math.max(bounds.east - bounds.west, bounds.south - bounds.north);
  const metersPerUnit = terrainMeterScale(bounds) / span;
  const eastStep = (bounds.east - bounds.west) * metersPerUnit / (columns - 1);
  const southStep = (bounds.south - bounds.north) * metersPerUnit / (rows - 1);
  const step = Math.hypot(eastStep, southStep);
  const sunEast = SUN_HORIZONTAL * eastStep / step;
  const sunSouth = SUN_HORIZONTAL * southStep / step;
  const shadowDrop = step * Math.tan(SUN_ALTITUDE);
  const horizon = new Float32Array(heights.length);
  const shade = new Float32Array(heights.length);

  for (let row = 0; row < rows; row++) {
    const north = Math.max(0, row - 1);
    const south = Math.min(rows - 1, row + 1);
    for (let column = 0; column < columns; column++) {
      const west = Math.max(0, column - 1);
      const east = Math.min(columns - 1, column + 1);
      const index = row * columns + column;
      const altitude = heights[index];
      const eastSlope = (heights[row * columns + east] - heights[row * columns + west]) / ((east - west) * eastStep);
      const southSlope = (heights[south * columns + column] - heights[north * columns + column]) / ((south - north) * southStep);
      const incidence = (SUN_UP + eastSlope * sunEast + southSlope * sunSouth) / Math.hypot(1, eastSlope, southSlope);

      // Carry the highest unobstructed ray from the northwest across the mesh.
      const shadowHeight = row > 0 && column > 0 ? horizon[index - columns - 1] - shadowDrop : altitude;
      horizon[index] = Math.max(altitude, shadowHeight);
      const sunlight = 1 - Math.min(1, Math.max(0, (shadowHeight - altitude) / (step * 0.5)));
      const sky = 0.24 + 0.20 / Math.hypot(1, eastSlope, southSlope);
      shade[index] = sky + Math.max(0, incidence) * sunlight * 1.15;
    }
  }
  return shade;
}

export function contourInterval(relief: number) {
  if (relief < 8) return 0;
  const desired = relief / 12;
  const magnitude = 10 ** Math.floor(Math.log10(desired));
  return ([1, 2, 2.5, 5, 10].find(step => step * magnitude >= desired) ?? 10) * magnitude;
}
