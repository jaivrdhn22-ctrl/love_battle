import 'package:flutter/foundation.dart';

import '../data/dummy_data.dart';
import '../../features/profile/models/profile_model.dart';

class ChatMessage {
  ChatMessage({
    required this.id,
    required this.text,
    required this.fromMe,
    required this.sentAt,
  });

  final String id;
  final String text;
  final bool fromMe;
  final DateTime sentAt;
}

/// Phase‑1 in-memory social graph: likes, passes, matches, and chat threads.
class SocialState extends ChangeNotifier {
  final Set<String> _liked = <String>{};
  final Set<String> _passed = <String>{};
  final Set<String> _matched = <String>{};
  final Map<String, List<ChatMessage>> _threads = <String, List<ChatMessage>>{};

  Set<String> get likedIds => Set.unmodifiable(_liked);
  Set<String> get passedIds => Set.unmodifiable(_passed);
  Set<String> get matchedIds => Set.unmodifiable(_matched);

  List<ChatMessage> threadFor(String profileId) =>
      List.unmodifiable(_threads[profileId] ?? const <ChatMessage>[]);

  bool isLiked(String profileId) => _liked.contains(profileId);
  bool isPassed(String profileId) => _passed.contains(profileId);
  bool isMatched(String profileId) => _matched.contains(profileId);

  void like(AmityProfile profile) {
    _liked.add(profile.id);
    _passed.remove(profile.id);

    final didMatch = kMutualLikeProfileIds.contains(profile.id);
    if (didMatch) {
      _matched.add(profile.id);
      _threads.putIfAbsent(profile.id, () {
        return <ChatMessage>[
          ChatMessage(
            id: 'sys-${profile.id}',
            text: 'It’s a match! Say hi to ${profile.name}.',
            fromMe: false,
            sentAt: DateTime.now(),
          ),
        ];
      });
    }

    notifyListeners();
  }

  void pass(AmityProfile profile) {
    _passed.add(profile.id);
    _liked.remove(profile.id);
    notifyListeners();
  }

  void sendMessage(String profileId, String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    final list = _threads.putIfAbsent(profileId, () => <ChatMessage>[]);
    list.add(
      ChatMessage(
        id: 'm-${DateTime.now().microsecondsSinceEpoch}',
        text: trimmed,
        fromMe: true,
        sentAt: DateTime.now(),
      ),
    );

    // Light-weight auto-reply for Phase‑1 polish.
    if (list.length == 1 || list.length % 3 == 0) {
      list.add(
        ChatMessage(
          id: 'r-${DateTime.now().microsecondsSinceEpoch}',
          text: 'That sounds fun — tell me more.',
          fromMe: false,
          sentAt: DateTime.now(),
        ),
      );
    }

    notifyListeners();
  }
}

/// Singleton store for Phase‑1 (no backend).
final SocialState socialState = SocialState();


