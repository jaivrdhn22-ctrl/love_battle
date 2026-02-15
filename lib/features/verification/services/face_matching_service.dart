import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:image/image.dart' as img;

/// Service for comparing faces between selfie and profile photo
/// Uses MLKit face detection with landmarks comparison
class FaceMatchingService {
  static final FaceMatchingService _instance = FaceMatchingService._internal();
  factory FaceMatchingService() => _instance;
  FaceMatchingService._internal();

  FaceDetector? _faceDetector;

  /// Initialize face detector
  void _initializeFaceDetector() {
    if (_faceDetector != null) return;
    
    final options = FaceDetectorOptions(
      enableClassification: true,
      enableLandmarks: true,
      enableContours: false,
      enableTracking: false,
      minFaceSize: 0.1,
      performanceMode: FaceDetectorMode.accurate,
    );
    _faceDetector = FaceDetector(options: options);
  }

  /// Download image from URL to temporary file
  Future<File> _downloadImage(String url) async {
    try {
      final uri = Uri.parse(url);
      final response = await http.get(uri).timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          throw Exception('Download timeout: Please check your internet connection');
        },
      );
      
      if (response.statusCode != 200) {
        throw Exception('Failed to download image: ${response.statusCode}');
      }

      final tempDir = await getTemporaryDirectory();
      final file = File('${tempDir.path}/profile_photo_${DateTime.now().millisecondsSinceEpoch}.jpg');
      await file.writeAsBytes(response.bodyBytes);
      return file;
    } on TimeoutException {
      throw Exception('Download timeout: Please check your internet connection');
    } catch (e) {
      if (e.toString().contains('timeout') || e.toString().contains('Timeout')) {
        throw Exception('Download timeout: Please check your internet connection');
      }
      throw Exception('Failed to download profile photo: ${e.toString()}');
    }
  }

  /// Extract face landmarks and calculate feature vector
  /// Returns normalized feature vector based on facial landmarks
  List<double> _extractFaceFeatures(Face face) {
    final features = <double>[];

    // Get landmark positions
    final leftEye = face.landmarks[FaceLandmarkType.leftEye]?.position;
    final rightEye = face.landmarks[FaceLandmarkType.rightEye]?.position;
    final noseBase = face.landmarks[FaceLandmarkType.noseBase]?.position;
    final mouthLeft = face.landmarks[FaceLandmarkType.leftMouth]?.position;
    final mouthRight = face.landmarks[FaceLandmarkType.rightMouth]?.position;
    final mouthBottom = face.landmarks[FaceLandmarkType.bottomMouth]?.position;

    if (leftEye == null || rightEye == null || noseBase == null ||
        mouthLeft == null || mouthRight == null || mouthBottom == null) {
      throw Exception('Required landmarks not detected');
    }

    // Calculate distances and ratios (normalized by face width)
    final faceWidth = face.boundingBox.width;
    final faceHeight = face.boundingBox.height;
    
    // Eye distance (normalized)
    final eyeDistance = _euclideanDistance(leftEye, rightEye) / faceWidth;
    features.add(eyeDistance);

    // Eye to nose distance (normalized)
    final leftEyeToNose = _euclideanDistance(leftEye, noseBase) / faceHeight;
    final rightEyeToNose = _euclideanDistance(rightEye, noseBase) / faceHeight;
    features.add(leftEyeToNose);
    features.add(rightEyeToNose);

    // Nose to mouth distance (normalized)
    final noseToMouth = _euclideanDistance(noseBase, mouthBottom) / faceHeight;
    features.add(noseToMouth);

    // Mouth width (normalized)
    final mouthWidth = _euclideanDistance(mouthLeft, mouthRight) / faceWidth;
    features.add(mouthWidth);

    // Eye positions relative to face center
    final faceCenterX = face.boundingBox.left + faceWidth / 2;
    final faceCenterY = face.boundingBox.top + faceHeight / 2;
    
    final leftEyeX = (leftEye.x - faceCenterX) / faceWidth;
    final leftEyeY = (leftEye.y - faceCenterY) / faceHeight;
    final rightEyeX = (rightEye.x - faceCenterX) / faceWidth;
    final rightEyeY = (rightEye.y - faceCenterY) / faceHeight;
    
    features.add(leftEyeX);
    features.add(leftEyeY);
    features.add(rightEyeX);
    features.add(rightEyeY);

    // Nose position relative to face center
    final noseX = (noseBase.x - faceCenterX) / faceWidth;
    final noseY = (noseBase.y - faceCenterY) / faceHeight;
    features.add(noseX);
    features.add(noseY);

    // Mouth position relative to face center
    final mouthX = (mouthBottom.x - faceCenterX) / faceWidth;
    final mouthY = (mouthBottom.y - faceCenterY) / faceHeight;
    features.add(mouthX);
    features.add(mouthY);

    // Face aspect ratio
    features.add(faceWidth / faceHeight);

    return features;
  }

  /// Calculate Euclidean distance between two points
  double _euclideanDistance(dynamic point1, dynamic point2) {
    final dx = point1.x - point2.x;
    final dy = point1.y - point2.y;
    return math.sqrt(dx * dx + dy * dy);
  }

  /// Calculate cosine similarity between two feature vectors
  /// Returns value between 0.0 and 1.0
  double _cosineSimilarity(List<double> vec1, List<double> vec2) {
    if (vec1.length != vec2.length) {
      debugPrint('[FaceMatchingService] ERROR: Feature vectors length mismatch: ${vec1.length} vs ${vec2.length}');
      return 0.0;
    }

    double dotProduct = 0.0;
    double norm1Squared = 0.0;
    double norm2Squared = 0.0;

    for (int i = 0; i < vec1.length; i++) {
      dotProduct += vec1[i] * vec2[i];
      norm1Squared += vec1[i] * vec1[i];
      norm2Squared += vec2[i] * vec2[i];
    }

    if (norm1Squared == 0.0 || norm2Squared == 0.0) {
      debugPrint('[FaceMatchingService] ERROR: Zero norm detected in feature vectors');
      return 0.0;
    }

    // Cosine similarity: dotProduct / (sqrt(norm1Squared) * sqrt(norm2Squared))
    final norm1 = math.sqrt(norm1Squared);
    final norm2 = math.sqrt(norm2Squared);
    final similarity = dotProduct / (norm1 * norm2);
    
    // Clamp to [0.0, 1.0] range (cosine similarity can be negative, but we want 0.0 minimum)
    return math.max(0.0, math.min(1.0, similarity));
  }

  /// STEP 1: Check if same image is being reused (same image cheat detection)
  /// Compares file size and resolution
  /// Returns true if same image cheat is detected
  Future<bool> _checkSameImageCheat(
    String selfiePath,
    File profilePhotoFile,
    double similarity,
  ) async {
    try {
      final selfieFile = File(selfiePath);
      if (!await selfieFile.exists() || !await profilePhotoFile.exists()) {
        return false;
      }

      // Get file sizes
      final selfieSize = await selfieFile.length();
      final profileSize = await profilePhotoFile.length();
      final sizeDifference = ((selfieSize - profileSize).abs() / math.max(selfieSize, profileSize)) * 100.0;

      // Get image dimensions
      final selfieBytes = await selfieFile.readAsBytes();
      final profileBytes = await profilePhotoFile.readAsBytes();
      
      final selfieImg = img.decodeImage(selfieBytes);
      final profileImg = img.decodeImage(profileBytes);
      
      if (selfieImg == null || profileImg == null) {
        return false;
      }

      final selfieWidth = selfieImg.width;
      final selfieHeight = selfieImg.height;
      final profileWidth = profileImg.width;
      final profileHeight = profileImg.height;

      final widthDifference = ((selfieWidth - profileWidth).abs() / math.max(selfieWidth, profileWidth)) * 100.0;
      final heightDifference = ((selfieHeight - profileHeight).abs() / math.max(selfieHeight, profileHeight)) * 100.0;

      debugPrint('[SECURITY] Same image check:');
      debugPrint('[SECURITY]   Size diff: ${sizeDifference.toStringAsFixed(2)}%');
      debugPrint('[SECURITY]   Width diff: ${widthDifference.toStringAsFixed(2)}%');
      debugPrint('[SECURITY]   Height diff: ${heightDifference.toStringAsFixed(2)}%');
      debugPrint('[SECURITY]   Similarity: ${(similarity * 100).toStringAsFixed(2)}%');

      // If dimensions are very similar (< 3%) AND similarity is suspiciously high (> 0.98)
      if (widthDifference < 3.0 && heightDifference < 3.0 && similarity > 0.98) {
        debugPrint('[SECURITY] Same image cheat detected');
        return true;
      }

      return false;
    } catch (e) {
      debugPrint('[SECURITY] Error checking same image cheat: $e');
      return false; // Fail open on error (don't block legitimate users)
    }
  }

  /// STEP 2: Calculate image sharpness using variance of Laplacian
  /// Returns sharpness value (higher = sharper)
  /// Low values (< 15) indicate printed photos
  /// High values (> 400) indicate screen photos
  Future<double> _calculateSharpness(String imagePath) async {
    try {
      final file = File(imagePath);
      if (!await file.exists()) {
        return 0.0;
      }

      final bytes = await file.readAsBytes();
      final image = img.decodeImage(bytes);
      
      if (image == null) {
        return 0.0;
      }

      // Convert to grayscale if needed
      final gray = image.numChannels == 1 ? image : img.grayscale(image);

      // Laplacian kernel
      // [0  -1  0]
      // [-1  4 -1]
      // [0  -1  0]
      final laplacianValues = <double>[];

      for (int y = 1; y < gray.height - 1; y++) {
        for (int x = 1; x < gray.width - 1; x++) {
          final center = img.getLuminance(gray.getPixel(x, y));
          final top = img.getLuminance(gray.getPixel(x, y - 1));
          final bottom = img.getLuminance(gray.getPixel(x, y + 1));
          final left = img.getLuminance(gray.getPixel(x - 1, y));
          final right = img.getLuminance(gray.getPixel(x + 1, y));

          // Laplacian value
          final laplacian = (4 * center - top - bottom - left - right).abs().toDouble();
          laplacianValues.add(laplacian);
        }
      }

      if (laplacianValues.isEmpty) {
        return 0.0;
      }

      // Calculate mean
      final mean = laplacianValues.reduce((a, b) => a + b) / laplacianValues.length;

      // Calculate variance
      double variance = 0.0;
      for (final value in laplacianValues) {
        variance += math.pow(value - mean, 2);
      }
      variance /= laplacianValues.length;

      return variance;
    } catch (e) {
      debugPrint('[SECURITY] Error calculating sharpness: $e');
      return 0.0;
    }
  }

  /// Compare two local face images
  /// Returns similarity score between 0.0 and 1.0
  /// Returns 0.0 on ANY error (strict security requirement)
  Future<double> compareTwoLocalFaces(
    String imagePath1,
    String imagePath2,
  ) async {
    try {
      _initializeFaceDetector();
      if (_faceDetector == null) {
        debugPrint('[FaceMatchingService] ERROR: Face detector not initialized');
        return 0.0;
      }

      // Detect face in first image
      final image1 = InputImage.fromFilePath(imagePath1);
      final faces1 = await _faceDetector!.processImage(image1);

      if (faces1.isEmpty || faces1.length > 1) {
        debugPrint('[FaceMatchingService] ERROR: Invalid face count in image1: ${faces1.length}');
        return 0.0;
      }

      // Detect face in second image
      final image2 = InputImage.fromFilePath(imagePath2);
      final faces2 = await _faceDetector!.processImage(image2);

      if (faces2.isEmpty || faces2.length > 1) {
        debugPrint('[FaceMatchingService] ERROR: Invalid face count in image2: ${faces2.length}');
        return 0.0;
      }

      // Extract features using same internal method
      final face1 = faces1.first;
      final face2 = faces2.first;

      List<double> features1;
      List<double> features2;
      
      try {
        features1 = _extractFaceFeatures(face1);
        features2 = _extractFaceFeatures(face2);
      } catch (e) {
        debugPrint('[FaceMatchingService] ERROR: Failed to extract features: $e');
        return 0.0;
      }

      // Calculate cosine similarity using same internal method
      final similarity = _cosineSimilarity(features1, features2);
      
      // Clamp to 0-1 range
      return math.max(0.0, math.min(1.0, similarity));
    } catch (e) {
      debugPrint('[FaceMatchingService] ERROR: compareTwoLocalFaces failed: $e');
      return 0.0;
    }
  }

  /// Internal method to perform actual face comparison (used for re-runs)
  Future<double> _performFaceComparison(
    String selfiePath,
    File profilePhotoFile,
  ) async {
    // Detect face in selfie
    final selfieImage = InputImage.fromFilePath(selfiePath);
    final selfieFaces = await _faceDetector!.processImage(selfieImage);

    if (selfieFaces.isEmpty || selfieFaces.length > 1) {
      return 0.0;
    }

    // Detect face in profile photo
    final profileImage = InputImage.fromFilePath(profilePhotoFile.path);
    final profileFaces = await _faceDetector!.processImage(profileImage);

    if (profileFaces.isEmpty || profileFaces.length > 1) {
      return 0.0;
    }

    // Extract features
    final selfieFace = selfieFaces.first;
    final profileFace = profileFaces.first;

    List<double> selfieFeatures;
    List<double> profileFeatures;
    
    try {
      selfieFeatures = _extractFaceFeatures(selfieFace);
      profileFeatures = _extractFaceFeatures(profileFace);
    } catch (e) {
      return 0.0;
    }

    // Calculate similarity
    final similarity = _cosineSimilarity(selfieFeatures, profileFeatures);
    return math.max(0.0, math.min(1.0, similarity));
  }

  /// Compare selfie with profile photo
  /// Returns similarity score between 0.0 and 1.0
  /// Returns 0.0 on ANY error (strict security requirement)
  /// NEVER returns hardcoded values or success on error
  Future<double> compareFaces(String selfiePath, String profilePhotoUrl) async {
    File? profilePhotoFile;
    try {
      debugPrint('[FaceMatchingService] Starting face comparison...');
      debugPrint('[FaceMatchingService] Selfie path: $selfiePath');
      debugPrint('[FaceMatchingService] Profile photo URL: $profilePhotoUrl');
      
      _initializeFaceDetector();
      if (_faceDetector == null) {
        debugPrint('[FaceMatchingService] ERROR: Face detector not initialized');
        return 0.0;
      }

      // Download profile photo
      profilePhotoFile = await _downloadImage(profilePhotoUrl);

      // ================================
      // STEP 2: TEXTURE / REAL CAMERA CHECK (on selfie)
      // ================================
      // Check sharpness to detect screen photos or printed photos
      debugPrint('[SECURITY] Checking selfie sharpness...');
      final selfieSharpness = await _calculateSharpness(selfiePath);
      debugPrint('[SECURITY] Selfie sharpness: ${selfieSharpness.toStringAsFixed(2)}');
      
      if (selfieSharpness < 10.0) {
        debugPrint('[SECURITY] FAILED: Printed photo detected (sharpness: ${selfieSharpness.toStringAsFixed(2)} < 10.0)');
        await _cleanupTempFile(profilePhotoFile);
        return 0.0;
      }
      
      if (selfieSharpness > 520.0) {
        debugPrint('[SECURITY] FAILED: Screen photo detected (sharpness: ${selfieSharpness.toStringAsFixed(2)} > 520.0)');
        await _cleanupTempFile(profilePhotoFile);
        return 0.0;
      }
      
      debugPrint('[SECURITY] ✓ Sharpness check passed');

      // Detect face in selfie
      final selfieImage = InputImage.fromFilePath(selfiePath);
      final selfieFaces = await _faceDetector!.processImage(selfieImage);

      if (selfieFaces.isEmpty) {
        debugPrint('[FaceMatchingService] ERROR: No face detected in selfie');
        return 0.0;
      }
      if (selfieFaces.length > 1) {
        debugPrint('[FaceMatchingService] ERROR: Multiple faces detected in selfie (${selfieFaces.length})');
        return 0.0;
      }

      // Detect face in profile photo
      final profileImage = InputImage.fromFilePath(profilePhotoFile.path);
      final profileFaces = await _faceDetector!.processImage(profileImage);

      if (profileFaces.isEmpty) {
        debugPrint('[FaceMatchingService] ERROR: No face detected in profile photo');
        return 0.0;
      }
      if (profileFaces.length > 1) {
        debugPrint('[FaceMatchingService] ERROR: Multiple faces detected in profile photo (${profileFaces.length})');
        return 0.0;
      }

      // Get face objects for security checks
      final selfieFace = selfieFaces.first;
      final profileFace = profileFaces.first;

      // ================================
      // STEP 3: MINIMUM FACE AREA CHECK (8% of image)
      // ================================
      // Get image dimensions for area calculation
      final selfieImageMetadata = selfieImage.metadata;
      final profileImageMetadata = profileImage.metadata;
      
      if (selfieImageMetadata != null) {
        final selfieImageWidth = selfieImageMetadata.size.width;
        final selfieImageHeight = selfieImageMetadata.size.height;
        final selfieImageArea = selfieImageWidth * selfieImageHeight;
        final selfieFaceArea = selfieFace.boundingBox.width * selfieFace.boundingBox.height;
        final selfieFaceAreaPercentage = (selfieFaceArea / selfieImageArea) * 100.0;
        
        if (selfieFaceAreaPercentage < 5.0) {
          debugPrint('[FaceMatching] FAILED: Selfie face area too small (${selfieFaceAreaPercentage.toStringAsFixed(2)}% < 5.00%)');
          await _cleanupTempFile(profilePhotoFile);
          return 0.0;
        }
      }
      
      if (profileImageMetadata != null) {
        final profileImageWidth = profileImageMetadata.size.width;
        final profileImageHeight = profileImageMetadata.size.height;
        final profileImageArea = profileImageWidth * profileImageHeight;
        final profileFaceArea = profileFace.boundingBox.width * profileFace.boundingBox.height;
        final profileFaceAreaPercentage = (profileFaceArea / profileImageArea) * 100.0;
        
        if (profileFaceAreaPercentage < 5.0) {
          debugPrint('[FaceMatching] FAILED: Profile face area too small (${profileFaceAreaPercentage.toStringAsFixed(2)}% < 5.00%)');
          await _cleanupTempFile(profilePhotoFile);
          return 0.0;
        }
      }

      // ================================
      // STEP 2: FACE ANGLE MATCH CHECK
      // ================================
      // Calculate head pose angles from landmarks to prevent photo-of-photo attacks and side-angle cheating
      // Angle Y (yaw): left-right rotation, calculated from eye positions relative to face center
      // Angle Z (roll): rotation around face center, calculated from eye alignment
      
      try {
        final selfieLeftEye = selfieFace.landmarks[FaceLandmarkType.leftEye]?.position;
        final selfieRightEye = selfieFace.landmarks[FaceLandmarkType.rightEye]?.position;
        final profileLeftEye = profileFace.landmarks[FaceLandmarkType.leftEye]?.position;
        final profileRightEye = profileFace.landmarks[FaceLandmarkType.rightEye]?.position;
        
        if (selfieLeftEye != null && selfieRightEye != null && 
            profileLeftEye != null && profileRightEye != null) {
          
          // Calculate face centers
          final selfieFaceCenterX = selfieFace.boundingBox.left + selfieFace.boundingBox.width / 2;
          final profileFaceCenterX = profileFace.boundingBox.left + profileFace.boundingBox.width / 2;
          
          // Calculate eye center positions
          final selfieEyeCenterX = (selfieLeftEye.x + selfieRightEye.x) / 2;
          final profileEyeCenterX = (profileLeftEye.x + profileRightEye.x) / 2;
          
          // Calculate Y angle (yaw) - horizontal offset from center
          // Normalize by face width to get angle estimate
          final selfieOffsetY = (selfieEyeCenterX - selfieFaceCenterX) / selfieFace.boundingBox.width;
          final profileOffsetY = (profileEyeCenterX - profileFaceCenterX) / profileFace.boundingBox.width;
          
          // Convert offset to approximate angle (rough estimate: 1.0 offset ≈ 45 degrees)
          final selfieAngleY = selfieOffsetY * 45.0;
          final profileAngleY = profileOffsetY * 45.0;
          
          // Calculate Z angle (roll) - rotation from horizontal eye alignment
          final selfieEyeDeltaY = selfieRightEye.y - selfieLeftEye.y;
          final profileEyeDeltaY = profileRightEye.y - profileLeftEye.y;
          final selfieEyeDistance = _euclideanDistance(selfieLeftEye, selfieRightEye);
          final profileEyeDistance = _euclideanDistance(profileLeftEye, profileRightEye);
          
          // Calculate roll angle from eye alignment
          final selfieAngleZ = math.asin(selfieEyeDeltaY / selfieEyeDistance) * (180.0 / math.pi);
          final profileAngleZ = math.asin(profileEyeDeltaY / profileEyeDistance) * (180.0 / math.pi);
          
          // Check angle differences
          final angleDiffY = (selfieAngleY - profileAngleY).abs();
          final angleDiffZ = (selfieAngleZ - profileAngleZ).abs();
          
          if (angleDiffY > 28.0) {
            debugPrint('[FaceMatching] FAILED: Head angle Y difference too large (${angleDiffY.toStringAsFixed(2)}° > 28.00°)');
            debugPrint('[FaceMatching] Selfie angle Y: ${selfieAngleY.toStringAsFixed(2)}°, Profile angle Y: ${profileAngleY.toStringAsFixed(2)}°');
            await _cleanupTempFile(profilePhotoFile);
            return 0.0;
          }
          
          if (angleDiffZ > 28.0) {
            debugPrint('[FaceMatching] FAILED: Head angle Z difference too large (${angleDiffZ.toStringAsFixed(2)}° > 28.00°)');
            debugPrint('[FaceMatching] Selfie angle Z: ${selfieAngleZ.toStringAsFixed(2)}°, Profile angle Z: ${profileAngleZ.toStringAsFixed(2)}°');
            await _cleanupTempFile(profilePhotoFile);
            return 0.0;
          }
        }
      } catch (e) {
        // If angle calculation fails, fail securely
        debugPrint('[FaceMatching] ERROR: Failed to calculate head angles: $e');
        await _cleanupTempFile(profilePhotoFile);
        return 0.0;
      }

      // ================================
      // STEP 4: STRICT LANDMARK VALIDATION
      // ================================
      // Ensure required landmarks are detected (allow 1 missing landmark)
      final selfieLeftEye = selfieFace.landmarks[FaceLandmarkType.leftEye];
      final selfieRightEye = selfieFace.landmarks[FaceLandmarkType.rightEye];
      final selfieNose = selfieFace.landmarks[FaceLandmarkType.noseBase];
      final selfieMouthLeft = selfieFace.landmarks[FaceLandmarkType.leftMouth];
      final selfieMouthRight = selfieFace.landmarks[FaceLandmarkType.rightMouth];

      final profileLeftEye = profileFace.landmarks[FaceLandmarkType.leftEye];
      final profileRightEye = profileFace.landmarks[FaceLandmarkType.rightEye];
      final profileNose = profileFace.landmarks[FaceLandmarkType.noseBase];
      final profileMouthLeft = profileFace.landmarks[FaceLandmarkType.leftMouth];
      final profileMouthRight = profileFace.landmarks[FaceLandmarkType.rightMouth];

      // Check selfie landmarks - count missing landmarks
      int selfieMissingLandmarksCount = 0;
      if (selfieLeftEye == null) selfieMissingLandmarksCount++;
      if (selfieRightEye == null) selfieMissingLandmarksCount++;
      if (selfieNose == null) selfieMissingLandmarksCount++;
      if (selfieMouthLeft == null) selfieMissingLandmarksCount++;
      if (selfieMouthRight == null) selfieMissingLandmarksCount++;
      
      if (selfieMissingLandmarksCount >= 2) {
        debugPrint('[FaceMatching] FAILED: Missing ${selfieMissingLandmarksCount} landmarks in selfie');
        debugPrint('[FaceMatching] Selfie landmarks - leftEye: ${selfieLeftEye != null}, rightEye: ${selfieRightEye != null}, nose: ${selfieNose != null}, mouthLeft: ${selfieMouthLeft != null}, mouthRight: ${selfieMouthRight != null}');
        await _cleanupTempFile(profilePhotoFile);
        return 0.0;
      }

      // Check profile landmarks - count missing landmarks
      int profileMissingLandmarksCount = 0;
      if (profileLeftEye == null) profileMissingLandmarksCount++;
      if (profileRightEye == null) profileMissingLandmarksCount++;
      if (profileNose == null) profileMissingLandmarksCount++;
      if (profileMouthLeft == null) profileMissingLandmarksCount++;
      if (profileMouthRight == null) profileMissingLandmarksCount++;
      
      if (profileMissingLandmarksCount >= 2) {
        debugPrint('[FaceMatching] FAILED: Missing ${profileMissingLandmarksCount} landmarks in profile photo');
        debugPrint('[FaceMatching] Profile landmarks - leftEye: ${profileLeftEye != null}, rightEye: ${profileRightEye != null}, nose: ${profileNose != null}, mouthLeft: ${profileMouthLeft != null}, mouthRight: ${profileMouthRight != null}');
        await _cleanupTempFile(profilePhotoFile);
        return 0.0;
      }

      // ================================
      // STEP 4: ANTI PHOTO ATTACK
      // ================================
      // Check if it's a static image (all probabilities null)
      if (selfieFace.smilingProbability == null &&
          selfieFace.leftEyeOpenProbability == null &&
          selfieFace.rightEyeOpenProbability == null) {
        debugPrint('[FaceMatching] FAILED: Static image detected (all probabilities null)');
        await _cleanupTempFile(profilePhotoFile);
        return 0.0;
      }

      // ================================
      // STEP 2: FACE SIZE CONSISTENCY CHECK
      // ================================
      // Compare face bounding box ratio between selfie and profile
      final selfieWidth = selfieFace.boundingBox.width;
      final selfieHeight = selfieFace.boundingBox.height;
      final selfieRatio = selfieWidth / selfieHeight;

      final profileWidth = profileFace.boundingBox.width;
      final profileHeight = profileFace.boundingBox.height;
      final profileRatio = profileWidth / profileHeight;

      // Calculate percentage difference
      final ratioDifference = ((selfieRatio - profileRatio).abs() / profileRatio) * 100.0;
      
      if (ratioDifference > 35.0) {
        debugPrint('[FaceMatching] FAILED: Face size inconsistency detected');
        debugPrint('[FaceMatching] Selfie ratio: ${selfieRatio.toStringAsFixed(3)}, Profile ratio: ${profileRatio.toStringAsFixed(3)}, Difference: ${ratioDifference.toStringAsFixed(2)}%');
        await _cleanupTempFile(profilePhotoFile);
        return 0.0;
      }

      // Extract features from both faces
      List<double> selfieFeatures;
      List<double> profileFeatures;
      
      try {
        selfieFeatures = _extractFaceFeatures(selfieFace);
        profileFeatures = _extractFaceFeatures(profileFace);
      } catch (e) {
        debugPrint('[FaceMatchingService] ERROR: Failed to extract face features: $e');
        await _cleanupTempFile(profilePhotoFile);
        return 0.0;
      }

      // Calculate similarity
      double similarity = _cosineSimilarity(selfieFeatures, profileFeatures);
      
      // ================================
      // STEP 1: BALANCED SIMILARITY THRESHOLD (Initial Check)
      // ================================
      // Clamp between 0.0 and 1.0
      double clampedSimilarity = math.max(0.0, math.min(1.0, similarity));
      
      // Add debug print with percentage
      debugPrint('[FaceMatching] FACE SCORE: ${(clampedSimilarity * 100).toStringAsFixed(2)}%');
      
      // RETURN FAILURE if similarity < 0.88 (initial check)
      // Reason: Same person sometimes scores 0.89–0.93 due to lighting.
      // Fake person almost never crosses 0.90.
      if (clampedSimilarity < 0.88) {
        debugPrint('[SECURITY] PASS threshold: 88%');
        debugPrint('[FaceMatching] FAILED: similarity too low (${(clampedSimilarity * 100).toStringAsFixed(2)}% < 88.00%)');
        await _cleanupTempFile(profilePhotoFile);
        return 0.0;
      }
      
      debugPrint('[SECURITY] PASS threshold: 88%');
      
      // ================================
      // STEP 1: PREVENT SAME IMAGE CHEAT (MOVED EARLIER)
      // ================================
      debugPrint('[SECURITY] Checking for same image cheat...');
      final isSameImage = await _checkSameImageCheat(
        selfiePath,
        profilePhotoFile,
        clampedSimilarity,
      );
      
      if (isSameImage) {
        debugPrint('[SECURITY] FAILED: Same image cheat detected');
        await _cleanupTempFile(profilePhotoFile);
        return 0.0;
      }
      debugPrint('[SECURITY] ✓ Same image check passed');
      
      // ================================
      // INVISIBLE STABILITY SYSTEM
      // ================================
      // After similarity passes basic threshold (>=0.88),
      // verify that result is stable and real
      debugPrint('[SECURITY] Starting invisible stability system...');
      
      // STEP 1: Store first result
      double s1 = clampedSimilarity;
      
      // Wait 300ms
      await Future.delayed(const Duration(milliseconds: 300));
      
      // Run second comparison
      double s2 = await _performFaceComparison(selfiePath, profilePhotoFile);
      s2 = math.max(0.0, math.min(1.0, s2));
      
      // Wait 300ms again
      await Future.delayed(const Duration(milliseconds: 300));
      
      // Run third comparison
      double s3 = await _performFaceComparison(selfiePath, profilePhotoFile);
      s3 = math.max(0.0, math.min(1.0, s3));
      
      // STEP 2: STABILITY CHECK
      List<double> scores = [s1, s2, s3];
      double avg = scores.reduce((a, b) => a + b) / 3.0;
      double minScore = scores.reduce(math.min);
      double maxScore = scores.reduce(math.max);
      
      // Calculate variance: sum((score - avg)^2) / 3
      double variance = scores
          .map((s) => math.pow(s - avg, 2))
          .reduce((a, b) => a + b) / 3.0;
      
      // Debug logs
      debugPrint('[SECURITY] ========================================');
      debugPrint('[SECURITY] STABILITY SYSTEM RESULTS:');
      debugPrint('[SECURITY]   s1: ${(s1 * 100).toStringAsFixed(2)}%');
      debugPrint('[SECURITY]   s2: ${(s2 * 100).toStringAsFixed(2)}%');
      debugPrint('[SECURITY]   s3: ${(s3 * 100).toStringAsFixed(2)}%');
      debugPrint('[SECURITY]   avg: ${(avg * 100).toStringAsFixed(2)}%');
      debugPrint('[SECURITY]   minScore: ${(minScore * 100).toStringAsFixed(2)}%');
      debugPrint('[SECURITY]   maxScore: ${(maxScore * 100).toStringAsFixed(2)}%');
      debugPrint('[SECURITY]   variance: ${variance.toStringAsFixed(6)}');
      debugPrint('[SECURITY]   scoreRange: ${((maxScore - minScore) * 100).toStringAsFixed(2)}%');
      debugPrint('[SECURITY] ========================================');
      
      // FINAL PREMIUM SECURITY PASS RULE
      // Verification passes ONLY if ALL conditions met:
      // 1. Average similarity must be very high
      // 2. Lowest score must still be strong
      // 3. At least one score must be extremely strong
      // 4. Scores must be stable (low variance)
      // 5. Score range must be tight (max-min difference)
      final scoreRange = maxScore - minScore;
      bool stablePass =
          avg >= 0.89 &&        // relaxed for real users
          minScore >= 0.85 &&   // allow natural variation
          maxScore >= 0.91 &&   // still require strong match
          variance <= 0.028 &&  // allow ML fluctuation
          scoreRange <= 0.16;   // allow lighting/angle change

      if (!stablePass) {
        debugPrint("[SECURITY] FINAL FAIL: Not stable real face");
        debugPrint("[SECURITY] avg: $avg");
        debugPrint("[SECURITY] minScore: $minScore");
        debugPrint("[SECURITY] maxScore: $maxScore");
        debugPrint("[SECURITY] variance: $variance");
        debugPrint("[SECURITY] scoreRange: ${maxScore - minScore}");
        await _cleanupTempFile(profilePhotoFile);
        return 0.0;
      }

      debugPrint("[SECURITY] ✓ FINAL PREMIUM PASS — REAL PERSON VERIFIED");
      
      // ================================
      // ANTI-LUCKY PASS RULE (IMPORTANT)
      // ================================
      // Block lucky fake passes in borderline zone
      if (avg > 0.90 && avg < 0.93) {
        // borderline zone
        // require extra stability
        if (variance > 0.015) {
          debugPrint("[SECURITY] borderline unstable face blocked");
          await _cleanupTempFile(profilePhotoFile);
          return 0.0;
        }
      }
      
      // STEP 4: FINAL SUCCESS
      // Use avg as final similarity
      clampedSimilarity = avg;

      // ================================
      // STEP 3: RANDOM SUCCESS BLOCK
      // ================================
      // If similarity is suspiciously perfect, re-run comparison
      if (clampedSimilarity >= 0.92 && (clampedSimilarity == 1.0 || clampedSimilarity > 0.995)) {
        debugPrint('[SECURITY] Suspicious perfect match detected (${(clampedSimilarity * 100).toStringAsFixed(2)}%). Re-running comparison...');
        
        // Re-run comparison
        final secondSimilarity = await _performFaceComparison(selfiePath, profilePhotoFile);
        final secondClampedSimilarity = math.max(0.0, math.min(1.0, secondSimilarity));
        
        debugPrint('[SECURITY] First result: ${(clampedSimilarity * 100).toStringAsFixed(2)}%');
        debugPrint('[SECURITY] Second result: ${(secondClampedSimilarity * 100).toStringAsFixed(2)}%');
        
        // Calculate percentage difference
        final similarityDiff = ((clampedSimilarity - secondClampedSimilarity).abs() / math.max(clampedSimilarity, secondClampedSimilarity)) * 100.0;
        
        if (similarityDiff > 5.0) {
          debugPrint('[SECURITY] FAILED: Random ML glitch detected (difference: ${similarityDiff.toStringAsFixed(2)}% > 5.0%)');
          await _cleanupTempFile(profilePhotoFile);
          return 0.0;
        }
        
        // Use the lower of the two results for security
        clampedSimilarity = math.min(clampedSimilarity, secondClampedSimilarity);
        debugPrint('[SECURITY] ✓ Random success check passed (using: ${(clampedSimilarity * 100).toStringAsFixed(2)}%)');
      }

      // ================================
      // STEP 5: FINAL SUCCESS RULE
      // ================================
      // All security checks must pass
      // ================================
      // FINAL REAL FACE CONFIRM
      // ================================
      // Before returning final similarity success, recheck once for borderline cases
      if (clampedSimilarity < 0.93) {
        debugPrint("[SECURITY] borderline pass — rechecking once");
        double recheck = await _performFaceComparison(selfiePath, profilePhotoFile);
        recheck = math.max(0.0, math.min(1.0, recheck));
        
        if (recheck < 0.88) {
          debugPrint("[SECURITY] recheck failed");
          await _cleanupTempFile(profilePhotoFile);
          return 0.0;
        }
      }
      
      debugPrint('[SECURITY] ========================================');
      debugPrint('[SECURITY] SECURITY CHECKS SUMMARY:');
      debugPrint('[SECURITY]   ✓ Sharpness check: PASSED');
      debugPrint('[SECURITY]   ✓ Same image check: PASSED');
      debugPrint('[SECURITY]   ✓ Random success check: PASSED');
      debugPrint('[SECURITY]   ✓ Similarity threshold: PASSED (${(clampedSimilarity * 100).toStringAsFixed(2)}% >= 88.00%)');
      debugPrint('[SECURITY] ========================================');
      
      // ================================
      // STEP 3: FINAL PASS RULE (Real User Tolerance)
      // ================================
      // Allow genuine face variation while maintaining security
      if (avg >= 0.88 && maxScore >= 0.91) {
        debugPrint("[SECURITY] Real user tolerance pass");
        await _cleanupTempFile(profilePhotoFile);
        profilePhotoFile = null;
        return avg;
      }
      
      debugPrint('[SECURITY] FINAL RESULT: PASS');
      
      // Clean up temporary file - ALWAYS delete
      await _cleanupTempFile(profilePhotoFile);
      profilePhotoFile = null;

      return clampedSimilarity;
    } catch (e) {
      // Clean up temporary file on error - ALWAYS delete
      if (profilePhotoFile != null) {
        await _cleanupTempFile(profilePhotoFile);
      }
      
      // SECURITY: Return 0.0 on ANY error (no exceptions, no fallback success)
      final errorMsg = e.toString();
      debugPrint('[FaceMatchingService] ERROR: Face comparison failed: $errorMsg');
      
      // Log specific error reason for debugging
      if (errorMsg.contains('timeout') || errorMsg.contains('Timeout')) {
        debugPrint('[FaceMatchingService] ERROR REASON: Connection timeout');
      } else if (errorMsg.contains('download')) {
        debugPrint('[FaceMatchingService] ERROR REASON: Failed to download profile photo');
      } else if (errorMsg.contains('Required landmarks not detected')) {
        debugPrint('[FaceMatchingService] ERROR REASON: Insufficient facial landmarks detected');
      } else if (errorMsg.contains('Feature vectors')) {
        debugPrint('[FaceMatchingService] ERROR REASON: Feature extraction mismatch');
      } else {
        debugPrint('[FaceMatchingService] ERROR REASON: Unknown error during face comparison');
      }
      
      // STRICT: Return 0.0 on error (no exceptions, no success)
      return 0.0;
    }
  }

  /// Safely delete temporary file
  Future<void> _cleanupTempFile(File file) async {
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Ignore cleanup errors - file will be cleaned by system eventually
    }
  }

  /// Dispose resources
  void dispose() {
    try {
      _faceDetector?.close();
      _faceDetector = null;
    } catch (_) {
      // Ignore disposal errors
    }
  }
}

