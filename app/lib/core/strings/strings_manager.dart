/// Every line the interface says in its own words, named by key.
///
/// A key is the stable name of a line ('couldntSaveWord'); the wording lives in
/// `translations.dart`, one entry per language, so a second language is a second
/// column rather than a hunt through the widgets. A key whose value repeats
/// another key's is one line said twice — 'save' is one key, not two.
///
/// Not here, because it is data the app did not write: a failure's message from
/// the sidecar, a term, a film's title, a learner's name, a clock reading. Those
/// are shown as they arrive, and are placed into a line with a `{placeholder}`.
abstract final class AppStrings {
  // Shared words.
  static const cancel = 'cancel';
  static const close = 'close';
  static const save = 'save';
  static const saved = 'saved';
  static const copy = 'copy';
  static const undo = 'undo';
  static const delete = 'delete';
  static const note = 'note';
  static const export = 'export';
  static const tryAgain = 'try_again';
  static const off = 'off';
  static const send = 'send';
  static const settings = 'settings';

  // The player's controls.
  static const play = 'play';
  static const pause = 'pause';
  static const mute = 'mute';
  static const unmute = 'unmute';
  static const fullscreen = 'fullscreen';
  static const exitFullscreen = 'exit_fullscreen';
  static const replayLine = 'replay_line';
  static const replayLineKey = 'replay_line_key';
  static const replaySlowKey = 'replay_slow_key';
  static const nextFrame = 'next_frame';
  static const loopStart = 'loop_start';
  static const loopEnd = 'loop_end';
  static const loopClear = 'loop_clear';
  static const speed = 'speed';
  static const pauseOnUnknown = 'pause_on_unknown';
  static const stopPausingOnUnknown = 'stop_pausing_on_unknown';
  static const showSubtitles = 'show_subtitles';
  static const blurSubtitles = 'blur_subtitles';
  static const audioSubtitles = 'audio_subtitles';
  static const audio = 'audio';
  static const noAudioTracks = 'no_audio_tracks';
  static const audioMono = 'audio_mono';
  static const audioStereo = 'audio_stereo';
  static const secondLine = 'second_line';
  static const trackLabel = 'track_label';
  static const imageSubtitleTrack = 'image_subtitle_track';
  static const loadSubtitleFile = 'load_subtitle_file';
  static const makeSubtitles = 'make_subtitles';
  static const moreTerms = 'more_terms';

  // The player's timeline and its frame on screen.
  static const openVideo = 'open_video';
  static const backToLibrary = 'back_to_library';
  static const backToPlayer = 'back_to_player';
  static const videoFiles = 'video_files';
  static const allFiles = 'all_files';
  static const subtitles = 'subtitles';
  static const noFileOpen = 'no_file_open';
  static const loadingSubtitles = 'loading_subtitles';
  static const noSubtitleLines = 'no_subtitle_lines';
  static const subtitleLinesOne = 'subtitle_lines_one';
  static const subtitleLinesOther = 'subtitle_lines_other';
  static const couldntLoadSubtitles = 'couldnt_load_subtitles';
  static const speechRecognitionFailed = 'speech_recognition_failed';
  static const speechError = 'speech_error';
  static const speechDownloading = 'speech_downloading';
  static const speechAlmostDone = 'speech_almost_done';
  static const speechMinutesLeft = 'speech_minutes_left';
  static const speechRecognizing = 'speech_recognizing';
  static const playbackStuck = 'playback_stuck';
  static const subtitleOffset = 'subtitle_offset';
  static const channelsShort = 'channels_short';
  static const profileLabel = 'profile_label';
  static const resumeQuestion = 'resume_question';
  static const resume = 'resume';
  static const startOver = 'start_over';
  static const cantPlayFile = 'cant_play_file';
  static const readingFile = 'reading_file';
  static const containerLabel = 'container_label';
  static const ffprobeLabel = 'ffprobe_label';
  static const keepWatching = 'keep_watching';
  static const openAnotherFile = 'open_another_file';
  static const runDemoJob = 'run_demo_job';
  static const stillReading = 'still_reading';

  // Selecting a word, and the panel beside the picture.
  static const askAboutThis = 'ask_about_this';
  static const clearSelection = 'clear_selection';
  static const showPanel = 'show_panel';
  static const hidePanel = 'hide_panel';
  static const panelFeed = 'panel_feed';
  static const panelCards = 'panel_cards';
  static const panelChat = 'panel_chat';
  static const wordInLine = 'word_in_line';
  static const selectHint = 'select_hint';
  static const askAboutScene = 'ask_about_scene';
  static const aboutScene = 'about_scene';
  static const seenAgain = 'seen_again';
  static const couldntSaveWord = 'couldnt_save_word';

  // The card a word opens.
  static const iKnowThis = 'i_know_this';
  static const makingCard = 'making_card';
  static const askMore = 'ask_more';

  // Before a film starts.
  static const beforeYouWatch = 'before_you_watch';
  static const findingWords = 'finding_words';
  static const cardsOne = 'cards_one';
  static const cardsOther = 'cards_other';
  static const analysisStopped = 'analysis_stopped';
  static const openSettings = 'open_settings';
  static const youKnowAboutPrefix = 'you_know_about_prefix';
  static const youKnowAboutSuffix = 'you_know_about_suffix';
  static const noNewWords = 'no_new_words';
  static const allWordsAnswered = 'all_words_answered';
  static const wordsShowUpHere = 'words_show_up_here';
  static const skipQuiz = 'skip_quiz';
  static const startWatching = 'start_watching';
  static const noSubtitlesInLanguage = 'no_subtitles_in_language';
  static const modelSmall = 'model_small';
  static const modelMedium = 'model_medium';
  static const modelLarge = 'model_large';
  static const leftInQuiz = 'left_in_quiz';
  static const dontKnow = 'dont_know';
  static const knowIt = 'know_it';

  // Profiles.
  static const whoIsWatching = 'who_is_watching';
  static const addProfile = 'add_profile';
  static const newProfile = 'new_profile';
  static const nameLabel = 'name_label';
  static const imLearning = 'im_learning';
  static const explainIn = 'explain_in';
  static const pickTwoLanguages = 'pick_two_languages';
  static const myLevel = 'my_level';
  static const creating = 'creating';
  static const createProfile = 'create_profile';
  static const markKnownPrefix = 'mark_known_prefix';
  static const markKnownSuffix = 'mark_known_suffix';
  static const importKnownWords = 'import_known_words';
  static const importKnownWordsBlurb = 'import_known_words_blurb';
  static const pasteWordsHint = 'paste_words_hint';
  static const chooseWordList = 'choose_word_list';
  static const wordLists = 'word_lists';
  static const marking = 'marking';
  static const markCountKnown = 'mark_count_known';
  static const markedWordsOne = 'marked_words_one';
  static const markedWordsOther = 'marked_words_other';
  static const wordsCountOne = 'words_count_one';
  static const wordsCountOther = 'words_count_other';
  static const wordsFromFileOne = 'words_from_file_one';
  static const wordsFromFileOther = 'words_from_file_other';

  // Vocabulary.
  static const vocabulary = 'vocabulary';
  static const backToVocabulary = 'back_to_vocabulary';
  static const statusAll = 'status_all';
  static const filterAny = 'filter_any';
  static const statusLearning = 'status_learning';
  static const statusKnown = 'status_known';
  static const statusUnknown = 'status_unknown';
  static const sortNewest = 'sort_newest';
  static const sortOldest = 'sort_oldest';
  static const sortAz = 'sort_az';
  static const sortDue = 'sort_due';
  static const addedAnyTime = 'added_any_time';
  static const addedLastWeek = 'added_last_week';
  static const addedLastMonth = 'added_last_month';
  static const monthJan = 'month_jan';
  static const monthFeb = 'month_feb';
  static const monthMar = 'month_mar';
  static const monthApr = 'month_apr';
  static const monthMay = 'month_may';
  static const monthJun = 'month_jun';
  static const monthJul = 'month_jul';
  static const monthAug = 'month_aug';
  static const monthSep = 'month_sep';
  static const monthOct = 'month_oct';
  static const monthNov = 'month_nov';
  static const monthDec = 'month_dec';
  static const savedOn = 'saved_on';
  static const savedDate = 'saved_date';
  static const wordsTotalOne = 'words_total_one';
  static const wordsTotalOther = 'words_total_other';
  static const searchWordsHint = 'search_words_hint';
  static const reviewDue = 'review_due';
  static const filterLabel = 'filter_label';
  static const typeColumn = 'type_column';
  static const filmColumn = 'film_column';
  static const addedColumn = 'added_column';
  static const sortLabel = 'sort_label';
  static const exportAndImport = 'export_and_import';
  static const exportAsCsvMenu = 'export_as_csv_menu';
  static const exportAsObsidianMenu = 'export_as_obsidian_menu';
  static const importKnownWordsMenu = 'import_known_words_menu';
  static const couldntLoadVocabulary = 'couldnt_load_vocabulary';
  static const noSavedWords = 'no_saved_words';
  static const couldntChangeTerm = 'couldnt_change_term';
  static const deletedTerm = 'deleted_term';
  static const couldntDeleteTerm = 'couldnt_delete_term';
  static const couldntSaveNote = 'couldnt_save_note';
  static const unknownFilm = 'unknown_film';
  static const playClip = 'play_clip';
  static const fileMissing = 'file_missing';
  static const fileMoved = 'file_moved';
  static const textOnly = 'text_only';
  static const markKnown = 'mark_known';
  static const noteOn = 'note_on';
  static const noteHint = 'note_hint';
  static const cantPlayClip = 'cant_play_clip';
  static const playAgain = 'play_again';

  // Exporting.
  static const wordsHeading = 'words_heading';
  static const noteLine = 'note_line';
  static const exportHere = 'export_here';
  static const exportedWordsOne = 'exported_words_one';
  static const exportedWordsOther = 'exported_words_other';
  static const exportAsCsv = 'export_as_csv';
  static const exportAsObsidian = 'export_as_obsidian';
  static const csvFiles = 'csv_files';
  static const allVocabulary = 'all_vocabulary';
  static const filmChoice = 'film_choice';
  static const csvBlurb = 'csv_blurb';
  static const obsidianBlurb = 'obsidian_blurb';
  static const exporting = 'exporting';
  static const chooseWhere = 'choose_where';

  // Review.
  static const gradeAgain = 'grade_again';
  static const gradeHard = 'grade_hard';
  static const gradeGood = 'grade_good';
  static const gradeEasy = 'grade_easy';
  static const intervalUnderMinute = 'interval_under_minute';
  static const intervalMinutes = 'interval_minutes';
  static const intervalHours = 'interval_hours';
  static const intervalDayOne = 'interval_day_one';
  static const intervalDays = 'interval_days';
  static const intervalMonths = 'interval_months';
  static const couldntSaveGrade = 'couldnt_save_grade';
  static const couldntLoadReview = 'couldnt_load_review';
  static const reviewProgress = 'review_progress';
  static const showAnswer = 'show_answer';
  static const keyHint = 'key_hint';
  static const fsrsBlurb = 'fsrs_blurb';
  static const nothingDue = 'nothing_due';
  static const doneForNow = 'done_for_now';
  static const wordsComeBack = 'words_come_back';

  // Settings.
  static const presetOllama = 'preset_ollama';
  static const presetLmStudio = 'preset_lm_studio';
  static const presetOpenAi = 'preset_open_ai';
  static const presetOpenRouter = 'preset_open_router';
  static const presetCustom = 'preset_custom';
  static const languageModel = 'language_model';
  static const baseUrl = 'base_url';
  static const apiKey = 'api_key';
  static const savedInKeychain = 'saved_in_keychain';
  static const notNeededLocally = 'not_needed_locally';
  static const analysisModel = 'analysis_model';
  static const chatModel = 'chat_model';
  static const sameAsAnalysis = 'same_as_analysis';
  static const testConnection = 'test_connection';
  static const connecting = 'connecting';
  static const checkingModel = 'checking_model';
  static const connectedModelsOne = 'connected_models_one';
  static const connectedModelsOther = 'connected_models_other';
  static const modelWorks = 'model_works';
  static const toChooseModel = 'to_choose_model';
  static const chooseAModel = 'choose_a_model';
  static const privacyNotice = 'privacy_notice';

  // What a failure reads as when the sidecar never answers.
  static const requestTimedOut = 'request_timed_out';
}
