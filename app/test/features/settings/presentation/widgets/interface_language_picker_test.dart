import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/settings/domain/repositories/interface_language_repository.dart';
import 'package:learnflex/features/settings/presentation/cubit/interface_language_cubit.dart';
import 'package:learnflex/features/settings/presentation/widgets/interface_language_picker.dart';
import 'package:mocktail/mocktail.dart';

class FakeLanguages extends Mock implements InterfaceLanguageRepository {}

void main() {
  late FakeLanguages languages;
  late InterfaceLanguageCubit cubit;

  setUp(() {
    languages = FakeLanguages();
    cubit = InterfaceLanguageCubit(languages);
  });

  tearDown(() => cubit.close());

  testWidgets('the picker names each language in itself and switches', (
    tester,
  ) async {
    when(() => languages.save(any())).thenAnswer((_) async => Right(unit));

    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider.value(
          value: cubit,
          child: const Scaffold(body: InterfaceLanguagePicker()),
        ),
      ),
    );

    expect(find.text('English'), findsOneWidget);
    expect(find.text('العربية'), findsOneWidget);

    await tester.tap(find.text('العربية'));
    await tester.pump();

    expect(cubit.state.language, 'ar');
    verify(() => languages.save('ar')).called(1);
  });
}
