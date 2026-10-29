import { readFileSync } from 'node:fs';
export function publicToken(value) {
  if (typeof value !== 'string' || !/^pk\.[A-Za-z0-9._-]+$/.test(value)) {
    throw new Error('MapLibre configuration requires a public pk. Mapbox token.');
  }
  return value;
}
export function readConfiguration(path, configuration = "Debug") {
  if (configuration !== "Debug") return {};
  try {
    const value = JSON.parse(readFileSync(path, 'utf8'));
    return { publicToken: publicToken(value.publicToken) };
  } catch (error) {
    if (error.code === 'ENOENT') return {};
    throw new Error('Invalid MapLibre.local.json: expected a publicToken containing a public pk. token.');
  }
}
