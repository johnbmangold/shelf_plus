import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shelf_plus/features/local_media/domain/local_media_models.dart';

/// Parsed ID3v2 metadata and chapters from an `.mp3` file.
@immutable
class Id3Metadata {
  /// Creates an [Id3Metadata].
  const new({
    this.title,
    this.author,
    this.album,
    this.trackNumber,
    this.coverBytes,
    this.chapters = const <LocalScannedChapter>[],
  });

  /// Track title (`TIT2`).
  final String? title;

  /// Artist/author (`TPE1`).
  final String? author;

  /// Album/book title (`TALB`).
  final String? album;

  /// Parsed leading integer track number (`TRCK`).
  final int? trackNumber;

  /// Embedded cover artwork bytes (`APIC`).
  final Uint8List? coverBytes;

  /// Embedded ID3 `CHAP` chapters, if present.
  final List<LocalScannedChapter> chapters;
}

/// Pure-Dart ID3v2.3 / ID3v2.4 metadata and chapter parser for `.mp3` files.
abstract final class Id3MetadataParser {
  static const int _maxTagBytes = 16 * 1024 * 1024;

  /// Parses ID3v2 metadata from the file at [filePath] by reading only the
  /// ID3v2 header and tag payload via [RandomAccessFile].
  static Future<Id3Metadata> parseFile(String filePath) async {
    final raf = await File(filePath).open();
    try {
      final header = await raf.read(10);
      if (header.length < 10 ||
          header[0] != 0x49 ||
          header[1] != 0x44 ||
          header[2] != 0x33) {
        return const Id3Metadata();
      }
      final tagSize = _decodeSyncsafe(header, 6);
      final totalToRead = (10 + tagSize).clamp(10, _maxTagBytes);
      await raf.setPosition(0);
      final tagBytes = await raf.read(totalToRead);
      return parseBytes(tagBytes);
    } finally {
      await raf.close();
    }
  }

  /// Parses ID3v2 metadata from raw [bytes].
  static Id3Metadata parseBytes(Uint8List bytes) {
    if (bytes.length < 10 ||
        bytes[0] != 0x49 ||
        bytes[1] != 0x44 ||
        bytes[2] != 0x33) {
      return const Id3Metadata();
    }

    final majorVersion = bytes[3];
    final flags = bytes[5];
    final tagSize = _decodeSyncsafe(bytes, 6);
    final tagEnd = (10 + tagSize).clamp(10, bytes.length);

    String? title;
    String? author;
    String? album;
    int? trackNumber;
    Uint8List? coverBytes;
    final chapters = <LocalScannedChapter>[];

    var offset = 10;
    if ((flags & 0x40) != 0 && offset + 4 <= tagEnd) {
      // Skip ID3v2 extended header: v2.4 stores syncsafe size inclusive of the
      // 4-byte size field; v2.3 stores 32-bit size excluding those 4 bytes.
      final extSize = majorVersion == 4
          ? _decodeSyncsafe(bytes, offset)
          : 4 + _decodeUint32(bytes, offset);
      if (extSize > 0 && offset + extSize <= tagEnd) {
        offset += extSize;
      }
    }
    while (offset + 10 <= tagEnd) {
      if (bytes[offset] == 0) break;
      final frameId = latin1.decode(bytes.sublist(offset, offset + 4));
      final frameSize = majorVersion == 4
          ? _decodeSyncsafe(bytes, offset + 4)
          : _decodeUint32(bytes, offset + 4);
      final frameStart = offset + 10;
      final frameEnd = frameStart + frameSize;
      if (frameSize <= 0 || frameEnd > tagEnd) break;

      switch (frameId) {
        case 'TIT2':
          title ??= _decodeTextFrame(bytes, frameStart, frameEnd);
        case 'TPE1':
          author ??= _decodeTextFrame(bytes, frameStart, frameEnd);
        case 'TALB':
          album ??= _decodeTextFrame(bytes, frameStart, frameEnd);
        case 'TRCK':
          final raw = _decodeTextFrame(bytes, frameStart, frameEnd);
          if (raw != null) {
            trackNumber ??= int.tryParse(raw.split('/').first.trim());
          }
        case 'APIC':
          coverBytes ??= _decodeApic(bytes, frameStart, frameEnd);
        case 'CHAP':
          final ch = _decodeChap(bytes, frameStart, frameEnd, majorVersion);
          if (ch != null) chapters.add(ch);
      }

      offset = frameEnd;
    }

    chapters.sort((a, b) => a.startSec.compareTo(b.startSec));

    return Id3Metadata(
      title: title,
      author: author,
      album: album,
      trackNumber: trackNumber,
      coverBytes: coverBytes,
      chapters: List<LocalScannedChapter>.unmodifiable(chapters),
    );
  }

  static int _decodeSyncsafe(Uint8List bytes, int offset) {
    return ((bytes[offset] & 0x7F) << 21) |
        ((bytes[offset + 1] & 0x7F) << 14) |
        ((bytes[offset + 2] & 0x7F) << 7) |
        (bytes[offset + 3] & 0x7F);
  }

  static int _decodeUint32(Uint8List bytes, int offset) {
    return (bytes[offset] << 24) |
        (bytes[offset + 1] << 16) |
        (bytes[offset + 2] << 8) |
        bytes[offset + 3];
  }

  static String? _decodeTextFrame(Uint8List bytes, int start, int end) {
    if (start >= end) return null;
    final encoding = bytes[start];
    final payload = bytes.sublist(start + 1, end);
    if (payload.isEmpty) return null;

    String decoded;
    if (encoding == 0) {
      decoded = latin1.decode(payload);
    } else if (encoding == 3) {
      decoded = utf8.decode(payload, allowMalformed: true);
    } else if (encoding == 1 || encoding == 2) {
      decoded = _decodeUtf16(payload);
    } else {
      decoded = utf8.decode(payload, allowMalformed: true);
    }
    final cleaned = decoded.replaceAll('\u0000', '').trim();
    return cleaned.isEmpty ? null : cleaned;
  }

  static String _decodeUtf16(Uint8List payload) {
    var start = 0;
    var littleEndian = false;
    if (payload.length >= 2) {
      if (payload[0] == 0xFF && payload[1] == 0xFE) {
        littleEndian = true;
        start = 2;
      } else if (payload[0] == 0xFE && payload[1] == 0xFF) {
        start = 2;
      }
    }
    final codeUnits = <int>[];
    for (var i = start; i + 1 < payload.length; i += 2) {
      final unit = littleEndian
          ? payload[i] | (payload[i + 1] << 8)
          : (payload[i] << 8) | payload[i + 1];
      if (unit != 0) codeUnits.add(unit);
    }
    return String.fromCharCodes(codeUnits);
  }

  static Uint8List? _decodeApic(Uint8List bytes, int start, int end) {
    if (start + 4 >= end) return null;
    final encoding = bytes[start];
    var i = start + 1;
    // Skip MIME type (null-terminated ASCII)
    while (i < end && bytes[i] != 0) {
      i++;
    }
    i += 2; // null terminator + picture type byte
    if (i >= end) return null;
    // Skip description (null-terminated)
    if (encoding == 1 || encoding == 2) {
      while (i + 1 < end && !(bytes[i] == 0 && bytes[i + 1] == 0)) {
        i += 2;
      }
      i += 2;
    } else {
      while (i < end && bytes[i] != 0) {
        i++;
      }
      i += 1;
    }
    if (i >= end) return null;
    return Uint8List.fromList(bytes.sublist(i, end));
  }

  static LocalScannedChapter? _decodeChap(
    Uint8List bytes,
    int start,
    int end,
    int majorVersion,
  ) {
    var i = start;
    while (i < end && bytes[i] != 0) {
      i++;
    }
    i += 1; // null terminator of element ID
    if (i + 16 > end) return null;
    final startMs = _decodeUint32(bytes, i);
    final endMs = _decodeUint32(bytes, i + 4);
    i += 16; // startTime(4) + endTime(4) + startOffset(4) + endOffset(4)

    String? chapterTitle;
    while (i + 10 <= end) {
      final subId = latin1.decode(bytes.sublist(i, i + 4));
      final subSize = majorVersion == 4
          ? _decodeSyncsafe(bytes, i + 4)
          : _decodeUint32(bytes, i + 4);
      final subStart = i + 10;
      final subEnd = subStart + subSize;
      if (subSize <= 0 || subEnd > end) break;
      if (subId == 'TIT2') {
        chapterTitle = _decodeTextFrame(bytes, subStart, subEnd);
        break;
      }
      i = subEnd;
    }

    return LocalScannedChapter(
      title: chapterTitle ?? 'Chapter',
      startSec: startMs / 1000.0,
      endSec: endMs / 1000.0,
    );
  }
}
