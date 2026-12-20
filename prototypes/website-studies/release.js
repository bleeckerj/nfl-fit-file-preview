// Use a single verified package for every design, both on the cover and in setup.
export const release = {
  version: '1.1',
  preview: 7,
  build: 12,
  sha256: '965c57c4eb7323f0e81ef2becc66e6f43401ad72a07cf65933a4af53c0ca2344'
}
export const version = release.version + '.0-preview.' + release.preview
export const file = 'FIT-Preview-' + version + '-universal.dmg'
export const title = 'FIT Preview ' + release.version + ' Preview ' + release.preview + ' · Build ' + release.build
export const download = './FIT-Preview-for-Mac.dmg'
export const publicDownload = 'https://github.com/bleeckerj/nfl-fit-file-preview/releases/download/v' + version + '/' + file
