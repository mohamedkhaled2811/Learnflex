import 'package:flutter/material.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/features/profiles/domain/entities/profile.dart';

/// The avatar color of [p], by profile id.
Color avatarColor(Profile p) =>
    ColorManager.avatarPalette[(p.id - 1) % ColorManager.avatarPalette.length];

/// A learner's initial on their avatar color.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.profile,
    this.radius = AppScale.s13,
    this.fontSize = AppFontSize.s13,
  });

  final Profile profile;
  final double radius;
  final double fontSize;

  @override
  Widget build(BuildContext context) => CircleAvatar(
    radius: radius,
    backgroundColor: avatarColor(profile),
    child: Text(
      profile.name.characters.first.toUpperCase(),
      style: AppTextStyles.semiBold(size: fontSize, color: ColorManager.white),
    ),
  );
}
