import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/subtitles/domain/entities/subtitle_source.dart';

SubtitleSource src(
  SubtitleSourceKind kind,
  String? lang, {
  bool image = false,
}) => SubtitleSource(
  kind: kind,
  locator: '${kind.name}-$lang',
  lang: lang,
  isImageBased: image,
);

void main() {
  test('the same kind and locator are one track', () {
    expect(
      src(SubtitleSourceKind.external, 'en'),
      src(SubtitleSourceKind.external, 'en'),
    );
    expect(
      src(SubtitleSourceKind.external, 'en').hashCode,
      src(SubtitleSourceKind.external, 'en').hashCode,
    );
  });

  test('the same locator under another kind is another track', () {
    const a = SubtitleSource(
      kind: SubtitleSourceKind.external,
      locator: 'track-1',
    );
    const b = SubtitleSource(
      kind: SubtitleSourceKind.embedded,
      locator: 'track-1',
    );
    expect(a, isNot(b));
  });

  test('the labels are not part of a track’s identity', () {
    const plain = SubtitleSource(
      kind: SubtitleSourceKind.external,
      locator: 'f.srt',
    );
    const labelled = SubtitleSource(
      kind: SubtitleSourceKind.external,
      locator: 'f.srt',
      lang: 'en',
      codec: 'srt',
      title: 'f.srt',
    );
    expect(plain, labelled);
  });

  test('a kind round-trips through the wire', () {
    for (final kind in SubtitleSourceKind.values) {
      expect(SubtitleSourceKind.fromWire(kind.wire), kind);
    }
  });

  test('a kind the sidecar does not name reads as an external file', () {
    expect(
      SubtitleSourceKind.fromWire('embedded'),
      SubtitleSourceKind.embedded,
    );
    expect(SubtitleSourceKind.fromWire('whisper'), SubtitleSourceKind.whisper);
    expect(SubtitleSourceKind.fromWire(null), SubtitleSourceKind.external);
    expect(
      SubtitleSourceKind.fromWire('something-else'),
      SubtitleSourceKind.external,
    );
  });

  test('fromJson reads the wire keys, image included', () {
    final source = SubtitleSource.fromJson({
      'kind': 'embedded',
      'locator': '2',
      'lang': 'eng',
      'codec': 'subrip',
      'title': 'English',
      'image': true,
    });
    expect(source.kind, SubtitleSourceKind.embedded);
    expect(source.locator, '2');
    expect(source.lang, 'eng');
    expect(source.codec, 'subrip');
    expect(source.title, 'English');
    expect(source.isImageBased, isTrue);
  });

  test('defaultSource: external in the target language beats embedded', () {
    final pick = defaultSource([
      src(SubtitleSourceKind.embedded, 'eng'),
      src(SubtitleSourceKind.external, 'ar'),
      src(SubtitleSourceKind.external, 'en'),
    ], 'en');
    expect(pick!.locator, 'external-en');
  });

  test('defaultSource: an untagged external counts, an untagged one inside does not', () {
    expect(
      defaultSource([src(SubtitleSourceKind.external, null)], 'en'),
      isNotNull,
    );
    expect(
      defaultSource([src(SubtitleSourceKind.embedded, null)], 'en'),
      isNull,
    );
  });

  test('defaultSource: image-based tracks are never picked', () {
    final pick = defaultSource([
      src(SubtitleSourceKind.embedded, 'eng', image: true),
      src(SubtitleSourceKind.embedded, 'eng'),
    ], 'en');
    expect(pick!.isImageBased, isFalse);
    expect(
      defaultSource([
        src(SubtitleSourceKind.embedded, 'eng', image: true),
      ], 'en'),
      isNull,
    );
  });

  test('defaultSource: speech-recognition subtitles are the last resort', () {
    final whisper = src(SubtitleSourceKind.whisper, 'en');
    expect(
      defaultSource([
        whisper,
        src(SubtitleSourceKind.embedded, 'eng'),
      ], 'en')!.kind,
      SubtitleSourceKind.embedded,
    );
    expect(
      defaultSource([src(SubtitleSourceKind.embedded, 'ara'), whisper], 'en'),
      whisper,
    );
  });
}
