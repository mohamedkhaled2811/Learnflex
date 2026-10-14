import 'values_manager.dart';

abstract final class AppSize {
  // Side panel
  static const panelWidth = AppScale.s420;
  static const inset = AppScale.s24;

  // Control buttons and their icons
  static const controlButton = AppScale.s44;
  static const controlIconLarge = AppScale.s26;
  static const controlIcon = AppScale.s22;
  static const controlIconSmall = AppScale.s20;

  // Painted timeline
  static const timelineHeight = AppScale.s18;
  static const markerHeight = AppScale.s14;
  static const knobRadius = AppScale.s7;
  static const knobGlowRadius = AppScale.s9;

  // Volume slider
  static const sliderWidth = AppScale.s80;
  static const sliderTrackHeight = AppScale.s3;
  static const sliderThumbRadius = AppScale.s6;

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
}
