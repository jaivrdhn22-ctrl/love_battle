import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Production-safe music API service for VPS music server.
/// 
/// Provides search and streaming functionality for profile music.
/// 
/// Usage:
/// ```dart
/// final results = await MusicApiService.searchSongs('query');
/// final streamUrl = MusicApiService.streamUrl('videoId123');
/// ```
class MusicApiService {
  static const String _baseUrl = 'https://meu.in.net';

  /// Extracts video ID from YouTube URL.
  /// 
  /// Supports formats:
  /// - https://youtube.com/watch?v=ABC123
  /// - https://www.youtube.com/watch?v=ABC123
  /// - https://youtu.be/ABC123
  /// Returns videoId or empty string if extraction fails
  static String _extractVideoId(String? url) {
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
        
        List<dynamic> resultsList = [];
        
        // Handle both list and map responses
        if (data is List) {
          resultsList = data;
        } else if (data is Map && data.containsKey('results')) {
          final results = data['results'];
          if (results is List) {
            resultsList = results;
          }
        }
        
        // Map API response to UI-expected format
        final mappedResults = <Map<String, dynamic>>[];
        for (final item in resultsList) {
          if (item is! Map) continue;
          
          final url = item['url']?.toString() ?? '';
          final videoId = _extractVideoId(url);
          
          // Skip items where videoId cannot be extracted
          if (videoId.isEmpty) {
            continue;
          }
          
          mappedResults.add({
            'title': item['title']?.toString() ?? '',
            'thumbnail': item['thumbnail']?.toString() ?? '',
            'videoId': videoId,
            'duration': item['duration']?.toString() ?? '',
          });
        }
        
        return mappedResults;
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

  /// Gets the stream URL for a video ID.
  /// 
  /// [videoId] - Video ID (from trackId or videoId field)
  /// Returns the full stream URL string
  /// Returns empty string on error (never throws)
  static String streamUrl(String videoId) {
    if (videoId.isEmpty) return '';

    try {
      // Backend expects FULL youtube URL, not videoId
      final youtubeUrl = "https://www.youtube.com/watch?v=$videoId";

      // Encode properly for query param
      final encodedUrl = Uri.encodeComponent(youtubeUrl);

      // Correct endpoint
      return 'https://meu.in.net/api/stream?url=$encodedUrl';
    } catch (e) {
      if (kDebugMode) {
        debugPrint('MusicApiService: Stream URL error: $e');
      }
      return '';
    }
  }
}

