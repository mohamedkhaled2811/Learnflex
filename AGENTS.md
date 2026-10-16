# Learnflex — guidance for agents

Learnflex turns a video into a language lesson: a Flutter desktop app in `app/`, a Python sidecar in `sidecar/`, JSON schemas in `shared/schemas/`. [docs/SPEC.md](docs/SPEC.md) says what it does; [docs/DECISIONS.md](docs/DECISIONS.md) records why each choice was made and settles anything this file leaves open.

## Layout

| Path | Holds |
| --- | --- |
| `app/lib/features/*` | Should contain all the app features |
| `app/lib/features/<name>/` | One feature, in three layers: data, domain, presentation |
| `app/lib/core/` | Reusable core components like the design managers, the strings, the sidecar client, the shared widgets, failure handeling |
| `app/lib/*.dart` | main.dart, app_lifecycle.dart and any other general file that is scoped to the whole app, and not just one feature, that is also not a reusable core component
| `sidecar/` | FastAPI: `routes/` → `services/` → `repositories/` → `database/` |
| `docs/`, `shared/schemas/` | The plan, the decisions, the shared JSON shapes |

A feature is layered:

- `domain/entities/` holds its value types, `domain/repositories/` the interfaces it declares.
- `data/` implements those interfaces over `SidecarClient`.
- `presentation/cubit/` holds a cubit and its state, one file each; `presentation/widgets/` the widgets that are not a screen; the screen sits at the `presentation/` root.
- `<name>_di.dart` registers the feature's repository and cubits. `core/di/injection.dart` is the composition root that calls every module.

`core/` is the layer features build on, so it imports no feature; `test/core/architecture_test.dart` enforces that.

`app/lib/*.dart` is the player's pre-refactor code (`player_screen.dart`, `glass.dart`, `feed.dart`, `overlay.dart`, `card_view.dart`, `prewatch.dart`, `subtitles.dart`, `speech.dart`, `settings_screen.dart`, `analysis.dart`, `markers.dart`). Change it when the task is the player. Put new code in `core/` or in a feature.

## Take every design value from a manager

The managers in `app/lib/core/design/` are the single source of truth. Each owns one kind of value:

| Manager | Owns |
| --- | --- |
| `ColorManager` | Every colour, the shadows' colours and the scrims included |
| `AppScale`, `AppOpacity` | Raw spacing steps and opacities |
| `AppSize`, `LibrarySize` | Named sizes: a control's height, a panel's width |
| `AppRadii` | Corner radii |
| `FontConstants`, `FontWeightManager`, `AppFontSize`, `AppLineHeight`, `AppLetterSpacing` | Families, weights and the type scale |
| `AppTextStyles` | Ready text styles |
| `AppIcons` | Every glyph |
| `AppGradients`, `LibraryGradients` | Gradients, their geometry included |
| `AppBorders` | Every line: `BorderSide`, `Border`, input and shape borders |
| `AppShadows` | Every `BoxShadow` and `Shadow` |
| `AppBlur` | Every blur sigma, and the `ImageFilter` / `MaskFilter` it builds |
| `AppMotion` | Durations |
| `AssetDirectory`, `AssetPath`, `AppDataPath`, `SidecarPath`, `ThumbnailPath`, `ExportPath` | Asset and runtime paths |
| `cinemaGlassTheme()` | The Material theme |

A widget reads a **named** value from the manager that owns it. When none fits, add one: a `static const` on that manager, named for what it is for — "the hovered thumbnail's outline" — not for its number. A number, colour, glyph or path written into a widget is the defect; the named constant is the fix. Never enter any hard-coded values unless necessary.

Three kinds of literal stay at the call site, because their context is the only thing that gives them meaning: an alpha derived from a semantic colour (`ColorManager.accentSoft.withValues(alpha: .5)`), a gradient's own geometry, and a behaviour number (`maxLines`, a debounce delay). Each sits beside the token it derives from.

## Copy, state, data, comments, commits

- Every user-visible string is a key in `lib/l10n/app_en.arb` and `app_ar.arb`, read as `context.l10n.key`. Both languages or neither; `test/l10n/arb_test.dart` holds the files to each other. You should not write any hard-coded text without localizing it first and then using that localized key.
- State is Bloc: a `Cubit<State>`, the state `extends Equatable` with a `copyWith` and a complete `props`. Use `unset` (`core/state/unset.dart`) for a nullable field that must tell "keep" from "clear". A cubit enters the tree through `BlocProvider` and is read with `BlocBuilder`; only the composition root and the DI modules reach for `sl`.
- A repository is an `abstract interface class` in `domain/repositories/`, implemented in `data/` over `SidecarClient`. Match the repository beside it: catch, map with `toFailure` (`core/error/failure_mapper.dart`), rethrow; the cubit catches and puts `messageFor(error)` into its state.
- A comment says what the code is and, where it helps, what goes in and what comes out. It never says how it was written, why you chose it, or which task it belongs to, or any other unnecessary implementation details not needed for the user using it.
- when asked to commit the changes, you are suppose to create multiple commits such that 1 commit = 1 logical change that is easy to review independently, and make sure to use good and detailed titles and messages that describe exactly what the commit does. Reverting that commit should leave the project in a working state before the change was made.

## Verify

The guards under `test/core/design/` — the design tokens, the icons, the borders, the shadows, the blurs, the asset paths — plus `test/core/architecture_test.dart` and `test/l10n/arb_test.dart` fail the build on a hand-written colour, font weight, font size, size/radius/inset, icon, border, shadow, blur or asset path, on a feature import from `core/`, and on an ARB file that drifted. They do not cover everything: an inline `TextStyle`, a quoted string, `EdgeInsets.all(16)`, a size taken from the wrong manager all pass them. Those are yours to notice — before the guards name a value, the manager should.

Finish when, from `app/`, `flutter analyze` and `flutter test` are both green, and — when the sidecar changed — `uv run pytest` is green in `sidecar/`.
