import type { RoutePayload, TraceStroke } from './route';
import { loadTerrainGrid, paddedTerrainBounds, type TerrainBounds } from './terrain-data';
import type { TerrainSurface } from './terrain-ground';
import { loadTerrainImagery } from './terrain-imagery';
import { TerrainScene } from './terrain-scene';
import { output, finish } from './export';
import { TerrainBackdrop, type TerrainBackground } from './terrain-background';

export function installTerrainPreview(
  load: (url: string, signal: AbortSignal) => Promise<ArrayBuffer>,
  report: (state: string, generation: number) => void,
) {
  const surface = document.getElementById('terrain-surface')!;
  const sky = document.getElementById('terrain-background') as HTMLCanvasElement;
  const notice = document.getElementById('terrain-notice')!;
  const imageryCredit = document.getElementById('terrain-imagery-credit')!;
  const logo = document.getElementById('terrain-provider-logo')!;
  logo.append((document.getElementById('mapbox-logo') as HTMLTemplateElement).content.cloneNode(true));
  let scene: TerrainScene | undefined;
  let backdrop: TerrainBackdrop | undefined;
  let background: TerrainBackground = 'clouds';
  let active = true;
  let controller: AbortController | undefined;
  let imageryRequest: AbortController | undefined;
  let bounds: TerrainBounds | undefined;
  let selectedSurface: TerrainSurface = 'relief';
  let token: string | null = null;
  let generation = 0;
  let height = 1.5;
  let stroke: TraceStroke;
  let cursor: number[] | null = null;

  const dispose = () => {
    backdrop?.dispose();
    backdrop = undefined;
    controller?.abort();
    imageryRequest?.abort();
    scene?.dispose();
    scene = undefined;
  };

  const showImageryCredit = (visible: boolean) => { imageryCredit.hidden = logo.hidden = !visible; };
  const showNotice = (message: string) => {
    notice.textContent = message;
    notice.hidden = !message;
  };

  async function applySurface() {
    imageryRequest?.abort();
    if (!scene || !bounds) return;
    const active = scene;
    const style = selectedSurface;
    showNotice('');
    if (!token || style === 'relief') {
      active.setSurface('relief');
      showImageryCredit(false);
      return;
    }
    if (active.hasImagery) {
      active.setSurface(style);
      showImageryCredit(true);
      return;
    }
    showNotice('Loading satellite imagery…');
    const task = new AbortController();
    imageryRequest = task;
    try {
      const canvas = await loadTerrainImagery(bounds, token, load, task.signal);
      task.signal.throwIfAborted();
      active.setSurface(style, canvas);
      showImageryCredit(true);
      showNotice('');
    } catch {
      if (!task.signal.aborted) showNotice('Satellite imagery unavailable');
    } finally {
      if (imageryRequest === task) imageryRequest = undefined;
      task.abort();
    }
  }

  return {
    async display(route: RoutePayload, initialHeight: number, style: TerrainSurface, publicToken: string | null,
      request: number, initialStroke: TraceStroke, initialBackground: TerrainBackground = 'clouds', isActive = true) {
      dispose();
      stroke = initialStroke;
      background = initialBackground;
      active = isActive;
      generation = request;
      height = initialHeight;
      selectedSurface = style;
      token = publicToken;
      cursor = null;
      bounds = paddedTerrainBounds(route.bounds);
      showImageryCredit(false);
      showNotice('');
      document.getElementById('map')!.hidden = true;
      document.getElementById('terrain')!.hidden = false;
      const task = new AbortController();
      controller = task;
      try {
        const grid = await loadTerrainGrid(bounds, async (url, signal) => {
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
        scene = new TerrainScene(surface, grid, route.segments, height, stroke);
        backdrop = new TerrainBackdrop(sky, background, active);
        scene.setCursor(cursor);
        scene.draw();
        report('rendered', request);
        void applySurface();
      } catch {
        if (!task.signal.aborted && generation === request) {
          dispose();
          surface.replaceChildren();
          report('unavailable', request);
        }
      }
    },
    background(value: TerrainBackground, request: number) {
      if (generation !== request) return;
      background = value;
      backdrop?.setBackground(value);
    },
    setActive(value: boolean) {
      active = value;
      backdrop?.setActive(value);
    },
    surface(style: TerrainSurface, publicToken: string | null, request: number) {
      if (generation !== request) return;
      selectedSurface = style;
      token = publicToken;
      void applySurface();
    },
    cursor(point: number[] | null, request: number) {
      if (generation !== request) return;
      cursor = point;
      scene?.setCursor(point);
    },
    trace(value: TraceStroke, request: number) {
      if (generation !== request) return;
      stroke = value;
      scene?.setTrace(stroke);
    },
    height(value: number) {
      height = Math.max(1, Math.min(3, value));
      scene?.setHeight(height);
    },
    zoom(value: number) { scene?.zoom(value); },
    rotate(degrees: number) { scene?.rotate(degrees); },
    capture(width: number, height: number, request: number) {
      if (!scene || generation !== request || imageryRequest || !notice.hidden ||
          scene.diagnostics().surface !== selectedSurface) throw Error('Loading');
      const ctx = output(width, height);
      const background = document.querySelector<HTMLCanvasElement>('#terrain-background');
      if (background) ctx.drawImage(background, 0, 0, width, height);
      scene.capture(ctx);
      return finish(ctx, true);
    },
    resetView() { scene?.resetView(); },
    diagnostics() {
      return scene && { ...scene.diagnostics(), background, animating: backdrop?.animating ?? false };
    },
    dispose,
  };
}
