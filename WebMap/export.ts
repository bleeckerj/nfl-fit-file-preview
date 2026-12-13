import type { Map, Marker } from 'maplibre-gl';

export function output(width: number, height: number) {
  if (![width, height].every(value => Number.isInteger(value) && value > 0 && value <= 2400)) throw Error('Size');
  const canvas = document.createElement('canvas');
  canvas.width = width;
  canvas.height = height;
  const ctx = canvas.getContext('2d')!;
  ctx.fillStyle = '#090b0e';
  ctx.fillRect(0, 0, width, height);
  return ctx;
}

async function symbol(svg: SVGSVGElement) {
  const img = new Image();
  img.src = 'data:image/svg+xml;charset=utf-8,' + encodeURIComponent(new XMLSerializer().serializeToString(svg));
  await img.decode();
  return img;
}

export async function finish(ctx: CanvasRenderingContext2D, terrain: boolean) {
  const { width, height } = ctx.canvas;
  const credit = document.querySelector(terrain ? '.terrain-credit' : '.maplibregl-ctrl-attrib-inner');
  const logo = document.querySelector<SVGSVGElement>(terrain ? '#terrain-provider-logo:not([hidden]) svg' : '#map .mapbox-logo svg');
  if (logo) {
    const image = await symbol(logo);
    const ratio = logo.getBoundingClientRect();
    const h = 180 * ratio.height / ratio.width;
    ctx.drawImage(image, 20, height - h - 16, 180, h);
  }
  const text = (credit as HTMLElement)?.innerText.replace(/\s+/g, ' ').trim();
  if (text) {
    ctx.font = '22px system-ui';
    const limit = width - (logo ? 250 : 48);
    const span = Math.min(limit, ctx.measureText(text).width);
    ctx.fillStyle = '#090b0ed9';
    ctx.fillRect(width - span - 36, height - 51, span + 24, 39);
    ctx.fillStyle = '#fff';
    ctx.textAlign = 'right';
    ctx.fillText(text, width - 24, height - 24, limit);
  }
  return ctx.canvas.toDataURL('image/png').split(',')[1];
}

export async function captureMap(map: Map, markers: Marker[], width: number, height: number, valid: () => boolean) {
  const ctx = output(width, height);
  const ratio = map.getPixelRatio();
  const canvas = map.getCanvas();
  const box = canvas.getBoundingClientRect();
  const pins = await Promise.all(markers.map(async marker => {
    const svg = marker.getElement().querySelector('svg')!;
    return { image: await symbol(svg), svg };
  }));
  if (!valid() || map.isMoving()) throw Error('Loading');
  try {
    await new Promise<void>((resolve, reject) => {
      const end = (error?: Error) => {
        clearTimeout(timer);
        map.off('render', render);
        if (error) reject(error); else resolve();
      };
      const render = () => {
        if (!valid() || map.isMoving()) return end(Error('Changed'));
        if (!map.loaded() || !map.areTilesLoaded()) return;
        ctx.drawImage(canvas, 0, 0, width, height);
        end();
      };
      const timer = setTimeout(() => end(Error('Loading')), 12000);
      map.on('render', render);
      map.setPixelRatio(width / box.width);
      map.triggerRepaint();
    });
    const scale = width / box.width;
    for (const { image, svg } of pins) {
      const rect = svg.getBoundingClientRect();
      ctx.drawImage(image, (rect.left - box.left) * scale, (rect.top - box.top) * scale,
        rect.width * scale, rect.height * scale);
    }
    return await finish(ctx, false);
  } finally {
    if (canvas.isConnected) map.setPixelRatio(ratio);
  }
}
