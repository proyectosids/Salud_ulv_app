// ============================================================
// COMPARTIR ACTIVIDAD (archivo nuevo)
// ============================================================
//
// Muestra la imagen de la actividad y permite cambiar el fondo (mapa, foto de
// la galería o predeterminada), compartirla o descargarla. Se abre:
//  • justo después de guardar ([showContinue]: botón "Continuar", que regresa
//    a la pantalla principal), y
//  • desde "Ruta recorrida" en las pantallas de progreso (con "atrás").
//
// CAMBIO (mapa de fondo y pantalla más simple): "Mapa" es una miniatura más y
// su tipo se elige con el mismo botón que en el seguimiento de ejercicio; la
// galería es la miniatura "+", descargar es un icono y "Continuar" un texto. Se
// quitó el interruptor de recorrido. Se abre siempre con una foto: la ubicación
// solo aparece si la persona elige "Mapa".

import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:salud_ulv_app/src/core/models/activity_summary.dart';
import 'package:salud_ulv_app/src/core/repositories/services/activity_image_service.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/share_activity_bloc/share_activity_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/share_activity_bloc/share_activity_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/share_activity_bloc/share_activity_state.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/map_preference_helpers.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/buttons.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/map.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/share_background_picker.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/share_activity_card.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/share_route_map.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/snackbar.dart';
import 'package:salud_ulv_app/src/features/services/activity_image_service.dart';

/// Crea el mapa de fondo; las pruebas lo sustituyen para no pedir teselas.
typedef ShareMapBuilder =
    Widget Function({
      required Key key,
      required List<LatLng> route,
      required MapStyle style,
      required VoidCallback onLoaded,
      required VoidCallback onError,
    });

Widget _routeMap({
  required Key key,
  required List<LatLng> route,
  required MapStyle style,
  required VoidCallback onLoaded,
  required VoidCallback onError,
}) => ShareRouteMap(
  key: key,
  route: route,
  style: style,
  onLoaded: onLoaded,
  onError: onError,
);

class ShareActivityPage extends StatelessWidget {
  const ShareActivityPage({
    super.key,
    required this.summary,
    this.showContinue = false,
    this.imageService = const ActivityImageService(),
    this.random,
    this.mapBuilder = _routeMap,
  });

  final ActivitySummary summary;

  /// Se abrió al guardar la actividad: en lugar de "atrás" hay "Continuar".
  final bool showContinue;

  final IActivityImageService imageService;

  /// Para que las pruebas fijen el fondo y la frase.
  final Random? random;

  final ShareMapBuilder mapBuilder;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ShareActivityBloc(
        imageService: imageService,
        random: random,
        mapStyle: preferredMapStyle(context),
      ),
      child: _ShareActivityView(
        summary: summary,
        showContinue: showContinue,
        mapBuilder: mapBuilder,
      ),
    );
  }
}

class _ShareActivityView extends StatefulWidget {
  const _ShareActivityView({
    required this.summary,
    required this.showContinue,
    required this.mapBuilder,
  });

  final ActivitySummary summary;
  final bool showContinue;
  final ShareMapBuilder mapBuilder;

  @override
  State<_ShareActivityView> createState() => _ShareActivityViewState();
}

/// Estado de carga del mapa de fondo.
enum _MapStatus { loading, ready, failed }

class _ShareActivityViewState extends State<_ShareActivityView> {
  // Ancho en píxeles de la imagen exportada (alto 1920).
  static const double _exportWidth = 1080;

  final GlobalKey _imageKey = GlobalKey();
  final GlobalKey _shareButtonKey = GlobalKey();

  ImageProvider? _background;

  // false mientras la foto se decodifica: exportar antes la dejaría en negro.
  bool _imageReady = false;
  bool _exporting = false;

  _MapStatus _mapStatus = _MapStatus.loading;

  // Cambia al reintentar, para crear el mapa de nuevo.
  int _mapAttempt = 0;

  static final List<MapStyle> _flatStyles = [
    for (final style in MapStyle.values)
      if (!style.is3D) style,
  ];

  @override
  void initState() {
    super.initState();
    if (!widget.showContinue) return;
    // La pantalla ya dice "Actividad guardada": el aviso de la pantalla de
    // actividades solo taparía los botones.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ScaffoldMessenger.of(context).removeCurrentSnackBar();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_background == null) {
      _prepare(context.read<ShareActivityBloc>().state);
    }
  }

  Future<void> _prepare(ShareActivityState state) async {
    final photo = state.selectedPhoto;
    final ImageProvider provider = photo != null
        ? MemoryImage(photo)
        : AssetImage(state.background);
    _background = provider;
    _imageReady = false;

    await Future.wait([
      for (final image in [
        provider,
        const AssetImage(ShareActivityCard.appLogo),
        const AssetImage(ShareActivityCard.universityLogo),
      ])
        precacheImage(
          image,
          context,
          onError: (error, _) =>
              debugPrint('No se pudo cargar la imagen: $error'),
        ),
    ]);
    if (!mounted || _background != provider) return;
    setState(() => _imageReady = true);
  }

  // Un mapa que ya no está (otro estilo u otro intento) no cambia nada.
  void _onMapStatus(Key key, _MapStatus status) {
    if (!mounted) return;
    final state = context.read<ShareActivityBloc>().state;
    if (!state.useMap || key != _mapKey(state)) return;
    setState(() => _mapStatus = status);
  }

  Key _mapKey(ShareActivityState state) =>
      ValueKey((state.mapStyle, _mapAttempt));

  void _retryMap() => setState(() {
    _mapAttempt++;
    _mapStatus = _MapStatus.loading;
  });

  Future<Uint8List?> _export() async {
    // Espera el cuadro con la imagen ya cargada.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return null;
    final boundary = _imageKey.currentContext?.findRenderObject();
    if (boundary is! RenderRepaintBoundary) return null;

    final image = await boundary.toImage(
      pixelRatio: _exportWidth / boundary.size.width,
    );
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data?.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  // iPad necesita saber de dónde sale el menú de compartir.
  Rect? _shareOrigin() {
    final box = _shareButtonKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  Future<void> _withImage(void Function(Uint8List png) action) async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final png = await _export();
      if (png == null) throw StateError('Sin imagen');
      if (mounted) action(png);
    } catch (error, stackTrace) {
      debugPrint('No se pudo crear la imagen: $error\n$stackTrace');
      if (mounted) {
        CustomSnackBar.showError(context, 'No se pudo crear la imagen');
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  void _share() => _withImage(
    (png) => context.read<ShareActivityBloc>().add(
      ShareActivityImageEvent(png, origin: _shareOrigin()),
    ),
  );

  void _download() => _withImage(
    (png) =>
        context.read<ShareActivityBloc>().add(DownloadActivityImageEvent(png)),
  );

  void _continue() => Navigator.of(context).popUntil((route) => route.isFirst);

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    final colors = context.colors;

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        elevation: 0,
        centerTitle: true,
        automaticallyImplyLeading: !widget.showContinue,
        title: CustomTextWidget(
          label: widget.showContinue
              ? 'Actividad guardada'
              : 'Compartir actividad',
          fontSize: context.fontsSize.headline,
          fontWeight: FontWeight.w800,
        ),
      ),
      body: SafeArea(
        child: MultiBlocListener(
          listeners: [
            BlocListener<ShareActivityBloc, ShareActivityState>(
              listenWhen: (previous, current) =>
                  previous.selectedPhoto != current.selectedPhoto ||
                  previous.background != current.background,
              listener: (_, state) {
                _prepare(state);
                setState(() {}); // dibuja la foto nueva mientras se carga
              },
            ),
            BlocListener<ShareActivityBloc, ShareActivityState>(
              listenWhen: (previous, current) =>
                  previous.useMap != current.useMap ||
                  previous.mapStyle != current.mapStyle,
              listener: (_, _) =>
                  setState(() => _mapStatus = _MapStatus.loading),
            ),
            BlocListener<ShareActivityBloc, ShareActivityState>(
              listenWhen: (previous, current) =>
                  previous.noticeId != current.noticeId,
              listener: (context, state) {
                final notice = state.notice!;
                if (notice.isError) {
                  CustomSnackBar.showError(context, notice.message);
                } else {
                  CustomSnackBar.showSuccess(context, notice.message);
                }
              },
            ),
          ],
          child: BlocBuilder<ShareActivityBloc, ShareActivityState>(
            builder: (context, state) {
              final busy = state.busy || _exporting;
              final mapReady = !state.useMap || _mapStatus == _MapStatus.ready;
              final enabled = _imageReady && mapReady && !busy;

              return Padding(
                padding: EdgeInsets.all(spacing.md),
                child: Column(
                  children: [
                    Expanded(child: _preview(context, state, busy)),
                    SizedBox(height: spacing.sm),
                    // Solo se bloquea mientras se exporta o se comparte, no
                    // mientras carga el fondo recién elegido.
                    IgnorePointer(
                      ignoring: busy,
                      child: _picker(context, state),
                    ),
                    SizedBox(height: spacing.sm),
                    IgnorePointer(
                      ignoring: !enabled,
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 150),
                        opacity: enabled ? 1 : 0.5,
                        child: Row(
                          children: [
                            Expanded(
                              child: SimpleButton(
                                key: _shareButtonKey,
                                label: 'Compartir',
                                fontWeight: FontWeight.w700,
                                sameColorAsBorder: true,
                                color: colors.secondary,
                                textColor: colors.textAlt,
                                fullWidth: true,
                                onPressed: _share,
                              ),
                            ),
                            SizedBox(width: spacing.sm),
                            IconButton.filledTonal(
                              tooltip: 'Descargar',
                              style: IconButton.styleFrom(
                                backgroundColor: colors.surface,
                                foregroundColor: colors.textPrimary,
                                fixedSize: const Size.square(52),
                              ),
                              onPressed: _download,
                              icon: const Icon(Icons.download_rounded),
                            ),
                          ],
                        ),
                      ),
                    ),
                    // Siempre disponible, aunque la imagen aún no cargue.
                    if (widget.showContinue)
                      TextButton(
                        onPressed: _continue,
                        child: CustomTextWidget(
                          label: 'Continuar',
                          fontSize: context.fontsSize.body,
                          fontWeight: FontWeight.w700,
                          color: colors.tertiary,
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _preview(BuildContext context, ShareActivityState state, bool busy) {
    final spacing = context.spacing;
    final mapKey = _mapKey(state);
    final mapFailed = state.useMap && _mapStatus == _MapStatus.failed;
    final loading =
        busy ||
        !_imageReady ||
        (state.useMap && _mapStatus == _MapStatus.loading);

    return Center(
      child: AspectRatio(
        aspectRatio: ShareActivityCard.size.aspectRatio,
        child: LayoutBuilder(
          builder: (context, constraints) => Stack(
            fit: StackFit.expand,
            children: [
              FittedBox(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(spacing.radiusLg + 4),
                  // Solo lo de dentro se exporta: sin las esquinas redondeadas
                  // de la vista previa ni el botón de tipo de mapa.
                  child: RepaintBoundary(
                    key: _imageKey,
                    child: ShareActivityCard(
                      summary: widget.summary,
                      background: _background!,
                      message: state.message,
                      map: state.useMap
                          ? widget.mapBuilder(
                              key: mapKey,
                              route: widget.summary.route,
                              style: state.mapStyle,
                              onLoaded: () =>
                                  _onMapStatus(mapKey, _MapStatus.ready),
                              onError: () =>
                                  _onMapStatus(mapKey, _MapStatus.failed),
                            )
                          : null,
                      mapCredit: mapStyleAttribution(state.mapStyle),
                    ),
                  ),
                ),
              ),
              if (loading && !mapFailed)
                const Center(child: CircularProgressIndicator()),
              if (mapFailed) Center(child: _mapError(context)),
              // El mismo botón que en el seguimiento de ejercicio, debajo del
              // logo de la universidad.
              if (state.useMap)
                Positioned(
                  top:
                      constraints.maxHeight *
                      84 /
                      ShareActivityCard.size.height,
                  right:
                      constraints.maxWidth * 10 / ShareActivityCard.size.width,
                  child: IgnorePointer(
                    ignoring: busy,
                    child: MapStyleButton(
                      selectedStyle: state.mapStyle,
                      styles: _flatStyles,
                      borderRadius: BorderRadius.circular(14),
                      glass: true,
                      onStyleChanged: (style) => context
                          .read<ShareActivityBloc>()
                          .add(ChangeShareMapStyleEvent(style)),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _mapError(BuildContext context) {
    final spacing = context.spacing;

    return Container(
      margin: EdgeInsets.all(spacing.md),
      padding: EdgeInsets.all(spacing.md),
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(spacing.radiusLg),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CustomTextWidget(
            label: 'No se pudo cargar el mapa. Revisa tu conexión.',
            fontSize: context.fontsSize.body,
            textAlign: TextAlign.center,
          ),
          TextButton(onPressed: _retryMap, child: const Text('Reintentar')),
        ],
      ),
    );
  }

  Widget _picker(BuildContext context, ShareActivityState state) {
    final bloc = context.read<ShareActivityBloc>();

    return ShareBackgroundPicker(
      selected: state.background,
      photo: state.photo,
      usingPhoto: state.usePhoto,
      usingMap: state.useMap,
      // Sin ruta registrada no hay mapa que mostrar.
      onMap: widget.summary.route.length >= 2
          ? () => bloc.add(const SelectShareMapEvent())
          : null,
      onPick: () => bloc.add(const PickShareBackgroundEvent()),
      onBackground: (background) =>
          bloc.add(SelectShareBackgroundEvent(background)),
      onPhoto: () => bloc.add(const SelectSharePhotoEvent()),
    );
  }
}
