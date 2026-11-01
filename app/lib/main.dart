import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/core/di/injection.dart';
import 'package:learnflex/core/widgets/title_bar.dart';
import 'package:learnflex/features/profiles/presentation/cubit/profiles_cubit.dart';
import 'package:learnflex/features/settings/presentation/cubit/interface_language_cubit.dart';
import 'package:learnflex/features/settings/presentation/cubit/media_folders_cubit.dart';
import 'package:learnflex/features/settings/presentation/cubit/provider_settings_cubit.dart';
import 'package:learnflex/features/settings/presentation/provider_settings_dialog.dart';
import 'package:media_kit/media_kit.dart';

import 'app.dart';

/// Brings the app up and hands it to Flutter: the media engine, the sidecar,
/// the saved interface language, and nothing else. What it draws is `app.dart`.
Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  await hideSystemTitleBar();

  await configureDependencies();
  // The saved interface language, before the first frame, so it never flashes
  // the wrong way round. A sidecar that will not answer leaves English standing.
  await sl<InterfaceLanguageCubit>().load();

  runApp(
    MultiBlocProvider(
      // Above the app, so every route and dialog shares the profiles and the
      // interface language, and can open the settings. The language cubit is
      // the locator's singleton, so the app draws what `main` already loaded.
      providers: [
        BlocProvider(create: (_) => sl<ProfilesCubit>()..load()),
        BlocProvider.value(value: sl<InterfaceLanguageCubit>()),
        RepositoryProvider.value(
          value: SettingsDialogCubits(
            provider: sl.call<ProviderSettingsCubit>,
            folders: sl.call<MediaFoldersCubit>,
          ),
        ),
      ],
      child: LearnflexApp(initialPath: args.isEmpty ? null : args.first),
    ),
  );
}
