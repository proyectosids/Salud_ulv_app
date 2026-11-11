import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

class SvgColorAsset extends StatefulWidget {
  final String assetPath;
  final Color? color;
  final double size;
  final String originalColor;

  const SvgColorAsset({
    super.key,
    required this.assetPath,
    this.color,
    this.size = 100,
    this.originalColor = '#6c63ff',
  });

  @override
  State<SvgColorAsset> createState() => _SvgColorAssetState();
}

class _SvgColorAssetState extends State<SvgColorAsset> {
  late Future<String> _svgFuture;

  @override
  void initState() {
    super.initState();
    _loadSvg();
  }

  @override
  void didUpdateWidget(covariant SvgColorAsset oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.assetPath != widget.assetPath) {
      _loadSvg();
    }
  }

  void _loadSvg() {
    _svgFuture = rootBundle.loadString(widget.assetPath);
  }

  String _replaceColor(String svg) {
    if (widget.color == null) return svg;

    final colorHex =
        '#${widget.color!.value.toRadixString(16).substring(2)}';

    return svg.replaceAll(
      RegExp(
        RegExp.escape(widget.originalColor),
        caseSensitive: false,
      ),
      colorHex,
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: _svgFuture,
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return SizedBox(
            width: widget.size,
            height: widget.size,
          );
        }

        if (snapshot.hasError) {
          return SizedBox(
            width: widget.size,
            height: widget.size,
          );
        }

        return SvgPicture.string(
          _replaceColor(snapshot.data!),
          width: widget.size,
          height: widget.size,
          fit: BoxFit.contain,
        );
      },
    );
  }
}