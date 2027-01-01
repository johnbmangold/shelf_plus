import 'package:go_router/go_router.dart';
import 'package:shelf_plus/app/app_dependencies.dart';
import 'package:shelf_plus/core/widgets/app_shell_scaffold.dart';
import 'package:shelf_plus/features/auth/presentation/auth_controller.dart';
import 'package:shelf_plus/features/auth/presentation/login_screen.dart';
import 'package:shelf_plus/features/book_detail/presentation/book_detail_screen.dart';
import 'package:shelf_plus/features/diagnostics/presentation/diagnostics_screen.dart';
import 'package:shelf_plus/features/downloads/presentation/downloads_screen.dart';
import 'package:shelf_plus/features/ebook_reader/presentation/ebook_reader_screen.dart';
import 'package:shelf_plus/features/home/presentation/home_catalog_group_screen.dart';
import 'package:shelf_plus/features/home/presentation/home_screen.dart';
import 'package:shelf_plus/features/library/presentation/library_screen.dart';
import 'package:shelf_plus/features/player/presentation/full_player_screen.dart';
import 'package:shelf_plus/features/podcasts/presentation/podcast_detail_screen.dart';
import 'package:shelf_plus/features/settings/presentation/settings_screen.dart';
import 'package:shelf_plus/features/stats/presentation/stats_screen.dart';

/// Top-level route paths for the Shelf Plus application.
abstract final class AppRoutes {
  /// Server setup and login route path.
  static const String login = '/login';

  /// Diagnostics route accessible from the login screen while signed out.
  static const String diagnostics = '/diagnostics';

  /// Home tab route path.
  static const String home = '/home';

  /// Library tab route path.
  static const String library = '/library';

  /// Downloads tab route path.
  static const String downloads = '/downloads';

  /// Settings tab route path.
  static const String settings = '/settings';

  /// Diagnostics route nested inside Settings when signed in.
  static const String settingsDiagnostics = '/settings/diagnostics';

  /// Add additional server/account route nested inside Settings.
  static const String addServer = '/settings/add-server';

  /// Book detail route pattern.
  static const String bookDetail = '/book/:itemId';

  /// Companion e-book reader route pattern.
  static const String ebookReader = '/book/:itemId/read';

  /// Podcast detail route pattern.
  static const String podcastDetail = '/podcast/:itemId';

  /// Full-screen audio player route path.
  static const String player = '/player';

  /// Listening statistics dashboard route path.
  static const String stats = '/stats';

  /// Home catalog group drill-down route pattern (`series`, `author`, `genre`).
  static const String catalogGroup = '/catalog/:kind/:name';

  /// Builds a concrete route path for opening a series, author, or genre group.
  static String catalogGroupPath(CatalogGroupKind kind, String name) =>
      '/catalog/${kind.name}/${Uri.encodeComponent(name)}';

  /// Builds a concrete route path for opening [itemId] in [BookDetailScreen].
  static String bookDetailPath(String itemId) =>
      '/book/${Uri.encodeComponent(itemId)}';

  /// Builds a concrete route path for opening [itemId] in [EbookReaderScreen].
  static String ebookReaderPath(String itemId) =>
      '/book/${Uri.encodeComponent(itemId)}/read';

  /// Builds a concrete route path for opening [itemId] in
  /// [PodcastDetailScreen].
  static String podcastDetailPath(String itemId) =>
      '/podcast/${Uri.encodeComponent(itemId)}';
}

/// Builds the application's [GoRouter] with auth redirects and a 4-branch
/// [StatefulShellRoute].
GoRouter createAppRouter({required AppDependencies dependencies}) {
  final authController = dependencies.authController;

  return GoRouter(
    initialLocation: AppRoutes.home,
    refreshListenable: authController,
    redirect: (context, state) {
      final location = state.matchedLocation;
      final isPublicRoute =
          location == AppRoutes.login || location == AppRoutes.diagnostics;

      switch (authController.status) {
        case AuthStatus.initializing:
          return null;
        case AuthStatus.unauthenticated:
          return isPublicRoute ? null : AppRoutes.login;
        case AuthStatus.authenticated:
          if (location == AppRoutes.login) {
            return AppRoutes.home;
          }
          return null;
      }
    },
    routes: <RouteBase>[
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => LoginScreen(
          authRepository: dependencies.authRepository,
          authController: authController,
          diagnosticsRoute: AppRoutes.diagnostics,
        ),
      ),
      GoRoute(
        path: AppRoutes.diagnostics,
        builder: (context, state) => DiagnosticsScreen(
          logger: dependencies.logger,
          logExporter: dependencies.logExporter,
        ),
      ),
      GoRoute(
        path: AppRoutes.bookDetail,
        builder: (context, state) {
          final itemId = state.pathParameters['itemId'] ?? '';
          return BookDetailScreen(
            itemId: itemId,
            libraryRepository: dependencies.libraryRepository,
            authController: authController,
            coverThemeExtractor: dependencies.coverThemeExtractor,
            themeController: dependencies.themeController,
            loadImageHeaders:
                dependencies.credentialsStore.loadActiveRequestHeaders,
            logger: dependencies.logger,
            playerController: dependencies.playerController,
            downloadController: dependencies.downloadController,
            listeningQueueController: dependencies.listeningQueueController,
            onOpenPlayer: () => context.push(AppRoutes.player),
            onOpenEbook: () => context.push(AppRoutes.ebookReaderPath(itemId)),
            enableNetworkImages: dependencies.enableNetworkImages,
            autoFetchDetail: dependencies.autoSyncOnStart,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.ebookReader,
        builder: (context, state) {
          final itemId = state.pathParameters['itemId'] ?? '';
          return EbookReaderScreen(
            itemId: itemId,
            libraryRepository: dependencies.libraryRepository,
            authController: authController,
            downloadService: dependencies.ebookDownloadService,
            database: dependencies.database,
            apiClient: dependencies.apiClient,
            logger: dependencies.logger,
            playerController: dependencies.playerController,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.podcastDetail,
        builder: (context, state) {
          final itemId = state.pathParameters['itemId'] ?? '';
          return PodcastDetailScreen(
            itemId: itemId,
            libraryRepository: dependencies.libraryRepository,
            authController: authController,
            downloadController: dependencies.downloadController,
            playerController: dependencies.playerController,
            playbackPreferences: dependencies.playbackPreferences,
            loadImageHeaders:
                dependencies.credentialsStore.loadActiveRequestHeaders,
            logger: dependencies.logger,
            onOpenPlayer: () => context.push(AppRoutes.player),
            enableNetworkImages: dependencies.enableNetworkImages,
            autoFetchDetail: dependencies.autoSyncOnStart,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.player,
        builder: (context, state) => FullPlayerScreen(
          playerController: dependencies.playerController,
          themeController: dependencies.themeController,
          castController: dependencies.castController,
          onOpenEbook: (itemId) =>
              context.push(AppRoutes.ebookReaderPath(itemId)),
          enableNetworkImages: dependencies.enableNetworkImages,
        ),
      ),
      GoRoute(
        path: AppRoutes.stats,
        builder: (context, state) => StatsScreen(
          apiClient: dependencies.apiClient,
          database: dependencies.database,
          authController: authController,
          bookDetailRouteBuilder: AppRoutes.bookDetailPath,
        ),
      ),
      GoRoute(
        path: AppRoutes.catalogGroup,
        builder: (context, state) {
          final kind = parseCatalogGroupKind(
            state.pathParameters['kind'] ?? '',
          );
          final name = Uri.decodeComponent(state.pathParameters['name'] ?? '');
          return HomeCatalogGroupScreen(
            kind: kind,
            groupName: name,
            libraryRepository: dependencies.libraryRepository,
            authController: authController,
            loadImageHeaders:
                dependencies.credentialsStore.loadActiveRequestHeaders,
            bookDetailRouteBuilder: AppRoutes.bookDetailPath,
            podcastDetailRouteBuilder: AppRoutes.podcastDetailPath,
            enableNetworkImages: dependencies.enableNetworkImages,
          );
        },
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AppShellScaffold(
            navigationShell: navigationShell,
            playerController: dependencies.playerController,
            serverConnectionController: dependencies.serverConnectionController,
            onOpenPlayer: () => context.push(AppRoutes.player),
            enableNetworkImages: dependencies.enableNetworkImages,
          );
        },
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.home,
                builder: (context, state) => HomeScreen(
                  libraryRepository: dependencies.libraryRepository,
                  authController: authController,
                  downloadController: dependencies.downloadController,
                  loadImageHeaders:
                      dependencies.credentialsStore.loadActiveRequestHeaders,
                  logger: dependencies.logger,
                  bookDetailRouteBuilder: AppRoutes.bookDetailPath,
                  podcastDetailRouteBuilder: AppRoutes.podcastDetailPath,
                  catalogGroupRouteBuilder: AppRoutes.catalogGroupPath,
                  downloadsRoute: AppRoutes.downloads,
                  statsRoute: AppRoutes.stats,
                  enableNetworkImages: dependencies.enableNetworkImages,
                  autoSync: dependencies.autoSyncOnStart,
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.library,
                builder: (context, state) => LibraryScreen(
                  libraryRepository: dependencies.libraryRepository,
                  authController: authController,
                  loadImageHeaders:
                      dependencies.credentialsStore.loadActiveRequestHeaders,
                  bookDetailRouteBuilder: AppRoutes.bookDetailPath,
                  podcastDetailRouteBuilder: AppRoutes.podcastDetailPath,
                  detailPaneBuilder: (context, itemId, isPodcast) => isPodcast
                      ? PodcastDetailScreen(
                          itemId: itemId,
                          libraryRepository: dependencies.libraryRepository,
                          authController: authController,
                          downloadController: dependencies.downloadController,
                          playerController: dependencies.playerController,
                          playbackPreferences: dependencies.playbackPreferences,
                          loadImageHeaders: dependencies
                              .credentialsStore
                              .loadActiveRequestHeaders,
                          logger: dependencies.logger,
                          onOpenPlayer: () => context.push(AppRoutes.player),
                          enableNetworkImages: dependencies.enableNetworkImages,
                          autoFetchDetail: dependencies.autoSyncOnStart,
                          embedded: true,
                        )
                      : BookDetailScreen(
                          itemId: itemId,
                          libraryRepository: dependencies.libraryRepository,
                          authController: authController,
                          coverThemeExtractor: dependencies.coverThemeExtractor,
                          themeController: dependencies.themeController,
                          loadImageHeaders: dependencies
                              .credentialsStore
                              .loadActiveRequestHeaders,
                          logger: dependencies.logger,
                          playerController: dependencies.playerController,
                          downloadController: dependencies.downloadController,
                          listeningQueueController:
                              dependencies.listeningQueueController,
                          onOpenPlayer: () => context.push(AppRoutes.player),
                          onOpenEbook: () =>
                              context.push(AppRoutes.ebookReaderPath(itemId)),
                          enableNetworkImages: dependencies.enableNetworkImages,
                          autoFetchDetail: dependencies.autoSyncOnStart,
                          embedded: true,
                        ),
                  localLibraryController: dependencies.localLibraryController,
                  enableNetworkImages: dependencies.enableNetworkImages,
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.downloads,
                builder: (context, state) => DownloadsScreen(
                  downloadController: dependencies.downloadController,
                  syncController: dependencies.offlineSyncController,
                  playerController: dependencies.playerController,
                  libraryRepository: dependencies.libraryRepository,
                  authController: authController,
                  loadImageHeaders:
                      dependencies.credentialsStore.loadActiveRequestHeaders,
                  onOpenPlayer: () => context.push(AppRoutes.player),
                  enableNetworkImages: dependencies.enableNetworkImages,
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.settings,
                builder: (context, state) => SettingsScreen(
                  themeController: dependencies.themeController,
                  flavorConfig: dependencies.flavorConfig,
                  authController: authController,
                  diagnosticsRoute: AppRoutes.settingsDiagnostics,
                  addServerRoute: AppRoutes.addServer,
                  playbackPreferences: dependencies.playbackPreferences,
                  downloadController: dependencies.downloadController,
                  localLibraryController: dependencies.localLibraryController,
                  cacheStorageService: dependencies.cacheStorageService,
                  serverConnectionController:
                      dependencies.serverConnectionController,
                ),
                routes: <RouteBase>[
                  GoRoute(
                    path: 'diagnostics',
                    builder: (context, state) => DiagnosticsScreen(
                      logger: dependencies.logger,
                      logExporter: dependencies.logExporter,
                    ),
                  ),
                  GoRoute(
                    path: 'add-server',
                    builder: (context, state) => LoginScreen(
                      authRepository: dependencies.authRepository,
                      authController: authController,
                      diagnosticsRoute: AppRoutes.settingsDiagnostics,
                      isAddingServer: true,
                      onSuccess: () => context.pop(),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
}
