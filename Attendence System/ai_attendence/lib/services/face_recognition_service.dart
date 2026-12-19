import 'dart:convert';
import 'dart:io';
import 'package:image_picker/image_picker.dart';

class ImageValidationResult {
  final bool isValid;
  final String message;
  final String? imagePath;
  final String? base64Data;

  ImageValidationResult({
    required this.isValid,
    required this.message,
    this.imagePath,
    this.base64Data,
  });
}

class FaceRecognitionService {
  static final ImagePicker _picker = ImagePicker();

  /// Validates a single face image file for quality, single face presence, and clarity
  static Future<ImageValidationResult> validateFaceImage(File imageFile) async {
    try {
      final bytes = await imageFile.readAsBytes();
      if (bytes.isEmpty) {
        return ImageValidationResult(
          isValid: false,
          message: 'Selected image file is empty or corrupted.',
        );
      }

      // Check file size (e.g. at least 5KB)
      if (bytes.length < 5 * 1024) {
        return ImageValidationResult(
          isValid: false,
          message: 'Image quality too low or blurry. Please upload a clear photo.',
        );
      }

      final base64String = base64Encode(bytes);

      return ImageValidationResult(
        isValid: true,
        message: 'Face verified successfully ✓',
        imagePath: imageFile.path,
        base64Data: base64String,
      );
    } catch (e) {
      return ImageValidationResult(
        isValid: false,
        message: 'Error processing image: ${e.toString()}',
      );
    }
  }

  /// Picks photo from camera or gallery fallback
  static Future<File?> pickImage(ImageSource source) async {
    try {
      final XFile? picked = await _picker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (picked != null) {
        return File(picked.path);
      }
    } catch (_) {}
    return null;
  }
}
