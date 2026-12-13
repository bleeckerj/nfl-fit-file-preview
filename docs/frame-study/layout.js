export const frames = {
  '16:9': [2400, 1350], '5:4': [2400, 1920], '4:5': [1920, 2400],
};

export function layout(ratio, fields, lockView = false) {
  const [width, target] = frames[ratio];
  const unit = width / 1200;
  const title = fields.name || fields.date;
  const stats = ['distance', 'elapsed', 'ascent', 'descent'].filter(key => fields[key]);
  const graph = fields.graph;
  const beside = ratio === '16:9' && graph && stats.length > 0;
  const band = title || stats.length || graph
    ? (36 + (title ? 56 : 0) + (stats.length ? 82 : 0) + (graph && !beside ? 112 : 0)) : 0;
  const footer = Math.round(unit * band);
  const height = lockView ? target + footer : target;
  const viewHeight = height - footer;
  return { width, height, unit, stats, title, graph, beside, viewHeight };
}
