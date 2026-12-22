// Use a single verified package for every design, both on the cover and in setup.
export const release = {
  version: '1.1',
  preview: 10,
  build: 15,
  sha256: 'd1335693a153d034011655979a01b54966c7e98481ab0053f26b9ceb3296021b'
}
export const version = release.version + '.0-preview.' + release.preview
export const file = 'FIT-Preview-' + version + '-universal.dmg'
export const title = 'FIT Preview ' + release.version + ' Preview ' + release.preview + ' · Build ' + release.build
export const download = './FIT-Preview-for-Mac.dmg'
export const publicDownload = 'https://github.com/bleeckerj/nfl-fit-file-preview/releases/download/v' + version + '/' + file
