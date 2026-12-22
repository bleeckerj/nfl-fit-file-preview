// Section IDs also identify destinations when switching between designs.
export const sections = {
  top: 'FIT Preview',
  finder: 'Press Space',
  map: 'Explore the map',
  terrain: 'Look at that climb',
  chart: 'Follow your ride',
  export: 'Frame and save',
  browse: 'Browse your collection',
  setup: 'Getting started',
  origin: 'How it started',
  products: 'Other products',
  fargo: 'FargoFile',
  video: 'Overland Traces'
}

export const stories = {
  finder: {
    label:'Finder · Quick Look', title:'Press Space.',
    body:'Select a FIT, GPX, TCX or KML file in Finder. Press the spacebar to see the route. Use the arrow keys to look through the other files in the folder. Press Space again to close the preview.',
    photos:['coast','grind']
  },
  map: {
    label:'Maps', title:'Which way did you go?',
    body:'Drag the map to follow a turn. Scroll to get closer. Choose Fit Route to see the whole ride again, with north at the top.',
    detail:'Apple Maps, Relief and basic Terrain work without a key. For Blackbird and Satellite, you can get a free personal key from Mapbox. Mapbox calls it a public access token.',
    photos:['relief','coast','grind']
  },
  terrain: {
    label:'Terrain', title:'Look at that climb.',
    body:'Choose Terrain to see the ground beneath your route in three dimensions. Drag to turn the mountain, change the height and follow the switchbacks around the ridge.',
    detail:'Hold Shift while you drag to move across the terrain. Choose Reset View to return to the whole route.',
    photos:['mountain','relief']
  },
  chart: {
    label:'Ride data', title:'Where was the steep bit?',
    body:'Move along the elevation profile and a marker follows your position on the map. Click to pin a reading. If your file includes power or heart rate, you can look at those traces at the same point in the ride.',
    photos:['elevation','power','heart']
  },
  export: {
    label:'Frame & Save', title:'Save your preview as a PNG.',
    body:'Choose Frame & Save. Pick a frame, position the map and adjust the route line. Select the ride details you want below the map, then click Save PNG…',
    detail:'Choose 16:9, 5:4, 4:5 or 9:16. View applies those proportions to the map. Whole image fits the map and ride details together. Your original route file stays unchanged.',
    photos:['frame','print']
  },
  browse: {
    label:'On your Mac', title:'Find a ride by its shape.',
    body:'Turn on FIT Route Thumbnails to see the outline of each route in Finder, even offline. To keep a map open while you browse, choose Open with FIT Preview in Quick Look.',
    detail:'You can also open a route directly in FIT Preview and use Frame & Save in its own window.',
    photos:['browse']
  }
}

export const setup = [
  ['Install FIT Preview', 'Open the DMG and drag FIT Preview into Applications. Open FIT Preview from Applications.'],
  ['Turn on both extensions', 'Click Open Quick Look Settings. Turn on FIT Route Preview for the spacebar and FIT Route Thumbnails for file icons. Click Done. You can quit FIT Preview.'],
  ['Try a file', 'In Finder, select a route and press Space. If you see a list of extensions during setup, click the info button beside Quick Look or FIT Preview.']
]
export const questions = [
  ['Which files can I open?', 'FIT activities and courses, GPX tracks and routes, TCX v2 activities, and KML lines and named placemarks. GPX distance is approximate. Without GPS positions, FIT Preview shows the available activity details.'],
  ['What stays on my Mac?', 'FIT Preview reads your files and draws thumbnails on your Mac. Maps and terrain load over the network. Map providers receive requests for the area in view. Apple Maps, Relief and basic Terrain work without an account.'],
  ['Seeing only a file icon?', 'Open FIT Preview and choose Quick Look Settings. Check that FIT Route Preview is on. You can also find Quick Look in System Settings under General → Login Items & Extensions.'],
  ['Can’t open a ride or save a PNG?', 'If FIT Preview offers Open Files & Folders Settings, allow access to the affected folder or drive and click Try Again. You can also choose File → Open in FIT Preview or choose a different destination for your PNG.']
]
