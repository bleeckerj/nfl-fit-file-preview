import { execFileSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import { readFile } from 'node:fs/promises'
import { fileURLToPath } from 'node:url'
import { release, version, file } from './release.js'

const root = new URL('../../', import.meta.url)
const directory = new URL('releases/' + version + '/', root)
const read = name => readFile(new URL(name, directory))

export function verifyChecksum(data, sums) {
  const hash = createHash('sha256').update(data).digest('hex')
  if (hash !== release.sha256 || !sums.split(/\r?\n/).includes(hash + '  ' + file)) {
    throw Error('FIT Preview download checksum mismatch')
  }
}

export async function currentArchive() {
  const revision = (await read('SourceRevision.txt')).toString().trim()
  if (!/^[a-f0-9]{40}$/.test(revision)) throw Error('Invalid download revision')
  execFileSync('bash',['scripts/check-download-source.sh',revision],{cwd:root,stdio:'inherit'})
  const data = await read(file)
  verifyChecksum(data, (await read('SHA256SUMS.txt')).toString())
  if (file.endsWith('.dmg')) {
    execFileSync('bash', ['scripts/verify-dmg.sh', fileURLToPath(new URL(file, directory)),
      release.version, String(release.build)], { cwd: root, stdio: 'inherit' })
    console.log('Verified', file, 'from', revision)
    return data
  }
  const plist = execFileSync('unzip',['-p',fileURLToPath(new URL(file,directory)),'FIT Preview.app/Contents/Info.plist'])
  const info = key => execFileSync('plutil',['-extract',key,'raw','-o','-','-'],{input:plist,encoding:'utf8'}).trim()
  if (info('CFBundleVersion') !== String(release.build) || info('CFBundleShortVersionString') !== release.version) {
    throw Error('FIT Preview version or build mismatch')
  }
  console.log('Verified', file, 'from', revision)
  return data
}
