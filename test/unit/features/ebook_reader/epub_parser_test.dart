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
  });
}
