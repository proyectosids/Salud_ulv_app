// MAPAS 3D SATELITALES · estilo (archivo nuevo)
//
// Estilo de MapLibre (versión 8) que usan los mapas 3D con imágenes de
// satélite: "3D · Vmap satélite", "3D · Vmap relieve satélite" y
// "3D · MapLibre satélite". Los dos motores lo leen igual (vmap como mapa
// decodificado, maplibre como texto), así que se ve lo mismo en los dos.
//
// De abajo hacia arriba dibuja:
//  1. un fondo oscuro (solo se ve mientras llegan las imágenes);
//  2. las imágenes de satélite de Esri World Imagery, la MISMA fuente que usa el
//     mapa plano "Satélite" (maxzoom 19; más cerca se agranda la última);
//  3. los edificios en 3D de OpenFreeMap (capa `building`), con algo de
//     transparencia para que se siga viendo la imagen debajo;
//  4. los nombres de calles y de lugares (capas `transportation_name` y
//     `place`), en blanco con borde oscuro para que se lean sobre la foto.
//
// Las capas de nombres salen del estilo "liberty" de OpenFreeMap (mismas
// expresiones, filtros, fuentes y zooms) con los colores cambiados y sin los
// iconos (por eso no lleva `sprite`). Las teselas vectoriales y las fuentes de
// texto son las mismas que ya usa el 3D plano (OpenFreeMap, sin clave).
//
// La atribución de Esri va en la fuente `satellite`; la de OpenFreeMap /
// OpenMapTiles / OpenStreetMap la entrega la propia fuente vectorial. Los dos
// motores muestran ambas.

import 'dart:convert';

const String map3DSatelliteStyleJson = r'''
{
 "version": 8,
 "name": "Satelital 3D",
 "sources": {
  "satellite": {
   "type": "raster",
   "tiles": [
    "https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}"
   ],
   "tileSize": 256,
   "maxzoom": 19,
   "attribution": "Tiles © Esri"
  },
  "openmaptiles": {
   "type": "vector",
   "url": "https://tiles.openfreemap.org/planet"
  }
 },
 "glyphs": "https://tiles.openfreemap.org/fonts/{fontstack}/{range}.pbf",
 "layers": [
  {
   "id": "background",
   "type": "background",
   "paint": {
    "background-color": "#10202e"
   }
  },
  {
   "id": "satellite",
   "type": "raster",
   "source": "satellite"
  },
  {
   "id": "building-3d",
   "type": "fill-extrusion",
   "source": "openmaptiles",
   "source-layer": "building",
   "minzoom": 14,
   "filter": [
    "!",
    [
     "has",
     "hide_3d"
    ]
   ],
   "paint": {
    "fill-extrusion-base": [
     "get",
     "render_min_height"
    ],
    "fill-extrusion-height": [
     "get",
     "render_height"
    ],
    "fill-extrusion-color": "#f4f0e8",
    "fill-extrusion-opacity": 0.72
   }
  },
  {
   "id": "sat-highway-name-major",
   "type": "symbol",
   "source": "openmaptiles",
   "source-layer": "transportation_name",
   "layout": {
    "symbol-placement": "line",
    "text-field": [
     "case",
     [
      "has",
      "name:nonlatin"
     ],
     [
      "concat",
      [
       "get",
       "name:latin"
      ],
      " ",
      [
       "get",
       "name:nonlatin"
      ]
     ],
     [
      "coalesce",
      [
       "get",
       "name_en"
      ],
      [
       "get",
       "name"
      ]
     ]
    ],
    "text-font": [
     "Noto Sans Regular"
    ],
    "text-rotation-alignment": "map",
    "text-size": [
     "interpolate",
     [
      "linear"
     ],
     [
      "zoom"
     ],
     13,
     12,
     14,
     13
    ]
   },
   "paint": {
    "text-color": "#FFFFFF",
    "text-halo-color": "rgba(0,0,0,0.85)",
    "text-halo-width": 1.6,
    "text-halo-blur": 0.5
   },
   "minzoom": 12.2,
   "filter": [
    "match",
    [
     "get",
     "class"
    ],
    [
     "primary",
     "secondary",
     "tertiary",
     "trunk"
    ],
    true,
    false
   ]
  },
  {
   "id": "sat-highway-name-minor",
   "type": "symbol",
   "source": "openmaptiles",
   "source-layer": "transportation_name",
   "layout": {
    "symbol-placement": "line",
    "text-field": [
     "case",
     [
      "has",
      "name:nonlatin"
     ],
     [
      "concat",
      [
       "get",
       "name:latin"
      ],
      " ",
      [
       "get",
       "name:nonlatin"
      ]
     ],
     [
      "coalesce",
      [
       "get",
       "name_en"
      ],
      [
       "get",
       "name"
      ]
     ]
    ],
    "text-font": [
     "Noto Sans Regular"
    ],
    "text-rotation-alignment": "map",
    "text-size": [
     "interpolate",
     [
      "linear"
     ],
     [
      "zoom"
     ],
     13,
     12,
     14,
     13
    ]
   },
   "paint": {
    "text-color": "#FFFFFF",
    "text-halo-color": "rgba(0,0,0,0.85)",
    "text-halo-width": 1.6,
    "text-halo-blur": 0.5
   },
   "minzoom": 15,
   "filter": [
    "all",
    [
     "match",
     [
      "geometry-type"
     ],
     [
      "LineString",
      "MultiLineString"
     ],
     true,
     false
    ],
    [
     "match",
     [
      "get",
      "class"
     ],
     [
      "minor",
      "service",
      "track"
     ],
     true,
     false
    ]
   ]
  },
  {
   "id": "sat-label_other",
   "type": "symbol",
   "source": "openmaptiles",
   "source-layer": "place",
   "layout": {
    "text-field": [
     "case",
     [
      "has",
      "name:nonlatin"
     ],
     [
      "concat",
      [
       "get",
       "name:latin"
      ],
      "\n",
      [
       "get",
       "name:nonlatin"
      ]
     ],
     [
      "coalesce",
      [
       "get",
       "name_en"
      ],
      [
       "get",
       "name"
      ]
     ]
    ],
    "text-font": [
     "Noto Sans Italic"
    ],
    "text-letter-spacing": 0.1,
    "text-max-width": 9,
    "text-size": [
     "interpolate",
     [
      "linear"
     ],
     [
      "zoom"
     ],
     8,
     9,
     12,
     10
    ],
    "text-transform": "uppercase"
   },
   "paint": {
    "text-color": "#FFFFFF",
    "text-halo-color": "rgba(0,0,0,0.85)",
    "text-halo-width": 1.6,
    "text-halo-blur": 0.5
   },
   "minzoom": 8,
   "filter": [
    "match",
    [
     "get",
     "class"
    ],
    [
     "city",
     "continent",
     "country",
     "state",
     "town",
     "village"
    ],
    false,
    true
   ]
  },
  {
   "id": "sat-label_village",
   "type": "symbol",
   "source": "openmaptiles",
   "source-layer": "place",
   "layout": {
    "text-anchor": "bottom",
    "text-field": [
     "case",
     [
      "has",
      "name:nonlatin"
     ],
     [
      "concat",
      [
       "get",
       "name:latin"
      ],
      "\n",
      [
       "get",
       "name:nonlatin"
      ]
     ],
     [
      "coalesce",
      [
       "get",
       "name_en"
      ],
      [
       "get",
       "name"
      ]
     ]
    ],
    "text-font": [
     "Noto Sans Regular"
    ],
    "text-max-width": 8,
    "text-size": [
     "interpolate",
     [
      "exponential",
      1.2
     ],
     [
      "zoom"
     ],
     7,
     10,
     11,
     12
    ]
   },
   "paint": {
    "text-color": "#FFFFFF",
    "text-halo-color": "rgba(0,0,0,0.85)",
    "text-halo-width": 1.6,
    "text-halo-blur": 0.5
   },
   "minzoom": 9,
   "filter": [
    "==",
    [
     "get",
     "class"
    ],
    "village"
   ]
  },
  {
   "id": "sat-label_town",
   "type": "symbol",
   "source": "openmaptiles",
   "source-layer": "place",
   "layout": {
    "text-anchor": "bottom",
    "text-field": [
     "case",
     [
      "has",
      "name:nonlatin"
     ],
     [
      "concat",
      [
       "get",
       "name:latin"
      ],
      "\n",
      [
       "get",
       "name:nonlatin"
      ]
     ],
     [
      "coalesce",
      [
       "get",
       "name_en"
      ],
      [
       "get",
       "name"
      ]
     ]
    ],
    "text-font": [
     "Noto Sans Regular"
    ],
    "text-max-width": 8,
    "text-size": [
     "interpolate",
     [
      "exponential",
      1.2
     ],
     [
      "zoom"
     ],
     7,
     12,
     11,
     14
    ]
   },
   "paint": {
    "text-color": "#FFFFFF",
    "text-halo-color": "rgba(0,0,0,0.85)",
    "text-halo-width": 1.6,
    "text-halo-blur": 0.5
   },
   "minzoom": 6,
   "filter": [
    "==",
    [
     "get",
     "class"
    ],
    "town"
   ]
  },
  {
   "id": "sat-label_city",
   "type": "symbol",
   "source": "openmaptiles",
   "source-layer": "place",
   "layout": {
    "text-anchor": "bottom",
    "text-field": [
     "case",
     [
      "has",
      "name:nonlatin"
     ],
     [
      "concat",
      [
       "get",
       "name:latin"
      ],
      "\n",
      [
       "get",
       "name:nonlatin"
      ]
     ],
     [
      "coalesce",
      [
       "get",
       "name_en"
      ],
      [
       "get",
       "name"
      ]
     ]
    ],
    "text-font": [
     "Noto Sans Regular"
    ],
    "text-max-width": 8,
    "text-offset": [
     0,
     -0.1
    ],
    "text-size": [
     "interpolate",
     [
      "exponential",
      1.2
     ],
     [
      "zoom"
     ],
     4,
     11,
     7,
     13,
     11,
     18
    ]
   },
   "paint": {
    "text-color": "#FFFFFF",
    "text-halo-color": "rgba(0,0,0,0.85)",
    "text-halo-width": 1.6,
    "text-halo-blur": 0.5
   },
   "minzoom": 3,
   "filter": [
    "all",
    [
     "==",
     [
      "get",
      "class"
     ],
     "city"
    ],
    [
     "!=",
     [
      "get",
      "capital"
     ],
     2
    ]
   ]
  }
 ]
}''';

/// El estilo decodificado (vmap lo recibe como mapa, no como texto).
Map<String, Object?> map3DSatelliteStyleDocument() =>
    jsonDecode(map3DSatelliteStyleJson) as Map<String, Object?>;
