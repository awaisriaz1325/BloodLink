import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

/// Opens the system share sheet. Replaced by a fake in tests.
abstract interface class TextSharer {
  Future<void> shareText(String text, {String? subject});
}

class SystemTextSharer implements TextSharer {
  const SystemTextSharer();

  @override
  Future<void> shareText(String text, {String? subject}) =>
      SharePlus.instance.share(ShareParams(text: text, subject: subject));
}

final textSharerProvider = Provider<TextSharer>(
  (ref) => const SystemTextSharer(),
);
