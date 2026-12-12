import 'values_manager.dart';

abstract final class AppSize {
  // Side panel
  static const panelWidth = AppScale.s420;
  static const inset = AppScale.s24;

  // Brand
  /// The mark beside the wordmark on the app's own bar. The library header
  /// draws the same mark at `LibrarySize.logo`.
  static const logoMark = AppScale.s18;

  // Control buttons and their icons
  static const controlButton = AppScale.s44;
  static const controlIconLarge = AppScale.s26;
  static const controlIcon = AppScale.s22;
  static const controlIconSmall = AppScale.s20;

  // Painted timeline
  static const timelineHeight = AppScale.s18;
  static const markerHeight = AppScale.s14;

  /// The rail the bar is drawn on, and the taller bar that marks the A–B loop,
  /// as the half-height each side of the timeline's midline.
  static const railHalfHeight = AppScale.s2;
  static const loopBarHalfHeight = AppScale.s4;

  static const knobRadius = AppScale.s7;
  static const knobGlowRadius = AppScale.s9;

  // Volume bar
  static const sliderWidth = AppScale.s80;
  static const sliderTrackHeight = AppScale.s3;

  // Content widths
  static const chatBubbleMaxWidth = AppScale.s340;
  static const dialogMaxWidth = AppScale.s560;

  /// Below this width a row stacks its actions under its content.
  static const breakpoint = AppScale.s560;

  // Screen layout
  static const layoutInset = AppScale.s28;
  static const controlBarBottom = AppScale.s28;
  static const subtitleBottom = AppScale.s140;
  static const feedItemGap = AppScale.s12;

  /// The clearance between the side panel and the control bar under it.
  static const panelBarGap = AppScale.s12;
}

/// The library page.
abstract final class LibrarySize {
  /// The widest the page's content gets.
  static const contentMax = AppScale.s1360;

  /// The side gutter at its narrowest and widest.
  static const gutterMin = AppScale.s16;
  static const gutterMax = AppScale.s48;

  /// The hero, header included, is at least this tall.
  static const heroMinHeight = AppScale.s640;
  static const heroTextMin = AppScale.s520;
  static const heroTextMax = AppScale.s680;
  static const heroProgressMax = AppScale.s460;
  static const asideWidth = AppScale.s360;

  /// From this width the header keeps to one row.
  static const headerRow = AppScale.s880;
  static const searchWidth = AppScale.s260;

  /// A video tile is at least this wide.
  static const tileMin = AppScale.s280;
  static const menuWidth = AppScale.s260;

  /// A still in a folder's row asks for this width, takes at most
  /// [folderChipMax] when the folder holds too few videos to fill the row,
  /// and sits [folderChipGap] from the next still.
  static const folderChip = AppScale.s220;
  static const folderChipMax = AppScale.s280;
  static const folderChipGap = AppScale.s12;

  /// A frame's shape: a video's, and a video's still in a folder's row.
  static const frameAspect = 16 / 9;

  static const logo = AppScale.s40;
  static const bigButton = AppScale.s52;
  static const playDisc = AppScale.s56;
  static const tick = AppScale.s30;

  /// How far a hovered thumbnail rises.
  static const lift = AppScale.s4;
}
