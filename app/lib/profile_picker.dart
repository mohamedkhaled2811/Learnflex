import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/typography_manager.dart';

import 'package:learnflex/core/widgets/glass.dart';
import 'languages.dart';
import 'profile.dart';

const _avatarColors = [
  Color(0xFF5865F2),
  Color(0xFFB4508A),
  Color(0xFF2F8F8A),
  Color(0xFFC77D2E),
  Color(0xFF6E56CF),
  Color(0xFF3B82A0),
];

Color avatarColor(Profile p) =>
    _avatarColors[(p.id - 1) % _avatarColors.length];

/// "Who's watching?": a tile per profile, plus a form to add one.
/// [onPicked] runs after the choice is saved in the sidecar.
class ProfilePicker extends StatefulWidget {
  const ProfilePicker({
    super.key,
    required this.profiles,
    required this.onPicked,
  });

  final Profiles profiles;
  final ValueChanged<Profile> onPicked;

  @override
  State<ProfilePicker> createState() => _ProfilePickerState();
}

class _ProfilePickerState extends State<ProfilePicker> {
  bool adding = false;
  bool busy = false;
  String? error;

  Future<void> run(Future<Profile> Function() action) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      widget.onPicked(await action());
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void pick(Profile p) => run(() async {
    await widget.profiles.activate(p.id);
    return p;
  });

  @override
  Widget build(BuildContext context) {
    final profiles = widget.profiles;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          "Who's watching?",
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 28),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 18,
          runSpacing: 18,
          children: [
            for (final p in profiles.all)
              _Tile(
                selected: p.id == profiles.activeId,
                autofocus: p.id == profiles.activeId,
                onTap: busy ? null : () => pick(p),
                avatar: _Avatar(
                  color: avatarColor(p),
                  child: Text(
                    p.name.characters.first.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
                children: [
                  Text(
                    p.name,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    '${languageName(p.targetLang)} → ${languageName(p.nativeLang)}',
                    overflow: TextOverflow.ellipsis,
                    style: AppText.arabic.copyWith(
                      fontSize: 13,
                      color: ColorManager.muted,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: ColorManager.accent.withValues(alpha: .22),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      p.level,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: .7,
                        color: ColorManager.accentSoft,
                      ),
                    ),
                  ),
                ],
              ),
            _Tile(
              dashed: true,
              selected: adding,
              onTap: busy ? null : () => setState(() => adding = true),
              avatar: _Avatar(
                color: Colors.white.withValues(alpha: .06),
                child: const Text(
                  '+',
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w300,
                    color: ColorManager.muted,
                  ),
                ),
              ),
              children: const [
                Text(
                  'Add profile',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: ColorManager.muted,
                  ),
                ),
              ],
            ),
          ],
        ),
        if (adding) ...[
          const SizedBox(height: 28),
          NewProfileForm(
            busy: busy,
            onCancel: () => setState(() => adding = false),
            onCreate: (f) => run(
              () => profiles.create(
                name: f.name,
                targetLang: f.targetLang,
                nativeLang: f.nativeLang,
                level: f.level,
                knownTopN: f.knownTopN,
              ),
            ),
          ),
        ],
        if (error != null) ...[
          const SizedBox(height: 16),
          Text(error!, style: const TextStyle(color: Colors.redAccent)),
        ],
      ],
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.color, required this.child});

  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: 64,
    height: 64,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    child: child,
  );
}

/// A 150 px glass tile. Selected: accent border with a ring; dashed: the "Add profile" tile.
class _Tile extends StatelessWidget {
  const _Tile({
    required this.selected,
    required this.onTap,
    required this.avatar,
    required this.children,
    this.autofocus = false,
    this.dashed = false,
  });

  final bool selected;
  final VoidCallback? onTap;
  final Widget avatar;
  final List<Widget> children;
  final bool autofocus;
  final bool dashed;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(AppRadii.panel);
    final content = Padding(
      padding: const EdgeInsets.fromLTRB(14, 20, 14, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          avatar,
          for (final c in children) ...[const SizedBox(height: 10), c],
        ],
      ),
    );
    return SizedBox(
      width: 150,
      child: ClipRRect(
        borderRadius: shape,
        child: BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: ColorManager.glassBlurSigma,
            sigmaY: ColorManager.glassBlurSigma,
          ),
          child: Material(
            color: ColorManager.glass,
            shape: dashed
                ? null
                : RoundedRectangleBorder(
                    borderRadius: shape,
                    // Selected: the border plus a 1 px ring, as in the mockup.
                    side: BorderSide(
                      color: selected ? ColorManager.accent : ColorManager.glassBorder,
                      width: selected ? 2 : 1,
                    ),
                  ),
            borderRadius: dashed ? shape : null,
            child: InkWell(
              borderRadius: shape,
              autofocus: autofocus,
              onTap: onTap,
              child: dashed
                  ? CustomPaint(
                      painter: _DashedBorder(selected),
                      child: content,
                    )
                  : content,
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedBorder extends CustomPainter {
  _DashedBorder(this.selected);

  final bool selected;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = selected ? ColorManager.accent : Colors.white.withValues(alpha: .25);
    final outline = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          const Radius.circular(AppRadii.panel),
        ).deflate(.5),
      );
    for (final metric in outline.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 9) {
        canvas.drawPath(metric.extractPath(d, d + 5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) => old.selected != selected;
}

typedef NewProfile = ({
  String name,
  String targetLang,
  String nativeLang,
  String level,
  int knownTopN,
});

/// The mockup's field: a small muted label over a 40 px rounded box.
InputDecoration boxField() => InputDecoration(
  isDense: true,
  filled: true,
  fillColor: Colors.white.withValues(alpha: .05),
  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
  border: OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: const BorderSide(color: ColorManager.glassBorder),
  ),
  enabledBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: const BorderSide(color: ColorManager.glassBorder),
  ),
  focusedBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: const BorderSide(color: ColorManager.accentSoft),
  ),
);

class _Field extends StatelessWidget {
  const _Field(this.label, this.child);

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(label, style: const TextStyle(fontSize: 13, color: ColorManager.muted)),
      const SizedBox(height: 6),
      child,
    ],
  );
}

/// Name, the two languages, the level, and whether to mark common words known (P3-2).
class NewProfileForm extends StatefulWidget {
  const NewProfileForm({
    super.key,
    required this.busy,
    required this.onCancel,
    required this.onCreate,
  });

  final bool busy;
  final VoidCallback onCancel;
  final ValueChanged<NewProfile> onCreate;

  @override
  State<NewProfileForm> createState() => _NewProfileFormState();
}

class _NewProfileFormState extends State<NewProfileForm> {
  final name = TextEditingController();
  String targetLang = 'en';
  String nativeLang = 'ar';
  String level = 'B1';
  bool markCommon = true;

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Widget _language(
    String label,
    String value,
    ValueChanged<String> onChanged,
  ) => _Field(
    label,
    DropdownButtonFormField<String>(
      initialValue: value,
      isDense: true,
      isExpanded: true,
      decoration: boxField(),
      items: [
        for (final MapEntry(:key, :value) in languageNames.entries)
          DropdownMenuItem(
            value: key,
            child: Text(
              value,
              overflow: TextOverflow.ellipsis,
              style: AppText.arabic.copyWith(fontSize: 15),
            ),
          ),
      ],
      onChanged: (v) => setState(() => onChanged(v!)),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final n = knownTopN[level]!;
    final ready =
        name.text.trim().isNotEmpty && targetLang != nativeLang && !widget.busy;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 460),
      child: GlassPanel(
        padding: const EdgeInsets.all(22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'New profile',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 14),
            _Field(
              'Name',
              TextField(
                controller: name,
                autofocus: true,
                style: const TextStyle(fontSize: 15),
                decoration: boxField(),
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _language(
                    "I'm learning",
                    targetLang,
                    (v) => targetLang = v,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _language(
                    'Explain in',
                    nativeLang,
                    (v) => nativeLang = v,
                  ),
                ),
              ],
            ),
            if (targetLang == nativeLang)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  'Pick two different languages.',
                  style: TextStyle(color: ColorManager.expression, fontSize: 13),
                ),
              ),
            const SizedBox(height: 14),
            _Field(
              'My level',
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final l in levels)
                    FilterPill(
                      l,
                      height: 30,
                      on: level == l,
                      onTap: () => setState(() => level = l),
                    ),
                ],
              ),
            ),
            if (n > 0) ...[
              const SizedBox(height: 14),
              _Bootstrap(
                count: n,
                lang: languageName(targetLang),
                checked: markCommon,
                onChanged: (v) => setState(() => markCommon = v),
              ),
            ],
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                PillButton(
                  label: 'Cancel',
                  ghost: true,
                  onPressed: widget.onCancel,
                ),
                const SizedBox(width: 10),
                PillButton(
                  label: widget.busy ? 'Creating…' : 'Create profile',
                  onPressed: ready
                      ? () => widget.onCreate((
                          name: name.text.trim(),
                          targetLang: targetLang,
                          nativeLang: nativeLang,
                          level: level,
                          knownTopN: markCommon ? n : 0,
                        ))
                      : null,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The blue box: "Mark the 8,000 most common English words as known…".
class _Bootstrap extends StatelessWidget {
  const _Bootstrap({
    required this.count,
    required this.lang,
    required this.checked,
    required this.onChanged,
  });

  final int count;
  final String lang;
  final bool checked;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(12);
    final digits = '$count'.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+$)'),
      (_) => ',',
    );
    return Semantics(
      checked: checked,
      child: Material(
        color: ColorManager.progress.withValues(alpha: .08),
        borderRadius: shape,
        child: InkWell(
          borderRadius: shape,
          onTap: () => onChanged(!checked),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 18,
                  height: 18,
                  margin: const EdgeInsets.only(top: 2),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: checked ? ColorManager.accent : Colors.transparent,
                    borderRadius: BorderRadius.circular(5),
                    border: checked ? null : Border.all(color: ColorManager.muted),
                  ),
                  child: checked
                      ? const Icon(Icons.check, size: 13, color: Colors.white)
                      : null,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: ColorManager.muted,
                      ),
                      children: [
                        const TextSpan(text: 'Mark the '),
                        TextSpan(
                          text: digits,
                          style: const TextStyle(
                            color: ColorManager.text,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        TextSpan(
                          text:
                              ' most common $lang words as known, so easy words '
                              "don't show up as cards. You can also import a word "
                              'list later from Vocabulary.',
                        ),
                      ],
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

/// The picker over the player, to switch learner later.
Future<Profile?> showProfilePicker(BuildContext context, Profiles profiles) =>
    showDialog<Profile>(
      context: context,
      barrierColor: Colors.black87,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: SingleChildScrollView(
          child: ProfilePicker(
            profiles: profiles,
            onPicked: (p) => Navigator.pop(context, p),
          ),
        ),
      ),
    );
