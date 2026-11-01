import 'package:file_selector/file_selector.dart';
import 'package:flutter/gestures.dart';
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
import 'package:learnflex/features/library/domain/entities/video_folder.dart';
import 'package:learnflex/features/library/presentation/cubit/library_cubit.dart';
import 'package:learnflex/features/library/presentation/cubit/library_state.dart';
import 'package:learnflex/features/library/presentation/widgets/library_header.dart';
import 'package:learnflex/features/library/presentation/widgets/library_hero.dart';
import 'package:learnflex/features/library/presentation/widgets/videos_section.dart';
import 'package:learnflex/features/profiles/presentation/cubit/profiles_cubit.dart';
import 'package:learnflex/features/profiles/presentation/profile_picker.dart';

/// The home screen: every video in the folders the learner added, where they
/// are in each, and the way to the player, the vocabulary and another folder.
/// Reads [LibraryCubit] and [ProfilesCubit] from the tree.
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key, this.initialVideo});

  /// A file given on the command line: played at once.
  final String? initialVideo;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  LibraryCubit get cubit => context.read<LibraryCubit>();

  final scroll = ScrollController();

  /// Marks the videos section, to bring it into view in a folder just opened.
  final section = GlobalKey();

  /// Where the page was scrolled in each folder left by opening another, from
  /// the root down.
  final offsets = <double>[];

  @override
  void initState() {
    super.initState();
    cubit.load();
    final video = widget.initialVideo;
    if (video != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => play(video));
    }
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  /// Browses [folder], with its grid in view.
  void browse(VideoFolder folder) {
    offsets.add(scroll.hasClients ? scroll.offset : 0);
    cubit.open(folder);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final at = section.currentContext;
      if (at == null || !at.mounted) return;
      Scrollable.ensureVisible(
        at,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      );
    });
  }

  /// Goes back up to the folder [depth] levels below the root, scrolled to
  /// where it was left.
  void up(int depth) {
    final offset = depth < offsets.length ? offsets[depth] : null;
    if (depth < offsets.length) offsets.length = depth;
    cubit.closeTo(depth);
    if (offset == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!scroll.hasClients) return;
      scroll.jumpTo(offset.clamp(0, scroll.position.maxScrollExtent));
    });
  }

  /// The mouse's back button goes up one folder.
  void onPointerDown(PointerDownEvent event) {
    final depth = cubit.state.opened.length;
    if (event.buttons & kBackMouseButton != 0 && depth > 0) up(depth - 1);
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

  /// Adds a folder of videos to the library. Cancelling changes nothing.
  Future<void> addFolder() async {
    final path = await getDirectoryPath(
      confirmButtonText: context.l10n.chooseFolder,
    );
    if (path != null && mounted) cubit.addFolder(path);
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

  /// Another learner sees their own progress in the same library.
  Future<void> switchProfile() async {
    final library = cubit;
    final before = context.read<ProfilesCubit>().state.activeId;
    final picked = await showProfilePicker(context);
    if (picked != null && picked.id != before) library.refresh();
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocConsumer<LibraryCubit, LibraryState>(
    listenWhen: (a, b) => b.error != null && a.error != b.error,
    listener: (context, state) => ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.couldntReadLibrary(state.error!))),
    ),
    builder: (context, state) {
      final width = MediaQuery.sizeOf(context).width;
      final gutter = (width * .04).clamp(
        LibrarySize.gutterMin,
        LibrarySize.gutterMax,
      );
      final library = state.library;
      final header = LibraryHeader(
        gutter: gutter,
        searchable: library != null && library.folders.isNotEmpty,
        onVocabulary: vocabulary,
        onReview: review,
        onRefresh: cubit.refresh,
        onProfile: switchProfile,
      );
      final empty = library == null || library.folders.isEmpty;
      return Scaffold(
        backgroundColor: ColorManager.libraryBase,
        body: empty
            ? HeroBackdrop(
                child: Column(
                  children: [
                    header,
                    Expanded(
                      child: Center(
                        child: state.loading
                            ? const CircularProgressIndicator()
                            : _ChooseFolder(onChoose: addFolder),
                      ),
                    ),
                  ],
                ),
              )
            : Listener(
                onPointerDown: onPointerDown,
                child: SingleChildScrollView(
                  controller: scroll,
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
                          key: section,
                          state: state,
                          gutter: gutter,
                          onAddFolder: addFolder,
                          onOpen: (v) => play(v.path),
                          onBrowse: browse,
                          onUp: up,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
      );
    },
  );

  Widget _hero(BuildContext context, LibraryState state, double gutter) {
    final library = state.library!;
    final learner = context.watch<ProfilesCubit>().state.activeOrNull;
    return LibraryHero(
      library: library,
      gutter: gutter,
      nativeRtl: learner != null && Languages.isRtl(learner.nativeLang),
      onPlay: (v, {resume, prewatch = true}) =>
          play(v.path, resume: resume, prewatch: prewatch),
    );
  }
}

/// The first launch, before any folder was added.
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
            label: l10n.addFolder,
            icon: AppIcons.folderOpen,
            primary: true,
            onPressed: onChoose,
          ),
        ],
      ),
    );
  }
}
