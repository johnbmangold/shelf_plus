// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appTitle => 'Shelf Plus';

  @override
  String get navHome => '首页';

  @override
  String get navLibrary => '书库';

  @override
  String get navDownloads => '下载';

  @override
  String get navSettings => '设置';

  @override
  String get homeEmptyTitle => '你的收听书架';

  @override
  String get homeEmptySubtitle => '下拉同步你的 Audiobookshelf 书库并开始收听。';

  @override
  String get homeContinueListening => '继续收听';

  @override
  String get homeInProgress => '收听中';

  @override
  String get homeRecentlyAdded => '最近添加';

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
  String get homeOfflineBanner => '离线 — 正在显示缓存书库';

  @override
  String get homeSyncTooltip => '同步书库';

  @override
  String bookTimeLeft(String time) {
    return '剩余 $time';
  }

  @override
  String get bookFinished => '已听完';

  @override
  String get libraryEmptyTitle => '书库浏览';

  @override
  String get libraryEmptySubtitle => '同步你的 Audiobookshelf 服务器以浏览书籍、系列、作者和合集。';

  @override
  String get librarySearchHint => '搜索书名、作者、演播者、系列…';

  @override
  String get libraryTabBooks => '书籍';

  @override
  String get libraryTabSeries => '系列';

  @override
  String get libraryTabAuthors => '作者';

  @override
  String get libraryTabCollections => '合集';

  @override
  String get librarySortAndFilter => '排序与筛选';

  @override
  String get librarySortLabel => '排序方式';

  @override
  String get libraryFilterLabel => '筛选';

  @override
  String get librarySortTitleAsc => '书名 A–Z';

  @override
  String get librarySortAuthorAsc => '作者 A–Z';

  @override
  String get librarySortAddedDesc => '最近添加';

  @override
  String get librarySortDurationDesc => '时长最长优先';

  @override
  String get libraryFilterAll => '全部';

  @override
  String get libraryFilterInProgress => '收听中';

  @override
  String get libraryFilterFinished => '已听完';

  @override
  String get libraryFilterNotStarted => '未开始';

  @override
  String libraryBookCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 本书',
    );
    return '$_temp0';
  }

  @override
  String get libraryNoMatches => '没有匹配的书籍';

  @override
  String get libraryNoGroups => '这里还没有内容';

  @override
  String get libraryClearSearchTooltip => '清除搜索';

  @override
  String get bookDetailOverviewTab => '概览';

  @override
  String get bookDetailChaptersTab => '章节';

  @override
  String get bookDetailBookmarksTab => '书签';

  @override
  String bookDetailNarratedBy(String narrators) {
    return '演播：$narrators';
  }

  @override
  String get bookDetailPlay => '播放';

  @override
  String get bookDetailResume => '继续';

  @override
  String get bookDetailDownload => '下载';

  @override
  String get bookDetailNoChapters => '暂无可用章节';

  @override
  String get bookDetailNoBookmarks => '暂无书签';

  @override
  String get bookDetailNoDescription => '此有声书暂无简介。';

  @override
  String get bookDetailReadMore => 'Read more';

  @override
  String get bookDetailShowLess => 'Show less';

  @override
  String get bookDetailPublisherLabel => '出版社';

  @override
  String get bookDetailPublishedLabel => '出版年份';

  @override
  String get bookDetailGenresLabel => '类型';

  @override
  String get bookDetailSeriesLabel => '系列';

  @override
  String get bookDetailNotFound => '本地缓存中未找到该书籍。';

  @override
  String get downloadsEmptyTitle => '离线下载';

  @override
  String get downloadsEmptySubtitle => '后台传输和已下载的有声书将显示在这里。';

  @override
  String get miniPlayerIdleTitle => '当前未播放';

  @override
  String get miniPlayerIdleSubtitle => '选择一本书开始收听';

  @override
  String get settingsAppearance => '外观';

  @override
  String get settingsThemeLabel => '主题';

  @override
  String get themeSystem => '跟随系统';

  @override
  String get themeLight => '浅色';

  @override
  String get themeDark => '深色';

  @override
  String get themeAmoled => 'AMOLED';

  @override
  String get settingsEnvironment => '环境';

  @override
  String get settingsFlavorLabel => '构建风味';

  @override
  String get settingsBundleIdLabel => '应用 ID';

  @override
  String get settingsServerSection => '服务器与账户';

  @override
  String get settingsSignOut => '退出登录';

  @override
  String get settingsSignOutTitle => '退出服务器登录？';

  @override
  String get settingsSignOutBody => '此设备上保存的该服务器凭据和自定义代理请求头将被移除。';

  @override
  String get settingsCancel => '取消';

  @override
  String get settingsDiagnosticsTitle => '诊断';

  @override
  String get settingsDiagnosticsSubtitle => '查看并导出脱敏日志';

  @override
  String settingsVersionPrefix(String version) {
    return '服务器 v$version';
  }

  @override
  String get loginTitle => '连接到 Audiobookshelf';

  @override
  String get loginSubtitle => '输入你的服务器 URL 和账户凭据。支持子路径和反向代理请求头。';

  @override
  String get loginServerUrlLabel => '服务器 URL';

  @override
  String get loginServerUrlHint => 'https://books.example.com';

  @override
  String get loginServerUrlRequired => '请输入有效的 http:// 或 https:// 服务器 URL。';

  @override
  String get loginTestConnection => '测试连接';

  @override
  String get loginTestingConnection => '正在测试…';

  @override
  String loginConnectedBadge(String version) {
    return '已连接 ($version)';
  }

  @override
  String get loginConnectedNoVersion => '服务器可达';

  @override
  String get loginCustomHeadersTitle => '自定义 HTTP 请求头';

  @override
  String get loginCustomHeadersSubtitle => '用于 Cloudflare Access 或反向代理的可选请求头';

  @override
  String get loginAddHeader => '添加请求头';

  @override
  String get loginHeaderNameLabel => '请求头名称';

  @override
  String get loginHeaderValueLabel => '请求头值';

  @override
  String get loginRemoveHeaderTooltip => '移除请求头';

  @override
  String get loginUsernameLabel => '用户名';

  @override
  String get loginUsernameRequired => '请输入你的用户名。';

  @override
  String get loginPasswordLabel => '密码';

  @override
  String get loginPasswordRequired => '请输入你的密码。';

  @override
  String get loginTogglePasswordTooltip => '切换密码可见性';

  @override
  String get loginSignIn => '登录';

  @override
  String get loginSigningIn => '正在登录…';

  @override
  String get loginViewDiagnostics => '查看诊断日志';

  @override
  String get loginSessionExpiredNotice => '你的会话已过期，请重新登录以连接。';

  @override
  String get authErrorInvalidUrl => '服务器 URL 无效，请包含 http:// 或 https://。';

  @override
  String get authErrorUnreachable => '无法连接到服务器，请检查 URL 和网络连接。';

  @override
  String get authErrorTimeout => '等待服务器响应超时。';

  @override
  String get authErrorTls => 'TLS 证书验证失败，请检查服务器的 HTTPS 证书。';

  @override
  String get authErrorProxyAuth => '访问被代理或网关拦截，请检查你的自定义 HTTP 请求头。';

  @override
  String get authErrorCredentials => '用户名或密码无效。';

  @override
  String get authErrorInvalidResponse => '服务器未返回有效的 Audiobookshelf 响应。';

  @override
  String get authErrorUnknown => '联系服务器时发生错误。';

  @override
  String get diagnosticsTitle => '诊断';

  @override
  String get diagnosticsFilterAll => '全部';

  @override
  String get diagnosticsFilterInfo => '信息+';

  @override
  String get diagnosticsFilterWarning => '警告+';

  @override
  String get diagnosticsFilterError => '错误';

  @override
  String get diagnosticsExportTooltip => '导出日志';

  @override
  String get diagnosticsClearTooltip => '清除日志';

  @override
  String get diagnosticsEmpty => '没有符合此筛选条件的诊断日志。';

  @override
  String get diagnosticsExportEmpty => '暂无可导出的日志。';

  @override
  String get diagnosticsExportFailed => '无法导出诊断日志。';

  @override
  String get playerTitle => '正在播放';

  @override
  String get playerNoActiveBook => '当前没有正在播放的内容';

  @override
  String get playerNoActiveBookBody => '从你的书库中选择任意有声书即可开始收听。';

  @override
  String get playerPlay => '播放';

  @override
  String get playerPause => '暂停';

  @override
  String playerRewindSeconds(int seconds) {
    return '快退 $seconds 秒';
  }

  @override
  String playerForwardSeconds(int seconds) {
    return '快进 $seconds 秒';
  }

  @override
  String get playerPreviousChapter => '上一章';

  @override
  String get playerNextChapter => '下一章';

  @override
  String get playerScrubChapter => '当前章节';

  @override
  String get playerScrubBook => '整本书';

  @override
  String playerSpeedLabel(String speed) {
    return '${speed}x';
  }

  @override
  String get playerSpeedSheetTitle => '播放速度';

  @override
  String get playerSkipSilenceLabel => '跳过静音';

  @override
  String get playerSkipSilenceSubtitle => '裁剪朗读之间的较长停顿';

  @override
  String get playerSleepTimerLabel => '睡眠定时器';

  @override
  String get playerSleepOff => '关闭';

  @override
  String get playerSleepEndOfChapter => '本章节结束';

  @override
  String playerSleepMinutes(int minutes) {
    return '$minutes 分钟';
  }

  @override
  String playerSleepGraceHint(int minutes) {
    return '摇晃手机可延长 +$minutes 分钟';
  }

  @override
  String get playerChaptersLabel => '章节';

  @override
  String get playerBookmarksLabel => '书签';

  @override
  String get playerAddBookmark => '添加书签';

  @override
  String get playerBookmarkTitleLabel => '书签标题';

  @override
  String get playerBookmarkNoteLabel => '备注（可选）';

  @override
  String get playerSaveBookmark => '保存书签';

  @override
  String get playerNoBookmarks => '此书尚未保存任何书签。';

  @override
  String get playerHistoryLabel => '历史记录';

  @override
  String get playerNoHistory => '尚未记录播放跳转。';

  @override
  String playerSmartRewindApplied(int seconds) {
    return '恢复播放时已智能回退 $seconds 秒';
  }

  @override
  String get playerStreamDirect => '直接串流';

  @override
  String get playerStreamHls => 'HLS 转码';

  @override
  String get playerBuffering => '正在缓冲…';

  @override
  String get playerPlaybackError => '无法开始音频播放。';

  @override
  String get playerHistoryReasonPlay => '开始';

  @override
  String get playerHistoryReasonSeek => '拖动进度';

  @override
  String get playerHistoryReasonChapter => '章节';

  @override
  String get playerHistoryReasonPause => '暂停';

  @override
  String get playerHistoryReasonRewind => '智能回退';

  @override
  String get playerHistoryReasonBookmark => '书签';

  @override
  String get playerStreamLocal => '已下载';

  @override
  String downloadsStorageUsed(String size) {
    return '设备已用 $size';
  }

  @override
  String get downloadsWifiOnlyTitle => '仅在 Wi-Fi 下下载';

  @override
  String get downloadsWifiOnlySubtitle => '在移动网络下自动暂停传输';

  @override
  String get downloadsAutoDeleteTitle => '自动删除已听完的书籍';

  @override
  String get downloadsAutoDeleteSubtitle => '有声书听完后自动移除已下载的文件';

  @override
  String get downloadsClearAll => '全部清除';

  @override
  String get downloadsStatusQueued => '排队中';

  @override
  String get downloadsStatusDownloading => '下载中';

  @override
  String get downloadsStatusPaused => '已暂停';

  @override
  String get downloadsStatusCompleted => '已下载';

  @override
  String get downloadsStatusFailed => '失败';

  @override
  String get downloadsWaitingForWifi => '等待 Wi-Fi';

  @override
  String get downloadsPause => '暂停';

  @override
  String get downloadsResume => '继续';

  @override
  String get downloadsRetry => '重试';

  @override
  String get downloadsDelete => '删除';

  @override
  String get downloadsDeleteTitle => '移除离线文件？';

  @override
  String get downloadsDeleteBody => '这会从此设备删除已下载的音频，不会影响你的 Audiobookshelf 服务器。';

  @override
  String get downloadsCancel => '取消';

  @override
  String syncPendingBadge(int count) {
    return '$count 项待同步';
  }

  @override
  String get syncNow => '立即同步';

  @override
  String get syncConflictBannerTitle => '检测到进度冲突';

  @override
  String syncConflictBannerSubtitle(int count) {
    return '$count 本有声书在此设备和服务器上均有更新的进度。';
  }

  @override
  String get syncConflictResolve => '解决';

  @override
  String get syncConflictSheetTitle => '选择收听位置';

  @override
  String get syncConflictDeviceLabel => '此设备';

  @override
  String get syncConflictServerLabel => '服务器';

  @override
  String get syncConflictKeepDevice => '保留设备位置';

  @override
  String get syncConflictUseServer => '使用服务器位置';

  @override
  String get settingsPlaybackSection => '播放';

  @override
  String get settingsSkipBackward => '快退间隔';

  @override
  String get settingsSkipForward => '快进间隔';

  @override
  String settingsSecondsShort(int seconds) {
    return '$seconds秒';
  }

  @override
  String get settingsDefaultSpeed => '默认播放速度';

  @override
  String get settingsRememberSpeedPerBook => '按书籍记住播放速度';

  @override
  String get settingsRememberSpeedPerBookSubtitle => '恢复播放时还原每本有声书上次使用的速度';

  @override
  String get settingsSmartRewind => '恢复时智能回退';

  @override
  String get settingsSmartRewindSubtitle => '长时间暂停后自动小幅回退';

  @override
  String get settingsSmartRewindSensitivity => '智能回退灵敏度';

  @override
  String get settingsSensitivityGentle => '轻度';

  @override
  String get settingsSensitivityBalanced => '均衡';

  @override
  String get settingsSensitivityAggressive => '强力';

  @override
  String get settingsStorageSection => '存储与下载';

  @override
  String get settingsDownloadsStorageTitle => '已下载有声书';

  @override
  String get settingsClearCacheTitle => '临时与封面缓存';

  @override
  String settingsClearCacheSubtitle(String size) {
    return '设备上已缓存 $size';
  }

  @override
  String get settingsClearCacheAction => '清除';

  @override
  String get settingsCacheCleared => '缓存已清除';

  @override
  String get settingsHeadsetSkipAction => '耳机上一曲/下一曲按键';

  @override
  String get settingsHeadsetSkipActionChapter => '切换章节';

  @override
  String get settingsHeadsetSkipActionInterval => '按间隔跳转';

  @override
  String get playerCastTooltip => '投屏';

  @override
  String get playerAirPlayTooltip => '隔空播放';

  @override
  String playerCastingTo(String device) {
    return '正在投屏至 $device';
  }

  @override
  String get playerDisconnectCast => '断开连接';

  @override
  String get settingsAddServer => '添加服务器或账号';

  @override
  String get settingsSavedServers => '已保存的服务器';

  @override
  String get settingsActiveBadge => '当前';

  @override
  String get settingsRemoveServerTitle => '移除服务器账号？';

  @override
  String settingsRemoveServerBody(String name, String username) {
    return '将移除 $name（$username）并清除此设备上保存的凭据。';
  }

  @override
  String get settingsRemoveServerAction => '移除';

  @override
  String settingsSwitchedServer(String name) {
    return '已切换至 $name';
  }

  @override
  String get serverStatusConnected => '已连接';

  @override
  String serverStatusConnectedTo(String server) {
    return '已连接到 $server';
  }

  @override
  String get serverStatusConnecting => '正在连接到服务器…';

  @override
  String get serverStatusDisconnected => '已与服务器断开连接';

  @override
  String get serverStatusOffline => '离线 — 已与服务器断开连接';

  @override
  String get serverStatusRetry => '重试';

  @override
  String get loginWithSso => '使用 SSO 登录';

  @override
  String loginOidcRedirectHint(String uri) {
    return '允许的移动端重定向 URI：$uri';
  }

  @override
  String get settingsAutoPlayNextInSeries => '自动播放系列下一本';

  @override
  String get settingsAutoPlayNextInSeriesSubtitle =>
      '当队列为空时，自动开始播放同系列中下一本未听完的书。';

  @override
  String get queueTitle => '接下来播放';

  @override
  String get queueClear => '清空';

  @override
  String get queueEmptyTitle => '播放队列为空';

  @override
  String get queueEmptySubtitle => '从书籍详情添加接下来要播放的书籍。';

  @override
  String get queueAutoPlayNextLabel => '系列下一本';

  @override
  String get queueRemoveTooltip => '从队列移除';

  @override
  String get queuePlayNext => '下一首播放';

  @override
  String get queueAddToQueue => '添加到队列';

  @override
  String get queueAddedNext => '已添加到接下来播放';

  @override
  String get queueAddedLast => '已添加到队列';

  @override
  String get libraryTabNarrators => '演播者';

  @override
  String get libraryTabPlaylists => '播放列表';

  @override
  String get libraryNewPlaylist => '新建播放列表';

  @override
  String get libraryNewCollection => '新建合集';

  @override
  String get libraryCreatePlaylistTitle => '创建播放列表';

  @override
  String get libraryCreateCollectionTitle => '创建合集';

  @override
  String get libraryNameLabel => '名称';

  @override
  String get libraryCreateAction => '创建';

  @override
  String get libraryRenameAction => '重命名';

  @override
  String get librarySaveAction => '保存';

  @override
  String get libraryDeleteAction => '删除';

  @override
  String get bookDetailMarkFinished => '标记为已完成';

  @override
  String get bookDetailMarkUnfinished => '标记为未完成';

  @override
  String get bookDetailMarkedFinished => '已标记为已完成';

  @override
  String get bookDetailMarkedUnfinished => '已标记为未完成';

  @override
  String get bookDetailAddToPlaylistOrCollection => '添加到播放列表 / 合集';

  @override
  String get statsTitle => '收听统计';

  @override
  String get statsOfflineNotice => '离线状态下显示本地收听活动。';

  @override
  String get statsTotalTime => '总时长';

  @override
  String get statsToday => '今日';

  @override
  String get statsCurrentStreak => '当前连续';

  @override
  String get statsBooksFinished => '已完成书籍';

  @override
  String statsDaysCount(int count) {
    return '$count天';
  }

  @override
  String statsLongestStreak(int count) {
    return '最长：$count天';
  }

  @override
  String get statsActivityTitle => '收听活动';

  @override
  String get statsRange7Days => '7天';

  @override
  String get statsRange30Days => '30天';

  @override
  String get statsRecentSessions => '最近收听';

  @override
  String get statsNoSessions => '暂无最近收听记录。';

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
  String get playerAudioDspTitle => '音频与均衡器';

  @override
  String get playerAudioDspTooltip => '音频效果与均衡器';

  @override
  String get playerVolumeBoostLabel => '音量增强';

  @override
  String playerVolumeBoostValue(String db) {
    return '+$db dB';
  }

  @override
  String get playerLoudnessNormLabel => '响度均衡';

  @override
  String get playerLoudnessNormSubtitle => '平衡较轻人声与较响片段的音量';

  @override
  String get playerEqualizerLabel => '均衡器';

  @override
  String get playerEqualizerPresetLabel => '预设';

  @override
  String get playerEqPresetFlat => '平坦';

  @override
  String get playerEqPresetVoiceBoost => '人声增强';

  @override
  String get playerEqPresetBassBoost => '低音增强';

  @override
  String get playerEqPresetTrebleBoost => '高音增强';

  @override
  String get playerEqPresetLateNight => '深夜模式';

  @override
  String get playerEqPresetCustom => '自定义';

  @override
  String get playerAudioDspReset => '重置音频效果';

  @override
  String get settingsAudioDspTitle => '音频与均衡器';

  @override
  String get settingsAudioDspOff => '关闭';

  @override
  String settingsAudioDspActiveSummary(String db, String preset) {
    return '增强 +$db dB · $preset';
  }

  @override
  String get librarySelectItemPrompt => '选择有声书或播客以查看详情';
}
