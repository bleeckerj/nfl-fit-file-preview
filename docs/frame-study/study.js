import { example } from './examples.js';
import { compose, facts } from './compose.js';
import { layout } from './layout.js';

const byId = id => document.getElementById(id);
const picture = byId('picture');
const stage = picture.parentElement;
const choices = Array.from(document.querySelectorAll('#ratios button'));
const fields = Array.from(document.querySelectorAll('#fields [type=checkbox]'));
const state = { ratio: '5:4', current: false, terrain: false, turn: 0 };
const pressed = (id, value) => byId(id).setAttribute('aria-pressed', value);
let ride, view, landscape;

function fit() {
  const padding = parseFloat(getComputedStyle(stage).padding) * 2;
  const factor = Math.min((stage.clientWidth - padding) / picture.width, (stage.clientHeight - padding) / picture.height);
  picture.style.width = picture.width * factor + 'px';
  picture.style.height = picture.height * factor + 'px';
}
new ResizeObserver(fit).observe(stage);

function render() {
  if (!view) return;
  const { current, terrain, ratio, turn } = state;
  const selected = state.fields = Object.fromEntries(fields.map(input => [input.id, input.checked]));
  state.metric = byId('units').value === 'metric';
  state.lockView = byId('target').value === 'view';
  state.name = byId('title').value;
  byId('title').disabled = !selected.name;
  const values = facts(ride, state.metric);
  fields.forEach(input => {
    const value = input.id === 'date' ? ride.date : values[input.id];
    if (!value) return;
    const label = input.parentElement;
    if (!label.querySelector('span')) label.append(document.createElement('span'));
    const span = label.querySelector('span');
    span.className = 'value';
    span.textContent = value;
  });
  byId('clear').textContent = fields.some(f => f.checked) ? 'Clear all' : 'Select all';
  pressed('current', current);
  pressed('proposed', !current);
  pressed('terrain', terrain);
  pressed('map', !terrain);
  byId('rotation').hidden = !terrain;
  byId('save').disabled = current;
  const { width, height } = layout(ratio, selected, state.lockView);
  byId('resolution').textContent = current ? '' : width + ' × ' + height + ' px';
  const buffer = document.createElement('canvas');
  for (const choice of choices) {
    const key = choice.textContent;
    choice.setAttribute('aria-pressed', key === ratio && !current);
    const active = key === ratio && !current;
    const source = active ? picture : buffer;
    const vh = compose(source, view, ride, state, key);
    const canvas = choice.querySelector('canvas');
    canvas.width = source.width / 6;
    canvas.height = source.height / 6;
    canvas.getContext('2d').drawImage(source, 0, 0, canvas.width, canvas.height);
    if (active) {
      byId('size').textContent = (terrain ? 'Terrain' : 'Map') + ' ' + width + ' × ' + vh + ' px';
    }
  }
  if (current) {
    picture.width = 1800;
    picture.height = 662;
    view.draw(picture.getContext('2d'), 1800, 662, turn);
    byId('size').textContent = '900 × 331 pt  ·  2.72:1';
  }
  picture.setAttribute('aria-label', [ride.name, terrain ? 'Terrain' : 'Map', byId('size').textContent].join(', '));
  byId('context').textContent = current
    ? 'Measured FIT map area in a 900 × 620 pt window with the chart visible and details closed. Select a ratio to return to Export.'
    : state.lockView
      ? 'The view stays at ' + ratio + '. Adding details makes the PNG taller.'
      : 'The PNG stays at ' + ratio + '. Adding details reduces the space for the view.';
  byId('status').textContent = current ? 'Select Export to save an image.' : 'Sample data only. The image saves locally.';
  fit();
}

function switchView(terrain) {
  view?.dispose();
  state.terrain = terrain;
  state.turn = 0;
  view = landscape(ride, terrain);
  render();
}

function changeRoute() {
  ride = example(byId('route').value === 'tall');
  byId('title').value = ride.name;
  switchView(state.terrain);
}

function edit() {
  state.current = false;
  render();
}

function save() {
  const filename = 'fit-preview-' + (state.terrain ? 'terrain-' : 'map-') + picture.width + 'x' + picture.height + '.png';
  picture.toBlob(blob => {
    if (!blob) {
      byId('status').textContent = 'Could not create the PNG.';
      return;
    }
    const link = document.createElement('a');
    link.href = URL.createObjectURL(blob);
    link.download = filename;
    link.click();
    byId('status').textContent = 'Download requested for ' + filename;
    setTimeout(() => URL.revokeObjectURL(link.href), 60000);
  }, 'image/png');
}

try {
  ({ landscape } = await import('./landscape.js'));
  changeRoute();
  byId('route').onchange = changeRoute;
  byId('map').onclick = () => switchView(false);
  byId('terrain').onclick = () => switchView(true);
  byId('current').onclick = () => { state.current = true; render(); };
  byId('proposed').onclick = edit;
  byId('units').onchange = edit;
  byId('target').onchange = edit;
  byId('fields').oninput = edit;
  byId('clear').onclick = () => {
    const all = fields.every(f => !f.checked);
    fields.forEach(f => { f.checked = all; });
    edit();
  };
  for (const choice of choices) {
    choice.onclick = () => { state.ratio = choice.textContent; edit(); };
  }
  for (const [id, step] of [['left', -1], ['reset', 0], ['right', 1]]) {
    byId(id).onclick = () => { state.turn = step ? state.turn + step * Math.PI / 12 : 0; render(); };
  }
  byId('save').onclick = save;
} catch (error) {
  picture.hidden = true;
  byId('error').hidden = false;
  byId('error').textContent = 'Unable to draw the study. ' + error.message;
  throw error;
}
