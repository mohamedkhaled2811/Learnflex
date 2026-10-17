import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/strings/l10n.dart';
import 'package:learnflex/features/subtitles/domain/entities/transcription.dart';
import 'package:learnflex/features/subtitles/presentation/cubit/subtitles_state.dart';
import 'package:learnflex/features/subtitles/presentation/cubit/transcription_state.dart';
import 'package:learnflex/features/subtitles/presentation/subtitle_labels.dart';

void main() {
  late AppLocalizations en;
  late AppLocalizations ar;

  setUpAll(() async {
    en = await AppLocalizations.delegate.load(const Locale('en'));
    ar = await AppLocalizations.delegate.load(const Locale('ar'));
  });

  test('nothing to say is no line at all', () {
    expect(subtitleStatusLine(en, null), '');
  });

  test('a load in flight says it is loading', () {
    expect(
      subtitleStatusLine(en, const SubtitleLoading()),
      'Loading subtitles…',
    );
  });

  test('a loaded source counts its lines', () {
    expect(
      subtitleStatusLine(en, const SubtitleLinesLoaded(1)),
      '1 subtitle line',
    );
    expect(
      subtitleStatusLine(en, const SubtitleLinesLoaded(12)),
      '12 subtitle lines',
    );
  });

  test('an empty source says so', () {
    expect(
      subtitleStatusLine(en, const SubtitleEmpty()),
      'No subtitle lines in this source',
    );
  });

  test('a failure shows the message, not the type', () {
    expect(
      subtitleStatusLine(en, const SubtitleLoadFailed('boom')),
      "Couldn't load subtitles: boom",
    );
  });

  test('a shift reads the new total, with a sign only when it is not zero', () {
    expect(
      subtitleStatusLine(
        en,
        const SubtitleShifted(Duration(milliseconds: 100)),
      ),
      'Subtitle offset +100 ms',
    );
    expect(
      subtitleStatusLine(en, const SubtitleShifted(Duration.zero)),
      'Subtitle offset 0 ms',
    );
    expect(
      subtitleStatusLine(
        en,
        const SubtitleShifted(Duration(milliseconds: -150)),
      ),
      'Subtitle offset -150 ms',
    );
  });

  test('a running transcription shows its own line as it stands', () {
    expect(
      subtitleStatusLine(
        en,
        const SubtitleSpeechRunning('Recognizing speech… 34%'),
      ),
      'Recognizing speech… 34%',
    );
  });

  test('a stopped transcription says why', () {
    expect(
      subtitleStatusLine(en, const SubtitleSpeechFailed('no model')),
      'Speech recognition: no model',
    );
  });

  group('the transcription line', () {
    test('a download says only what it is, having no estimate to give', () {
      expect(
        transcriptionLabel(
          en,
          const TranscriptionState(
            running: true,
            step: TranscriptionStep.download,
            progress: 0.5,
          ),
        ),
        en.speechDownloading,
      );
    });

    test('recognizing says how far, and how long is left', () {
      expect(
        transcriptionLabel(
          en,
          const TranscriptionState(
            running: true,
            progress: 0.34,
            secondsLeft: 300,
          ),
        ),
        en.speechRecognizing(34, en.speechMinutesLeft(5)),
      );
    });

    test('under a minute is nearly done, not zero minutes', () {
      expect(
        transcriptionLabel(
          en,
          const TranscriptionState(running: true, progress: 1, secondsLeft: 40),
        ),
        en.speechRecognizing(100, en.speechAlmostDone),
      );
    });

    test('no estimate leaves the estimate out', () {
      expect(
        transcriptionLabel(
          en,
          const TranscriptionState(running: true, progress: 0.1),
        ),
        en.speechRecognizing(10, ''),
      );
    });

    test('has an Arabic wording too', () {
      for (final state in const [
        TranscriptionState(running: true, progress: 0.5),
        TranscriptionState(running: true, step: TranscriptionStep.download),
        TranscriptionState(error: 'no model'),
      ]) {
        expect(transcriptionLabel(ar, state), isNotEmpty, reason: '$state');
      }
    });
  });

  group('the transcription failure line', () {
    test('is nothing when it was stopped rather than failing', () {
      expect(transcriptionFailure(en, const TranscriptionState()), isNull);
      expect(
        transcriptionFailure(
          en,
          const TranscriptionState(running: true, progress: 0.5),
        ),
        isNull,
      );
    });

    test('says why when the sidecar said why', () {
      expect(
        transcriptionFailure(
          en,
          const TranscriptionState(failed: true, error: 'no model'),
        ),
        'no model',
      );
    });

    test('has the generic wording when it failed without a reason', () {
      expect(
        transcriptionFailure(en, const TranscriptionState(failed: true)),
        en.speechRecognitionFailed,
      );
      expect(
        transcriptionFailure(ar, const TranscriptionState(failed: true)),
        isNotEmpty,
      );
    });
  });

  test('every line that has something to say has an Arabic wording too', () {
    for (final status in <SubtitleStatus>[
      const SubtitleLoading(),
      const SubtitleLinesLoaded(3),
      const SubtitleEmpty(),
      const SubtitleLoadFailed('boom'),
      const SubtitleShifted(Duration(milliseconds: 100)),
      const SubtitleSpeechRunning('Recognizing speech… 34%'),
      const SubtitleSpeechFailed('no model'),
    ]) {
      expect(subtitleStatusLine(ar, status), isNotEmpty, reason: '$status');
    }
  });
}
