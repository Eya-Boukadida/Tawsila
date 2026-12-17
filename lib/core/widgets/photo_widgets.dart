import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../utils/photo_picker.dart';

/// Affiche une photo issue d'un data URI compressé (`data:image/...;base64,...`)
/// ou d'une URL HTTPS, avec repli propre en cas d'absence ou d'erreur.
class PhotoImage extends StatelessWidget {
  const PhotoImage({
    super.key,
    required this.source,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.radius = 16,
    this.fallback,
  });

  final String? source;
  final double? width;
  final double? height;
  final BoxFit fit;
  final double radius;
  final Widget? fallback;

  @override
  Widget build(BuildContext context) {
    final s = (source ?? '').trim();
    Widget child;
    final bytes = PhotoPicker.decodeDataUri(s);
    if (bytes != null) {
      child = Image.memory(
        bytes,
        width: width,
        height: height,
        fit: fit,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => fallback ?? _defaultFallback(context),
      );
    } else if (s.startsWith('http://') || s.startsWith('https://')) {
      child = Image.network(
        s,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, _, _) => fallback ?? _defaultFallback(context),
      );
    } else {
      child = fallback ?? _defaultFallback(context);
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(width: width, height: height, child: child),
    );
  }

  Widget _defaultFallback(BuildContext context) => Container(
    width: width,
    height: height,
    color: AppColors.surfaceSubtleOf(context),
    alignment: Alignment.center,
    child: Icon(
      Icons.directions_car_rounded,
      size: 36,
      color: AppColors.mutedOf(context),
    ),
  );
}
