import 'package:flutter/material.dart';

import 'glass.dart';
import 'languages.dart';
import 'profile.dart';
import 'theme.dart';

const _avatarColors = [
  Color(0xFF5865F2),
  Color(0xFFB4508A),
  Color(0xFF2F8F8A),
  Color(0xFFC77D2E),
  Color(0xFF6E56CF),
  Color(0xFF3B82A0),
];

Color avatarColor(Profile p) => _avatarColors[p.id % _avatarColors.length];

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
          style: TextStyle(fontSize: 28, fontWeight: FontWeight.w500),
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
                avatar: CircleAvatar(
                  radius: 32,
                  backgroundColor: avatarColor(p),
                  child: Text(
                    p.name.characters.first.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
                title: p.name,
                lines: [
                  '${languageName(p.targetLang)} → ${languageName(p.nativeLang)}',
                ],
                chip: p.level,
              ),
            _Tile(
              selected: adding,
              onTap: busy ? null : () => setState(() => adding = true),
              avatar: CircleAvatar(
                radius: 32,
                backgroundColor: Colors.white.withValues(alpha: .06),
                child: const Icon(Icons.add_rounded, color: Tokens.muted),
              ),
              title: 'Add profile',
              lines: const [],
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

class _Tile extends StatelessWidget {
  const _Tile({
    required this.selected,
    required this.onTap,
    required this.avatar,
    required this.title,
    required this.lines,
    this.chip,
    this.autofocus = false,
  });

  final bool selected;
  final VoidCallback? onTap;
  final Widget avatar;
  final String title;
  final List<String> lines;
  final String? chip;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(Tokens.panelRadius);
    return SizedBox(
      width: 150,
      height: 190,
      child: Material(
        color: Tokens.glass,
        shape: RoundedRectangleBorder(
          borderRadius: shape,
          side: BorderSide(
            color: selected ? Tokens.accent : Tokens.glassBorder,
            width: selected ? 2 : 1,
          ),
        ),
        child: InkWell(
          borderRadius: shape,
          autofocus: autofocus,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                avatar,
                const SizedBox(height: 10),
                Text(
                  title,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                for (final l in lines)
                  Text(
                    l,
                    overflow: TextOverflow.ellipsis,
                    style: Tokens.arabic.copyWith(
                      fontSize: 13,
                      color: Tokens.muted,
                    ),
                  ),
                if (chip != null) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Tokens.accent.withValues(alpha: .22),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      chip!,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Tokens.accentSoft,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

typedef NewProfile = ({
  String name,
  String targetLang,
  String nativeLang,
  String level,
  int knownTopN,
});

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

  DropdownButtonFormField<String> _language(
    String label,
    String value,
    ValueChanged<String> onChanged,
  ) => DropdownButtonFormField<String>(
    initialValue: value,
    decoration: InputDecoration(labelText: label),
    items: [
      for (final MapEntry(:key, :value) in languageNames.entries)
        DropdownMenuItem(
          value: key,
          child: Text(value, style: Tokens.arabic),
        ),
    ],
    onChanged: (v) => setState(() => onChanged(v!)),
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
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            TextField(
              controller: name,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Name'),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 8),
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
                  style: TextStyle(color: Tokens.expression),
                ),
              ),
            const SizedBox(height: 14),
            const Text('My level', style: TextStyle(color: Tokens.muted)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              children: [
                for (final l in levels)
                  ChoiceChip(
                    label: Text(l),
                    selected: level == l,
                    onSelected: (_) => setState(() => level = l),
                  ),
              ],
            ),
            if (n > 0) ...[
              const SizedBox(height: 10),
              // Its own Material: the glass panel's fill would hide the tile's ink.
              Material(
                type: MaterialType.transparency,
                child: CheckboxListTile(
                  value: markCommon,
                  onChanged: (v) => setState(() => markCommon = v!),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(
                    'Mark the $n most common words as known, '
                    "so easy words don't become cards",
                  ),
                ),
              ),
            ],
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: widget.onCancel,
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: ready
                      ? () => widget.onCreate((
                          name: name.text.trim(),
                          targetLang: targetLang,
                          nativeLang: nativeLang,
                          level: level,
                          knownTopN: markCommon ? n : 0,
                        ))
                      : null,
                  child: Text(widget.busy ? 'Creating…' : 'Create profile'),
                ),
              ],
            ),
          ],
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
