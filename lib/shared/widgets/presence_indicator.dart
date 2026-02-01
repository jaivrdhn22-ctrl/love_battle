import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class PresenceIndicator extends StatelessWidget {
  final String userId;
  final bool showOnlineStatus;

  const PresenceIndicator({
    super.key,
    required this.userId,
    required this.showOnlineStatus,
  });

  @override
  Widget build(BuildContext context) {
    // Early return if current user doesn't show online status
    if (!showOnlineStatus) {
      return const SizedBox.shrink();
    }

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('presence')
          .doc(userId)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData || !snapshot.data!.exists) {
          return const SizedBox.shrink();
        }

        final data = snapshot.data!.data() as Map<String, dynamic>?;
        if (data == null) {
          return const SizedBox.shrink();
        }

        final isOnline = data['isOnline'] as bool? ?? false;
        final otherUserShowOnlineStatus = data['showOnlineStatus'] as bool? ?? true;

        // 🔒 HARD UI GATE — NO PRIVACY LEAK POSSIBLE
        if (!otherUserShowOnlineStatus) {
          return const SizedBox.shrink();
        }

        if (!isOnline) {
          return const SizedBox.shrink();
        }

        // ✅ ONLINE DOT — ONLY REACHES HERE IF ALL RULES PASS
        return Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: const Color(0xFF4CAF50),
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF4CAF50).withOpacity(0.4),
                blurRadius: 4,
                spreadRadius: 1,
              ),
            ],
          ),
        );
      },
    );
  }
}