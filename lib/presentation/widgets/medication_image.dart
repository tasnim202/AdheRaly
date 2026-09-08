import 'dart:io';

import 'package:flutter/material.dart';

class MedicationImage extends StatelessWidget {
  const MedicationImage({
    required this.imageFile,
    required this.userImagePath,
    required this.placeholderBuilder,
    this.fit = BoxFit.contain,
    this.excludeFromSemantics = false,
    super.key,
  });

  final String imageFile;
  final String? userImagePath;
  final WidgetBuilder placeholderBuilder;
  final BoxFit fit;
  final bool excludeFromSemantics;

  bool get _hasAssetImage =>
      imageFile != 'not_applicable' && !imageFile.startsWith('pending/');

  @override
  Widget build(BuildContext context) {
    final String? localPath = userImagePath?.trim();
    if (localPath != null && localPath.isNotEmpty) {
      return Image.file(
        File(localPath),
        fit: fit,
        excludeFromSemantics: excludeFromSemantics,
        errorBuilder: (_, __, ___) => _assetOrPlaceholder(context),
      );
    }
    return _assetOrPlaceholder(context);
  }

  Widget _assetOrPlaceholder(BuildContext context) {
    if (!_hasAssetImage) {
      return placeholderBuilder(context);
    }
    return Image.asset(
      'assets/catalog/$imageFile',
      fit: fit,
      excludeFromSemantics: excludeFromSemantics,
      errorBuilder: (_, __, ___) => placeholderBuilder(context),
    );
  }
}
