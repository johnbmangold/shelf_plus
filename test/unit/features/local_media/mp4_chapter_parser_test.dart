import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shelf_plus/features/local_media/domain/mp4_chapter_parser.dart';

Uint8List _box(String type, Uint8List payload) {
  final out = BytesBuilder()
    ..add(_u32(8 + payload.length))
    ..add(latin1.encode(type))
    ..add(payload);
  return out.toBytes();
}

Uint8List _u32(int v) => (ByteData(4)..setUint32(0, v)).buffer.asUint8List();

Uint8List _u64(int v) => (ByteData(8)..setUint64(0, v)).buffer.asUint8List();

Uint8List _ilstEntry(String atomType, Uint8List valueBytes) {
  final dataPayload = BytesBuilder()
    ..add(_u32(1)) // UTF-8 / data type
    ..add(_u32(0)) // locale
    ..add(valueBytes);
  return _box(atomType, _box('data', dataPayload.toBytes()));
}

void main() {
  test(
    'Mp4ChapterParser extracts mvhd duration, ilst tags, cover, and chpl',
    () {
      // mvhd v0: timescale=1000, duration=3600000 (3600s)
      final mvhd = ByteData(20)
        ..setUint8(0, 0)
        ..setUint32(12, 1000)
        ..setUint32(16, 3600000);

      final ilst = _box(
        'ilst',
        (BytesBuilder()
              ..add(
                _ilstEntry(
                  '\u00a9nam',
                  Uint8List.fromList(utf8.encode('The Hobbit')),
                ),
              )
              ..add(
                _ilstEntry(
                  '\u00a9ART',
                  Uint8List.fromList(utf8.encode('J.R.R. Tolkien')),
                ),
              )
              ..add(
                _ilstEntry(
                  'covr',
                  Uint8List.fromList(const <int>[0xFF, 0xD8, 0xFF]),
                ),
              ))
            .toBytes(),
      );

      final meta = _box(
        'meta',
        (BytesBuilder()
              ..add(_u32(0)) // FullBox version/flags
              ..add(ilst))
            .toBytes(),
      );

      // chpl v1: version(1)+flags(3)+reserved(4)+count(1)
      final ch1 = utf8.encode('An Unexpected Party');
      final ch2 = utf8.encode('Roast Mutton');
      final chplPayload = BytesBuilder()
        ..add(const <int>[1, 0, 0, 0, 0, 0, 0, 0])
        ..addByte(2)
        ..add(_u64(0))
        ..addByte(ch1.length)
        ..add(ch1)
        ..add(_u64(1800 * 10000000))
        ..addByte(ch2.length)
        ..add(ch2);

      final udta = _box(
        'udta',
        (BytesBuilder()
              ..add(meta)
              ..add(_box('chpl', chplPayload.toBytes())))
            .toBytes(),
      );

      final moov = _box(
        'moov',
        (BytesBuilder()
              ..add(_box('mvhd', mvhd.buffer.asUint8List()))
              ..add(udta))
            .toBytes(),
      );

      final parsed = Mp4ChapterParser.parseBytes(moov);
      check(parsed.title).equals('The Hobbit');
      check(parsed.author).equals('J.R.R. Tolkien');
      check(parsed.durationSec).equals(3600);
      check(parsed.coverBytes).isNotNull();
      check(parsed.coverBytes!.length).equals(3);
      check(parsed.chapters).length.equals(2);
      check(parsed.chapters[0].title).equals('An Unexpected Party');
      check(parsed.chapters[0].startSec).equals(0);
      check(parsed.chapters[0].endSec).equals(1800);
      check(parsed.chapters[1].title).equals('Roast Mutton');
      check(parsed.chapters[1].startSec).equals(1800);
      check(parsed.chapters[1].endSec).equals(3600);
    },
  );

  test('Mp4ChapterParser.parseFile skips mdat and reads only moov', () async {
    final tempDir = Directory.systemTemp.createTempSync('shelf_plus_mp4_');
    addTearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });

    final mvhd = ByteData(20)
      ..setUint8(0, 0)
      ..setUint32(12, 1000)
      ..setUint32(16, 120000);
    final moov = _box('moov', _box('mvhd', mvhd.buffer.asUint8List()));
    final ftyp = _box('ftyp', Uint8List.fromList(latin1.encode('M4B ')));
    final mdat = _box('mdat', Uint8List(4096));

    final file = File('${tempDir.path}${Platform.pathSeparator}stream.m4b')
      ..writeAsBytesSync(
        (BytesBuilder()
              ..add(ftyp)
              ..add(mdat)
              ..add(moov))
            .toBytes(),
      );

    final parsed = await Mp4ChapterParser.parseFile(file.path);
    check(parsed.durationSec).equals(120);
  });

  test('Mp4ChapterParser parses QuickTime-style meta atom without FullBox', () {
    final ilst = _box(
      'ilst',
      _ilstEntry(
        '\u00a9nam',
        Uint8List.fromList(utf8.encode('QuickTime Book')),
      ),
    );
    // QuickTime-style `meta` starts directly with child atoms (no FullBox).
    final meta = _box('meta', ilst);
    final moov = _box('moov', _box('udta', meta));

    final parsed = Mp4ChapterParser.parseBytes(moov);
    check(parsed.title).equals('QuickTime Book');
  });
}
