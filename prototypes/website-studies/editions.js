export const editions = {
  solar: { number:'01', name:'Solar Sort', title:"What’s in that FIT file?", intro:'Select a ride in Finder. Press the spacebar. There it is.', cover:'coast', feature:'map' },
  biscayne: { number:'03', name:'Biscayne Dispatch', title:'Take another look at that climb.', intro:'Select a ride in Finder and press Space. Tilt the map and follow the road up the mountain.', cover:'mountain', feature:'terrain' },
  copy: { number:'05', name:'Copy Shop', title:'Your ride. On paper.', intro:'Press Space on a route file in Finder. Frame your map, save a PNG and print it.', cover:'frame', feature:'export' },
  six: { number:'06', name:'Six Colors', title:'Remember that ride?', intro:'Select the file in Finder and press the spacebar. FIT Preview shows you where you went, how far you rode and how much you climbed.', cover:'relief', feature:'chart' }
}
export const ids = Object.keys(editions)
export const defaultDesign = ids[0]
