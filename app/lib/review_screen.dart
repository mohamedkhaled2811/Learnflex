import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'clip_player.dart';
import 'core/sidecar/sidecar_client.dart';
import 'glass.dart';
import 'theme.dart';
import 'vocabulary.dart';

const _grades = [
  ('again', 'Again', Tokens.again),
  ('hard', 'Hard', Tokens.expression),
  ('good', 'Good', Tokens.good),
  ('easy', 'Easy', Tokens.progress),
];

/// "10 min", "3 days": how long until a card comes back.
String interval(int seconds) {
  final m = (seconds / 60).round();
  if (m < 1) return '<1 min';
  if (m < 60) return '$m min';
  final h = (m / 60).round();
  if (h < 24) return '$h h';
  final d = (h / 24).round();
  if (d < 60) return d == 1 ? '1 day' : '$d days';
  return '${(d / 30).round()} mo';
}

/// One due word at a time: the line and its clip, then the answer, then a grade.
/// The sidecar's FSRS scheduler decides when each word comes back; this only shows it.
class ReviewScreen extends StatefulWidget {
  const ReviewScreen({
    super.key,
    required this.sidecar,
    required this.nativeRtl,
  });

  final SidecarClient sidecar;
  final bool nativeRtl;

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  List<VocabEntry> due = [];
  int done = 0;
  bool loading = true;
  bool revealed = false;
  bool grading = false;
  Map<String, dynamic>? preview; // seconds until due, per grade
  String? error;

  VocabEntry? get current => due.isEmpty ? null : due.first;

  @override
  void initState() {
    super.initState();
    load();
  }

  /// Fetches what is due now. "Again" cards come back within minutes, so this runs again at the end.
  Future<void> load() async {
    setState(() => loading = true);
    try {
      final res = await widget.sidecar.send('GET', '/review/due?limit=50');
      due = [
        for (final e in res['entries'] as List)
          VocabEntry(e as Map<String, dynamic>),
      ];
      error = null;
    } catch (e) {
      error = '$e';
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> reveal() async {
    final e = current;
    if (e == null || revealed) return;
    setState(() => revealed = true);
    try {
      final p = await widget.sidecar.send('GET', '/review/${e.id}/preview');
      if (mounted && current == e) setState(() => preview = p);
    } catch (_) {
      // The buttons still work without their intervals.
    }
  }

  Future<void> grade(String rating) async {
    final e = current;
    if (e == null || !revealed || grading) return;
    setState(() => grading = true);
    try {
      await widget.sidecar.send('POST', '/review/${e.id}', {'rating': rating});
      setState(() {
        due.removeAt(0);
        done++;
        revealed = false;
        preview = null;
      });
      if (due.isEmpty) await load();
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Couldn't save the grade: $err")),
        );
      }
    } finally {
      if (mounted) setState(() => grading = false);
    }
  }

  KeyEventResult onKey(FocusNode _, KeyEvent k) {
    if (k is! KeyDownEvent) return KeyEventResult.ignored;
    final key = k.logicalKey;
    if (key == LogicalKeyboardKey.space || key == LogicalKeyboardKey.enter) {
      reveal();
      return KeyEventResult.handled;
    }
    const digits = [
      LogicalKeyboardKey.digit1,
      LogicalKeyboardKey.digit2,
      LogicalKeyboardKey.digit3,
      LogicalKeyboardKey.digit4,
    ];
    final i = digits.indexOf(key);
    if (i < 0) return KeyEventResult.ignored;
    grade(_grades[i].$1);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final e = current;
    final dir = widget.nativeRtl ? TextDirection.rtl : TextDirection.ltr;
    return Scaffold(
      body: Focus(
        autofocus: true,
        onKeyEvent: onKey,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(Tokens.inset),
            child: Column(
              children: [
                Row(
                  children: [
                    CtlButton(
                      label: 'Back to vocabulary',
                      onPressed: () => Navigator.pop(context),
                      child: const Icon(Icons.chevron_left_rounded),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      e == null
                          ? 'Review'
                          : 'Review  ·  ${done + 1} of ${done + due.length}',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 640),
                        child: GlassPanel(
                          padding: const EdgeInsets.all(26),
                          child: loading
                              ? const LinearProgressIndicator(minHeight: 2)
                              : error != null
                              ? Text(
                                  "Couldn't load the review: $error",
                                  style: const TextStyle(
                                    color: Colors.redAccent,
                                  ),
                                )
                              : e == null
                              ? _Done(reviewed: done)
                              : Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    ClipView(key: ValueKey(e.id), entry: e),
                                    const SizedBox(height: 18),
                                    if (!revealed)
                                      FilledButton(
                                        onPressed: reveal,
                                        child: const Text(
                                          'Show answer  (Space)',
                                        ),
                                      )
                                    else ...[
                                      Text(
                                        e.term,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          fontSize: 26,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      if (e.ipa case final String ipa
                                          when ipa.isNotEmpty)
                                        Text(
                                          ipa,
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            color: Tokens.muted,
                                          ),
                                        ),
                                      const SizedBox(height: 6),
                                      Text(
                                        e.translation,
                                        textAlign: TextAlign.center,
                                        textDirection: dir,
                                        style: Tokens.arabic.copyWith(
                                          fontSize: 22,
                                          color: Tokens.translation,
                                        ),
                                      ),
                                      Text(
                                        e.explanation,
                                        textAlign: TextAlign.center,
                                        textDirection: dir,
                                        style: Tokens.arabic.copyWith(
                                          color: Tokens.muted,
                                        ),
                                      ),
                                      const SizedBox(height: 20),
                                      Row(
                                        children: [
                                          for (final (i, (id, label, color))
                                              in _grades.indexed) ...[
                                            if (i > 0) const SizedBox(width: 8),
                                            Expanded(
                                              child: _GradeButton(
                                                label: label,
                                                color: color,
                                                hint: preview?[id] is int
                                                    ? interval(
                                                        preview![id] as int,
                                                      )
                                                    : '${i + 1}',
                                                onPressed: grading
                                                    ? null
                                                    : () => grade(id),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GradeButton extends StatelessWidget {
  const _GradeButton({
    required this.label,
    required this.color,
    required this.hint,
    required this.onPressed,
  });

  final String label;
  final Color color;
  final String hint;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: onPressed,
    style: OutlinedButton.styleFrom(
      foregroundColor: color,
      side: BorderSide(color: color.withValues(alpha: .4)),
      padding: const EdgeInsets.symmetric(vertical: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    child: Column(
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
        Text(hint, style: const TextStyle(fontSize: 12, color: Tokens.muted)),
      ],
    ),
  );
}

class _Done extends StatelessWidget {
  const _Done({required this.reviewed});

  final int reviewed;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      const Icon(
        Icons.check_circle_outline_rounded,
        size: 40,
        color: Tokens.good,
      ),
      const SizedBox(height: 10),
      Text(
        reviewed == 0
            ? 'Nothing is due right now.'
            : 'Done for now: $reviewed reviewed.',
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 4),
      const Text(
        'Words come back when they are due again.',
        style: TextStyle(color: Tokens.muted),
      ),
    ],
  );
}
