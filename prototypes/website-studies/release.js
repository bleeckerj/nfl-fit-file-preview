// Use a single verified package for every design, both on the cover and in setup.
export const release = {
  version: '1.1',
  preview: 4,
  build: 9,
  sha256: 'a662ba9cb934657f24ea2e233ff5c4f9aa0308f2b82a1a1e9dbcafd5a872a105'
}
export const version = release.version + '.0-preview.' + release.preview
export const file = 'FIT-Preview-' + version + '-signed-unnotarized.zip'
export const title = 'FIT Preview ' + release.version + ' Preview ' + release.preview + ' · Build ' + release.build
export const download = './FIT-Preview-for-Mac.zip'
