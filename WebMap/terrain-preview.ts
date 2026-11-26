import type { RoutePayload } from './route';
import { loadTerrainGrid, paddedTerrainBounds } from './terrain-data';
import { TerrainScene } from './terrain-scene';

export function installTerrainPreview(
  load: (url: string, signal: AbortSignal) => Promise<ArrayBuffer>,
  report: (state: string, generation: number) => void,
) {
  const surface = document.getElementById('terrain-surface')!;
  let scene: TerrainScene | undefined;
  let controller: AbortController | undefined;
  let generation = 0;
  let height = 1;
  let cursor: number[] | null = null;

  const dispose = () => {
    controller?.abort();
    scene?.dispose();
    scene = undefined;
  };

  return {
    async display(route: RoutePayload, initialHeight: number, request: number) {
      dispose();
      generation = request;
      height = initialHeight;
      cursor = null;
      document.getElementById('map')!.hidden = true;
      document.getElementById('terrain')!.hidden = false;
      const task = new AbortController();
      controller = task;
      try {
        const grid = await loadTerrainGrid(paddedTerrainBounds(route.bounds), async (url, signal) => {
          const bytes = await load(url, signal);
          const bitmap = await createImageBitmap(new Blob([bytes], { type: 'image/webp' }),
            { colorSpaceConversion: 'none', premultiplyAlpha: 'none' });
          try {
            const canvas = document.createElement('canvas');
            canvas.width = bitmap.width;
            canvas.height = bitmap.height;
            const context = canvas.getContext('2d', { willReadFrequently: true });
            if (!context) throw new Error('Terrain data could not be decoded.');
            context.drawImage(bitmap, 0, 0);
            return context.getImageData(0, 0, canvas.width, canvas.height).data;
          } finally { bitmap.close(); }
        }, task.signal);
        if (task.signal.aborted || generation !== request) return;
        scene = new TerrainScene(surface, grid, route.segments);
        scene.setHeight(height);
        scene.resetView();
        scene.setCursor(cursor);
        scene.draw();
        report('rendered', request);
      } catch {
        if (!task.signal.aborted && generation === request) {
          dispose();
          surface.replaceChildren();
          report('unavailable', request);
        }
      }
    },
    cursor(point: number[] | null, request: number) {
      if (generation !== request) return;
      cursor = point;
      scene?.setCursor(point);
    },
    height(value: number) {
      height = Math.max(1, Math.min(3, value));
      scene?.setHeight(height);
    },
    zoom(value: number) { scene?.zoom(value); },
    resetView() { scene?.resetView(); },
    diagnostics() { return scene?.diagnostics(); },
    dispose,
  };
}
