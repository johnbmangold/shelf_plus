// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Hungarian (`hu`).
class AppLocalizationsHu extends AppLocalizations {
  AppLocalizationsHu([String locale = 'hu']) : super(locale);

  @override
  String get appTitle => 'Shelf Plus';

  @override
  String get navHome => 'Kezdőlap';

  @override
  String get navLibrary => 'Könyvtár';

  @override
  String get navDownloads => 'Letöltések';

  @override
  String get navSettings => 'Beállítások';

  @override
  String get homeEmptyTitle => 'A hangoskönyves polcod';

  @override
  String get homeEmptySubtitle =>
      'Húzd lefelé az Audiobookshelf könyvtárad szinkronizálásához és a hallgatás megkezdéséhez.';

  @override
  String get homeContinueListening => 'Hallgatás folytatása';

  @override
  String get homeInProgress => 'Folyamatban';

  @override
  String get homeRecentlyAdded => 'Nemrég hozzáadva';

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
      'Offline — gyorsítótárazott könyvtár megjelenítése';

  @override
  String get homeSyncTooltip => 'Könyvtár szinkronizálása';

  @override
  String bookTimeLeft(String time) {
    return '$time van hátra';
  }

  @override
  String get bookFinished => 'Befejezve';

  @override
  String get libraryEmptyTitle => 'Könyvtárböngésző';

  @override
  String get libraryEmptySubtitle =>
      'Szinkronizáld az Audiobookshelf szervered a könyvek, sorozatok, szerzők és gyűjtemények böngészéséhez.';

  @override
  String get librarySearchHint =>
      'Címek, szerzők, narrátorok, sorozatok keresése…';

  @override
  String get libraryTabBooks => 'Könyvek';

  @override
  String get libraryTabSeries => 'Sorozatok';

  @override
  String get libraryTabAuthors => 'Szerzők';

  @override
  String get libraryTabCollections => 'Gyűjtemények';

  @override
  String get librarySortAndFilter => 'Rendezés és szűrés';

  @override
  String get librarySortLabel => 'Rendezés';

  @override
  String get libraryFilterLabel => 'Szűrés';

  @override
  String get librarySortTitleAsc => 'Cím A–Z';

  @override
  String get librarySortAuthorAsc => 'Szerző A–Z';

  @override
  String get librarySortAddedDesc => 'Nemrég hozzáadva';

  @override
  String get librarySortDurationDesc => 'Leghosszabb elöl';

  @override
  String get libraryFilterAll => 'Összes';

  @override
  String get libraryFilterInProgress => 'Folyamatban';

  @override
  String get libraryFilterFinished => 'Befejezett';

  @override
  String get libraryFilterNotStarted => 'El nem kezdett';

  @override
  String libraryBookCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count könyv',
      one: '1 könyv',
    );
    return '$_temp0';
  }

  @override
  String get libraryNoMatches => 'Nincs egyező könyv';

  @override
  String get libraryNoGroups => 'Még nincs itt semmi';

  @override
  String get libraryClearSearchTooltip => 'Keresés törlése';

  @override
  String get bookDetailOverviewTab => 'Áttekintés';

  @override
  String get bookDetailChaptersTab => 'Fejezetek';

  @override
  String get bookDetailBookmarksTab => 'Könyvjelzők';

  @override
  String bookDetailNarratedBy(String narrators) {
    return 'Narrátor: $narrators';
  }

  @override
  String get bookDetailPlay => 'Lejátszás';

  @override
  String get bookDetailResume => 'Folytatás';

  @override
  String get bookDetailDownload => 'Letöltés';

  @override
  String get bookDetailNoChapters => 'Nincsenek elérhető fejezetek';

  @override
  String get bookDetailNoBookmarks => 'Még nincsenek könyvjelzők';

  @override
  String get bookDetailNoDescription =>
      'Ehhez a hangoskönyvhöz nem érhető el leírás.';

  @override
  String get bookDetailReadMore => 'Read more';

  @override
  String get bookDetailShowLess => 'Show less';

  @override
  String get bookDetailPublisherLabel => 'Kiadó';

  @override
  String get bookDetailPublishedLabel => 'Megjelent';

  @override
  String get bookDetailGenresLabel => 'Műfajok';

  @override
  String get bookDetailSeriesLabel => 'Sorozat';

  @override
  String get bookDetailNotFound =>
      'A könyv nem található a helyi gyorsítótárban.';

  @override
  String get downloadsEmptyTitle => 'Offline letöltések';

  @override
  String get downloadsEmptySubtitle =>
      'A háttérben futó átvitelek és a letöltött hangoskönyvek itt jelennek meg.';

  @override
  String get miniPlayerIdleTitle => 'Semmi sem szól';

  @override
  String get miniPlayerIdleSubtitle => 'Válassz egy könyvet a hallgatáshoz';

  @override
  String get settingsAppearance => 'Megjelenés';

  @override
  String get settingsThemeLabel => 'Téma';

  @override
  String get themeSystem => 'Rendszer';

  @override
  String get themeLight => 'Világos';

  @override
  String get themeDark => 'Sötét';

  @override
  String get themeAmoled => 'AMOLED';

  @override
  String get settingsEnvironment => 'Környezet';

  @override
  String get settingsFlavorLabel => 'Változat';

  @override
  String get settingsBundleIdLabel => 'Alkalmazásazonosító';

  @override
  String get settingsServerSection => 'Szerver és fiók';

  @override
  String get settingsSignOut => 'Kijelentkezés';

  @override
  String get settingsSignOutTitle => 'Kijelentkezel a szerverről?';

  @override
  String get settingsSignOutBody =>
      'A szerverhez mentett hitelesítő adatok és egyéni proxyfejlécek törlődnek erről az eszközről.';

  @override
  String get settingsCancel => 'Mégse';

  @override
  String get settingsDiagnosticsTitle => 'Diagnosztika';

  @override
  String get settingsDiagnosticsSubtitle =>
      'Kitakart naplók megtekintése és exportálása';

  @override
  String settingsVersionPrefix(String version) {
    return 'Szerver v$version';
  }

  @override
  String get loginTitle => 'Csatlakozás az Audiobookshelfhez';

  @override
  String get loginSubtitle =>
      'Add meg a szerver URL-jét és a fiókod adatait. Az alútvonalak és a fordított proxy fejlécek támogatottak.';

  @override
  String get loginServerUrlLabel => 'Szerver URL';

  @override
  String get loginServerUrlHint => 'https://books.example.com';

  @override
  String get loginServerUrlRequired =>
      'Adj meg egy érvényes http:// vagy https:// szerver URL-t.';

  @override
  String get loginTestConnection => 'Kapcsolat tesztelése';

  @override
  String get loginTestingConnection => 'Tesztelés…';

  @override
  String loginConnectedBadge(String version) {
    return 'Csatlakozva ($version)';
  }

  @override
  String get loginConnectedNoVersion => 'A szerver elérhető';

  @override
  String get loginCustomHeadersTitle => 'Egyéni HTTP-fejlécek';

  @override
  String get loginCustomHeadersSubtitle =>
      'Opcionális fejlécek Cloudflare Accesshez vagy fordított proxykhoz';

  @override
  String get loginAddHeader => 'Fejléc hozzáadása';

  @override
  String get loginHeaderNameLabel => 'Fejléc neve';

  @override
  String get loginHeaderValueLabel => 'Fejléc értéke';

  @override
  String get loginRemoveHeaderTooltip => 'Fejléc eltávolítása';

  @override
  String get loginUsernameLabel => 'Felhasználónév';

  @override
  String get loginUsernameRequired => 'Add meg a felhasználóneved.';

  @override
  String get loginPasswordLabel => 'Jelszó';

  @override
  String get loginPasswordRequired => 'Add meg a jelszavad.';

  @override
  String get loginTogglePasswordTooltip => 'Jelszó láthatóságának váltása';

  @override
  String get loginSignIn => 'Bejelentkezés';

  @override
  String get loginSigningIn => 'Bejelentkezés…';

  @override
  String get loginViewDiagnostics => 'Diagnosztikai naplók megtekintése';

  @override
  String get loginSessionExpiredNotice =>
      'A munkameneted lejárt. Jelentkezz be újra az újracsatlakozáshoz.';

  @override
  String get authErrorInvalidUrl =>
      'A szerver URL érvénytelen. Add meg a http:// vagy https:// előtagot.';

  @override
  String get authErrorUnreachable =>
      'Nem sikerült elérni a szervert. Ellenőrizd az URL-t és a hálózati kapcsolatot.';

  @override
  String get authErrorTimeout => 'Időtúllépés a szerverre várakozás közben.';

  @override
  String get authErrorTls =>
      'A TLS-tanúsítvány ellenőrzése sikertelen. Ellenőrizd a szerver HTTPS-tanúsítványát.';

  @override
  String get authErrorProxyAuth =>
      'Egy proxy vagy átjáró blokkolta a hozzáférést. Ellenőrizd az egyéni HTTP-fejléceket.';

  @override
  String get authErrorCredentials => 'Érvénytelen felhasználónév vagy jelszó.';

  @override
  String get authErrorInvalidResponse =>
      'A szerver nem érvényes Audiobookshelf választ adott vissza.';

  @override
  String get authErrorUnknown => 'Hiba történt a szerver elérésekor.';

  @override
  String get diagnosticsTitle => 'Diagnosztika';

  @override
  String get diagnosticsFilterAll => 'Összes';

  @override
  String get diagnosticsFilterInfo => 'Infó+';

  @override
  String get diagnosticsFilterWarning => 'Figyelmeztetés+';

  @override
  String get diagnosticsFilterError => 'Hibák';

  @override
  String get diagnosticsExportTooltip => 'Naplók exportálása';

  @override
  String get diagnosticsClearTooltip => 'Naplók törlése';

  @override
  String get diagnosticsEmpty =>
      'Nincs a szűrőnek megfelelő diagnosztikai napló.';

  @override
  String get diagnosticsExportEmpty => 'Még nincs exportálható napló.';

  @override
  String get diagnosticsExportFailed =>
      'Nem sikerült exportálni a diagnosztikai naplókat.';

  @override
  String get playerTitle => 'Most szól';

  @override
  String get playerNoActiveBook => 'Jelenleg semmi sem szól';

  @override
  String get playerNoActiveBookBody =>
      'Válassz egy hangoskönyvet a könyvtáradból a hallgatás megkezdéséhez.';

  @override
  String get playerPlay => 'Lejátszás';

  @override
  String get playerPause => 'Szünet';

  @override
  String playerRewindSeconds(int seconds) {
    return 'Vissza $seconds mp';
  }

  @override
  String playerForwardSeconds(int seconds) {
    return 'Előre $seconds mp';
  }

  @override
  String get playerPreviousChapter => 'Előző fejezet';

  @override
  String get playerNextChapter => 'Következő fejezet';

  @override
  String get playerScrubChapter => 'Fejezet';

  @override
  String get playerScrubBook => 'Teljes könyv';

  @override
  String playerSpeedLabel(String speed) {
    return '${speed}x';
  }

  @override
  String get playerSpeedSheetTitle => 'Lejátszási sebesség';

  @override
  String get playerSkipSilenceLabel => 'Csend átugrása';

  @override
  String get playerSkipSilenceSubtitle =>
      'Hosszú szünetek lerövidítése a narráció közben';

  @override
  String get playerSleepTimerLabel => 'Elalváskapcsoló';

  @override
  String get playerSleepOff => 'Ki';

  @override
  String get playerSleepEndOfChapter => 'Fejezet vége';

  @override
  String playerSleepMinutes(int minutes) {
    return '$minutes perc';
  }

  @override
  String playerSleepGraceHint(int minutes) {
    return 'Rázd meg a telefont +$minutes perc hosszabbításhoz';
  }

  @override
  String get playerChaptersLabel => 'Fejezetek';

  @override
  String get playerBookmarksLabel => 'Könyvjelzők';

  @override
  String get playerAddBookmark => 'Könyvjelző hozzáadása';

  @override
  String get playerBookmarkTitleLabel => 'Könyvjelző címe';

  @override
  String get playerBookmarkNoteLabel => 'Megjegyzés (opcionális)';

  @override
  String get playerSaveBookmark => 'Könyvjelző mentése';

  @override
  String get playerNoBookmarks =>
      'Ehhez a könyvhöz még nincs mentett könyvjelző.';

  @override
  String get playerHistoryLabel => 'Előzmények';

  @override
  String get playerNoHistory => 'Még nincs rögzített lejátszási ugrás.';

  @override
  String playerSmartRewindApplied(int seconds) {
    return 'Folytatáskor $seconds mp visszatekerve';
  }

  @override
  String get playerStreamDirect => 'Közvetlen adatfolyam';

  @override
  String get playerStreamHls => 'HLS átkódolás';

  @override
  String get playerBuffering => 'Pufferelés…';

  @override
  String get playerPlaybackError => 'Nem sikerült elindítani a hanglejátszást.';

  @override
  String get playerHistoryReasonPlay => 'Elindítva';

  @override
  String get playerHistoryReasonSeek => 'Tekerés';

  @override
  String get playerHistoryReasonChapter => 'Fejezet';

  @override
  String get playerHistoryReasonPause => 'Szüneteltetve';

  @override
  String get playerHistoryReasonRewind => 'Okos visszatekerés';

  @override
  String get playerHistoryReasonBookmark => 'Könyvjelző';

  @override
  String get playerStreamLocal => 'Letöltve';

  @override
  String downloadsStorageUsed(String size) {
    return '$size használva az eszközön';
  }

  @override
  String get downloadsWifiOnlyTitle => 'Letöltés csak Wi-Fi-n';

  @override
  String get downloadsWifiOnlySubtitle =>
      'Átvitelek automatikus szüneteltetése mobilhálózaton';

  @override
  String get downloadsAutoDeleteTitle =>
      'Befejezett könyvek automatikus törlése';

  @override
  String get downloadsAutoDeleteSubtitle =>
      'Letöltött fájlok eltávolítása a hangoskönyv befejezése után';

  @override
  String get downloadsClearAll => 'Összes törlése';

  @override
  String get downloadsStatusQueued => 'Várakozik';

  @override
  String get downloadsStatusDownloading => 'Letöltés';

  @override
  String get downloadsStatusPaused => 'Szüneteltetve';

  @override
  String get downloadsStatusCompleted => 'Letöltve';

  @override
  String get downloadsStatusFailed => 'Sikertelen';

  @override
  String get downloadsWaitingForWifi => 'Várakozás Wi-Fi-re';

  @override
  String get downloadsPause => 'Szünet';

  @override
  String get downloadsResume => 'Folytatás';

  @override
  String get downloadsRetry => 'Újra';

  @override
  String get downloadsDelete => 'Törlés';

  @override
  String get downloadsDeleteTitle => 'Eltávolítod az offline fájlokat?';

  @override
  String get downloadsDeleteBody =>
      'Ez törli a letöltött hanganyagot erről az eszközről anélkül, hogy érintené az Audiobookshelf szervered.';

  @override
  String get downloadsCancel => 'Mégse';

  @override
  String syncPendingBadge(int count) {
    return '$count szinkronizálásra vár';
  }

  @override
  String get syncNow => 'Szinkronizálás most';

  @override
  String get syncConflictBannerTitle => 'Haladási ütközés észlelve';

  @override
  String syncConflictBannerSubtitle(int count) {
    return '$count hangoskönyvnek újabb haladása van ezen az eszközön és a szerveren is.';
  }

  @override
  String get syncConflictResolve => 'Feloldás';

  @override
  String get syncConflictSheetTitle => 'Hallgatási pozíció kiválasztása';

  @override
  String get syncConflictDeviceLabel => 'Ez az eszköz';

  @override
  String get syncConflictServerLabel => 'Szerver';

  @override
  String get syncConflictKeepDevice => 'Eszköz pozíciójának megtartása';

  @override
  String get syncConflictUseServer => 'Szerver pozíciójának használata';

  @override
  String get settingsPlaybackSection => 'Lejátszás';

  @override
  String get settingsSkipBackward => 'Visszaugrás ideje';

  @override
  String get settingsSkipForward => 'Előreugrás ideje';

  @override
  String settingsSecondsShort(int seconds) {
    return '$seconds mp';
  }

  @override
  String get settingsDefaultSpeed => 'Alapértelmezett sebesség';

  @override
  String get settingsRememberSpeedPerBook => 'Sebesség megjegyzése könyvenként';

  @override
  String get settingsRememberSpeedPerBookSubtitle =>
      'Az utoljára használt sebesség visszaállítása folytatáskor';

  @override
  String get settingsSmartRewind => 'Intelligens visszatekerés';

  @override
  String get settingsSmartRewindSubtitle =>
      'Automatikus rövid visszatekerés hosszabb szünet után';

  @override
  String get settingsSmartRewindSensitivity =>
      'Intelligens visszatekerés érzékenysége';

  @override
  String get settingsSensitivityGentle => 'Enyhe';

  @override
  String get settingsSensitivityBalanced => 'Kiegyensúlyozott';

  @override
  String get settingsSensitivityAggressive => 'Erős';

  @override
  String get settingsStorageSection => 'Tárhely és letöltések';

  @override
  String get settingsDownloadsStorageTitle => 'Letöltött hangoskönyvek';

  @override
  String get settingsClearCacheTitle => 'Ideiglenes és borító-gyorsítótár';

  @override
  String settingsClearCacheSubtitle(String size) {
    return '$size gyorsítótárazva az eszközön';
  }

  @override
  String get settingsClearCacheAction => 'Törlés';

  @override
  String get settingsCacheCleared => 'Gyorsítótár törölve';

  @override
  String get settingsHeadsetSkipAction => 'Fejhallgató következő/előző gomb';

  @override
  String get settingsHeadsetSkipActionChapter => 'Fejezet ugrása';

  @override
  String get settingsHeadsetSkipActionInterval => 'Időköz ugrása';

  @override
  String get playerCastTooltip => 'Átküldés';

  @override
  String get playerAirPlayTooltip => 'AirPlay';

  @override
  String playerCastingTo(String device) {
    return 'Átküldés ide: $device';
  }

  @override
  String get playerDisconnectCast => 'Leválasztás';

  @override
  String get settingsAddServer => 'Szerver vagy fiók hozzáadása';

  @override
  String get settingsSavedServers => 'Mentett szerverek';

  @override
  String get settingsActiveBadge => 'Aktív';

  @override
  String get settingsRemoveServerTitle => 'Szerverfiók eltávolítása?';

  @override
  String settingsRemoveServerBody(String name, String username) {
    return 'Eltávolítja a(z) $name ($username) fiókot, és törli a tárolt hitelesítő adatokat erről az eszközről.';
  }

  @override
  String get settingsRemoveServerAction => 'Eltávolítás';

  @override
  String settingsSwitchedServer(String name) {
    return 'Átváltva ide: $name';
  }

  @override
  String get serverStatusConnected => 'Csatlakozva';

  @override
  String serverStatusConnectedTo(String server) {
    return 'Csatlakozva: $server';
  }

  @override
  String get serverStatusConnecting => 'Csatlakozás a szerverhez…';

  @override
  String get serverStatusDisconnected => 'Leválasztva a szerverről';

  @override
  String get serverStatusOffline => 'Offline — leválasztva a szerverről';

  @override
  String get serverStatusRetry => 'Újra';

  @override
  String get loginWithSso => 'Bejelentkezés SSO-val';

  @override
  String loginOidcRedirectHint(String uri) {
    return 'Engedélyezett mobil átirányítási URI: $uri';
  }

  @override
  String get settingsAutoPlayNextInSeries =>
      'Sorozat következő könyvének automatikus lejátszása';

  @override
  String get settingsAutoPlayNextInSeriesSubtitle =>
      'Üres várólista esetén automatikusan elindítja a sorozat következő befejezetlen könyvét.';

  @override
  String get queueTitle => 'Következő';

  @override
  String get queueClear => 'Törlés';

  @override
  String get queueEmptyTitle => 'A várólista üres';

  @override
  String get queueEmptySubtitle => 'Adj hozzá könyveket a könyv adatlapjáról.';

  @override
  String get queueAutoPlayNextLabel => 'Következő a sorozatban';

  @override
  String get queueRemoveTooltip => 'Eltávolítás a várólistáról';

  @override
  String get queuePlayNext => 'Lejátszás következőként';

  @override
  String get queueAddToQueue => 'Hozzáadás a várólistához';

  @override
  String get queueAddedNext => 'Hozzáadva következőként';

  @override
  String get queueAddedLast => 'Hozzáadva a várólistához';

  @override
  String get libraryTabNarrators => 'Felolvasók';

  @override
  String get libraryTabPlaylists => 'Lejátszási listák';

  @override
  String get libraryNewPlaylist => 'Új lista';

  @override
  String get libraryNewCollection => 'Új gyűjtemény';

  @override
  String get libraryCreatePlaylistTitle => 'Lejátszási lista létrehozása';

  @override
  String get libraryCreateCollectionTitle => 'Gyűjtemény létrehozása';

  @override
  String get libraryNameLabel => 'Név';

  @override
  String get libraryCreateAction => 'Létrehozás';

  @override
  String get libraryRenameAction => 'Átnevezés';

  @override
  String get librarySaveAction => 'Mentés';

  @override
  String get libraryDeleteAction => 'Törlés';

  @override
  String get bookDetailMarkFinished => 'Megjelölés befejezettként';

  @override
  String get bookDetailMarkUnfinished => 'Megjelölés befejezetlenként';

  @override
  String get bookDetailMarkedFinished => 'Befejezettként megjelölve';

  @override
  String get bookDetailMarkedUnfinished => 'Befejezetlenként megjelölve';

  @override
  String get bookDetailAddToPlaylistOrCollection =>
      'Hozzáadás listához / gyűjteményhez';

  @override
  String get statsTitle => 'Hallgatási statisztikák';

  @override
  String get statsOfflineNotice =>
      'Helyi hallgatási aktivitás megjelenítése offline módban.';

  @override
  String get statsTotalTime => 'Összes idő';

  @override
  String get statsToday => 'Ma';

  @override
  String get statsCurrentStreak => 'Aktuális sorozat';

  @override
  String get statsBooksFinished => 'Befejezett könyvek';

  @override
  String statsDaysCount(int count) {
    return '$count nap';
  }

  @override
  String statsLongestStreak(int count) {
    return 'Legjobb: $count nap';
  }

  @override
  String get statsActivityTitle => 'Hallgatási aktivitás';

  @override
  String get statsRange7Days => '7 nap';

  @override
  String get statsRange30Days => '30 nap';

  @override
  String get statsRecentSessions => 'Legutóbbi munkamenetek';

  @override
  String get statsNoSessions => 'Még nincsenek legutóbbi munkamenetek.';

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
  String get playerAudioDspTitle => 'Hang és hangszínszabályzó';

  @override
  String get playerAudioDspTooltip => 'Hangeffektek és hangszínszabályzó';

  @override
  String get playerVolumeBoostLabel => 'Hangerő-kiemelés';

  @override
  String playerVolumeBoostValue(String db) {
    return '+$db dB';
  }

  @override
  String get playerLoudnessNormLabel => 'Hangerő-normalizálás';

  @override
  String get playerLoudnessNormSubtitle =>
      'Halk beszéd és hangos részek kiegyenlítése';

  @override
  String get playerEqualizerLabel => 'Hangszínszabályzó';

  @override
  String get playerEqualizerPresetLabel => 'Előbeállítás';

  @override
  String get playerEqPresetFlat => 'Semleges';

  @override
  String get playerEqPresetVoiceBoost => 'Beszédkiemelés';

  @override
  String get playerEqPresetBassBoost => 'Basszuskiemelés';

  @override
  String get playerEqPresetTrebleBoost => 'Magaskiemelés';

  @override
  String get playerEqPresetLateNight => 'Éjszakai mód';

  @override
  String get playerEqPresetCustom => 'Egyéni';

  @override
  String get playerAudioDspReset => 'Hangeffektek visszaállítása';

  @override
  String get settingsAudioDspTitle => 'Hang és hangszínszabályzó';

  @override
  String get settingsAudioDspOff => 'Ki';

  @override
  String settingsAudioDspActiveSummary(String db, String preset) {
    return 'Kiemelés +$db dB · $preset';
  }

  @override
  String get librarySelectItemPrompt =>
      'Válassz egy könyvet vagy podcastot a részletekhez';
}
