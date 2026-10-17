import 'package:equatable/equatable.dart';
import 'package:learnflex/features/player/domain/entities/loop_range.dart';

/// What the player's window and its floating controls are doing: whether the
/// window is fullscreen, where the A-B loop stands, and whether the control bar
/// is on screen.
class ControlsState extends Equatable {
  const ControlsState({
    this.fullscreen = false,
    this.loop = LoopRange.none,
    this.visible = true,
    this.overBar = false,
  });

  final bool fullscreen;

  /// Where the A-B loop stands: no mark, A alone, or both ends.
  final LoopRange loop;

  /// Whether the control bar is drawn. In fullscreen it hides itself once the
  /// pointer rests; outside fullscreen it is always there.
  final bool visible;

  /// The pointer is over the control bar, which keeps it on screen.
  final bool overBar;

  ControlsState copyWith({
    bool? fullscreen,
    LoopRange? loop,
    bool? visible,
    bool? overBar,
  }) => ControlsState(
    fullscreen: fullscreen ?? this.fullscreen,
    loop: loop ?? this.loop,
    visible: visible ?? this.visible,
    overBar: overBar ?? this.overBar,
  );

  @override
  List<Object?> get props => [fullscreen, loop, visible, overBar];
}
