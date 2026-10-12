import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:learnflex/app_lifecycle.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/core/sidecar/sidecar_launcher.dart';

class _RecordingSidecarClient extends SidecarClient {
  _RecordingSidecarClient(this.calls) : super(1, 'test-token');

  final List<String> calls;

  @override
  void close() {
    calls.add('client.close');
    super.close();
  }
}

class _RecordingSidecarLauncher extends Fake implements SidecarLauncher {
  _RecordingSidecarLauncher(this.calls);

  final List<String> calls;

  @override
  Future<void> stop() async {
    calls.add('launcher.stop');
  }
}

void main() {
  final locator = GetIt.instance;

  setUp(() async => locator.reset());
  tearDown(() async => locator.reset());

  test(
    'app shutdown closes the shared client before stopping the launcher',
    () async {
      final calls = <String>[];
      locator.registerSingleton<SidecarClient>(_RecordingSidecarClient(calls));
      locator.registerSingleton<SidecarLauncher>(
        _RecordingSidecarLauncher(calls),
      );

      await appShutdown();

      expect(calls, ['client.close', 'launcher.stop']);
      expect(locator.isRegistered<SidecarClient>(), isFalse);
      expect(locator.isRegistered<SidecarLauncher>(), isFalse);
    },
  );
}
