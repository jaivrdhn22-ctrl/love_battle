class ProfilePrompt {
  final String promptId;
  final String question;
  final String answer;

  const ProfilePrompt({
    required this.promptId,
    required this.question,
    required this.answer,
  });

  /// Create ProfilePrompt from Firestore map
  factory ProfilePrompt.fromMap(Map<String, dynamic> map) {
    return ProfilePrompt(
      promptId: (map['promptId'] ?? map['id'])?.toString() ?? '',
      question: map['question']?.toString() ?? '',
      answer: map['answer']?.toString() ?? '',
    );
  }

  /// Convert ProfilePrompt to Firestore map
  Map<String, dynamic> toMap() {
    return {
      'promptId': promptId,
      'question': question,
      'answer': answer,
    };
  }

  ProfilePrompt copyWith({
    String? promptId,
    String? question,
    String? answer,
  }) {
    return ProfilePrompt(
      promptId: promptId ?? this.promptId,
      question: question ?? this.question,
      answer: answer ?? this.answer,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ProfilePrompt &&
          runtimeType == other.runtimeType &&
          promptId == other.promptId &&
          question == other.question &&
          answer == other.answer;

  @override
  int get hashCode => promptId.hashCode ^ question.hashCode ^ answer.hashCode;
}
