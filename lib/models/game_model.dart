import 'dart:math';

class ChallengePrompt {
  final String text;
  final String category;

  const ChallengePrompt(this.text, this.category);
}

class ChallengePrompts {
  static const List<ChallengePrompt> list = [
    ChallengePrompt('يا صفيحة زبالة متحركة', 'إيفيه فيلم الناظر'),
    ChallengePrompt('القرش الأبيض لليوم الأسود', 'مثل شعبي'),
    ChallengePrompt('محدش بياكلها بالساهل', 'حكمة شعبية'),
    ChallengePrompt('أنا مش شايف فيكم حد', 'أكشن وتحدي'),
    ChallengePrompt('شفت التنين يا علي؟', 'إيفيه فول الصين العظيم'),
    ChallengePrompt('يا فتاح يا عليم يا رزاق يا كريم', 'صباح الخير والرزق'),
    ChallengePrompt('القرد في عين أمه غزال', 'مثل شعبي كوميدي'),
    ChallengePrompt('سيبك منه دماغه نشفت خلاص', 'قفشة مصرية'),
    ChallengePrompt('إيه العملة دي يا باشا؟', 'إيفيه سينما'),
    ChallengePrompt('الواحد مبيتعلمش ببلاش', 'حكمة حقيقية'),
    ChallengePrompt('أنا جايلك من المستقبل وبقولك بلاش', 'خيال علمي وكوميديا'),
    ChallengePrompt('كده رضا وكده فضل ونعمة', 'فيلم كده رضا'),
  ];

  static ChallengePrompt getRandom() {
    final rand = Random();
    return list[rand.nextInt(list.length)];
  }
}

enum GamePhase {
  welcome,       // Select names, rounds, explanation
  p1Prepare,     // P1 prompt & privacy check
  p1Recording,   // P1 records secret audio
  handOffToP2,   // Pass the phone to P2 (dramatic transition)
  p2Listening,   // P2 listens to reversed gibberish, practices
  p2Recording,   // P2 records their imitation
  evaluating,    // Suspense reverse & calculate score
  showdown,      // Final comparison, score reveal, winner points
}
