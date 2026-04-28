import '../models/premium_model.dart';

class PremiumRepository {
  PremiumRepository._();
  static final PremiumRepository instance = PremiumRepository._();

  PremiumModel _premiumState = const PremiumModel.freeDefaults();

  PremiumModel loadPremiumState() {
    return _premiumState;
  }

  void savePremiumState(PremiumModel state) {
    _premiumState = state;
  }

  void reset() {
    _premiumState = const PremiumModel.freeDefaults();
  }
}
