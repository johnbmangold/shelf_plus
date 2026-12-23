import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shelf_plus/features/ebook_reader/domain/ebook_models.dart';
import 'package:shelf_plus/features/ebook_reader/domain/epub_parser.dart';

void main() {
  group('PureDartEpubParser', () {
    late Directory tempDir;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('shelf_plus_epub_');
    });

    tearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('parses metadata, NCX TOC, spine chapters, and inline runs', () async {
      final archive = Archive();

      void addText(String path, String content) {
        final bytes = utf8.encode(content);
        archive.addFile(ArchiveFile(path, bytes.length, bytes));
      }

      addText('mimetype', 'application/epub+zip');
      addText('META-INF/container.xml', '''
<?xml version="1.0" encoding="UTF-8"?>
<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
  <rootfiles>
    <rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/>
  </rootfiles>
</container>
''');
      addText('OEBPS/content.opf', '''
<?xml version="1.0" encoding="UTF-8"?>
<package xmlns="http://www.idpf.org/2007/opf" version="2.0">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
    <dc:title>Dune Companion</dc:title>
    <dc:creator>Frank Herbert</dc:creator>
  </metadata>
  <manifest>
    <item id="ncx" href="toc.ncx" media-type="application/x-dtbncx+xml"/>
    <item id="ch1" href="ch1.xhtml" media-type="application/xhtml+xml"/>
    <item id="ch2" href="ch2.xhtml" media-type="application/xhtml+xml"/>
  </manifest>
  <spine toc="ncx">
    <itemref idref="ch1"/>
    <itemref idref="ch2"/>
  </spine>
</package>
''');
      addText('OEBPS/toc.ncx', '''
<?xml version="1.0" encoding="UTF-8"?>
<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/">
  <navMap>
    <navPoint id="np1"><navLabel><text>Book One</text></navLabel><content src="ch1.xhtml"/></navPoint>
    <navPoint id="np2"><navLabel><text>Book Two</text></navLabel><content src="ch2.xhtml"/></navPoint>
  </navMap>
</ncx>
''');
      addText('OEBPS/ch1.xhtml', '''
<?xml version="1.0" encoding="UTF-8"?>
<html xmlns="http://www.w3.org/1999/xhtml">
  <body>
    <h1>Arrakis</h1>
    <p>Hello <b>bold</b> and <i>italic</i> world.</p>
    <blockquote>Fear is the mind-killer.</blockquote>
  </body>
</html>
''');
      addText('OEBPS/ch2.xhtml', '''
<?xml version="1.0" encoding="UTF-8"?>
<html xmlns="http://www.w3.org/1999/xhtml">
  <body>
    <h2>Muad'Dib</h2>
    <ul><li>First desert rule</li></ul>
  </body>
</html>
''');

      final epubFile = File(
        '${tempDir.path}${Platform.pathSeparator}sample.epub',
      )..writeAsBytesSync(ZipEncoder().encode(archive));

      const parser = PureDartEpubParser();
      final doc = await parser.parseEpubFile(epubFile.path);

      check(doc.title).equals('Dune Companion');
      check(doc.author).equals('Frank Herbert');
      check(doc.chapters).length.equals(2);
      check(doc.chapters[0].title).equals('Book One');
      check(doc.chapters[0].blocks).length.equals(3);
      check(doc.chapters[0].blocks[0].kind).equals(EbookBlockKind.heading1);
      check(doc.chapters[0].blocks[1].runs.any((r) => r.bold)).isTrue;
      check(doc.chapters[0].blocks[1].runs.any((r) => r.italic)).isTrue;
      check(doc.chapters[0].blocks[2].kind).equals(EbookBlockKind.quote);
      check(doc.chapters[1].title).equals('Book Two');
      check(doc.chapters[1].blocks.last.kind).equals(EbookBlockKind.listItem);
    });

    test('parses HTML named entities, strips style/head on malformed XHTML, '
        'and reads EPUB 3 nav TOC', () async {
      final archive = Archive();

      void addFile(String name, String content) {
        final bytes = utf8.encode(content);
        archive.addFile(ArchiveFile(name, bytes.length, bytes));
      }

      addFile('META-INF/container.xml', '''
<?xml version="1.0"?>
<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
  <rootfiles>
    <rootfile full-path="OEBPS/package.opf" media-type="application/oebps-package+xml"/>
  </rootfiles>
</container>
''');
      addFile('OEBPS/package.opf', '''
<?xml version="1.0" encoding="utf-8"?>
<package xmlns="http://www.idpf.org/2007/opf" version="3.0">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
    <dc:title>EPUB 3 Book</dc:title>
    <dc:creator>Author</dc:creator>
  </metadata>
  <manifest>
    <item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav"/>
    <item id="c1" href="c1.xhtml" media-type="application/xhtml+xml"/>
    <item id="c2" href="c2.xhtml" media-type="application/xhtml+xml"/>
  </manifest>
  <spine>
    <itemref idref="c1"/>
    <itemref idref="c2"/>
  </spine>
</package>
''');
      addFile('OEBPS/nav.xhtml', '''
<html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops">
  <body>
    <nav epub:type="toc">
      <ol>
        <li><a href="c1.xhtml">Prologue &mdash; Entities</a></li>
        <li><a href="c2.xhtml">Malformed Chapter</a></li>
      </ol>
    </nav>
  </body>
</html>
''');
      addFile('OEBPS/c1.xhtml', '''
<html xmlns="http://www.w3.org/1999/xhtml">
  <body>
    <p>Hello&nbsp;world&mdash;it&rsquo;s working&hellip;</p>
  </body>
</html>
''');
      addFile('OEBPS/c2.xhtml', '''
<html>
  <head><title>Hidden</title><style>body { color: red; }</style></head>
  <body><p>Visible text<br>after void tag</p></body>
</html>
''');

      final epubFile = File(
        '${tempDir.path}${Platform.pathSeparator}epub3.epub',
      )..writeAsBytesSync(ZipEncoder().encode(archive));

      const parser = PureDartEpubParser();
      final doc = await parser.parseEpubFile(epubFile.path);

      check(doc.chapters).length.equals(2);
      check(doc.chapters[0].title).equals('Prologue \u2014 Entities');
      final c1Text = doc.chapters[0].blocks.first.runs
          .map((r) => r.text)
          .join();
      check(c1Text).contains('\u2014');
      check(c1Text).contains('\u2019');
      check(c1Text).contains('\u2026');

      check(doc.chapters[1].title).equals('Malformed Chapter');
      final c2Text = doc.chapters[1].blocks.first.runs
          .map((r) => r.text)
          .join();
      check(c2Text).contains('Visible text');
      check(c2Text.contains('color: red')).isFalse;
      check(c2Text.contains('Hidden')).isFalse;
    });
  });
}
