import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/sidecar/sidecar_client.dart';
import 'package:learnflex/features/profiles/data/profiles_api_repository.dart';
import 'package:learnflex/features/profiles/domain/entities/profile.dart';
import 'package:learnflex/features/profiles/presentation/cubit/profiles_cubit.dart';
import 'package:learnflex/features/profiles/presentation/profile_picker.dart';
import 'package:learnflex/l10n/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

class FakeSidecar extends Mock implements SidecarClient {}

Map<String, dynamic> profileJson(int id, String name, String level) => {
  'id': id,
  'name': name,
  'native_lang': 'ar',
  'target_lang': 'en',
  'level': level,
};

void main() {
  late FakeSidecar sidecar;
  late ProfilesCubit cubit;
  Profile? picked;

  setUp(() async {
    sidecar = FakeSidecar();
    picked = null;
    when(() => sidecar.send('GET', '/profiles')).thenAnswer(
      (_) async => {
        'profiles': [
          profileJson(1, 'Mohamed', 'B1'),
          profileJson(2, 'Sara', 'A2'),
        ],
        'active_id': 1,
      },
    );
    when(() => sidecar.send('POST', any(), any()))
        .thenAnswer((_) async => profileJson(3, 'Youssef', 'C1'));
    when(() => sidecar.send('POST', any())).thenAnswer((_) async => {});
    cubit = ProfilesCubit(ProfilesApiRepository(sidecar));
    addTearDown(cubit.close);
    await cubit.load();
  });

  Future<void> pump(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(1400, 1200)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      BlocProvider.value(
        value: cubit,
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: ProfilePicker(onPicked: (p) => picked = p),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('tapping a profile activates it', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Sara'));
    await tester.pumpAndSettle();
    verify(() => sidecar.send('POST', '/profiles/2/activate')).called(1);
    expect(picked?.id, 2);
    expect(cubit.state.active.name, 'Sara');
  });

  testWidgets('a new profile is created with its common words marked known', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text('Add profile'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextButton>(
            find.ancestor(
              of: find.text('Create profile'),
              matching: find.byType(TextButton),
            ),
          )
          .onPressed,
      isNull,
      reason: 'no name yet',
    );
    await tester.enterText(find.byType(TextField).first, 'Youssef');
    await tester.tap(find.text('C1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create profile'));
    await tester.pumpAndSettle();
    final body =
        verify(() => sidecar.send('POST', '/profiles', captureAny()))
                .captured
                .single
            as Map;
    expect(body, {
      'name': 'Youssef',
      'target_lang': 'en',
      'native_lang': 'ar',
      'level': 'C1',
      'known_top_n': 8000,
    });
    expect(picked?.id, 3);
    expect(cubit.state.activeId, 3);
  });
}
