# #127 domain → ui — pass the loaded cues when asking

`ChatCubit.ask` and `AskQuestion` now take the loaded cues at ask time and
assemble the model context from them around the line on screen
(`app/lib/features/chat/domain/entities/chat_context.dart`;
`app/lib/features/chat/presentation/cubit/chat_cubit.dart`;
`app/test/features/chat/presentation/cubit/chat_cubit_test.dart`:
"the cues on screen at ask time go with the question"). The parameter is
optional with an empty default so the app compiles before this lands, but
with no cues passed the context is empty and the sidecar's legacy
position-only window is used — the stale-context fix does not take
effect.

## Needed change (exact)

In `app/lib/features/player/presentation/player_screen.dart`,
`askQuestion` (lines 520-539), add the loaded cues to the `chat.ask(...)`
call, read at the same moment the cue-time position is computed:

```dart
    chat.ask(
      mediaId: id,
      sourceId: sub.state.sourceId,
      position:
          widget.player.positionNow -
          sub.state.offset, // cue time, as on screen
      question: question,
      about: about,
      cues: sub.state.cues, // <-- add this line
    );
```

`sub` is the existing live `SubtitlesCubit` getter (line 129); no other
change. Do not move the position read earlier or later.

## Why

The context must be assembled from the cue list as it stands at the
moment the question is sent, anchored on the currently displayed cue.
Passing a list captured any earlier reintroduces the stale snapshot this
issue removes.

## Acceptance

`flutter analyze` and `flutter test` green in `app/`; no behaviour change
elsewhere in the panel (chip, selection, feed entries untouched). With
the data request (002) landed, asking about the current scene after
playback advances puts a context window anchored on the displayed cue in
the model call — covered end-to-end by the UX scenario `chat:
ask-scene-question`.
