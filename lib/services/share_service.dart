import 'dart:ui';
import 'package:share_plus/share_plus.dart';

/// Seam over the system share sheet so tests can capture what is shared.
abstract class Sharer {
  Future<void> share({
    required List<String> files,
    required String text,
    Rect? origin,
  });
}

class SystemSharer implements Sharer {
  const SystemSharer();

  @override
  Future<void> share({
    required List<String> files,
    required String text,
    Rect? origin,
  }) async {
    await SharePlus.instance.share(ShareParams(
      text: text,
      files: files.map(XFile.new).toList(),
      sharePositionOrigin: origin,
    ));
  }
}
