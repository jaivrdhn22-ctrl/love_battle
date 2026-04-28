import '../data/models/premium_model.dart';
import '../data/repositories/premium_repository.dart';

class PremiumService {
  PremiumService._();
  static final PremiumService instance = PremiumService._();
  factory PremiumService() => instance;

  final PremiumRepository _repository = PremiumRepository.instance;

  PremiumModel get _state => _repository.loadPremiumState();

  bool get isPremium => _state.isPremium;

  int get soulmateGuessesLeft => _state.soulmateGuessesLeft;
  int get directMessagesLeft => _state.directMessagesLeft;
  int get boostsLeft => _state.boostsLeft;

  bool canUseExtraSoulmateGuess() {
    return isPremium || soulmateGuessesLeft > 0;
  }

  bool canSendDirectMessage() {
    return isPremium || directMessagesLeft > 0;
  }

  bool consumeSoulmateGuess() {
    if (isPremium) return true;
    if (soulmateGuessesLeft <= 0) return false;

    _repository.savePremiumState(
      _state.copyWith(soulmateGuessesLeft: soulmateGuessesLeft - 1),
    );
    return true;
  }

  bool consumeDirectMessage() {
    if (isPremium) return true;
    if (directMessagesLeft <= 0) return false;

    _repository.savePremiumState(
      _state.copyWith(directMessagesLeft: directMessagesLeft - 1),
    );
    return true;
  }

  void setPremiumState(PremiumModel model) {
    _repository.savePremiumState(model);
  }

  void setPremiumMock(bool value) {
    _repository.savePremiumState(
      PremiumModel(
        isPremium: value,
        expiry: null,
        soulmateGuessesLeft: 3,
        directMessagesLeft: 3,
        boostsLeft: 1,
      ),
    );
  }
}
