// Use a single verified package for every design, both on the cover and in setup.
export const release = {
  version: '1.2',
  number: 2,
  build: 16,
  sha256: '9733441e770cf03e92db99c4c82ddad8248598cb2be85c077a97c55e877e2121'
}
export const version = release.version + '.0-release.' + release.number
export const file = 'FIT-Preview-' + version + '-universal.dmg'
export const title = 'FIT Preview ' + release.version + ' Release ' + release.number + ' · Build ' + release.build
export const download = './FIT-Preview-for-Mac.dmg'
export const publicDownload = 'https://github.com/bleeckerj/nfl-fit-file-preview/releases/download/v' + version + '/' + file
