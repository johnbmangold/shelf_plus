import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shelf_plus/features/local_media/domain/id3_metadata_parser.dart';

Uint8List _u32(int v) => (ByteData(4)..setUint32(0, v)).buffer.asUint8List();

Uint8List _syncsafe(int v) => Uint8List.fromList(<int>[
  (v >> 21) & 0x7F,
  (v >> 14) & 0x7F,
  (v >> 7) & 0x7F,
  v & 0x7F,
]);

Uint8List _frame(String id, Uint8List payload) {
  return (BytesBuilder()
        ..add(latin1.encode(id))
        ..add(_u32(payload.length))
        ..add(const <int>[0, 0])
        ..add(payload))
      .toBytes();
}

Uint8List _textFrame(String id, String text) {
  final payload =
      (BytesBuilder()
            ..addByte(3) // UTF-8
            ..add(utf8.encode(text)))
          .toBytes();
  return _frame(id, payload);
}

void main() {
  test('Id3MetadataParser parses TIT2, TPE1, TALB, TRCK, and CHAP', () {
    final chapPayload = BytesBuilder()
      ..add(latin1.encode('chp1'))
      ..addByte(0)
      ..add(_u32(0)) // startMs
      ..add(_u32(60000)) // endMs
      ..add(_u32(0xFFFFFFFF))
      ..add(_u32(0xFFFFFFFF))
      ..add(_textFrame('TIT2', 'Prologue'));

    final body =
        (BytesBuilder()
              ..add(_textFrame('TIT2', 'Track One'))
              ..add(_textFrame('TPE1', 'Brandon Sanderson'))
              ..add(_textFrame('TALB', 'Mistborn'))
              ..add(_textFrame('TRCK', '1/12'))
              ..add(_frame('CHAP', chapPayload.toBytes())))
            .toBytes();

    final tag =
        (BytesBuilder()
              ..add(latin1.encode('ID3'))
              ..add(const <int>[3, 0, 0]) // v2.3.0
              ..add(_syncsafe(body.length))
              ..add(body))
            .toBytes();

    final parsed = Id3MetadataParser.parseBytes(tag);
    check(parsed.title).equals('Track One');
    check(parsed.author).equals('Brandon Sanderson');
    check(parsed.album).equals('Mistborn');
    check(parsed.trackNumber).equals(1);
    check(parsed.chapters).length.equals(1);
    check(parsed.chapters.first.title).equals('Prologue');
    check(parsed.chapters.first.startSec).equals(0);
    check(parsed.chapters.first.endSec).equals(60);
  });

  test('Id3MetadataParser.parseFile reads only header + tag bytes', () async {
    final tempDir = Directory.systemTemp.createTempSync('shelf_plus_id3_');
    addTearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });

    final body = _textFrame('TIT2', 'Streamed MP3');
    final fileBytes =
        (BytesBuilder()
              ..add(latin1.encode('ID3'))
              ..add(const <int>[3, 0, 0])
              ..add(_syncsafe(body.length))
              ..add(body)
              ..add(Uint8List(8192)))
            .toBytes();
    final file = File('${tempDir.path}${Platform.pathSeparator}track.mp3')
      ..writeAsBytesSync(fileBytes);

    final parsed = await Id3MetadataParser.parseFile(file.path);
    check(parsed.title).equals('Streamed MP3');
  });

  test('Id3MetadataParser parses UTF-16 BOM text and APIC artwork', () {
    // UTF-16LE BOM + "Hi"
    final utf16Payload = Uint8List.fromList(<int>[
      1, // UTF-16 with BOM
      0xFF, 0xFE, // LE BOM
      0x48, 0x00, // 'H'
      0x69, 0x00, // 'i'
    ]);
    // APIC: encoding(0) + "image/jpeg\0" + picType(3) + "desc\0" + imageBytes
    final apicPayload =
        (BytesBuilder()
              ..addByte(0)
              ..add(latin1.encode('image/jpeg'))
              ..addByte(0)
              ..addByte(3)
              ..add(latin1.encode('cover'))
              ..addByte(0)
              ..add(const <int>[0xFF, 0xD8, 0xFF, 0xE0]))
            .toBytes();

    final body =
        (BytesBuilder()
              ..add(_frame('TIT2', utf16Payload))
              ..add(_frame('APIC', apicPayload)))
            .toBytes();

    final tag =
        (BytesBuilder()
              ..add(latin1.encode('ID3'))
              ..add(const <int>[3, 0, 0])
              ..add(_syncsafe(body.length))
              ..add(body))
            .toBytes();

    final parsed = Id3MetadataParser.parseBytes(tag);
    check(parsed.title).equals('Hi');
    check(parsed.coverBytes).isNotNull();
    check(parsed.coverBytes!.length).equals(4);
  });

  test('Id3MetadataParser parses UTF-16 BOM text and APIC artwork', () {
    // UTF-16LE BOM + "Hi"
    final utf16Payload = Uint8List.fromList(<int>[
      1, // UTF-16 with BOM
      0xFF, 0xFE, // LE BOM
      0x48, 0x00, // 'H'
      0x69, 0x00, // 'i'
    ]);
    // APIC: encoding(0) + "image/jpeg\0" + picType(3) + "desc\0" + imageBytes
    final apicPayload =
        (BytesBuilder()
              ..addByte(0)
              ..add(latin1.encode('image/jpeg'))
              ..addByte(0)
              ..addByte(3)
              ..add(latin1.encode('cover'))
              ..addByte(0)
              ..add(const <int>[0xFF, 0xD8, 0xFF, 0xE0]))
            .toBytes();

    final body =
        (BytesBuilder()
              ..add(_frame('TIT2', utf16Payload))
              ..add(_frame('APIC', apicPayload)))
            .toBytes();

    final tag =
        (BytesBuilder()
              ..add(latin1.encode('ID3'))
              ..add(const <int>[3, 0, 0])
              ..add(_syncsafe(body.length))
              ..add(body))
            .toBytes();

    final parsed = Id3MetadataParser.parseBytes(tag);
    check(parsed.title).equals('Hi');
    check(parsed.coverBytes).isNotNull();
    check(parsed.coverBytes!.length).equals(4);
  });
}
