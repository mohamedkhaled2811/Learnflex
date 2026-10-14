import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/strings/translations.dart';

/// Every `static const <name> = '<key>';` in the keys file, as name: key.
///
/// The keys are read from the source because a constant cannot be listed at run
/// time. This is what makes the table's coverage checkable: a key that was added
/// and never written down, or a line still sitting under an old key, fails here.
Map<String, String> declaredKeys() {
  final source = File('lib/core/strings/strings_manager.dart')
      .readAsStringSync();
  final declaration = RegExp(r"static const (\w+) = '([^']+)'");
  return {
    for (final m in declaration.allMatches(source)) m.group(1)!: m.group(2)!,
  };
}

void main() {
  test('every key names one line, and one line only', () {
    final keys = declaredKeys().values.toList();
    expect(keys, isNotEmpty);
    expect(keys.toSet().length, keys.length, reason: 'two keys share a name');
  });

  test('English has a line for every key', () {
    final english = interfaceText['en']!;
    final missing = declaredKeys().values.where((k) => !english.containsKey(k));
    expect(missing, isEmpty, reason: 'declared but never written: $missing');
  });

  test('no line is left under a key nothing declares', () {
    final declared = declaredKeys().values.toSet();
    final orphaned = interfaceText['en']!.keys.where(
      (k) => !declared.contains(k),
    );
    expect(orphaned, isEmpty, reason: 'written but not declared: $orphaned');
  });

  test('every line is a line, not a leftover key or a blank', () {
    interfaceText['en']!.forEach((key, line) {
      expect(line.trim(), isNotEmpty, reason: '$key is blank');
      expect(line, isNot(key), reason: '$key was never written');
      // A line is written out, not derived from the key it lives under.
      expect(line.contains('_'), isFalse, reason: '$key looks like a key');
    });
  });

  test('a placeholder in a line has something behind it at the call site', () {
    // The lines that take values, and the placeholders they expect. A reader
    // changing a line's placeholders sees this list next to it.
    const expected = {
      'track_label': ['id'],
      'image_subtitle_track': ['label'],
      'more_terms': ['n'],
      'subtitle_lines_other': ['n'],
      'couldnt_load_subtitles': ['error'],
      'speech_error': ['error'],
      'speech_minutes_left': ['minutes'],
      'speech_recognizing': ['percent', 'remaining'],
      'playback_stuck': ['time'],
      'subtitle_offset': ['offset'],
      'channels_short': ['n'],
      'profile_label': ['name'],
      'resume_question': ['time'],
      'container_label': ['container'],
      'ffprobe_label': ['error'],
      'word_in_line': ['words', 'line'],
      'about_scene': ['about'],
      'seen_again': ['term', 'time'],
      'couldnt_save_word': ['word', 'message'],
      'making_card': ['word'],
      'finding_words': ['percent', 'cards'],
      'cards_other': ['n'],
      'mark_known_suffix': ['lang'],
      'mark_count_known': ['n'],
      'marked_words_other': ['n'],
      'words_count_other': ['n'],
      'words_from_file_one': ['file'],
      'words_from_file_other': ['n', 'file'],
      'saved_on': ['date'],
      'saved_date': ['day', 'month'],
      'words_total_other': ['n'],
      'review_due': ['n'],
      'filter_label': ['label', 'value'],
      'couldnt_load_vocabulary': ['error'],
      'couldnt_change_term': ['term', 'message'],
      'deleted_term': ['term'],
      'couldnt_delete_term': ['term', 'message'],
      'couldnt_save_note': ['message'],
      'note_on': ['term'],
      'note_line': ['notes'],
      'exported_words_one': ['path'],
      'exported_words_other': ['n', 'path'],
      'film_choice': ['title', 'count'],
      'interval_minutes': ['n'],
      'interval_hours': ['n'],
      'interval_days': ['n'],
      'interval_months': ['n'],
      'couldnt_save_grade': ['message'],
      'couldnt_load_review': ['error'],
      'review_progress': ['current', 'total'],
      'key_hint': ['n'],
      'done_for_now': ['n'],
      'checking_model': ['model'],
      'connected_models_other': ['n'],
      'model_works': ['model', 'json'],
      'privacy_notice': ['host'],
      'left_in_quiz': ['left'],
    };
    final english = interfaceText['en']!;
    final placeholders = RegExp(r'\{(\w+)\}');
    final actual = <String, List<String>>{
      for (final entry in english.entries)
        if (placeholders.hasMatch(entry.value))
          entry.key: [
            for (final m in placeholders.allMatches(entry.value)) m.group(1)!,
          ],
    };
    expect(actual, expected);
  });

  test('tr reads a line, fills placeholders and admits what it cannot fill', () {
    expect(tr(AppStrings.save), 'Save');
    expect(
      tr(
        AppStrings.couldntDeleteTerm,
        values: {'term': 'film', 'message': 'no'},
      ),
      "Couldn't delete “film”: no",
    );
    // A null value leaves the placeholder standing rather than writing "null".
    expect(
      tr(AppStrings.aboutScene, values: {'about': null}),
      'About: {about}',
    );
    expect(tr('no_such_key'), 'no_such_key');
  });

  test('trCount picks the wording a count needs', () {
    expect(
      trCount(1, AppStrings.wordsCountOne, AppStrings.wordsCountOther),
      '1 word',
    );
    expect(
      trCount(3, AppStrings.wordsCountOne, AppStrings.wordsCountOther),
      '3 words',
    );
    expect(
      trCount(
        2,
        AppStrings.wordsFromFileOne,
        AppStrings.wordsFromFileOther,
        values: {'file': 'words.csv'},
      ),
      '2 words from words.csv',
    );
  });

  test('a second language can be added without touching the keys', () {
    expect(
      tr(AppStrings.save, language: 'ar'),
      'Save',
      reason: 'English stands in',
    );
    expect(uiLanguage, 'en');
  });
}
