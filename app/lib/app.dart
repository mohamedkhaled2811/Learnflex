import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/app_lifecycle.dart';
import 'package:learnflex/core/design/lab/design_lab.dart';
import 'package:learnflex/core/design/lab/design_lab_panel.dart';
import 'package:learnflex/core/design/sizing_manager.dart';
import 'package:learnflex/core/design/theme_manager.dart';
import 'package:learnflex/core/di/injection.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/core/widgets/focus_indicator.dart';
import 'package:learnflex/core/widgets/glass.dart';
import 'package:learnflex/core/widgets/title_bar.dart';
import 'package:learnflex/features/library/presentation/cubit/library_cubit.dart';
import 'package:learnflex/features/library/presentation/library_screen.dart';
import 'package:learnflex/features/library/presentation/widgets/hero_video_preview.dart';
import 'package:learnflex/features/profiles/presentation/cubit/profiles_cubit.dart';
import 'package:learnflex/features/profiles/presentation/cubit/profiles_state.dart';
import 'package:learnflex/features/profiles/presentation/profile_picker.dart';
import 'package:learnflex/features/settings/presentation/cubit/interface_language_cubit.dart';
import 'package:learnflex/features/settings/presentation/cubit/interface_language_state.dart';
import 'package:learnflex/l10n/app_localizations.dart';

import 'routes_manager.dart';

/// The app: which of the three front doors is showing, and the language and the
/// window's own title bar the whole tree is drawn in.
class LearnflexApp extends StatefulWidget {
  const LearnflexApp({super.key, this.initialPath});

  /// A video given on the command line, played at once.
  final String? initialPath;

  @override
  State<LearnflexApp> createState() => _LearnflexAppState();
}

class _LearnflexAppState extends State<LearnflexApp> {
  /// Whether the launch picker has been answered. The picker is skipped when
  /// there is only one profile.
  bool picked = false;

  @override
  void dispose() {
    unawaited(
      appShutdown().catchError((Object error) {
        debugPrint('App shutdown failed: $error');
      }),
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<DesignLabState>(
    valueListenable: DesignLab.state,
    builder: (context, lab, _) => BlocBuilder<ProfilesCubit, ProfilesState>(
      builder: (context, state) {
        final Widget home;
        if (state.loading) {
          home = const _Splash();
        } else if (!picked && state.all.length > 1) {
          home = Scaffold(
            body: Backdrop(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(AppSize.inset),
                  child: ProfilePicker(
                    onPicked: (_) => setState(() => picked = true),
                  ),
                ),
              ),
            ),
          );
        } else {
          home = BlocProvider(
            create: (_) => sl<LibraryCubit>(),
            child: LibraryScreen(
              initialVideo: widget.initialPath,
              createHeroPreview: () => sl<HeroPreviewPlayback>(),
            ),
          );
        }
        // One choice redraws every line: the cubit picks the locale, and this
        // rebuild turns it into new text and a new direction.
        return BlocBuilder<InterfaceLanguageCubit, InterfaceLanguageState>(
          builder: (context, language) => MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: cinemaGlassTheme(),
            locale: Locale(language.language),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: home,
            builder: (context, child) {
              // The lab rides above every page, so its choices can be judged
              // on the player, vocabulary and review screens too.
              final content = Stack(
                children: [
                  child!,
                  const Positioned.fill(child: DesignLabOverlay()),
                ],
              );
              final app = hasCustomTitleBar
                  ? Column(
                      children: [
                        const TitleBar(),
                        Expanded(child: content),
                      ],
                    )
                  : content;
              return FocusIndicator.enabled ? FocusIndicator(child: app) : app;
            },
            onGenerateRoute: RouteGenerator.onGenerateRoute,
          ),
        );
      },
    ),
  );
}

/// Shown while the profiles are still loading.
class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) => const Scaffold(
    body: Backdrop(child: Center(child: CircularProgressIndicator())),
  );
}
