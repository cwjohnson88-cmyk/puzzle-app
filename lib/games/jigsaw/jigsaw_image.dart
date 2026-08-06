import 'dart:io';

import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';

/// §8's image pipeline, in order: bake in EXIF rotation, downscale, cache a
/// thumbnail, strip metadata.
class ImportedImage {
  final String imagePath;
  final String thumbnailPath;
  final int width;
  final int height;

  const ImportedImage({
    required this.imagePath,
    required this.thumbnailPath,
    required this.width,
    required this.height,
  });

  double get aspect => width / height;
}

abstract final class JigsawImages {
  /// Longest edge after downscaling. Phones get less because a 3072px texture
  /// per puzzle is a lot of memory to hold while also holding 400 pieces.
  static const int maxEdgePhone = 2048;
  static const int maxEdgeDesktop = 3072;

  static Future<Directory> _puzzleDir() async {
    final root = await getApplicationSupportDirectory();
    final dir = Directory('${root.path}/jigsaw');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    return dir;
  }

  /// Reads [sourcePath], normalises it, and writes a processed copy plus a
  /// thumbnail into app storage.
  ///
  /// The processed copy is what the puzzle uses from then on: §8 requires never
  /// depending on the original staying in the photo library, because it will
  /// not.
  static Future<ImportedImage?> import(
    String sourcePath, {
    required String id,
    required bool desktop,
  }) async {
    final bytes = await File(sourcePath).readAsBytes();
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return null;

    // Bake the rotation in rather than relying on a display-time transform,
    // which is the difference between a puzzle that is sideways and one that
    // is not.
    final upright = img.bakeOrientation(decoded);

    final maxEdge = desktop ? maxEdgeDesktop : maxEdgePhone;
    final longest =
        upright.width > upright.height ? upright.width : upright.height;
    final scaled = longest > maxEdge
        ? img.copyResize(
            upright,
            width: upright.width >= upright.height ? maxEdge : null,
            height: upright.height > upright.width ? maxEdge : null,
            interpolation: img.Interpolation.average,
          )
        : upright;

    // Encoding to JPEG from raw pixels drops every EXIF block with it, so the
    // stored copy carries no GPS. Offline app, but there is no reason to keep
    // somebody's location in a puzzle.
    final dir = await _puzzleDir();
    final imagePath = '${dir.path}/$id.jpg';
    await File(imagePath).writeAsBytes(img.encodeJpg(scaled, quality: 88));

    final thumb = img.copyResize(
      scaled,
      width: scaled.width >= scaled.height ? 320 : null,
      height: scaled.height > scaled.width ? 320 : null,
      interpolation: img.Interpolation.average,
    );
    final thumbnailPath = '${dir.path}/$id-thumb.jpg';
    await File(thumbnailPath).writeAsBytes(img.encodeJpg(thumb, quality: 80));

    return ImportedImage(
      imagePath: imagePath,
      thumbnailPath: thumbnailPath,
      width: scaled.width,
      height: scaled.height,
    );
  }

  /// Removes both files for a puzzle. Called when the player deletes it.
  static Future<void> discard(String? imagePath, String? thumbnailPath) async {
    for (final path in [imagePath, thumbnailPath]) {
      if (path == null) continue;
      final file = File(path);
      if (file.existsSync()) {
        try {
          await file.delete();
        } catch (_) {
          // A locked or already-removed file is not worth failing a delete over.
        }
      }
    }
  }
}
