import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/subtitles.dart';

void main() {
  test('direction follows the first letter', () {
    expect(isRtlText('يعني "pulled it off" نجح'), isTrue);
    expect(isRtlText('"pulled it off" يعني نجح'), isFalse);
    expect(isRtlText('— 42 — مرحبا'), isTrue);
    expect(isRtlText(''), isFalse);
  });
}
