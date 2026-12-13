// Each character is one square of the cloud, independent of display density.
const CLOUDS = [
  [
    '           ######',
    '         ##......##',
    '        #..........#',
    '        #..........#',
    '   #####............#',
    '  #.....#...........#  ####',
    ' #..................###....#',
    ' #.........................#',
    '  #.........................##',
    ' #............................#',
    '#......................+......#',
    '#........+............++.....+#',
    ' #+.....+++.........++..+++++#',
    '  #+++++...+++++++++..++#####',
    '   #####+++........+++##',
    '        ##############',
  ],
  [
    '       ####',
    '     ##....##',
    '    #........#',
    '   #..........###      ####',
    '   #.............#   ##....##',
    ' ##...............###........#',
    '#.............................##',
    '#...............................#',
    '#+...............+..............#',
    ' #++...........++..........+..++#',
    '  ##++++...++++..+++....+++.+##',
    '    ####+++####++...++++.####',
    '        ###    ##########',
  ],
  [
    '       #####',
    '      #.....#',
    '    ##.......##',
    '  ##...........#',
    ' #.............###',
    '#.................#',
    '#..............+..#',
    ' #++......+..++.+#',
    '   #++++++.++.+##',
    '    ###########',
  ],
];

const INK: Record<string, string> = { '#': '#183169', '.': '#ffffff', '+': '#a8e3ff' };

const SPRITES = CLOUDS.map(rows => ({
  width: Math.max(...rows.map(row => row.length)),
  height: rows.length,
  runs: rows.flatMap((line, y) => Array.from(line.matchAll(/#+|\.+|\++/g), run => ({
    x: run.index!, y, color: INK[run[0][0]], length: run[0].length,
  }))),
}));

// Horizontal offsets and heights are fractions of one repeating sky.
const LAYOUT = [
  { x: 0.08, y: 0.14, shape: 0 },
  { x: 0.26, y: 0.72, shape: 2 },
  { x: 0.46, y: 0.06, shape: 2 },
  { x: 0.68, y: 0.53, shape: 0 },
  { x: 0.79, y: 0.21, shape: 1 },
];
const SPEED = 8; // CSS pixels per second

export function drawClouds(ctx: CanvasRenderingContext2D, seconds: number) {
  const { width, height } = ctx.canvas;
  const minimum = width >= 340 && height >= 180 ? 2 : 1;
  const pixel = Math.max(minimum, Math.min(5, Math.round(Math.min(width / 280, height / 120))));
  const period = width;
  const drift = Math.floor(seconds * SPEED) % period;
  ctx.fillStyle = '#5c94fc';
  ctx.fillRect(0, 0, width, height);
  for (const cloud of LAYOUT) {
    const sprite = SPRITES[cloud.shape];
    const left = (Math.round(cloud.x * period) - drift + period) % period;
    const top = Math.round(cloud.y * (height - sprite.height * pixel));
    for (const x of [left - period, left]) {
      if (x >= width || x + sprite.width * pixel <= 0) continue;
      for (const run of sprite.runs) {
        ctx.fillStyle = run.color;
        ctx.fillRect(x + run.x * pixel, top + run.y * pixel, run.length * pixel, pixel);
      }
    }
  }
}

// Keep each star anchored as the preview grows. Only the twinkle phase changes.
function scatter(seed: number) {
  const n = Math.sin(seed) * 43758.5453;
  return n - Math.floor(n);
}

export function drawStars(ctx: CanvasRenderingContext2D, seconds: number) {
  const { width, height } = ctx.canvas;
  ctx.fillStyle = '#060d29';
  ctx.fillRect(0, 0, width, height);
  const cell = 45;
  for (let row = 0; row * cell < height; row++) {
    for (let col = 0; col * cell < width; col++) {
      const seed = 13 + row * 7919 + col * 37;
      if (scatter(seed) < 0.29) continue;
      const x = col * cell + 5 + Math.floor(scatter(seed + 1) * (cell - 10));
      const y = row * cell + 5 + Math.floor(scatter(seed + 2) * (cell - 10));
      const size = scatter(seed + 3);
      const cycle = 7 + scatter(seed + 4) * 7;
      const phase = (seconds + scatter(seed + 5) * cycle) % cycle;
      const flash = Math.abs(phase - 0.6);
      const blue = scatter(seed + 6) < 0.25;
      ctx.fillStyle = flash < 0.36 ? '#ffffff' : blue ? '#9ac7ff' : size < 0.4 ? '#a9b4dd' : '#e5edff';
      const dot = size < 0.62 ? 1 : 2;
      ctx.fillRect(x, y, dot, dot);
      if (size > 0.96 || (flash < 0.45 && size > 0.84)) {
        const ray = flash < 0.22 ? 4 : 2;
        ctx.fillRect(x - ray, y, 2 + 2 * ray, 2);
        ctx.fillRect(x, y - ray, 2, 2 + 2 * ray);
      }
    }
  }
}
