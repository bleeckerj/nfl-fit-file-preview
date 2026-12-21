// Use a single verified package for every design, both on the cover and in setup.
export const release = {
  version: '1.1',
  preview: 9,
  build: 14,
  sha256: '66f829f36f11fe4dc820f4bcbf9930daa5902576f0f19e4df30a0cd2d6d77bf2'
}
export const version = release.version + '.0-preview.' + release.preview
export const file = 'FIT-Preview-' + version + '-universal.dmg'
export const title = 'FIT Preview ' + release.version + ' Preview ' + release.preview + ' · Build ' + release.build
export const download = './FIT-Preview-for-Mac.dmg'
export const publicDownload = 'https://github.com/bleeckerj/nfl-fit-file-preview/releases/download/v' + version + '/' + file
