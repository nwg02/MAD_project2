import 'package:flutter_test/flutter_test.dart';
import 'package:project2/services/journal_image_storage_service.dart';

void main() {
  group('JournalImageStorageService validation', () {
    test('accepts supported image formats', () {
      expect(
        JournalImageStorageService.contentTypeForFileName('photo.JPG'),
        'image/jpeg',
      );
      expect(
        JournalImageStorageService.contentTypeForFileName('photo.jpeg'),
        'image/jpeg',
      );
      expect(
        JournalImageStorageService.contentTypeForFileName('photo.png'),
        'image/png',
      );
      expect(
        JournalImageStorageService.contentTypeForFileName('photo.webp'),
        'image/webp',
      );
      expect(
        JournalImageStorageService.contentTypeForFileName('photo.heic'),
        'image/heic',
      );
    });

    test('rejects unsupported file extensions', () {
      expect(
        () => JournalImageStorageService.contentTypeForFileName('script.exe'),
        throwsFormatException,
      );
    });

    test('rejects empty and oversized files', () {
      expect(
        () => JournalImageStorageService.validateImage('photo.jpg', 0),
        throwsFormatException,
      );
      expect(
        () => JournalImageStorageService.validateImage(
          'photo.jpg',
          JournalImageStorageService.maxImageBytes + 1,
        ),
        throwsFormatException,
      );
    });

    test('accepts an image up to the 5 MB limit', () {
      expect(
        () => JournalImageStorageService.validateImage(
          'photo.png',
          JournalImageStorageService.maxImageBytes,
        ),
        returnsNormally,
      );
    });
  });
}
