import 'package:checks/checks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shelf_plus/core/logging/app_logger.dart';
import 'package:shelf_plus/core/socket/abs_socket_events.dart';
import 'package:shelf_plus/core/socket/abs_socket_service.dart';

void main() {
  group('AbsSocketEventParser', () {
    test('buildEndpoint preserves subpath prefixes', () {
      final root = AbsSocketEventParser.buildEndpoint(
        'https://books.example.com/',
      );
      check(root.origin).equals('https://books.example.com');
      check(root.path).equals('/socket.io');

      final subpath = AbsSocketEventParser.buildEndpoint(
        'https://books.example.com:8443/audiobookshelf/',
      );
      check(subpath.origin).equals('https://books.example.com:8443');
      check(subpath.path).equals('/audiobookshelf/socket.io');
    });

    test('suppresses self-originated user_item_progress_updated events', () {
      final packet = <String, Object?>{
        'sessionId': 'self-session-1',
        'data': <String, Object?>{
          'libraryItemId': 'item-1',
          'episodeId': null,
          'duration': 1000.0,
          'currentTime': 250.0,
          'progress': 0.25,
          'isFinished': false,
          'hideFromContinueListening': false,
          'lastUpdate': 1718000000000,
        },
      };

      final suppressed = AbsSocketEventParser.parse(
        'user_item_progress_updated',
        packet,
        selfSessionIds: const <String>{'self-session-1'},
      );
      check(suppressed).isNull;

      final remote = AbsSocketEventParser.parse(
        'user_item_progress_updated',
        packet,
        selfSessionIds: const <String>{'other-session'},
      );
      check(remote).isA<UserProgressUpdatedEvent>();
      check((remote! as UserProgressUpdatedEvent).progress.currentTimeSec)
          .equals(250);
    });

    test('parses library item add, update, and remove events', () {
      final itemJson = <String, Object?>{
        'id': 'item-9',
        'libraryId': 'lib-main',
        'mediaType': 'book',
        'media': <String, Object?>{
          'metadata': <String, Object?>{'title': 'Dune'},
        },
      };

      final added = AbsSocketEventParser.parse('library_item_added', itemJson);
      check(added).isA<LibraryItemAddedEvent>();

      final updated = AbsSocketEventParser.parse(
        'library_item_updated',
        itemJson,
      );
      check(updated).isA<LibraryItemUpdatedEvent>();

      final removed = AbsSocketEventParser.parse(
        'library_item_removed',
        const <String, Object?>{'id': 'item-9'},
      );
      check(removed).isA<LibraryItemRemovedEvent>();
      check((removed! as LibraryItemRemovedEvent).itemId).equals('item-9');
    });

    test('parses playlist and collection events and ignores malformed', () {
      const playlistJson = <String, Object?>{
        'id': 'pl-1',
        'libraryId': 'lib-1',
        'name': 'Favorites',
        'items': <Object?>[],
      };
      check(AbsSocketEventParser.parse('playlist_added', playlistJson))
          .isA<PlaylistUpdatedEvent>();
      check(AbsSocketEventParser.parse('playlist_updated', playlistJson))
          .isA<PlaylistUpdatedEvent>();
      final plRemoved = AbsSocketEventParser.parse(
        'playlist_removed',
        const <String, Object?>{'id': 'pl-1'},
      );
      check(plRemoved).isA<PlaylistRemovedEvent>();
      check((plRemoved! as PlaylistRemovedEvent).playlistId).equals('pl-1');

      const collectionJson = <String, Object?>{
        'id': 'col-1',
        'libraryId': 'lib-1',
        'name': 'Sci-Fi',
        'books': <Object?>[],
      };
      check(AbsSocketEventParser.parse('collection_added', collectionJson))
          .isA<CollectionUpdatedEvent>();
      check(AbsSocketEventParser.parse('collection_updated', collectionJson))
          .isA<CollectionUpdatedEvent>();
      final colRemoved = AbsSocketEventParser.parse(
        'collection_removed',
        const <String, Object?>{'id': 'col-1'},
      );
      check(colRemoved).isA<CollectionRemovedEvent>();
      check((colRemoved! as CollectionRemovedEvent).collectionId)
          .equals('col-1');

      // Malformed / unsupported payloads return null.
      check(AbsSocketEventParser.parse('unknown_event', playlistJson)).isNull;
      check(AbsSocketEventParser.parse('library_item_added', 'not-a-map'))
          .isNull;
      check(
        AbsSocketEventParser.parse(
          'library_item_removed',
          const <String, Object?>{'id': ''},
        ),
      ).isNull;
      check(
        AbsSocketEventParser.parse(
          'playlist_removed',
          const <String, Object?>{},
        ),
      ).isNull;
      check(
        AbsSocketEventParser.parse(
          'collection_removed',
          const <String, Object?>{},
        ),
      ).isNull;
      check(
        AbsSocketEventParser.parse(
          'user_item_progress_updated',
          const <String, Object?>{'data': 'bad'},
        ),
      ).isNull;
      final epProgress = AbsSocketEventParser.parse(
        'user_item_progress_updated',
        const <String, Object?>{
          'data': <String, Object?>{
            'libraryItemId': 'pod-1',
            'episodeId': 'ep-1',
            'currentTime': 42,
            'duration': 600,
          },
        },
      );
      check(epProgress).isA<UserProgressUpdatedEvent>();
      check((epProgress! as UserProgressUpdatedEvent).progress.episodeId)
          .equals('ep-1');
    });

    test(
      'SocketIoAbsService tracks self session IDs and disconnects cleanly',
      () async {
        final service =
            SocketIoAbsService(logger: AppLogger(forwardToDeveloperLog: false))
              ..registerSelfSessionId('s-1')
              ..unregisterSelfSessionId('s-1');

        check(service.isConnected).isFalse;
        check(service.connectionState)
            .equals(SocketConnectionState.disconnected);
        check(service.events).isA<Stream<AbsSocketEvent>>();
        check(service.connectionStateChanges)
            .isA<Stream<SocketConnectionState>>();
        await service.disconnect();
        service.dispose();
      },
    );
  });
}
