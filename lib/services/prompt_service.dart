import 'dart:math';

class ChallengePrompt {
  final String text;
  final String category;
  final String tip;

  const ChallengePrompt({
    required this.text,
    required this.category,
    required this.tip,
  });
}

class PromptService {
  static final Random _random = Random();

  static const List<ChallengePrompt> prompts = [
    // تلعثم وسرعة نطق (صعبة جداً عند العكس)
    ChallengePrompt(
      text: 'أرنبنا في منور أنور وأرنب أنور في منورنا',
      category: 'تلعثم وسرعة نطق',
      tip: 'الحروف المتكررة بتعمل طلاسم ملخبطة جداً',
    ),
    ChallengePrompt(
      text: 'شمس وقمر وقمر وشمس',
      category: 'تلعثم وسرعة نطق',
      tip: 'قصيرة وسريعة وخادعة لما تتعكس',
    ),
    ChallengePrompt(
      text: 'خشبت الحبس خمس خشبات وخشبة',
      category: 'تلعثم وسرعة نطق',
      tip: 'حرف الخاء والشين بيطلعوا أصوات فضائية',
    ),
    ChallengePrompt(
      text: 'خيط حرير على حيط خليل',
      category: 'تلعثم وسرعة نطق',
      tip: 'صعبة جداً في التقليد العكسي',
    ),
    ChallengePrompt(
      text: 'طاسة ترن تطش في طاسة',
      category: 'تلعثم وسرعة نطق',
      tip: 'رنات الحروف هتفاجئك في العكس',
    ),
    ChallengePrompt(
      text: 'بقرنا وبقر بقار أكبر من بقركم',
      category: 'تلعثم وسرعة نطق',
      tip: 'حرف الباء والقاف بيتقلبوا نقرات مضحكة',
    ),
    ChallengePrompt(
      text: 'يا مدحرج الجريال',
      category: 'إيفيهات شعبية',
      tip: 'كلمة كلاسيكية مصرية بتتحول لطلاسم بحتة',
    ),
    ChallengePrompt(
      text: 'خميس خمش خشم حبش',
      category: 'تلعثم وسرعة نطق',
      tip: 'تحدي قوي للشفايف ومخارج الحروف',
    ),
    ChallengePrompt(
      text: 'قميص نفيسة نشف في الشمس',
      category: 'تلعثم وسرعة نطق',
      tip: 'حروف الصفير بتعكس نغمات حادة مضحكة',
    ),
    ChallengePrompt(
      text: 'صفحة سبعة صعبة جداً',
      category: 'تلعثم وسرعة نطق',
      tip: 'الصاد والسين لما يتعكسوا يدوخوا',
    ),
    ChallengePrompt(
      text: 'لوري ورا لوري في الكوبري',
      category: 'تلعثم وسرعة نطق',
      tip: 'الراء والياء بيعملوا تموجات سريعة',
    ),

    // أمثال وإيفيهات
    ChallengePrompt(
      text: 'اللي ما يعرفك يجهلك يا عم',
      category: 'أمثال شعبية',
      tip: 'جملة حوارية مألوفة شكلها هيتغير تماماً',
    ),
    ChallengePrompt(
      text: 'يا خبر بفلوس بكرة ببلاش',
      category: 'أمثال شعبية',
      tip: 'قافية سهلة تسمعها وتخمنها',
    ),
    ChallengePrompt(
      text: 'دخول الحمام مش زي خروجه',
      category: 'أمثال شعبية',
      tip: 'من أشهر الجمل المصرية الممتعة',
    ),
    ChallengePrompt(
      text: 'القرد في عين أمه غزال',
      category: 'أمثال شعبية',
      tip: 'شوف صحبك هيعرف يقلدها ولا هيقول طلاسم',
    ),
    ChallengePrompt(
      text: 'لسانك حصانك إن صنته صانك',
      category: 'أمثال شعبية',
      tip: 'نغماتها لما تتعكس هتصدمك',
    ),
    ChallengePrompt(
      text: 'عصفور في اليد ولا عشرة على الشجرة',
      category: 'أمثال شعبية',
      tip: 'جملة طويلة محتاجة تركيز في التقليد',
    ),

    // طلاسم وأكلات عجيبة
    ChallengePrompt(
      text: 'سير وتمر وهوت شوكليت',
      category: 'ميكسات غريبة',
      tip: 'مزيج كلمات أجنبية وعربية بيطلع صوت غريب',
    ),
    ChallengePrompt(
      text: 'كابتشينو بالسمسم والكركديه الساقع',
      category: 'ميكسات غريبة',
      tip: 'مخارج الحروف مختلفة وهتضحك جداً',
    ),
    ChallengePrompt(
      text: 'ساندوتش كفتة بالنوتيلا والمخلل',
      category: 'ميكسات غريبة',
      tip: 'كلمات غير متوقعة بتلخبط اللي بيقلد',
    ),
    ChallengePrompt(
      text: 'السمك طازة والزيت سخن بيغلي',
      category: 'وصف سريع',
      tip: 'إيقاع الكلمات واضح وممتاز للتحدي',
    ),
  ];

  /// Returns a random prompt from the bank
  static ChallengePrompt getRandomPrompt([String? excludeText]) {
    final filtered = excludeText != null
        ? prompts.where((p) => p.text != excludeText).toList()
        : prompts;
    if (filtered.isEmpty) return prompts.first;
    return filtered[_random.nextInt(filtered.length)];
  }
}
