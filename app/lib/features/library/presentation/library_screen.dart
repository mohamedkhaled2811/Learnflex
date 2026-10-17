import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/icons_manager.dart';
import 'package:learnflex/core/design/sizing_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/routing/routes.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/core/strings/languages_manager.dart';
import 'package:learnflex/features/library/domain/entities/library_video.dart';
import 'package:learnflex/features/library/presentation/cubit/library_cubit.dart';
import 'package:learnflex/features/library/presentation/cubit/library_state.dart';
import 'package:learnflex/features/library/presentation/widgets/library_header.dart';
import 'package:learnflex/features/library/presentation/widgets/library_hero.dart';
import 'package:learnflex/features/library/presentation/widgets/videos_section.dart';
import 'package:learnflex/features/profiles/presentation/cubit/profiles_cubit.dart';
import 'package:learnflex/features/profiles/presentation/profile_picker.dart';

/// The home screen: the videos in the folder shown last, where the learner is
/// in each, and the way to the player, the vocabulary and other folders.
/// Reads [LibraryCubit] and [ProfilesCubit] from the tree.
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key, this.initialVideo});

  /// A file given on the command line: played at once, its folder behind it.
  final String? initialVideo;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  LibraryCubit get cubit => context.read<LibraryCubit>();

  @override
  void initState() {
    super.initState();
    final video = widget.initialVideo;
    if (video == null) {
      cubit.load();
      return;
    }
    cubit
      ..open(File(video).parent.path)
      ..loadProvider();
    WidgetsBinding.instance.addPostFrameCallback((_) => play(video));
  }

  /// Opens [path] in the player and, back from it, shows the progress made.
  Future<void> play(String path, {bool? resume, bool prewatch = true}) async {
    final library = cubit;
    await Navigator.of(context).pushNamed(
      Routes.player,
      arguments: (path: path, resume: resume, prewatch: prewatch),
    );
    library.refresh();
  }

  Future<void> chooseFolder() async {
    final path = await getDirectoryPath(
      initialDirectory: cubit.state.folder?.path,
      confirmButtonText: context.l10n.chooseFolder,
    );
    if (path != null) cubit.open(path);
  }

  Future<void> vocabulary() async {
    final library = cubit;
    await Navigator.of(context).pushNamed(Routes.vocabulary);
    library.refresh(); // words saved or marked known there
  }

  Future<void> review() async {
    final learner = context.read<ProfilesCubit>().state.activeOrNull;
    await Navigator.of(context).pushNamed(
      Routes.review,
      arguments: (
        film: null,
        nativeRtl: learner != null && Languages.isRtl(learner.nativeLang),
      ),
    );
  }

  /// Another learner sees their own progress in the same folder.
  Future<void> switchProfile() async {
    final library = cubit;
    final before = context.read<ProfilesCubit>().state.activeId;
    final picked = await showProfilePicker(context);
    if (picked != null && picked.id != before) library.refresh();
  }

  @override
  Widget build(BuildContext context) =>
      BlocConsumer<LibraryCubit, LibraryState>(
        listenWhen: (a, b) => b.error != null && a.error != b.error,
        listener: (context, state) => ScaffoldMessenger.of(context)
            .showSnackBar(
              SnackBar(
                content: Text(context.l10n.couldntOpenFolder(state.error!)),
              ),
            ),
        builder: (context, state) {
          final width = MediaQuery.sizeOf(context).width;
          final gutter = (width * .04).clamp(
            LibrarySize.gutterMin,
            LibrarySize.gutterMax,
          );
          final header = LibraryHeader(
            gutter: gutter,
            searchable: state.folder != null,
            onVocabulary: vocabulary,
            onReview: review,
            onOpenFolder: chooseFolder,
            onProfile: switchProfile,
          );
          final folder = state.folder;
          return Scaffold(
            backgroundColor: ColorManager.libraryBase,
            body: folder == null
                ? HeroBackdrop(
                    child: Column(
                      children: [
                        header,
                        Expanded(
                          child: Center(
                            child: state.loading
                                ? const CircularProgressIndicator()
                                : _ChooseFolder(onChoose: chooseFolder),
                          ),
                        ),
                      ],
                    ),
                  )
                : SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ConstrainedBox(
                          constraints: const BoxConstraints(
                            minHeight: LibrarySize.heroMinHeight,
                          ),
                          child: HeroBackdrop(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [header, _hero(context, state, gutter)],
                            ),
                          ),
                        ),
                        Transform.translate(
                          offset: const Offset(0, -AppScale.s24),
                          child: VideosSection(
                            state: state,
                            gutter: gutter,
                            onFolder: cubit.open,
                            onOpen: (v) => play(v.path),
                          ),
                        ),
                      ],
                    ),
                  ),
          );
        },
      );

  Widget _hero(BuildContext context, LibraryState state, double gutter) {
    final folder = state.folder!;
    final learner = context.watch<ProfilesCubit>().state.activeOrNull;
    // Where the learner stopped, else the first video not watched yet.
    final video =
        folder.resumeVideo ??
        folder.videos
            .where((v) => v.status != VideoStatus.watched)
            .firstOrNull ??
        folder.videos.firstOrNull;
    return LibraryHero(
      folder: folder,
      gutter: gutter,
      video: video,
      level: learner?.level,
      nativeRtl: learner != null && Languages.isRtl(learner.nativeLang),
      onLibrary: chooseFolder,
      onFolder: cubit.open,
      onPlay: (v, {resume, prewatch = true}) =>
          play(v.path, resume: resume, prewatch: prewatch),
    );
  }
}

/// The first launch, before any folder was chosen.
class _ChooseFolder extends StatelessWidget {
  const _ChooseFolder({required this.onChoose});

  final VoidCallback onChoose;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.all(AppScale.s24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            l10n.chooseFolderTitle,
            textAlign: TextAlign.center,
            style: AppTextStyles.bold(
              size: AppFontSize.s44,
              color: ColorManager.white,
            ).copyWith(height: AppLineHeight.display),
          ),
          const SizedBox(height: AppScale.s12),
          Text(
            l10n.chooseFolderBody,
            textAlign: TextAlign.center,
            style: AppTextStyles.mutedAt(AppFontSize.s17),
          ),
          const SizedBox(height: AppScale.s28),
          BigButton(
            label: l10n.chooseFolder,
            icon: AppIcons.folderOpen,
            primary: true,
            onPressed: onChoose,
          ),
        ],
      ),
    );
  }
}
