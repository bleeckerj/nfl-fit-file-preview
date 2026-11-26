# Third-party dependencies

FIT Preview uses Garmin's official FIT Swift SDK 21.217.0, under the [FIT Protocol License](https://github.com/garmin/fit-swift-sdk/blob/21.217.0/LICENSE.txt). The SDK depends on Apple Swift Collections, under the [Apache License 2.0 with Swift runtime library exception](https://github.com/apple/swift-collections/blob/main/LICENSE.txt).

Dependencies are fetched by Swift Package Manager. Their original license files remain in the package checkouts. The timestamp-expansion code follows the [Garmin FIT protocol specification](https://developer.garmin.com/fit/articles/fit-protocol/fit_protocol.html); it does not copy the OMATA Utility App parser.

MapLibre GL JS 6.10.0 is distributed under its [BSD 3-Clause license](https://github.com/maplibre/maplibre-gl-js/blob/v6.10.0/LICENSE.txt). Its runtime notices and dependency licenses are retained in the generated bundle's MapLibre-LICENSE.txt and dependency notice files. esbuild 0.28.1 is an MIT-licensed build dependency. MapLibre's JavaScript and worker are bundled locally; Node packages are pinned in package-lock.json.

The Blackbird and Satellite treatments follow the OVERLAND TRACES application sources. Satellite imagery remains subject to Mapbox's terms and attribution requirements. The unmodified Mapbox logo is bundled as application chrome. OpenFreeMap and Mapterhorn provide separate labels, buildings, and terrain with their attribution displayed in the map.

The Terrain view uses Three.js 0.186.0 under the MIT license. Its license is included in the app bundle with the other JavaScript dependency notices.
