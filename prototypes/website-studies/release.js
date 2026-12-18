// Use a single verified package for every design, both on the cover and in setup.
export const release = {
  version: '1.1',
  preview: 6,
  build: 11,
  sha256: 'd5dcd731d15bfbb84e7bab747f4b15159d83cbcfb7266c24f909a930ea849dc3'
}
export const version = release.version + '.0-preview.' + release.preview
export const file = 'FIT-Preview-' + version + '-universal.zip'
export const title = 'FIT Preview ' + release.version + ' Preview ' + release.preview + ' · Build ' + release.build
export const download = './FIT-Preview-for-Mac.zip'
export const publicDownload = 'https://github.com/bleeckerj/nfl-fit-file-preview/releases/download/v' + version + '/' + file
