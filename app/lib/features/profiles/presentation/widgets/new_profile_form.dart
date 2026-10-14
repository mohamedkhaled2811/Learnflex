import 'package:flutter/material.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/typography_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/widgets/glass.dart';
import 'package:learnflex/features/profiles/domain/known_words.dart';
import 'package:learnflex/languages.dart';

/// The answers a new profile is created from.
typedef NewProfile = ({
  String name,
  String targetLang,
  String nativeLang,
  String level,
  int knownTopN,
});

/// The outline a form field is drawn in.
InputDecoration boxField() => InputDecoration(
  isDense: true,
  filled: true,
  fillColor: ColorManager.fillSoft,
  contentPadding: const EdgeInsets.symmetric(
    horizontal: AppScale.s12,
    vertical: AppScale.s9,
  ),
  border: OutlineInputBorder(
    borderRadius: BorderRadius.circular(AppRadii.notice),
    borderSide: const BorderSide(color: ColorManager.glassBorder),
  ),
  enabledBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(AppRadii.notice),
    borderSide: const BorderSide(color: ColorManager.glassBorder),
  ),
  focusedBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(AppRadii.notice),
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
      Text(
        label,
        style: const TextStyle(
          fontSize: AppFontSize.s13,
          color: ColorManager.muted,
        ),
      ),
      const SizedBox(height: AppScale.s6),
      child,
    ],
  );
}

/// Name, the two languages, the level, and whether to mark common words known.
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
              style: AppText.arabic.copyWith(fontSize: AppFontSize.s15),
            ),
          ),
      ],
      onChanged: (v) => setState(() => onChanged(v!)),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final n = knownWordsByLevel[level]!;
    final ready =
        name.text.trim().isNotEmpty && targetLang != nativeLang && !widget.busy;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AppScale.s460),
      child: GlassPanel(
        padding: const EdgeInsets.all(AppScale.s22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'New profile',
              style: TextStyle(
                fontSize: AppFontSize.s17,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppScale.s14),
            _Field(
              'Name',
              TextField(
                controller: name,
                autofocus: true,
                style: const TextStyle(fontSize: AppFontSize.s15),
                decoration: boxField(),
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(height: AppScale.s14),
            Row(
              children: [
                Expanded(
                  child: _language(
                    "I'm learning",
                    targetLang,
                    (v) => targetLang = v,
                  ),
                ),
                const SizedBox(width: AppScale.s12),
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
                padding: EdgeInsets.only(top: AppScale.s6),
                child: Text(
                  'Pick two different languages.',
                  style: TextStyle(
                    color: ColorManager.expression,
                    fontSize: AppFontSize.s13,
                  ),
                ),
              ),
            const SizedBox(height: AppScale.s14),
            _Field(
              'My level',
              Wrap(
                spacing: AppScale.s6,
                runSpacing: AppScale.s6,
                children: [
                  for (final l in knownWordsByLevel.keys)
                    FilterPill(
                      l,
                      height: AppScale.s30,
                      on: level == l,
                      onTap: () => setState(() => level = l),
                    ),
                ],
              ),
            ),
            if (n > 0) ...[
              const SizedBox(height: AppScale.s14),
              _Bootstrap(
                count: n,
                lang: languageName(targetLang),
                checked: markCommon,
                onChanged: (v) => setState(() => markCommon = v),
              ),
            ],
            const SizedBox(height: AppScale.s14),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                PillButton(
                  label: 'Cancel',
                  ghost: true,
                  onPressed: widget.onCancel,
                ),
                const SizedBox(width: AppScale.s10),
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

/// The box that offers to mark the level's most common words as known.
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
    final shape = BorderRadius.circular(AppRadii.notice);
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
            padding: const EdgeInsets.symmetric(
              horizontal: AppScale.s12,
              vertical: AppScale.s10,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: AppScale.s18,
                  height: AppScale.s18,
                  margin: const EdgeInsets.only(top: AppScale.s2),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: checked ? ColorManager.accent : Colors.transparent,
                    borderRadius: BorderRadius.circular(AppRadii.checkbox),
                    border: checked
                        ? null
                        : Border.all(color: ColorManager.muted),
                  ),
                  child: checked
                      ? const Icon(
                          Icons.check,
                          size: AppScale.s13,
                          color: ColorManager.white,
                        )
                      : null,
                ),
                const SizedBox(width: AppScale.s10),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      style: const TextStyle(
                        fontSize: AppFontSize.s13_5,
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
