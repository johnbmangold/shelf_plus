// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get appTitle => 'Shelf Plus';

  @override
  String get navHome => 'Start';

  @override
  String get navLibrary => 'Bibliothek';

  @override
  String get navDownloads => 'Downloads';

  @override
  String get navSettings => 'Einstellungen';

  @override
  String get homeEmptyTitle => 'Dein Hörbuchregal';

  @override
  String get homeEmptySubtitle =>
      'Zum Synchronisieren deiner Audiobookshelf-Bibliothek nach unten ziehen.';

  @override
  String get homeContinueListening => 'Weiterhören';

  @override
  String get homeInProgress => 'Begonnen';

  @override
  String get homeRecentlyAdded => 'Kürzlich hinzugefügt';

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
  String get homeOfflineBanner =>
      'Offline — zwischengespeicherte Bibliothek wird angezeigt';

  @override
  String get homeSyncTooltip => 'Bibliothek synchronisieren';

  @override
  String bookTimeLeft(String time) {
    return 'Noch $time';
  }

  @override
  String get bookFinished => 'Beendet';

  @override
  String get libraryEmptyTitle => 'Bibliotheksbrowser';

  @override
  String get libraryEmptySubtitle =>
      'Synchronisiere deinen Audiobookshelf-Server, um Bücher, Reihen, Autoren und Sammlungen zu durchsuchen.';

  @override
  String get librarySearchHint => 'Titel, Autoren, Sprecher, Reihen suchen…';

  @override
  String get libraryTabBooks => 'Bücher';

  @override
  String get libraryTabSeries => 'Reihen';

  @override
  String get libraryTabAuthors => 'Autoren';

  @override
  String get libraryTabCollections => 'Sammlungen';

  @override
  String get librarySortAndFilter => 'Sortieren & Filtern';

  @override
  String get librarySortLabel => 'Sortieren nach';

  @override
  String get libraryFilterLabel => 'Filter';

  @override
  String get librarySortTitleAsc => 'Titel A–Z';

  @override
  String get librarySortAuthorAsc => 'Autor A–Z';

  @override
  String get librarySortAddedDesc => 'Kürzlich hinzugefügt';

  @override
  String get librarySortDurationDesc => 'Längste zuerst';

  @override
  String get libraryFilterAll => 'Alle';

  @override
  String get libraryFilterInProgress => 'Begonnen';

  @override
  String get libraryFilterFinished => 'Beendet';

  @override
  String get libraryFilterNotStarted => 'Nicht begonnen';

  @override
  String libraryBookCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Bücher',
      one: '1 Buch',
    );
    return '$_temp0';
  }

  @override
  String get libraryNoMatches => 'Keine passenden Bücher';

  @override
  String get libraryNoGroups => 'Hier ist noch nichts';

  @override
  String get libraryClearSearchTooltip => 'Suche löschen';

  @override
  String get bookDetailOverviewTab => 'Übersicht';

  @override
  String get bookDetailChaptersTab => 'Kapitel';

  @override
  String get bookDetailBookmarksTab => 'Lesezeichen';

  @override
  String bookDetailNarratedBy(String narrators) {
    return 'Gelesen von $narrators';
  }

  @override
  String get bookDetailPlay => 'Abspielen';

  @override
  String get bookDetailResume => 'Fortsetzen';

  @override
  String get bookDetailDownload => 'Herunterladen';

  @override
  String get bookDetailNoChapters => 'Keine Kapitel verfügbar';

  @override
  String get bookDetailNoBookmarks => 'Noch keine Lesezeichen';

  @override
  String get bookDetailNoDescription =>
      'Für dieses Hörbuch ist keine Beschreibung verfügbar.';

  @override
  String get bookDetailReadMore => 'Read more';

  @override
  String get bookDetailShowLess => 'Show less';

  @override
  String get bookDetailPublisherLabel => 'Verlag';

  @override
  String get bookDetailPublishedLabel => 'Veröffentlicht';

  @override
  String get bookDetailGenresLabel => 'Genres';

  @override
  String get bookDetailSeriesLabel => 'Reihe';

  @override
  String get bookDetailNotFound => 'Buch nicht im lokalen Cache gefunden.';

  @override
  String get downloadsEmptyTitle => 'Offline-Downloads';

  @override
  String get downloadsEmptySubtitle =>
      'Hintergrundübertragungen und heruntergeladene Hörbücher erscheinen hier.';

  @override
  String get miniPlayerIdleTitle => 'Nichts wird abgespielt';

  @override
  String get miniPlayerIdleSubtitle => 'Wähle ein Buch zum Anhören aus';

  @override
  String get settingsAppearance => 'Darstellung';

  @override
  String get settingsThemeLabel => 'Design';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Hell';

  @override
  String get themeDark => 'Dunkel';

  @override
  String get themeAmoled => 'AMOLED';

  @override
  String get settingsEnvironment => 'Umgebung';

  @override
  String get settingsFlavorLabel => 'Variante';

  @override
  String get settingsBundleIdLabel => 'Anwendungs-ID';

  @override
  String get settingsServerSection => 'Server & Konto';

  @override
  String get settingsSignOut => 'Abmelden';

  @override
  String get settingsSignOutTitle => 'Vom Server abmelden?';

  @override
  String get settingsSignOutBody =>
      'Gespeicherte Zugangsdaten und benutzerdefinierte Proxy-Header für diesen Server werden von diesem Gerät entfernt.';

  @override
  String get settingsCancel => 'Abbrechen';

  @override
  String get settingsDiagnosticsTitle => 'Diagnose';

  @override
  String get settingsDiagnosticsSubtitle =>
      'Bereinigte Protokolle prüfen und exportieren';

  @override
  String settingsVersionPrefix(String version) {
    return 'Server v$version';
  }

  @override
  String get loginTitle => 'Mit Audiobookshelf verbinden';

  @override
  String get loginSubtitle =>
      'Gib deine Server-URL und Kontodaten ein. Unterpfade und Reverse-Proxy-Header werden unterstützt.';

  @override
  String get loginServerUrlLabel => 'Server-URL';

  @override
  String get loginServerUrlHint => 'https://books.example.com';

  @override
  String get loginServerUrlRequired =>
      'Gib eine gültige http://- oder https://-Server-URL ein.';

  @override
  String get loginTestConnection => 'Verbindung testen';

  @override
  String get loginTestingConnection => 'Teste…';

  @override
  String loginConnectedBadge(String version) {
    return 'Verbunden ($version)';
  }

  @override
  String get loginConnectedNoVersion => 'Server erreichbar';

  @override
  String get loginCustomHeadersTitle => 'Benutzerdefinierte HTTP-Header';

  @override
  String get loginCustomHeadersSubtitle =>
      'Optionale Header für Cloudflare Access oder Reverse-Proxys';

  @override
  String get loginAddHeader => 'Header hinzufügen';

  @override
  String get loginHeaderNameLabel => 'Header-Name';

  @override
  String get loginHeaderValueLabel => 'Header-Wert';

  @override
  String get loginRemoveHeaderTooltip => 'Header entfernen';

  @override
  String get loginUsernameLabel => 'Benutzername';

  @override
  String get loginUsernameRequired => 'Gib deinen Benutzernamen ein.';

  @override
  String get loginPasswordLabel => 'Passwort';

  @override
  String get loginPasswordRequired => 'Gib dein Passwort ein.';

  @override
  String get loginTogglePasswordTooltip => 'Passwort ein-/ausblenden';

  @override
  String get loginSignIn => 'Anmelden';

  @override
  String get loginSigningIn => 'Anmelden…';

  @override
  String get loginViewDiagnostics => 'Diagnoseprotokolle anzeigen';

  @override
  String get loginSessionExpiredNotice =>
      'Deine Sitzung ist abgelaufen. Melde dich erneut an.';

  @override
  String get authErrorInvalidUrl =>
      'Die Server-URL ist ungültig. Gib http:// oder https:// an.';

  @override
  String get authErrorUnreachable =>
      'Server nicht erreichbar. Prüfe URL und Netzwerkverbindung.';

  @override
  String get authErrorTimeout =>
      'Zeitüberschreitung beim Warten auf den Server.';

  @override
  String get authErrorTls =>
      'TLS-Zertifikatsprüfung fehlgeschlagen. Prüfe das HTTPS-Zertifikat deines Servers.';

  @override
  String get authErrorProxyAuth =>
      'Zugriff durch Proxy oder Gateway blockiert. Prüfe deine benutzerdefinierten HTTP-Header.';

  @override
  String get authErrorCredentials =>
      'Ungültiger Benutzername oder falsches Passwort.';

  @override
  String get authErrorInvalidResponse =>
      'Der Server hat keine gültige Audiobookshelf-Antwort geliefert.';

  @override
  String get authErrorUnknown =>
      'Bei der Verbindung zum Server ist ein Fehler aufgetreten.';

  @override
  String get diagnosticsTitle => 'Diagnose';

  @override
  String get diagnosticsFilterAll => 'Alle';

  @override
  String get diagnosticsFilterInfo => 'Info+';

  @override
  String get diagnosticsFilterWarning => 'Warnung+';

  @override
  String get diagnosticsFilterError => 'Fehler';

  @override
  String get diagnosticsExportTooltip => 'Protokolle exportieren';

  @override
  String get diagnosticsClearTooltip => 'Protokolle löschen';

  @override
  String get diagnosticsEmpty =>
      'Keine Diagnoseprotokolle entsprechen diesem Filter.';

  @override
  String get diagnosticsExportEmpty =>
      'Es gibt noch keine Protokolle zum Exportieren.';

  @override
  String get diagnosticsExportFailed =>
      'Diagnoseprotokolle konnten nicht exportiert werden.';

  @override
  String get playerTitle => 'Läuft gerade';

  @override
  String get playerNoActiveBook => 'Gerade läuft nichts';

  @override
  String get playerNoActiveBookBody =>
      'Wähle ein Hörbuch aus deiner Bibliothek, um zuzuhören.';

  @override
  String get playerPlay => 'Abspielen';

  @override
  String get playerPause => 'Pause';

  @override
  String playerRewindSeconds(int seconds) {
    return '$seconds s zurück';
  }

  @override
  String playerForwardSeconds(int seconds) {
    return '$seconds s vor';
  }

  @override
  String get playerPreviousChapter => 'Vorheriges Kapitel';

  @override
  String get playerNextChapter => 'Nächstes Kapitel';

  @override
  String get playerScrubChapter => 'Kapitel';

  @override
  String get playerScrubBook => 'Ganzes Buch';

  @override
  String playerSpeedLabel(String speed) {
    return '${speed}x';
  }

  @override
  String get playerSpeedSheetTitle => 'Wiedergabegeschwindigkeit';

  @override
  String get playerSkipSilenceLabel => 'Stille überspringen';

  @override
  String get playerSkipSilenceSubtitle =>
      'Lange Pausen beim Vorlesen verkürzen';

  @override
  String get playerSleepTimerLabel => 'Sleep-Timer';

  @override
  String get playerSleepOff => 'Aus';

  @override
  String get playerSleepEndOfChapter => 'Kapitelende';

  @override
  String playerSleepMinutes(int minutes) {
    return '$minutes Min.';
  }

  @override
  String playerSleepGraceHint(int minutes) {
    return 'Schütteln für +$minutes Min.';
  }

  @override
  String get playerChaptersLabel => 'Kapitel';

  @override
  String get playerBookmarksLabel => 'Lesezeichen';

  @override
  String get playerAddBookmark => 'Lesezeichen hinzufügen';

  @override
  String get playerBookmarkTitleLabel => 'Lesezeichentitel';

  @override
  String get playerBookmarkNoteLabel => 'Notiz (optional)';

  @override
  String get playerSaveBookmark => 'Lesezeichen speichern';

  @override
  String get playerNoBookmarks =>
      'Noch keine Lesezeichen für dieses Buch gespeichert.';

  @override
  String get playerHistoryLabel => 'Verlauf';

  @override
  String get playerNoHistory => 'Noch keine Wiedergabesprünge aufgezeichnet.';

  @override
  String playerSmartRewindApplied(int seconds) {
    return 'Beim Fortsetzen um $seconds s zurückgespult';
  }

  @override
  String get playerStreamDirect => 'Direktstream';

  @override
  String get playerStreamHls => 'HLS-Transkodierung';

  @override
  String get playerBuffering => 'Puffern…';

  @override
  String get playerPlaybackError =>
      'Audiowiedergabe konnte nicht gestartet werden.';

  @override
  String get playerHistoryReasonPlay => 'Gestartet';

  @override
  String get playerHistoryReasonSeek => 'Gespult';

  @override
  String get playerHistoryReasonChapter => 'Kapitel';

  @override
  String get playerHistoryReasonPause => 'Pausiert';

  @override
  String get playerHistoryReasonRewind => 'Intelligenter Rücklauf';

  @override
  String get playerHistoryReasonBookmark => 'Lesezeichen';

  @override
  String get playerStreamLocal => 'Heruntergeladen';

  @override
  String downloadsStorageUsed(String size) {
    return '$size auf Gerät belegt';
  }

  @override
  String get downloadsWifiOnlyTitle => 'Nur über Wi-Fi laden';

  @override
  String get downloadsWifiOnlySubtitle =>
      'Übertragungen im Mobilfunknetz automatisch pausieren';

  @override
  String get downloadsAutoDeleteTitle => 'Beendete Bücher automatisch löschen';

  @override
  String get downloadsAutoDeleteSubtitle =>
      'Heruntergeladene Dateien nach Abschluss eines Hörbuchs entfernen';

  @override
  String get downloadsClearAll => 'Alle löschen';

  @override
  String get downloadsStatusQueued => 'Warteschlange';

  @override
  String get downloadsStatusDownloading => 'Lädt herunter';

  @override
  String get downloadsStatusPaused => 'Pausiert';

  @override
  String get downloadsStatusCompleted => 'Heruntergeladen';

  @override
  String get downloadsStatusFailed => 'Fehlgeschlagen';

  @override
  String get downloadsWaitingForWifi => 'Warte auf Wi-Fi';

  @override
  String get downloadsPause => 'Pause';

  @override
  String get downloadsResume => 'Fortsetzen';

  @override
  String get downloadsRetry => 'Erneut versuchen';

  @override
  String get downloadsDelete => 'Löschen';

  @override
  String get downloadsDeleteTitle => 'Offline-Dateien entfernen?';

  @override
  String get downloadsDeleteBody =>
      'Dadurch wird das heruntergeladene Audio von diesem Gerät gelöscht, ohne deinen Audiobookshelf-Server zu beeinflussen.';

  @override
  String get downloadsCancel => 'Abbrechen';

  @override
  String syncPendingBadge(int count) {
    return '$count Synchronisierung(en) ausstehend';
  }

  @override
  String get syncNow => 'Jetzt synchronisieren';

  @override
  String get syncConflictBannerTitle => 'Fortschrittskonflikt erkannt';

  @override
  String syncConflictBannerSubtitle(int count) {
    return '$count Hörbuch/Hörbücher haben auf diesem Gerät und auf dem Server neueren Fortschritt.';
  }

  @override
  String get syncConflictResolve => 'Lösen';

  @override
  String get syncConflictSheetTitle => 'Hörposition wählen';

  @override
  String get syncConflictDeviceLabel => 'Dieses Gerät';

  @override
  String get syncConflictServerLabel => 'Server';

  @override
  String get syncConflictKeepDevice => 'Geräteposition behalten';

  @override
  String get syncConflictUseServer => 'Serverposition verwenden';

  @override
  String get settingsPlaybackSection => 'Wiedergabe';

  @override
  String get settingsSkipBackward => 'Rücksprung-Intervall';

  @override
  String get settingsSkipForward => 'Vorsprung-Intervall';

  @override
  String settingsSecondsShort(int seconds) {
    return '$seconds s';
  }

  @override
  String get settingsDefaultSpeed => 'Standardgeschwindigkeit';

  @override
  String get settingsRememberSpeedPerBook => 'Geschwindigkeit pro Buch merken';

  @override
  String get settingsRememberSpeedPerBookSubtitle =>
      'Zuletzt genutzte Geschwindigkeit je Hörbuch wiederherstellen';

  @override
  String get settingsSmartRewind => 'Intelligenter Rücksprung';

  @override
  String get settingsSmartRewindSubtitle =>
      'Nach längeren Pausen automatisch kurz zurückspulen';

  @override
  String get settingsSmartRewindSensitivity =>
      'Empfindlichkeit des Rücksprungs';

  @override
  String get settingsSensitivityGentle => 'Sanft';

  @override
  String get settingsSensitivityBalanced => 'Ausgewogen';

  @override
  String get settingsSensitivityAggressive => 'Stark';

  @override
  String get settingsStorageSection => 'Speicher & Downloads';

  @override
  String get settingsDownloadsStorageTitle => 'Heruntergeladene Hörbücher';

  @override
  String get settingsClearCacheTitle => 'Temporärer & Cover-Cache';

  @override
  String settingsClearCacheSubtitle(String size) {
    return '$size auf dem Gerät zwischengespeichert';
  }

  @override
  String get settingsClearCacheAction => 'Leeren';

  @override
  String get settingsCacheCleared => 'Cache geleert';

  @override
  String get settingsHeadsetSkipAction => 'Headset-Taste Weiter/Zurück';

  @override
  String get settingsHeadsetSkipActionChapter => 'Kapitel überspringen';

  @override
  String get settingsHeadsetSkipActionInterval => 'Sprungintervall';

  @override
  String get playerCastTooltip => 'Streamen';

  @override
  String get playerAirPlayTooltip => 'AirPlay';

  @override
  String playerCastingTo(String device) {
    return 'Wird auf $device gestreamt';
  }

  @override
  String get playerDisconnectCast => 'Trennen';

  @override
  String get settingsAddServer => 'Server oder Konto hinzufügen';

  @override
  String get settingsSavedServers => 'Gespeicherte Server';

  @override
  String get settingsActiveBadge => 'Aktiv';

  @override
  String get settingsRemoveServerTitle => 'Serverkonto entfernen?';

  @override
  String settingsRemoveServerBody(String name, String username) {
    return 'Entfernt $name ($username) und löscht die gespeicherten Zugangsdaten von diesem Gerät.';
  }

  @override
  String get settingsRemoveServerAction => 'Entfernen';

  @override
  String settingsSwitchedServer(String name) {
    return 'Zu $name gewechselt';
  }

  @override
  String get serverStatusConnected => 'Verbunden';

  @override
  String serverStatusConnectedTo(String server) {
    return 'Verbunden mit $server';
  }

  @override
  String get serverStatusConnecting =>
      'Verbindung zum Server wird hergestellt…';

  @override
  String get serverStatusDisconnected => 'Vom Server getrennt';

  @override
  String get serverStatusOffline => 'Offline — vom Server getrennt';

  @override
  String get serverStatusRetry => 'Erneut versuchen';

  @override
  String get loginWithSso => 'Mit SSO anmelden';

  @override
  String loginOidcRedirectHint(String uri) {
    return 'Zulässige mobile Redirect-URI: $uri';
  }

  @override
  String get settingsAutoPlayNextInSeries =>
      'Nächstes Buch der Reihe automatisch abspielen';

  @override
  String get settingsAutoPlayNextInSeriesSubtitle =>
      'Startet automatisch das nächste unfertige Buch der Reihe, wenn die Warteschlange leer ist.';

  @override
  String get queueTitle => 'Als Nächstes';

  @override
  String get queueClear => 'Leeren';

  @override
  String get queueEmptyTitle => 'Warteschlange ist leer';

  @override
  String get queueEmptySubtitle => 'Füge Bücher über die Buchdetails hinzu.';

  @override
  String get queueAutoPlayNextLabel => 'Nächstes in der Reihe';

  @override
  String get queueRemoveTooltip => 'Aus Warteschlange entfernen';

  @override
  String get queuePlayNext => 'Als Nächstes abspielen';

  @override
  String get queueAddToQueue => 'Zur Warteschlange hinzufügen';

  @override
  String get queueAddedNext => 'Als Nächstes eingereiht';

  @override
  String get queueAddedLast => 'Zur Warteschlange hinzugefügt';

  @override
  String get libraryTabNarrators => 'Sprecher';

  @override
  String get libraryTabPlaylists => 'Playlists';

  @override
  String get libraryNewPlaylist => 'Neue Playlist';

  @override
  String get libraryNewCollection => 'Neue Sammlung';

  @override
  String get libraryCreatePlaylistTitle => 'Playlist erstellen';

  @override
  String get libraryCreateCollectionTitle => 'Sammlung erstellen';

  @override
  String get libraryNameLabel => 'Name';

  @override
  String get libraryCreateAction => 'Erstellen';

  @override
  String get libraryRenameAction => 'Umbenennen';

  @override
  String get librarySaveAction => 'Speichern';

  @override
  String get libraryDeleteAction => 'Löschen';

  @override
  String get bookDetailMarkFinished => 'Als beendet markieren';

  @override
  String get bookDetailMarkUnfinished => 'Als nicht beendet markieren';

  @override
  String get bookDetailMarkedFinished => 'Als beendet markiert';

  @override
  String get bookDetailMarkedUnfinished => 'Als nicht beendet markiert';

  @override
  String get bookDetailAddToPlaylistOrCollection =>
      'Zu Playlist / Sammlung hinzufügen';

  @override
  String get statsTitle => 'Hörstatistiken';

  @override
  String get statsOfflineNotice =>
      'Lokale Höraktivität im Offline-Modus angezeigt.';

  @override
  String get statsTotalTime => 'Gesamtzeit';

  @override
  String get statsToday => 'Heute';

  @override
  String get statsCurrentStreak => 'Aktuelle Serie';

  @override
  String get statsBooksFinished => 'Beendete Bücher';

  @override
  String statsDaysCount(int count) {
    return '$count T';
  }

  @override
  String statsLongestStreak(int count) {
    return 'Rekord: $count T';
  }

  @override
  String get statsActivityTitle => 'Höraktivität';

  @override
  String get statsRange7Days => '7 T';

  @override
  String get statsRange30Days => '30 T';

  @override
  String get statsRecentSessions => 'Letzte Sitzungen';

  @override
  String get statsNoSessions => 'Noch keine Hörsitzungen.';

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
  String get playerAudioDspTooltip => 'Audioeffekte und Equalizer';

  @override
  String get playerVolumeBoostLabel => 'Lautstärkeverstärkung';

  @override
  String playerVolumeBoostValue(String db) {
    return '+$db dB';
  }

  @override
  String get playerLoudnessNormLabel => 'Lautheitsnormalisierung';

  @override
  String get playerLoudnessNormSubtitle =>
      'Leise Stimmen und laute Passagen angleichen';

  @override
  String get playerEqualizerLabel => 'Equalizer';

  @override
  String get playerEqualizerPresetLabel => 'Voreinstellung';

  @override
  String get playerEqPresetFlat => 'Linear';

  @override
  String get playerEqPresetVoiceBoost => 'Stimmenverstärkung';

  @override
  String get playerEqPresetBassBoost => 'Bassverstärkung';

  @override
  String get playerEqPresetTrebleBoost => 'Höhenverstärkung';

  @override
  String get playerEqPresetLateNight => 'Nachtmodus';

  @override
  String get playerEqPresetCustom => 'Benutzerdefiniert';

  @override
  String get playerAudioDspReset => 'Audioeffekte zurücksetzen';

  @override
  String get settingsAudioDspTitle => 'Audio & Equalizer';

  @override
  String get settingsAudioDspOff => 'Aus';

  @override
  String settingsAudioDspActiveSummary(String db, String preset) {
    return 'Verstärkung +$db dB · $preset';
  }

  @override
  String get librarySelectItemPrompt =>
      'Wähle ein Hörbuch oder einen Podcast für Details';
}
