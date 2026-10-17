import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/settings/domain/entities/provider_settings.dart';
import 'package:learnflex/features/settings/presentation/widgets/connection_hint.dart';
import 'package:learnflex/features/settings/presentation/widgets/model_picker.dart';
import 'package:learnflex/features/settings/presentation/widgets/preset_chips.dart';
import 'package:learnflex/features/settings/presentation/widgets/remote_provider_notice.dart';
import 'package:learnflex/l10n/app_localizations.dart';

Widget host(Widget child) => MaterialApp(
  locale: const Locale('en'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

void main() {
  group('PresetChips', () {
    testWidgets('names every preset and marks the one chosen', (tester) async {
      await tester.pumpWidget(
        host(
          PresetChips(selected: ProviderPreset.openRouter, onSelected: (_) {}),
        ),
      );

      expect(find.text('Ollama'), findsOneWidget);
      expect(find.text('LM Studio'), findsOneWidget);
      expect(find.text('OpenAI'), findsOneWidget);
      expect(find.text('OpenRouter'), findsOneWidget);
      expect(find.text('Custom'), findsOneWidget);

      final selected = tester
          .widgetList<ChoiceChip>(find.byType(ChoiceChip))
          .where((chip) => chip.selected)
          .map((chip) => chip.label)
          .single;
      expect((selected as Text).data, 'OpenRouter');
    });

    testWidgets('reports the preset that was tapped', (tester) async {
      ProviderPreset? tapped;
      await tester.pumpWidget(
        host(
          PresetChips(
            selected: ProviderPreset.ollama,
            onSelected: (p) => tapped = p,
          ),
        ),
      );

      await tester.tap(find.text('OpenAI'));
      await tester.pump();

      expect(tapped, ProviderPreset.openai);
    });
  });

  group('ModelPicker', () {
    testWidgets('offers an entry for the empty choice when it was named', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(
          ModelPicker(
            label: 'Chat model',
            value: '',
            models: const ['qwen3'],
            emptyLabel: 'Same as analysis',
            onChanged: _ignore,
          ),
        ),
      );

      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();

      // One in the field, which is where the empty choice stands, and one in the
      // menu that just opened.
      expect(find.text('Same as analysis'), findsNWidgets(2));
      expect(find.text('qwen3'), findsOneWidget);
    });

    testWidgets('has no such entry when it was not named', (tester) async {
      await tester.pumpWidget(
        host(
          ModelPicker(
            label: 'Analysis model',
            value: '',
            models: const ['qwen3'],
            onChanged: _ignore,
          ),
        ),
      );

      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();

      expect(find.text('Same as analysis'), findsNothing);
      expect(find.text('qwen3'), findsOneWidget);
    });

    testWidgets('asks for a test while no model has been listed', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(
          ModelPicker(
            label: 'Analysis model',
            value: '',
            models: const [],
            onChanged: _ignore,
          ),
        ),
      );

      expect(find.text('Test the connection to list models'), findsOneWidget);
    });

    testWidgets('a chosen model is still there before the server answers', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(
          ModelPicker(
            label: 'Analysis model',
            value: 'qwen3',
            models: const [],
            onChanged: _ignore,
          ),
        ),
      );

      expect(find.text('qwen3'), findsOneWidget);
    });

    testWidgets('reports the model that was picked', (tester) async {
      var picked = '';
      await tester.pumpWidget(
        host(
          ModelPicker(
            label: 'Analysis model',
            value: '',
            models: const ['qwen3', 'llama3.1'],
            onChanged: (m) => picked = m,
          ),
        ),
      );

      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('llama3.1').last);
      await tester.pumpAndSettle();

      expect(picked, 'llama3.1');
    });
  });

  group('RemoteProviderNotice', () {
    testWidgets('says what leaves this computer and what does not', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(const RemoteProviderNotice(host: 'api.openai.com')),
      );

      expect(
        find.text(
          'Subtitle text and your questions are sent to api.openai.com. '
          'Video and audio never leave this computer.',
        ),
        findsOneWidget,
      );
    });
  });

  group('ConnectionHint', () {
    testWidgets('offers the command and copies it', (tester) async {
      final copied = <String>[];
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

      await tester.pumpWidget(
        host(const ConnectionHint(hint: 'ollama pull qwen3:8b')),
      );

      expect(find.text('ollama pull qwen3:8b'), findsOneWidget);

      await tester.tap(find.byTooltip('Copy'));
      await tester.pump();

      expect(copied, ['ollama pull qwen3:8b']);
    });
  });
}

void _ignore(String _) {}
