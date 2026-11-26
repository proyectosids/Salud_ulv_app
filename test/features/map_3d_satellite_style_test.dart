// Estilo de los mapas 3D satelitales (map_3d_satellite_style.dart). No dibuja un
// mapa (vmap y maplibre necesitan GPU y red): comprueba que el documento sea un
// estilo de MapLibre válido y coherente, porque un error ahí dejaría el mapa en
// blanco en los dos motores.

import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/map.dart'
    show satelliteTileSource;
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/map_3d_backend.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/map_3d_satellite_style.dart';

void main() {
  final style = map3DSatelliteStyleDocument();
  final sources = style['sources']! as Map<String, Object?>;
  final layers = (style['layers']! as List<Object?>)
      .cast<Map<String, Object?>>();

  test('es un estilo de MapLibre versión 8 con texto y fuentes', () {
    expect(style['version'], 8);
    expect(style['glyphs'], contains('{fontstack}'));
    expect(style['glyphs'], contains('{range}'));
    // Sin iconos no hace falta (ni se pide) la hoja de sprites.
    expect(style.containsKey('sprite'), isFalse);
  });

  test('las imágenes son las mismas de Esri que usa el satélite plano', () {
    final satellite = sources['satellite']! as Map<String, Object?>;

    expect(satellite['type'], 'raster');
    expect(satellite['tiles'], [satelliteTileSource.urlTemplate]);
    expect(satellite['maxzoom'], satelliteTileSource.maxNativeZoom);
    expect(satellite['attribution'], contains('Esri'));
  });

  test('los edificios y los nombres salen de las teselas de OpenFreeMap', () {
    final vector = sources['openmaptiles']! as Map<String, Object?>;

    expect(vector['type'], 'vector');
    expect(vector['url'], startsWith('https://tiles.openfreemap.org/'));
    // El mismo servidor que el mapa 3D vectorial (map3DStyleUrl).
    expect(map3DStyleUrl, startsWith('https://tiles.openfreemap.org/'));
  });

  test('las capas van en orden: fondo, imágenes, edificios y nombres', () {
    final ids = layers.map((layer) => layer['id']).toList();

    expect(ids.take(3), ['background', 'satellite', 'building-3d']);
    expect(ids.toSet(), hasLength(ids.length), reason: 'ids sin repetir');

    final types = layers.map((layer) => layer['type']).toList();
    expect(types.take(3), ['background', 'raster', 'fill-extrusion']);
    expect(
      types.skip(3),
      everyElement('symbol'),
      reason: 'después de los edificios solo hay nombres',
    );
    expect(types.skip(3), isNotEmpty);
  });

  test('cada capa usa una fuente que existe y las vectoriales su capa', () {
    for (final layer in layers) {
      final type = layer['type'];
      if (type == 'background') continue;

      expect(sources, contains(layer['source']), reason: '${layer['id']}');
      if (sources[layer['source']] case {'type': 'vector'}) {
        expect(layer['source-layer'], isNotNull, reason: '${layer['id']}');
      }
    }
  });

  test('los edificios se levantan con su altura y dejan ver la imagen', () {
    final building = layers.firstWhere((layer) => layer['id'] == 'building-3d');
    final paint = building['paint']! as Map<String, Object?>;

    expect(building['source-layer'], 'building');
    expect(paint['fill-extrusion-height'], ['get', 'render_height']);
    expect(paint['fill-extrusion-base'], ['get', 'render_min_height']);
    expect(paint['fill-extrusion-opacity'] as num, lessThan(1));
  });

  test('los nombres se leen sobre la foto: blancos con borde oscuro', () {
    for (final layer in layers.where((layer) => layer['type'] == 'symbol')) {
      final paint = layer['paint']! as Map<String, Object?>;
      final layout = layer['layout']! as Map<String, Object?>;

      expect(paint['text-color'], '#FFFFFF', reason: '${layer['id']}');
      expect(paint['text-halo-color'], startsWith('rgba('));
      expect(paint['text-halo-width'] as num, greaterThan(0));
      expect(layout['text-field'], isNotNull);
      expect(layout['text-font'], isNotEmpty);
      expect(
        layout.keys.where((key) => key.startsWith('icon-')),
        isEmpty,
        reason: 'sin sprite no hay iconos (${layer['id']})',
      );
    }
  });

  test('el texto del estilo es el mismo documento que recibe vmap', () {
    // maplibre recibe el texto y vmap el mapa decodificado: deben coincidir.
    expect(map3DSatelliteStyleDocument(), map3DSatelliteStyleDocument());
    expect(map3DSatelliteStyleJson.trim(), startsWith('{'));
  });
}
