// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Shelf Plus';

  @override
  String get navHome => 'Home';

  @override
  String get navLibrary => 'Library';

  @override
  String get navDownloads => 'Downloads';

  @override
  String get navSettings => 'Settings';

  @override
  String get homeEmptyTitle => 'Your listening shelf';

  @override
  String get homeEmptySubtitle =>
      'Pull down to sync your Audiobookshelf library and start listening.';

  @override
  String get homeContinueListening => 'Continue listening';

  @override
  String get homeInProgress => 'In progress';

  @override
  String get homeRecentlyAdded => 'Recently added';

  @override
  String get homeDownloaded => 'Downloaded';

  @override
  String get homeRecentSeries => 'Recent series';

  @override
  String get homeGenres => 'Browse by genre';

  @override
  String get homeAuthors => 'Authors';

  @override
  String get homeSeeAll => 'See all';

  @override
  String get homeOfflineBanner => 'Offline — showing cached library';

  @override
  String get homeSyncTooltip => 'Sync library';

  @override
  String bookTimeLeft(String time) {
    return '$time left';
  }

  @override
  String get bookFinished => 'Finished';

  @override
  String get libraryEmptyTitle => 'Library browser';

  @override
  String get libraryEmptySubtitle =>
      'Sync your Audiobookshelf server to browse books, series, authors, and collections.';

  @override
  String get librarySearchHint => 'Search titles, authors, narrators, series…';

  @override
  String get libraryTabBooks => 'Books';

  @override
  String get libraryTabSeries => 'Series';

  @override
  String get libraryTabAuthors => 'Authors';

  @override
  String get libraryTabCollections => 'Collections';

  @override
  String get librarySortAndFilter => 'Sort & Filter';

  @override
  String get librarySortLabel => 'Sort by';

  @override
  String get libraryFilterLabel => 'Filter';

  @override
  String get librarySortTitleAsc => 'Title A–Z';

  @override
  String get librarySortAuthorAsc => 'Author A–Z';

  @override
  String get librarySortAddedDesc => 'Recently added';

  @override
  String get librarySortDurationDesc => 'Longest first';

  @override
  String get libraryFilterAll => 'All';

  @override
  String get libraryFilterInProgress => 'In progress';

  @override
  String get libraryFilterFinished => 'Finished';

  @override
  String get libraryFilterNotStarted => 'Not started';

  @override
  String libraryBookCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count books',
      one: '1 book',
    );
    return '$_temp0';
  }

  @override
  String get libraryNoMatches => 'No matching books';

  @override
  String get libraryNoGroups => 'Nothing here yet';

  @override
  String get libraryClearSearchTooltip => 'Clear search';

  @override
  String get bookDetailOverviewTab => 'Overview';

  @override
  String get bookDetailChaptersTab => 'Chapters';

  @override
  String get bookDetailBookmarksTab => 'Bookmarks';

  @override
  String bookDetailNarratedBy(String narrators) {
    return 'Narrated by $narrators';
  }

  @override
  String get bookDetailPlay => 'Play';

  @override
  String get bookDetailResume => 'Resume';

  @override
  String get bookDetailDownload => 'Download';

  @override
  String get bookDetailNoChapters => 'No chapters available';

  @override
  String get bookDetailNoBookmarks => 'No bookmarks yet';

  @override
  String get bookDetailNoDescription =>
      'No synopsis available for this audiobook.';

  @override
  String get bookDetailReadMore => 'Read more';

  @override
  String get bookDetailShowLess => 'Show less';

  @override
  String get bookDetailPublisherLabel => 'Publisher';

  @override
  String get bookDetailPublishedLabel => 'Published';

  @override
  String get bookDetailGenresLabel => 'Genres';

  @override
  String get bookDetailSeriesLabel => 'Series';

  @override
  String get bookDetailNotFound => 'Book not found in local cache.';

  @override
  String get downloadsEmptyTitle => 'Offline downloads';

  @override
  String get downloadsEmptySubtitle =>
      'Background transfers and downloaded audiobooks will appear here.';

  @override
  String get miniPlayerIdleTitle => 'Nothing playing';

  @override
  String get miniPlayerIdleSubtitle => 'Choose a book to start listening';

  @override
  String get settingsAppearance => 'Appearance';

  @override
  String get settingsThemeLabel => 'Theme';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get themeAmoled => 'AMOLED';

  @override
  String get settingsEnvironment => 'Environment';

  @override
  String get settingsFlavorLabel => 'Flavor';

  @override
  String get settingsBundleIdLabel => 'Application ID';

  @override
  String get settingsServerSection => 'Server & Account';

  @override
  String get settingsSignOut => 'Sign out';

  @override
  String get settingsSignOutTitle => 'Sign out of server?';

  @override
  String get settingsSignOutBody =>
      'Stored credentials and custom proxy headers for this server will be removed from this device.';

  @override
  String get settingsCancel => 'Cancel';

  @override
  String get settingsDiagnosticsTitle => 'Diagnostics';

  @override
  String get settingsDiagnosticsSubtitle => 'Inspect and export redacted logs';

  @override
  String settingsVersionPrefix(String version) {
    return 'Server v$version';
  }

  @override
  String get loginTitle => 'Connect to Audiobookshelf';

  @override
  String get loginSubtitle =>
      'Enter your server URL and account credentials. Subpaths and reverse-proxy headers are supported.';

  @override
  String get loginServerUrlLabel => 'Server URL';

  @override
  String get loginServerUrlHint => 'https://books.example.com';

  @override
  String get loginServerUrlRequired =>
      'Enter a valid http:// or https:// server URL.';

  @override
  String get loginTestConnection => 'Test connection';

  @override
  String get loginTestingConnection => 'Testing…';

  @override
  String loginConnectedBadge(String version) {
    return 'Connected ($version)';
  }

  @override
  String get loginConnectedNoVersion => 'Server reachable';

  @override
  String get loginCustomHeadersTitle => 'Custom HTTP headers';

  @override
  String get loginCustomHeadersSubtitle =>
      'Optional headers for Cloudflare Access or reverse proxies';

  @override
  String get loginAddHeader => 'Add header';

  @override
  String get loginHeaderNameLabel => 'Header name';

  @override
  String get loginHeaderValueLabel => 'Header value';

  @override
  String get loginRemoveHeaderTooltip => 'Remove header';

  @override
  String get loginUsernameLabel => 'Username';

  @override
  String get loginUsernameRequired => 'Enter your username.';

  @override
  String get loginPasswordLabel => 'Password';

  @override
  String get loginPasswordRequired => 'Enter your password.';

  @override
  String get loginTogglePasswordTooltip => 'Toggle password visibility';

  @override
  String get loginSignIn => 'Sign in';

  @override
  String get loginSigningIn => 'Signing in…';

  @override
  String get loginViewDiagnostics => 'View diagnostic logs';

  @override
  String get loginSessionExpiredNotice =>
      'Your session expired. Sign in again to reconnect.';

  @override
  String get authErrorInvalidUrl =>
      'The server URL is invalid. Include http:// or https://.';

  @override
  String get authErrorUnreachable =>
      'Could not reach the server. Check the URL and your network connection.';

  @override
  String get authErrorTimeout =>
      'Connection timed out while waiting for the server.';

  @override
  String get authErrorTls =>
      'TLS certificate check failed. Verify your server\'s HTTPS certificate.';

  @override
  String get authErrorProxyAuth =>
      'Access was blocked by a proxy or gateway. Check your custom HTTP headers.';

  @override
  String get authErrorCredentials => 'Invalid username or password.';

  @override
  String get authErrorInvalidResponse =>
      'The server did not return a valid Audiobookshelf response.';

  @override
  String get authErrorUnknown =>
      'Something went wrong while contacting the server.';

  @override
  String get diagnosticsTitle => 'Diagnostics';

  @override
  String get diagnosticsFilterAll => 'All';

  @override
  String get diagnosticsFilterInfo => 'Info+';

  @override
  String get diagnosticsFilterWarning => 'Warnings+';

  @override
  String get diagnosticsFilterError => 'Errors';

  @override
  String get diagnosticsExportTooltip => 'Export logs';

  @override
  String get diagnosticsClearTooltip => 'Clear logs';

  @override
  String get diagnosticsEmpty => 'No diagnostic logs matching this filter.';

  @override
  String get diagnosticsExportEmpty => 'There are no logs to export yet.';

  @override
  String get diagnosticsExportFailed => 'Could not export diagnostic logs.';

  @override
  String get playerTitle => 'Now Playing';

  @override
  String get playerNoActiveBook => 'Nothing playing right now';

  @override
  String get playerNoActiveBookBody =>
      'Select any audiobook from your library to begin listening.';

  @override
  String get playerPlay => 'Play';

  @override
  String get playerPause => 'Pause';

  @override
  String playerRewindSeconds(int seconds) {
    return 'Rewind ${seconds}s';
  }

  @override
  String playerForwardSeconds(int seconds) {
    return 'Forward ${seconds}s';
  }

  @override
  String get playerPreviousChapter => 'Previous chapter';

  @override
  String get playerNextChapter => 'Next chapter';

  @override
  String get playerScrubChapter => 'Chapter';

  @override
  String get playerScrubBook => 'Full Book';

  @override
  String playerSpeedLabel(String speed) {
    return '${speed}x';
  }

  @override
  String get playerSpeedSheetTitle => 'Playback speed';

  @override
  String get playerSkipSilenceLabel => 'Skip silence';

  @override
  String get playerSkipSilenceSubtitle =>
      'Trim extended pauses between narration';

  @override
  String get playerSleepTimerLabel => 'Sleep timer';

  @override
  String get playerSleepOff => 'Off';

  @override
  String get playerSleepEndOfChapter => 'End of chapter';

  @override
  String playerSleepMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String playerSleepGraceHint(int minutes) {
    return 'Shake phone to extend +$minutes min';
  }

  @override
  String get playerChaptersLabel => 'Chapters';

  @override
  String get playerBookmarksLabel => 'Bookmarks';

  @override
  String get playerAddBookmark => 'Add bookmark';

  @override
  String get playerBookmarkTitleLabel => 'Bookmark title';

  @override
  String get playerBookmarkNoteLabel => 'Note (optional)';

  @override
  String get playerSaveBookmark => 'Save bookmark';

  @override
  String get playerNoBookmarks => 'No bookmarks saved for this book yet.';

  @override
  String get playerHistoryLabel => 'History';

  @override
  String get playerNoHistory => 'No playback jumps recorded yet.';

  @override
  String playerSmartRewindApplied(int seconds) {
    return 'Rewound ${seconds}s on resume';
  }

  @override
  String get playerStreamDirect => 'Direct Stream';

  @override
  String get playerStreamHls => 'HLS Transcode';

  @override
  String get playerBuffering => 'Buffering…';

  @override
  String get playerPlaybackError => 'Could not start audio playback.';

  @override
  String get playerHistoryReasonPlay => 'Started';

  @override
  String get playerHistoryReasonSeek => 'Scrubbed';

  @override
  String get playerHistoryReasonChapter => 'Chapter';

  @override
  String get playerHistoryReasonPause => 'Paused';

  @override
  String get playerHistoryReasonRewind => 'Smart rewind';

  @override
  String get playerHistoryReasonBookmark => 'Bookmark';

  @override
  String get playerStreamLocal => 'Downloaded';

  @override
  String downloadsStorageUsed(String size) {
    return '$size used on device';
  }

  @override
  String get downloadsWifiOnlyTitle => 'Download on Wi-Fi only';

  @override
  String get downloadsWifiOnlySubtitle =>
      'Pause transfers automatically on cellular networks';

  @override
  String get downloadsAutoDeleteTitle => 'Auto-delete finished books';

  @override
  String get downloadsAutoDeleteSubtitle =>
      'Remove downloaded files once an audiobook is finished';

  @override
  String get downloadsClearAll => 'Clear all';

  @override
  String get downloadsStatusQueued => 'Queued';

  @override
  String get downloadsStatusDownloading => 'Downloading';

  @override
  String get downloadsStatusPaused => 'Paused';

  @override
  String get downloadsStatusCompleted => 'Downloaded';

  @override
  String get downloadsStatusFailed => 'Failed';

  @override
  String get downloadsWaitingForWifi => 'Waiting for Wi-Fi';

  @override
  String get downloadsPause => 'Pause';

  @override
  String get downloadsResume => 'Resume';

  @override
  String get downloadsRetry => 'Retry';

  @override
  String get downloadsDelete => 'Delete';

  @override
  String get downloadsDeleteTitle => 'Remove offline files?';

  @override
  String get downloadsDeleteBody =>
      'This deletes downloaded audio from this device without affecting your Audiobookshelf server.';

  @override
  String get downloadsCancel => 'Cancel';

  @override
  String syncPendingBadge(int count) {
    return '$count pending sync';
  }

  @override
  String get syncNow => 'Sync now';

  @override
  String get syncConflictBannerTitle => 'Progress conflict detected';

  @override
  String syncConflictBannerSubtitle(int count) {
    return '$count audiobook(s) have newer progress on both this device and the server.';
  }

  @override
  String get syncConflictResolve => 'Resolve';

  @override
  String get syncConflictSheetTitle => 'Choose listening position';

  @override
  String get syncConflictDeviceLabel => 'This device';

  @override
  String get syncConflictServerLabel => 'Server';

  @override
  String get syncConflictKeepDevice => 'Keep device position';

  @override
  String get syncConflictUseServer => 'Use server position';

  @override
  String get settingsPlaybackSection => 'Playback';

  @override
  String get settingsSkipBackward => 'Skip backward interval';

  @override
  String get settingsSkipForward => 'Skip forward interval';

  @override
  String settingsSecondsShort(int seconds) {
    return '${seconds}s';
  }

  @override
  String get settingsDefaultSpeed => 'Default playback speed';

  @override
  String get settingsRememberSpeedPerBook => 'Remember speed per book';

  @override
  String get settingsRememberSpeedPerBookSubtitle =>
      'Restore each audiobook\'s last used speed when resuming';

  @override
  String get settingsSmartRewind => 'Smart rewind on resume';

  @override
  String get settingsSmartRewindSubtitle =>
      'Automatically rewind slightly after longer pauses';

  @override
  String get settingsSmartRewindSensitivity => 'Smart rewind sensitivity';

  @override
  String get settingsSensitivityGentle => 'Gentle';

  @override
  String get settingsSensitivityBalanced => 'Balanced';

  @override
  String get settingsSensitivityAggressive => 'Aggressive';

  @override
  String get settingsStorageSection => 'Storage & Downloads';

  @override
  String get settingsDownloadsStorageTitle => 'Downloaded audiobooks';

  @override
  String get settingsClearCacheTitle => 'Temporary & cover cache';

  @override
  String settingsClearCacheSubtitle(String size) {
    return '$size cached on device';
  }

  @override
  String get settingsClearCacheAction => 'Clear';

  @override
  String get settingsCacheCleared => 'Cache cleared';

  @override
  String get settingsHeadsetSkipAction => 'Headset next/previous button';

  @override
  String get settingsHeadsetSkipActionChapter => 'Skip chapter';

  @override
  String get settingsHeadsetSkipActionInterval => 'Skip interval';

  @override
  String get playerCastTooltip => 'Cast';

  @override
  String get playerAirPlayTooltip => 'AirPlay';

  @override
  String playerCastingTo(String device) {
    return 'Casting to $device';
  }

  @override
  String get playerDisconnectCast => 'Disconnect';

  @override
  String get settingsAddServer => 'Add server or account';

  @override
  String get settingsSavedServers => 'Saved servers';

  @override
  String get settingsActiveBadge => 'Active';

  @override
  String get settingsRemoveServerTitle => 'Remove server account?';

  @override
  String settingsRemoveServerBody(String name, String username) {
    return 'Removes $name ($username) and clears its stored credentials from this device.';
  }

  @override
  String get settingsRemoveServerAction => 'Remove';

  @override
  String settingsSwitchedServer(String name) {
    return 'Switched to $name';
  }

  @override
  String get serverStatusConnected => 'Connected';

  @override
  String serverStatusConnectedTo(String server) {
    return 'Connected to $server';
  }

  @override
  String get serverStatusConnecting => 'Connecting to server…';

  @override
  String get serverStatusDisconnected => 'Disconnected from server';

  @override
  String get serverStatusOffline => 'Offline — disconnected from server';

  @override
  String get serverStatusRetry => 'Retry';

  @override
  String get loginWithSso => 'Sign in with SSO';

  @override
  String loginOidcRedirectHint(String uri) {
    return 'Allowed mobile redirect URI: $uri';
  }

  @override
  String get settingsAutoPlayNextInSeries => 'Auto-play next book in series';

  @override
  String get settingsAutoPlayNextInSeriesSubtitle =>
      'Automatically start the next unfinished book in the series when the queue is empty.';

  @override
  String get queueTitle => 'Up Next';

  @override
  String get queueClear => 'Clear';

  @override
  String get queueEmptyTitle => 'Your queue is empty';

  @override
  String get queueEmptySubtitle =>
      'Add books from Book Details to play them next.';

  @override
  String get queueAutoPlayNextLabel => 'Auto-play next in series';

  @override
  String get queueRemoveTooltip => 'Remove from queue';

  @override
  String get queuePlayNext => 'Play Next';

  @override
  String get queueAddToQueue => 'Add to Queue';

  @override
  String get queueAddedNext => 'Added to play next';

  @override
  String get queueAddedLast => 'Added to queue';

  @override
  String get libraryTabNarrators => 'Narrators';

  @override
  String get libraryTabPlaylists => 'Playlists';

  @override
  String get libraryNewPlaylist => 'New Playlist';

  @override
  String get libraryNewCollection => 'New Collection';

  @override
  String get libraryCreatePlaylistTitle => 'Create Playlist';

  @override
  String get libraryCreateCollectionTitle => 'Create Collection';

  @override
  String get libraryNameLabel => 'Name';

  @override
  String get libraryCreateAction => 'Create';

  @override
  String get libraryRenameAction => 'Rename';

  @override
  String get librarySaveAction => 'Save';

  @override
  String get libraryDeleteAction => 'Delete';

  @override
  String get bookDetailMarkFinished => 'Mark as Finished';

  @override
  String get bookDetailMarkUnfinished => 'Mark as Unfinished';

  @override
  String get bookDetailMarkedFinished => 'Marked as finished';

  @override
  String get bookDetailMarkedUnfinished => 'Marked as unfinished';

  @override
  String get bookDetailAddToPlaylistOrCollection =>
      'Add to Playlist / Collection';

  @override
  String get statsTitle => 'Listening Stats';

  @override
  String get statsOfflineNotice =>
      'Showing local listening activity while offline.';

  @override
  String get statsTotalTime => 'Total Time';

  @override
  String get statsToday => 'Today';

  @override
  String get statsCurrentStreak => 'Current Streak';

  @override
  String get statsBooksFinished => 'Books Finished';

  @override
  String statsDaysCount(int count) {
    return '${count}d';
  }

  @override
  String statsLongestStreak(int count) {
    return 'Best: ${count}d';
  }

  @override
  String get statsActivityTitle => 'Listening Activity';

  @override
  String get statsRange7Days => '7d';

  @override
  String get statsRange30Days => '30d';

  @override
  String get statsRecentSessions => 'Recent Sessions';

  @override
  String get statsNoSessions => 'No recent listening sessions yet.';

  @override
  String get settingsPodcastsSection => 'Podcasts';

  @override
  String get settingsPodcastAutoDownload => 'Auto-download latest episodes';

  @override
  String get settingsPodcastAutoDownloadOff => 'Off';

  @override
  String settingsPodcastAutoDownloadCount(int count) {
    return 'Latest $count';
  }

  @override
  String get settingsPodcastAutoDeletePlayed => 'Auto-delete played episodes';

  @override
  String get settingsPodcastAutoDeletePlayedSubtitle =>
      'Remove downloaded episode files once marked played';

  @override
  String podcastEpisodesCount(int count) {
    return '$count episodes';
  }

  @override
  String get podcastFilterAll => 'All';

  @override
  String get podcastFilterUnplayed => 'Unplayed';

  @override
  String get podcastFilterInProgress => 'In progress';

  @override
  String get podcastFilterDownloaded => 'Downloaded';

  @override
  String get podcastSortNewest => 'Newest';

  @override
  String get podcastSortOldest => 'Oldest';

  @override
  String get podcastNoEpisodes => 'No episodes match this filter.';

  @override
  String get podcastSettingsTitle => 'Podcast settings';

  @override
  String get podcastSettingsUseGlobal => 'Use global setting';

  @override
  String get podcastMarkPlayed => 'Mark as played';

  @override
  String get podcastMarkUnplayed => 'Mark as unplayed';

  @override
  String get podcastShowsTab => 'Shows';

  @override
  String get bookDetailReadEbook => 'Read E-Book';

  @override
  String get ebookReaderTitle => 'E-Book Reader';

  @override
  String get ebookReaderDownloading => 'Downloading e-book…';

  @override
  String get ebookReaderError => 'Could not open e-book.';

  @override
  String get ebookReaderTocTitle => 'Table of contents';

  @override
  String get ebookReaderAppearanceTitle => 'Reader appearance';

  @override
  String get ebookReaderFontSize => 'Font size';

  @override
  String get ebookReaderLineHeight => 'Line spacing';

  @override
  String get ebookReaderThemeLight => 'Light';

  @override
  String get ebookReaderThemePaper => 'Paper';

  @override
  String get ebookReaderThemeDark => 'Dark';

  @override
  String get ebookReaderThemeAmoled => 'AMOLED';

  @override
  String ebookReaderChapterProgress(int current, int total) {
    return 'Chapter $current of $total';
  }

  @override
  String ebookReaderPageProgress(int current, int total) {
    return 'Page $current of $total';
  }

  @override
  String get ebookReaderPreviousChapter => 'Previous';

  @override
  String get ebookReaderNextChapter => 'Next';

  @override
  String get ebookReaderUnsupportedFormat => 'Unsupported e-book format.';

  @override
  String get localModeUseLocalFiles => 'Use local files (no server)';

  @override
  String get localModeProfileName => 'On This Device';

  @override
  String get localModeSectionTitle => 'Local Media Folders';

  @override
  String get localModeImportFolder => 'Import folder';

  @override
  String get localModeRescan => 'Rescan';

  @override
  String get localModeNoFolders => 'No local folders imported yet.';

  @override
  String get localModeSwitchToLocal => 'Switch to local device files';

  @override
  String get localModeScanning => 'Scanning local folders…';

  @override
  String localModeBooksFound(int count) {
    return '$count local audiobooks';
  }

  @override
  String get playerAudioDspTitle => 'Audio & Equalizer';

  @override
  String get playerAudioDspTooltip => 'Audio effects and equalizer';

  @override
  String get playerVolumeBoostLabel => 'Volume boost';

  @override
  String playerVolumeBoostValue(String db) {
    return '+$db dB';
  }

  @override
  String get playerLoudnessNormLabel => 'Loudness normalization';

  @override
  String get playerLoudnessNormSubtitle =>
      'Even out quiet voices and loud passages';

  @override
  String get playerEqualizerLabel => 'Equalizer';

  @override
  String get playerEqualizerPresetLabel => 'Preset';

  @override
  String get playerEqPresetFlat => 'Flat';

  @override
  String get playerEqPresetVoiceBoost => 'Voice boost';

  @override
  String get playerEqPresetBassBoost => 'Bass boost';

  @override
  String get playerEqPresetTrebleBoost => 'Treble boost';

  @override
  String get playerEqPresetLateNight => 'Late night';

  @override
  String get playerEqPresetCustom => 'Custom';

  @override
  String get playerAudioDspReset => 'Reset audio effects';

  @override
  String get settingsAudioDspTitle => 'Audio & Equalizer';

  @override
  String get settingsAudioDspOff => 'Off';

  @override
  String settingsAudioDspActiveSummary(String db, String preset) {
    return 'Boost +$db dB · $preset';
  }

  @override
  String get librarySelectItemPrompt =>
      'Select a book or podcast to view details';
}
