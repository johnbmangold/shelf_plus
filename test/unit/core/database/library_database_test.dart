import 'package:checks/checks.dart';
import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shelf_plus/core/database/app_database.dart';

void main() {
  group('AppDatabase Library & FTS5', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase.inMemory();
    });

    tearDown(() async {
      await db.close();
    });

    test(
      'buildFtsMatchQuery sanitizes punctuation and formats prefix tokens',
      () {
        check(AppDatabase.buildFtsMatchQuery('')).equals('');
        check(AppDatabase.buildFtsMatchQuery('   ***  ')).equals('');
        check(AppDatabase.buildFtsMatchQuery('Project: Hail-Mary!'))
            .equals('"Project"* "Hail"* "Mary"*');
      },
    );

    test(
      'upserts items, indexes FTS5 across fields, and deletes cleanly',
      () async {
        await db.replaceLibraries('s1', <LibrariesCompanion>[
          LibrariesCompanion.insert(
            serverId: 's1',
            id: 'lib-1',
            name: 'Audiobooks',
            mediaType: 'book',
            lastSyncedAtMs: 1000,
          ),
        ]);

        await db.upsertLibraryItems('s1', <LibraryItemsCompanion>[
          LibraryItemsCompanion.insert(
            serverId: 's1',
            id: 'b1',
            libraryId: 'lib-1',
            title: 'Project Hail Mary',
            authors: const Value('Andy Weir'),
            narrators: const Value('Ray Porter'),
            seriesName: const Value('Cosmic Tales'),
            tagsJson: const Value('["sci-fi","space"]'),
          ),
          LibraryItemsCompanion.insert(
            serverId: 's1',
            id: 'b2',
            libraryId: 'lib-1',
            title: 'Piranesi',
            authors: const Value('Susanna Clarke'),
            narrators: const Value('Chiwetel Ejiofor'),
            tagsJson: const Value('["labyrinth"]'),
          ),
        ]);

        await db.upsertMediaProgressEntries(<MediaProgressEntriesCompanion>[
          MediaProgressEntriesCompanion.insert(
            serverId: 's1',
            libraryItemId: 'b1',
            localPositionSec: const Value(1200),
            progress: const Value(0.25),
          ),
        ]);

        await db.replaceChapters('s1', 'b1', <ChaptersCompanion>[
          ChaptersCompanion.insert(
            serverId: 's1',
            libraryItemId: 'b1',
            chapterIndex: 0,
            title: 'Chapter 1',
            startSec: 0,
            endSec: 900,
          ),
        ]);

        // Search by narrator prefix.
        final narratorMatches = await db.searchLibraryItemsFts(
          serverId: 's1',
          query: 'Port',
        );
        check(narratorMatches.length).equals(1);
        check(narratorMatches.single.item.id).equals('b1');
        check(narratorMatches.single.progress?.localPositionSec).equals(1200);

        // Search by tag with punctuation.
        final tagMatches = await db.searchLibraryItemsFts(
          serverId: 's1',
          query: 'labyr!',
        );
        check(tagMatches.length).equals(1);
        check(tagMatches.single.item.id).equals('b2');

        // Delete b1 cascades to FTS, chapters, and progress.
        await db.deleteLibraryItem('s1', 'b1');
        check(await db.searchLibraryItemsFts(serverId: 's1', query: 'Hail'))
            .isEmpty;
        check(await db.watchChapters('s1', 'b1').first).isEmpty;
      },
    );

    test('records up to 100 history jumps, upserts/deletes bookmarks, and '
        'cascades deletes', () async {
      await db.upsertLibraryItems('s1', <LibraryItemsCompanion>[
        LibraryItemsCompanion.insert(
          serverId: 's1',
          id: 'b1',
          libraryId: 'lib-1',
          title: 'Project Hail Mary',
        ),
      ]);
      for (var i = 0; i < 110; i++) {
        await db.recordPlaybackHistory(
          serverId: 's1',
          libraryItemId: 'b1',
          positionSec: i * 10.0,
          reason: 'seek',
          createdAtMs: 1000 + i,
        );
      }

      final history = await db.watchPlaybackHistory('s1', 'b1').first;
      check(history.length).equals(100);
      check(history.first.positionSec).equals(1090);
      check(history.last.positionSec).equals(100);

      await db.upsertBookmark(
        BookmarksCompanion.insert(
          serverId: 's1',
          libraryItemId: 'b1',
          timeSec: 325,
          title: 'Key Quote',
          note: const Value<String?>('Favorite passage'),
          createdAtMs: const Value<int>(5000),
        ),
      );
      var bookmarks = await db.watchBookmarks('s1', 'b1').first;
      check(bookmarks.length).equals(1);
      check(bookmarks.first.note).equals('Favorite passage');

      await db.updateLocalProgress(
        serverId: 's1',
        libraryItemId: 'b1',
        positionSec: 500,
        durationSec: 1000,
        updatedAtMs: 6000,
      );
      final withProgress = await db.watchItemsWithProgress('s1').first;
      final b1Row = withProgress
          .where((row) => row.item.id == 'b1')
          .firstOrNull;
      check(b1Row?.progress?.localPositionSec).equals(500);
      check(b1Row?.progress?.syncState).equals('pendingPush');

      await db.deleteBookmark('s1', 'b1', 325);
      bookmarks = await db.watchBookmarks('s1', 'b1').first;
      check(bookmarks).isEmpty;

      await db.deleteLibraryItem('s1', 'b1');
      final remainingHistory = await db.watchPlaybackHistory('s1', 'b1').first;
      check(remainingHistory).isEmpty;
    });

    test('persists preferences, download tasks/tracks, sync mutations, and '
        'preserves bookmark notes across server sync', () async {
      await db.upsertLibraryItems('s1', <LibraryItemsCompanion>[
        LibraryItemsCompanion.insert(
          serverId: 's1',
          id: 'b1',
          libraryId: 'lib-1',
          title: 'Project Hail Mary',
        ),
      ]);

      await db.setPreference('downloads_wifi_only', 'false');
      check(await db.getPreference('downloads_wifi_only')).equals('false');

      // Bookmark note survives replaceBookmarksForServer.
      await db.upsertBookmark(
        BookmarksCompanion.insert(
          serverId: 's1',
          libraryItemId: 'b1',
          timeSec: 120,
          title: 'Launch',
          note: const Value<String?>('Local annotation'),
        ),
      );
      await db.replaceBookmarksForServer('s1', <BookmarksCompanion>[
        BookmarksCompanion.insert(
          serverId: 's1',
          libraryItemId: 'b1',
          timeSec: 120,
          title: 'Launch',
        ),
      ]);
      final preserved = await db.watchBookmarks('s1', 'b1').first;
      check(preserved.length).equals(1);
      check(preserved.first.note).equals('Local annotation');

      // Download task, tracks, & pending mutations cascade-delete cleanly.
      await db.upsertDownloadTask(
        DownloadTasksCompanion.insert(
          serverId: 's1',
          libraryItemId: 'b1',
          status: 'downloading',
          createdAtMs: 100,
          updatedAtMs: 200,
        ),
      );
      await db.replaceDownloadedTracks('s1', 'b1', <DownloadedTracksCompanion>[
        DownloadedTracksCompanion.insert(
          serverId: 's1',
          libraryItemId: 'b1',
          trackIndex: 0,
          ino: 'ino-1',
          title: 'Part 1',
          contentUrl: '/api/items/b1/file/ino-1',
          localPath: '/tmp/part1.m4b',
        ),
      ]);
      await db.enqueueSyncMutation(
        serverId: 's1',
        libraryItemId: 'b1',
        mutationType: 'progress',
        payloadJson: '{"currentTimeSec":250}',
        createdAtMs: 300,
      );
      check((await db.watchDownloadedBooks('s1').first).length).equals(1);
      check((await db.getDownloadedTracks('s1', 'b1')).length).equals(1);
      check((await db.getPendingSyncMutations('s1')).length).equals(1);

      await db.deleteLibraryItem('s1', 'b1');
      check(await db.getDownloadTask('s1', 'b1')).isNull;
      check(await db.getDownloadedTracks('s1', 'b1')).isEmpty;
      check(await db.getPendingSyncMutations('s1')).isEmpty;
    });

    test('updateLocalProgress preserves ratio when durationSec is 0, '
        'replaceBookmarksForServer honors pending mutations, and deleteServer '
        'cascades all tables', () async {
      await db.saveActiveServer(
        ServerProfilesCompanion.insert(
          id: 's1',
          baseUrl: 'https://abs.example',
          displayName: 'ABS',
          username: 'reader',
          userId: 'u1',
          lastConnectedAt: DateTime.utc(2026),
        ),
      );
      await db.upsertLibraryItems('s1', <LibraryItemsCompanion>[
        LibraryItemsCompanion.insert(
          serverId: 's1',
          id: 'b1',
          libraryId: 'lib1',
          title: 'Foundation',
          durationSec: const Value<double>(1000),
        ),
      ]);
      await db.updateLocalProgress(
        serverId: 's1',
        libraryItemId: 'b1',
        positionSec: 500,
        durationSec: 1000,
        updatedAtMs: 100,
      );
      await db.updateLocalProgress(
        serverId: 's1',
        libraryItemId: 'b1',
        positionSec: 750,
        durationSec: 0,
        updatedAtMs: 200,
      );
      final progress = await db.getMediaProgress('s1', 'b1');
      check(progress?.durationSec).equals(1000);
      check(progress?.progress).equals(0.75);

      // Pending offline bookmarkCreate & bookmarkDelete are preserved.
      await db.upsertBookmark(
        BookmarksCompanion.insert(
          serverId: 's1',
          libraryItemId: 'b1',
          timeSec: 42,
          title: 'Offline Note',
          note: const Value<String?>('Keep me'),
        ),
      );
      await db.enqueueSyncMutation(
        serverId: 's1',
        libraryItemId: 'b1',
        mutationType: 'bookmarkCreate',
        payloadJson: '{"timeSec":42,"title":"Offline Note"}',
        createdAtMs: 201,
      );
      await db.enqueueSyncMutation(
        serverId: 's1',
        libraryItemId: 'b1',
        mutationType: 'bookmarkDelete',
        payloadJson: '{"timeSec":99}',
        createdAtMs: 202,
      );
      await db.replaceBookmarksForServer('s1', <BookmarksCompanion>[
        BookmarksCompanion.insert(
          serverId: 's1',
          libraryItemId: 'b1',
          timeSec: 99,
          title: 'Deleted Offline',
        ),
      ]);
      final bms = await db.watchBookmarks('s1', 'b1').first;
      check(bms.length).equals(1);
      check(bms.first.timeSec).equals(42);
      check(bms.first.note).equals('Keep me');

      // deleteServer removes all server-scoped rows including FTS5.
      await db.deleteServer('s1');
      check(await db.getActiveServer()).isNull;
      check(await db.getMediaProgress('s1', 'b1')).isNull;
      check(await db.searchLibraryItemsFts(serverId: 's1', query: 'Foundation'))
          .isEmpty;
      check(await db.getPendingSyncMutations('s1')).isEmpty;
    });

    test('pruneLibraryItemsNotIn and pruneOrphanedLibrariesData remove stale '
        'items, FTS5 rows, and collections', () async {
      await db.upsertLibraryItems('s1', <LibraryItemsCompanion>[
        LibraryItemsCompanion.insert(
          serverId: 's1',
          id: 'b1',
          libraryId: 'lib-1',
          title: 'Keep Book',
        ),
        LibraryItemsCompanion.insert(
          serverId: 's1',
          id: 'b2',
          libraryId: 'lib-1',
          title: 'Deleted Book',
        ),
        LibraryItemsCompanion.insert(
          serverId: 's1',
          id: 'b3',
          libraryId: 'lib-2',
          title: 'Orphan Library Book',
        ),
      ]);
      await db.replaceCollections('s1', 'lib-1', <CollectionsCompanion>[
        CollectionsCompanion.insert(
          serverId: 's1',
          id: 'c1',
          libraryId: 'lib-1',
          name: 'Keep Collection',
        ),
      ]);
      await db.replaceCollections('s1', 'lib-2', <CollectionsCompanion>[
        CollectionsCompanion.insert(
          serverId: 's1',
          id: 'c2',
          libraryId: 'lib-2',
          name: 'Orphan Collection',
        ),
      ]);

      await db.pruneLibraryItemsNotIn('s1', 'lib-1', const <String>{'b1'});
      check(await db.searchLibraryItemsFts(serverId: 's1', query: 'Deleted'))
          .isEmpty;
      check(await db.searchLibraryItemsFts(serverId: 's1', query: 'Keep'))
          .isNotEmpty;

      await db.pruneOrphanedLibrariesData('s1', const <String>{'lib-1'});
      check(await db.searchLibraryItemsFts(serverId: 's1', query: 'Orphan'))
          .isEmpty;
      check(await db.watchCollections('s1', 'lib-2').first).isEmpty;
      check(await db.watchCollections('s1', 'lib-1').first).isNotEmpty;

      await db.pruneOrphanedLibrariesData('s1', const <String>{});
      check(await db.watchCollections('s1', 'lib-1').first).isEmpty;
    });

    test(
      'pruneLibraryItemsNotIn and pruneOrphanedLibrariesData remove stale '
      'items, FTS5 rows, and collections',
      () async {
        await db.upsertLibraryItems('s1', <LibraryItemsCompanion>[
          LibraryItemsCompanion.insert(
            serverId: 's1',
            id: 'b1',
            libraryId: 'lib-1',
            title: 'Keep Book',
          ),
          LibraryItemsCompanion.insert(
            serverId: 's1',
            id: 'b2',
            libraryId: 'lib-1',
            title: 'Deleted Book',
          ),
          LibraryItemsCompanion.insert(
            serverId: 's1',
            id: 'b3',
            libraryId: 'lib-2',
            title: 'Orphan Library Book',
          ),
        ]);
        await db.replaceCollections('s1', 'lib-1', <CollectionsCompanion>[
          CollectionsCompanion.insert(
            serverId: 's1',
            id: 'c1',
            libraryId: 'lib-1',
            name: 'Keep Collection',
          ),
        ]);
        await db.replaceCollections('s1', 'lib-2', <CollectionsCompanion>[
          CollectionsCompanion.insert(
            serverId: 's1',
            id: 'c2',
            libraryId: 'lib-2',
            name: 'Orphan Collection',
          ),
        ]);

        await db.pruneLibraryItemsNotIn('s1', 'lib-1', const <String>{'b1'});
        check(
          await db.searchLibraryItemsFts(serverId: 's1', query: 'Deleted'),
        ).isEmpty;
        check(
          await db.searchLibraryItemsFts(serverId: 's1', query: 'Keep'),
        ).isNotEmpty;

        await db.pruneOrphanedLibrariesData('s1', const <String>{'lib-1'});
        check(
          await db.searchLibraryItemsFts(serverId: 's1', query: 'Orphan'),
        ).isEmpty;
        check(await db.watchCollections('s1', 'lib-2').first).isEmpty;
        check(await db.watchCollections('s1', 'lib-1').first).isNotEmpty;

        await db.pruneOrphanedLibrariesData('s1', const <String>{});
        check(await db.watchCollections('s1', 'lib-1').first).isEmpty;
      },
    );
  });
}
