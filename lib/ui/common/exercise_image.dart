import 'dart:io';

import 'package:material_ui/material_ui.dart';

/// Renders an exercise image ref: `asset:<path>` or `file:<path>`.
class ExerciseImage extends StatelessWidget {
  const ExerciseImage(
    this.ref, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.cacheWidth,
  });

  final String ref;
  final double? width;
  final double? height;
  final BoxFit fit;

  /// Decode width in pixels; set for thumbnails to keep long lists smooth.
  final int? cacheWidth;

  @override
  Widget build(BuildContext context) {
    Widget broken(BuildContext c, Object e, StackTrace? s) => SizedBox(
          width: width,
          height: height,
          child: const Icon(Icons.image_not_supported),
        );
    if (ref.startsWith('asset:')) {
      return Image.asset(
        ref.substring(6),
        width: width,
        height: height,
        fit: fit,
        cacheWidth: cacheWidth,
        errorBuilder: broken,
      );
    }
    if (ref.startsWith('file:')) {
      return Image.file(
        File(ref.substring(5)),
        width: width,
        height: height,
        fit: fit,
        cacheWidth: cacheWidth,
        errorBuilder: broken,
      );
    }
    return broken(context, ref, null);
  }
}
