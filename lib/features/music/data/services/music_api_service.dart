import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../../data/models/music_package_model.dart';

/// Production-safe music API service for VPS music server.
/// 
/// Provides search and package-based streaming functionality for profile music.
/// 
/// Usage:
/// ```dart
/// final results = await MusicApiService.searchSongs('query');
/// ```
class MusicApiService {
  static const String _baseUrl = 'https://meu.in.net';

  /// In-flight [prepareTrack] calls keyed by video id (one VPS request per id).
  static final Map<String, Future<MusicPackage?>> _prepareInFlight = {};

  /// Extracts video ID from YouTube URL.
  /// 
  /// Supports formats:
  /// - https://youtube.com/watch?v=ABC123
  /// - https://www.youtube.com/watch?v=ABC123
  /// - https://youtu.be/ABC123
  /// Returns videoId or empty string if extraction fails
  static String extractVideoIdFromUrl(String? url) {
    if (url == null || url.isEmpty) {
      return '';
    }

    try {
      final uri = Uri.parse(url);
      
      // Handle watch?v= format
      final videoId = uri.queryParameters['v'];
      if (videoId != null && videoId.isNotEmpty) {
        return videoId;
      }
      
      // Handle youtu.be/ format
      if (uri.host.contains('youtu.be')) {
        final pathSegments = uri.pathSegments;
        if (pathSegments.isNotEmpty) {
          final id = pathSegments.last;
          // Remove any query parameters from the path segment
          return id.split('?').first;
        }
      }
      
      return '';
    } catch (e) {
      if (kDebugMode) {
        debugPrint('MusicApiService: Failed to extract videoId from URL: $url');
      }
      return '';
    }
  }

  /// Searches for songs on the VPS music server.
  /// 
  /// [query] - Search query string
  /// Returns List<Map<String, dynamic>> with song results
  /// Returns empty list on error (never throws)
  static Future<List<Map<String, dynamic>>> searchSongs(String query) async {
    if (query.isEmpty) {
      return [];
    }

    try {
      final uri = Uri.parse('$_baseUrl/api/search').replace(
        queryParameters: {'q': query},
      );

      final response = await http.get(uri).timeout(
        const Duration(seconds: 10),
        onTimeout: () {
          throw TimeoutException('Search request timed out');
        },
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        if (data is! Map || data['results'] is! List) {
          return [];
        }

        final List resultsList = data['results'];

        return resultsList.map<Map<String, dynamic>>((item) {
          return {
            'title': item['title']?.toString() ?? '',
            'thumbnail': item['thumbnail']?.toString() ?? '',
            'videoId': item['videoId']?.toString() ?? '',
            'duration': item['duration']?.toString() ?? '',
          };
        }).toList();
      } else {
        if (kDebugMode) {
          debugPrint('MusicApiService: Search failed with status ${response.statusCode}');
        }
        return [];
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('MusicApiService: Search error: $e');
      }
      return [];
    }
  }

  /// Prepares a track for package-based music loading.
  /// 
  /// [videoId] - Video ID to prepare
  /// Returns MusicPackage on success, null on error (never throws)
  static Future<MusicPackage?> prepareTrack(String videoId) async {
    if (videoId.isEmpty) return null;

    final inFlight = _prepareInFlight[videoId];
    if (inFlight != null) {
      if (kDebugMode) {
        debugPrint(
          '[MusicTrace] MusicApiService.prepareTrack DEDUP videoId=$videoId',
        );
      }
      return inFlight;
    }

    final future = _prepareTrackOnce(videoId);
    _prepareInFlight[videoId] = future;
    try {
      return await future;
    } finally {
      if (identical(_prepareInFlight[videoId], future)) {
        _prepareInFlight.remove(videoId);
      }
    }
  }

  static Future<MusicPackage?> _prepareTrackOnce(String videoId) async {
    try {
      final uri = Uri.parse('$_baseUrl/api/music/prepare');

      if (kDebugMode) {
        debugPrint('[MusicTrace] MusicApiService.prepareTrack videoId=$videoId');
      }

      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'videoId': videoId}),
      ).timeout(
        const Duration(seconds: 15),
        onTimeout: () {
          throw TimeoutException('Prepare request timed out');
        },
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data is Map<String, dynamic>) {
          final package = MusicPackage.fromJson(data);
          if (kDebugMode) {
            debugPrint(
              '[MusicTrace] MusicApiService.prepareTrack OK '
              'streamUrl=${package.streamUrl}',
            );
          }
          return package;
        }
      }

      if (kDebugMode) {
        debugPrint(
          '[MusicTrace] MusicApiService.prepareTrack FAILED '
          'status=${response.statusCode} body=${response.body}',
        );
      }

      return null;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[MusicTrace] MusicApiService.prepareTrack error: $e');
      }
      return null;
    }
  }
}

