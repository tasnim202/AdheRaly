import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class MedicineImageStorage {
  MedicineImageStorage({ImagePicker? picker})
      : _picker = picker ?? ImagePicker();

  static const String _directoryName = 'medicine_images';
  final ImagePicker _picker;

  Future<String?> pickTemporaryImage() async {
    final XFile? image = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 88,
      requestFullMetadata: false,
    );
    return image?.path;
  }

  Future<String> storeImage({
    required String sourcePath,
    required String storageKey,
  }) async {
    final Directory directory = await _imageDirectory();
    await directory.create(recursive: true);
    final String safeKey = storageKey.replaceAll(
      RegExp('[^a-zA-Z0-9_-]'),
      '_',
    );
    final String sourceExtension = p.extension(sourcePath).toLowerCase();
    final String extension = sourceExtension.isEmpty ? '.jpg' : sourceExtension;
    final String fileName =
        '${safeKey}_${DateTime.now().toUtc().microsecondsSinceEpoch}$extension';
    final String destinationPath = p.join(directory.path, fileName);
    await File(sourcePath).copy(destinationPath);
    return destinationPath;
  }

  Future<void> deleteImage(String? imagePath) async {
    if (imagePath == null || imagePath.trim().isEmpty) {
      return;
    }
    final Directory directory = await _imageDirectory();
    final String normalizedDirectory = p.normalize(directory.absolute.path);
    final String normalizedImage = p.normalize(File(imagePath).absolute.path);
    if (!p.isWithin(normalizedDirectory, normalizedImage)) {
      return;
    }
    final File file = File(normalizedImage);
    if (await file.exists()) {
      await file.delete();
    }
  }

  Future<void> deleteAllImages() async {
    final Directory directory = await _imageDirectory();
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
  }

  Future<Directory> _imageDirectory() async {
    final Directory supportDirectory = await getApplicationSupportDirectory();
    return Directory(p.join(supportDirectory.path, 'adhera', _directoryName));
  }
}
