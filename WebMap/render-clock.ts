type FrameCallback = (time: number) => void;
type FrameHost = Pick<Window, 'requestAnimationFrame' | 'cancelAnimationFrame' | 'setTimeout' | 'clearTimeout' | 'performance'>;

// Quick Look's remote view can remain offscreen to WebKit even while Finder displays it.
export function installRenderClock(host: FrameHost): () => void {
  const requestNative = host.requestAnimationFrame.bind(host);
  const cancelNative = host.cancelAnimationFrame.bind(host);
  let nextID = 0;
  const pending = new Map<number, () => void>();
  host.requestAnimationFrame = (callback: FrameCallback) => {
    const id = ++nextID;
    let nativeID = 0;
    let timerID = 0;
    const cancel = () => { cancelNative(nativeID); host.clearTimeout(timerID); pending.delete(id); };
    const finish = (time: number) => {
      if (!pending.has(id)) return;
      cancel();
      callback(time);
    };
    pending.set(id, cancel);
    nativeID = requestNative(finish);
    timerID = host.setTimeout(() => finish(host.performance.now()), 50);
    return id;
  };
  host.cancelAnimationFrame = id => pending.get(id)?.();
  return () => {
    for (const cancel of pending.values()) cancel();
    host.requestAnimationFrame = requestNative;
    host.cancelAnimationFrame = cancelNative;
  };
}
