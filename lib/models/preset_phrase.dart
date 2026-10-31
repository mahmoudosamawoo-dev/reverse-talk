class PresetPhrase {
  final String id;
  final String title;
  final String category; // 'أفلام', 'أمثال شعبية', 'تحدي سريع'
  final String difficulty; // 'سهل', 'متوسط', 'حريف'
  final String hint;

  const PresetPhrase({
    required this.id,
    required this.title,
    required this.category,
    required this.difficulty,
    required this.hint,
  });
}

class PresetPhrasesData {
  static const List<PresetPhrase> phrases = [
    PresetPhrase(
      id: '1',
      title: 'يا فتاح يا عليم يا رزاق يا كريم',
      category: 'أمثال وكلام مصري',
      difficulty: 'سهل',
      hint: 'جملة بنقولها الصبح أول ما نفتح المحل أو نبدأ شغل',
    ),
    PresetPhrase(
      id: '2',
      title: 'محدش بياكلها بالساهل',
      category: 'أمثال شعبية',
      difficulty: 'متوسط',
      hint: 'عن التعب والشقى عشان لقمة العيش',
    ),
    PresetPhrase(
      id: '3',
      title: 'أنا مش شايف فيكم حد',
      category: 'إيفيهات مشهورة',
      difficulty: 'سهل',
      hint: 'جملة شهيرة في أفلام الأكشن والتحدي',
    ),
    PresetPhrase(
      id: '4',
      title: 'يا صفيحة زبالة متحركة',
      category: 'إيفيهات أفلام',
      difficulty: 'متوسط',
      hint: 'من فيلم الناظر (اللمبي لما اتخانق في المدرسة)',
    ),
    PresetPhrase(
      id: '5',
      title: 'القرش الأبيض ينفع في اليوم الأسود',
      category: 'أمثال شعبية',
      difficulty: 'متوسط',
      hint: 'نصيحة في التوفير للمستقبل',
    ),
    PresetPhrase(
      id: '6',
      title: 'سيبك منه ده كبر ودماغه نشفت',
      category: 'قفشات عامية',
      difficulty: 'حريف',
      hint: 'بتتقال لما حد يعاند ومش راضي يسمع الكلام',
    ),
    PresetPhrase(
      id: '7',
      title: 'صباح الخير بالليل يا بطل',
      category: 'تحدي سريع',
      difficulty: 'سهل',
      hint: 'جملة قصيرة وسريعة تدرب بيها لسانك',
    ),
    PresetPhrase(
      id: '8',
      title: 'القرد في عين أمه غزال',
      category: 'أمثال شعبية',
      difficulty: 'حريف',
      hint: 'عن المحبة والعيوب المستخبية',
    ),
  ];
}
