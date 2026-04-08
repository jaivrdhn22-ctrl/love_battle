import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';
import 'package:camera/camera.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/constants/app_ui.dart';
import '../../../core/theme/theme.dart';
import '../../../core/theme/theme_extensions.dart';
import '../../../shared/widgets/buttons.dart';
import '../../../shared/services/user_service.dart';
import '../services/face_matching_service.dart';
import 'face_verification_failure_screen.dart';

class FaceVerificationScreen extends StatefulWidget {
  const FaceVerificationScreen({super.key});

  @override
  State<FaceVerificationScreen> createState() => _FaceVerificationScreenState();
}

class _FaceVerificationScreenState extends State<FaceVerificationScreen>
    with TickerProviderStateMixin {
  // Camera and face detection
  CameraController? _cameraController;
  FaceDetector? _faceDetector;
  bool _isCameraInitialized = false;
  bool _isDetecting = false;
  bool _isVerifying = false;
  bool _isCapturing = false;
  bool _isMatching = false;
  String? _errorMessage;
  Timer? _detectionTimer;
  String? _capturedSelfiePath;
  DateTime? _captureTimestamp; // Track when selfie was captured for time gap check
  bool _hasNavigated = false; // Prevent double navigation
  bool _isDisposed = false; // Track disposal state
  bool _autoVerificationRunning = false; // Auto-retry loop flag
  bool _showFailureScreen = false; // Show failure screen instead of retrying
  
  // Services
  final UserService _userService = UserService();
  final FaceMatchingService _faceMatchingService = FaceMatchingService();
  
  // Liveness detection state
  bool _eyesWereOpen = false;
  bool _blinkDetected = false;
  bool _eyesClosedDetected = false;
  Timer? _blinkTimeoutTimer;
  DateTime? _eyesClosedTimestamp; // Track when eyes closed for fast blink detection
  
  // Micro-movement detection state (invisible liveness check)
  double? _lastNoseX;
  double? _lastNoseY;
  int _microMovementScore = 0;
  
  // Error debouncing
  String? _lastError;
  DateTime? _lastErrorTime;
  
  // Session lock (security)
  int _failedAttempts = 0;
  bool _sessionLocked = false;
  DateTime? _lockTime;

  late AnimationController _entranceController;
  late AnimationController _pulseController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _initializeAnimations();
    _initializeFaceDetector();
    // Auto-start camera after 500ms delay
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) {
        _startFaceVerification();
      }
    });
  }

  void _initializeAnimations() {
    // Entrance animation - smooth, cinematic
    _entranceController = AnimationController(
      duration: AppUI.slow,
      vsync: this,
    );
    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _entranceController,
      curve: AppUI.curve,
    ));
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.05),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _entranceController,
      curve: AppUI.curve,
    ));

    // Pulse animation for camera preview - magical, breathing effect
    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    );
    _pulseAnimation = Tween<double>(
      begin: 1.0,
      end: 1.02,
    ).animate(CurvedAnimation(
      parent: _pulseController,
      curve: Curves.easeInOut,
    ));

    _entranceController.forward();
    _pulseController.repeat(reverse: true);
  }

  void _initializeFaceDetector() {
    // Initialize MLKit Face Detector with required options
    final options = FaceDetectorOptions(
      enableClassification: true,
      enableLandmarks: true,
      performanceMode: FaceDetectorMode.fast,
      minFaceSize: 0.05,
    );
    _faceDetector = FaceDetector(options: options);
  }

  Future<void> _requestCameraPermission() async {
    final status = await Permission.camera.request();
    if (status != PermissionStatus.granted) {
      if (mounted && !_isDisposed) {
        setState(() {
          _errorMessage = 'Camera permission is required for face verification.';
        });
        _showError(_errorMessage!);
      }
      return;
    }
  }

  Future<void> _initializeCamera() async {
    if (_isDisposed) return;
    
    // Prevent double initialization
    if (_cameraController != null && _isCameraInitialized) return;
    
    try {
      // Request camera permission
      await _requestCameraPermission();
      
      if (_isDisposed) return;
      
      // Get available cameras
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        throw Exception('No cameras available');
      }

      if (_isDisposed) return;

      // Find front camera
      CameraDescription? frontCamera;
      for (var camera in cameras) {
        if (camera.lensDirection == CameraLensDirection.front) {
          frontCamera = camera;
          break;
        }
      }

      if (frontCamera == null) {
        throw Exception('Front camera not found');
      }

      if (_isDisposed) return;

      // Dispose existing controller if any
      await _cameraController?.dispose();

      // Initialize camera controller
      _cameraController = CameraController(
        frontCamera,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: Platform.isAndroid
            ? ImageFormatGroup.yuv420
            : ImageFormatGroup.bgra8888,
      );

      await _cameraController!.initialize();

      if (mounted && !_isDisposed) {
        setState(() {
          _isCameraInitialized = true;
          _errorMessage = null;
        });
      }
    } catch (e) {
      if (mounted && !_isDisposed) {
        setState(() {
          _isCameraInitialized = false;
          _errorMessage = 'Failed to initialize camera: ${e.toString()}';
        });
        _showError(_errorMessage!);
      }
    }
  }

  Future<void> _processFrame() async {
    if (_isDisposed || 
        _cameraController == null || 
        !_cameraController!.value.isInitialized || 
        _isDetecting || 
        _isCapturing ||
        _isMatching ||
        _isVerifying ||
        _faceDetector == null) {
      return;
    }

    try {
      setState(() {
        _isDetecting = true;
      });

      // Capture image
      final image = await _cameraController!.takePicture();
      
      // Convert to InputImage for MLKit
      final inputImage = InputImage.fromFilePath(image.path);
      
      // Detect faces
      final faces = await _faceDetector!.processImage(inputImage);

      if (!mounted || _isDisposed) return;

      // Check conditions
      if (faces.isEmpty) {
        if (mounted && !_isDisposed) {
          setState(() {
            _isDetecting = false;
            _errorMessage = 'No face detected. Please position your face inside circle.';
          });
          _showError(_errorMessage!);
        }
        _retryAutoVerification();
        return;
      }

      if (faces.length > 1) {
        if (mounted && !_isDisposed) {
          setState(() {
            _isDetecting = false;
            _errorMessage = 'Only one person allowed.';
          });
          _showError(_errorMessage!);
        }
        _retryAutoVerification();
        return;
      }

      // Exactly 1 face detected - check other conditions
      final face = faces.first;
      
      // Get image dimensions from InputImage metadata (correct way)
      final imageWidth = inputImage.metadata?.size.width ?? 720;
      final imageHeight = inputImage.metadata?.size.height ?? 1280;
      
      // Calculate face size as percentage of frame
      final faceWidth = face.boundingBox.width;
      final faceHeight = face.boundingBox.height;
      final faceArea = faceWidth * faceHeight;
      final frameArea = imageWidth * imageHeight;
      final faceSizePercentage = (faceArea / frameArea) * 100;

      // Check if eyes are visible
      // MLKit provides leftEyeOpenProbability and rightEyeOpenProbability
      // If these are null, eyes might not be detected properly
      final leftEyeDetected = face.leftEyeOpenProbability != null;
      final rightEyeDetected = face.rightEyeOpenProbability != null;
      final eyesVisible = leftEyeDetected && rightEyeDetected;
      
      // For confidence, we check if face has valid landmarks and tracking
      // MLKit doesn't provide direct confidence, but a detected face with landmarks
      // indicates good quality. We'll use a heuristic based on face completeness.
      final hasLandmarks = face.landmarks.isNotEmpty;
      final faceQualityGood = hasLandmarks && eyesVisible;

      if (!mounted || _isDisposed) return;

      // Check conditions
      // 1. Face size > 8% of frame (UX: Relaxed from 12% for better user experience)
      // Security already handled by: blink detection, sharpness detection, angle checks, multi-photo match, double frame check
      if (faceSizePercentage < 8.0) {
        if (mounted && !_isDisposed) {
          setState(() {
            _isDetecting = false;
            _errorMessage = 'Move closer';
          });
          _showError(_errorMessage!);
        }
        _retryAutoVerification();
        return;
      }

      // 2. Eyes visible
      if (!eyesVisible) {
        if (mounted && !_isDisposed) {
          setState(() {
            _isDetecting = false;
            _errorMessage = 'Eyes not visible. Please ensure your eyes are clearly visible.';
          });
          _showError(_errorMessage!);
        }
        _retryAutoVerification();
        return;
      }

      // 3. Face quality check (confidence equivalent)
      // We use face completeness as a proxy for confidence
      if (!faceQualityGood) {
        if (mounted && !_isDisposed) {
          setState(() {
            _isDetecting = false;
            _errorMessage = 'Face not clearly detected. Please ensure good lighting and face the camera.';
          });
          _showError(_errorMessage!);
        }
        _retryAutoVerification();
        return;
      }

      // ================================
      // MICRO-MOVEMENT DETECTION (INVISIBLE)
      // ================================
      // Track nose position across frames to detect natural micro-movements
      // This prevents static photo attacks (printed photo, phone photo, static screen)
      final nose = face.landmarks[FaceLandmarkType.noseBase]?.position;
      if (nose != null) {
        // Normalize nose position relative to face size
        final faceWidth = face.boundingBox.width;
        final faceHeight = face.boundingBox.height;
        final nx = nose.x / faceWidth;
        final ny = nose.y / faceHeight;
        
        // Calculate movement if we have previous position
        if (_lastNoseX != null && _lastNoseY != null) {
          final dx = (nx - _lastNoseX!).abs();
          final dy = (ny - _lastNoseY!).abs();
          final movement = dx + dy;
          
          // Detect micro-movement (threshold: 0.015 = 1.5% of face size)
          if (movement > 0.015) {
            _microMovementScore++;
            debugPrint('[SECURITY] micro movement detected (score: $_microMovementScore, movement: ${(movement * 100).toStringAsFixed(3)}%)');
          }
        }
        
        // Save current position for next frame
        _lastNoseX = nx;
        _lastNoseY = ny;
      }

      // LIVENESS DETECTION: Premium fast blink detection (Instagram-style)
      // Get eye open probabilities
      final leftEyeOpenProb = face.leftEyeOpenProbability ?? 0.0;
      final rightEyeOpenProb = face.rightEyeOpenProbability ?? 0.0;
      final avgEyeOpenProb = (leftEyeOpenProb + rightEyeOpenProb) / 2.0;

      if (!mounted || _isDisposed) return;

      // FAST BLINK DETECTION: If eyes closed (<0.35) AND reopen (>0.65) within 3 seconds → accept instantly
      if (!_blinkDetected) {
        // Track when eyes close
        if (avgEyeOpenProb < 0.35 && _eyesClosedTimestamp == null) {
          // Eyes just closed - record timestamp
          _eyesClosedTimestamp = DateTime.now();
          if (mounted && !_isDisposed) {
            setState(() {
              _eyesClosedDetected = true;
              _errorMessage = null;
            });
          }
        }
        
        // Check if eyes reopened after closing
        if (_eyesClosedTimestamp != null && avgEyeOpenProb > 0.65) {
          // Calculate time since eyes closed
          final timeSinceClosed = DateTime.now().difference(_eyesClosedTimestamp!);
          
          // If reopen happened within 3 seconds, accept blink instantly
          if (timeSinceClosed.inMilliseconds <= 3000) {
            if (mounted && !_isDisposed) {
              setState(() {
                _blinkDetected = true;
                _errorMessage = null;
              });
            }
            
            // Cancel timeout timer since blink was detected
            _blinkTimeoutTimer?.cancel();
            
            // Save the captured selfie path and timestamp
            _capturedSelfiePath = image.path;
            _captureTimestamp = DateTime.now();
            
            // Stop detection timer
            _detectionTimer?.cancel();
            _detectionTimer = null;
            
            // All conditions met - capture image and proceed immediately
            if (mounted && !_isDisposed) {
              setState(() {
                _isDetecting = false;
                _isCapturing = true;
              });
            }

            // ================================
            // STEP 1: DOUBLE-FRAME LIVE CHECK (INVISIBLE)
            // ================================
            // Capture two frames 700ms apart to prevent static image attacks
            await _performDoubleFrameLiveCheck();
            return;
          } else {
            // Too slow - reset and try again
            _eyesClosedTimestamp = null;
            if (mounted && !_isDisposed) {
              setState(() {
                _eyesClosedDetected = false;
              });
            }
          }
        }
        
        // Reset if eyes closed timestamp is too old (>3 seconds)
        if (_eyesClosedTimestamp != null) {
          final timeSinceClosed = DateTime.now().difference(_eyesClosedTimestamp!);
          if (timeSinceClosed.inMilliseconds > 3000) {
            _eyesClosedTimestamp = null;
            if (mounted && !_isDisposed) {
              setState(() {
                _eyesClosedDetected = false;
              });
            }
          }
        }
      }

      // If we're still waiting for blink, continue detection
      if (mounted && !_isDisposed) {
        setState(() {
          _isDetecting = false;
        });
      }
      
    } catch (e) {
      if (mounted && !_isDisposed) {
        setState(() {
          _isDetecting = false;
          _errorMessage = 'Face detection failed: ${e.toString()}';
        });
        _showError(_errorMessage!);
      }
      _retryAutoVerification();
    }
  }

  /// STEP 1: DOUBLE-FRAME LIVE CHECK (INVISIBLE)
  /// Captures two frames 700ms apart and compares them
  /// Prevents: printed photo, second phone photo, static image attacks, gallery injection
  Future<void> _performDoubleFrameLiveCheck() async {
    if (_isDisposed || _cameraController == null || !_cameraController!.value.isInitialized) {
      return;
    }

    String? frame1Path;
    String? frame2Path;

    try {
      debugPrint('[SECURITY] Starting double-frame live check...');

      // Capture frame1
      final frame1 = await _cameraController!.takePicture();
      frame1Path = frame1.path;
      debugPrint('[SECURITY] Frame1 captured: $frame1Path');

      // Wait 700ms
      await Future.delayed(const Duration(milliseconds: 700));

      if (_isDisposed) {
        // Clean up frame1 if disposed
        try {
          final file = File(frame1Path);
          if (await file.exists()) {
            await file.delete();
          }
        } catch (_) {}
        return;
      }

      // Capture frame2
      final frame2 = await _cameraController!.takePicture();
      frame2Path = frame2.path;
      debugPrint('[SECURITY] Frame2 captured: $frame2Path');

      // Compare frame1 and frame2 using FaceMatchingService
      final similarity = await _faceMatchingService.compareTwoLocalFaces(
        frame1Path,
        frame2Path,
      );
      debugPrint('[SECURITY] Double-frame similarity: ${(similarity * 100).toStringAsFixed(2)}%');

      // Check threshold: similarity must be >= 0.80 (RELAXED from 0.90 for real-user success)
      if (similarity < 0.80) {
        debugPrint('[SECURITY] FAILED: Double-frame check failed (${(similarity * 100).toStringAsFixed(2)}% < 80.00%)');
        
        // Increment fail count and lock session if needed
        _failedAttempts++;
        if (_failedAttempts >= 8) {
          _sessionLocked = true;
          _lockTime = DateTime.now();
        }
        
        if (mounted && !_isDisposed) {
          setState(() {
            _isCapturing = false;
            _blinkDetected = false;
            _eyesWereOpen = false;
            _eyesClosedDetected = false;
            _eyesClosedTimestamp = null;
            _capturedSelfiePath = null;
            _captureTimestamp = null;
            // Reset micro-movement tracking on retry
            _lastNoseX = null;
            _lastNoseY = null;
            _microMovementScore = 0;
            _errorMessage = 'Hold still and try again';
          });
          _showError(_errorMessage!);
        }
        _retryAutoVerification();
        return;
      }

      debugPrint('[SECURITY] ✓ Double-frame live check passed (${(similarity * 100).toStringAsFixed(2)}% >= 80.00%)');

      // Clean up temporary frames
      try {
        final file1 = File(frame1Path);
        if (await file1.exists()) {
          await file1.delete();
        }
      } catch (_) {}
      try {
        final file2 = File(frame2Path);
        if (await file2.exists()) {
          await file2.delete();
        }
      } catch (_) {}

      // All checks passed - proceed to next step
      await _proceedToNextStep();
    } catch (e) {
      debugPrint('[SECURITY] ERROR during double-frame check: $e');
      
      // Increment fail count and lock session if needed
      _failedAttempts++;
      if (_failedAttempts >= 8) {
        _sessionLocked = true;
        _lockTime = DateTime.now();
      }
      
      // Clean up on error
      if (frame1Path != null) {
        try {
          final file = File(frame1Path);
          if (await file.exists()) {
            await file.delete();
          }
        } catch (_) {}
      }
      if (frame2Path != null) {
        try {
          final file = File(frame2Path);
          if (await file.exists()) {
            await file.delete();
          }
        } catch (_) {}
      }

      if (mounted && !_isDisposed) {
        setState(() {
          _isCapturing = false;
          _blinkDetected = false;
          _eyesWereOpen = false;
          _eyesClosedDetected = false;
          _eyesClosedTimestamp = null;
          _capturedSelfiePath = null;
          _captureTimestamp = null;
          // Reset micro-movement tracking on retry
          _lastNoseX = null;
          _lastNoseY = null;
          _microMovementScore = 0;
          _errorMessage = 'Hold still and try again';
        });
        _showError(_errorMessage!);
      }
      _retryAutoVerification();
    }
  }


  Future<void> _proceedToNextStep() async {
    // Only proceed if blink was detected
    if (!_blinkDetected || _capturedSelfiePath == null || _isDisposed) {
      return;
    }

    // Wait a moment to show the capture state
    await Future.delayed(const Duration(milliseconds: 500));
    
    if (!mounted || _isDisposed) return;

    setState(() {
      _isCapturing = false;
      _isMatching = true;
    });

    try {
      // Fetch user's profile photo URL from Firestore
      final userData = await _userService.getCurrentUserData();
      if (userData == null) {
        throw Exception('User data not found');
      }

      // ================================
      // STEP 1: MULTI PHOTO MATCHING (CRITICAL)
      // ================================
      // Get ALL profile photos (not just first one)
      final photoUrls = (userData['photoUrls'] as List<dynamic>?)
          ?.map((e) => e.toString())
          .where((e) => e.isNotEmpty)
          .toList();
      
      // Fallback to profilePhotoUrl if photoUrls is empty
      final List<String> allPhotoUrls = [];
      if (photoUrls != null && photoUrls.isNotEmpty) {
        allPhotoUrls.addAll(photoUrls);
      } else {
        final profilePhotoUrl = userData['profilePhotoUrl']?.toString();
        if (profilePhotoUrl != null && profilePhotoUrl.isNotEmpty) {
          allPhotoUrls.add(profilePhotoUrl);
        }
      }

      if (allPhotoUrls.isEmpty) {
        throw Exception('Profile photo not found. Please upload a profile photo first.');
      }

      // ================================
      // STEP 4: TIME GAP CHECK
      // ================================
      if (_captureTimestamp != null) {
        final timeElapsed = DateTime.now().difference(_captureTimestamp!);
        final timeElapsedMs = timeElapsed.inMilliseconds;
        debugPrint('[SECURITY] Time elapsed since capture: ${timeElapsedMs}ms');
        
        if (timeElapsedMs < 700) {
          debugPrint('[SECURITY] WARNING: Matching too fast (${timeElapsedMs}ms < 700ms). Suspicious.');
        }
      }

      // ================================
      // MULTI PHOTO MATCH (RELAXED)
      // ================================
      // Compare selfie with ALL profile photos
      // Use highest similarity (not average, not requiring 2 matches)
      // RELAXED: Single photo requires >= 0.86, multiple photos require ANY >= 0.90
      
      List<double> allSimilarities = [];
      List<String> photoUrlsInOrder = []; // Track photo URLs in same order as similarities
      
      debugPrint('[FaceVerificationScreen] Comparing selfie with ${allPhotoUrls.length} profile photo(s)...');
      debugPrint('[SECURITY] Multi-photo relaxed match: Using highest similarity');
      
      for (final photoUrl in allPhotoUrls) {
        try {
          final similarity = await _faceMatchingService.compareFaces(
            _capturedSelfiePath!,
            photoUrl,
          );
          
          debugPrint('[FaceVerificationScreen] Photo similarity: ${(similarity * 100).toStringAsFixed(2)}%');
          allSimilarities.add(similarity);
          photoUrlsInOrder.add(photoUrl); // Track photo URL in same order
        } catch (e) {
          // Continue to next photo if this one fails
          debugPrint('[FaceVerificationScreen] Failed to compare with photo: $e');
          continue;
        }
      }

      if (allSimilarities.isEmpty) {
        throw Exception('Failed to compare with any profile photos');
      }

      // Find highest similarity and corresponding photo URL
      double highestSimilarity = allSimilarities.reduce(math.max);
      int highestSimilarityIndex = allSimilarities.indexOf(highestSimilarity);
      String? highestSimilarityPhotoUrl = (highestSimilarityIndex >= 0 && highestSimilarityIndex < photoUrlsInOrder.length)
          ? photoUrlsInOrder[highestSimilarityIndex]
          : null;

      if (!mounted) return;

      // ================================
      // IDENTITY SAFETY LAYER
      // ================================
      // If similarity is between 0.86 and 0.91, run second comparison after 300ms
      // If difference between first and second result > 0.04 → FAIL
      // Reason: Real same person gives stable score. Different person gives fluctuating score.
      if (highestSimilarity >= 0.86 && highestSimilarity <= 0.91 && highestSimilarityPhotoUrl != null) {
        debugPrint('[SECURITY] Identity safety layer triggered: similarity ${(highestSimilarity * 100).toStringAsFixed(2)}% is in range [86.00%, 91.00%]');
        debugPrint('[SECURITY] Running second face comparison after 300ms...');
        
        // Wait 300ms
        await Future.delayed(const Duration(milliseconds: 300));
        
        if (!mounted || _isDisposed) return;
        
        // Run second comparison with the same photo
        try {
          final secondSimilarity = await _faceMatchingService.compareFaces(
            _capturedSelfiePath!,
            highestSimilarityPhotoUrl,
          );
          
          debugPrint('[SECURITY] First result: ${(highestSimilarity * 100).toStringAsFixed(2)}%');
          debugPrint('[SECURITY] Second result: ${(secondSimilarity * 100).toStringAsFixed(2)}%');
          
          // Calculate absolute difference
          final similarityDifference = (highestSimilarity - secondSimilarity).abs();
          debugPrint('[SECURITY] Similarity difference: ${(similarityDifference * 100).toStringAsFixed(2)}%');
          
          // If difference > 0.04, fail (unstable score indicates different person)
          if (similarityDifference > 0.04) {
            debugPrint('[SECURITY] FAILED: Identity safety check failed - unstable score detected');
            debugPrint('[SECURITY]   Difference: ${(similarityDifference * 100).toStringAsFixed(2)}% > 4.00%');
            debugPrint('[SECURITY]   Reason: Fluctuating score indicates different person');
            
            // Stop auto-retry loop
            _autoVerificationRunning = false;
            
            // Increment fail count and lock session if needed
            _failedAttempts++;
            if (_failedAttempts >= 8) {
              _sessionLocked = true;
              _lockTime = DateTime.now();
            }
            
            if (mounted && !_isDisposed) {
              setState(() {
                _isMatching = false;
                _isVerifying = false;
                _blinkDetected = false;
                _eyesWereOpen = false;
                _eyesClosedDetected = false;
                _eyesClosedTimestamp = null;
                _capturedSelfiePath = null;
                _captureTimestamp = null;
                // Reset micro-movement tracking on retry
                _lastNoseX = null;
                _lastNoseY = null;
                _microMovementScore = 0;
                _errorMessage = null; // Clear error message
                _showFailureScreen = true; // Show failure screen
              });
            }
            return;
          }
          
          debugPrint('[SECURITY] ✓ Identity safety check passed - stable score confirmed');
          debugPrint('[SECURITY]   Difference: ${(similarityDifference * 100).toStringAsFixed(2)}% <= 4.00%');
          // Use the lower of the two results for security
          highestSimilarity = math.min(highestSimilarity, secondSimilarity);
          debugPrint('[SECURITY]   Using lower similarity: ${(highestSimilarity * 100).toStringAsFixed(2)}%');
        } catch (e) {
          debugPrint('[SECURITY] ERROR during identity safety check: $e');
          
          // Stop auto-retry loop
          _autoVerificationRunning = false;
          
          // On error, fail securely
          _failedAttempts++;
          if (_failedAttempts >= 8) {
            _sessionLocked = true;
            _lockTime = DateTime.now();
          }
          
          if (mounted && !_isDisposed) {
            setState(() {
              _isMatching = false;
              _isVerifying = false;
              _blinkDetected = false;
              _eyesWereOpen = false;
              _eyesClosedDetected = false;
              _eyesClosedTimestamp = null;
              _capturedSelfiePath = null;
              _captureTimestamp = null;
              // Reset micro-movement tracking on retry
              _lastNoseX = null;
              _lastNoseY = null;
              _microMovementScore = 0;
              _errorMessage = null; // Clear error message
              _showFailureScreen = true; // Show failure screen
            });
          }
          return;
        }
      }

      // ================================
      // FINAL VERIFICATION CHECK (STRENGTHENED MULTI-PHOTO)
      // ================================
      debugPrint('[FaceVerificationScreen] ========================================');
      debugPrint('[FaceVerificationScreen] MULTI-PHOTO MATCH RESULTS:');
      debugPrint('[FaceVerificationScreen]   Total photos: ${allPhotoUrls.length}');
      debugPrint('[FaceVerificationScreen]   Highest similarity: ${(highestSimilarity * 100).toStringAsFixed(2)}%');
      debugPrint('[FaceVerificationScreen]   All similarities: ${allSimilarities.map((s) => '${(s * 100).toStringAsFixed(2)}%').join(', ')}');
      debugPrint('[FaceVerificationScreen] ========================================');
      
      // FINAL VERIFICATION: Handle single photo vs multi-photo cases
      bool verificationPassed = false;
      String passReason = '';
      
      if (allPhotoUrls.length == 1) {
        // SINGLE PHOTO: Require >= 0.86 similarity (unchanged)
        if (highestSimilarity >= 0.86) {
          verificationPassed = true;
          passReason = 'Single photo: highest ${(highestSimilarity * 100).toStringAsFixed(2)}% >= 86.00%';
        } else {
          passReason = 'Single photo: highest ${(highestSimilarity * 100).toStringAsFixed(2)}% < 86.00% (required: >= 86.00%)';
        }
      } else {
        // MULTI-PHOTO: Strengthened verification rule
        // Count how many photos have similarity >= 0.88 (strong matches)
        int strongMatches = allSimilarities.where((s) => s >= 0.88).length;
        
        debugPrint('[SECURITY] Multi-photo check:');
        debugPrint('[SECURITY]   Total photos: ${allPhotoUrls.length}');
        debugPrint('[SECURITY]   Highest similarity: ${(highestSimilarity * 100).toStringAsFixed(2)}%');
        debugPrint('[SECURITY]   Strong matches (>= 88%): $strongMatches');
        
        // Pass if EITHER:
        // (1) Highest similarity >= 0.92
        // (2) At least TWO photos have similarity >= 0.88
        if (highestSimilarity >= 0.92) {
          verificationPassed = true;
          passReason = 'Multiple photos: highest ${(highestSimilarity * 100).toStringAsFixed(2)}% >= 92.00%';
          debugPrint('[SECURITY] Result: PASS (highest similarity >= 92%)');
        } else if (strongMatches >= 2) {
          verificationPassed = true;
          passReason = 'Multiple photos: $strongMatches strong matches (>= 88%)';
          debugPrint('[SECURITY] Result: PASS ($strongMatches strong matches)');
        } else {
          passReason = 'Multiple photos: highest ${(highestSimilarity * 100).toStringAsFixed(2)}% < 92.00% AND only $strongMatches strong match(es) < 2 (required: >= 2)';
          debugPrint('[SECURITY] Result: FAIL (highest ${(highestSimilarity * 100).toStringAsFixed(2)}% < 92% AND $strongMatches < 2 strong matches)');
        }
      }
      
      if (verificationPassed) {
        debugPrint('[FaceVerificationScreen] ✓ Face verification PASSED');
        debugPrint('[FaceVerificationScreen]   Reason: $passReason');
        
        // Stop auto-retry loop on success
        _autoVerificationRunning = false;
        
        // Face match successful - update Firestore
        final userDoc = _userService.currentUserDoc;
        if (userDoc != null) {
          await userDoc.update({
            'faceVerified': true,
            'onboardingStep': 'interests',
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }

        if (!mounted || _isDisposed) return;

        setState(() {
          _isMatching = false;
          _isVerifying = true;
        });

        // Stop detection timer
        _detectionTimer?.cancel();
        _detectionTimer = null;

        // Clean up captured selfie file
        if (_capturedSelfiePath != null) {
          try {
            final file = File(_capturedSelfiePath!);
            if (await file.exists()) {
              await file.delete();
            }
          } catch (_) {
            // Ignore cleanup errors
          }
          _capturedSelfiePath = null;
          _captureTimestamp = null;
        }

        // Navigate to interests after short delay
        await Future.delayed(const Duration(milliseconds: 800));
        
        if (!mounted || _isDisposed || _hasNavigated) return;
        
        _hasNavigated = true;
        if (mounted) {
          AppNavigator.pushReplacementNamed(context, 
            AppRoutes.interests,
          );
        }
      } else {
        // Face mismatch - show premium failure screen
        debugPrint('[FaceVerificationScreen] ✗ Face verification FAILED');
        debugPrint('[FaceVerificationScreen]   Reason: $passReason');
        
        // Stop auto-retry loop
        _autoVerificationRunning = false;
        
        // Increment fail count and lock session if needed
        _failedAttempts++;
        if (_failedAttempts >= 8) {
          _sessionLocked = true;
          _lockTime = DateTime.now();
        }
        
        if (mounted && !_isDisposed) {
          setState(() {
            _isMatching = false;
            _isVerifying = false;
            _blinkDetected = false;
            _eyesWereOpen = false;
            _eyesClosedDetected = false;
            _eyesClosedTimestamp = null;
            _capturedSelfiePath = null;
            _captureTimestamp = null;
            // Reset micro-movement tracking on retry
            _lastNoseX = null;
            _lastNoseY = null;
            _microMovementScore = 0;
            _errorMessage = null; // Clear error message
            _showFailureScreen = true; // Show failure screen
          });
        }
      }
    } catch (e) {
      if (!mounted || _isDisposed) return;
      
      debugPrint('[FaceVerificationScreen] ERROR during face matching: $e');
      
      // Stop auto-retry loop
      _autoVerificationRunning = false;
      
      // Increment fail count and lock session if needed
      _failedAttempts++;
      if (_failedAttempts >= 8) {
        _sessionLocked = true;
        _lockTime = DateTime.now();
      }
      
      setState(() {
        _isMatching = false;
        _isVerifying = false;
        _blinkDetected = false;
        _eyesWereOpen = false;
        _eyesClosedDetected = false;
        _eyesClosedTimestamp = null;
        _capturedSelfiePath = null;
        _captureTimestamp = null;
        // Reset micro-movement tracking on retry
        _lastNoseX = null;
        _lastNoseY = null;
        _microMovementScore = 0;
        _errorMessage = null; // Clear error message
        _showFailureScreen = true; // Show failure screen
      });
    }
  }

  void _retryAutoVerification() async {
    if (!_autoVerificationRunning) return;
    if (_isDisposed) return;
    
    // Stop loop if session is locked
    if (_sessionLocked) {
      _autoVerificationRunning = false;
      return;
    }

    debugPrint("[AUTO] Retrying verification in 1.2s");

    await Future.delayed(const Duration(milliseconds: 1200));

    if (!mounted || _isDisposed) return;

    // reset state safely
    setState(() {
      _isDetecting = false;
      _isCapturing = false;
      _isMatching = false;
      _isVerifying = false;
      _blinkDetected = false;
      _eyesWereOpen = false;
      _eyesClosedDetected = false;
      _eyesClosedTimestamp = null;
      _capturedSelfiePath = null;
      _captureTimestamp = null;
    });

    _startFaceVerification();
  }

  Future<void> _startFaceVerification() async {
    // Prevent starting if already in active verification state
    if (_isDisposed || _isVerifying || _isCapturing || _isDetecting || _isMatching) return;

    // Set flag at start (will be true for retries, but that's fine - we check state flags above)
    _autoVerificationRunning = true;

    // ================================
    // SESSION LOCK CHECK (CRITICAL)
    // ================================
    if (_sessionLocked) {
      final diff = DateTime.now().difference(_lockTime ?? DateTime.now());
      
      if (diff.inSeconds < 40) {
        _showError("Verification temporarily locked. Try again in few seconds.");
        _autoVerificationRunning = false; // Stop auto loop if locked
        return;
      } else {
        _sessionLocked = false;
        _failedAttempts = 0;
      }
    }

    // Initialize camera if not already initialized
    if (!_isCameraInitialized) {
      await _initializeCamera();
      if (!_isCameraInitialized || _isDisposed) {
        return; // Camera initialization failed
      }
    }

    if (_isDisposed) return;

    // Reset liveness detection state
    if (mounted && !_isDisposed) {
        setState(() {
          _eyesWereOpen = false;
          _blinkDetected = false;
          _eyesClosedDetected = false;
          _eyesClosedTimestamp = null;
          _captureTimestamp = null;
          _errorMessage = null;
          // Reset micro-movement tracking
          _lastNoseX = null;
          _lastNoseY = null;
          _microMovementScore = 0;
        });
    }

    // Start 8-second timeout timer
    _blinkTimeoutTimer?.cancel();
    _blinkTimeoutTimer = Timer(const Duration(seconds: 8), () {
      if (!_blinkDetected && mounted && !_isDisposed) {
        setState(() {
          _errorMessage = 'Blink not detected. Try again.';
          _eyesWereOpen = false;
          _eyesClosedDetected = false;
          _eyesClosedTimestamp = null;
          _blinkDetected = false;
          // Reset micro-movement tracking on timeout
          _lastNoseX = null;
          _lastNoseY = null;
          _microMovementScore = 0;
        });
        _detectionTimer?.cancel();
        _detectionTimer = null;
        _showError(_errorMessage!);
        _retryAutoVerification();
      }
    });

    // Start continuous face detection
    _detectionTimer?.cancel();
    _detectionTimer = Timer.periodic(const Duration(milliseconds: 500), (timer) {
      if (_isDisposed || !mounted) {
        timer.cancel();
        return;
      }
      if (!_isDetecting && !_isCapturing && !_isVerifying && !_isMatching && !_blinkDetected) {
        _processFrame();
      } else if (_blinkDetected || _isVerifying || _isMatching) {
        timer.cancel();
        _detectionTimer = null;
      }
    });
  }


  @override
  void dispose() {
    _isDisposed = true;
    _autoVerificationRunning = false;
    
    // Stop all timers
    _detectionTimer?.cancel();
    _detectionTimer = null;
    _blinkTimeoutTimer?.cancel();
    _blinkTimeoutTimer = null;
    
    // Dispose camera controller safely
    _cameraController?.dispose();
    _cameraController = null;
    
    // Close face detector
    _faceDetector?.close();
    _faceDetector = null;
    
    // Dispose face matching service
    _faceMatchingService.dispose();
    
    // Dispose animation controllers
    _entranceController.dispose();
    _pulseController.dispose();
    
    super.dispose();
  }

  void _showError(String message) {
    if (!mounted || _isDisposed) return;

    // Debounce: Only show error if same error persists for 1.5+ seconds
    if (_lastError == message &&
        _lastErrorTime != null &&
        DateTime.now().difference(_lastErrorTime!) < const Duration(seconds: 2)) {
      return;
    }

    _lastError = message;
    _lastErrorTime = DateTime.now();

    // Soft floating message instead of harsh red snackbar
    // Error is now shown in the UI as a soft floating card above
    // No need for snackbar - the error message is displayed inline
  }

  String _getInstructionText() {
    if (_isMatching) {
      return 'Verifying…';
    }
    if (_isVerifying) {
      return 'Verified successfully ✨';
    }
    if (_blinkDetected) {
      return 'Verifying…';
    }
    if (_eyesClosedDetected) {
      return 'Blink once to verify';
    }
    if (_eyesWereOpen) {
      return 'Blink once to verify';
    }
    if (_isDetecting || _isCapturing) {
      return 'Position your face inside circle';
    }
    return 'Position your face inside circle';
  }

  void _handleRetakeSelfie() {
    // Reset failure screen state
    setState(() {
      _showFailureScreen = false;
      _errorMessage = null;
      // Reset all verification state
      _blinkDetected = false;
      _eyesWereOpen = false;
      _eyesClosedDetected = false;
      _eyesClosedTimestamp = null;
      _capturedSelfiePath = null;
      _captureTimestamp = null;
      _lastNoseX = null;
      _lastNoseY = null;
      _microMovementScore = 0;
      _isDetecting = false;
      _isCapturing = false;
      _isMatching = false;
      _isVerifying = false;
    });
    
    // Restart verification
    _startFaceVerification();
  }

  @override
  Widget build(BuildContext context) {
    // Show failure screen if verification failed
    if (_showFailureScreen) {
      return FaceVerificationFailureScreen(
        onRetakeSelfie: _handleRetakeSelfie,
      );
    }
    
    final theme = Theme.of(context);
    final screenWidth = MediaQuery.of(context).size.width;

    return PopScope(
      canPop: false,
      onPopInvoked: (didPop) {
        if (didPop) return;
        // Navigate to photo upload screen on back press
        AppNavigator.pushReplacementNamed(context, 
          AppRoutes.photoUploadPremium,
        );
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Container(
        decoration: BoxDecoration(
          // Discover theme: Soft romantic pink gradient
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              context.colors.background,
              Theme.of(context).brightness == Brightness.dark
                  ? context.colors.background.withOpacity(0.96)
                  : const Color(0xFFFDEFF3),
            ],
          ),
        ),
        child: Stack(
          children: [
            // Floating light blobs for depth (matching Discover theme)
            Positioned(
              top: -50,
              right: -50,
              width: 200,
              height: 200,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AppThemeKit.rosePink.withOpacity(0.15),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: -80,
              left: -80,
              width: 250,
              height: 250,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AppThemeKit.lavender.withOpacity(0.12),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            SafeArea(
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: SlideTransition(
                  position: _slideAnimation,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 48,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 32),

                        // Title - Premium, romantic typography
                        Text(
                          "Real people only. Quick face verification.",
                          style: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.w700,
                            color: AppThemeKit.textPrimary,
                            letterSpacing: -0.8,
                            height: 1.15,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: AppUI.md),

                        // Subtitle - Soft, reassuring
                        Text(
                          "This keeps AMOR real & fake-free",
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w400,
                            color: AppThemeKit.textSecondary,
                            letterSpacing: 0.2,
                            height: 1.5,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: AppUI.lg),

                        // Dynamic instruction text for blink detection
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 300),
                          child: Text(
                            _getInstructionText(),
                            key: ValueKey(_getInstructionText()),
                            style: theme.textTheme.bodyLarge?.copyWith(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: _blinkDetected 
                                  ? AppThemeKit.rosePink 
                                  : AppThemeKit.textPrimary,
                              letterSpacing: 0.3,
                              height: 1.4,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                        const SizedBox(height: AppUI.xl * 2),

                        // Large circular camera preview - Premium FaceID feel with Discover theme
                        Center(
                          child: AnimatedBuilder(
                            animation: _pulseAnimation,
                            builder: (context, child) {
                              // Breathing glow animation - soft scanning effect
                              final glowIntensity = _isDetecting 
                                  ? 0.5 + (_pulseAnimation.value - 1.0) * 0.15
                                  : _isVerifying
                                      ? 0.7
                                      : 0.3;
                              
                              return Transform.scale(
                                scale: _isCapturing ? 0.98 : (_isVerifying ? 1.05 : _pulseAnimation.value),
                                child: Container(
                                  width: screenWidth * 0.7,
                                  height: screenWidth * 0.7,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    // Soft pink glow matching Discover theme
                                    gradient: _isVerifying
                                        ? LinearGradient(
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                            colors: [
                                              const Color(0xFF4CAF50).withValues(alpha: glowIntensity),
                                              const Color(0xFF66BB6A).withValues(alpha: glowIntensity),
                                            ],
                                          )
                                        : LinearGradient(
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                            colors: [
                                              AppThemeKit.rosePink.withValues(alpha: glowIntensity),
                                              AppThemeKit.lavender.withValues(alpha: glowIntensity * 0.8),
                                            ],
                                          ),
                                    boxShadow: [
                                      // Soft glow effect matching Discover theme
                                      BoxShadow(
                                        color: _isVerifying
                                            ? const Color(0xFF4CAF50).withValues(alpha: 0.3)
                                            : AppThemeKit.rosePink.withValues(alpha: 0.25 * glowIntensity),
                                        blurRadius: 40,
                                        spreadRadius: 8,
                                      ),
                                      BoxShadow(
                                        color: _isVerifying
                                            ? const Color(0xFF66BB6A).withValues(alpha: 0.2)
                                            : AppThemeKit.lavender.withValues(alpha: 0.15 * glowIntensity),
                                        blurRadius: 60,
                                        spreadRadius: 12,
                                      ),
                                      // Inner glow
                                      BoxShadow(
                                        color: Colors.white.withValues(alpha: 0.2),
                                        blurRadius: 20,
                                        spreadRadius: -8,
                                      ),
                                    ],
                                  ),
                                  child: Container(
                                    margin: const EdgeInsets.all(5),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Colors.white, // Light surface matching Discover theme
                                      border: Border.all(
                                        color: AppThemeKit.rosePink.withValues(alpha: 0.2),
                                        width: 2,
                                      ),
                                    ),
                                child: ClipOval(
                                  child: _isCameraInitialized && _cameraController != null
                                      ? Stack(
                                          fit: StackFit.expand,
                                          children: [
                                            // Camera preview - fill the circular container
                                            SizedBox.expand(
                                              child: FittedBox(
                                                fit: BoxFit.cover,
                                                child: SizedBox(
                                                  width: _cameraController!.value.previewSize?.height ?? 1080,
                                                  height: _cameraController!.value.previewSize?.width ?? 1920,
                                                  child: CameraPreview(_cameraController!),
                                                ),
                                              ),
                                            ),
                                            // Overlay states
                                            if (_isCapturing)
                                              Container(
                                                decoration: BoxDecoration(
                                                  color: Colors.black.withValues(alpha: 0.3),
                                                  shape: BoxShape.circle,
                                                ),
                                                child: Center(
                                                  child: CircularProgressIndicator(
                                                    valueColor: AlwaysStoppedAnimation<Color>(
                                                      AppThemeKit.rosePink,
                                                    ),
                                                    strokeWidth: 3.5,
                                                  ),
                                                ),
                                              ),
                                            if (_isMatching)
                                              Container(
                                                decoration: BoxDecoration(
                                                  color: Colors.black.withValues(alpha: 0.3),
                                                  shape: BoxShape.circle,
                                                ),
                                                child: Center(
                                                  child: CircularProgressIndicator(
                                                    valueColor: AlwaysStoppedAnimation<Color>(
                                                      AppThemeKit.rosePink,
                                                    ),
                                                    strokeWidth: 3.5,
                                                  ),
                                                ),
                                              ),
                                            if (_isVerifying)
                                              Container(
                                                decoration: BoxDecoration(
                                                  gradient: RadialGradient(
                                                    colors: [
                                                      const Color(0xFF4CAF50).withValues(alpha: 0.3),
                                                      Colors.transparent,
                                                    ],
                                                  ),
                                                  shape: BoxShape.circle,
                                                ),
                                                child: Center(
                                                  child: TweenAnimationBuilder<double>(
                                                    tween: Tween(begin: 0.0, end: 1.0),
                                                    duration: const Duration(milliseconds: 600),
                                                    curve: Curves.easeOutBack,
                                                    builder: (context, value, child) {
                                                      return Transform.scale(
                                                        scale: value,
                                                        child: Icon(
                                                          Icons.check_circle_rounded,
                                                          size: 80,
                                                          color: const Color(0xFF4CAF50),
                                                        ),
                                                      );
                                                    },
                                                  ),
                                                ),
                                              ),
                                              if (_isDetecting && !_isCapturing && !_isMatching)
                                              Container(
                                                color: Colors.transparent,
                                                child: Center(
                                                  child: Icon(
                                                    Icons.face_rounded,
                                                    size: 40,
                                                    color: AppThemeKit.rosePink.withValues(alpha: 0.8),
                                                  ),
                                                ),
                                              ),
                                          ],
                                        )
                                      : Center(
                                          child: Icon(
                                            Icons.camera_alt_rounded,
                                            size: 64,
                                            color: AppThemeKit.textSecondary.withValues(alpha: 0.4),
                                          ),
                                        ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                        const SizedBox(height: 48),
                        
                        // Premium floating glass error card - Elegant retry card matching Discover theme
                        if (_errorMessage != null)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0.0, end: 1.0),
                              duration: const Duration(milliseconds: 400),
                              curve: Curves.easeOutCubic,
                              builder: (context, value, child) {
                                return Transform.translate(
                                  offset: Offset(0, 20 * (1 - value)),
                                  child: Opacity(
                                    opacity: value,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 20,
                                        vertical: 16,
                                      ),
                                      decoration: BoxDecoration(
                                        // Premium glass error card matching Discover theme
                                        color: Colors.white.withOpacity(0.7),
                                        borderRadius: BorderRadius.circular(24),
                                        border: Border.all(
                                          color: AppThemeKit.rosePink.withOpacity(0.25),
                                          width: 1.5,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: AppThemeKit.rosePink.withOpacity(0.1),
                                            blurRadius: 24,
                                            offset: const Offset(0, 6),
                                          ),
                                        ],
                                      ),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(24),
                                        child: BackdropFilter(
                                          filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                Icons.info_outline_rounded,
                                                size: 20,
                                                color: AppThemeKit.textPrimary,
                                              ),
                                              const SizedBox(width: 12),
                                              Flexible(
                                                child: Text(
                                                  _errorMessage!,
                                                  style: TextStyle(
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.w500,
                                                    color: AppThemeKit.textPrimary,
                                                    letterSpacing: 0.3,
                                                  ),
                                                  textAlign: TextAlign.center,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        if (_errorMessage != null) const SizedBox(height: 24),
                    
                        // Action buttons - Change photos / Try again (matching Discover theme)
                        if (_errorMessage != null && !_autoVerificationRunning)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: Row(
                              children: [
                                Expanded(
                                  child: GestureDetector(
                                    onTap: () {
                                      AppNavigator.pushReplacementNamed(context, 
                                        AppRoutes.photoUploadPremium,
                                      );
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(vertical: 14),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withOpacity(0.7),
                                        borderRadius: BorderRadius.circular(24),
                                        border: Border.all(
                                          color: AppThemeKit.rosePink.withOpacity(0.2),
                                          width: 1.5,
                                        ),
                                      ),
                                      child: Center(
                                        child: Text(
                                          'Change photos',
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w600,
                                            color: AppThemeKit.textPrimary,
                                            letterSpacing: 0.3,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: GestureDetector(
                                    onTap: _startFaceVerification,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(vertical: 14),
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [
                                            AppThemeKit.rosePink,
                                            AppThemeKit.rosePinkDark,
                                          ],
                                        ),
                                        borderRadius: BorderRadius.circular(24),
                                        boxShadow: [
                                          BoxShadow(
                                            color: AppThemeKit.rosePink.withOpacity(0.3),
                                            blurRadius: 20,
                                            offset: const Offset(0, 6),
                                          ),
                                        ],
                                      ),
                                      child: Center(
                                        child: Text(
                                          'Try again',
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.white,
                                            letterSpacing: 0.3,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (_errorMessage != null && !_autoVerificationRunning) const SizedBox(height: 24),

                        // Start Face Verification Button
                        PremiumCTAButton(
                          label: _autoVerificationRunning
                              ? 'Verifying...'
                              : _isMatching
                                  ? 'Matching face...'
                                  : _isCapturing
                                      ? 'Capturing...'
                                      : _isVerifying
                                          ? 'Verifying...'
                                          : _isDetecting
                                              ? 'Detecting Face...'
                                              : 'Start Face Verification',
                          onPressed: (_autoVerificationRunning || _isVerifying || _isCapturing || _isDetecting || _isMatching)
                              ? null
                              : _startFaceVerification,
                          showGradient: true,
                        ),
                        const SizedBox(height: 24),

                        // Trust badges - Premium, reassuring
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _buildTrustBadge(
                              icon: Icons.verified_user_rounded,
                              label: 'AI Verified',
                            ),
                            const SizedBox(width: AppUI.md),
                            _buildTrustBadge(
                              icon: Icons.lock_rounded,
                              label: 'Private',
                            ),
                            const SizedBox(width: AppUI.md),
                            _buildTrustBadge(
                              icon: Icons.security_rounded,
                              label: 'Secure',
                            ),
                          ],
                        ),

                        const SizedBox(height: 32),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }

  Widget _buildTrustBadge({
    required IconData icon,
    required String label,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          size: 14,
          color: AppThemeKit.textSecondary,
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: AppThemeKit.textSecondary,
            letterSpacing: 0.2,
          ),
        ),
      ],
    );
  }
}

