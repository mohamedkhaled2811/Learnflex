import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/strings/languages_manager.dart';

void main() {
  test('normalize maps MKV tags to two letters', () {
    expect(Languages.normalize('eng'), 'en');
    expect(Languages.normalize('ger'), 'de');
    expect(Languages.normalize('en-US'), 'en');
    expect(Languages.normalize(''), isNull);
    expect(Languages.normalize(null), isNull);
  });

  test(
    'a language is named in itself, and an unknown code stands for itself',
    () {
      expect(Languages.name('ar'), 'العربية');
      expect(Languages.name('en'), 'English');
      expect(Languages.name('xx'), 'xx');
    },
  );

  test('the right-to-left languages are known by code', () {
    expect(Languages.isRtl('ar'), isTrue);
    expect(Languages.isRtl('he'), isTrue);
    expect(Languages.isRtl('en'), isFalse);
  });
}
