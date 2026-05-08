class PremiumModel {
  static const debugCheck = "NEW_MODEL";
  const PremiumModel({
    required this.isPremium,
    required this.expiry,
    required this.soulmateGuessesLeft,
    required this.soulmateGuessResetAt,
    required this.directMessagesLeft,
    required this.boostsLeft,
    required this.sparksLeft,
    required this.lastSparkResetAt,
  });

  final bool isPremium;
  final DateTime? expiry;
  final int soulmateGuessesLeft;
  final DateTime? soulmateGuessResetAt;
  final int directMessagesLeft;
  final int boostsLeft;
  final int sparksLeft;
  final DateTime? lastSparkResetAt;

  /// Free users receive zero extra soulmate guesses.
  const PremiumModel.freeDefaults()
      : isPremium = false,
        expiry = null,
        soulmateGuessesLeft = 0,
        soulmateGuessResetAt = null,
        directMessagesLeft = 999,
        boostsLeft = 1,
        sparksLeft = 1,
        lastSparkResetAt = null;

  /// Premium users start with 10 guesses and a fresh reset timestamp.
  PremiumModel.premiumDefaults({this.expiry})
      : isPremium = true,
        soulmateGuessesLeft = 10,
        soulmateGuessResetAt = DateTime.now(),
        directMessagesLeft = 9999,
        boostsLeft = 999,
        sparksLeft = 5,
        lastSparkResetAt = DateTime.now();

  PremiumModel copyWith({
    bool? isPremium,
    DateTime? expiry,
    bool clearExpiry = false,
    int? soulmateGuessesLeft,
    DateTime? soulmateGuessResetAt,
    int? directMessagesLeft,
    int? boostsLeft,
    int? sparksLeft,
    DateTime? lastSparkResetAt,
  }) {
    return PremiumModel(
      isPremium: isPremium ?? this.isPremium,
      expiry: clearExpiry ? null : (expiry ?? this.expiry),
      soulmateGuessesLeft: soulmateGuessesLeft ?? this.soulmateGuessesLeft,
      soulmateGuessResetAt: soulmateGuessResetAt ?? this.soulmateGuessResetAt,
      directMessagesLeft: directMessagesLeft ?? this.directMessagesLeft,
      boostsLeft: boostsLeft ?? this.boostsLeft,
      sparksLeft: sparksLeft ?? this.sparksLeft,
      lastSparkResetAt: lastSparkResetAt ?? this.lastSparkResetAt,
    );
  }
}