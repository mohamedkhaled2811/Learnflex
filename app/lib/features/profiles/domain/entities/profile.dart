import 'package:equatable/equatable.dart';

/// A learner: the language they learn, the one cards explain in, and their level.
class Profile extends Equatable {
  const Profile({
    required this.id,
    required this.name,
    required this.nativeLang,
    required this.targetLang,
    required this.level,
  });

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
    id: j['id'] as int,
    name: j['name'] as String,
    nativeLang: j['native_lang'] as String,
    targetLang: j['target_lang'] as String,
    level: j['level'] as String,
  );

  final int id;
  final String name;
  final String nativeLang;
  final String targetLang;
  final String level;

  @override
  List<Object?> get props => [id, name, nativeLang, targetLang, level];
}
