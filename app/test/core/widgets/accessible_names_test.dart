import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/design/icons_manager.dart';
import 'package:learnflex/core/widgets/glass.dart';
import 'package:learnflex/features/player/domain/entities/loop_range.dart';
import 'package:learnflex/features/player/domain/entities/playback_snapshot.dart';
import 'package:learnflex/features/player/presentation/widgets/timeline.dart';
import 'package:learnflex/l10n/app_localizations.dart';

import '../../support/fake_video_player.dart';

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: Center(child: child)),
  ),
);

void main() {
  testWidgets('a round icon button is named by its label', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(
      tester,
      CtlButton(
        label: 'Back to library',
        onPressed: () {},
        child: const Icon(AppIcons.back),
      ),
    );

    // The tooltip is the round button's accessible name: it sits on the
    // button node itself, where a label would.
    final node = tester.getSemantics(find.byType(IconButton));
    expect(node.getSemanticsData().tooltip, 'Back to library');
    expect(node.getSemanticsData().flagsCollection.isButton, isTrue);
    handle.dispose();
  });

  testWidgets('an icon-only pill is named by its tooltip', (tester) async {
    final handle = tester.ensureSemantics();
    var pressed = 0;
    await _pump(
      tester,
      ActionPill(
        icon: AppIcons.delete,
        tooltip: 'Delete',
        onPressed: () => pressed++,
      ),
    );

    expect(find.bySemanticsLabel('Delete'), findsOneWidget);
    await tester.tap(find.byType(ActionPill));
    expect(pressed, 1);
    handle.dispose();
  });

  testWidgets('a labelled pill keeps its label as its name', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(
      tester,
      ActionPill(icon: AppIcons.play, label: 'Play clip', onPressed: () {}),
    );

    expect(find.bySemanticsLabel('Play clip'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('the seek bar is a named slider that seeks by its step', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final player = FakeVideoPlayer()
      ..snapshot = const PlaybackSnapshot(duration: Duration(seconds: 100))
      ..at = const Duration(seconds: 30);
    final seeks = <Duration>[];
    await _pump(
      tester,
      SizedBox(
        width: 400,
        child: Timeline(
          player: player,
          loop: const LoopRange(),
          markers: const [],
          onSeek: (to) async => seeks.add(to),
        ),
      ),
    );

    expect(find.bySemanticsLabel('Seek'), findsOneWidget);
    final node = tester.getSemantics(find.bySemanticsLabel('Seek'));
    expect(node.getSemanticsData().flagsCollection.isSlider, isTrue);
    expect(node.getSemanticsData().value, '00:30 of 01:40');

    final seek = tester.widget<Semantics>(
      find.descendant(
        of: find.byType(Timeline),
        matching: find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.onIncrease != null,
        ),
      ),
    );
    seek.properties.onIncrease!();
    seek.properties.onDecrease!();
    expect(seeks, [const Duration(seconds: 35), const Duration(seconds: 25)]);
    handle.dispose();
  });
}
