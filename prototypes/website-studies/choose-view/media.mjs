import { execFileSync } from 'node:child_process'
import { mkdtemp, rm } from 'node:fs/promises'
import { tmpdir } from 'node:os'
import { join } from 'node:path'

// Keep the recording's original video stream. Five sheets cover its 8.7-second tilt.
export async function prepareMedia(source, out) {
  const temp = await mkdtemp(join(tmpdir(), 'fit-tilt-'))
  const run = (tool, args) => execFileSync(tool, args, {stdio:'inherit'})
  try {
    run('ffmpeg', ['-v','error','-y','-i',source,'-map_metadata','-1','-an','-c:v','copy',
      '-movflags','+faststart',out+'recording.mp4','-vf','fps=7,tile=3x4','-frames:v','5',
      '-compression_level','1',join(temp,'sheet-%d.png'),'-frames:v','1',join(temp,'first.png')])
    for (let i = 1; i <= 5; i++) {
      run('cwebp', ['-quiet','-mt','-q','80',join(temp,`sheet-${i}.png`),'-o',out+`tilt-${i}.webp`])
    }
    run('cwebp', ['-quiet','-q','82',join(temp,'first.png'),'-o',out+'first.webp'])
  } finally {
    await rm(temp, {recursive:true, force:true})
  }
}
