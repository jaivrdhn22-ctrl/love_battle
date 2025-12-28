/// Model for soulmate compatibility questions
class SoulmateQuestion {
  final String id;
  final String question;
  final String optionA;
  final String optionB;

  const SoulmateQuestion({
    required this.id,
    required this.question,
    required this.optionA,
    required this.optionB,
  });
}

/// List of 12 soulmate compatibility questions
/// Each question has exactly 2 options
class SoulmateQuestions {
  static const List<SoulmateQuestion> questions = [
    SoulmateQuestion(
      id: 'q1',
      question: 'When it comes to weekends, you prefer:',
      optionA: 'Netflix & chill at home',
      optionB: 'Exploring new places & adventures',
    ),
    SoulmateQuestion(
      id: 'q2',
      question: 'Your ideal first date would be:',
      optionA: 'Coffee shop conversation',
      optionB: 'Fun activity like bowling or games',
    ),
    SoulmateQuestion(
      id: 'q3',
      question: 'In a relationship, you value:',
      optionA: 'Deep emotional connection',
      optionB: 'Adventure & trying new things together',
    ),
    SoulmateQuestion(
      id: 'q4',
      question: 'Your communication style is:',
      optionA: 'Text throughout the day',
      optionB: 'Call when it\'s important',
    ),
    SoulmateQuestion(
      id: 'q5',
      question: 'When dealing with conflict, you:',
      optionA: 'Talk it out immediately',
      optionB: 'Need space to process first',
    ),
    SoulmateQuestion(
      id: 'q6',
      question: 'Your energy level is:',
      optionA: 'Early bird, morning person',
      optionB: 'Night owl, late night vibes',
    ),
    SoulmateQuestion(
      id: 'q7',
      question: 'You prefer relationships that are:',
      optionA: 'Intense & passionate',
      optionB: 'Steady & comfortable',
    ),
    SoulmateQuestion(
      id: 'q8',
      question: 'When making decisions together, you:',
      optionA: 'Discuss & decide together',
      optionB: 'Trust your gut & go with it',
    ),
    SoulmateQuestion(
      id: 'q9',
      question: 'Your ideal way to spend time together:',
      optionA: 'Quality time, one-on-one',
      optionB: 'Group hangouts with friends',
    ),
    SoulmateQuestion(
      id: 'q10',
      question: 'You show love by:',
      optionA: 'Words of affirmation & affection',
      optionB: 'Acts of service & doing things',
    ),
    SoulmateQuestion(
      id: 'q11',
      question: 'When it comes to planning:',
      optionA: 'You like structure & plans',
      optionB: 'Spontaneous & go with the flow',
    ),
    SoulmateQuestion(
      id: 'q12',
      question: 'In a partner, you value:',
      optionA: 'Ambition & career focus',
      optionB: 'Work-life balance & relationships',
    ),
  ];
}

