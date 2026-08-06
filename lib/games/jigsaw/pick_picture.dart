import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart' as picker;

/// Where a jigsaw picture comes from.
///
/// On Android this deliberately does NOT use image_picker's gallery path.
/// image_picker fires ACTION_GET_CONTENT with no chooser, so Android sends it to
/// the default handler — measured on a Samsung A42, that is the Files browser,
/// which drops the player into a folder tree instead of their photos. The
/// platform channel in MainActivity wraps the same intent in a chooser, so the
/// row of apps appears and the player picks Gallery, Photos, Files or whatever
/// else they use.
///
/// Every other platform keeps image_picker, which already opens the right thing.
abstract final class PickPicture {
  static const MethodChannel _channel = MethodChannel('puzzle_app/pick_image');

  static bool get _isAndroid => !kIsWeb && Platform.isAndroid;

  /// Returns a path to the chosen picture, or null if the player backed out.
  static Future<String?> fromGallery() async {
    if (_isAndroid) {
      return _channel.invokeMethod<String>('pickImage');
    }
    final picked =
        await picker.ImagePicker().pickImage(source: picker.ImageSource.gallery);
    return picked?.path;
  }

  static Future<String?> fromCamera() async {
    final picked =
        await picker.ImagePicker().pickImage(source: picker.ImageSource.camera);
    return picked?.path;
  }

  /// Removes the scratch copy the chooser left behind.
  ///
  /// The import pipeline has already written its own processed copy into app
  /// storage by this point, so this is just tidying the cache.
  static Future<void> discardScratch(String path) async {
    if (!_isAndroid) return;
    final file = File(path);
    try {
      if (file.existsSync()) await file.delete();
    } catch (_) {
      // A file we cannot delete is not worth failing an import over.
    }
  }
}
