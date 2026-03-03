import '../services/music_api_service.dart';
import '../models/music_package_model.dart';

class MusicRepository {
  static Future<List<Map<String, dynamic>>> searchSongs(String query) {
    return MusicApiService.searchSongs(query);
  }

  static Future<MusicPackage?> prepareTrack(String videoId) {
    return MusicApiService.prepareTrack(videoId);
  }
}
