import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/core/sidecar/wire/media_probe_dto.dart';

void main() {
  group('what ffprobe made of a file', () {
    test('is the container and its streams', () {
      final probe = MediaProbeDto.fromJson(const {
        'container': 'Matroska / WebM',
        'streams': [
          {
            'index': 0,
            'type': 'video',
            'codec': 'h264',
            'profile': 'High',
            'width': 1920,
            'height': 1080,
            'pix_fmt': 'yuv420p',
          },
          {
            'index': 1,
            'type': 'audio',
            'codec': 'aac',
            'channels': 2,
            'language': 'eng',
          },
        ],
      });

      expect(probe.container, 'Matroska / WebM');
      expect(probe.error, isNull);
      expect(probe.streams, hasLength(2));

      final video = probe.streams.first;
      expect(video.type, 'video');
      expect(video.width, 1920);
      expect(video.height, 1080);
      expect(video.pixelFormat, 'yuv420p');
      expect(video.channels, isNull);

      final audio = probe.streams.last;
      expect(audio.type, 'audio');
      expect(audio.channels, 2);
      expect(audio.width, isNull);
      expect(audio.language, 'eng');
    });

    test('draws the error beside the streams, not instead of them', () {
      final probe = MediaProbeDto.fromJson(const {
        'container': 'MPEG-4',
        'error': 'Invalid NAL unit size',
        'streams': [
          {'index': 0, 'type': 'video', 'codec': 'h264'},
        ],
      });

      expect(probe.error, 'Invalid NAL unit size');
      expect(probe.streams, hasLength(1));
    });

    test('is empty, not a failure, when the sidecar sent no streams', () {
      final probe = MediaProbeDto.fromJson(const {'container': 'MPEG-4'});

      expect(probe.streams, isEmpty);
      expect(probe.container, 'MPEG-4');
    });

    test('can be built from a message when ffprobe was never reached', () {
      const probe = MediaProbeDto.unreadable('the sidecar is not answering');

      expect(probe.container, isNull);
      expect(probe.error, 'the sidecar is not answering');
      expect(probe.streams, isEmpty);
    });
  });
}
