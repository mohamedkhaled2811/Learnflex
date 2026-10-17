/// The folders a bundled asset path is built from.
///
/// An asset path is relative to the Flutter package root, exactly as
/// `pubspec.yaml` declares it, so it reads the same on every platform.
abstract final class AssetDirectory {
  /// The bundle root: the prefix every `assets:` entry is written against.
  static const root = 'assets';

  static const logo = '$root/logo';
  static const fonts = '$root/fonts';
}

/// The files shipped inside the bundle.
abstract final class AssetPath {
  /// The Linux window icon, set while the system title bar is hidden.
  static const appIconPng = '${AssetDirectory.logo}/app_icon.png';

  /// The same mark as source; `LogoMark` draws its paths instead of loading it.
  static const appIconSvg = '${AssetDirectory.logo}/app_icon.svg';

  /// The families in the `fonts:` block of `pubspec.yaml`. Flutter resolves a
  /// font by family name, so nothing opens these by path; they are listed to
  /// keep every asset location in one place.
  static const outfitFont = '${AssetDirectory.fonts}/Outfit-Variable.ttf';
  static const notoNaskhArabicFont =
      '${AssetDirectory.fonts}/NotoNaskhArabic-Variable.ttf';
}
