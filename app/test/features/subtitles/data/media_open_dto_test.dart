import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/subtitles/data/media_open_dto.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';

Map<String, dynamic> sourceJson({
  String kind = 'external',
  String locator = '/films/one.en.srt',
  String? lang = 'en',
  bool image = false,
}) => {
  'kind': kind,
  'locator': locator,
  'lang': lang,
  'codec': 'subrip',
  'title': 'English',
  'image': image,
};

Map<String, dynamic> openJson({
  Object? lastPositionMs = 0,
  Object? subtitleOffsetMs = 0,
  List<Map<String, dynamic>>? sources,
}) => {
  'media_id': 'm1',
  'title': 'one',
  'last_position_ms': lastPositionMs,
  'subtitle_offset_ms': subtitleOffsetMs,
  'rotate': 270,
  'subtitle_sources': sources ?? <Map<String, dynamic>>[],
};

void main() {
  group('an opened file', () {
    test('is the sidecar\'s id for it and how far the picture turns', () {
      final media = MediaOpenDto.fromJson(openJson());

      expect(media.mediaId, 'm1');
      expect(media.rotate, 270);
      expect(media.lastPosition, Duration.zero);
      expect(media.subtitleOffset, Duration.zero);
      expect(media.subtitleSources, isEmpty);
    });

    test('reads where playback stopped and how far the subtitles run ahead', () {
      final media = MediaOpenDto.fromJson(
        openJson(lastPositionMs: 61000, subtitleOffsetMs: -300),
      );

      expect(media.lastPosition, const Duration(seconds: 61));
      // Negative: a fan-made subtitle usually runs behind the audio.
      expect(media.subtitleOffset, const Duration(milliseconds: -300));
    });

    test('carries every track the file has, beside it and inside it', () {
      final media = MediaOpenDto.fromJson(
        openJson(
          sources: [
            sourceJson(),
            sourceJson(
              kind: 'embedded',
              locator: '2',
              lang: null,
              image: true,
            ),
          ],
        ),
      );

      expect(media.subtitleSources, hasLength(2));
      expect(media.subtitleSources.first.kind, SubtitleSourceKind.external);
      expect(media.subtitleSources.last.kind, SubtitleSourceKind.embedded);
      expect(media.subtitleSources.last.isImageBased, isTrue);
    });

    test('a file with no position saved yet is one not started', () {
      // The sidecar's `media` table allowed null for these in its first schema,
      // so a row written before the column had a default still answers null.
      final media = MediaOpenDto.fromJson(
        openJson(lastPositionMs: null, subtitleOffsetMs: null),
      );

      expect(media.lastPosition, Duration.zero);
      expect(media.subtitleOffset, Duration.zero);
    });

    test('with no tracks at all still opens', () {
      expect(
        MediaOpenDto.fromJson(openJson()..['subtitle_sources'] = null)
            .subtitleSources,
        isEmpty,
      );
    });
  });
}