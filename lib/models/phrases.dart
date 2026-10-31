import 'phrase_packs.dart';

export 'phrase_packs.dart';

/// Phrases of [pack] in the requested language. Falls back to the free
/// everyday pack when the pack is unknown or has nothing in that language.
List<String> phrasesFor({required bool arabic, String pack = 'everyday'}) {
  for (final p in phrasePacks) {
    if (p.id == pack) {
      final list = p.phrases(arabic: arabic);
      if (list.isNotEmpty) return list;
    }
  }
  return PhrasePack.freeEverydayPack().phrases(arabic: arabic);
}

/// Packs that have phrases in the given language, in display order.
List<PhrasePack> packsFor({required bool arabic}) =>
    phrasePacks.where((p) => p.phrases(arabic: arabic).isNotEmpty).toList();
