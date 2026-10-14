import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/radii_manager.dart';
import 'package:learnflex/core/design/typography_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/features/profiles/domain/entities/profile.dart';
import 'package:learnflex/features/profiles/presentation/cubit/profiles_cubit.dart';
import 'package:learnflex/features/profiles/presentation/cubit/profiles_state.dart';
import 'package:learnflex/features/profiles/presentation/widgets/new_profile_form.dart';
import 'package:learnflex/features/profiles/presentation/widgets/profile_avatar.dart';
import 'package:learnflex/languages.dart';

/// "Who's watching?": a tile per profile, plus a form to add one. Reads
/// [ProfilesCubit] from the tree and reports the chosen learner through
/// [onPicked].
class ProfilePicker extends StatefulWidget {
  const ProfilePicker({super.key, this.onPicked});

  final ValueChanged<Profile>? onPicked;

  @override
  State<ProfilePicker> createState() => _ProfilePickerState();
}

class _ProfilePickerState extends State<ProfilePicker> {
  bool adding = false;

  /// Runs [action] and reports the learner it returns, if any, to [onPicked].
  Future<void> run(Future<Profile?> Function() action) async {
    final profile = await action();
    if (profile != null) widget.onPicked?.call(profile);
  }

  Future<void> pick(Profile p) => run(() async {
    final cubit = context.read<ProfilesCubit>();
    return await cubit.activate(p.id) ? p : null;
  });

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<ProfilesCubit, ProfilesState>(
    builder: (context, state) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          "Who's watching?",
          style: TextStyle(
            fontSize: AppFontSize.s24,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: AppScale.s28),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppScale.s18,
          runSpacing: AppScale.s18,
          children: [
            for (final p in state.all)
              _Tile(
                selected: p.id == state.activeId,
                autofocus: p.id == state.activeId,
                onTap: state.busy ? null : () => pick(p),
                avatar: ProfileAvatar(
                  profile: p,
                  radius: AppScale.s32,
                  fontSize: AppFontSize.s24,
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
                      fontSize: AppFontSize.s13,
                      color: ColorManager.muted,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppScale.s10,
                      vertical: AppScale.s2,
                    ),
                    decoration: BoxDecoration(
                      color: ColorManager.accent.withValues(alpha: .22),
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                    ),
                    child: Text(
                      p.level,
                      style: const TextStyle(
                        fontSize: AppFontSize.s11_5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: AppLetterSpacing.level,
                        color: ColorManager.accentSoft,
                      ),
                    ),
                  ),
                ],
              ),
            _Tile(
              dashed: true,
              selected: adding,
              onTap: state.busy ? null : () => setState(() => adding = true),
              avatar: const _AddAvatar(),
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
          const SizedBox(height: AppScale.s28),
          NewProfileForm(
            busy: state.busy,
            onCancel: () => setState(() => adding = false),
            onCreate: (draft) => run(() async {
              final cubit = context.read<ProfilesCubit>();
              return cubit.create(
                name: draft.name,
                targetLang: draft.targetLang,
                nativeLang: draft.nativeLang,
                level: draft.level,
                knownTopN: draft.knownTopN,
              );
            }),
          ),
        ],
        if (state.error case final String error) ...[
          const SizedBox(height: AppScale.s16),
          Text(error, style: const TextStyle(color: ColorManager.error)),
        ],
      ],
    ),
  );
}

/// The "Add profile" avatar: a "+" on a faint circle.
class _AddAvatar extends StatelessWidget {
  const _AddAvatar();

  @override
  Widget build(BuildContext context) => Container(
    width: AppScale.s64,
    height: AppScale.s64,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: ColorManager.fill, shape: BoxShape.circle),
    child: const Text(
      '+',
      style: TextStyle(
        fontSize: AppFontSize.s32,
        fontWeight: FontWeight.w300,
        color: ColorManager.muted,
      ),
    ),
  );
}

/// A 150 px glass tile; dashed for the "Add profile" tile.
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
      padding: const EdgeInsets.fromLTRB(
        AppScale.s14,
        AppScale.s20,
        AppScale.s14,
        AppScale.s16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          avatar,
          for (final c in children) ...[
            const SizedBox(height: AppScale.s10),
            c,
          ],
        ],
      ),
    );
    return SizedBox(
      width: AppScale.s150,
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
                    side: BorderSide(
                      color: selected
                          ? ColorManager.accent
                          : ColorManager.glassBorder,
                      width: selected ? AppScale.s2 : AppScale.s1,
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
      ..strokeWidth = AppScale.s1
      ..color = selected ? ColorManager.accent : ColorManager.dashedBorder;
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

/// Shows the picker as a dialog; returns the chosen learner, or null when it is
/// dismissed.
Future<Profile?> showProfilePicker(BuildContext context) => showDialog<Profile>(
  context: context,
  barrierColor: ColorManager.scrimModal,
  builder: (context) => Dialog(
    backgroundColor: Colors.transparent,
    child: SingleChildScrollView(
      child: ProfilePicker(onPicked: (p) => Navigator.pop(context, p)),
    ),
  ),
);
