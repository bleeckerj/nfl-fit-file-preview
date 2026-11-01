type Pending = { resolve: (value: { data: any }) => void; reject: (error: Error) => void; cleanup: () => void; type?: string };
type NativeChannel = { postMessage: (message: { id: string; url?: string; cancel?: boolean }) => void };
type ProtocolLibrary = { addProtocol: (name: string, handler: (request: { url: string; type?: string }, controller: AbortController) => Promise<any>) => void };

export function installMapResources(library: ProtocolLibrary, target: any = window) {
  const channel: NativeChannel | undefined = target.webkit?.messageHandlers?.mapResource;
  if (!channel) return (url: string) => url;
  const pending = new Map<string, Pending>();
  target.mapResources = { receive(id: string, payload: string | null, status: number, code: number) {
    const request = pending.get(id);
    if (!request) return;
    pending.delete(id); request.cleanup();
    if (code || status < 200 || status > 299 || payload === null) {
      const error = Object.assign(new Error('Map resource request failed'), { status });
      request.reject(error); return;
    }
    try {
      const bytes = Uint8Array.from(atob(payload), character => character.charCodeAt(0));
      const data = request.type === 'json' ? JSON.parse(new TextDecoder().decode(bytes))
        : request.type === 'string' ? new TextDecoder().decode(bytes) : bytes.buffer;
      request.resolve({ data });
    } catch { request.reject(new Error('Map resource response could not be decoded')); }
  } };
  library.addProtocol('fit-resource', (request, controller) => new Promise((resolve, reject) => {
    if (controller.signal.aborted) { reject(new DOMException('Aborted', 'AbortError')); return; }
    const id = crypto.randomUUID();
    const cancel = () => {
      pending.delete(id); cleanup();
      channel.postMessage({ id, cancel: true });
      reject(new DOMException('Aborted', 'AbortError'));
    };
    const timer = setTimeout(cancel, 35000);
    const cleanup = () => { clearTimeout(timer); controller.signal.removeEventListener('abort', cancel); };
    pending.set(id, { resolve, reject, cleanup, type: request.type });
    controller.signal.addEventListener('abort', cancel, { once: true });
    try { channel.postMessage({ id, url: decodeURIComponent(request.url.slice('fit-resource://'.length)) }); }
    catch { pending.delete(id); cleanup(); reject(new Error('Map resource helper is unavailable')); }
  }));
  return (url: string) => url.startsWith('https://') ? `fit-resource://${encodeURIComponent(url)}` : url;
}
