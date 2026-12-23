import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive.dart';
import 'package:shelf_plus/features/ebook_reader/domain/ebook_models.dart';
import 'package:xml/xml.dart';

/// Pure-Dart EPUB 2/3 parser backed by `archive` and `xml`.
class PureDartEpubParser implements EbookDocumentParser {
  /// Creates a [PureDartEpubParser].
  const new();

  @override
  Future<EbookDocument> parseEpubFile(String filePath) async {
    final bytes = await File(filePath).readAsBytes();
    return await Isolate.run(() => _parseEpubBytes(bytes));
  }

  static EbookDocument _parseEpubBytes(List<int> bytes) {
    const parser = PureDartEpubParser();
    final archive = ZipDecoder().decodeBytes(bytes);
    final files = <String, ArchiveFile>{
      for (final file in archive.files)
        if (file.isFile) parser._normalizePath(file.name): file,
    };

    final opfPath = parser._findOpfPath(files);
    if (opfPath == null || !files.containsKey(opfPath)) {
      throw const FormatException('Invalid EPUB: OPF package file not found.');
    }

    final opfDir = parser._dirname(opfPath);
    final opfXml = XmlDocument.parse(parser._readText(files[opfPath]!));

    final title = parser._firstElementText(opfXml, 'title') ?? 'Untitled';
    final author = parser._firstElementText(opfXml, 'creator') ?? '';

    final manifest = <String, String>{};
    String? ncxHref;
    String? navHref;
    for (final item in opfXml.descendants.whereType<XmlElement>()) {
      if (item.localName != 'item') continue;
      final id = item.getAttribute('id');
      final href = item.getAttribute('href');
      if (id == null || href == null) continue;
      final resolved = parser._joinPath(opfDir, parser._safeDecodeUri(href));
      manifest[id] = resolved;
      final mediaType = item.getAttribute('media-type') ?? '';
      final properties = (item.getAttribute('properties') ?? '').split(
        RegExp(r'\s+'),
      );
      if (properties.contains('nav')) {
        navHref ??= resolved;
      }
      if (mediaType == 'application/x-dtbncx+xml' ||
          resolved.toLowerCase().endsWith('.ncx')) {
        ncxHref = resolved;
      }
    }

    final tocTitles = <String, String>{
      if (ncxHref != null && files.containsKey(ncxHref))
        ...parser._parseNcxTitles(files[ncxHref]!, parser._dirname(ncxHref)),
      if (navHref != null && files.containsKey(navHref))
        ...parser._parseNavTitles(files[navHref]!, parser._dirname(navHref)),
    };

    final spineHrefs = <String>[];
    for (final itemref in opfXml.descendants.whereType<XmlElement>()) {
      if (itemref.localName != 'itemref') continue;
      final idref = itemref.getAttribute('idref');
      if (idref == null) continue;
      final href = manifest[idref];
      if (href != null && files.containsKey(href)) {
        spineHrefs.add(href);
      }
    }

    final chapters = <EbookChapter>[];
    for (var i = 0; i < spineHrefs.length; i++) {
      final href = spineHrefs[i];
      final rawHtml = parser._readText(files[href]!);
      final parsed = parser._parseXhtml(rawHtml);
      final chapterTitle =
          tocTitles[href] ?? parsed.headingTitle ?? 'Chapter ${i + 1}';
      chapters.add(
        EbookChapter(
          index: i,
          title: chapterTitle,
          href: href,
          blocks: parsed.blocks,
        ),
      );
    }

    return EbookDocument(
      title: title,
      author: author,
      chapters: List<EbookChapter>.unmodifiable(chapters),
    );
  }

  String? _findOpfPath(Map<String, ArchiveFile> files) {
    final container = files['META-INF/container.xml'];
    if (container != null) {
      try {
        final doc = XmlDocument.parse(_readText(container));
        for (final el in doc.descendants.whereType<XmlElement>()) {
          if (el.localName == 'rootfile') {
            final fullPath = el.getAttribute('full-path');
            if (fullPath != null && fullPath.isNotEmpty) {
              return _normalizePath(fullPath);
            }
          }
        }
      } on XmlException {
        // Fall through to .opf scan.
      }
    }
    for (final key in files.keys) {
      if (key.toLowerCase().endsWith('.opf')) return key;
    }
    return null;
  }

  Map<String, String> _parseNcxTitles(ArchiveFile file, String ncxDir) {
    final titles = <String, String>{};
    try {
      final doc = XmlDocument.parse(_readText(file));
      for (final point in doc.descendants.whereType<XmlElement>()) {
        if (point.localName != 'navPoint') continue;
        String? label;
        String? src;
        for (final child in point.descendants.whereType<XmlElement>()) {
          if (child.localName == 'text' && label == null) {
            final text = child.innerText.trim();
            if (text.isNotEmpty) label = text;
          } else if (child.localName == 'content' && src == null) {
            src = child.getAttribute('src');
          }
        }
        if (label != null && src != null && src.isNotEmpty) {
          final cleanSrc = src.split('#').first;
          final resolved = _joinPath(ncxDir, _safeDecodeUri(cleanSrc));
          titles.putIfAbsent(resolved, () => label!);
        }
      }
    } on XmlException {
      // Ignore malformed NCX.
    }
    return titles;
  }

  Map<String, String> _parseNavTitles(ArchiveFile file, String navDir) {
    final titles = <String, String>{};
    try {
      final doc = XmlDocument.parse(_normalizeHtmlEntities(_readText(file)));
      final navElements = doc.descendants
          .whereType<XmlElement>()
          .where((el) => el.localName.toLowerCase() == 'nav')
          .toList(growable: false);
      final tocNavs = navElements.where((el) {
        final epubType = el.attributes
            .where((a) => a.localName == 'type')
            .map((a) => a.value.toLowerCase())
            .join(' ');
        return epubType.split(RegExp(r'\s+')).contains('toc');
      });
      final targetNavs = tocNavs.isNotEmpty ? tocNavs : navElements;
      for (final nav in targetNavs) {
        for (final link in nav.descendants.whereType<XmlElement>()) {
          if (link.localName.toLowerCase() != 'a') continue;
          final href = link.getAttribute('href');
          final label = _collapseWhitespace(link.innerText);
          if (href == null || href.isEmpty || label.isEmpty) continue;
          final cleanHref = href.split('#').first;
          if (cleanHref.isEmpty) continue;
          final resolved = _joinPath(navDir, _safeDecodeUri(cleanHref));
          titles.putIfAbsent(resolved, () => label);
        }
      }
    } on XmlException {
      // Ignore malformed EPUB 3 nav document.
    }
    return titles;
  }

  String _safeDecodeUri(String value) {
    try {
      return Uri.decodeFull(value);
    } on Object {
      return value;
    }
  }

  static const Map<String, String> _htmlEntityReplacements = <String, String>{
    '&nbsp;': '\u00A0',
    '&mdash;': '\u2014',
    '&ndash;': '\u2013',
    '&rsquo;': '\u2019',
    '&lsquo;': '\u2018',
    '&rdquo;': '\u201D',
    '&ldquo;': '\u201C',
    '&hellip;': '\u2026',
    '&copy;': '\u00A9',
    '&trade;': '\u2122',
    '&reg;': '\u00AE',
  };

  String _normalizeHtmlEntities(String input) {
    var result = input;
    for (final entry in _htmlEntityReplacements.entries) {
      if (result.contains(entry.key)) {
        result = result.replaceAll(entry.key, entry.value);
      }
    }
    return result;
  }

  ({String? headingTitle, List<EbookBlock> blocks}) _parseXhtml(String raw) {
    final normalized = _normalizeHtmlEntities(raw);
    try {
      final doc = XmlDocument.parse(normalized);
      String? headingTitle;
      final blocks = <EbookBlock>[];

      void visit(XmlNode node) {
        if (node is! XmlElement) return;
        final tag = node.localName.toLowerCase();
        if (tag == 'head' || tag == 'script' || tag == 'style') return;

        final blockKind = switch (tag) {
          'h1' => EbookBlockKind.heading1,
          'h2' => EbookBlockKind.heading2,
          'h3' || 'h4' || 'h5' || 'h6' => EbookBlockKind.heading3,
          'p' => EbookBlockKind.paragraph,
          'blockquote' => EbookBlockKind.quote,
          'li' => EbookBlockKind.listItem,
          _ => null,
        };

        if (blockKind != null) {
          final runs = <EbookTextRun>[];
          _collectRuns(node, runs, bold: false, italic: false);
          final cleaned = _trimRuns(runs);
          if (cleaned.isNotEmpty) {
            if (headingTitle == null &&
                (blockKind == EbookBlockKind.heading1 ||
                    blockKind == EbookBlockKind.heading2)) {
              headingTitle = cleaned.map((r) => r.text).join().trim();
            }
            blocks.add(EbookBlock(kind: blockKind, runs: cleaned));
          }
          return;
        }

        node.children.forEach(visit);
      }

      visit(doc.rootElement);
      if (blocks.isEmpty) {
        final fallbackText = _collapseWhitespace(doc.rootElement.innerText);
        if (fallbackText.isNotEmpty) {
          blocks.add(
            EbookBlock(
              kind: EbookBlockKind.paragraph,
              runs: <EbookTextRun>[EbookTextRun(text: fallbackText)],
            ),
          );
        }
      }
      return (headingTitle: headingTitle, blocks: blocks);
    } on XmlException {
      final withoutMeta = normalized
          .replaceAll(
            RegExp(
              r'<head\b[^>]*>.*?</head>',
              caseSensitive: false,
              dotAll: true,
            ),
            ' ',
          )
          .replaceAll(
            RegExp(
              r'<style\b[^>]*>.*?</style>',
              caseSensitive: false,
              dotAll: true,
            ),
            ' ',
          )
          .replaceAll(
            RegExp(
              r'<script\b[^>]*>.*?</script>',
              caseSensitive: false,
              dotAll: true,
            ),
            ' ',
          );
      final stripped = _collapseWhitespace(
        withoutMeta.replaceAll(RegExp('<[^>]+>'), ' '),
      );
      return (
        headingTitle: null,
        blocks: stripped.isEmpty
            ? const <EbookBlock>[]
            : <EbookBlock>[
                EbookBlock(
                  kind: EbookBlockKind.paragraph,
                  runs: <EbookTextRun>[EbookTextRun(text: stripped)],
                ),
              ],
      );
    }
  }

  void _collectRuns(
    XmlNode node,
    List<EbookTextRun> out, {
    required bool bold,
    required bool italic,
  }) {
    if (node is XmlText) {
      final text = node.value.replaceAll(RegExp(r'\s+'), ' ');
      if (text.isNotEmpty) {
        out.add(EbookTextRun(text: text, bold: bold, italic: italic));
      }
      return;
    }
    if (node is XmlElement) {
      final tag = node.localName.toLowerCase();
      if (tag == 'br') {
        out.add(EbookTextRun(text: '\n', bold: bold, italic: italic));
        return;
      }
      final nextBold = bold || tag == 'b' || tag == 'strong';
      final nextItalic = italic || tag == 'i' || tag == 'em';
      for (final child in node.children) {
        _collectRuns(child, out, bold: nextBold, italic: nextItalic);
      }
    }
  }

  List<EbookTextRun> _trimRuns(List<EbookTextRun> runs) {
    if (runs.isEmpty) return const <EbookTextRun>[];
    final result = List<EbookTextRun>.from(runs);
    while (result.isNotEmpty && result.first.text.trim().isEmpty) {
      result.removeAt(0);
    }
    while (result.isNotEmpty && result.last.text.trim().isEmpty) {
      result.removeLast();
    }
    if (result.isEmpty) return const <EbookTextRun>[];
    result[0] = EbookTextRun(
      text: result[0].text.trimLeft(),
      bold: result[0].bold,
      italic: result[0].italic,
    );
    final lastIdx = result.length - 1;
    result[lastIdx] = EbookTextRun(
      text: result[lastIdx].text.trimRight(),
      bold: result[lastIdx].bold,
      italic: result[lastIdx].italic,
    );
    return List<EbookTextRun>.unmodifiable(result);
  }

  String? _firstElementText(XmlDocument doc, String localName) {
    for (final el in doc.descendants.whereType<XmlElement>()) {
      if (el.localName == localName) {
        final text = el.innerText.trim();
        if (text.isNotEmpty) return text;
      }
    }
    return null;
  }

  String _readText(ArchiveFile file) {
    return utf8.decode(file.content, allowMalformed: true);
  }

  String _normalizePath(String path) =>
      path.replaceAll(r'\', '/').replaceFirst(RegExp('^/+'), '');

  String _dirname(String path) {
    final idx = path.lastIndexOf('/');
    return idx < 0 ? '' : path.substring(0, idx);
  }

  String _joinPath(String dir, String relative) {
    final cleanRel = _normalizePath(relative);
    if (dir.isEmpty) return cleanRel;
    final parts = <String>[...dir.split('/'), ...cleanRel.split('/')];
    final resolved = <String>[];
    for (final part in parts) {
      if (part.isEmpty || part == '.') continue;
      if (part == '..') {
        if (resolved.isNotEmpty) resolved.removeLast();
      } else {
        resolved.add(part);
      }
    }
    return resolved.join('/');
  }

  String _collapseWhitespace(String input) =>
      input.replaceAll(RegExp(r'\s+'), ' ').trim();
}
