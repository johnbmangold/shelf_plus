import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shelf_plus/features/local_media/domain/local_media_models.dart';

/// Parsed metadata and chapters from an `.m4b` / `.m4a` ISO BMFF container.
@immutable
class Mp4Metadata {
  /// Creates an [Mp4Metadata].
  const new({
    this.title,
    this.author,
    this.album,
    this.durationSec = 0,
    this.coverBytes,
    this.chapters = const <LocalScannedChapter>[],
  });

  /// Embedded track/book title (`©nam`).
  final String? title;

  /// Embedded artist/author (`©ART`).
  final String? author;

  /// Embedded album name (`©alb`).
  final String? album;

  /// Container duration in seconds from `mvhd`.
  final double durationSec;

  /// Embedded cover image bytes (`covr`).
  final Uint8List? coverBytes;

  /// Nero chapter list (`chpl`), if present.
  final List<LocalScannedChapter> chapters;
}

/// Pure-Dart ISO BMFF atom parser for `.m4b` and `.m4a` audiobooks.
abstract final class Mp4ChapterParser {
  static const int _maxMoovBytes = 32 * 1024 * 1024;

  /// Parses metadata and chapters from the file at [filePath] using
  /// [RandomAccessFile] to skip large `mdat` audio payloads without loading
  /// the entire file into memory.
  static Future<Mp4Metadata> parseFile(String filePath) async {
    final raf = await File(filePath).open();
    try {
      final fileLength = await raf.length();
      var offset = 0;
      while (offset + 8 <= fileLength) {
        await raf.setPosition(offset);
        final header = await raf.read(8);
        if (header.length < 8) break;
        final headerData = ByteData.sublistView(header);
        var boxSize = headerData.getUint32(0);
        final type = latin1.decode(header.sublist(4, 8));
        var headerSize = 8;
        if (boxSize == 1 && offset + 16 <= fileLength) {
          final ext = await raf.read(8);
          if (ext.length < 8) break;
          boxSize = ByteData.sublistView(ext).getUint64(0);
          headerSize = 16;
        } else if (boxSize == 0) {
          boxSize = fileLength - offset;
        }
        if (boxSize < headerSize || offset + boxSize > fileLength) break;

        if (type == 'moov') {
          if (boxSize > _maxMoovBytes) return const Mp4Metadata();
          await raf.setPosition(offset);
          final moovBytes = await raf.read(boxSize);
          return parseBytes(moovBytes);
        }
        offset += boxSize;
      }
      return const Mp4Metadata();
    } finally {
      await raf.close();
    }
  }

  /// Parses metadata and chapters from raw ISO BMFF [bytes].
  static Mp4Metadata parseBytes(Uint8List bytes) {
    final data = ByteData.sublistView(bytes);
    String? title;
    String? author;
    String? album;
    var durationSec = 0.0;
    Uint8List? coverBytes;
    final rawChapters = <(double, String)>[];

    void walkBoxes(int start, int end) {
      var offset = start;
      while (offset + 8 <= end) {
        var boxSize = data.getUint32(offset);
        final type = latin1.decode(bytes.sublist(offset + 4, offset + 8));
        var headerSize = 8;
        if (boxSize == 1 && offset + 16 <= end) {
          boxSize = data.getUint64(offset + 8);
          headerSize = 16;
        } else if (boxSize == 0) {
          boxSize = end - offset;
        }
        if (boxSize < headerSize || offset + boxSize > end) break;

        final payloadStart = offset + headerSize;
        final payloadEnd = offset + boxSize;

        switch (type) {
          case 'moov' || 'udta' || 'ilst':
            walkBoxes(payloadStart, payloadEnd);
          case 'meta':
            // QuickTime-style `meta` atoms omit the 4-byte ISO FullBox header
            // and place child atoms (`hdlr`, `ilst`, `keys`, etc.) at offset 0.
            if (payloadStart + 8 <= payloadEnd) {
              final maybeChild = latin1.decode(
                bytes.sublist(payloadStart + 4, payloadStart + 8),
              );
              const directChildren = <String>{
                'hdlr',
                'ilst',
                'keys',
                'mhdr',
                'free',
                'udta',
              };
              if (directChildren.contains(maybeChild)) {
                walkBoxes(payloadStart, payloadEnd);
              } else if (payloadStart + 4 <= payloadEnd) {
                walkBoxes(payloadStart + 4, payloadEnd);
              }
            } else if (payloadStart + 4 <= payloadEnd) {
              walkBoxes(payloadStart + 4, payloadEnd);
            }
          case 'mvhd':
            durationSec = _parseMvhdDuration(data, payloadStart, payloadEnd);
          case 'chpl':
            _parseChpl(bytes, data, payloadStart, payloadEnd, rawChapters);
          case '\u00a9nam':
            title ??= _extractIlstString(bytes, data, payloadStart, payloadEnd);
          case '\u00a9ART' || 'aART':
            author ??= _extractIlstString(
              bytes,
              data,
              payloadStart,
              payloadEnd,
            );
          case '\u00a9alb':
            album ??= _extractIlstString(bytes, data, payloadStart, payloadEnd);
          case 'covr':
            coverBytes ??= _extractIlstBytes(
              bytes,
              data,
              payloadStart,
              payloadEnd,
            );
        }
        offset += boxSize;
      }
    }

    walkBoxes(0, bytes.length);

    final chapters = <LocalScannedChapter>[];
    for (var i = 0; i < rawChapters.length; i++) {
      final startSec = rawChapters[i].$1;
      final endSec = i + 1 < rawChapters.length
          ? rawChapters[i + 1].$1
          : (durationSec > startSec ? durationSec : startSec);
      chapters.add(
        LocalScannedChapter(
          title: rawChapters[i].$2.isNotEmpty
              ? rawChapters[i].$2
              : 'Chapter ${i + 1}',
          startSec: startSec,
          endSec: endSec,
        ),
      );
    }

    return Mp4Metadata(
      title: title,
      author: author,
      album: album,
      durationSec: durationSec,
      coverBytes: coverBytes,
      chapters: List<LocalScannedChapter>.unmodifiable(chapters),
    );
  }

  static double _parseMvhdDuration(ByteData data, int start, int end) {
    if (start + 20 > end) return 0;
    final version = data.getUint8(start);
    if (version == 0 && start + 20 <= end) {
      final timescale = data.getUint32(start + 12);
      final duration = data.getUint32(start + 16);
      return timescale > 0 ? duration / timescale : 0;
    }
    if (version == 1 && start + 32 <= end) {
      final timescale = data.getUint32(start + 20);
      final duration = data.getUint64(start + 24);
      return timescale > 0 ? duration / timescale : 0;
    }
    return 0;
  }

  static void _parseChpl(
    Uint8List bytes,
    ByteData data,
    int start,
    int end,
    List<(double, String)> out,
  ) {
    // FullBox: version(1) + flags(3) + reserved(4 for v1) + count(1)
    if (start + 9 > end) return;
    final version = data.getUint8(start);
    var offset = version == 1 ? start + 8 : start + 4;
    if (offset >= end) return;
    final count = data.getUint8(offset);
    offset += 1;
    for (var i = 0; i < count && offset + 9 <= end; i++) {
      final start100ns = data.getUint64(offset);
      offset += 8;
      final nameLen = data.getUint8(offset);
      offset += 1;
      if (offset + nameLen > end) break;
      final name = utf8
          .decode(bytes.sublist(offset, offset + nameLen), allowMalformed: true)
          .trim();
      offset += nameLen;
      out.add((start100ns / 10000000.0, name));
    }
  }

  static String? _extractIlstString(
    Uint8List bytes,
    ByteData data,
    int start,
    int end,
  ) {
    final raw = _extractIlstBytes(bytes, data, start, end);
    if (raw == null || raw.isEmpty) return null;
    final decoded = utf8.decode(raw, allowMalformed: true).trim();
    return decoded.isEmpty ? null : decoded;
  }

  static Uint8List? _extractIlstBytes(
    Uint8List bytes,
    ByteData data,
    int start,
    int end,
  ) {
    var offset = start;
    while (offset + 8 <= end) {
      final size = data.getUint32(offset);
      final type = latin1.decode(bytes.sublist(offset + 4, offset + 8));
      if (size < 8 || offset + size > end) break;
      if (type == 'data' && offset + 16 <= offset + size) {
        return Uint8List.fromList(bytes.sublist(offset + 16, offset + size));
      }
      offset += size;
    }
    return null;
  }
}
