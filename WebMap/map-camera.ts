import type { Map, LngLatLike } from 'maplibre-gl';

export const MAX_PITCH = 60;
const DEGREES_PER_PIXEL = 0.25;

export function installRouteCamera(map: Map, onPitch: (pitch: number) => void) {
  const canvas = map.getCanvas();
  let anchor: LngLatLike | null = null;
  let drag: { x: number; y: number; rotate: boolean } | undefined;
  const updateTilt = (pitch: number) => {
    const value = Math.max(0, Math.min(MAX_PITCH, pitch));
    if (map.getPitch() !== value) map.setPitch(value);
    onPitch(Math.round(value));
  };
  const end = () => {
    if (!drag) return;
    drag = undefined;
    if (!anchor) map.dragPan.enable();
  };
  const start = (event: MouseEvent) => {
    if (event.button !== 0 || (!anchor && !event.shiftKey && !event.metaKey)) return;
    event.preventDefault();
    drag = { x: event.clientX, y: event.clientY, rotate: !!anchor && !event.metaKey };
    map.dragPan.disable();
  };
  const move = (event: MouseEvent) => {
    if (!drag) return;
    const deltaX = drag.x - event.clientX;
    const deltaY = drag.y - event.clientY;
    drag.x = event.clientX;
    drag.y = event.clientY;
    if (drag.rotate && deltaX !== 0) map.setBearing(map.getBearing() + deltaX * DEGREES_PER_PIXEL);
    if (deltaY !== 0) updateTilt(map.getPitch() + deltaY * DEGREES_PER_PIXEL);
  };
  const reportPitch = () => onPitch(Math.round(map.getPitch()));
  canvas.addEventListener('mousedown', start, true);
  window.addEventListener('mousemove', move, true);
  window.addEventListener('mouseup', end, true);
  window.addEventListener('blur', end);
  map.on('pitchend', reportPitch);
  map.boxZoom.disable();

  return {
    tilt: updateTilt,
    rotate(delta: number) { map.setBearing(map.getBearing() + delta); },
    orbit(point: LngLatLike | null) {
      if (!point && !anchor) return;
      end();
      anchor = point;
      map.scrollZoom.disable();
      map.touchZoomRotate.disable();
      if (anchor) {
        map.stop().setCenter(anchor);
        map.dragPan.disable();
        map.doubleClickZoom.disable();
        map.keyboard.disable();
        map.scrollZoom.enable({ around: 'center' });
        map.touchZoomRotate.enable({ around: 'center' });
      } else {
        map.dragPan.enable();
        map.doubleClickZoom.enable();
        map.keyboard.enable();
        map.scrollZoom.enable();
        map.touchZoomRotate.enable();
      }
    },
    dispose() {
      canvas.removeEventListener('mousedown', start, true);
      window.removeEventListener('mousemove', move, true);
      window.removeEventListener('mouseup', end, true);
      window.removeEventListener('blur', end);
      map.off('pitchend', reportPitch);
    },
  };
}
