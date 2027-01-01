import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_de.dart';
import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_hi.dart';
import 'app_localizations_hu.dart';
import 'app_localizations_ja.dart';
import 'app_localizations_ko.dart';
import 'app_localizations_pt.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('de'),
    Locale('en'),
    Locale('es'),
    Locale('fr'),
    Locale('hi'),
    Locale('hu'),
    Locale('ja'),
    Locale('ko'),
    Locale('pt'),
    Locale('zh'),
  ];

  /// Application display title.
  ///
  /// In en, this message translates to:
  /// **'Shelf Plus'**
  String get appTitle;

  /// Bottom navigation label for Home tab.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// Bottom navigation label for Library tab.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get navLibrary;

  /// Bottom navigation label for Downloads tab.
  ///
  /// In en, this message translates to:
  /// **'Downloads'**
  String get navDownloads;

  /// Bottom navigation label for Settings tab.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// Placeholder title on Home screen.
  ///
  /// In en, this message translates to:
  /// **'Your listening shelf'**
  String get homeEmptyTitle;

  /// Empty state subtitle on Home screen.
  ///
  /// In en, this message translates to:
  /// **'Pull down to sync your Audiobookshelf library and start listening.'**
  String get homeEmptySubtitle;

  /// Hero section header on Home screen.
  ///
  /// In en, this message translates to:
  /// **'Continue listening'**
  String get homeContinueListening;

  /// In progress shelf title on Home screen.
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get homeInProgress;

  /// Recently added shelf title on Home screen.
  ///
  /// In en, this message translates to:
  /// **'Recently added'**
  String get homeRecentlyAdded;

  /// Locally downloaded books shelf title on Home screen.
  ///
  /// In en, this message translates to:
  /// **'Downloaded'**
  String get homeDownloaded;

  /// Recent series shelf title on Home screen.
  ///
  /// In en, this message translates to:
  /// **'Recent series'**
  String get homeRecentSeries;

  /// Genre categories section title on Home screen.
  ///
  /// In en, this message translates to:
  /// **'Browse by genre'**
  String get homeGenres;

  /// Authors section title on Home screen.
  ///
  /// In en, this message translates to:
  /// **'Authors'**
  String get homeAuthors;

  /// Action button label to view all items in a Home section.
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get homeSeeAll;

  /// Non-blocking banner shown when sync fails and cached books exist.
  ///
  /// In en, this message translates to:
  /// **'Offline — showing cached library'**
  String get homeOfflineBanner;

  /// Tooltip for manual refresh button on Home screen.
  ///
  /// In en, this message translates to:
  /// **'Sync library'**
  String get homeSyncTooltip;

  /// Remaining listening time label.
  ///
  /// In en, this message translates to:
  /// **'{time} left'**
  String bookTimeLeft(String time);

  /// Label shown when a book is completed.
  ///
  /// In en, this message translates to:
  /// **'Finished'**
  String get bookFinished;

  /// Placeholder title on Library screen.
  ///
  /// In en, this message translates to:
  /// **'Library browser'**
  String get libraryEmptyTitle;

  /// Empty state subtitle on Library screen.
  ///
  /// In en, this message translates to:
  /// **'Sync your Audiobookshelf server to browse books, series, authors, and collections.'**
  String get libraryEmptySubtitle;

  /// Search input placeholder on Library screen.
  ///
  /// In en, this message translates to:
  /// **'Search titles, authors, narrators, series…'**
  String get librarySearchHint;

  /// Browse mode label for Books.
  ///
  /// In en, this message translates to:
  /// **'Books'**
  String get libraryTabBooks;

  /// Browse mode label for Series.
  ///
  /// In en, this message translates to:
  /// **'Series'**
  String get libraryTabSeries;

  /// Browse mode label for Authors.
  ///
  /// In en, this message translates to:
  /// **'Authors'**
  String get libraryTabAuthors;

  /// Browse mode label for Collections.
  ///
  /// In en, this message translates to:
  /// **'Collections'**
  String get libraryTabCollections;

  /// Title for Sort and Filter bottom sheet.
  ///
  /// In en, this message translates to:
  /// **'Sort & Filter'**
  String get librarySortAndFilter;

  /// Sort section label.
  ///
  /// In en, this message translates to:
  /// **'Sort by'**
  String get librarySortLabel;

  /// Filter section label.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get libraryFilterLabel;

  /// Sort books alphabetically by title.
  ///
  /// In en, this message translates to:
  /// **'Title A–Z'**
  String get librarySortTitleAsc;

  /// Sort books alphabetically by author.
  ///
  /// In en, this message translates to:
  /// **'Author A–Z'**
  String get librarySortAuthorAsc;

  /// Sort books by newest added date.
  ///
  /// In en, this message translates to:
  /// **'Recently added'**
  String get librarySortAddedDesc;

  /// Sort books by longest duration.
  ///
  /// In en, this message translates to:
  /// **'Longest first'**
  String get librarySortDurationDesc;

  /// Show all books.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get libraryFilterAll;

  /// Show only in-progress books.
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get libraryFilterInProgress;

  /// Show only finished books.
  ///
  /// In en, this message translates to:
  /// **'Finished'**
  String get libraryFilterFinished;

  /// Show only unstarted books.
  ///
  /// In en, this message translates to:
  /// **'Not started'**
  String get libraryFilterNotStarted;

  /// Book count subtitle for series, authors, or collections.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 book} other{{count} books}}'**
  String libraryBookCount(int count);

  /// Empty state when search or filter yields no books.
  ///
  /// In en, this message translates to:
  /// **'No matching books'**
  String get libraryNoMatches;

  /// Empty state when a library has no series, authors, or collections.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet'**
  String get libraryNoGroups;

  /// Tooltip for clear search button.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get libraryClearSearchTooltip;

  /// Overview tab label on Book Detail screen.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get bookDetailOverviewTab;

  /// Chapters tab label on Book Detail screen.
  ///
  /// In en, this message translates to:
  /// **'Chapters'**
  String get bookDetailChaptersTab;

  /// Bookmarks tab label on Book Detail screen.
  ///
  /// In en, this message translates to:
  /// **'Bookmarks'**
  String get bookDetailBookmarksTab;

  /// Narrator attribution line.
  ///
  /// In en, this message translates to:
  /// **'Narrated by {narrators}'**
  String bookDetailNarratedBy(String narrators);

  /// Play action button for unstarted book.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get bookDetailPlay;

  /// Resume action button for in-progress book.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get bookDetailResume;

  /// Download action button on Book Detail screen.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get bookDetailDownload;

  /// Empty state for Chapters tab.
  ///
  /// In en, this message translates to:
  /// **'No chapters available'**
  String get bookDetailNoChapters;

  /// Empty state for Bookmarks tab.
  ///
  /// In en, this message translates to:
  /// **'No bookmarks yet'**
  String get bookDetailNoBookmarks;

  /// Fallback when book synopsis is empty.
  ///
  /// In en, this message translates to:
  /// **'No synopsis available for this audiobook.'**
  String get bookDetailNoDescription;

  /// Button label to expand a truncated book description.
  ///
  /// In en, this message translates to:
  /// **'Read more'**
  String get bookDetailReadMore;

  /// Button label to collapse an expanded book description.
  ///
  /// In en, this message translates to:
  /// **'Show less'**
  String get bookDetailShowLess;

  /// Metadata row label for publisher.
  ///
  /// In en, this message translates to:
  /// **'Publisher'**
  String get bookDetailPublisherLabel;

  /// Metadata row label for publication year.
  ///
  /// In en, this message translates to:
  /// **'Published'**
  String get bookDetailPublishedLabel;

  /// Metadata row label for genres.
  ///
  /// In en, this message translates to:
  /// **'Genres'**
  String get bookDetailGenresLabel;

  /// Metadata row label for series.
  ///
  /// In en, this message translates to:
  /// **'Series'**
  String get bookDetailSeriesLabel;

  /// Error state when a book detail cannot be loaded.
  ///
  /// In en, this message translates to:
  /// **'Book not found in local cache.'**
  String get bookDetailNotFound;

  /// Placeholder title on Downloads screen.
  ///
  /// In en, this message translates to:
  /// **'Offline downloads'**
  String get downloadsEmptyTitle;

  /// Placeholder subtitle on Downloads screen.
  ///
  /// In en, this message translates to:
  /// **'Background transfers and downloaded audiobooks will appear here.'**
  String get downloadsEmptySubtitle;

  /// Mini-player title when no audiobook is loaded.
  ///
  /// In en, this message translates to:
  /// **'Nothing playing'**
  String get miniPlayerIdleTitle;

  /// Mini-player subtitle when no audiobook is loaded.
  ///
  /// In en, this message translates to:
  /// **'Choose a book to start listening'**
  String get miniPlayerIdleSubtitle;

  /// Appearance section header in Settings.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get settingsAppearance;

  /// Label for theme mode selector.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get settingsThemeLabel;

  /// Follow system theme mode.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// Editorial light theme mode.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// Editorial dark theme mode.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// True-black AMOLED theme mode.
  ///
  /// In en, this message translates to:
  /// **'AMOLED'**
  String get themeAmoled;

  /// Environment/flavor section header in Settings.
  ///
  /// In en, this message translates to:
  /// **'Environment'**
  String get settingsEnvironment;

  /// Flavor row label in Settings.
  ///
  /// In en, this message translates to:
  /// **'Flavor'**
  String get settingsFlavorLabel;

  /// Bundle/application ID row label in Settings.
  ///
  /// In en, this message translates to:
  /// **'Application ID'**
  String get settingsBundleIdLabel;

  /// Server and account section header in Settings.
  ///
  /// In en, this message translates to:
  /// **'Server & Account'**
  String get settingsServerSection;

  /// Sign out button label in Settings.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get settingsSignOut;

  /// Sign out confirmation dialog title.
  ///
  /// In en, this message translates to:
  /// **'Sign out of server?'**
  String get settingsSignOutTitle;

  /// Sign out confirmation dialog body.
  ///
  /// In en, this message translates to:
  /// **'Stored credentials and custom proxy headers for this server will be removed from this device.'**
  String get settingsSignOutBody;

  /// Cancel action label.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get settingsCancel;

  /// Diagnostics row title in Settings.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics'**
  String get settingsDiagnosticsTitle;

  /// Diagnostics row subtitle in Settings.
  ///
  /// In en, this message translates to:
  /// **'Inspect and export redacted logs'**
  String get settingsDiagnosticsSubtitle;

  /// Displays the connected Audiobookshelf server version.
  ///
  /// In en, this message translates to:
  /// **'Server v{version}'**
  String settingsVersionPrefix(String version);

  /// Heading on the server setup and login screen.
  ///
  /// In en, this message translates to:
  /// **'Connect to Audiobookshelf'**
  String get loginTitle;

  /// Subtitle on the login screen.
  ///
  /// In en, this message translates to:
  /// **'Enter your server URL and account credentials. Subpaths and reverse-proxy headers are supported.'**
  String get loginSubtitle;

  /// Text field label for server URL.
  ///
  /// In en, this message translates to:
  /// **'Server URL'**
  String get loginServerUrlLabel;

  /// Hint text for server URL.
  ///
  /// In en, this message translates to:
  /// **'https://books.example.com'**
  String get loginServerUrlHint;

  /// Validation error for invalid or empty server URL.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid http:// or https:// server URL.'**
  String get loginServerUrlRequired;

  /// Button label to probe the server.
  ///
  /// In en, this message translates to:
  /// **'Test connection'**
  String get loginTestConnection;

  /// Button label while probing the server.
  ///
  /// In en, this message translates to:
  /// **'Testing…'**
  String get loginTestingConnection;

  /// Badge text when server probe succeeds with a version.
  ///
  /// In en, this message translates to:
  /// **'Connected ({version})'**
  String loginConnectedBadge(String version);

  /// Badge text when server probe succeeds without a version string.
  ///
  /// In en, this message translates to:
  /// **'Server reachable'**
  String get loginConnectedNoVersion;

  /// Expandable section title for custom proxy headers.
  ///
  /// In en, this message translates to:
  /// **'Custom HTTP headers'**
  String get loginCustomHeadersTitle;

  /// Subtitle for custom HTTP headers section.
  ///
  /// In en, this message translates to:
  /// **'Optional headers for Cloudflare Access or reverse proxies'**
  String get loginCustomHeadersSubtitle;

  /// Button to add a custom HTTP header row.
  ///
  /// In en, this message translates to:
  /// **'Add header'**
  String get loginAddHeader;

  /// Label for custom HTTP header name field.
  ///
  /// In en, this message translates to:
  /// **'Header name'**
  String get loginHeaderNameLabel;

  /// Label for custom HTTP header value field.
  ///
  /// In en, this message translates to:
  /// **'Header value'**
  String get loginHeaderValueLabel;

  /// Tooltip for removing a custom header row.
  ///
  /// In en, this message translates to:
  /// **'Remove header'**
  String get loginRemoveHeaderTooltip;

  /// Username field label.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get loginUsernameLabel;

  /// Validation error when username is empty.
  ///
  /// In en, this message translates to:
  /// **'Enter your username.'**
  String get loginUsernameRequired;

  /// Password field label.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get loginPasswordLabel;

  /// Validation error when password is empty.
  ///
  /// In en, this message translates to:
  /// **'Enter your password.'**
  String get loginPasswordRequired;

  /// Tooltip for password visibility icon button.
  ///
  /// In en, this message translates to:
  /// **'Toggle password visibility'**
  String get loginTogglePasswordTooltip;

  /// Sign in primary button label.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get loginSignIn;

  /// Sign in button label while request is in flight.
  ///
  /// In en, this message translates to:
  /// **'Signing in…'**
  String get loginSigningIn;

  /// Link to open diagnostics screen from login.
  ///
  /// In en, this message translates to:
  /// **'View diagnostic logs'**
  String get loginViewDiagnostics;

  /// Banner shown on login screen after refresh token expiration.
  ///
  /// In en, this message translates to:
  /// **'Your session expired. Sign in again to reconnect.'**
  String get loginSessionExpiredNotice;

  /// Error shown for malformed server URL.
  ///
  /// In en, this message translates to:
  /// **'The server URL is invalid. Include http:// or https://.'**
  String get authErrorInvalidUrl;

  /// Error shown when server cannot be contacted.
  ///
  /// In en, this message translates to:
  /// **'Could not reach the server. Check the URL and your network connection.'**
  String get authErrorUnreachable;

  /// Error shown on request timeout.
  ///
  /// In en, this message translates to:
  /// **'Connection timed out while waiting for the server.'**
  String get authErrorTimeout;

  /// Error shown on TLS certificate error.
  ///
  /// In en, this message translates to:
  /// **'TLS certificate check failed. Verify your server\'s HTTPS certificate.'**
  String get authErrorTls;

  /// Error shown when proxy returns 401/403 on probe.
  ///
  /// In en, this message translates to:
  /// **'Access was blocked by a proxy or gateway. Check your custom HTTP headers.'**
  String get authErrorProxyAuth;

  /// Error shown on invalid login credentials.
  ///
  /// In en, this message translates to:
  /// **'Invalid username or password.'**
  String get authErrorCredentials;

  /// Error shown when server response cannot be parsed as ABS.
  ///
  /// In en, this message translates to:
  /// **'The server did not return a valid Audiobookshelf response.'**
  String get authErrorInvalidResponse;

  /// Fallback error message.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong while contacting the server.'**
  String get authErrorUnknown;

  /// Diagnostics screen app bar title.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics'**
  String get diagnosticsTitle;

  /// Filter chip showing all log levels.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get diagnosticsFilterAll;

  /// Filter chip showing INFO and above.
  ///
  /// In en, this message translates to:
  /// **'Info+'**
  String get diagnosticsFilterInfo;

  /// Filter chip showing WARNING and above.
  ///
  /// In en, this message translates to:
  /// **'Warnings+'**
  String get diagnosticsFilterWarning;

  /// Filter chip showing SEVERE errors.
  ///
  /// In en, this message translates to:
  /// **'Errors'**
  String get diagnosticsFilterError;

  /// Tooltip for export logs button.
  ///
  /// In en, this message translates to:
  /// **'Export logs'**
  String get diagnosticsExportTooltip;

  /// Tooltip for clear logs button.
  ///
  /// In en, this message translates to:
  /// **'Clear logs'**
  String get diagnosticsClearTooltip;

  /// Empty state shown in Diagnostics screen.
  ///
  /// In en, this message translates to:
  /// **'No diagnostic logs matching this filter.'**
  String get diagnosticsEmpty;

  /// Snackbar shown when user tries to export an empty log buffer.
  ///
  /// In en, this message translates to:
  /// **'There are no logs to export yet.'**
  String get diagnosticsExportEmpty;

  /// Snackbar shown when exporting logs fails.
  ///
  /// In en, this message translates to:
  /// **'Could not export diagnostic logs.'**
  String get diagnosticsExportFailed;

  /// Screen title / accessibility label for the full audio player.
  ///
  /// In en, this message translates to:
  /// **'Now Playing'**
  String get playerTitle;

  /// Empty state title on the full player when no book is loaded.
  ///
  /// In en, this message translates to:
  /// **'Nothing playing right now'**
  String get playerNoActiveBook;

  /// Empty state subtitle on the full player.
  ///
  /// In en, this message translates to:
  /// **'Select any audiobook from your library to begin listening.'**
  String get playerNoActiveBookBody;

  /// Play button tooltip/label.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get playerPlay;

  /// Pause button tooltip/label.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get playerPause;

  /// Rewind transport button tooltip.
  ///
  /// In en, this message translates to:
  /// **'Rewind {seconds}s'**
  String playerRewindSeconds(int seconds);

  /// Fast-forward transport button tooltip.
  ///
  /// In en, this message translates to:
  /// **'Forward {seconds}s'**
  String playerForwardSeconds(int seconds);

  /// Previous chapter button tooltip.
  ///
  /// In en, this message translates to:
  /// **'Previous chapter'**
  String get playerPreviousChapter;

  /// Next chapter button tooltip.
  ///
  /// In en, this message translates to:
  /// **'Next chapter'**
  String get playerNextChapter;

  /// Scrubber mode chip for current chapter.
  ///
  /// In en, this message translates to:
  /// **'Chapter'**
  String get playerScrubChapter;

  /// Scrubber mode chip for entire book.
  ///
  /// In en, this message translates to:
  /// **'Full Book'**
  String get playerScrubBook;

  /// Playback speed pill label.
  ///
  /// In en, this message translates to:
  /// **'{speed}x'**
  String playerSpeedLabel(String speed);

  /// Playback speed bottom sheet title.
  ///
  /// In en, this message translates to:
  /// **'Playback speed'**
  String get playerSpeedSheetTitle;

  /// Skip silence toggle label inside speed/audio sheet.
  ///
  /// In en, this message translates to:
  /// **'Skip silence'**
  String get playerSkipSilenceLabel;

  /// Skip silence toggle subtitle.
  ///
  /// In en, this message translates to:
  /// **'Trim extended pauses between narration'**
  String get playerSkipSilenceSubtitle;

  /// Sleep timer action label.
  ///
  /// In en, this message translates to:
  /// **'Sleep timer'**
  String get playerSleepTimerLabel;

  /// Sleep timer off label.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get playerSleepOff;

  /// Sleep timer option for stopping at chapter boundary.
  ///
  /// In en, this message translates to:
  /// **'End of chapter'**
  String get playerSleepEndOfChapter;

  /// Sleep timer duration option.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min'**
  String playerSleepMinutes(int minutes);

  /// Banner shown during sleep timer fade/grace window.
  ///
  /// In en, this message translates to:
  /// **'Shake phone to extend +{minutes} min'**
  String playerSleepGraceHint(int minutes);

  /// Chapters bottom sheet title and action button label.
  ///
  /// In en, this message translates to:
  /// **'Chapters'**
  String get playerChaptersLabel;

  /// Bookmarks bottom sheet title and action button label.
  ///
  /// In en, this message translates to:
  /// **'Bookmarks'**
  String get playerBookmarksLabel;

  /// Button to create a bookmark at the current position.
  ///
  /// In en, this message translates to:
  /// **'Add bookmark'**
  String get playerAddBookmark;

  /// Input label for bookmark title.
  ///
  /// In en, this message translates to:
  /// **'Bookmark title'**
  String get playerBookmarkTitleLabel;

  /// Input label for optional bookmark note.
  ///
  /// In en, this message translates to:
  /// **'Note (optional)'**
  String get playerBookmarkNoteLabel;

  /// Confirm button for saving a bookmark.
  ///
  /// In en, this message translates to:
  /// **'Save bookmark'**
  String get playerSaveBookmark;

  /// Empty state inside bookmarks sheet.
  ///
  /// In en, this message translates to:
  /// **'No bookmarks saved for this book yet.'**
  String get playerNoBookmarks;

  /// Playback history bottom sheet title and action button label.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get playerHistoryLabel;

  /// Empty state inside playback history sheet.
  ///
  /// In en, this message translates to:
  /// **'No playback jumps recorded yet.'**
  String get playerNoHistory;

  /// Status chip/hint when smart rewind shifts resume position.
  ///
  /// In en, this message translates to:
  /// **'Rewound {seconds}s on resume'**
  String playerSmartRewindApplied(int seconds);

  /// Stream badge for direct file playback.
  ///
  /// In en, this message translates to:
  /// **'Direct Stream'**
  String get playerStreamDirect;

  /// Stream badge for transcoded HLS playback.
  ///
  /// In en, this message translates to:
  /// **'HLS Transcode'**
  String get playerStreamHls;

  /// Status text while player buffers.
  ///
  /// In en, this message translates to:
  /// **'Buffering…'**
  String get playerBuffering;

  /// Fallback error message when starting playback fails.
  ///
  /// In en, this message translates to:
  /// **'Could not start audio playback.'**
  String get playerPlaybackError;

  /// History reason badge for initial playback start.
  ///
  /// In en, this message translates to:
  /// **'Started'**
  String get playerHistoryReasonPlay;

  /// History reason badge for manual seek.
  ///
  /// In en, this message translates to:
  /// **'Scrubbed'**
  String get playerHistoryReasonSeek;

  /// History reason badge for chapter jump.
  ///
  /// In en, this message translates to:
  /// **'Chapter'**
  String get playerHistoryReasonChapter;

  /// History reason badge for pause.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get playerHistoryReasonPause;

  /// History reason badge for smart rewind.
  ///
  /// In en, this message translates to:
  /// **'Smart rewind'**
  String get playerHistoryReasonRewind;

  /// History reason badge for bookmark jump.
  ///
  /// In en, this message translates to:
  /// **'Bookmark'**
  String get playerHistoryReasonBookmark;

  /// Stream badge when playing offline downloaded files.
  ///
  /// In en, this message translates to:
  /// **'Downloaded'**
  String get playerStreamLocal;

  /// Total offline audio storage used on this device.
  ///
  /// In en, this message translates to:
  /// **'{size} used on device'**
  String downloadsStorageUsed(String size);

  /// Switch label restricting downloads to Wi-Fi networks.
  ///
  /// In en, this message translates to:
  /// **'Download on Wi-Fi only'**
  String get downloadsWifiOnlyTitle;

  /// Switch subtitle for Wi-Fi only downloads.
  ///
  /// In en, this message translates to:
  /// **'Pause transfers automatically on cellular networks'**
  String get downloadsWifiOnlySubtitle;

  /// Switch label to remove offline files when finished.
  ///
  /// In en, this message translates to:
  /// **'Auto-delete finished books'**
  String get downloadsAutoDeleteTitle;

  /// Switch subtitle for auto-deleting finished downloads.
  ///
  /// In en, this message translates to:
  /// **'Remove downloaded files once an audiobook is finished'**
  String get downloadsAutoDeleteSubtitle;

  /// Button to remove all downloaded offline audiobooks.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get downloadsClearAll;

  /// Download task status badge when queued.
  ///
  /// In en, this message translates to:
  /// **'Queued'**
  String get downloadsStatusQueued;

  /// Download task status badge when actively transferring.
  ///
  /// In en, this message translates to:
  /// **'Downloading'**
  String get downloadsStatusDownloading;

  /// Download task status badge when paused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get downloadsStatusPaused;

  /// Download task status badge when finished.
  ///
  /// In en, this message translates to:
  /// **'Downloaded'**
  String get downloadsStatusCompleted;

  /// Download task status badge when an error occurred.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get downloadsStatusFailed;

  /// Subtitle when a download is paused awaiting Wi-Fi.
  ///
  /// In en, this message translates to:
  /// **'Waiting for Wi-Fi'**
  String get downloadsWaitingForWifi;

  /// Action button to pause an active download.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get downloadsPause;

  /// Action button to resume a paused download.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get downloadsResume;

  /// Action button to retry a failed download.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get downloadsRetry;

  /// Action button to delete offline files.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get downloadsDelete;

  /// Confirmation dialog title when deleting offline book files.
  ///
  /// In en, this message translates to:
  /// **'Remove offline files?'**
  String get downloadsDeleteTitle;

  /// Confirmation dialog body when deleting offline book files.
  ///
  /// In en, this message translates to:
  /// **'This deletes downloaded audio from this device without affecting your Audiobookshelf server.'**
  String get downloadsDeleteBody;

  /// Cancel button in offline download confirmation dialog.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get downloadsCancel;

  /// Chip displaying queued offline sync mutations.
  ///
  /// In en, this message translates to:
  /// **'{count} pending sync'**
  String syncPendingBadge(int count);

  /// Button to flush queued offline sync mutations immediately.
  ///
  /// In en, this message translates to:
  /// **'Sync now'**
  String get syncNow;

  /// Warning banner title when local and server progress diverge.
  ///
  /// In en, this message translates to:
  /// **'Progress conflict detected'**
  String get syncConflictBannerTitle;

  /// Warning banner subtitle for diverged progress.
  ///
  /// In en, this message translates to:
  /// **'{count} audiobook(s) have newer progress on both this device and the server.'**
  String syncConflictBannerSubtitle(int count);

  /// Button to open the sync conflict resolution sheet.
  ///
  /// In en, this message translates to:
  /// **'Resolve'**
  String get syncConflictResolve;

  /// Title for the sync conflict resolution bottom sheet.
  ///
  /// In en, this message translates to:
  /// **'Choose listening position'**
  String get syncConflictSheetTitle;

  /// Label for local listening timestamp in conflict sheet.
  ///
  /// In en, this message translates to:
  /// **'This device'**
  String get syncConflictDeviceLabel;

  /// Label for server listening timestamp in conflict sheet.
  ///
  /// In en, this message translates to:
  /// **'Server'**
  String get syncConflictServerLabel;

  /// Button choosing local progress over server progress.
  ///
  /// In en, this message translates to:
  /// **'Keep device position'**
  String get syncConflictKeepDevice;

  /// Button choosing server progress over local progress.
  ///
  /// In en, this message translates to:
  /// **'Use server position'**
  String get syncConflictUseServer;

  /// Section header for playback preferences in Settings.
  ///
  /// In en, this message translates to:
  /// **'Playback'**
  String get settingsPlaybackSection;

  /// Label for skip backward duration selector.
  ///
  /// In en, this message translates to:
  /// **'Skip backward interval'**
  String get settingsSkipBackward;

  /// Label for skip forward duration selector.
  ///
  /// In en, this message translates to:
  /// **'Skip forward interval'**
  String get settingsSkipForward;

  /// Compact seconds label for skip interval chips.
  ///
  /// In en, this message translates to:
  /// **'{seconds}s'**
  String settingsSecondsShort(int seconds);

  /// Label for default playback speed slider.
  ///
  /// In en, this message translates to:
  /// **'Default playback speed'**
  String get settingsDefaultSpeed;

  /// Switch title for per-book speed memory.
  ///
  /// In en, this message translates to:
  /// **'Remember speed per book'**
  String get settingsRememberSpeedPerBook;

  /// Switch subtitle for per-book speed memory.
  ///
  /// In en, this message translates to:
  /// **'Restore each audiobook\'s last used speed when resuming'**
  String get settingsRememberSpeedPerBookSubtitle;

  /// Switch title for smart rewind on resume.
  ///
  /// In en, this message translates to:
  /// **'Smart rewind on resume'**
  String get settingsSmartRewind;

  /// Switch subtitle for smart rewind on resume.
  ///
  /// In en, this message translates to:
  /// **'Automatically rewind slightly after longer pauses'**
  String get settingsSmartRewindSubtitle;

  /// Label for smart rewind sensitivity selector.
  ///
  /// In en, this message translates to:
  /// **'Smart rewind sensitivity'**
  String get settingsSmartRewindSensitivity;

  /// Gentle smart rewind preset.
  ///
  /// In en, this message translates to:
  /// **'Gentle'**
  String get settingsSensitivityGentle;

  /// Balanced smart rewind preset.
  ///
  /// In en, this message translates to:
  /// **'Balanced'**
  String get settingsSensitivityBalanced;

  /// Aggressive smart rewind preset.
  ///
  /// In en, this message translates to:
  /// **'Aggressive'**
  String get settingsSensitivityAggressive;

  /// Section header for storage and download settings.
  ///
  /// In en, this message translates to:
  /// **'Storage & Downloads'**
  String get settingsStorageSection;

  /// List tile title showing downloaded audiobook storage usage.
  ///
  /// In en, this message translates to:
  /// **'Downloaded audiobooks'**
  String get settingsDownloadsStorageTitle;

  /// List tile title for clearing temporary and cover cache.
  ///
  /// In en, this message translates to:
  /// **'Temporary & cover cache'**
  String get settingsClearCacheTitle;

  /// Subtitle showing cached bytes on device.
  ///
  /// In en, this message translates to:
  /// **'{size} cached on device'**
  String settingsClearCacheSubtitle(String size);

  /// Button label to clear temporary and cover cache.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get settingsClearCacheAction;

  /// Snackbar confirmation after clearing cache.
  ///
  /// In en, this message translates to:
  /// **'Cache cleared'**
  String get settingsCacheCleared;

  /// Label for Bluetooth headset next/previous button behavior selector.
  ///
  /// In en, this message translates to:
  /// **'Headset next/previous button'**
  String get settingsHeadsetSkipAction;

  /// Option to skip to the next or previous chapter with headset buttons.
  ///
  /// In en, this message translates to:
  /// **'Skip chapter'**
  String get settingsHeadsetSkipActionChapter;

  /// Option to jump forward or backward by the skip interval with headset buttons.
  ///
  /// In en, this message translates to:
  /// **'Skip interval'**
  String get settingsHeadsetSkipActionInterval;

  /// Tooltip for Google Cast output button in the player.
  ///
  /// In en, this message translates to:
  /// **'Cast'**
  String get playerCastTooltip;

  /// Tooltip/semantic label for AirPlay output picker in the player.
  ///
  /// In en, this message translates to:
  /// **'AirPlay'**
  String get playerAirPlayTooltip;

  /// Status banner shown in the player when casting to a remote device.
  ///
  /// In en, this message translates to:
  /// **'Casting to {device}'**
  String playerCastingTo(String device);

  /// Button label to disconnect from the active Cast receiver.
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get playerDisconnectCast;

  /// Action tile to sign in to an additional Audiobookshelf server or account.
  ///
  /// In en, this message translates to:
  /// **'Add server or account'**
  String get settingsAddServer;

  /// Subheading for additional saved server accounts in Settings.
  ///
  /// In en, this message translates to:
  /// **'Saved servers'**
  String get settingsSavedServers;

  /// Badge indicating the currently active server account.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get settingsActiveBadge;

  /// Confirmation dialog title when removing a saved server account.
  ///
  /// In en, this message translates to:
  /// **'Remove server account?'**
  String get settingsRemoveServerTitle;

  /// Confirmation dialog body when removing a saved server account.
  ///
  /// In en, this message translates to:
  /// **'Removes {name} ({username}) and clears its stored credentials from this device.'**
  String settingsRemoveServerBody(String name, String username);

  /// Destructive confirm button label to remove a saved server.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get settingsRemoveServerAction;

  /// Snackbar shown after switching the active Audiobookshelf server.
  ///
  /// In en, this message translates to:
  /// **'Switched to {name}'**
  String settingsSwitchedServer(String name);

  /// Status label when connected to the Audiobookshelf server.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get serverStatusConnected;

  /// Status label when connected to a named Audiobookshelf server.
  ///
  /// In en, this message translates to:
  /// **'Connected to {server}'**
  String serverStatusConnectedTo(String server);

  /// Status label while establishing a connection to the Audiobookshelf server.
  ///
  /// In en, this message translates to:
  /// **'Connecting to server…'**
  String get serverStatusConnecting;

  /// Status label when disconnected from the Audiobookshelf server.
  ///
  /// In en, this message translates to:
  /// **'Disconnected from server'**
  String get serverStatusDisconnected;

  /// Status label when the device has no network connectivity.
  ///
  /// In en, this message translates to:
  /// **'Offline — disconnected from server'**
  String get serverStatusOffline;

  /// Action button label to retry connecting to the Audiobookshelf server.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get serverStatusRetry;

  /// Fallback button label for OpenID Connect SSO sign-in.
  ///
  /// In en, this message translates to:
  /// **'Sign in with SSO'**
  String get loginWithSso;

  /// Helper hint showing the mobile redirect URI to configure in Audiobookshelf OIDC settings.
  ///
  /// In en, this message translates to:
  /// **'Allowed mobile redirect URI: {uri}'**
  String loginOidcRedirectHint(String uri);

  /// Toggle in Settings to automatically play the next unfinished book in the series when a book finishes.
  ///
  /// In en, this message translates to:
  /// **'Auto-play next book in series'**
  String get settingsAutoPlayNextInSeries;

  /// Subtitle explaining auto-play next book in series.
  ///
  /// In en, this message translates to:
  /// **'Automatically start the next unfinished book in the series when the queue is empty.'**
  String get settingsAutoPlayNextInSeriesSubtitle;

  /// Title for the listening queue sheet.
  ///
  /// In en, this message translates to:
  /// **'Up Next'**
  String get queueTitle;

  /// Button label to clear all items from the Up Next queue.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get queueClear;

  /// Empty state title when no books are queued.
  ///
  /// In en, this message translates to:
  /// **'Your queue is empty'**
  String get queueEmptyTitle;

  /// Empty state subtitle for the listening queue.
  ///
  /// In en, this message translates to:
  /// **'Add books from Book Details to play them next.'**
  String get queueEmptySubtitle;

  /// Label for the next-in-series preview card in the queue sheet.
  ///
  /// In en, this message translates to:
  /// **'Auto-play next in series'**
  String get queueAutoPlayNextLabel;

  /// Tooltip for removing an item from the Up Next queue.
  ///
  /// In en, this message translates to:
  /// **'Remove from queue'**
  String get queueRemoveTooltip;

  /// Action to insert a book at the front of the Up Next queue.
  ///
  /// In en, this message translates to:
  /// **'Play Next'**
  String get queuePlayNext;

  /// Action to append a book to the end of the Up Next queue.
  ///
  /// In en, this message translates to:
  /// **'Add to Queue'**
  String get queueAddToQueue;

  /// Snackbar confirming a book was queued to play next.
  ///
  /// In en, this message translates to:
  /// **'Added to play next'**
  String get queueAddedNext;

  /// Snackbar confirming a book was appended to the queue.
  ///
  /// In en, this message translates to:
  /// **'Added to queue'**
  String get queueAddedLast;

  /// Browse mode tab label for narrators.
  ///
  /// In en, this message translates to:
  /// **'Narrators'**
  String get libraryTabNarrators;

  /// Browse mode tab label for user playlists.
  ///
  /// In en, this message translates to:
  /// **'Playlists'**
  String get libraryTabPlaylists;

  /// FAB label to create a new playlist.
  ///
  /// In en, this message translates to:
  /// **'New Playlist'**
  String get libraryNewPlaylist;

  /// FAB label to create a new collection.
  ///
  /// In en, this message translates to:
  /// **'New Collection'**
  String get libraryNewCollection;

  /// Dialog title for creating a playlist.
  ///
  /// In en, this message translates to:
  /// **'Create Playlist'**
  String get libraryCreatePlaylistTitle;

  /// Dialog title for creating a collection.
  ///
  /// In en, this message translates to:
  /// **'Create Collection'**
  String get libraryCreateCollectionTitle;

  /// Text field label for playlist or collection name.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get libraryNameLabel;

  /// Confirm button label for creating a playlist or collection.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get libraryCreateAction;

  /// Action label to rename a playlist or collection.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get libraryRenameAction;

  /// Confirm button label for saving edits.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get librarySaveAction;

  /// Action label to delete a playlist or collection.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get libraryDeleteAction;

  /// Overflow action to mark an audiobook as finished.
  ///
  /// In en, this message translates to:
  /// **'Mark as Finished'**
  String get bookDetailMarkFinished;

  /// Overflow action to mark an audiobook as unfinished.
  ///
  /// In en, this message translates to:
  /// **'Mark as Unfinished'**
  String get bookDetailMarkUnfinished;

  /// Snackbar shown after marking a book finished.
  ///
  /// In en, this message translates to:
  /// **'Marked as finished'**
  String get bookDetailMarkedFinished;

  /// Snackbar shown after marking a book unfinished.
  ///
  /// In en, this message translates to:
  /// **'Marked as unfinished'**
  String get bookDetailMarkedUnfinished;

  /// Overflow action to add or remove a book from playlists or collections.
  ///
  /// In en, this message translates to:
  /// **'Add to Playlist / Collection'**
  String get bookDetailAddToPlaylistOrCollection;

  /// AppBar title for the listening statistics dashboard.
  ///
  /// In en, this message translates to:
  /// **'Listening Stats'**
  String get statsTitle;

  /// Banner shown on the stats screen when using local offline fallback data.
  ///
  /// In en, this message translates to:
  /// **'Showing local listening activity while offline.'**
  String get statsOfflineNotice;

  /// KPI card label for total listening duration.
  ///
  /// In en, this message translates to:
  /// **'Total Time'**
  String get statsTotalTime;

  /// KPI card label for today's listening duration.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get statsToday;

  /// KPI card label for consecutive-day listening streak.
  ///
  /// In en, this message translates to:
  /// **'Current Streak'**
  String get statsCurrentStreak;

  /// KPI card label for number of finished audiobooks.
  ///
  /// In en, this message translates to:
  /// **'Books Finished'**
  String get statsBooksFinished;

  /// Compact day count for streak display.
  ///
  /// In en, this message translates to:
  /// **'{count}d'**
  String statsDaysCount(int count);

  /// Subtitle showing longest consecutive-day listening streak.
  ///
  /// In en, this message translates to:
  /// **'Best: {count}d'**
  String statsLongestStreak(int count);

  /// Section title above the daily listening bar chart.
  ///
  /// In en, this message translates to:
  /// **'Listening Activity'**
  String get statsActivityTitle;

  /// 7-day chart range segment label.
  ///
  /// In en, this message translates to:
  /// **'7d'**
  String get statsRange7Days;

  /// 30-day chart range segment label.
  ///
  /// In en, this message translates to:
  /// **'30d'**
  String get statsRange30Days;

  /// Section title for recent listening sessions.
  ///
  /// In en, this message translates to:
  /// **'Recent Sessions'**
  String get statsRecentSessions;

  /// Empty state message when there are no recent listening sessions.
  ///
  /// In en, this message translates to:
  /// **'No recent listening sessions yet.'**
  String get statsNoSessions;

  /// Section header for podcast preferences in Settings.
  ///
  /// In en, this message translates to:
  /// **'Podcasts'**
  String get settingsPodcastsSection;

  /// Label for global podcast auto-download latest episodes selector.
  ///
  /// In en, this message translates to:
  /// **'Auto-download latest episodes'**
  String get settingsPodcastAutoDownload;

  /// Disabled option for podcast auto-download.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get settingsPodcastAutoDownloadOff;

  /// Option to auto-download the latest N unplayed episodes.
  ///
  /// In en, this message translates to:
  /// **'Latest {count}'**
  String settingsPodcastAutoDownloadCount(int count);

  /// Switch title for deleting downloaded podcast episodes after finishing.
  ///
  /// In en, this message translates to:
  /// **'Auto-delete played episodes'**
  String get settingsPodcastAutoDeletePlayed;

  /// Switch subtitle for auto-deleting played podcast episodes.
  ///
  /// In en, this message translates to:
  /// **'Remove downloaded episode files once marked played'**
  String get settingsPodcastAutoDeletePlayedSubtitle;

  /// Episode count label on a podcast show header.
  ///
  /// In en, this message translates to:
  /// **'{count} episodes'**
  String podcastEpisodesCount(int count);

  /// Filter chip showing all podcast episodes.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get podcastFilterAll;

  /// Filter chip showing unplayed podcast episodes.
  ///
  /// In en, this message translates to:
  /// **'Unplayed'**
  String get podcastFilterUnplayed;

  /// Filter chip showing in-progress podcast episodes.
  ///
  /// In en, this message translates to:
  /// **'In progress'**
  String get podcastFilterInProgress;

  /// Filter chip showing downloaded podcast episodes.
  ///
  /// In en, this message translates to:
  /// **'Downloaded'**
  String get podcastFilterDownloaded;

  /// Sort option showing newest podcast episodes first.
  ///
  /// In en, this message translates to:
  /// **'Newest'**
  String get podcastSortNewest;

  /// Sort option showing oldest podcast episodes first.
  ///
  /// In en, this message translates to:
  /// **'Oldest'**
  String get podcastSortOldest;

  /// Empty state when no podcast episodes match the selected filter.
  ///
  /// In en, this message translates to:
  /// **'No episodes match this filter.'**
  String get podcastNoEpisodes;

  /// Title for per-show podcast settings bottom sheet.
  ///
  /// In en, this message translates to:
  /// **'Podcast settings'**
  String get podcastSettingsTitle;

  /// Option to inherit global podcast preference.
  ///
  /// In en, this message translates to:
  /// **'Use global setting'**
  String get podcastSettingsUseGlobal;

  /// Menu action to mark a podcast episode as played.
  ///
  /// In en, this message translates to:
  /// **'Mark as played'**
  String get podcastMarkPlayed;

  /// Menu action to mark a podcast episode as unplayed.
  ///
  /// In en, this message translates to:
  /// **'Mark as unplayed'**
  String get podcastMarkUnplayed;

  /// Browse label for podcast shows in Library.
  ///
  /// In en, this message translates to:
  /// **'Shows'**
  String get podcastShowsTab;

  /// Button label to open the companion e-book reader.
  ///
  /// In en, this message translates to:
  /// **'Read E-Book'**
  String get bookDetailReadEbook;

  /// Fallback title for the e-book reader screen.
  ///
  /// In en, this message translates to:
  /// **'E-Book Reader'**
  String get ebookReaderTitle;

  /// Status message while downloading a companion e-book.
  ///
  /// In en, this message translates to:
  /// **'Downloading e-book…'**
  String get ebookReaderDownloading;

  /// Error message when downloading or parsing an e-book fails.
  ///
  /// In en, this message translates to:
  /// **'Could not open e-book.'**
  String get ebookReaderError;

  /// Drawer title for EPUB table of contents.
  ///
  /// In en, this message translates to:
  /// **'Table of contents'**
  String get ebookReaderTocTitle;

  /// Bottom sheet title for e-book reader typography and theme settings.
  ///
  /// In en, this message translates to:
  /// **'Reader appearance'**
  String get ebookReaderAppearanceTitle;

  /// Label for font size slider in e-book reader.
  ///
  /// In en, this message translates to:
  /// **'Font size'**
  String get ebookReaderFontSize;

  /// Label for line spacing slider in e-book reader.
  ///
  /// In en, this message translates to:
  /// **'Line spacing'**
  String get ebookReaderLineHeight;

  /// Light theme option in e-book reader.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get ebookReaderThemeLight;

  /// Warm paper theme option in e-book reader.
  ///
  /// In en, this message translates to:
  /// **'Paper'**
  String get ebookReaderThemePaper;

  /// Dark theme option in e-book reader.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get ebookReaderThemeDark;

  /// True-black AMOLED theme option in e-book reader.
  ///
  /// In en, this message translates to:
  /// **'AMOLED'**
  String get ebookReaderThemeAmoled;

  /// Footer indicator showing current EPUB chapter index.
  ///
  /// In en, this message translates to:
  /// **'Chapter {current} of {total}'**
  String ebookReaderChapterProgress(int current, int total);

  /// Footer indicator showing current PDF page.
  ///
  /// In en, this message translates to:
  /// **'Page {current} of {total}'**
  String ebookReaderPageProgress(int current, int total);

  /// Button to go to previous EPUB chapter.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get ebookReaderPreviousChapter;

  /// Button to go to next EPUB chapter.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get ebookReaderNextChapter;

  /// Message shown when an e-book format is not EPUB or PDF.
  ///
  /// In en, this message translates to:
  /// **'Unsupported e-book format.'**
  String get ebookReaderUnsupportedFormat;

  /// Secondary button on login screen to enter standalone local files mode.
  ///
  /// In en, this message translates to:
  /// **'Use local files (no server)'**
  String get localModeUseLocalFiles;

  /// Display name for the standalone local device profile.
  ///
  /// In en, this message translates to:
  /// **'On This Device'**
  String get localModeProfileName;

  /// Section header in Settings for managing local audiobook folders.
  ///
  /// In en, this message translates to:
  /// **'Local Media Folders'**
  String get localModeSectionTitle;

  /// Button label to pick and import a local audiobook folder.
  ///
  /// In en, this message translates to:
  /// **'Import folder'**
  String get localModeImportFolder;

  /// Button label to rescan local audiobook folders.
  ///
  /// In en, this message translates to:
  /// **'Rescan'**
  String get localModeRescan;

  /// Empty state when no local folders have been added.
  ///
  /// In en, this message translates to:
  /// **'No local folders imported yet.'**
  String get localModeNoFolders;

  /// Action tile in Settings to switch to standalone local files mode.
  ///
  /// In en, this message translates to:
  /// **'Switch to local device files'**
  String get localModeSwitchToLocal;

  /// Progress text while scanning local audiobook folders.
  ///
  /// In en, this message translates to:
  /// **'Scanning local folders…'**
  String get localModeScanning;

  /// Summary count of scanned local audiobooks.
  ///
  /// In en, this message translates to:
  /// **'{count} local audiobooks'**
  String localModeBooksFound(int count);

  /// Title of the audio DSP and equalizer bottom sheet.
  ///
  /// In en, this message translates to:
  /// **'Audio & Equalizer'**
  String get playerAudioDspTitle;

  /// Tooltip for the audio effects and equalizer button.
  ///
  /// In en, this message translates to:
  /// **'Audio effects and equalizer'**
  String get playerAudioDspTooltip;

  /// Label for the volume boost slider.
  ///
  /// In en, this message translates to:
  /// **'Volume boost'**
  String get playerVolumeBoostLabel;

  /// Formatted volume boost decibel value.
  ///
  /// In en, this message translates to:
  /// **'+{db} dB'**
  String playerVolumeBoostValue(String db);

  /// Toggle label for spoken-word loudness normalization.
  ///
  /// In en, this message translates to:
  /// **'Loudness normalization'**
  String get playerLoudnessNormLabel;

  /// Subtitle explaining loudness normalization.
  ///
  /// In en, this message translates to:
  /// **'Even out quiet voices and loud passages'**
  String get playerLoudnessNormSubtitle;

  /// Toggle label for the 5-band equalizer.
  ///
  /// In en, this message translates to:
  /// **'Equalizer'**
  String get playerEqualizerLabel;

  /// Section label for equalizer presets.
  ///
  /// In en, this message translates to:
  /// **'Preset'**
  String get playerEqualizerPresetLabel;

  /// Flat equalizer preset label.
  ///
  /// In en, this message translates to:
  /// **'Flat'**
  String get playerEqPresetFlat;

  /// Voice boost equalizer preset label.
  ///
  /// In en, this message translates to:
  /// **'Voice boost'**
  String get playerEqPresetVoiceBoost;

  /// Bass boost equalizer preset label.
  ///
  /// In en, this message translates to:
  /// **'Bass boost'**
  String get playerEqPresetBassBoost;

  /// Treble boost equalizer preset label.
  ///
  /// In en, this message translates to:
  /// **'Treble boost'**
  String get playerEqPresetTrebleBoost;

  /// Late night equalizer preset label.
  ///
  /// In en, this message translates to:
  /// **'Late night'**
  String get playerEqPresetLateNight;

  /// Custom equalizer preset label.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get playerEqPresetCustom;

  /// Button label to reset all audio DSP settings to defaults.
  ///
  /// In en, this message translates to:
  /// **'Reset audio effects'**
  String get playerAudioDspReset;

  /// Settings tile title for audio boost and equalizer.
  ///
  /// In en, this message translates to:
  /// **'Audio & Equalizer'**
  String get settingsAudioDspTitle;

  /// Subtitle when audio DSP effects are disabled.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get settingsAudioDspOff;

  /// Summary subtitle when audio DSP effects are active.
  ///
  /// In en, this message translates to:
  /// **'Boost +{db} dB · {preset}'**
  String settingsAudioDspActiveSummary(String db, String preset);

  /// Placeholder text in the split-pane detail view before an item is selected.
  ///
  /// In en, this message translates to:
  /// **'Select a book or podcast to view details'**
  String get librarySelectItemPrompt;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
    'ar',
    'de',
    'en',
    'es',
    'fr',
    'hi',
    'hu',
    'ja',
    'ko',
    'pt',
    'zh',
  ].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'fr':
      return AppLocalizationsFr();
    case 'hi':
      return AppLocalizationsHi();
    case 'hu':
      return AppLocalizationsHu();
    case 'ja':
      return AppLocalizationsJa();
    case 'ko':
      return AppLocalizationsKo();
    case 'pt':
      return AppLocalizationsPt();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
