import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
  /// Upload path: user-media/users/{uid}/photo_X.jpg
  Future<String> uploadUserPhoto(File imageFile, String uid, int photoNumber) async {
    try {
      final fileName = 'photo_$photoNumber.jpg';
      final filePath = 'users/$uid/$fileName';

      final bytes = await imageFile.readAsBytes();

      final response = await _supabase.storage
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

  /// Delete image from Supabase
  Future<void> deleteImage(String imageUrl) async {
    try {
      // Convert full URL to path
      final bucketBase =
          _supabase.storage.from('user-media').getPublicUrl('');
      final path = imageUrl.replaceFirst(bucketBase, '');

      await _supabase.storage.from('user-media').remove([path]);
    } catch (_) {
      // ignore silently
    }
  }
}
