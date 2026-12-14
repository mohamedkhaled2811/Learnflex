import 'package:equatable/equatable.dart';
import 'package:learnflex/features/player/domain/entities/loop_range.dart';

/// What the player's window and its floating controls are doing: whether the
/// window is fullscreen, where the A-B loop stands, whether the engine is
/// playing, and whether the control bar is on screen.
class ControlsState extends Equatable {
  const ControlsState({
    this.fullscreen = false,
    this.loop = LoopRange.none,
    this.playing = false,
    this.visible = true,
    this.overBar = false,
  });

  final bool fullscreen;

  /// Where the A-B loop stands: no mark, A alone, or both ends.
  final LoopRange loop;

  /// Whether the engine is playing, as last reported to the cubit. While it
  /// is not, the bar stays on screen; while it is, the bar hides itself once
  /// nobody has moved the pointer or pressed a key for the hide-after wait.
  final bool playing;

  /// Whether the control bar is drawn.
  final bool visible;

  /// The pointer is over the control bar, which keeps it on screen.
  final bool overBar;

  ControlsState copyWith({
    bool? fullscreen,
    LoopRange? loop,
    bool? playing,
    bool? visible,
    bool? overBar,
  }) => ControlsState(
    fullscreen: fullscreen ?? this.fullscreen,
    loop: loop ?? this.loop,
    playing: playing ?? this.playing,
    visible: visible ?? this.visible,
    overBar: overBar ?? this.overBar,
  );

  @override
  List<Object?> get props => [fullscreen, loop, playing, visible, overBar];
}
