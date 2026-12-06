import 'package:flutter/foundation.dart';

/// Supported companion e-book formats.
enum EbookFormat {
  /// EPUB archive format.
  epub,

  /// Portable Document Format.
  pdf,

  /// Unsupported or unknown format.
  unknown,
}

/// Parses a format string (or file extension) into an [EbookFormat].
EbookFormat parseEbookFormat(String? raw) {
  final normalized = (raw ?? '').trim().toLowerCase();
  if (normalized == 'epub' || normalized.endsWith('.epub')) {
    return EbookFormat.epub;
  }
  if (normalized == 'pdf' || normalized.endsWith('.pdf')) {
    return EbookFormat.pdf;
  }
  return EbookFormat.unknown;
}

/// Visual theme presets for the companion e-book reader.
enum EbookReaderTheme {
  /// Bright paper light theme.
  light,

  /// Warm sepia/editorial paper theme.
  warmPaper,

  /// Dark charcoal theme.
  dark,

  /// True-black AMOLED theme.
  amoled,
}

/// User-configurable typography and theme preferences for the e-book reader.
@immutable
class EbookReaderSettings {
  /// Creates an [EbookReaderSettings].
  const new({
    this.fontSize = 17,
    this.lineHeight = 1.6,
    this.theme = EbookReaderTheme.light,
  });

  /// Body text font size in logical pixels (`13.0`–`26.0`).
  final double fontSize;

  /// Line height multiplier (`1.2`–`2.2`).
  final double lineHeight;

  /// Active reader color preset.
  final EbookReaderTheme theme;

  /// Returns a copy with updated fields.
  EbookReaderSettings copyWith({
    double? fontSize,
    double? lineHeight,
    EbookReaderTheme? theme,
  }) {
    return EbookReaderSettings(
      fontSize: fontSize ?? this.fontSize,
      lineHeight: lineHeight ?? this.lineHeight,
      theme: theme ?? this.theme,
    );
  }
}

/// Structural block kind parsed from an EPUB XHTML document.
enum EbookBlockKind {
  /// Top-level heading (`h1`).
  heading1,

  /// Section heading (`h2`).
  heading2,

  /// Subsection heading (`h3`–`h6`).
  heading3,

  /// Standard paragraph (`p` / `div`).
  paragraph,

  /// Block quotation (`blockquote`).
  quote,

  /// List item (`li`).
  listItem,
}

/// Styled inline text run inside an [EbookBlock].
@immutable
class EbookTextRun {
  /// Creates an [EbookTextRun].
  const new({required this.text, this.bold = false, this.italic = false});

  /// Plain text content.
  final String text;

  /// Whether this run is bold (`<b>` / `<strong>`).
  final bool bold;

  /// Whether this run is italic (`<i>` / `<em>`).
  final bool italic;
}

/// Parsed structural block inside an [EbookChapter].
@immutable
class EbookBlock {
  /// Creates an [EbookBlock].
  const new({required this.kind, required this.runs});

  /// Block element kind.
  final EbookBlockKind kind;

  /// Ordered inline styled text runs.
  final List<EbookTextRun> runs;

  /// Concatenated plain text of all runs.
  String get plainText => runs.map((r) => r.text).join();
}

/// Parsed chapter inside an [EbookDocument].
@immutable
class EbookChapter {
  /// Creates an [EbookChapter].
  const new({
    required this.index,
    required this.title,
    required this.href,
    required this.blocks,
  });

  /// Zero-based chapter index in spine order.
  final int index;

  /// Chapter title (from TOC, heading, or fallback).
  final String title;

  /// Relative spine href inside the EPUB archive.
  final String href;

  /// Parsed content blocks.
  final List<EbookBlock> blocks;
}

/// Parsed EPUB document ready for rendering.
@immutable
class EbookDocument {
  /// Creates an [EbookDocument].
  const new({
    required this.title,
    required this.author,
    required this.chapters,
  });

  /// Document title from OPF metadata.
  final String title;

  /// Primary author from OPF metadata.
  final String author;

  /// Ordered chapters in spine reading order.
  final List<EbookChapter> chapters;
}

/// Abstraction for parsing a local EPUB file into an [EbookDocument].
abstract interface class EbookDocumentParser {
  /// Parses the EPUB file at [filePath].
  Future<EbookDocument> parseEpubFile(String filePath);
}
