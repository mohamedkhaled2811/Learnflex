import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/player/data/player_window.dart';

const _windowChannel = MethodChannel('window_manager');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<MethodCall> calls;

  setUp(() {
    calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_windowChannel, (call) async {
          calls.add(call);
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_windowChannel, null);
  });

  test('entering fullscreen puts the OS window in fullscreen', () async {
    await const PlayerWindow().setFullscreen(true);

    expect(
      calls.map((call) => call.method),
      containsAllInOrder(<String>['ensureInitialized', 'setFullScreen']),
    );
    final arguments = calls.last.arguments as Map<Object?, Object?>;
    expect(arguments['isFullScreen'], isTrue);
  });

  test('leaving fullscreen restores the window', () async {
    await const PlayerWindow().setFullscreen(false);

    final arguments = calls.last.arguments as Map<Object?, Object?>;
    expect(arguments['isFullScreen'], isFalse);
  });
}
