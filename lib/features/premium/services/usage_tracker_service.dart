import 'premium_service.dart';

class UsageTrackerService {
  UsageTrackerService._();
  static final UsageTrackerService instance = UsageTrackerService._();
  factory UsageTrackerService() => instance;

  final PremiumService _premiumService = PremiumService.instance;

  // 🔒 Deprecated: handled by PremiumService now
  void resetDailyLimits() {
    // intentionally empty
  }

  // 🔒 Deprecated: handled by PremiumService now
  void resetGameLimits() {
    // intentionally empty
  }
}