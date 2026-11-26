import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

// Crédito de los mapas 3D (archivo nuevo).
//
// Los datos de los mapas 3D exigen mostrar su crédito (OpenStreetMap,
// OpenMapTiles, Esri, Mapzen / AWS Terrain...). Escrito completo ocupaba una
// franja grande sobre el mapa, así que ahora se ve solo un botón "i" pequeño:
// al tocarlo se muestra el crédito y al volver a tocarlo se oculta. Los
// enlaces del crédito se pueden tocar. Es el mismo comportamiento del crédito
// del mapa plano (flutter_map).
//
// Lo usan los dos motores 3D (vmap y maplibre); cada uno le pasa los créditos
// de sus fuentes y quién lo coloca en la esquina.

/// Botón "i" que muestra u oculta el crédito del mapa.
///
/// No coloca nada en el mapa: quien lo usa lo pone en una esquina (con un
/// `Align` o el equivalente de su motor). Solo recibe toques el propio botón y
/// el recuadro del texto; el resto del mapa sigue recibiendo gestos.
class Map3DAttribution extends StatefulWidget {
  const Map3DAttribution({
    super.key,
    required this.attributions,
    this.initiallyExpanded = false,
  });

  /// Créditos de las fuentes del mapa. Cada uno puede traer HTML con enlaces
  /// (`<a href="...">texto</a>`), tal como los entregan los motores.
  final List<String> attributions;

  /// Por defecto el crédito empieza oculto: solo se ve el botón "i".
  final bool initiallyExpanded;

  /// Tamaño del texto del crédito.
  static const double fontSize = 10;

  /// Lado del botón "i".
  static const double buttonSize = 26;

  @override
  State<Map3DAttribution> createState() => _Map3DAttributionState();
}

class _Map3DAttributionState extends State<Map3DAttribution> {
  late bool _expanded = widget.initiallyExpanded;

  static const Color _background = Color(0xE6FFFFFF);
  static const Color _foreground = Color(0xFF333333);

  void _toggle() => setState(() => _expanded = !_expanded);

  /// Créditos sin repetir ni vacíos, en el orden recibido.
  List<String> get _unique => {
    for (final attribution in widget.attributions) attribution.trim(),
  }.where((attribution) => attribution.isNotEmpty).toList();

  @override
  Widget build(BuildContext context) {
    final items = _unique;
    if (items.isEmpty) return const SizedBox.shrink();

    final maxTextWidth = (MediaQuery.sizeOf(context).width * 0.75).clamp(
      120.0,
      340.0,
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: _background,
        borderRadius: BorderRadius.circular(Map3DAttribution.buttonSize / 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (_expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 4, 0, 4),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxTextWidth),
                child: Wrap(
                  spacing: 4,
                  runSpacing: 2,
                  children: [
                    for (final attribution in items)
                      for (final segment in parseAttributionHtml(attribution))
                        _AttributionSegmentText(segment),
                  ],
                ),
              ),
            ),
          Semantics(
            button: true,
            expanded: _expanded,
            label: 'Créditos del mapa',
            // La acción va en este nodo: al excluir la semántica interna, el
            // toque del GestureDetector no llegaría a los lectores de pantalla.
            onTap: _toggle,
            excludeSemantics: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _toggle,
              child: SizedBox.square(
                dimension: Map3DAttribution.buttonSize,
                child: Icon(
                  _expanded ? Icons.close_rounded : Icons.info_outline_rounded,
                  size: 16,
                  color: _foreground,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Un pedazo del crédito: texto suelto o un enlace.
@immutable
class AttributionSegment {
  const AttributionSegment(this.text, [this.link]);

  final String text;

  /// Dirección web si es un enlace; null si es texto suelto.
  final Uri? link;

  @override
  bool operator ==(Object other) =>
      other is AttributionSegment && other.text == text && other.link == link;

  @override
  int get hashCode => Object.hash(text, link);

  @override
  String toString() => 'AttributionSegment($text${link == null ? '' : ', $link'})';
}

final RegExp _linkTag = RegExp(
  r'''<a\s[^>]*?href\s*=\s*["']([^"']+)["'][^>]*>(.*?)</a>''',
  caseSensitive: false,
  dotAll: true,
);
final RegExp _anyTag = RegExp('<[^>]*>');

String _decodeEntities(String text) => text
    .replaceAll('&copy;', '©')
    .replaceAll('&nbsp;', ' ')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&#39;', "'")
    .replaceAll('&amp;', '&');

String _clean(String html) =>
    _decodeEntities(html.replaceAll(_anyTag, '')).trim();

/// Separa un crédito en HTML en texto suelto y enlaces. Solo se aceptan
/// enlaces http y https; cualquier otra etiqueta se descarta y queda su texto.
@visibleForTesting
List<AttributionSegment> parseAttributionHtml(String html) {
  final segments = <AttributionSegment>[];

  void addText(String raw) {
    final text = _clean(raw);
    if (text.isNotEmpty) segments.add(AttributionSegment(text));
  }

  var cursor = 0;
  for (final match in _linkTag.allMatches(html)) {
    addText(html.substring(cursor, match.start));

    final text = _clean(match.group(2) ?? '');
    final uri = Uri.tryParse(_decodeEntities(match.group(1) ?? '').trim());
    final safe = uri != null && (uri.scheme == 'https' || uri.scheme == 'http');
    if (text.isNotEmpty) {
      segments.add(AttributionSegment(text, safe ? uri : null));
    }
    cursor = match.end;
  }
  addText(html.substring(cursor));

  return segments;
}

class _AttributionSegmentText extends StatelessWidget {
  const _AttributionSegmentText(this.segment);

  final AttributionSegment segment;

  @override
  Widget build(BuildContext context) {
    final link = segment.link;

    final text = Text(
      segment.text,
      style: TextStyle(
        // Sin heredar: el mapa no siempre está bajo un tema de texto, y así
        // el crédito se ve igual en los dos motores.
        inherit: false,
        fontSize: Map3DAttribution.fontSize,
        height: 1.2,
        color: const Color(0xFF333333),
        decoration: link == null ? TextDecoration.none : TextDecoration.underline,
      ),
    );

    if (link == null) return text;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () async {
        try {
          await launchUrl(link, mode: LaunchMode.externalApplication);
        } catch (error) {
          // Un enlace que no abre nunca debe tumbar el mapa.
          debugPrint('crédito del mapa: no se pudo abrir $link ($error)');
        }
      },
      child: text,
    );
  }
}
