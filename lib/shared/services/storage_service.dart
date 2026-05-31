import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

/// Service for handling Supabase Storage operations
class StorageService {
  static final StorageService _instance = StorageService._internal();
  factory StorageService() => _instance;
  StorageService._internal();

  final _supabase = Supabase.instance.client;
  final ImagePicker _imagePicker = ImagePicker();

  /// Pick image from gallery
  Future<File?> pickImageFromGallery() async {
    try {
      final XFile? image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1920,
        maxHeight: 1920,
      );
      if (image == null) return null;
      return File(image.path);
    } catch (e) {
      throw Exception('Failed to pick image: ${e.toString()}');
    }
  }

  /// Pick image from camera
  Future<File?> pickImageFromCamera() async {
    try {
      final XFile? image = await _imagePicker.pickImage(
        source: ImageSource.camera,
        imageQuality: 85,
        maxWidth: 1920,
        maxHeight: 1920,
      );
      if (image == null) return null;
      return File(image.path);
    } catch (e) {
      throw Exception('Failed to capture image: ${e.toString()}');
    }
  }

  /// Upload user photo to Supabase
  /// Upload path: user-media/users/{uid}/{uuid}.jpg
  Future<String> uploadUserPhoto(File imageFile, String uid) async {
    try {
      final fileName = '${const Uuid().v4()}.jpg';
      final filePath = 'users/$uid/$fileName';

      final bytes = await imageFile.readAsBytes();

      await _supabase.storage
          .from('user-media')
          .uploadBinary(
            filePath,
            bytes,
            fileOptions: const FileOptions(contentType: 'image/jpeg'),
          );

      /// Get Public URL
      final url =
          _supabase.storage.from('user-media').getPublicUrl(filePath);

      if (url.isEmpty) {
        throw Exception("Upload successful but URL is empty");
      }

      return url;
    } catch (e) {
      throw Exception('Failed to upload image: ${e.toString()}');
    }
  }

  /// Resolves a public URL to a bucket-relative storage path.
  String? _storagePathFromPublicUrl(String imageUrl) {
    final trimmed = imageUrl.trim();
    if (trimmed.isEmpty) return null;

    final uri = Uri.tryParse(trimmed.split('?').first);
    if (uri != null) {
      const marker = '/user-media/';
      final idx = uri.path.indexOf(marker);
      if (idx >= 0) {
        return Uri.decodeComponent(uri.path.substring(idx + marker.length));
      }
    }

    final bucketBase =
        _supabase.storage.from('user-media').getPublicUrl('');
    if (trimmed.startsWith(bucketBase)) {
      return Uri.decodeComponent(trimmed.substring(bucketBase.length));
    }
    return null;
  }

  /// Delete image from Supabase Storage by public URL.
  Future<void> deleteImage(String imageUrl) async {
    final path = _storagePathFromPublicUrl(imageUrl);
    if (path == null || path.isEmpty) {
      throw Exception('Invalid image URL — cannot resolve storage path');
    }

    try {
      await _supabase.storage.from('user-media').remove([path]);
    } catch (e) {
      throw Exception('Failed to delete image: ${e.toString()}');
    }
  }
}
