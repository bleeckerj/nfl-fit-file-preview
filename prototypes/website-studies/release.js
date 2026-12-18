// Use a single verified package for every design, both on the cover and in setup.
export const release = {
  version: '1.1',
  preview: 5,
  build: 10,
  sha256: 'f253b3a95d1918b8ace1a0f1ef2ce506ced69fbcfbe90457f32dc031a7d7ec4d'
}
export const version = release.version + '.0-preview.' + release.preview
export const file = 'FIT-Preview-' + version + '-signed-unnotarized.zip'
export const title = 'FIT Preview ' + release.version + ' Preview ' + release.preview + ' · Build ' + release.build
export const download = './FIT-Preview-for-Mac.zip'
