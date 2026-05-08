import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

class ProductImageStorage {
  static final _picker = ImagePicker();
  static final _uuid = Uuid();

  static Future<String?> pickAndStoreImage() async {
    final x = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      imageQuality: 85,
    );
    if (x == null) return null;
    return copyToAppDir(x);
  }

  static Future<String> copyToAppDir(XFile picked) async {
    final dir = await getApplicationDocumentsDirectory();
    final sub = Directory(p.join(dir.path, 'product_images'));
    if (!await sub.exists()) {
      await sub.create(recursive: true);
    }
    var ext = p.extension(picked.path).toLowerCase();
    if (ext.isEmpty || ext.length > 5) {
      ext = '.jpg';
    }
    final name = '${_uuid.v4()}$ext';
    final destPath = p.join(sub.path, name);
    await File(picked.path).copy(destPath);
    return destPath;
  }

  static Future<void> deleteIfExists(String path) async {
    if (path.isEmpty || path.startsWith('http')) return;
    if (kIsWeb) return;
    try {
      final f = File(path);
      if (await f.exists()) {
        await f.delete();
      }
    } catch (_) {}
  }
}
