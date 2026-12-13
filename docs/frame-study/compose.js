import { layout } from './layout.js';

function label(ctx, value, x, y, size, color, bold = false, align = 'left', max = Infinity) {
  ctx.textAlign = align;
  ctx.fillStyle = color;
  ctx.font = (bold ? '600 ' : '500 ') + size + 'px -apple-system, BlinkMacSystemFont, sans-serif';
  let display = value;
  while (display.length && ctx.measureText(display).width > max) {
    display = [...display].slice(0, -2).join('') + '…';
  }
  ctx.fillText(display, x, y);
}

function profile(ctx, ride, left, top, width, height, altitude) {
  const data = ride.points.map(p => p.z);
  const min = Math.min(...data), max = Math.max(...data);
  const right = left + width;
  const ink = '#9eaeb7';
  for (const [y, z] of [[top + 5, max], [top + height - 2, min]]) {
    label(ctx, altitude(z), right, y + 6, 18, ink, false, 'right');
    ctx.fillStyle = '#354149';
    ctx.fillRect(left, y, width - 109, 1.5);
  }
  const span = width - 109;
  ctx.beginPath();
  for (const point of ride.points) {
    ctx.lineTo(left + point.distance / ride.distance * span,
      top + 5 + (max - point.z) / Math.max(1, max - min) * (height - 7));
  }
  ctx.strokeStyle = '#53e0ff';
  ctx.lineWidth = 3;
  ctx.stroke();
  ctx.lineTo(left + span, top + height);
  ctx.lineTo(left, top + height);
  ctx.fillStyle = '#53e0ff33';
  ctx.fill();
}

export function facts(ride, metric) {
  const altitude = value => Math.round(value * (metric ? 1 : 3.28084)).toLocaleString('en-US') + (metric ? ' m' : ' ft');
  return {
    distance: (ride.distance / (metric ? 1000 : 1609.344)).toFixed(1) + (metric ? ' km' : ' mi'),
    elapsed: ride.elapsed, ascent: altitude(ride.ascent), descent: altitude(ride.descent), altitude,
  };
}

export function compose(canvas, view, ride, state, ratio) {
  const { fields, turn, metric, name } = state;
  const { width, height, unit, viewHeight, stats, title, graph, beside } = layout(ratio, fields, state.lockView);
  canvas.width = width;
  canvas.height = height;
  const ctx = canvas.getContext('2d');
  view.draw(ctx, width, viewHeight, turn);
  const values = facts(ride, metric);
  ctx.translate(0, viewHeight);
  ctx.scale(unit, unit);
  ctx.fillStyle = '#10161b';
  ctx.fillRect(0, 0, 1200, height / unit);
  const text = '#ffffff', gray = '#afbbc3';
  let top = 18;
  if (title) {
    if (fields.name) label(ctx, name.trim() || ride.name, 36, top + 35, 38, text, true, 'left', fields.date ? 870 : 1128);
    if (fields.date) label(ctx, ride.date, fields.name ? 1164 : 36, top + 32, 25, gray, false, fields.name ? 'right' : 'left');
    top += 56;
  }
  const space = beside ? 656 : 1128;
  stats.forEach((key, i) => {
    const x = 36 + space / stats.length * i;
    label(ctx, key === 'elapsed' ? 'ELAPSED' : key.toUpperCase(), x, top + 22, 18, gray, true);
    label(ctx, values[key], x, top + 63, beside ? 32 : 36, text, true);
  });
  if (graph) {
    if (beside) profile(ctx, ride, 715, top + 5, 449, 64, values.altitude);
    else profile(ctx, ride, 36, top + (stats.length ? 94 : 10), 1128, 86, values.altitude);
  }
  return viewHeight;
}
