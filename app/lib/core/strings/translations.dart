import 'strings_manager.dart';

export 'strings_manager.dart';

/// The interface's text: a language, then a key, then the line.
///
/// English is what every key is written in and the fallback for any language
/// that has not been given a line yet. A learner's own languages — the one they
/// are learning and the one they are told in — are `Languages`, a separate
/// thing from the language the interface itself is drawn in.
const Map<String, Map<String, String>> interfaceText = {
  'en': {
    // Shared words.
    AppStrings.cancel: 'Cancel',
    AppStrings.close: 'Close',
    AppStrings.save: 'Save',
    AppStrings.saved: 'Saved',
    AppStrings.copy: 'Copy',
    AppStrings.undo: 'Undo',
    AppStrings.delete: 'Delete',
    AppStrings.note: 'Note',
    AppStrings.export: 'Export',
    AppStrings.tryAgain: 'Try again',
    AppStrings.off: 'Off',
    AppStrings.send: 'Send',
    AppStrings.settings: 'Settings',

    // The player's controls.
    AppStrings.play: 'Play',
    AppStrings.pause: 'Pause',
    AppStrings.mute: 'Mute',
    AppStrings.unmute: 'Unmute',
    AppStrings.fullscreen: 'Fullscreen',
    AppStrings.exitFullscreen: 'Exit fullscreen',
    AppStrings.replayLine: 'Replay line',
    AppStrings.replayLineKey: 'Replay line (R)',
    AppStrings.replaySlowKey: 'Replay line at 0.75× (S)',
    AppStrings.nextFrame: 'Next frame',
    AppStrings.loopStart: 'Set loop start',
    AppStrings.loopEnd: 'Set loop end',
    AppStrings.loopClear: 'Clear loop',
    AppStrings.speed: 'Speed',
    AppStrings.pauseOnUnknown: 'Pause on unknown words',
    AppStrings.stopPausingOnUnknown: 'Stop pausing on unknown words',
    AppStrings.showSubtitles: 'Show subtitles (B)',
    AppStrings.blurSubtitles: 'Blur subtitles (B)',
    AppStrings.audioSubtitles: 'Audio and subtitles',
    AppStrings.audio: 'Audio',
    AppStrings.noAudioTracks: 'No audio tracks',
    AppStrings.audioMono: 'mono',
    AppStrings.audioStereo: 'stereo',
    AppStrings.secondLine: 'Second line (L)',
    AppStrings.trackLabel: 'Track {id}',
    AppStrings.imageSubtitleTrack: "{label} · image-based, can't be read",
    AppStrings.loadSubtitleFile: 'Load subtitle file…',
    AppStrings.makeSubtitles: 'Make subtitles from the audio',
    AppStrings.moreTerms: '+{n} more',

    // The player's frame: what is open, and what went wrong with it.
    AppStrings.openVideo: 'Open video',
    AppStrings.backToLibrary: 'Back to library',
    AppStrings.backToPlayer: 'Back to the player',
    AppStrings.videoFiles: 'Video files',
    AppStrings.allFiles: 'All files',
    AppStrings.subtitles: 'Subtitles',
    AppStrings.noFileOpen: 'No file open',
    AppStrings.loadingSubtitles: 'Loading subtitles…',
    AppStrings.noSubtitleLines: 'No subtitle lines in this source',
    AppStrings.subtitleLinesOne: '1 subtitle line',
    AppStrings.subtitleLinesOther: '{n} subtitle lines',
    AppStrings.couldntLoadSubtitles: "Couldn't load subtitles: {error}",
    AppStrings.speechRecognitionFailed: 'Speech recognition failed',
    AppStrings.speechError: 'Speech recognition: {error}',
    AppStrings.speechDownloading:
        'Downloading the speech model (first time only)…',
    AppStrings.speechAlmostDone: ' · less than a minute left',
    AppStrings.speechMinutesLeft: ' · about {minutes} min left',
    AppStrings.speechRecognizing: 'Recognizing speech… {percent}%{remaining}',
    AppStrings.playbackStuck:
        'Playback is stuck at {time}. The file may be damaged or incomplete.',
    AppStrings.subtitleOffset: 'Subtitle offset {offset} ms',
    AppStrings.channelsShort: '{n} ch',
    AppStrings.profileLabel: 'Profile: {name}',
    AppStrings.resumeQuestion: 'Resume from {time}?',
    AppStrings.resume: 'Resume',
    AppStrings.startOver: 'Start over',
    AppStrings.cantPlayFile: "Can't play this file",
    AppStrings.readingFile: 'Reading the file…',
    AppStrings.containerLabel: 'Container: {container}',
    AppStrings.ffprobeLabel: 'ffprobe: {error}',
    AppStrings.keepWatching: 'Keep watching',
    AppStrings.openAnotherFile: 'Open another file',
    AppStrings.runDemoJob: 'Run demo job',
    AppStrings.stillReading:
        'The file is still being read; try again in a moment.',

    // Picking a word, and the panel beside the picture.
    AppStrings.askAboutThis: 'Ask about this',
    AppStrings.clearSelection: 'Clear selection',
    AppStrings.showPanel: 'Show panel (T)',
    AppStrings.hidePanel: 'Hide panel (T)',
    AppStrings.panelFeed: 'Feed',
    AppStrings.panelCards: 'Cards',
    AppStrings.panelChat: 'Chat',
    AppStrings.wordInLine: '{words} — in “{line}”',
    AppStrings.selectHint:
        'Click a word in the subtitles for its card, or ask anything below. '
        'Shift+click picks several words.',
    AppStrings.askAboutScene: 'Ask anything about this scene',
    AppStrings.aboutScene: 'About: {about}',
    AppStrings.seenAgain: 'Seen again · {term} · {time}',
    AppStrings.couldntSaveWord: "Couldn't save “{word}”: {message}",

    // The card a word opens.
    AppStrings.iKnowThis: 'I know this',
    AppStrings.makingCard: 'Making a card for “{word}”…',
    AppStrings.askMore: 'Ask more',

    // Before a film starts.
    AppStrings.beforeYouWatch: 'Before you watch',
    AppStrings.findingWords:
        'Finding words you may not know… {percent}% · {cards}',
    AppStrings.cardsOne: '1 card',
    AppStrings.cardsOther: '{n} cards',
    AppStrings.analysisStopped: 'The analysis stopped.',
    AppStrings.openSettings: 'Open Settings',
    AppStrings.youKnowAboutPrefix: 'You know about ',
    AppStrings.youKnowAboutSuffix: ' of the words in this film.',
    AppStrings.noNewWords: 'No new words found.',
    AppStrings.allWordsAnswered: 'All words answered.',
    AppStrings.wordsShowUpHere: 'Words will show up here as they are found.',
    AppStrings.skipQuiz: 'Skip quiz',
    AppStrings.startWatching: 'Start watching',
    AppStrings.noSubtitlesInLanguage:
        'This file has no subtitles in the language you are learning. '
        'Speech recognition can make them from the audio, on this computer.',
    AppStrings.modelSmall: 'Small · fastest',
    AppStrings.modelMedium: 'Medium',
    AppStrings.modelLarge: 'Large · best, slowest',
    AppStrings.leftInQuiz: '{left} left',
    AppStrings.dontKnow: "← I don't know  (D)",
    AppStrings.knowIt: 'I know it  (K) →',

    // Profiles.
    AppStrings.whoIsWatching: "Who's watching?",
    AppStrings.addProfile: 'Add profile',
    AppStrings.newProfile: 'New profile',
    AppStrings.nameLabel: 'Name',
    AppStrings.imLearning: "I'm learning",
    AppStrings.explainIn: 'Explain in',
    AppStrings.pickTwoLanguages: 'Pick two different languages.',
    AppStrings.myLevel: 'My level',
    AppStrings.creating: 'Creating…',
    AppStrings.createProfile: 'Create profile',
    AppStrings.markKnownPrefix: 'Mark the ',
    AppStrings.markKnownSuffix:
        " most common {lang} words as known, so easy words don't show up as "
        'cards. You can also import a word list later from Vocabulary.',
    AppStrings.importKnownWords: 'Import known words',
    AppStrings.importKnownWordsBlurb:
        "Words you already know won't become cards. Words you are learning "
        'keep that status.',
    AppStrings.pasteWordsHint:
        'Paste words, one per line or separated by commas',
    AppStrings.chooseWordList: 'Choose a CSV or text file…',
    AppStrings.wordLists: 'Word lists',
    AppStrings.marking: 'Marking…',
    AppStrings.markCountKnown: 'Mark {n} as known',
    AppStrings.markedWordsOne: 'Marked 1 new word as known',
    AppStrings.markedWordsOther: 'Marked {n} new words as known',
    AppStrings.wordsCountOne: '1 word',
    AppStrings.wordsCountOther: '{n} words',
    AppStrings.wordsFromFileOne: '1 word from {file}',
    AppStrings.wordsFromFileOther: '{n} words from {file}',

    // Vocabulary.
    AppStrings.vocabulary: 'Vocabulary',
    AppStrings.backToVocabulary: 'Back to vocabulary',
    AppStrings.statusAll: 'All',
    AppStrings.filterAny: 'any',
    AppStrings.statusLearning: 'Learning',
    AppStrings.statusKnown: 'Known',
    AppStrings.statusUnknown: 'Unknown',
    AppStrings.sortNewest: 'newest',
    AppStrings.sortOldest: 'oldest',
    AppStrings.sortAz: 'A–Z',
    AppStrings.sortDue: 'due for review',
    AppStrings.addedAnyTime: 'any time',
    AppStrings.addedLastWeek: 'last 7 days',
    AppStrings.addedLastMonth: 'last 30 days',
    AppStrings.monthJan: 'Jan',
    AppStrings.monthFeb: 'Feb',
    AppStrings.monthMar: 'Mar',
    AppStrings.monthApr: 'Apr',
    AppStrings.monthMay: 'May',
    AppStrings.monthJun: 'Jun',
    AppStrings.monthJul: 'Jul',
    AppStrings.monthAug: 'Aug',
    AppStrings.monthSep: 'Sep',
    AppStrings.monthOct: 'Oct',
    AppStrings.monthNov: 'Nov',
    AppStrings.monthDec: 'Dec',
    AppStrings.savedOn: 'saved {date}',
    AppStrings.savedDate: '{day} {month}',
    AppStrings.wordsTotalOne: ' · 1 word',
    AppStrings.wordsTotalOther: ' · {n} words',
    AppStrings.searchWordsHint: 'Search words, translations, notes…',
    AppStrings.reviewDue: 'Review {n} due',
    AppStrings.filterLabel: '{label}: {value}',
    AppStrings.typeColumn: 'Type',
    AppStrings.filmColumn: 'Film',
    AppStrings.addedColumn: 'Added',
    AppStrings.sortLabel: 'Sort',
    AppStrings.exportAndImport: 'Export and import',
    AppStrings.exportAsCsvMenu: 'Export as CSV…',
    AppStrings.exportAsObsidianMenu: 'Export as Obsidian collection…',
    AppStrings.importKnownWordsMenu: 'Import known words…',
    AppStrings.couldntLoadVocabulary: "Couldn't load the vocabulary: {error}",
    AppStrings.noSavedWords:
        'No saved words here yet. Press Save on any card while watching.',
    AppStrings.couldntChangeTerm: "Couldn't change “{term}”: {message}",
    AppStrings.deletedTerm: 'Deleted “{term}”',
    AppStrings.couldntDeleteTerm: "Couldn't delete “{term}”: {message}",
    AppStrings.couldntSaveNote: "Couldn't save the note: {message}",
    AppStrings.unknownFilm: 'Unknown film',
    AppStrings.playClip: 'Play clip',
    AppStrings.fileMissing: 'File missing',
    AppStrings.fileMoved: 'The file has moved or been deleted',
    AppStrings.textOnly: 'Shows text only',
    AppStrings.markKnown: 'Mark known',
    AppStrings.noteOn: 'Note on “{term}”',
    AppStrings.noteHint: 'Anything that helps you remember it',
    AppStrings.cantPlayClip: "Can't play this clip",
    AppStrings.playAgain: 'Play again',

    // Exporting.
    AppStrings.wordsHeading: 'Words',
    AppStrings.noteLine: 'Note: {notes}',
    AppStrings.exportHere: 'Export here',
    AppStrings.exportedWordsOne: 'Exported 1 word to {path}',
    AppStrings.exportedWordsOther: 'Exported {n} words to {path}',
    AppStrings.exportAsCsv: 'Export as CSV',
    AppStrings.exportAsObsidian: 'Export as Obsidian collection',
    AppStrings.csvFiles: 'CSV',
    AppStrings.allVocabulary: 'All vocabulary',
    AppStrings.filmChoice: '{title} ({count})',
    AppStrings.csvBlurb:
        'One spreadsheet file. Opens in Excel, Numbers or Google Sheets.',
    AppStrings.obsidianBlurb:
        'A note per word plus an index note, in a “Learnflex” folder inside the '
        'folder you pick. Notes with the same name there are replaced.',
    AppStrings.exporting: 'Exporting…',
    AppStrings.chooseWhere: 'Choose where…',

    // Review.
    AppStrings.gradeAgain: 'Again',
    AppStrings.gradeHard: 'Hard',
    AppStrings.gradeGood: 'Good',
    AppStrings.gradeEasy: 'Easy',
    AppStrings.intervalUnderMinute: '<1 min',
    AppStrings.intervalMinutes: '{n} min',
    AppStrings.intervalHours: '{n} h',
    AppStrings.intervalDayOne: '1 day',
    AppStrings.intervalDays: '{n} days',
    AppStrings.intervalMonths: '{n} mo',
    AppStrings.couldntSaveGrade: "Couldn't save the grade: {message}",
    AppStrings.couldntLoadReview: "Couldn't load the review: {error}",
    AppStrings.reviewProgress: 'Review · {current} of {total}',
    AppStrings.showAnswer: 'Show answer  (Space)',
    AppStrings.keyHint: 'key {n}',
    AppStrings.fsrsBlurb: 'Intervals come from FSRS: each word gets its own.',
    AppStrings.nothingDue: 'Nothing is due right now.',
    AppStrings.doneForNow: 'Done for now: {n} reviewed.',
    AppStrings.wordsComeBack: 'Words come back when they are due again.',

    // Settings.
    AppStrings.presetOllama: 'Ollama',
    AppStrings.presetLmStudio: 'LM Studio',
    AppStrings.presetOpenAi: 'OpenAI',
    AppStrings.presetOpenRouter: 'OpenRouter',
    AppStrings.presetCustom: 'Custom',
    AppStrings.languageModel: 'Language model',
    AppStrings.baseUrl: 'Base URL',
    AppStrings.apiKey: 'API key',
    AppStrings.savedInKeychain: 'Saved in the system keychain',
    AppStrings.notNeededLocally: 'Not needed for local servers',
    AppStrings.analysisModel: 'Analysis model',
    AppStrings.chatModel: 'Chat model',
    AppStrings.sameAsAnalysis: 'Same as analysis',
    AppStrings.testConnection: 'Test connection',
    AppStrings.connecting: 'Connecting…',
    AppStrings.checkingModel: 'Checking {model}…',
    AppStrings.connectedModelsOne: 'Connected · 1 model',
    AppStrings.connectedModelsOther: 'Connected · {n} models',
    AppStrings.modelWorks: '{model} works · JSON mode: {json}',
    AppStrings.toChooseModel: 'Test the connection to list models',
    AppStrings.chooseAModel: 'Choose a model',
    AppStrings.privacyNotice:
        'Subtitle text and your questions are sent to {host}. '
        'Video and audio never leave this computer.',

    // A failure whose own message says nothing useful.
    AppStrings.requestTimedOut: 'Request timed out',
  },
};

/// The language the interface is drawn in. English is the only one written so
/// far, so this is a constant; a picker would turn it into a setting.
const uiLanguage = 'en';

/// The line for [key] with its `{placeholders}` filled in from [values].
///
/// A key no one has written a line for comes back as the key itself, so a
/// missing line is visible in the interface instead of throwing at a boundary.
String tr(
  String key, {
  Map<String, Object?> values = const {},
  String language = uiLanguage,
}) {
  final text =
      interfaceText[language]?[key] ?? interfaceText['en']?[key] ?? key;
  return values.isEmpty ? text : fill(text, values);
}

/// The line for [count]: [one] when it is exactly 1, [other] otherwise, with the
/// count itself in as `{n}`. English needs both — “1 word”, “3 words”.
String trCount(
  int count,
  String one,
  String other, {
  Map<String, Object?> values = const {},
  String language = uiLanguage,
}) => tr(
  count == 1 ? one : other,
  values: {'n': count, ...values},
  language: language,
);

/// [text] with every `{name}` that [values] names replaced by its value. A
/// placeholder with nothing behind it is left alone, so a mistake is readable.
String fill(String text, Map<String, Object?> values) =>
    values.entries.fold(text, (line, pair) {
      final value = pair.value;
      return value == null ? line : line.replaceAll('{${pair.key}}', '$value');
    });
