import '../data/models/premium_model.dart';
import 'premium_service.dart';

class UsageTrackerService {
  UsageTrackerService._();
  static final UsageTrackerService instance = UsageTrackerService._();
  factory UsageTrackerService() => instance;

  final PremiumService _premiumService = PremiumService.instance;

  void resetDailyLimits() {
    final current = _premiumService.isPremium
        ? const PremiumModel.premiumDefaults()
        : const PremiumModel.freeDefaults();
    _premiumService.setPremiumState(current);
  }

  void resetGameLimits() {
    final current = _premiumService.isPremium
        ? const PremiumModel.premiumDefaults()
        : const PremiumModel.freeDefaults();
    _premiumService.setPremiumState(current);
  }
}
