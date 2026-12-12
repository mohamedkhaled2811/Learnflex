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

- `domain/entities/` holds its value types, `domain/repositories/` the interfaces it declares, `domain/usecases/` the usecases.
- `data/` implements those interfaces over `SidecarClient`, this also includes DTO classes.
- `presentation/cubit/` holds a cubit and its state, one file each; `presentation/widgets/` the widgets that are not a screen; the screen sits at the `presentation/` root.
- `<name>_di.dart` registers the feature's repository and cubits. `core/di/injection.dart` is the composition root that calls every module.

`core/` is the layer features build on, so it imports no feature; `test/core/architecture_test.dart` enforces that.

`app/lib/*.dart` is the player's pre-refactor code (`player_screen.dart`, `glass.dart`, `prewatch.dart`, `speech.dart`, `settings_screen.dart`, `analysis.dart`, `markers.dart`). Change it when the task is the player. Put new code in `core/` or in a feature.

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
| `AppKeys` (`core/input/`) | Every key a screen binds |
| `AppGradients`, `LibraryGradients` | Gradients, their geometry included |
| `AppBorders` | Every line: `BorderSide`, `Border`, input and shape borders |
| `AppShadows` | Every `BoxShadow` and `Shadow` |
| `AppBlur` | Every blur sigma, and the `ImageFilter` / `MaskFilter` it builds |
| `AppMotion` | Transition durations; a behaviour's own wait — a debounce, a timeout — stays with that behaviour |
| `AssetDirectory`, `AssetPath`, `AppDataPath`, `SidecarPath`, `ExportPath` (`core/paths/`) | Asset and runtime paths |
| `cinemaGlassTheme()` | The Material theme |

A widget reads a **named** value from the manager that owns it: a number, colour, glyph, path, duration or geometry written into a screen is the defect, and the named constant is the fix. Never enter a hard-coded value when a name can be had.

Where a name lives follows one question: **who else needs the value, and does it change with the design system?**

| Reached from | Home |
| --- | --- |
| Shared across the app, part of the design vocabulary | The core manager above |
| Shared inside one feature | A group in the same manager file (`LibrarySize`, `LibraryGradients`) |
| Meaningful only inside one widget, painter or algorithm | A named constant beside it (`static const _dashPeriod = 9`) |

Every rung ends in a name; only the scope changes. A value one widget reads — `maxLines`, a debounce delay, a painter's dash pattern — stays with that widget, where its context explains it. A value two screens must agree on, or that should move when the palette or the type scale moves, goes to the manager. Pushing a one-widget value up to `core/design/` buys nothing and costs a global surface plus the context that justified the number.

A derived colour is a colour like any other: when it names part of the palette — a tag's fill, the picked folder's fill — it lives in `ColorManager`, holding the finished colour and not the alpha. Arithmetic that appears once, beside the base token it derives from, stays at that site; it already reads in terms of that token.

## Copy, state, data, comments, commits

- Every user-visible string is a key in `lib/l10n/app_en.arb` and `app_ar.arb`, read as `context.l10n.key`. Both languages or neither; `test/l10n/arb_test.dart` holds the files to each other. You should not write any hard-coded text without localizing it first and then using that localized key.
- Never write any magic numbers, always use variables or constants with clear names, either from a manager, or by defining it in the same file if that value is only used there.
- State is Bloc: a `Cubit<State>`, the state `extends Equatable` with a `copyWith` and a complete `props`. Use `unset` (`core/state/unset.dart`) for a nullable field that must tell "keep" from "clear". A cubit enters the tree through `BlocProvider` and is read with `BlocBuilder`; only the composition root and the DI modules reach for `sl`.
- A repository is an `abstract interface class` in `domain/repositories/`, implemented in `data/` over `SidecarClient`. Every method answers `Future<Result<T>>` (`core/error/result.dart`), and the `data/` class wraps its body in `attempt`: the throw stops at that seam, mapped by `toFailure` (`core/error/failure_mapper.dart`), and an error with no classification comes back as an `UnexpectedFailure`. Nothing above `data/` throws for a call that failed — the cubit reads the `Result` (`fold`, or a match on `Left`/`Right`) and puts `failure.message` into its state. A method with nothing to answer returns `Result<Unit>`. `core/error/result.dart` is the only file that imports fpdart, and it re-exports the five names a caller needs, so nothing else under `lib/` meets fpdart's own `State`.
- A comment says what the code is and, where it helps, what goes in and what comes out. It never says how it was written, why you chose it, or which task it belongs to, or any other unnecessary implementation details not needed for the user using it.
- When you start working on anything in a new session, ask the user first if he wants you to commit as you are working or try to split the work into commits at the very end. You are suppose to create multiple commits such that 1 commit = 1 logical change that is easy to review independently, and make sure to use good and detailed titles and messages that describe exactly what the commit does. Reverting that commit should leave the project in a working state before the change was made. Create the commits but Don't push without the user consent.

## Verify

The guards under `test/core/design/` — the design tokens, the icons, the borders, the shadows, the blurs — and `test/core/input/` and `test/core/paths/` — the keys and the paths — plus `test/core/architecture_test.dart` and `test/l10n/arb_test.dart` fail the build on a hand-written colour, font weight, font size, size/radius/inset, icon, border, shadow, blur or asset path, on a feature import from `core/`, and on an ARB file that drifted. They do not cover everything: an inline `TextStyle`, a quoted string, `EdgeInsets.all(16)`, a size taken from the wrong manager all pass them. Those are yours to notice — before the guards name a value, the manager should.

Finish when, from `app/`, `flutter analyze` and `flutter test` are both green, and — when the sidecar changed — `uv run pytest` is green in `sidecar/`.

<!-- factory:begin (managed by ai-software-factory init_adapter; edit factory.yaml instead) -->
## AI software factory

This repo is wired to the AI software factory (standalone repo
`D:\Projects\ai-software-factory`). Layer agents (`factory-domain`,
`factory-data`, `factory-ui`) edit only their `factory.yaml` globs;
cross-layer needs go through `.factory/requests/*.md`. Work enters via the
GitHub queue label in `factory.yaml` — untagged issues are human issues.
Phase state lives in `.factory/`; verify commands and the UX scenario map
live in `factory.yaml`. Never merge factory PRs without human review.
<!-- factory:end -->
