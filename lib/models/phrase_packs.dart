import 'package:flutter/foundation.dart';

/// A themed pack of phrases. Free packs are always available; premium require Pro.
@immutable
class PhrasePack {
  const PhrasePack({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.phrasesAr,
    required this.phrasesEn,
    required this.isPremium,
  });

  final String id;
  final String nameAr;
  final String nameEn;
  final List<String> phrasesAr;
  final List<String> phrasesEn;
  final bool isPremium;

  List<String> phrases({required bool arabic}) => arabic ? phrasesAr : phrasesEn;
  String name({required bool arabic}) => arabic ? nameAr : nameEn;

  /// Get the free everyday pack (always available).
  static PhrasePack freeEverydayPack() => phrasePacks.firstWhere((p) => p.id == 'everyday');

  /// Get all premium packs (require Pro).
  static List<PhrasePack> getPremiumPacks() => phrasePacks.where((p) => p.isPremium).toList();
}

/// All phrase packs, free and premium.
final phrasePacks = <PhrasePack>[
  // Free pack (always available)
  const PhrasePack(
    id: 'everyday',
    nameAr: 'يومي',
    nameEn: 'Everyday',
    isPremium: false,
    phrasesAr: [
      'صباح الفل',
      'يا حلاوة',
      'إيه الحلاوة دي',
      'مش هقدر',
      'يلا بينا',
      'الجو حر أوي',
      'أنا جعان',
      'كل سنة وانت طيب',
      'إنت فين يا عم',
      'شاي بلبن',
      'مفيش مشكلة',
      'خلاص بقى',
      'ربنا يسهل',
      'فول وطعمية',
      'السلام عليكم',
      'أهلًا وسهلًا',
      'يا نهار أبيض',
      'بالعكس يا جماعة',
      'عامل إيه',
      'حاضر يا باشا',
    ],
    phrasesEn: [
      'Hello world',
      'Good morning sunshine',
      'This is amazing',
      'Happy birthday',
      'Thank you very much',
      'See you later',
      'How are you doing',
      'What a day',
      'You rock',
      "Let's go party",
      'Have a nice day',
      'One more time',
      'Here we go',
      'Take it easy',
      'Banana pancakes',
      'Pizza for breakfast',
      'I need coffee',
      'Where are my keys',
      'Rock and roll',
      'Bubble gum',
    ],
  ),

  // Premium packs (require Pro or rewarded ad unlock for 1h)
  const PhrasePack(
    id: 'egyptian_movies',
    nameAr: 'أفلام مصري',
    nameEn: 'Egyptian Movies',
    isPremium: true,
    phrasesAr: [
      'العلم في الرؤوس مش في الكراريس',
      'أنا راجل شغال مش فاضي',
      'احنا كل واحد بيموت على رزقه',
      'يا عيني على الزمن',
      'أنت فوق راسك ريشة',
      'أنا مش قليل الأدب',
      'يا واد أنت فاكر نفسك',
      'الواحد لازم يشغل دماغه',
      'أنا بحترم كل الناس',
      'كلنا في الهوا سوا',
      'اتفضل يا كبير',
      'يا ترى مين فينا الغلطان',
      'أنا عارف اللي في بالك',
      'ما تستعجلش على حاجة',
      'كل يوم يطلع لنا حاجة',
    ],
    phrasesEn: [],
  ),

  const PhrasePack(
    id: 'proverbs',
    nameAr: 'أمثال شعبية',
    nameEn: 'Proverbs',
    isPremium: true,
    phrasesAr: [
      'الصبر مفتاح الفرج',
      'اللي يصبر ينول',
      'القرد في عين أمه غزال',
      'اللي ما يعرفش يقول عدس',
      'الجار قبل الدار',
      'اطرق الحديد وهو ساخن',
      'اللي يخلف ما يموتش',
      'ياما في الجراب يا حاوي',
      'كل فولة ولها كيال',
      'اللي تحلى على الناس بيحلى عليه',
      'المكتوب على الجبين لازم تشوفه العين',
      'اسأل مجرب ولا تسأل حكيم',
    ],
    phrasesEn: [
      'Better late than never',
      'Actions speak louder than words',
      'The early bird catches the worm',
      'A penny saved is a penny earned',
      'When in Rome do as the Romans do',
      'All is fair in love and war',
      'Beauty is in the eye of the beholder',
      'Too many cooks spoil the broth',
      'The grass is always greener',
      'Strike while the iron is hot',
    ],
  ),

  const PhrasePack(
    id: 'tongue_twisters',
    nameAr: 'يلخبط اللسان',
    nameEn: 'Tongue Twisters',
    isPremium: true,
    phrasesAr: [
      'شغل شمس وصيف صيف',
      'سبع سمكات شبع من سبع سمكات',
      'خيط حرير على حيط خليل',
      'قطة بقطع قطن',
      'شويط شوط في شارع الشام',
      'صلصة على طاولة',
    ],
    phrasesEn: [
      'She sells seashells by the seashore',
      'Peter Piper picked a peck of pickled peppers',
      'How much wood would a woodchuck chuck',
      'Fuzzy wuzzy was a bear',
      'Red lorry yellow lorry',
      'Six slippery snails slid slowly seaward',
      'Irish wristwatch Swiss wristwatch',
      'Unique New York',
    ],
  ),

  const PhrasePack(
    id: 'songs',
    nameAr: 'أغاني',
    nameEn: 'Songs',
    isPremium: true,
    phrasesAr: [
      'قولوا لعين الشمس ما تحماش',
      'يا ليل يا عين',
      'شاغل بالي وفكري',
      'حبيبي يا نور العين',
      'تعالى أسلم عليك',
      'على بالي',
    ],
    phrasesEn: [
      'Yesterday all my troubles seemed so far away',
      'Let it be let it be',
      'We are the champions my friends',
      'I want to break free',
      'Shake it off shake it off',
      'Hello from the other side',
    ],
  ),
];

/// Get all packs available to the user (free + unlocked premium).
List<PhrasePack> availablePacks({required bool isPro, required Set<String> unlockedPackIds}) {
  return phrasePacks.where((p) => !p.isPremium || isPro || unlockedPackIds.contains(p.id)).toList();
}
