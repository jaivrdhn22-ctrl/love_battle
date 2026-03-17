import '../../../shared/services/like_service.dart';
import '../../../shared/services/user_service.dart';
import '../../profile/models/profile_model.dart';

class LikedYouRepository {
  final LikeService _likeService;
  final UserService _userService;

  LikedYouRepository({
    LikeService? likeService,
    UserService? userService,
  })  : _likeService = likeService ?? LikeService(),
        _userService = userService ?? UserService();

  Stream<List<AmityProfile>> getLikedUsers() {
    return _likeService
        .getLikedByUserIds()
        .asyncMap((List<String> userIds) async {
          if (userIds.isEmpty) return <AmityProfile>[];

          try {
            return await _userService.getProfilesByIds(userIds);
          } catch (_) {
            return <AmityProfile>[];
          }
        });
  }
}