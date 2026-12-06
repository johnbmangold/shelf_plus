import 'dart:io';

import 'package:checks/checks.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelf_plus/core/database/app_database.dart';
import 'package:shelf_plus/core/logging/app_logger.dart';
import 'package:shelf_plus/core/network/abs_api_client.dart';
import 'package:shelf_plus/core/network/auth_tokens.dart';
import 'package:shelf_plus/core/theme/app_theme.dart';
import 'package:shelf_plus/features/auth/domain/server_session.dart';
import 'package:shelf_plus/features/auth/presentation/auth_controller.dart';
import 'package:shelf_plus/features/ebook_reader/data/ebook_download_service.dart';
import 'package:shelf_plus/features/ebook_reader/domain/ebook_models.dart';
import 'package:shelf_plus/features/ebook_reader/presentation/ebook_reader_screen.dart';
import 'package:shelf_plus/features/library/domain/library_models.dart';
import 'package:shelf_plus/l10n/generated/app_localizations.dart';

import '../../../fakes/fake_auth_repository.dart';
import '../../../fakes/fake_library_repository.dart';

class _FakeEpubParser implements EbookDocumentParser {
  @override
  Future<EbookDocument> parseEpubFile(String filePath) async {
    return const EbookDocument(
      title: 'Dune',
      author: 'Frank Herbert',
      chapters: <EbookChapter>[
        EbookChapter(
          index: 0,
          title: 'Chapter One',
          href: 'ch1.xhtml',
          blocks: <EbookBlock>[
            EbookBlock(
              kind: EbookBlockKind.heading1,
              runs: <EbookTextRun>[EbookTextRun(text: 'Opening')],
            ),
            EbookBlock(
              kind: EbookBlockKind.paragraph,
              runs: <EbookTextRun>[
                EbookTextRun(text: 'In the week before their departure.'),
              ],
            ),
            EbookBlock(
              kind: EbookBlockKind.quote,
              runs: <EbookTextRun>[EbookTextRun(text: 'A wise quote.')],
            ),
            EbookBlock(
              kind: EbookBlockKind.listItem,
              runs: <EbookTextRun>[EbookTextRun(text: 'List item one')],
            ),
          ],
        ),
        EbookChapter(
          index: 1,
          title: 'Chapter Two',
          href: 'ch2.xhtml',
          blocks: <EbookBlock>[
            EbookBlock(
              kind: EbookBlockKind.paragraph,
              runs: <EbookTextRun>[EbookTextRun(text: 'Second chapter text.')],
            ),
          ],
        ),
      ],
    );
  }
}

void main() {
  testWidgets(
    'EbookReaderScreen renders EPUB chapters, navigates, and persists progress',
    (tester) async {
      final tempDir = Directory.systemTemp.createTempSync('shelf_plus_eb_ui_');
      addTearDown(() {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });
      final cachedFile = File(
        '${tempDir.path}${Platform.pathSeparator}book-1.epub',
      )..writeAsBytesSync(const <int>[1, 2, 3, 4]);

      final db = AppDatabase.inMemory();
      final logger = AppLogger();
      const session = ServerSession(
        serverId: 'srv-1',
        baseUrl: 'https://abs.example.com',
        displayName: 'ABS',
        userId: 'u1',
        username: 'alice',
        supportsRefreshTokens: false,
      );
      final authRepo = FakeAuthRepository(activeSession: session);
      final authController = AuthController(authRepository: authRepo);
      await authController.initialize();

      final apiClient = AbsApiClient.create(
        loadBaseUrl: () async => session.baseUrl,
        loadTokens: () async => const AuthTokens(accessToken: 'tok'),
        saveTokens: (_) async {},
        loadCustomHeaders: () async => const <String, String>{},
        onSessionExpired: () async {},
        logger: logger,
      );
      final downloadService = EbookDownloadService(
        apiClient: apiClient,
        database: db,
        getEbooksRoot: () async => tempDir,
      );

      final book = BookSummary(
        id: 'book-1',
        serverId: 'srv-1',
        libraryId: 'lib-1',
        title: 'Dune',
        authorsDisplay: 'Frank Herbert',
        authorNames: const <String>['Frank Herbert'],
        narratorsDisplay: '',
        narratorNames: const <String>[],
        seriesRefs: const <SeriesRef>[],
        genres: const <String>[],
        durationSec: 3600,
        numChapters: 2,
        hasCover: false,
        addedAtMs: 1000,
        ebookIno: 'ino-1',
        ebookFormat: 'epub',
        ebookLocalPath: cachedFile.path,
      );
      final repo = FakeLibraryRepository(books: <BookSummary>[book]);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(useGoogleFonts: false),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: EbookReaderScreen(
            itemId: 'book-1',
            libraryRepository: repo,
            authController: authController,
            downloadService: downloadService,
            database: db,
            apiClient: apiClient,
            logger: logger,
            parser: _FakeEpubParser(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      check(find.text('Chapter 1 of 2').evaluate().length).equals(1);

      // Advance to Chapter 2.
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      check(find.text('Chapter 2 of 2').evaluate().length).equals(1);

      final saved = await db.getEbookProgress('srv-1', 'book-1');
      check(saved?.ebookLocation).equals('chapter:1');

      // Go back to Chapter 1 via Previous button.
      await tester.tap(find.text('Previous'));
      await tester.pumpAndSettle();
      check(find.text('Chapter 1 of 2').evaluate().length).equals(1);

      // Open TOC drawer and jump to Chapter Two.
      await tester.tap(find.byIcon(Icons.list_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chapter Two'));
      await tester.pumpAndSettle();
      check(find.text('Chapter 2 of 2').evaluate().length).equals(1);

      // Open appearance sheet and switch themes.
      await tester.tap(find.byIcon(Icons.text_fields_rounded));
      await tester.pumpAndSettle();
      check(find.text('Reader appearance').evaluate().length).equals(1);
      await tester.tap(find.text('Paper'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('AMOLED'));
      await tester.pumpAndSettle();

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      authController.dispose();
      await db.close();
    },
  );

  testWidgets(
    'EbookReaderScreen restores saved PDF page, shows footer, and persists',
    (tester) async {
      final tempDir = Directory.systemTemp.createTempSync('shelf_plus_pdf_ui_');
      addTearDown(() {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });
      final cachedFile = File(
        '${tempDir.path}${Platform.pathSeparator}book-2.pdf',
      )..writeAsBytesSync(const <int>[37, 80, 68, 70]);

      final db = AppDatabase.inMemory();
      await db.upsertEbookProgress(
        EbookProgressEntriesCompanion.insert(
          serverId: 'srv-1',
          libraryItemId: 'book-2',
          ebookLocation: const Value<String>('page:3'),
          progress: const Value<double>(0.25),
          updatedAtMs: const Value<int>(1000),
        ),
      );

      final logger = AppLogger();
      const session = ServerSession(
        serverId: 'srv-1',
        baseUrl: 'https://abs.example.com',
        displayName: 'ABS',
        userId: 'u1',
        username: 'alice',
        supportsRefreshTokens: false,
      );
      final authRepo = FakeAuthRepository(activeSession: session);
      final authController = AuthController(authRepository: authRepo);
      await authController.initialize();

      final apiClient = AbsApiClient.create(
        loadBaseUrl: () async => session.baseUrl,
        loadTokens: () async => const AuthTokens(accessToken: 'tok'),
        saveTokens: (_) async {},
        loadCustomHeaders: () async => const <String, String>{},
        onSessionExpired: () async {},
        logger: logger,
      );
      final downloadService = EbookDownloadService(
        apiClient: apiClient,
        database: db,
        getEbooksRoot: () async => tempDir,
      );

      final book = BookSummary(
        id: 'book-2',
        serverId: 'srv-1',
        libraryId: 'lib-1',
        title: 'PDF Guide',
        authorsDisplay: 'Author',
        authorNames: const <String>['Author'],
        narratorsDisplay: '',
        narratorNames: const <String>[],
        seriesRefs: const <SeriesRef>[],
        genres: const <String>[],
        durationSec: 3600,
        numChapters: 1,
        hasCover: false,
        addedAtMs: 1000,
        ebookIno: 'ino-2',
        ebookFormat: 'pdf',
        ebookLocalPath: cachedFile.path,
      );
      final repo = FakeLibraryRepository(books: <BookSummary>[book]);

      int? receivedInitialPage;
      void Function(int page, int totalPages)? capturedOnPageChanged;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(useGoogleFonts: false),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: EbookReaderScreen(
            itemId: 'book-2',
            libraryRepository: repo,
            authController: authController,
            downloadService: downloadService,
            database: db,
            apiClient: apiClient,
            logger: logger,
            pdfViewBuilder: (context, path, initialPage, onPageChanged) {
              receivedInitialPage = initialPage;
              capturedOnPageChanged = onPageChanged;
              return const Center(child: Text('Fake PDF Canvas'));
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      check(receivedInitialPage).equals(3);
      check(find.text('Fake PDF Canvas').evaluate().length).equals(1);

      capturedOnPageChanged!(4, 12);
      await tester.pumpAndSettle();

      check(find.text('Page 4 of 12').evaluate().length).equals(1);
      final saved = await db.getEbookProgress('srv-1', 'book-2');
      check(saved?.ebookLocation).equals('page:4');
      check(saved!.progress).isCloseTo(4 / 12, 0.001);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      authController.dispose();
      await db.close();
    },
  );

  testWidgets('EbookReaderScreen shows error state when parser throws', (
    tester,
  ) async {
    final tempDir = Directory.systemTemp.createTempSync('shelf_plus_err_ui_');
    addTearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });
    final cachedFile = File('${tempDir.path}${Platform.pathSeparator}bad.epub')
      ..writeAsBytesSync(const <int>[1, 2, 3]);

    final db = AppDatabase.inMemory();
    final logger = AppLogger();
    const session = ServerSession(
      serverId: 'srv-1',
      baseUrl: 'https://abs.example.com',
      displayName: 'ABS',
      userId: 'u1',
      username: 'alice',
      supportsRefreshTokens: false,
    );
    final authController = AuthController(
      authRepository: FakeAuthRepository(activeSession: session),
    );
    await authController.initialize();
    final apiClient = AbsApiClient.create(
      loadBaseUrl: () async => session.baseUrl,
      loadTokens: () async => const AuthTokens(accessToken: 'tok'),
      saveTokens: (_) async {},
      loadCustomHeaders: () async => const <String, String>{},
      onSessionExpired: () async {},
      logger: logger,
    );
    final book = BookSummary(
      id: 'book-bad',
      serverId: 'srv-1',
      libraryId: 'lib-1',
      title: 'Broken Book',
      authorsDisplay: 'Author',
      authorNames: const <String>['Author'],
      narratorsDisplay: '',
      narratorNames: const <String>[],
      seriesRefs: const <SeriesRef>[],
      genres: const <String>[],
      durationSec: 100,
      numChapters: 1,
      hasCover: false,
      addedAtMs: 1000,
      ebookFormat: 'epub',
      ebookLocalPath: cachedFile.path,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(useGoogleFonts: false),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: EbookReaderScreen(
          itemId: 'book-bad',
          libraryRepository: FakeLibraryRepository(books: <BookSummary>[book]),
          authController: authController,
          downloadService: EbookDownloadService(
            apiClient: apiClient,
            database: db,
            getEbooksRoot: () async => tempDir,
          ),
          database: db,
          apiClient: apiClient,
          logger: logger,
          parser: _ThrowingEpubParser(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    check(find.text('Could not open e-book.').evaluate().length).equals(1);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    authController.dispose();
    await db.close();
  });
}

class _ThrowingEpubParser implements EbookDocumentParser {
  @override
  Future<EbookDocument> parseEpubFile(String filePath) {
    throw const FormatException('corrupt epub');
  }
}
