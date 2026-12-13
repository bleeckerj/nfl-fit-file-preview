import { drawClouds, drawStars } from './terrain-sky';

export type TerrainBackground = 'clouds' | 'stars' | 'void';

export class TerrainBackdrop {
  private readonly context: CanvasRenderingContext2D | null;
  private readonly motion = matchMedia('(prefers-reduced-motion: reduce)');
  private readonly observer = new ResizeObserver(() => this.refresh());
  private timer = 0;
  private frame = 0;
  private seconds = 0;
  private lastTick = 0;
  private disposed = false;

  constructor(private readonly canvas: HTMLCanvasElement, private choice: TerrainBackground, private active: boolean) {
    this.context = canvas.getContext('2d', { alpha: false });
    this.motion.addEventListener('change', this.refresh);
    this.observer.observe(canvas);
    this.refresh();
  }

  setBackground(choice: TerrainBackground) {
    if (this.choice === choice) return;
    this.choice = choice;
    this.seconds = 0;
    this.refresh();
  }

  setActive(active: boolean) {
    if (this.active === active) return;
    this.active = active;
    this.refresh();
  }

  private stop() {
    clearTimeout(this.timer);
    cancelAnimationFrame(this.frame);
    this.timer = this.frame = 0;
  }

  private refresh = () => {
    this.stop();
    if (this.disposed) return;
    const { canvas } = this;
    canvas.hidden = !this.context;
    if (canvas.hidden || !canvas.clientWidth || !canvas.clientHeight) return;
    if (canvas.width !== canvas.clientWidth) canvas.width = canvas.clientWidth;
    if (canvas.height !== canvas.clientHeight) canvas.height = canvas.clientHeight;
    this.lastTick = performance.now();
    this.draw();
  };

  private draw = () => {
    if (!this.context || this.disposed) return;
    const now = performance.now();
    this.seconds += (now - this.lastTick) / 1000;
    this.lastTick = now;
    if (this.choice === 'clouds') drawClouds(this.context, this.seconds);
    else if (this.choice === 'stars') drawStars(this.context, this.seconds);
    else {
      this.context.fillStyle = '#090b0e';
      this.context.fillRect(0, 0, this.canvas.width, this.canvas.height);
      return;
    }

    // Limit sky updates while retaining Quick Look's fallback frame clock.
    if (this.active && !this.motion.matches) {
      this.timer = window.setTimeout(() => {
        this.timer = 0;
        this.frame = requestAnimationFrame(this.draw);
      }, this.choice === 'clouds' ? 90 : 150);
    }
  };

  get animating() { return !!(this.timer || this.frame); }

  dispose() {
    this.disposed = true;
    this.stop();
    this.motion.removeEventListener('change', this.refresh);
    this.observer.disconnect();
    this.canvas.hidden = true;
  }
}
