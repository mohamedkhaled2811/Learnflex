import 'dart:async';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:learnflex/core/design/color_manager.dart';
import 'package:learnflex/core/design/font_manager.dart';
import 'package:learnflex/core/design/icons_manager.dart';
import 'package:learnflex/core/design/lab/design_lab_panel.dart';
import 'package:learnflex/core/design/lab/lab_surface.dart';
import 'package:learnflex/core/design/sizing_manager.dart';
import 'package:learnflex/core/design/styles_manager.dart';
import 'package:learnflex/core/design/values_manager.dart';
import 'package:learnflex/core/routing/routes.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/core/strings/languages_manager.dart';
import 'package:learnflex/core/widgets/glass.dart';
import 'package:learnflex/features/library/domain/entities/video_folder.dart';
import 'package:learnflex/features/library/presentation/cubit/library_cubit.dart';
import 'package:learnflex/features/library/presentation/cubit/library_state.dart';
import 'package:learnflex/features/library/presentation/widgets/hero_video_preview.dart';
import 'package:learnflex/features/library/presentation/widgets/hover_preview_frame.dart';
import 'package:learnflex/features/library/presentation/widgets/library_header.dart';
import 'package:learnflex/features/library/presentation/widgets/library_hero.dart';
import 'package:learnflex/features/library/presentation/widgets/videos_section.dart';
import 'package:learnflex/features/profiles/presentation/cubit/profiles_cubit.dart';
import 'package:learnflex/features/profiles/presentation/profile_picker.dart';
import 'package:learnflex/features/review/presentation/cubit/review_cubit.dart';
import 'package:learnflex/features/review/presentation/review_screen.dart';
import 'package:learnflex/features/vocabulary/presentation/cubit/vocabulary_cubit.dart';
import 'package:learnflex/features/vocabulary/presentation/vocabulary_screen.dart';

/// The home screen: every video in the folders the learner added, where they
/// are in each, and the way to the player, the vocabulary and another folder.
/// The vocabulary and the review are tabs of this page, switched by the top
/// bar's segments; the words they change are re-read on the way back.
/// Reads [LibraryCubit] and [ProfilesCubit] from the tree.
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({
    super.key,
    this.initialVideo,
    this.createHeroPreview,
    this.createVocabularyCubit,
    this.createReviewCubit,
    this.designLabEnabled = LibraryScreen.designLabDefaultEnabled,
  });

  /// Whether the design lab was built into this app: off unless the app
  /// is run with `--dart-define=DESIGN_LAB=true`.
  static const designLabDefaultEnabled = bool.fromEnvironment('DESIGN_LAB');

  /// Whether the design lab's launcher is mounted over the library.
  ///
  /// Defaults to [designLabDefaultEnabled]; a caller may set it to show
  /// the lab, and tests set it to exercise both states.
  final bool designLabEnabled;

  /// A file given on the command line: played at once.
  final String? initialVideo;

  /// Builds a muted preview engine, for the hero's passage and for a
  /// card's hover snippet; null shows no preview anywhere.
  final HeroPreviewPlayback Function()? createHeroPreview;

  /// Builds the vocabulary tab's cubit; null leaves the tab empty.
  final VocabularyCubit Function()? createVocabularyCubit;

  /// Builds the review tab's cubit; null leaves the tab empty.
  final ReviewCubit Function()? createReviewCubit;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen>
    with WidgetsBindingObserver {
  LibraryCubit get cubit => context.read<LibraryCubit>();

  final scroll = ScrollController();

  /// Marks the videos section, to bring it into view in a folder just opened.
  final section = GlobalKey();

  /// Where the page was scrolled in each folder left by opening another, from
  /// the root down.
  final offsets = <double>[];

  /// A route sits over the library: the hero preview holds.
  bool _away = false;

  /// The hero has scrolled away: the preview holds.
  bool _scrolledPast = false;

  /// The app is not in the foreground: the preview holds.
  bool _backgrounded = false;

  /// Which page is showing: library, vocabulary or review.
  int _tab = 0;

  /// Tabs opened at least once, so their cubits and scroll survive switching.
  final _visited = {0};

  /// The film the review tab was last asked for, when one was named.
  String? _reviewFilm;

  VocabularyCubit? _vocabCubit;
  ReviewCubit? _reviewCubit;

  /// The one hover-snippet engine for every card on this screen, built
  /// lazily on the first settled hover and disposed with the screen.
  /// The hero keeps its own engine and is never paused by hovers.
  HoverPreviewController? _hoverController;

  /// Whether the hero preview may play.
  bool get _previewPlaying =>
      _tab == 0 && !_away && !_scrolledPast && !_backgrounded;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    scroll.addListener(_onScroll);
    final createHover = widget.createHeroPreview;
    if (createHover != null) {
      _hoverController = HoverPreviewController(createHover);
    }
    cubit.load();
    final video = widget.initialVideo;
    if (video != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => play(video));
    }
  }

  @override
  void dispose() {
    scroll.removeListener(_onScroll);
    WidgetsBinding.instance.removeObserver(this);
    scroll.dispose();
    _hoverController?.dispose();
    super.dispose();
  }

  /// The preview plays only while some of the hero is in view.
  void _onScroll() {
    final past = scroll.hasClients && scroll.offset > LibrarySize.heroMinHeight;
    if (past == _scrolledPast) return;
    setState(() => _scrolledPast = past);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final backgrounded = state != AppLifecycleState.resumed;
    if (backgrounded == _backgrounded) return;
    setState(() => _backgrounded = backgrounded);
  }

  /// Holds or releases the preview while a route covers the library.
  void _setAway(bool away) {
    if (mounted && away != _away) setState(() => _away = away);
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
    // The grid builds its rows lazily, so its full extent is estimated from
    // the rows laid out so far: a far jump lands short, then holds once the
    // rows around the landing have been measured. Jump again while the
    // estimate refines, a few times at most, until the offset holds.
    void restore(double target, int attemptsLeft) {
      if (!scroll.hasClients) return;
      scroll.jumpTo(target.clamp(0, scroll.position.maxScrollExtent));
      if (attemptsLeft <= 0) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !scroll.hasClients) return;
        if ((scroll.offset - target).abs() < 0.5) return;
        restore(target, attemptsLeft - 1);
      });
    }

    WidgetsBinding.instance.addPostFrameCallback((_) => restore(offset, 3));
  }

  /// The mouse's back button: back to the library tab, else up one folder.
  void onPointerDown(PointerDownEvent event) {
    if (event.buttons & kBackMouseButton == 0) return;
    if (_tab != 0) {
      _switchTab(0);
      return;
    }
    final depth = cubit.state.opened.length;
    if (depth > 0) up(depth - 1);
  }

  /// Opens [path] in the player and, back from it, shows the progress made.
  Future<void> play(String path, {bool? resume, bool prewatch = true}) async {
    final library = cubit;
    _setAway(true);
    await Navigator.of(context).pushNamed(
      Routes.player,
      arguments: (path: path, resume: resume, prewatch: prewatch),
    );
    _setAway(false);
    library.refresh();
  }

  /// Adds a folder of videos to the library. Cancelling changes nothing.
  Future<void> addFolder() async {
    final path = await getDirectoryPath(
      confirmButtonText: context.l10n.chooseFolder,
    );
    if (path != null && mounted) cubit.addFolder(path);
  }

  /// Shows tab [tab], opening the vocabulary or review tab on first visit.
  /// Coming back to the library re-reads it, and coming back to the vocabulary
  /// from a review re-reads its lists, as leaving their routes did. [film]
  /// names the review tab's film, when one was picked.
  void _switchTab(int tab, {String? film}) {
    if (tab == 2) _reviewFilm = film;
    final from = _tab;
    _visited.add(tab);
    final review = _reviewCubit;
    if (tab == 2 && review != null && review.state.film != film) {
      unawaited(review.load(film: film));
    }
    final vocab = _vocabCubit;
    if (tab == 1 && from == 2 && vocab != null) {
      unawaited(vocab.refresh());
      unawaited(vocab.loadSummary());
    }
    if (tab == 0 && from != 0) cubit.refresh();
    if (mounted && tab != _tab) setState(() => _tab = tab);
  }

  VocabularyCubit _createVocabulary() {
    final created = widget.createVocabularyCubit!()..load();
    _vocabCubit = created;
    return created;
  }

  ReviewCubit _createReview() {
    final created = widget.createReviewCubit!()..load(film: _reviewFilm);
    _reviewCubit = created;
    return created;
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
      final learner = context.watch<ProfilesCubit>().state.activeOrNull;
      final nativeRtl = learner != null && Languages.isRtl(learner.nativeLang);
      // One top bar per tab, each naming its own page: the segments switch
      // this page's tab instead of opening another page.
      Widget headerFor(int tab) => LibraryHeader(
        gutter: gutter,
        selected: tab,
        onNavigate: (i) => _switchTab(i),
        searchable: tab == 0 && library != null && library.folders.isNotEmpty,
        onRefresh: cubit.refresh,
        onProfile: switchProfile,
      );
      final empty = library == null || library.folders.isEmpty;
      final featured = library?.featured;
      final createPreview = widget.createHeroPreview;
      final resuming =
          featured != null && featured.path == library?.resume?.path;
      // The hero plays on its own engine, uninterrupted by hovers; card
      // snippets run on the separate shared hover engine.
      final preview = createPreview == null || featured == null
          ? null
          : HeroVideoPreview(
              key: ValueKey('${featured.path}@${featured.position.inSeconds}'),
              path: featured.path,
              position: featured.position,
              duration: featured.duration,
              playing: _previewPlaying,
              createPlayback: createPreview,
            );
      // Tapping the hero plays the featured video as its button does: on
      // from the saved position when resuming, through the pre-watch when
      // not.
      final playFeatured = featured == null
          ? null
          : () => play(
              featured.path,
              resume: resuming ? true : null,
              prewatch: !resuming,
            );
      final tapLabel = featured == null
          ? null
          : resuming
          ? context.l10n.resume
          : context.l10n.play;
      final libraryTab = empty
          ? HeroBackdrop(
              child: Column(
                children: [
                  headerFor(0),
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
              child: CustomScrollView(
                controller: scroll,
                slivers: [
                  // The hero and the heading lines share one box, the heading
                  // overlapping the hero's foot by the wrap's negative run
                  // spacing, so its glass panels blur the hero behind them.
                  SliverToBoxAdapter(
                    child: Wrap(
                      runSpacing: -AppScale.s24,
                      children: [
                        SizedBox(
                          width: width,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              minHeight: LibrarySize.heroMinHeight,
                            ),
                            child: HeroBackdrop(
                              video: preview,
                              onTap: playFeatured,
                              tapLabel: tapLabel,
                              child: Column(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  headerFor(0),
                                  _hero(context, state, gutter),
                                ],
                              ),
                            ),
                          ),
                        ),
                        VideosHeading(
                          key: section,
                          state: state,
                          gutter: gutter,
                          onAddFolder: addFolder,
                          onUp: up,
                        ),
                      ],
                    ),
                  ),
                  VideosSection(
                    state: state,
                    gutter: gutter,
                    onOpen: (v) => play(v.path),
                    onBrowse: browse,
                    hoverController: _hoverController,
                  ),
                ],
              ),
            );
      final vocabTab =
          !_visited.contains(1) || widget.createVocabularyCubit == null
          ? const SizedBox.shrink()
          : Backdrop(
              child: Column(
                children: [
                  headerFor(1),
                  Expanded(
                    child: BlocProvider(
                      create: (_) => _createVocabulary(),
                      child: VocabularyScreen(
                        embedded: true,
                        onOpenReview: (film) => _switchTab(2, film: film),
                      ),
                    ),
                  ),
                ],
              ),
            );
      final reviewTab =
          !_visited.contains(2) || widget.createReviewCubit == null
          ? const SizedBox.shrink()
          : Backdrop(
              child: Column(
                children: [
                  headerFor(2),
                  Expanded(
                    child: BlocProvider(
                      create: (_) => _createReview(),
                      child: ReviewScreen(
                        nativeRtl: nativeRtl,
                        embedded: true,
                        active: _tab == 2,
                      ),
                    ),
                  ),
                ],
              ),
            );
      final content = IndexedStack(
        index: _tab,
        children: [libraryTab, vocabTab, reviewTab],
      );
      return Scaffold(
        backgroundColor: ColorManager.libraryBase,
        body: Stack(
          children: [
            Positioned.fill(
              child: LabSurface(gradient: content, child: content),
            ),
            if (widget.designLabEnabled)
              const Positioned.fill(child: DesignLabOverlay()),
          ],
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
