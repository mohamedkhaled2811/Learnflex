import 'package:flutter/material.dart';
import 'package:learnflex/features/profiles/domain/entities/profile.dart';

/// The palette an avatar color is picked from, by profile id.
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

/// A learner's initial on their avatar color.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.profile,
    this.radius = 13,
    this.fontSize = 13,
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
      style: TextStyle(
        fontSize: fontSize,
        fontWeight: FontWeight.w600,
        color: Colors.white,
      ),
    ),
  );
}
