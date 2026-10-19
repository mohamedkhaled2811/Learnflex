import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/player/domain/entities/player_track.dart';
import 'package:learnflex/features/player/domain/usecases/pick_default_audio_track.dart';

void main() {
  const pick = PickDefaultAudioTrack();

  test('prefers the translating-from language over the native language', () {
    const target = PlayerTrack(id: 'target', language: 'eng');
    const native = PlayerTrack(id: 'native', language: 'ara');

    expect(pick([native, target], targetLang: 'en', nativeLang: 'ar'), target);
  });

  test('falls back to the native language, then the best available track', () {
    const native = PlayerTrack(id: 'native', language: 'ara');
    const other = PlayerTrack(id: 'other', language: 'jpn');

    expect(pick([other, native], targetLang: 'en', nativeLang: 'ar'), native);
    expect(pick([other], targetLang: 'en', nativeLang: 'ar'), other);
    expect(pick([], targetLang: 'en', nativeLang: 'ar'), isNull);
  });

  test('prefers the normal mix over commentary and descriptive audio', () {
    const commentary = PlayerTrack(
      id: 'commentary',
      language: 'eng',
      title: 'English Commentary',
      isDefault: true,
    );
    const descriptive = PlayerTrack(
      id: 'description',
      language: 'eng',
      title: 'English Descriptive Audio',
    );
    const main = PlayerTrack(id: 'main', language: 'eng', channels: 6);

    expect(
      pick([commentary, descriptive, main], targetLang: 'en', nativeLang: 'ar'),
      main,
    );
  });

  test(
    'uses original, default disposition and channel count as tie-breakers',
    () {
      const stereo = PlayerTrack(id: 'stereo', language: 'eng', channels: 2);
      const surround = PlayerTrack(
        id: 'surround',
        language: 'eng',
        channels: 6,
      );
      const defaultTrack = PlayerTrack(
        id: 'default',
        language: 'eng',
        channels: 2,
        isDefault: true,
      );

      expect(
        pick(
          [stereo, surround, defaultTrack],
          targetLang: 'en',
          nativeLang: 'ar',
        ),
        defaultTrack,
      );

      const dubbed = PlayerTrack(
        id: 'dubbed',
        language: 'eng',
        title: 'English',
        isDefault: true,
        channels: 8,
      );
      const original = PlayerTrack(
        id: 'original',
        language: 'eng',
        title: 'English Original',
      );
      expect(
        pick([dubbed, original], targetLang: 'en', nativeLang: 'ar'),
        original,
      );
    },
  );
}
