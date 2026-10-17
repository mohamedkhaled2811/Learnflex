import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/error/failure.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/core/sidecar/error/sidecar_exception.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/settings/data/interface_language_api_repository.dart';
import 'package:mocktail/mocktail.dart';

import '../../../support/settings_wire.dart';

class FakeSidecar extends Mock implements SidecarClient {}

void main() {
  late FakeSidecar sidecar;
  late InterfaceLanguageApiRepository repository;

  setUp(() {
    sidecar = FakeSidecar();
    repository = InterfaceLanguageApiRepository(sidecar);
  });

  test('the saved language is read from the settings', () async {
    when(() => sidecar.send(any(), any()))
        .thenAnswer((_) async => settingsWire(uiLanguage: 'ar'));

    expect(await repository.load(), const Right('ar'));
  });

  test('nothing saved is English', () async {
    when(() => sidecar.send(any(), any()))
        .thenAnswer((_) async => settingsWire());

    expect(await repository.load(), const Right('en'));
  });

  test('a saved language the app does not write is English', () async {
    when(() => sidecar.send(any(), any()))
        .thenAnswer((_) async => settingsWire(uiLanguage: 'klingon'));

    expect(await repository.load(), const Right('en'));
  });

  test('a switch is written under the settings key', () async {
    when(() => sidecar.send(any(), any(), any()))
        .thenAnswer((_) async => <String, dynamic>{});

    await repository.save('ar');

    verify(() => sidecar.send('PUT', '/settings', {'ui_language': 'ar'}))
        .called(1);
  });

  test('a sidecar error arrives as a Failure the cubit can read', () async {
    when(() => sidecar.send(any(), any()))
        .thenThrow(const SidecarException(503, 'the sidecar is not ready'));

    expect(
      await repository.load(),
      const Left(
        ServerFailure(status: 503, message: 'the sidecar is not ready'),
      ),
    );
  });
}
