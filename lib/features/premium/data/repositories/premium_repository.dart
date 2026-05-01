import '../models/premium_model.dart';

class PremiumRepository {
  PremiumRepository._();
  static final PremiumRepository instance = PremiumRepository._();

  PremiumModel _premiumState =
      const PremiumModel.freeDefaults(); // always overwritten by server sync

  PremiumModel loadPremiumState() {
    return _premiumState;
  }

  void savePremiumState(PremiumModel state) {
    _premiumState = state;
    // DEBUG: confirm sync
    print(
        "🔥 Premium state updated: isPremium=${state.isPremium}, expiry=${state.expiry}");
  }

  void reset() {
    _premiumState = const PremiumModel.freeDefaults();
  }
}
