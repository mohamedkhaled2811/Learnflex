/// Languages a profile can pick, each named in itself.
const languageNames = {
  'en': 'English',
  'ar': 'العربية',
  'fr': 'Français',
  'de': 'Deutsch',
  'es': 'Español',
  'it': 'Italiano',
  'pt': 'Português',
  'ru': 'Русский',
  'tr': 'Türkçe',
  'nl': 'Nederlands',
  'ja': '日本語',
  'ko': '한국어',
  'zh': '中文',
};

String languageName(String code) => languageNames[code] ?? code;

/// Right-to-left scripts, for the native-language line.
bool isRtl(String lang) => const {'ar', 'fa', 'he', 'ur'}.contains(lang);

// ISO 639-2 codes (what MKV tags use) for the ISO 639-1 codes the app uses.
const _threeToTwo = {
  'eng': 'en',
  'ara': 'ar',
  'fre': 'fr',
  'fra': 'fr',
  'ger': 'de',
  'deu': 'de',
  'spa': 'es',
  'ita': 'it',
  'por': 'pt',
  'rus': 'ru',
  'jpn': 'ja',
  'kor': 'ko',
  'chi': 'zh',
  'zho': 'zh',
  'tur': 'tr',
  'dut': 'nl',
  'nld': 'nl',
  'pol': 'pl',
  'swe': 'sv',
  'hin': 'hi',
  'per': 'fa',
  'fas': 'fa',
  'heb': 'he',
  'ukr': 'uk',
};

/// 'eng', 'en', 'en-US' and 'EN' all become 'en'; unknown 3-letter codes pass through.
String? normalizeLang(String? tag) {
  if (tag == null || tag.isEmpty) return null;
  final base = tag.toLowerCase().split(RegExp('[-_]')).first;
  return _threeToTwo[base] ?? base;
}

/// SPEC › Subtitle pipeline order: an external file in the target language (or with
/// no language in its name, when [untaggedCounts]), then an embedded text track in it,
/// then subtitles made earlier by speech recognition.
Map<String, dynamic>? defaultSource(
  List<Map<String, dynamic>> sources,
  String target, {
  bool untaggedCounts = true,
}) {
  bool fits(Map<String, dynamic> s, {required bool untaggedOk}) =>
      s['image'] != true &&
      (normalizeLang(s['lang']) == target || (untaggedOk && s['lang'] == null));
  for (final s in sources) {
    if (s['kind'] == 'external' && fits(s, untaggedOk: untaggedCounts)) {
      return s;
    }
  }
  for (final kind in ['embedded', 'whisper']) {
    for (final s in sources) {
      if (s['kind'] == kind && fits(s, untaggedOk: false)) return s;
    }
  }
  return null;
}
