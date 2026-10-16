import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/player/domain/entities/media_probe.dart';

void main() {
  test('a probe built from a message says ffprobe was never reached', () {
    const probe = MediaProbe.unreadable('the sidecar is not answering');

    expect(probe.container, isNull);
    expect(probe.error, 'the sidecar is not answering');
    expect(probe.streams, isEmpty);
  });
}
