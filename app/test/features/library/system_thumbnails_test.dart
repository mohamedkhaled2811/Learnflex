@TestOn('linux')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:learnflex/features/library/data/system_thumbnails.dart';

void main() {
  test('finds the file manager\'s thumbnail by the MD5 of the file URI', () {
    final cache = Directory.systemTemp.createTempSync('thumbs');
    addTearDown(() => cache.deleteSync(recursive: true));
    // What GNOME's thumbnailer wrote for '/v/Show [x]/S01E01 final.mkv':
    // md5('file:///v/Show%20%5Bx%5D/S01E01%20final.mkv'), as GLib escapes it.
    const video = '/v/Show [x]/S01E01 final.mkv';
    const name = '7287bfad17f848595bfb53833fb2c6bf.png';
    File('${cache.path}/thumbnails/large/$name').createSync(recursive: true);

    expect(systemThumbnail('/v/other.mkv', cacheHome: cache.path), isNull);
    expect(
      systemThumbnail(video, cacheHome: cache.path),
      '${cache.path}/thumbnails/large/$name',
    );
  });
}
