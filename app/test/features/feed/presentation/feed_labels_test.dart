import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/chat/domain/entities/ask_about.dart';
import 'package:learnflex/features/feed/presentation/feed_labels.dart';
import 'package:learnflex/l10n/app_localizations_ar.dart';
import 'package:learnflex/l10n/app_localizations_en.dart';

void main() {
  const about = AskAbout(words: 'Reckless', line: 'line 3');

  test(
    'the words a question is about are drawn in the language of the interface',
    () {
      expect(aboutLabel(AppLocalizationsEn(), about), 'Reckless — in “line 3”');
      expect(aboutLabel(AppLocalizationsAr(), about), 'Reckless — في «line 3»');
    },
  );

  test('and what the model is told about them never follows the interface', () {
    for (final l10n in [AppLocalizationsEn(), AppLocalizationsAr()]) {
      expect(about.selection, 'Reckless — in "line 3"');
      expect(about.selection, isNot(aboutLabel(l10n, about)));
    }
  });

  test(
    'what the model is told names the words and the line it heard them in',
    () {
      expect(
        const AskAbout(
          words: 'pulled it off',
          line: 'you pulled it off',
        ).selection,
        'pulled it off — in "you pulled it off"',
      );
    },
  );
}
