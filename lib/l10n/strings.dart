import 'package:flutter/widgets.dart';
import '../services/scoring_service.dart';

/// All user-facing copy in Arabic (Egyptian) and English.
class S {
  const S({required this.ar});

  final bool ar;

  static S of(BuildContext context) =>
      S(ar: Localizations.localeOf(context).languageCode == 'ar');

  String _t(String arabic, String english) => ar ? arabic : english;

  String get appName => _t('بالعكس', 'Reverse Talk');
  String get otherLanguage => _t('English', 'عربي');
  String get startOver => _t('من الأول', 'Start over');
  String stage(int index, int count) => _t(
      'المرحلة ${index + 1} من $count', 'Step ${index + 1} of $count');

  // Record stage
  String get sayAnything => _t('قول أي جملة', 'Say anything');
  String get willReverse => _t('هتتقلب بالعكس', 'It will play backwards');
  String get suggest => _t('اقترح جملة', 'Suggest a phrase');
  String get another => _t('جملة تانية', 'Another one');
  String quote(String phrase) => _t('«$phrase»', '“$phrase”');
  String get record => _t('سجّل', 'Record');
  String get stop => _t('إيقاف', 'Stop');
  String get tapToStop => _t('اضغط للإيقاف', 'Tap to stop');

  String stats(int rounds, int best) {
    if (!ar) return '$rounds ${rounds == 1 ? 'round' : 'rounds'} · best $best%';
    final count = switch (rounds) {
      1 => 'جولة واحدة',
      2 => 'جولتين',
      >= 3 && <= 10 => '$rounds جولات',
      _ => '$rounds جولة',
    };
    return '$count · أعلى نتيجة $best%';
  }

  // Imitate stage
  String get listenAndCopy => _t('اسمع وقلّد', 'Listen and copy');
  String get passPhone =>
      _t('ادّي الموبايل للاعب التاني', 'Pass the phone to player two');
  String get reversed => _t('الصوت المعكوس', 'Reversed');
  String get copy => _t('قلّد', 'Copy it');
  String get slow => _t('سرعة بطيئة', 'Slow speed');
  String get normalSpeed => _t('سرعة عادية', 'Normal speed');

  // Result stage
  String get original => _t('الأصلي', 'Original');
  String get copyFlipped => _t('التقليد معدول', 'Your copy, flipped back');
  String get newRound => _t('جولة جديدة', 'New round');
  String get share => _t('شارك', 'Share');
  String get newBest => _t('رقم قياسي جديد', 'New best');
  String play(String what) => _t('تشغيل $what', 'Play $what');
  String pause(String what) => _t('إيقاف $what', 'Pause $what');
  String match(int pct, Grade grade) =>
      _t('التطابق $pct في المية، ${this.grade(grade)}', '$pct% match, ${this.grade(grade)}');

  String grade(Grade g) => switch (g) {
        Grade.genius => _t('عبقري', 'Genius'),
        Grade.great => _t('ممتاز', 'Great'),
        Grade.close => _t('قريب', 'Close'),
        Grade.far => _t('بعيد', 'Way off'),
      };

  String shareText(int pct, String? phrase) => phrase == null
      ? _t('جبت $pct% في بالعكس. تقدر تغلبني؟',
          'I got $pct% on Reverse Talk. Can you beat me?')
      : _t('جبت $pct% في «$phrase» على بالعكس. تقدر تغلبني؟',
          'I got $pct% on “$phrase” in Reverse Talk. Can you beat me?');

  // Errors and recovery
  String get tooShort => _t('قصير أوي، سجّل تاني', 'Too short, record again');
  String get micBusy =>
      _t('المايكروفون مش متاح دلوقتي', 'The microphone is busy right now');
  String get processFailed =>
      _t('ما قدرناش نقرأ التسجيل', "Couldn't process that recording");
  String get retry => _t('حاول تاني', 'Try again');
  String get playFailed => _t('ما قدرناش نشغّل الصوت', "Couldn't play that");
  String get shareFailed => _t('المشاركة ما نفعتش', "Couldn't share");
  String get micOffTitle => _t('المايكروفون مقفول', 'Microphone is off');
  String get micOffBody => _t(
      'فعّل المايكروفون لبالعكس من الإعدادات عشان تقدر تسجّل.',
      'Turn on microphone access for Reverse Talk in Settings to record.');
  String get openSettings => _t('افتح الإعدادات', 'Open Settings');
  String get notNow => _t('مش دلوقتي', 'Not now');

  // Onboarding
  String get onboard1Title => _t('قول جملة', 'Say a phrase');
  String get onboard1Body => _t(
      'سجّل جملة بصوتك. التطبيق هيقلبها بالعكس في ثانية.',
      'Record a phrase in your voice. The app will reverse it instantly.');
  String get onboard2Title => _t('اسمع وقلّد', 'Listen and copy');
  String get onboard2Body => _t(
      'اسمع الصوت المعكوس وحاول تقلّده بالظبط.',
      'Listen to the reversed audio and try to copy it exactly.');
  String get onboard3Title => _t('شوف النتيجة', 'See your score');
  String get onboard3Body => _t(
      'التطبيق هيعدّل تقليدك ويشوف قد إيه قربت من الأصلي.',
      'The app will flip your copy back and score how close you got.');
  String get next => _t('التالي', 'Next');
  String get letsGo => _t('يلا بينا', "Let's go");

  // Phrase packs
  String get choosePack => _t('اختار باقة', 'Choose a pack');
  String phraseCount(int n) => ar
      ? (n >= 3 && n <= 10 ? '$n جمل' : '$n جملة')
      : '$n phrases';
  String locked(String name) => _t('$name، مقفولة', '$name, locked');
  String packUnlocked(String name) =>
      _t('«$name» مفتوحة لمدة ساعة', '$name is unlocked for an hour');

  // Pro
  String get goPro => _t('بالعكس برو', 'Reverse Talk Pro');
  String get perkNoAds => _t('🚫 من غير إعلانات', '🚫 No ads');
  String get perkPacks => _t('📦 كل باقات الجمل', '📦 Every phrase pack');
  String get perkEffects => _t('🎙️ مؤثرات صوتية (روبوت، صدى، عميق)', '🎙️ Voice effects');
  String get perkOnce =>
      _t('تدفع مرة واحدة وتفضل معاك للأبد', 'Pay once, yours forever');
  String buyPro(String? price) => price == null
      ? _t('اشترِ برو', 'Get Pro')
      : _t('اشترِ برو · $price', 'Get Pro · $price');
  String get watchToUnlock => _t('شوف إعلان وافتح الباقة دي ساعة',
      'Watch an ad to unlock this pack for an hour');
  String get restore => _t('استرجع مشترياتك', 'Restore purchase');
  String get privacy => _t('سياسة الخصوصية', 'Privacy policy');
  String get youArePro => _t('🎉 إنت برو، شكرًا!', "🎉 You're Pro. Thank you!");
  String get storeUnavailable =>
      _t('المتجر مش متاح دلوقتي', "The store isn't available right now");
  String get noAdNow => _t('مفيش إعلان جاهز دلوقتي، جرّب كمان شوية',
      'No ad is ready yet, try again in a moment');

  // Voice effects
  String get effects => _t('مؤثرات', 'Effects');
  String get effectRobot => _t('🤖 روبوت', '🤖 Robot');
  String get effectChipmunk => _t('🐿️ سنجاب', '🐿️ Chipmunk');
  String get effectDeep => _t('🎙️ عميق', '🎙️ Deep');
  String get effectEcho => _t('🔊 صدى', '🔊 Echo');
  String get effectSlowMo => _t('🐌 بطيء', '🐌 Slow-mo');
  String effectApplied(String name) =>
      _t('مؤثر $name اتطبّق', '$name effect applied');
  String get export => _t('حفظ', 'Export');
  String get exported => _t('اتحفظ التسجيل', 'Recording exported');
  String get exportFailed => _t('ما قدرناش نحفظ', 'Export failed');

  // Voice riddle
  String get sendRiddle => _t('ابعتها فزورة', 'Send as a riddle');
  String riddleText(String storeLink) {
    final base = _t(
        'فزورة صوتية: قلت جملة واتقلبت بالعكس. تقدر تعرف قلت إيه؟ قلّدها على بالعكس واعدلها.',
        'Voice riddle: I said something and flipped it backwards. Can you tell what it was? Copy it in Reverse Talk to flip it back.');
    return storeLink.isEmpty ? base : '$base\n$storeLink';
  }
}
