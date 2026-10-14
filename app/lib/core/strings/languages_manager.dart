/// The languages a learner can pick, and the tags a film puts on its subtitles.
///
/// A code is the ISO 639-1 one the app works in ('en'): a profile stores those,
/// the sidecar answers in those, and a film's own tags are normalized into them.
abstract final class Languages {
  /// Every language a profile can pick, each named in itself. The keys are the
  /// codes; the order is the order a picker lists them in.
  static const names = {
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

  /// The languages written right to left.
  static const rtl = {'ar', 'fa', 'he', 'ur'};

  /// ISO 639-2 codes (what MKV tags use) for the ISO 639-1 codes the app uses.
  static const _threeToTwo = {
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

  /// The name of [code] as it reads in that language, or the code itself when
  /// the app has no name for it.
  static String name(String code) => names[code] ?? code;

  /// Whether [code] is written right to left.
  static bool isRtl(String code) => rtl.contains(code);

  /// 'eng', 'en', 'en-US' and 'EN' all become 'en'; an unknown tag always ends
  /// up lower case and without its region.
  static String? normalize(String? tag) {
    if (tag == null || tag.isEmpty) return null;
    final base = tag.toLowerCase().split(RegExp('[-_]')).first;
    return _threeToTwo[base] ?? base;
  }
}
