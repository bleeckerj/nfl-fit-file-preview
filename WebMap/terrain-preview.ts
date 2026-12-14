import type { RoutePayload, TraceStroke } from './route';
import { loadTerrainGrid, paddedTerrainBounds, type TerrainBounds } from './terrain-data';
import type { TerrainSurface } from './terrain-ground';
import { loadTerrainImagery } from './terrain-imagery';
import { TerrainScene } from './terrain-scene';
import { loadTerrainPlaces, type TerrainPlace } from './terrain-places';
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
  const namesCredit = document.getElementById('terrain-names-credit')!;
  const logo = document.getElementById('terrain-provider-logo')!;
  logo.append((document.getElementById('mapbox-logo') as HTMLTemplateElement).content.cloneNode(true));
  let scene: TerrainScene | undefined;
  let backdrop: TerrainBackdrop | undefined;
  let background: TerrainBackground = 'clouds';
  let active = true;
  let controller: AbortController | undefined;
  let imageryRequest: AbortController | undefined;
  let namesRequest: AbortController | undefined;
  let namesReady: Promise<void> | undefined;
  let places: TerrainPlace[] | undefined;
  let showNames = true;
  let bounds: TerrainBounds | undefined;
  let selectedSurface: TerrainSurface = 'relief';
  let imageryEnabled = false;
  let generation = 0;
  let height = 1.5;
  let stroke: TraceStroke;
  let cursor: number[] | null = null;

  const dispose = () => {
    backdrop?.dispose();
    backdrop = undefined;
    controller?.abort();
    namesRequest?.abort();
    namesRequest = undefined;
    namesReady = undefined;
    places = undefined;
    namesCredit.hidden = true;
    imageryRequest?.abort();
    scene?.dispose();
    scene = undefined;
  };

  const showImageryCredit = (visible: boolean) => { imageryCredit.hidden = logo.hidden = !visible; };
  async function applyNames() {
    namesRequest?.abort();
    namesRequest = undefined;
    if (!scene || !bounds) return;
    if (showNames && !places) {
      const task = new AbortController();
      namesRequest = task;
      try {
        const loaded = await loadTerrainPlaces(bounds, load, task.signal);
        if (task.signal.aborted) return;
        if (loaded.length) places = loaded;
      } catch {
        // Terrain is still usable without the optional vector layer.
        if (task.signal.aborted) return;
      } finally {
        if (namesRequest === task) namesRequest = undefined;
      }
    }
    namesCredit.hidden = !showNames || !places?.length;
    scene.setPlaces(showNames && places ? places : []);
  }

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
    if (!imageryEnabled || style === 'relief') {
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
      const canvas = await loadTerrainImagery(bounds, load, task.signal);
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
    async display(route: RoutePayload, initialHeight: number, style: TerrainSurface, enabled: boolean,
      request: number, initialStroke: TraceStroke, initialBackground: TerrainBackground = 'clouds', isActive = true,
      initialNames = true) {
      dispose();
      showNames = initialNames;
      stroke = initialStroke;
      background = initialBackground;
      active = isActive;
      generation = request;
      height = initialHeight;
      selectedSurface = style;
      imageryEnabled = enabled;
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
        namesReady = applyNames();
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
    placeNames(visible: boolean) {
      showNames = visible;
      namesReady = applyNames();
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
    surface(style: TerrainSurface, enabled: boolean, request: number) {
      if (generation !== request) return;
      selectedSurface = style;
      imageryEnabled = enabled;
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
    async capture(width: number, height: number, request: number) {
      await namesReady;
      if (!scene || generation !== request || imageryRequest || namesRequest || !notice.hidden ||
          scene.diagnostics().surface !== selectedSurface) throw Error('Loading');
      const ctx = output(width, height);
      const background = document.querySelector<HTMLCanvasElement>('#terrain-background');
      if (background) ctx.drawImage(background, 0, 0, width, height);
      scene.capture(ctx);
      return finish(ctx, true);
    },
    resetView() { scene?.resetView(); },
    diagnostics() {
      return scene && { ...scene.diagnostics(), background, animating: backdrop?.animating ?? false,
        placeNames: showNames, namesLoading: !!namesRequest };
    },
    dispose,
  };
}
