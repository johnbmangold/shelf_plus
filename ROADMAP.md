# Shelf Plus — Product & Engineering Roadmap

**Vision:** A native-grade Flutter audiobook client for **Android (API 24+)** and **iOS (15.0+)** that connects to [Audiobookshelf](https://www.audiobookshelf.org/) servers while elevating UI/UX polish, offline download & sync reliability, and audio player ergonomics.

- **Bundle / App IDs:** `com.shcworks.shelfplus` (prod) · `com.shcworks.shelfplus.dev` (dev)
- **Current Version:** `1.0.0+1`
- **Architecture:** Feature-First MVVM using Flutter built-ins (`ChangeNotifier`, `ValueNotifier`, `Stream`), manual constructor DI (`AppDependencies`), `go_router`, Drift SQLite + FTS5, `just_audio` + `audio_service` + `audio_session`.

**Status Legend:** `[x]` Done · `[~]` Partially Complete / Adapted · `[ ]` Planned

---

## Milestone Overview

| Phase | Target | Theme | Status |
|---|---|---|---|
| **Phase 0** | v1.0 | Project Foundation, Flavors, CI & Test Harness | `[x]` Done |
| **Phase 1** | v1.0 | Server Connection, Auth & Diagnostics | `[x]` Done |
| **Phase 2** | v1.0 | Offline-First Library, Caching & Instant Search | `[x]` Done |
| **Phase 3** | v1.0 | Upgraded Audio Player Engine & Ergonomics | `[x]` Done |
| **Phase 4** | v1.0 | Offline Downloads & Local Playback | `[x]` Done (`background_downloader` in Phase 7) |
| **Phase 5** | v1.0 | Offline Progress Sync & Conflict Resolution | `[x]` Done |
| **Phase 6** | v1.0 | Hardening, Accessibility, Localization & Release Prep | `[~]` Core done (v1.0 in Play review); iOS release in Phase 12 |
| **Phase 7** | v1.1 | Android Production Release, Native Background Transfers & Settings Polish | `[~]` Engineering done; Play v1.1 rollout & live QA pending |
| **Phase 8** | v1.2 | Hands-Free & OS Ecosystem Integrations (CarPlay, Android Auto, Widgets, Cast) | `[x]` Done (iOS signing/entitlements in Phase 12) |
| **Phase 9** | v1.3 | Multi-Server, OIDC/SSO & Power-User Library Features | `[x]` Done |
| **Phase 10** | v2.0 | Expanded Media Types (Podcasts, E-books) & Standalone Local Mode | `[x]` Done |
| **Phase 11** | v2.1 | Audio DSP, iOS Feature Parity & Adaptive Form Factors | `[x]` Done |
| **Phase 12** | TBD (iOS Release) | iOS Signing, TestFlight & App Store Release | `[ ]` Planned |

---

## v1.0 Foundation & Core Product (Original Plan — Phases 0–6)

### Phase 0 — Project Foundation, Flavors, CI & Test Harness `[x]`
- `[x]` Android (API 24+) & iOS (15.0+) Flutter project scaffold (`com.shcworks.shelfplus` / `com.shcworks.shelfplus.dev`).
- `[x]` Strict static analysis with `very_good_analysis` (`0` infos/warnings) and `dart format` (80-char lines).
- `[x]` `dev` and `prod` flavors on Android (`productFlavors`) and iOS (`xcconfig` + schemes) with `lib/main_dev.dart` and `lib/main_prod.dart`.
- `[x]` `l10n.yaml` + ARB localization setup, Editorial Material 3 theme (`System` / `Light` / `Dark` / `True-Black AMOLED`) with custom `ShelfThemeTokens`, structured redacted `AppLogger`, and 4-tab `StatefulShellRoute` (`Home`, `Library`, `Downloads`, `Settings`).
- `[x]` GitHub Actions CI (`.github/workflows/ci.yml`): format, analyze, unit/widget/golden tests, ≥85% non-generated LCOV coverage gate, Android APK builds, and iOS `--no-codesign` builds.

### Phase 1 — Server Connection, Auth & Diagnostics `[x]`
- `[x]` `Dio` HTTP client with `CustomHeadersInterceptor`, `AuthTokenRefreshInterceptor` (ABS v2.26+ `x-return-tokens: true` / `POST /auth/refresh` + legacy `user.token` fallback), and `RedactedLoggingInterceptor`.
- `[x]` Subpath-safe `AbsUrlBuilder` preserving reverse-proxy path prefixes across REST, Socket.IO, covers, and audio streams.
- `[x]` `AuthRepositoryImpl`, `ServerProfiles` Drift table (keyed by `serverId` for future multi-server), `SecureStorageService` (`flutter_secure_storage`), and `LoginScreen` with server probe & custom headers UI.
- `[x]` `DiagnosticsScreen` with live redacted log viewer and `share_plus` export.

### Phase 2 — Offline-First Library, Caching & Instant Search `[x]`
- `[x]` Drift schema: `Libraries`, `LibraryItems` (with `mediaType` discriminator), FTS5 search index, `Chapters`, `MediaProgress`, `Bookmarks`, `Collections`.
- `[x]` `LibraryRepositoryImpl` sync + foreground `AbsSocketService` (`Socket.IO`) real-time updates.
- `[x]` `HomeScreen` (Continue Listening, In Progress, Recently Added), `LibraryScreen` (Books, Series, Authors, Collections, sort/filter, instant FTS5 search), and `BookDetailScreen` with dynamic cover-art palette (`DynamicCoverThemeService`).

### Phase 3 — Upgraded Audio Player Engine & Ergonomics `[x]`
- `[x]` `AudioPlayerEngine` abstraction backed by `JustAudioPlayerEngine`, `ShelfAudioHandler` (`audio_service`), and `audio_session`.
- `[x]` `BookTimelineMapper` for unified multi-file ↔ chapter timeline scrubbing.
- `[x]` Direct-play-first session initialization (`POST /api/items/:id/play`) with automatic HLS fallback (`forceTranscode`).
- `[x]` `MiniPlayerBar` + `FullPlayerScreen` with dynamic cover theming, chapter & book scrubbers, 0.5x–3.0x speed, Android skip silence, `SmartRewindPolicy`, `SleepTimerController` (duration, end-of-chapter, fade-out, `sensors_plus` shake-to-extend), bookmarks with notes, and `PlaybackHistory` checkpoints.

### Phase 4 — Offline Downloads & Local Playback `[x]`
- `[x]` `DownloadController` & `DownloadsScreen` (queue, pause/resume/cancel, storage usage breakdown, Wi-Fi-only toggle, delete confirmation).
- `[x]` Seamless local-vs-stream playback switching when downloaded tracks are present and intact.
- `[x]` Native background transfer transport (`BackgroundDownloadTransport` backed by `background_downloader` / `URLSession` / `WorkManager`) wired as default in `AppDependencies`.

### Phase 5 — Offline Progress Sync & Conflict Resolution `[x]`
- `[x]` `LocalPlaybackSession` + `PendingSyncMutations` Drift queue and `OfflineSyncController` triggered on connectivity restoration, app resume, and playback pause/close.
- `[x]` `ProgressConflictResolver` (auto-sync single-side changes, 30s tolerance window, non-intrusive `SyncConflictSheet`, dual-position preservation in `PlaybackHistory`).
- `[x]` Socket.IO self-echo suppression (`sessionId` matching) to avoid playback stutter/rewind loops.

### Phase 6 — Hardening, Accessibility, Localization & Release Prep `[~]`
- `[x]` End-to-end `integration_test` suite against embedded `MockAbsServer` (`v1_full_journey_flow_test.dart`, `offline_sync_conflict_flow_test.dart`, `auth_and_diagnostics_flow_test.dart`).
- `[x]` Accessibility audit tests (`test/widget/accessibility/`), tolerant golden comparator, ≥85% non-generated coverage gate.
- `[x]` Release signing config, custom app icons & splash screens (Android/iOS), Play Store feature graphic (`store_assets/feature_graphic.png`), 11-language ARB localizations, `release-please` automation, and Android `internal` track CI deployment.
- `[ ]` Physical-device 60/120fps frame profiling (Android & iOS) and Google Play promotion beyond `internal` (rolled into **Phase 7**); iOS TestFlight/App Store deployment moved to **Phase 12**.

---

## Post-v1 Roadmap (Phases 7–12)

### Phase 7 — Android Production Release, Native Background Transfers & Settings Polish (`v1.1`)
- [ ] **Google Play Launch Readiness:** `v1.0` production release is currently in Google Play review; promote `v1.1` once `v1.0` clears review.
- [x] **Native Background Download Engine:** Implemented `BackgroundDownloadTransport` backed by `background_downloader` (`URLSession` on iOS, `WorkManager` on Android) forwarding custom proxy & auth headers.
- [x] **Expanded Playback & Storage Settings (`lib/features/settings/presentation/settings_screen.dart`):**
  - Configurable skip forward/backward intervals (`10s` / `15s` / `30s` / `45s` / `60s`), synced to `ShelfAudioHandler` and `FullPlayerScreen`.
  - Smart rewind-on-resume toggle and sensitivity curve (`Gentle` / `Balanced` / `Aggressive`).
  - Per-book playback speed memory (plus global default speed).
  - Auto-delete finished downloads, Wi-Fi-only toggle, downloaded storage usage, and temporary/cover cache clearing (`DirectoryCacheStorageService`).
- [~] **Real-World QA & Cleanup:**
  - [ ] Physical-device 60/120fps frame profiling on Android & iOS.
  - [ ] End-to-end verification against live ABS servers behind subpaths, Cloudflare Access, and Authentik.
  - [x] Removed pre-v1 placeholder l10n keys (`bookDetailPlaybackPhase3`, `bookDetailDownloadPhase4` in `lib/l10n/app_*.arb`).

### Phase 8 — Hands-Free & OS Ecosystem Integrations (`v1.2`) `[x]`
- [x] **Android Auto & Apple CarPlay:** Exposed `Continue Listening`, `Downloads`, and `Libraries` via shared `MediaBrowseCatalog`, `ShelfAudioHandler` media browser tree (`automotive_app_desc.xml`), and native `CarPlaySceneDelegate` templates bridged via Pigeon (`CarPlayFlutterApi`).
- [x] **Home & Lock Screen Widgets:** Pigeon-backed `HomeWidgetBridge` wired to throttled `PlayerController` updates, native Android `ShelfPlayerWidgetProvider` (`AppWidgetProvider` + `MediaButtonReceiver` transport controls), and iOS `HomeWidgetHostApiImpl` + `ShelfPlusWidget` SwiftUI views (`systemSmall`/`systemMedium`/`accessoryRectangular`/`accessoryInline`, target signing in Phase 12).
- [x] **Casting & AirPlay:** Pigeon-backed Google Cast (`CastHostApi` / `CastController` + ephemeral `LanMediaProxyServer` for local downloads & custom-header streams) and native iOS `AVRoutePickerView` AirPlay routing from `FullPlayerScreen`.
- [x] **Headset & Voice Controls:** Configurable Bluetooth/headset next/previous button action (`Skip chapter` vs. `Skip interval`) in Settings, Google Assistant `MEDIA_PLAY_FROM_SEARCH` + `shortcuts.xml` (`actions.intent.PLAY_MEDIA`), and iOS 16+ Siri `AppIntents` (`ShelfAppIntents.swift`).

### Phase 9 — Multi-Server, OIDC/SSO & Power-User Library Features (`v1.3`) `[x]`
- [x] **OIDC / SSO Authentication:** PKCE browser-based OpenID Connect login flow in `AuthRepository` for self-hosted identity providers (Authentik, Authelia, Keycloak).
- [x] **Multi-Server & Account Switcher:** Switcher UI in Settings leveraging the existing `server_id`-scoped Drift schema and `ServerProfiles.isActive`.
- [x] **Listening Queue & Auto-Play:** Up Next queue management and optional auto-play next book in a series.
- [x] **Library Write Actions & Organization:** Create/edit ABS playlists and collections, mark items finished/unfinished, and browse by Narrator.
- [x] **Listening Stats Dashboard:** Surface listening time, daily/weekly streaks, and session history from `PlaybackHistory` and ABS `/api/me/listening-stats`.

### Phase 10 — Expanded Media Types & Standalone Local Mode (`v2.0`) `[x]`
- [x] **Podcasts Support:** Leverage the `mediaType` discriminator in `LibraryItems` for podcast libraries, episode lists, auto-download latest episodes, and auto-cleanup of played episodes.
- [x] **E-Book Companion Reader:** Basic EPUB/PDF reader for ABS libraries that pair e-books with audiobooks.
- [x] **Local Device Files Mode:** Allow importing and playing local `.m4b` / `.mp3` folders with chapter/progress tracking without requiring an Audiobookshelf server.

### Phase 11 — Audio DSP, iOS Feature Parity & Adaptive Form Factors (`v2.1`) `[x]`
- [x] **iOS Skip Silence Parity:** Implement custom native `AVAudioEngine` silence-detection tap on iOS behind `AudioEngineCapabilities.supportsSkipSilence` (completing the Android/iOS parity item deferred from v1).
- [x] **Audio DSP:** Volume boost / loudness normalization and parametric or preset equalizer.
- [x] **Adaptive Tablet, Foldable & Desktop Layouts:** Responsive `NavigationRail`, split-pane Library/Book Detail, and landscape/side-by-side Player layouts.

### Phase 12 — iOS Signing, TestFlight & App Store Release (`TBD`)
- [ ] **Apple Developer & Signing Setup:** Configure Apple distribution certificates, provisioning profiles, App Store Connect API keys, and GitHub Actions repository secrets.
- [ ] **iOS Release CI:** Add signed `.ipa` build and automated TestFlight upload job to `.github/workflows/ci.yml` (replacing `--no-codesign` for release builds).
- [ ] **App Store Presence:** Create App Store Connect listing, iPhone/iPad screenshots, privacy policy & data disclosures, and background audio / CarPlay review notes.
- [ ] **Public Rollout:** Internal/external TestFlight validation followed by public App Store release.

---

## Architectural Guardrails & Key Technical Risks

Preserve these invariants across all future phases:

1. **Feature-First MVVM & Flutter Built-Ins:** Keep `domain/` pure Dart (no Flutter UI imports), use `ChangeNotifier` / `ValueNotifier` / `Stream` with manual constructor DI in `AppDependencies`, and enforce `very_good_analysis` (`0` infos/warnings) + `≥85%` non-generated test coverage.
2. **Reverse Proxy & Subpath Safety:** Every URL builder and transport (REST `Dio`, `AbsSocketService`, `BookCoverImage`, `JustAudioPlayerEngine`, and future `background_downloader` / OIDC flows) must preserve base path prefixes and attach stored custom HTTP headers.
3. **Socket.IO Feedback Loops:** Always suppress self-originated `user_item_progress_updated` events using active `sessionId` matching so progress ticks never cause playback stutter or rewind loops.
4. **Multi-File Chapter Drift:** Multi-track audiobooks can have slightly rounded track durations vs. chapter metadata; keep seek targets clamped within track bounds via `BookTimelineMapper`.
5. **iOS Background Lifecycle:** Persist playback position to Drift every few seconds and immediately on pause / `AppLifecycleState.inactive` so OS memory termination never loses listening progress.
6. **Deterministic Golden Tests:** Keep `useGoogleFonts: false` in test harnesses and verify goldens on Linux CI to avoid cross-OS font rasterization drift.
