import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/design/theme_manager.dart';
import 'package:learnflex/core/error/result.dart';
import 'package:learnflex/features/settings/domain/entities/connection_test.dart';
import 'package:learnflex/features/settings/domain/entities/provider_settings.dart';
import 'package:learnflex/features/settings/domain/repositories/interface_language_repository.dart';
import 'package:learnflex/features/settings/domain/repositories/media_folder_repository.dart';
import 'package:learnflex/features/settings/domain/repositories/settings_repository.dart';
import 'package:learnflex/features/settings/domain/usecases/add_media_folder.dart';
import 'package:learnflex/features/settings/domain/usecases/load_media_folders.dart';
import 'package:learnflex/features/settings/domain/usecases/load_provider_settings.dart';
import 'package:learnflex/features/settings/domain/usecases/remove_media_folder.dart';
import 'package:learnflex/features/settings/domain/usecases/save_provider_settings.dart';
import 'package:learnflex/features/settings/domain/usecases/test_connection.dart';
import 'package:learnflex/features/settings/presentation/cubit/interface_language_cubit.dart';
import 'package:learnflex/features/settings/presentation/cubit/media_folders_cubit.dart';
import 'package:learnflex/features/settings/presentation/cubit/provider_settings_cubit.dart';
import 'package:learnflex/features/settings/presentation/provider_settings_dialog.dart';
import 'package:learnflex/features/settings/presentation/widgets/remote_provider_notice.dart';
import 'package:learnflex/l10n/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

class FakeSettings extends Mock implements SettingsRepository {}

class FakeLanguages extends Mock implements InterfaceLanguageRepository {}

class FakeFolders extends Mock implements MediaFolderRepository {}

const stored = ProviderSettings(
  preset: ProviderPreset.ollama,
  baseUrl: 'http://localhost:11434/v1',
);

void main() {
  late FakeSettings settings;
  late ProviderSettingsCubit cubit;

  final copied = <String>[];

  setUpAll(() => registerFallbackValue(const ProviderSettings(baseUrl: '')));

  setUp(() {
    copied.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copied.add((call.arguments as Map)['text'] as String);
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );

    settings = FakeSettings();
    when(() => settings.load()).thenAnswer((_) async => const Right(stored));
    when(
      () => settings.test(
        baseUrl: any(named: 'baseUrl'),
        apiKey: any(named: 'apiKey'),
        model: any(named: 'model'),
      ),
    ).thenAnswer(
      (_) async => const Right(
        ConnectionTest(ok: false, hint: 'ollama pull qwen3:8b', error: 'no'),
      ),
    );
    when(() => settings.save(any(), apiKey: any(named: 'apiKey')))
        .thenAnswer((_) async => const Right(stored));

    cubit = ProviderSettingsCubit(
      LoadProviderSettings(settings),
      SaveProviderSettings(settings),
      TestConnection(settings),
    );
    addTearDown(cubit.close);
  });

  Future<void> pump(WidgetTester tester) async {
    final languages = FakeLanguages();
    when(languages.load).thenAnswer((_) async => const Right('en'));
    final languageCubit = InterfaceLanguageCubit(languages);
    addTearDown(languageCubit.close);
    final folders = FakeFolders();
    when(folders.folders).thenAnswer((_) async => const Right([]));
    final foldersCubit = MediaFoldersCubit(
      LoadMediaFolders(folders),
      AddMediaFolder(folders),
      RemoveMediaFolder(folders),
    );
    addTearDown(foldersCubit.close);
    await foldersCubit.open();

    tester.view
      ..physicalSize = const Size(900, 1400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: languageCubit),
          BlocProvider.value(value: cubit),
          BlocProvider.value(value: foldersCubit),
        ],
        child: MaterialApp(
          theme: cinemaGlassTheme(),
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: ProviderSettingsDialog()),
        ),
      ),
    );
    await cubit.open();
    await tester.pump();
  }

  testWidgets('the hint the server gave is the text the Copy button takes', (
    tester,
  ) async {
    await pump(tester);

    expect(find.text('ollama pull qwen3:8b'), findsOneWidget);

    await tester.tap(find.byTooltip('Copy'));
    await tester.pump();

    expect(copied, ['ollama pull qwen3:8b']);
  });

  testWidgets('a base URL on this machine shows no privacy notice', (
    tester,
  ) async {
    await pump(tester);

    expect(find.byType(RemoteProviderNotice), findsNothing);
  });

  testWidgets('a base URL on another machine names that host', (tester) async {
    await pump(tester);

    cubit.baseUrlChanged('https://api.openai.com/v1');
    await tester.pump();

    expect(
      find.text(
        'Subtitle text and your questions are sent to api.openai.com. '
        'Video and audio never leave this computer.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('Test and Save wait while a request is in flight', (
    tester,
  ) async {
    await pump(tester);

    VoidCallback? testButton() => tester
        .widget<TextButton>(find.widgetWithText(TextButton, 'Test connection'))
        .onPressed;

    expect(testButton(), isNotNull);

    // Held open, so the frame that finds the dialog busy is a real one.
    final gate = Completer<Result<ConnectionTest>>();
    when(
      () => settings.test(
        baseUrl: any(named: 'baseUrl'),
        apiKey: any(named: 'apiKey'),
        model: any(named: 'model'),
      ),
    ).thenAnswer((_) => gate.future);

    unawaited(cubit.testConnection());
    await tester.pump();

    expect(cubit.state.busy, isTrue);
    expect(testButton(), isNull);

    gate.complete(const Right(ConnectionTest(ok: true, models: ['qwen3'])));
    await tester.pumpAndSettle();

    expect(cubit.state.busy, isFalse);
    expect(testButton(), isNotNull);
  });
}
