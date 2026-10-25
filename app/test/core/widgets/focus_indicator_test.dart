import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/design/borders_manager.dart';
import 'package:learnflex/core/widgets/focus_indicator.dart';

void main() {
  testWidgets('names the focused field and boxes it', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: FocusIndicator(child: Scaffold(body: TextField(autofocus: true))),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.textContaining('TextField'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is DecoratedBox &&
            (w.decoration as BoxDecoration?)?.border ==
                AppBorders.focusIndicator,
      ),
      findsOneWidget,
    );
  });
}
