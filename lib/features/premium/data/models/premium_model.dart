class PremiumModel {
  const PremiumModel({
    required this.isPremium,
    required this.expiry,
    required this.soulmateGuessesLeft,
    required this.directMessagesLeft,
    required this.boostsLeft,
    required this.sparksLeft,
    required this.lastSparkResetAt,
  });

  final bool isPremium;
  final DateTime? expiry;
  final int soulmateGuessesLeft;
  final int directMessagesLeft;
  final int boostsLeft;
  final int sparksLeft;
  final DateTime? lastSparkResetAt;

  const PremiumModel.freeDefaults()
      : isPremium = false,
        expiry = null,
        soulmateGuessesLeft = 999,
        directMessagesLeft = 999,
        boostsLeft = 1,
        sparksLeft = 1,
        lastSparkResetAt = null;

  PremiumModel.premiumDefaults({
    this.expiry,
  })  : isPremium = true,
        soulmateGuessesLeft = 9999,
        directMessagesLeft = 9999,
        boostsLeft = 999,
        sparksLeft = 5,
        lastSparkResetAt = DateTime.now();

  PremiumModel copyWith({
    bool? isPremium,
    DateTime? expiry,
    bool clearExpiry = false,
    int? soulmateGuessesLeft,
    int? directMessagesLeft,
    int? boostsLeft,
    int? sparksLeft,
    DateTime? lastSparkResetAt,
  }) {
    return PremiumModel(
      isPremium: isPremium ?? this.isPremium,
      expiry: clearExpiry ? null : (expiry ?? this.expiry),
      soulmateGuessesLeft: soulmateGuessesLeft ?? this.soulmateGuessesLeft,
      directMessagesLeft: directMessagesLeft ?? this.directMessagesLeft,
      boostsLeft: boostsLeft ?? this.boostsLeft,
      sparksLeft: sparksLeft ?? this.sparksLeft,
      lastSparkResetAt: lastSparkResetAt ?? this.lastSparkResetAt,
    );
  }
}
