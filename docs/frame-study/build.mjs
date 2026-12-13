import { build } from 'esbuild';
import { copyFile, mkdir } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';

const here = fileURLToPath(new URL('.', import.meta.url));
const out = fileURLToPath(new URL('../../.build/FrameStudy/site/', import.meta.url));
await mkdir(out, { recursive: true });
await build({ entryPoints: [here + 'study.js'], bundle: true, format: 'esm',
  outdir: out, minify: true, legalComments: 'inline', logLevel: 'info' });
for (const name of ['index.html', 'study.css', 'checks.html']) await copyFile(here + name, out + name);
