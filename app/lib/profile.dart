import 'package:flutter/foundation.dart';

import 'core/sidecar/sidecar_client.dart';

const levels = ['A1', 'A2', 'B1', 'B2', 'C1', 'C2'];

/// How many of the most common words a new profile marks known, by level (wordfreq rank).
const knownTopN = {
  'A1': 0,
  'A2': 1000,
  'B1': 2000,
  'B2': 4000,
  'C1': 8000,
  'C2': 15000,
};

/// A learner: the language they learn, the one cards explain in, and their level.
class Profile {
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
}

/// The profiles and which one is active. The sidecar keeps the choice; this mirrors it.
class Profiles extends ChangeNotifier {
  Profiles(this.sidecar);

  final SidecarClient sidecar;
  List<Profile> all = [];
  int? activeId;

  Profile get active => all.firstWhere((p) => p.id == activeId);

  Future<void> load() async {
    final res = await sidecar.send('GET', '/profiles');
    all = [
      for (final p in res['profiles'] as List)
        Profile.fromJson(p as Map<String, dynamic>),
    ];
    activeId = res['active_id'] as int;
    notifyListeners();
  }

  Future<void> activate(int id) async {
    await sidecar.send('POST', '/profiles/$id/activate');
    activeId = id;
    notifyListeners();
  }

  /// Creates and activates a profile; `knownTopN` common words are marked known first.
  Future<Profile> create({
    required String name,
    required String targetLang,
    required String nativeLang,
    required String level,
    int knownTopN = 0,
  }) async {
    final p = Profile.fromJson(
      await sidecar.send('POST', '/profiles', {
        'name': name,
        'target_lang': targetLang,
        'native_lang': nativeLang,
        'level': level,
        'known_top_n': knownTopN,
      }),
    );
    all = [...all, p];
    activeId = p.id;
    notifyListeners();
    return p;
  }
}
