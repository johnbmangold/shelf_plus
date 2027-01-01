// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get appTitle => 'Shelf Plus';

  @override
  String get navHome => 'Inicio';

  @override
  String get navLibrary => 'Biblioteca';

  @override
  String get navDownloads => 'Descargas';

  @override
  String get navSettings => 'Ajustes';

  @override
  String get homeEmptyTitle => 'Tu estantería de escucha';

  @override
  String get homeEmptySubtitle =>
      'Desliza hacia abajo para sincronizar tu biblioteca de Audiobookshelf y empezar a escuchar.';

  @override
  String get homeContinueListening => 'Seguir escuchando';

  @override
  String get homeInProgress => 'En curso';

  @override
  String get homeRecentlyAdded => 'Añadidos recientemente';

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
      'Sin conexión — mostrando biblioteca en caché';

  @override
  String get homeSyncTooltip => 'Sincronizar biblioteca';

  @override
  String bookTimeLeft(String time) {
    return 'Quedan $time';
  }

  @override
  String get bookFinished => 'Terminado';

  @override
  String get libraryEmptyTitle => 'Explorador de biblioteca';

  @override
  String get libraryEmptySubtitle =>
      'Sincroniza tu servidor Audiobookshelf para explorar libros, series, autores y colecciones.';

  @override
  String get librarySearchHint =>
      'Buscar títulos, autores, narradores, series…';

  @override
  String get libraryTabBooks => 'Libros';

  @override
  String get libraryTabSeries => 'Series';

  @override
  String get libraryTabAuthors => 'Autores';

  @override
  String get libraryTabCollections => 'Colecciones';

  @override
  String get librarySortAndFilter => 'Ordenar y filtrar';

  @override
  String get librarySortLabel => 'Ordenar por';

  @override
  String get libraryFilterLabel => 'Filtrar';

  @override
  String get librarySortTitleAsc => 'Título A–Z';

  @override
  String get librarySortAuthorAsc => 'Autor A–Z';

  @override
  String get librarySortAddedDesc => 'Añadidos recientemente';

  @override
  String get librarySortDurationDesc => 'Más largos primero';

  @override
  String get libraryFilterAll => 'Todos';

  @override
  String get libraryFilterInProgress => 'En curso';

  @override
  String get libraryFilterFinished => 'Terminados';

  @override
  String get libraryFilterNotStarted => 'Sin empezar';

  @override
  String libraryBookCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count libros',
      one: '1 libro',
    );
    return '$_temp0';
  }

  @override
  String get libraryNoMatches => 'No hay libros que coincidan';

  @override
  String get libraryNoGroups => 'Aún no hay nada aquí';

  @override
  String get libraryClearSearchTooltip => 'Borrar búsqueda';

  @override
  String get bookDetailOverviewTab => 'Resumen';

  @override
  String get bookDetailChaptersTab => 'Capítulos';

  @override
  String get bookDetailBookmarksTab => 'Marcadores';

  @override
  String bookDetailNarratedBy(String narrators) {
    return 'Narrado por $narrators';
  }

  @override
  String get bookDetailPlay => 'Reproducir';

  @override
  String get bookDetailResume => 'Reanudar';

  @override
  String get bookDetailDownload => 'Descargar';

  @override
  String get bookDetailNoChapters => 'No hay capítulos disponibles';

  @override
  String get bookDetailNoBookmarks => 'Aún no hay marcadores';

  @override
  String get bookDetailNoDescription =>
      'No hay sinopsis disponible para este audiolibro.';

  @override
  String get bookDetailReadMore => 'Read more';

  @override
  String get bookDetailShowLess => 'Show less';

  @override
  String get bookDetailPublisherLabel => 'Editorial';

  @override
  String get bookDetailPublishedLabel => 'Publicado';

  @override
  String get bookDetailGenresLabel => 'Géneros';

  @override
  String get bookDetailSeriesLabel => 'Serie';

  @override
  String get bookDetailNotFound => 'No se encontró el libro en la caché local.';

  @override
  String get downloadsEmptyTitle => 'Descargas sin conexión';

  @override
  String get downloadsEmptySubtitle =>
      'Las transferencias en segundo plano y los audiolibros descargados aparecerán aquí.';

  @override
  String get miniPlayerIdleTitle => 'Nada reproduciéndose';

  @override
  String get miniPlayerIdleSubtitle => 'Elige un libro para empezar a escuchar';

  @override
  String get settingsAppearance => 'Apariencia';

  @override
  String get settingsThemeLabel => 'Tema';

  @override
  String get themeSystem => 'Sistema';

  @override
  String get themeLight => 'Claro';

  @override
  String get themeDark => 'Oscuro';

  @override
  String get themeAmoled => 'AMOLED';

  @override
  String get settingsEnvironment => 'Entorno';

  @override
  String get settingsFlavorLabel => 'Variante';

  @override
  String get settingsBundleIdLabel => 'ID de aplicación';

  @override
  String get settingsServerSection => 'Servidor y cuenta';

  @override
  String get settingsSignOut => 'Cerrar sesión';

  @override
  String get settingsSignOutTitle => '¿Cerrar sesión del servidor?';

  @override
  String get settingsSignOutBody =>
      'Se eliminarán de este dispositivo las credenciales guardadas y los encabezados de proxy personalizados de este servidor.';

  @override
  String get settingsCancel => 'Cancelar';

  @override
  String get settingsDiagnosticsTitle => 'Diagnóstico';

  @override
  String get settingsDiagnosticsSubtitle =>
      'Inspeccionar y exportar registros censurados';

  @override
  String settingsVersionPrefix(String version) {
    return 'Servidor v$version';
  }

  @override
  String get loginTitle => 'Conectar con Audiobookshelf';

  @override
  String get loginSubtitle =>
      'Introduce la URL de tu servidor y las credenciales de tu cuenta. Se admiten subrutas y encabezados de proxy inverso.';

  @override
  String get loginServerUrlLabel => 'URL del servidor';

  @override
  String get loginServerUrlHint => 'https://books.example.com';

  @override
  String get loginServerUrlRequired =>
      'Introduce una URL de servidor http:// o https:// válida.';

  @override
  String get loginTestConnection => 'Probar conexión';

  @override
  String get loginTestingConnection => 'Probando…';

  @override
  String loginConnectedBadge(String version) {
    return 'Conectado ($version)';
  }

  @override
  String get loginConnectedNoVersion => 'Servidor accesible';

  @override
  String get loginCustomHeadersTitle => 'Encabezados HTTP personalizados';

  @override
  String get loginCustomHeadersSubtitle =>
      'Encabezados opcionales para Cloudflare Access o proxies inversos';

  @override
  String get loginAddHeader => 'Añadir encabezado';

  @override
  String get loginHeaderNameLabel => 'Nombre del encabezado';

  @override
  String get loginHeaderValueLabel => 'Valor del encabezado';

  @override
  String get loginRemoveHeaderTooltip => 'Eliminar encabezado';

  @override
  String get loginUsernameLabel => 'Nombre de usuario';

  @override
  String get loginUsernameRequired => 'Introduce tu nombre de usuario.';

  @override
  String get loginPasswordLabel => 'Contraseña';

  @override
  String get loginPasswordRequired => 'Introduce tu contraseña.';

  @override
  String get loginTogglePasswordTooltip => 'Mostrar u ocultar contraseña';

  @override
  String get loginSignIn => 'Iniciar sesión';

  @override
  String get loginSigningIn => 'Iniciando sesión…';

  @override
  String get loginViewDiagnostics => 'Ver registros de diagnóstico';

  @override
  String get loginSessionExpiredNotice =>
      'Tu sesión ha caducado. Inicia sesión de nuevo para reconectar.';

  @override
  String get authErrorInvalidUrl =>
      'La URL del servidor no es válida. Incluye http:// o https://.';

  @override
  String get authErrorUnreachable =>
      'No se pudo conectar con el servidor. Comprueba la URL y tu conexión de red.';

  @override
  String get authErrorTimeout =>
      'Se agotó el tiempo de espera al conectar con el servidor.';

  @override
  String get authErrorTls =>
      'Error al verificar el certificado TLS. Comprueba el certificado HTTPS de tu servidor.';

  @override
  String get authErrorProxyAuth =>
      'Un proxy o puerta de enlace bloqueó el acceso. Comprueba tus encabezados HTTP personalizados.';

  @override
  String get authErrorCredentials =>
      'Nombre de usuario o contraseña no válidos.';

  @override
  String get authErrorInvalidResponse =>
      'El servidor no devolvió una respuesta válida de Audiobookshelf.';

  @override
  String get authErrorUnknown => 'Algo salió mal al contactar con el servidor.';

  @override
  String get diagnosticsTitle => 'Diagnóstico';

  @override
  String get diagnosticsFilterAll => 'Todos';

  @override
  String get diagnosticsFilterInfo => 'Info+';

  @override
  String get diagnosticsFilterWarning => 'Avisos+';

  @override
  String get diagnosticsFilterError => 'Errores';

  @override
  String get diagnosticsExportTooltip => 'Exportar registros';

  @override
  String get diagnosticsClearTooltip => 'Borrar registros';

  @override
  String get diagnosticsEmpty =>
      'No hay registros de diagnóstico que coincidan con este filtro.';

  @override
  String get diagnosticsExportEmpty => 'Aún no hay registros para exportar.';

  @override
  String get diagnosticsExportFailed =>
      'No se pudieron exportar los registros de diagnóstico.';

  @override
  String get playerTitle => 'Reproduciendo ahora';

  @override
  String get playerNoActiveBook => 'No hay nada reproduciéndose ahora';

  @override
  String get playerNoActiveBookBody =>
      'Selecciona cualquier audiolibro de tu biblioteca para empezar a escuchar.';

  @override
  String get playerPlay => 'Reproducir';

  @override
  String get playerPause => 'Pausar';

  @override
  String playerRewindSeconds(int seconds) {
    return 'Retroceder $seconds s';
  }

  @override
  String playerForwardSeconds(int seconds) {
    return 'Avanzar $seconds s';
  }

  @override
  String get playerPreviousChapter => 'Capítulo anterior';

  @override
  String get playerNextChapter => 'Capítulo siguiente';

  @override
  String get playerScrubChapter => 'Capítulo';

  @override
  String get playerScrubBook => 'Libro completo';

  @override
  String playerSpeedLabel(String speed) {
    return '${speed}x';
  }

  @override
  String get playerSpeedSheetTitle => 'Velocidad de reproducción';

  @override
  String get playerSkipSilenceLabel => 'Saltar silencios';

  @override
  String get playerSkipSilenceSubtitle =>
      'Recortar pausas largas entre la narración';

  @override
  String get playerSleepTimerLabel => 'Temporizador';

  @override
  String get playerSleepOff => 'Desactivado';

  @override
  String get playerSleepEndOfChapter => 'Fin del capítulo';

  @override
  String playerSleepMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String playerSleepGraceHint(int minutes) {
    return 'Agita el teléfono para ampliar +$minutes min';
  }

  @override
  String get playerChaptersLabel => 'Capítulos';

  @override
  String get playerBookmarksLabel => 'Marcadores';

  @override
  String get playerAddBookmark => 'Añadir marcador';

  @override
  String get playerBookmarkTitleLabel => 'Título del marcador';

  @override
  String get playerBookmarkNoteLabel => 'Nota (opcional)';

  @override
  String get playerSaveBookmark => 'Guardar marcador';

  @override
  String get playerNoBookmarks =>
      'Aún no hay marcadores guardados para este libro.';

  @override
  String get playerHistoryLabel => 'Historial';

  @override
  String get playerNoHistory =>
      'Aún no se han registrado saltos de reproducción.';

  @override
  String playerSmartRewindApplied(int seconds) {
    return 'Retroceso de $seconds s al reanudar';
  }

  @override
  String get playerStreamDirect => 'Transmisión directa';

  @override
  String get playerStreamHls => 'Transcodificación HLS';

  @override
  String get playerBuffering => 'Almacenando en búfer…';

  @override
  String get playerPlaybackError =>
      'No se pudo iniciar la reproducción de audio.';

  @override
  String get playerHistoryReasonPlay => 'Iniciado';

  @override
  String get playerHistoryReasonSeek => 'Desplazado';

  @override
  String get playerHistoryReasonChapter => 'Capítulo';

  @override
  String get playerHistoryReasonPause => 'Pausado';

  @override
  String get playerHistoryReasonRewind => 'Retroceso inteligente';

  @override
  String get playerHistoryReasonBookmark => 'Marcador';

  @override
  String get playerStreamLocal => 'Descargado';

  @override
  String downloadsStorageUsed(String size) {
    return '$size usados en el dispositivo';
  }

  @override
  String get downloadsWifiOnlyTitle => 'Descargar solo por Wi-Fi';

  @override
  String get downloadsWifiOnlySubtitle =>
      'Pausar transferencias automáticamente en redes móviles';

  @override
  String get downloadsAutoDeleteTitle => 'Eliminar libros terminados';

  @override
  String get downloadsAutoDeleteSubtitle =>
      'Eliminar archivos descargados cuando se termine un audiolibro';

  @override
  String get downloadsClearAll => 'Borrar todo';

  @override
  String get downloadsStatusQueued => 'En cola';

  @override
  String get downloadsStatusDownloading => 'Descargando';

  @override
  String get downloadsStatusPaused => 'En pausa';

  @override
  String get downloadsStatusCompleted => 'Descargado';

  @override
  String get downloadsStatusFailed => 'Error';

  @override
  String get downloadsWaitingForWifi => 'Esperando Wi-Fi';

  @override
  String get downloadsPause => 'Pausar';

  @override
  String get downloadsResume => 'Reanudar';

  @override
  String get downloadsRetry => 'Reintentar';

  @override
  String get downloadsDelete => 'Eliminar';

  @override
  String get downloadsDeleteTitle => '¿Eliminar archivos sin conexión?';

  @override
  String get downloadsDeleteBody =>
      'Esto elimina el audio descargado de este dispositivo sin afectar a tu servidor Audiobookshelf.';

  @override
  String get downloadsCancel => 'Cancelar';

  @override
  String syncPendingBadge(int count) {
    return '$count pendiente(s) de sincronizar';
  }

  @override
  String get syncNow => 'Sincronizar ahora';

  @override
  String get syncConflictBannerTitle => 'Conflicto de progreso detectado';

  @override
  String syncConflictBannerSubtitle(int count) {
    return '$count audiolibro(s) tienen progreso más reciente tanto en este dispositivo como en el servidor.';
  }

  @override
  String get syncConflictResolve => 'Resolver';

  @override
  String get syncConflictSheetTitle => 'Elegir posición de escucha';

  @override
  String get syncConflictDeviceLabel => 'Este dispositivo';

  @override
  String get syncConflictServerLabel => 'Servidor';

  @override
  String get syncConflictKeepDevice => 'Mantener posición del dispositivo';

  @override
  String get syncConflictUseServer => 'Usar posición del servidor';

  @override
  String get settingsPlaybackSection => 'Reproducción';

  @override
  String get settingsSkipBackward => 'Intervalo de retroceso';

  @override
  String get settingsSkipForward => 'Intervalo de avance';

  @override
  String settingsSecondsShort(int seconds) {
    return '${seconds}s';
  }

  @override
  String get settingsDefaultSpeed => 'Velocidad predeterminada';

  @override
  String get settingsRememberSpeedPerBook => 'Recordar velocidad por libro';

  @override
  String get settingsRememberSpeedPerBookSubtitle =>
      'Restaurar la última velocidad de cada audiolibro al reanudar';

  @override
  String get settingsSmartRewind => 'Retroceso inteligente al reanudar';

  @override
  String get settingsSmartRewindSubtitle =>
      'Retroceder automáticamente tras pausas largas';

  @override
  String get settingsSmartRewindSensitivity =>
      'Sensibilidad del retroceso inteligente';

  @override
  String get settingsSensitivityGentle => 'Suave';

  @override
  String get settingsSensitivityBalanced => 'Equilibrado';

  @override
  String get settingsSensitivityAggressive => 'Intenso';

  @override
  String get settingsStorageSection => 'Almacenamiento y descargas';

  @override
  String get settingsDownloadsStorageTitle => 'Audiolibros descargados';

  @override
  String get settingsClearCacheTitle => 'Caché temporal y de portadas';

  @override
  String settingsClearCacheSubtitle(String size) {
    return '$size en caché en el dispositivo';
  }

  @override
  String get settingsClearCacheAction => 'Limpiar';

  @override
  String get settingsCacheCleared => 'Caché limpiada';

  @override
  String get settingsHeadsetSkipAction =>
      'Botón siguiente/anterior de auriculares';

  @override
  String get settingsHeadsetSkipActionChapter => 'Saltar capítulo';

  @override
  String get settingsHeadsetSkipActionInterval => 'Intervalo de salto';

  @override
  String get playerCastTooltip => 'Enviar';

  @override
  String get playerAirPlayTooltip => 'AirPlay';

  @override
  String playerCastingTo(String device) {
    return 'Enviando a $device';
  }

  @override
  String get playerDisconnectCast => 'Desconectar';

  @override
  String get settingsAddServer => 'Agregar servidor o cuenta';

  @override
  String get settingsSavedServers => 'Servidores guardados';

  @override
  String get settingsActiveBadge => 'Activo';

  @override
  String get settingsRemoveServerTitle => '¿Eliminar cuenta de servidor?';

  @override
  String settingsRemoveServerBody(String name, String username) {
    return 'Elimina $name ($username) y borra sus credenciales almacenadas de este dispositivo.';
  }

  @override
  String get settingsRemoveServerAction => 'Eliminar';

  @override
  String settingsSwitchedServer(String name) {
    return 'Cambiado a $name';
  }

  @override
  String get serverStatusConnected => 'Conectado';

  @override
  String serverStatusConnectedTo(String server) {
    return 'Conectado a $server';
  }

  @override
  String get serverStatusConnecting => 'Conectando al servidor…';

  @override
  String get serverStatusDisconnected => 'Desconectado del servidor';

  @override
  String get serverStatusOffline => 'Sin conexión — desconectado del servidor';

  @override
  String get serverStatusRetry => 'Reintentar';

  @override
  String get loginWithSso => 'Iniciar sesión con SSO';

  @override
  String loginOidcRedirectHint(String uri) {
    return 'URI de redirección móvil permitida: $uri';
  }

  @override
  String get settingsAutoPlayNextInSeries =>
      'Reproducir automáticamente el siguiente libro de la serie';

  @override
  String get settingsAutoPlayNextInSeriesSubtitle =>
      'Inicia automáticamente el siguiente libro sin terminar de la serie cuando la cola está vacía.';

  @override
  String get queueTitle => 'A continuación';

  @override
  String get queueClear => 'Limpiar';

  @override
  String get queueEmptyTitle => 'Tu cola está vacía';

  @override
  String get queueEmptySubtitle =>
      'Añade libros desde los detalles del libro para reproducirlos después.';

  @override
  String get queueAutoPlayNextLabel => 'Siguiente en la serie';

  @override
  String get queueRemoveTooltip => 'Quitar de la cola';

  @override
  String get queuePlayNext => 'Reproducir siguiente';

  @override
  String get queueAddToQueue => 'Añadir a la cola';

  @override
  String get queueAddedNext => 'Añadido para reproducir siguiente';

  @override
  String get queueAddedLast => 'Añadido a la cola';

  @override
  String get libraryTabNarrators => 'Narradores';

  @override
  String get libraryTabPlaylists => 'Listas';

  @override
  String get libraryNewPlaylist => 'Nueva lista';

  @override
  String get libraryNewCollection => 'Nueva colección';

  @override
  String get libraryCreatePlaylistTitle => 'Crear lista';

  @override
  String get libraryCreateCollectionTitle => 'Crear colección';

  @override
  String get libraryNameLabel => 'Nombre';

  @override
  String get libraryCreateAction => 'Crear';

  @override
  String get libraryRenameAction => 'Renombrar';

  @override
  String get librarySaveAction => 'Guardar';

  @override
  String get libraryDeleteAction => 'Eliminar';

  @override
  String get bookDetailMarkFinished => 'Marcar como terminado';

  @override
  String get bookDetailMarkUnfinished => 'Marcar como no terminado';

  @override
  String get bookDetailMarkedFinished => 'Marcado como terminado';

  @override
  String get bookDetailMarkedUnfinished => 'Marcado como no terminado';

  @override
  String get bookDetailAddToPlaylistOrCollection =>
      'Añadir a lista / colección';

  @override
  String get statsTitle => 'Estadísticas de escucha';

  @override
  String get statsOfflineNotice => 'Mostrando actividad local sin conexión.';

  @override
  String get statsTotalTime => 'Tiempo total';

  @override
  String get statsToday => 'Hoy';

  @override
  String get statsCurrentStreak => 'Racha actual';

  @override
  String get statsBooksFinished => 'Libros terminados';

  @override
  String statsDaysCount(int count) {
    return '${count}d';
  }

  @override
  String statsLongestStreak(int count) {
    return 'Mejor: ${count}d';
  }

  @override
  String get statsActivityTitle => 'Actividad de escucha';

  @override
  String get statsRange7Days => '7d';

  @override
  String get statsRange30Days => '30d';

  @override
  String get statsRecentSessions => 'Sesiones recientes';

  @override
  String get statsNoSessions => 'Aún no hay sesiones recientes.';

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
  String get playerAudioDspTitle => 'Audio y ecualizador';

  @override
  String get playerAudioDspTooltip => 'Efectos de audio y ecualizador';

  @override
  String get playerVolumeBoostLabel => 'Amplificador de volumen';

  @override
  String playerVolumeBoostValue(String db) {
    return '+$db dB';
  }

  @override
  String get playerLoudnessNormLabel => 'Normalización de volumen';

  @override
  String get playerLoudnessNormSubtitle =>
      'Equilibra voces bajas y pasajes fuertes';

  @override
  String get playerEqualizerLabel => 'Ecualizador';

  @override
  String get playerEqualizerPresetLabel => 'Preajuste';

  @override
  String get playerEqPresetFlat => 'Plano';

  @override
  String get playerEqPresetVoiceBoost => 'Realce de voz';

  @override
  String get playerEqPresetBassBoost => 'Realce de graves';

  @override
  String get playerEqPresetTrebleBoost => 'Realce de agudos';

  @override
  String get playerEqPresetLateNight => 'Modo nocturno';

  @override
  String get playerEqPresetCustom => 'Personalizado';

  @override
  String get playerAudioDspReset => 'Restablecer efectos de audio';

  @override
  String get settingsAudioDspTitle => 'Audio y ecualizador';

  @override
  String get settingsAudioDspOff => 'Desactivado';

  @override
  String settingsAudioDspActiveSummary(String db, String preset) {
    return 'Amplificador +$db dB · $preset';
  }

  @override
  String get librarySelectItemPrompt =>
      'Selecciona un libro o pódcast para ver los detalles';
}
