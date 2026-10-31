class CelebrityQuote {
  final String id;
  final String celebrity;
  final String characterOrWork;
  final String quote;
  final String avatarEmoji;
  final String hint;

  const CelebrityQuote({
    required this.id,
    required this.celebrity,
    required this.characterOrWork,
    required this.quote,
    required this.avatarEmoji,
    required this.hint,
  });
}

class CelebrityPacksData {
  static const List<CelebrityQuote> quotes = [
    CelebrityQuote(
      id: 'c1',
      celebrity: 'محمد هنيدي',
      characterOrWork: 'فول الصين العظيم',
      quote: 'شفت التنين يا علي؟',
      avatarEmoji: '🐉',
      hint: 'لما كان خايف في الصين من التنين',
    ),
    CelebrityQuote(
      id: 'c2',
      celebrity: 'عادل إمام',
      characterOrWork: 'مرجان أحمد مرجان',
      quote: 'الحلزونة ياما الحلزونة',
      avatarEmoji: '🐌',
      hint: 'قصيدة الشعر الشهيرة في الجامعة',
    ),
    CelebrityQuote(
      id: 'c3',
      celebrity: 'محمد سعد (اللمبي)',
      characterOrWork: 'فيلم الناظر',
      quote: 'يا صفيحة زبالة متحركة',
      avatarEmoji: '🗑️',
      hint: 'خناقة مدرسة عاشور مع عاطف',
    ),
    CelebrityQuote(
      id: 'c4',
      celebrity: 'أحمد مكي',
      characterOrWork: 'الكبير أوي',
      quote: 'جزرة وقطمها جحش',
      avatarEmoji: '🥕',
      hint: 'جملة الكبير لما يقفل أي نقاش في المزاريطة',
    ),
    CelebrityQuote(
      id: 'c5',
      celebrity: 'أحمد حلمي',
      characterOrWork: 'فيلم كده رضا',
      quote: 'كده رضا وفضل ونعمة',
      avatarEmoji: '🎭',
      hint: 'الجملة الشهيرة لـ سمسم وبيبو وبرنس',
    ),
    CelebrityQuote(
      id: 'c6',
      celebrity: 'إسماعيل ياسين',
      characterOrWork: 'ابن حميدو',
      quote: 'فتشني فتش يا شاويش',
      avatarEmoji: '👮',
      hint: 'مشهد الجمرك الشهير مع الشاويش خميس',
    ),
    CelebrityQuote(
      id: 'c7',
      celebrity: 'توفيق الدقن',
      characterOrWork: 'أفلام الأبيض والأسود',
      quote: 'أحلى من الشرف مفيش يا آه',
      avatarEmoji: '🍷',
      hint: 'أشهر لزمة شريرة كوميدية في تاريخ السينما',
    ),
    CelebrityQuote(
      id: 'c8',
      celebrity: 'محمد رمضان',
      characterOrWork: 'الأسطورة (رفاعي الدسوقي)',
      quote: 'إحنا مبنتهددش يا حبيبي',
      avatarEmoji: '👑',
      hint: 'مشهد ورشة السلاح والانتقام',
    ),
  ];
}
