import 'dart:typed_data';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

/// Stores journal attachments under the authenticated user's private path.
///
/// Only object paths are stored in Firestore. The app reads image bytes through
/// the authenticated Storage SDK instead of persisting tokenized download URLs.
class JournalImageStorageService {
  JournalImageStorageService._();

  static final JournalImageStorageService instance =
      JournalImageStorageService._();

  static const int maxImageBytes = 5 * 1024 * 1024;

  FirebaseStorage? _storage;

  FirebaseStorage get _instance {
    if (_storage != null) return _storage!;

    final options = Firebase.app().options;
    final configuredBucket = options.storageBucket;
    final bucket = configuredBucket == null || configuredBucket.isEmpty
        ? 'gs://${options.projectId}.firebasestorage.app'
        : configuredBucket.startsWith('gs://')
        ? configuredBucket
        : 'gs://$configuredBucket';

    _storage = FirebaseStorage.instanceFor(bucket: bucket);
    return _storage!;
  }

  /// Points this service at the local Storage emulator before first use.
  Future<void> useStorageEmulator(String host, int port) {
    return _instance.useStorageEmulator(host, port);
  }

  /// Maps supported image extensions to their MIME types.
  static String contentTypeForFileName(String fileName) {
    final extension = fileName.split('.').last.toLowerCase();
    switch (extension) {
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'heic':
        return 'image/heic';
      case 'heif':
        return 'image/heif';
      default:
        throw const FormatException(
          'Choose a JPG, PNG, WebP, HEIC, or HEIF image.',
        );
    }
  }

  /// Validates an image before it is read into memory or uploaded.
  static void validateImage(String fileName, int byteLength) {
    contentTypeForFileName(fileName);
    if (byteLength <= 0) {
      throw const FormatException('The selected image is empty.');
    }
    if (byteLength > maxImageBytes) {
      throw const FormatException('Images must be 5 MB or smaller.');
    }
  }

  /// Uploads one image and reports progress as a value from 0.0 to 1.0.
  Future<String> uploadJournalImage({
    required String uid,
    required String entryId,
    required XFile image,
    void Function(double progress)? onProgress,
  }) async {
    if (!RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(uid) ||
        !RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(entryId)) {
      throw ArgumentError('Invalid user or journal entry identifier.');
    }

    final contentType = contentTypeForFileName(image.name);
    final bytes = await image.readAsBytes();
    validateImage(image.name, bytes.length);

    final extension = image.name.split('.').last.toLowerCase();
    final fileName = '${DateTime.now().microsecondsSinceEpoch}.$extension';
    final path = 'users/$uid/journal/$entryId/$fileName';
    final task = _instance
        .ref(path)
        .putData(bytes, SettableMetadata(contentType: contentType));

    final subscription = task.snapshotEvents.listen(
      (snapshot) {
        if (snapshot.totalBytes > 0) {
          onProgress?.call(snapshot.bytesTransferred / snapshot.totalBytes);
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        // Awaiting the UploadTask below propagates the original upload error.
      },
    );

    try {
      await task;
      onProgress?.call(1);
      return path;
    } finally {
      await subscription.cancel();
    }
  }

  /// Downloads an image using the current user's authenticated Storage access.
  Future<Uint8List> downloadJournalImage(String path) async {
    _validateOwnedPath(path);
    final bytes = await _instance.ref(path).getData(maxImageBytes);
    if (bytes == null || bytes.isEmpty) {
      throw StateError('The journal image could not be downloaded.');
    }
    return bytes;
  }

  /// Deletes an image after its Firestore reference has been updated/removed.
  Future<void> deleteJournalImage(String path) async {
    _validateOwnedPath(path);
    try {
      await _instance.ref(path).delete();
    } on FirebaseException catch (error) {
      if (error.code != 'object-not-found') rethrow;
    }
  }

  void _validateOwnedPath(String path) {
    if (!path.startsWith('users/') || path.contains('..')) {
      throw ArgumentError('Invalid journal image path.');
    }
  }
}
