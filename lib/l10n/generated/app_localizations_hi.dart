// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Hindi (`hi`).
class AppLocalizationsHi extends AppLocalizations {
  AppLocalizationsHi([String locale = 'hi']) : super(locale);

  @override
  String get appTitle => 'Shelf Plus';

  @override
  String get navHome => 'होम';

  @override
  String get navLibrary => 'लाइब्रेरी';

  @override
  String get navDownloads => 'डाउनलोड';

  @override
  String get navSettings => 'सेटिंग्स';

  @override
  String get homeEmptyTitle => 'आपकी सुनने की शेल्फ';

  @override
  String get homeEmptySubtitle =>
      'अपनी Audiobookshelf लाइब्रेरी सिंक करने और सुनना शुरू करने के लिए नीचे खींचें।';

  @override
  String get homeContinueListening => 'सुनना जारी रखें';

  @override
  String get homeInProgress => 'जारी है';

  @override
  String get homeRecentlyAdded => 'हाल ही में जोड़े गए';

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
  String get homeOfflineBanner => 'ऑफ़लाइन — कैश की गई लाइब्रेरी दिख रही है';

  @override
  String get homeSyncTooltip => 'लाइब्रेरी सिंक करें';

  @override
  String bookTimeLeft(String time) {
    return '$time शेष';
  }

  @override
  String get bookFinished => 'समाप्त';

  @override
  String get libraryEmptyTitle => 'लाइब्रेरी ब्राउज़र';

  @override
  String get libraryEmptySubtitle =>
      'किताबें, सीरीज़, लेखक और कलेक्शन देखने के लिए अपना Audiobookshelf सर्वर सिंक करें।';

  @override
  String get librarySearchHint => 'शीर्षक, लेखक, वाचक, सीरीज़ खोजें…';

  @override
  String get libraryTabBooks => 'किताबें';

  @override
  String get libraryTabSeries => 'सीरीज़';

  @override
  String get libraryTabAuthors => 'लेखक';

  @override
  String get libraryTabCollections => 'कलेक्शन';

  @override
  String get librarySortAndFilter => 'क्रम और फ़िल्टर';

  @override
  String get librarySortLabel => 'क्रमबद्ध करें';

  @override
  String get libraryFilterLabel => 'फ़िल्टर';

  @override
  String get librarySortTitleAsc => 'शीर्षक A–Z';

  @override
  String get librarySortAuthorAsc => 'लेखक A–Z';

  @override
  String get librarySortAddedDesc => 'हाल ही में जोड़े गए';

  @override
  String get librarySortDurationDesc => 'सबसे लंबी पहले';

  @override
  String get libraryFilterAll => 'सभी';

  @override
  String get libraryFilterInProgress => 'जारी है';

  @override
  String get libraryFilterFinished => 'समाप्त';

  @override
  String get libraryFilterNotStarted => 'शुरू नहीं हुई';

  @override
  String libraryBookCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count किताबें',
      one: '1 किताब',
    );
    return '$_temp0';
  }

  @override
  String get libraryNoMatches => 'कोई मेल खाती किताब नहीं';

  @override
  String get libraryNoGroups => 'यहाँ अभी कुछ नहीं है';

  @override
  String get libraryClearSearchTooltip => 'खोज साफ़ करें';

  @override
  String get bookDetailOverviewTab => 'सारांश';

  @override
  String get bookDetailChaptersTab => 'अध्याय';

  @override
  String get bookDetailBookmarksTab => 'बुकमार्क';

  @override
  String bookDetailNarratedBy(String narrators) {
    return 'वाचक: $narrators';
  }

  @override
  String get bookDetailPlay => 'चलाएँ';

  @override
  String get bookDetailResume => 'जारी रखें';

  @override
  String get bookDetailDownload => 'डाउनलोड करें';

  @override
  String get bookDetailNoChapters => 'कोई अध्याय उपलब्ध नहीं है';

  @override
  String get bookDetailNoBookmarks => 'अभी कोई बुकमार्क नहीं';

  @override
  String get bookDetailNoDescription =>
      'इस ऑडियोबुक के लिए कोई विवरण उपलब्ध नहीं है।';

  @override
  String get bookDetailReadMore => 'Read more';

  @override
  String get bookDetailShowLess => 'Show less';

  @override
  String get bookDetailPublisherLabel => 'प्रकाशक';

  @override
  String get bookDetailPublishedLabel => 'प्रकाशित';

  @override
  String get bookDetailGenresLabel => 'शैलियाँ';

  @override
  String get bookDetailSeriesLabel => 'सीरीज़';

  @override
  String get bookDetailNotFound => 'स्थानीय कैश में किताब नहीं मिली।';

  @override
  String get downloadsEmptyTitle => 'ऑफ़लाइन डाउनलोड';

  @override
  String get downloadsEmptySubtitle =>
      'बैकग्राउंड ट्रांसफ़र और डाउनलोड की गई ऑडियोबुक यहाँ दिखाई देंगी।';

  @override
  String get miniPlayerIdleTitle => 'कुछ नहीं चल रहा';

  @override
  String get miniPlayerIdleSubtitle => 'सुनना शुरू करने के लिए कोई किताब चुनें';

  @override
  String get settingsAppearance => 'दिखावट';

  @override
  String get settingsThemeLabel => 'थीम';

  @override
  String get themeSystem => 'सिस्टम';

  @override
  String get themeLight => 'लाइट';

  @override
  String get themeDark => 'डार्क';

  @override
  String get themeAmoled => 'AMOLED';

  @override
  String get settingsEnvironment => 'वातावरण';

  @override
  String get settingsFlavorLabel => 'फ़्लेवर';

  @override
  String get settingsBundleIdLabel => 'ऐप ID';

  @override
  String get settingsServerSection => 'सर्वर और खाता';

  @override
  String get settingsSignOut => 'साइन आउट';

  @override
  String get settingsSignOutTitle => 'सर्वर से साइन आउट करें?';

  @override
  String get settingsSignOutBody =>
      'इस सर्वर के लिए सहेजे गए क्रेडेंशियल और कस्टम प्रॉक्सी हेडर इस डिवाइस से हटा दिए जाएँगे।';

  @override
  String get settingsCancel => 'रद्द करें';

  @override
  String get settingsDiagnosticsTitle => 'डायग्नोस्टिक्स';

  @override
  String get settingsDiagnosticsSubtitle =>
      'संपादित लॉग देखें और एक्सपोर्ट करें';

  @override
  String settingsVersionPrefix(String version) {
    return 'सर्वर v$version';
  }

  @override
  String get loginTitle => 'Audiobookshelf से कनेक्ट करें';

  @override
  String get loginSubtitle =>
      'अपना सर्वर URL और खाता क्रेडेंशियल दर्ज करें। सबपाथ और रिवर्स-प्रॉक्सी हेडर समर्थित हैं।';

  @override
  String get loginServerUrlLabel => 'सर्वर URL';

  @override
  String get loginServerUrlHint => 'https://books.example.com';

  @override
  String get loginServerUrlRequired =>
      'एक मान्य http:// या https:// सर्वर URL दर्ज करें।';

  @override
  String get loginTestConnection => 'कनेक्शन जांचें';

  @override
  String get loginTestingConnection => 'जांच हो रही है…';

  @override
  String loginConnectedBadge(String version) {
    return 'कनेक्टेड ($version)';
  }

  @override
  String get loginConnectedNoVersion => 'सर्वर उपलब्ध है';

  @override
  String get loginCustomHeadersTitle => 'कस्टम HTTP हेडर';

  @override
  String get loginCustomHeadersSubtitle =>
      'Cloudflare Access या रिवर्स प्रॉक्सी के लिए वैकल्पिक हेडर';

  @override
  String get loginAddHeader => 'हेडर जोड़ें';

  @override
  String get loginHeaderNameLabel => 'हेडर नाम';

  @override
  String get loginHeaderValueLabel => 'हेडर मान';

  @override
  String get loginRemoveHeaderTooltip => 'हेडर हटाएँ';

  @override
  String get loginUsernameLabel => 'उपयोगकर्ता नाम';

  @override
  String get loginUsernameRequired => 'अपना उपयोगकर्ता नाम दर्ज करें।';

  @override
  String get loginPasswordLabel => 'पासवर्ड';

  @override
  String get loginPasswordRequired => 'अपना पासवर्ड दर्ज करें।';

  @override
  String get loginTogglePasswordTooltip => 'पासवर्ड दिखाएँ या छिपाएँ';

  @override
  String get loginSignIn => 'साइन इन करें';

  @override
  String get loginSigningIn => 'साइन इन हो रहा है…';

  @override
  String get loginViewDiagnostics => 'डायग्नोस्टिक लॉग देखें';

  @override
  String get loginSessionExpiredNotice =>
      'आपका सत्र समाप्त हो गया। फिर से कनेक्ट करने के लिए साइन इन करें।';

  @override
  String get authErrorInvalidUrl =>
      'सर्वर URL अमान्य है। http:// या https:// शामिल करें।';

  @override
  String get authErrorUnreachable =>
      'सर्वर तक नहीं पहुँच सके। URL और नेटवर्क कनेक्शन जांचें।';

  @override
  String get authErrorTimeout =>
      'सर्वर की प्रतीक्षा करते समय कनेक्शन टाइम आउट हो गया।';

  @override
  String get authErrorTls =>
      'TLS प्रमाणपत्र जांच विफल। अपने सर्वर का HTTPS प्रमाणपत्र सत्यापित करें।';

  @override
  String get authErrorProxyAuth =>
      'प्रॉक्सी या गेटवे द्वारा पहुँच अवरुद्ध की गई। अपने कस्टम HTTP हेडर जांचें।';

  @override
  String get authErrorCredentials => 'अमान्य उपयोगकर्ता नाम या पासवर्ड।';

  @override
  String get authErrorInvalidResponse =>
      'सर्वर ने मान्य Audiobookshelf प्रतिक्रिया नहीं लौटाई।';

  @override
  String get authErrorUnknown => 'सर्वर से संपर्क करते समय कुछ गलत हो गया।';

  @override
  String get diagnosticsTitle => 'डायग्नोस्टिक्स';

  @override
  String get diagnosticsFilterAll => 'सभी';

  @override
  String get diagnosticsFilterInfo => 'जानकारी+';

  @override
  String get diagnosticsFilterWarning => 'चेतावनी+';

  @override
  String get diagnosticsFilterError => 'त्रुटियाँ';

  @override
  String get diagnosticsExportTooltip => 'लॉग एक्सपोर्ट करें';

  @override
  String get diagnosticsClearTooltip => 'लॉग साफ़ करें';

  @override
  String get diagnosticsEmpty =>
      'इस फ़िल्टर से मेल खाने वाला कोई डायग्नोस्टिक लॉग नहीं है।';

  @override
  String get diagnosticsExportEmpty =>
      'एक्सपोर्ट करने के लिए अभी कोई लॉग नहीं है।';

  @override
  String get diagnosticsExportFailed =>
      'डायग्नोस्टिक लॉग एक्सपोर्ट नहीं हो सके।';

  @override
  String get playerTitle => 'अभी चल रहा है';

  @override
  String get playerNoActiveBook => 'अभी कुछ नहीं चल रहा है';

  @override
  String get playerNoActiveBookBody =>
      'सुनना शुरू करने के लिए अपनी लाइब्रेरी से कोई भी ऑडियोबुक चुनें।';

  @override
  String get playerPlay => 'चलाएँ';

  @override
  String get playerPause => 'रोकें';

  @override
  String playerRewindSeconds(int seconds) {
    return '$seconds सेकंड पीछे';
  }

  @override
  String playerForwardSeconds(int seconds) {
    return '$seconds सेकंड आगे';
  }

  @override
  String get playerPreviousChapter => 'पिछला अध्याय';

  @override
  String get playerNextChapter => 'अगला अध्याय';

  @override
  String get playerScrubChapter => 'अध्याय';

  @override
  String get playerScrubBook => 'पूरी किताब';

  @override
  String playerSpeedLabel(String speed) {
    return '${speed}x';
  }

  @override
  String get playerSpeedSheetTitle => 'प्लेबैक गति';

  @override
  String get playerSkipSilenceLabel => 'सन्नाटा छोड़ें';

  @override
  String get playerSkipSilenceSubtitle => 'वाचन के बीच लंबे विराम को कम करें';

  @override
  String get playerSleepTimerLabel => 'स्लीप टाइमर';

  @override
  String get playerSleepOff => 'बंद';

  @override
  String get playerSleepEndOfChapter => 'अध्याय के अंत में';

  @override
  String playerSleepMinutes(int minutes) {
    return '$minutes मिनट';
  }

  @override
  String playerSleepGraceHint(int minutes) {
    return '+$minutes मिनट बढ़ाने के लिए फ़ोन हिलाएँ';
  }

  @override
  String get playerChaptersLabel => 'अध्याय';

  @override
  String get playerBookmarksLabel => 'बुकमार्क';

  @override
  String get playerAddBookmark => 'बुकमार्क जोड़ें';

  @override
  String get playerBookmarkTitleLabel => 'बुकमार्क शीर्षक';

  @override
  String get playerBookmarkNoteLabel => 'नोट (वैकल्पिक)';

  @override
  String get playerSaveBookmark => 'बुकमार्क सहेजें';

  @override
  String get playerNoBookmarks =>
      'इस किताब के लिए अभी कोई बुकमार्क सहेजा नहीं गया है।';

  @override
  String get playerHistoryLabel => 'इतिहास';

  @override
  String get playerNoHistory => 'अभी तक कोई प्लेबैक जंप दर्ज नहीं हुआ है।';

  @override
  String playerSmartRewindApplied(int seconds) {
    return 'फिर से शुरू करने पर $seconds सेकंड पीछे किया गया';
  }

  @override
  String get playerStreamDirect => 'डायरेक्ट स्ट्रीम';

  @override
  String get playerStreamHls => 'HLS ट्रांसकोड';

  @override
  String get playerBuffering => 'बफ़र हो रहा है…';

  @override
  String get playerPlaybackError => 'ऑडियो प्लेबैक शुरू नहीं हो सका।';

  @override
  String get playerHistoryReasonPlay => 'शुरू किया';

  @override
  String get playerHistoryReasonSeek => 'स्क्रब किया';

  @override
  String get playerHistoryReasonChapter => 'अध्याय';

  @override
  String get playerHistoryReasonPause => 'रोका गया';

  @override
  String get playerHistoryReasonRewind => 'स्मार्ट रिवाइंड';

  @override
  String get playerHistoryReasonBookmark => 'बुकमार्क';

  @override
  String get playerStreamLocal => 'डाउनलोड किया गया';

  @override
  String downloadsStorageUsed(String size) {
    return 'डिवाइस पर $size उपयोग किया गया';
  }

  @override
  String get downloadsWifiOnlyTitle => 'केवल Wi-Fi पर डाउनलोड करें';

  @override
  String get downloadsWifiOnlySubtitle =>
      'मोबाइल नेटवर्क पर ट्रांसफ़र अपने आप रोकें';

  @override
  String get downloadsAutoDeleteTitle => 'समाप्त किताबें स्वतः हटाएँ';

  @override
  String get downloadsAutoDeleteSubtitle =>
      'ऑडियोबुक समाप्त होने पर डाउनलोड की गई फ़ाइलें हटाएँ';

  @override
  String get downloadsClearAll => 'सभी साफ़ करें';

  @override
  String get downloadsStatusQueued => 'कतार में';

  @override
  String get downloadsStatusDownloading => 'डाउनलोड हो रहा है';

  @override
  String get downloadsStatusPaused => 'रुका हुआ';

  @override
  String get downloadsStatusCompleted => 'डाउनलोड हो गया';

  @override
  String get downloadsStatusFailed => 'विफल';

  @override
  String get downloadsWaitingForWifi => 'Wi-Fi की प्रतीक्षा';

  @override
  String get downloadsPause => 'रोकें';

  @override
  String get downloadsResume => 'जारी रखें';

  @override
  String get downloadsRetry => 'पुनः प्रयास करें';

  @override
  String get downloadsDelete => 'हटाएँ';

  @override
  String get downloadsDeleteTitle => 'ऑफ़लाइन फ़ाइलें हटाएँ?';

  @override
  String get downloadsDeleteBody =>
      'यह आपके Audiobookshelf सर्वर को प्रभावित किए बिना इस डिवाइस से डाउनलोड किया गया ऑडियो हटा देता है।';

  @override
  String get downloadsCancel => 'रद्द करें';

  @override
  String syncPendingBadge(int count) {
    return '$count सिंक लंबित';
  }

  @override
  String get syncNow => 'अभी सिंक करें';

  @override
  String get syncConflictBannerTitle => 'प्रगति विरोधाभास मिला';

  @override
  String syncConflictBannerSubtitle(int count) {
    return '$count ऑडियोबुक में इस डिवाइस और सर्वर दोनों पर नई प्रगति है।';
  }

  @override
  String get syncConflictResolve => 'हल करें';

  @override
  String get syncConflictSheetTitle => 'सुनने की स्थिति चुनें';

  @override
  String get syncConflictDeviceLabel => 'यह डिवाइस';

  @override
  String get syncConflictServerLabel => 'सर्वर';

  @override
  String get syncConflictKeepDevice => 'डिवाइस की स्थिति रखें';

  @override
  String get syncConflictUseServer => 'सर्वर की स्थिति उपयोग करें';

  @override
  String get settingsPlaybackSection => 'प्लेबैक';

  @override
  String get settingsSkipBackward => 'पीछे जाने का अंतराल';

  @override
  String get settingsSkipForward => 'आगे जाने का अंतराल';

  @override
  String settingsSecondsShort(int seconds) {
    return '$secondsसे';
  }

  @override
  String get settingsDefaultSpeed => 'डिफ़ॉल्ट प्लेबैक गति';

  @override
  String get settingsRememberSpeedPerBook => 'प्रति पुस्तक गति याद रखें';

  @override
  String get settingsRememberSpeedPerBookSubtitle =>
      'फिर से शुरू करते समय प्रत्येक ऑडियोबुक की अंतिम गति पुनर्स्थापित करें';

  @override
  String get settingsSmartRewind => 'पुनः आरंभ पर स्मार्ट रिवाइंड';

  @override
  String get settingsSmartRewindSubtitle =>
      'लंबे विराम के बाद स्वचालित रूप से थोड़ा पीछे जाएं';

  @override
  String get settingsSmartRewindSensitivity => 'स्मार्ट रिवाइंड संवेदनशीलता';

  @override
  String get settingsSensitivityGentle => 'हल्का';

  @override
  String get settingsSensitivityBalanced => 'संतुलित';

  @override
  String get settingsSensitivityAggressive => 'तीव्र';

  @override
  String get settingsStorageSection => 'स्टोरेज और डाउनलोड';

  @override
  String get settingsDownloadsStorageTitle => 'डाउनलोड की गई ऑडियोबुक';

  @override
  String get settingsClearCacheTitle => 'अस्थायी और कवर कैश';

  @override
  String settingsClearCacheSubtitle(String size) {
    return 'डिवाइस पर $size कैश किया गया';
  }

  @override
  String get settingsClearCacheAction => 'साफ़ करें';

  @override
  String get settingsCacheCleared => 'कैश साफ़ हो गया';

  @override
  String get settingsHeadsetSkipAction => 'हेडसेट अगला/पिछला बटन';

  @override
  String get settingsHeadsetSkipActionChapter => 'अध्याय बदलें';

  @override
  String get settingsHeadsetSkipActionInterval => 'अंतराल स्किप करें';

  @override
  String get playerCastTooltip => 'कास्ट करें';

  @override
  String get playerAirPlayTooltip => 'AirPlay';

  @override
  String playerCastingTo(String device) {
    return '$device पर कास्ट हो रहा है';
  }

  @override
  String get playerDisconnectCast => 'डिस्कनेक्ट करें';

  @override
  String get settingsAddServer => 'सर्वर या खाता जोड़ें';

  @override
  String get settingsSavedServers => 'सहेजे गए सर्वर';

  @override
  String get settingsActiveBadge => 'सक्रिय';

  @override
  String get settingsRemoveServerTitle => 'सर्वर खाता हटाएं?';

  @override
  String settingsRemoveServerBody(String name, String username) {
    return '$name ($username) को हटाता है और इस डिवाइस से इसके सहेजे गए क्रेडेंशियल साफ़ करता है।';
  }

  @override
  String get settingsRemoveServerAction => 'हटाएं';

  @override
  String settingsSwitchedServer(String name) {
    return '$name पर स्विच किया गया';
  }

  @override
  String get serverStatusConnected => 'कनेक्टेड';

  @override
  String serverStatusConnectedTo(String server) {
    return '$server से कनेक्टेड';
  }

  @override
  String get serverStatusConnecting => 'सर्वर से कनेक्ट हो रहा है…';

  @override
  String get serverStatusDisconnected => 'सर्वर से डिस्कनेक्ट';

  @override
  String get serverStatusOffline => 'ऑफ़लाइन — सर्वर से डिस्कनेक्ट';

  @override
  String get serverStatusRetry => 'पुनः प्रयास करें';

  @override
  String get loginWithSso => 'SSO से साइन इन करें';

  @override
  String loginOidcRedirectHint(String uri) {
    return 'अनुमत मोबाइल रीडायरेक्ट URI: $uri';
  }

  @override
  String get settingsAutoPlayNextInSeries =>
      'श्रृंखला की अगली पुस्तक स्वतः चलाएं';

  @override
  String get settingsAutoPlayNextInSeriesSubtitle =>
      'कतार खाली होने पर श्रृंखला की अगली अधूरी पुस्तक स्वतः शुरू करें।';

  @override
  String get queueTitle => 'अगला';

  @override
  String get queueClear => 'साफ़ करें';

  @override
  String get queueEmptyTitle => 'आपकी कतार खाली है';

  @override
  String get queueEmptySubtitle =>
      'अगला चलाने के लिए पुस्तक विवरण से पुस्तकें जोड़ें।';

  @override
  String get queueAutoPlayNextLabel => 'श्रृंखला में अगला';

  @override
  String get queueRemoveTooltip => 'कतार से हटाएं';

  @override
  String get queuePlayNext => 'अगला चलाएं';

  @override
  String get queueAddToQueue => 'कतार में जोड़ें';

  @override
  String get queueAddedNext => 'अगला चलाने के लिए जोड़ा गया';

  @override
  String get queueAddedLast => 'कतार में जोड़ा गया';

  @override
  String get libraryTabNarrators => 'वाचक';

  @override
  String get libraryTabPlaylists => 'प्लेलिस्ट';

  @override
  String get libraryNewPlaylist => 'नई प्लेलिस्ट';

  @override
  String get libraryNewCollection => 'नया संग्रह';

  @override
  String get libraryCreatePlaylistTitle => 'प्लेलिस्ट बनाएं';

  @override
  String get libraryCreateCollectionTitle => 'संग्रह बनाएं';

  @override
  String get libraryNameLabel => 'नाम';

  @override
  String get libraryCreateAction => 'बनाएं';

  @override
  String get libraryRenameAction => 'नाम बदलें';

  @override
  String get librarySaveAction => 'सहेजें';

  @override
  String get libraryDeleteAction => 'हटाएं';

  @override
  String get bookDetailMarkFinished => 'पूर्ण चिह्नित करें';

  @override
  String get bookDetailMarkUnfinished => 'अपूर्ण चिह्नित करें';

  @override
  String get bookDetailMarkedFinished => 'पूर्ण चिह्नित किया गया';

  @override
  String get bookDetailMarkedUnfinished => 'अपूर्ण चिह्नित किया गया';

  @override
  String get bookDetailAddToPlaylistOrCollection =>
      'प्लेलिस्ट / संग्रह में जोड़ें';

  @override
  String get statsTitle => 'सुनने के आंकड़े';

  @override
  String get statsOfflineNotice =>
      'ऑफ़लाइन होने पर स्थानीय गतिविधि दिखाई जा रही है।';

  @override
  String get statsTotalTime => 'कुल समय';

  @override
  String get statsToday => 'आज';

  @override
  String get statsCurrentStreak => 'वर्तमान क्रम';

  @override
  String get statsBooksFinished => 'पूर्ण पुस्तकें';

  @override
  String statsDaysCount(int count) {
    return '$count दिन';
  }

  @override
  String statsLongestStreak(int count) {
    return 'सर्वश्रेष्ठ: $count दिन';
  }

  @override
  String get statsActivityTitle => 'सुनने की गतिविधि';

  @override
  String get statsRange7Days => '7 दिन';

  @override
  String get statsRange30Days => '30 दिन';

  @override
  String get statsRecentSessions => 'हाल के सत्र';

  @override
  String get statsNoSessions => 'अभी तक कोई हालिया सत्र नहीं।';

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
  String get playerAudioDspTitle => 'ऑडियो और इक्वलाइज़र';

  @override
  String get playerAudioDspTooltip => 'ऑडियो प्रभाव और इक्वलाइज़र';

  @override
  String get playerVolumeBoostLabel => 'वॉल्यूम बूस्ट';

  @override
  String playerVolumeBoostValue(String db) {
    return '+$db dB';
  }

  @override
  String get playerLoudnessNormLabel => 'लाउडनेस नॉर्मलाइज़ेशन';

  @override
  String get playerLoudnessNormSubtitle =>
      'धीमी आवाज़ों और तेज़ हिस्सों को संतुलित करें';

  @override
  String get playerEqualizerLabel => 'इक्वलाइज़र';

  @override
  String get playerEqualizerPresetLabel => 'प्रीसेट';

  @override
  String get playerEqPresetFlat => 'फ़्लैट';

  @override
  String get playerEqPresetVoiceBoost => 'वॉइस बूस्ट';

  @override
  String get playerEqPresetBassBoost => 'बेस बूस्ट';

  @override
  String get playerEqPresetTrebleBoost => 'ट्रेबल बूस्ट';

  @override
  String get playerEqPresetLateNight => 'लेट नाइट';

  @override
  String get playerEqPresetCustom => 'कस्टम';

  @override
  String get playerAudioDspReset => 'ऑडियो प्रभाव रीसेट करें';

  @override
  String get settingsAudioDspTitle => 'ऑडियो और इक्वलाइज़र';

  @override
  String get settingsAudioDspOff => 'बंद';

  @override
  String settingsAudioDspActiveSummary(String db, String preset) {
    return 'बूस्ट +$db dB · $preset';
  }

  @override
  String get librarySelectItemPrompt =>
      'विवरण देखने के लिए कोई पुस्तक या पॉडकास्ट चुनें';
}
