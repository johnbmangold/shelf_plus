import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:shelf_plus/core/database/app_database.dart';
import 'package:shelf_plus/core/logging/app_logger.dart';
import 'package:shelf_plus/core/network/abs_api_client.dart';
import 'package:shelf_plus/features/auth/presentation/auth_controller.dart';
import 'package:shelf_plus/features/ebook_reader/data/ebook_download_service.dart';
import 'package:shelf_plus/features/ebook_reader/domain/ebook_models.dart';
import 'package:shelf_plus/features/ebook_reader/presentation/ebook_reader_view_model.dart';
import 'package:shelf_plus/features/library/domain/library_repository.dart';
import 'package:shelf_plus/features/player/presentation/player_controller.dart';
import 'package:shelf_plus/l10n/generated/app_localizations.dart';

/// Builder signature for injecting a custom PDF viewer widget in tests.
typedef EbookPdfViewBuilder = Widget Function(
  BuildContext context,
  String filePath,
  int initialPage,
  void Function(int page, int totalPages) onPageChanged,
);

/// Companion EPUB and PDF reader screen with Editorial theme presets,
/// typography controls, TOC drawer, and optional companion audio controls.
class EbookReaderScreen extends StatefulWidget {
  /// Creates an [EbookReaderScreen].
  const new({
    required this.itemId,
    required this.libraryRepository,
    required this.authController,
    required this.downloadService,
    required this.database,
    required this.apiClient,
    required this.logger,
    this.playerController,
    this.parser,
    this.pdfViewBuilder,
    super.key,
  });

  /// Library item ID whose companion e-book is being read.
  final String itemId;

  /// Library repository supplying cached item metadata.
  final LibraryRepository libraryRepository;

  /// Active auth controller providing the current session.
  final AuthController authController;

  /// Download/cache service for companion e-book files.
  final EbookDownloadService downloadService;

  /// Local Drift database for reading progress and preferences.
  final AppDatabase database;

  /// ABS API client for best-effort reading progress sync.
  final AbsApiClient apiClient;

  /// Structured application logger.
  final AppLogger logger;

  /// Optional global player controller for companion listen-while-reading.
  final PlayerController? playerController;

  /// Optional EPUB parser override for tests.
  final EbookDocumentParser? parser;

  /// Optional PDF viewer builder override for tests.
  final EbookPdfViewBuilder? pdfViewBuilder;

  @override
  State<EbookReaderScreen> createState() => _EbookReaderScreenState();
}

class _EbookReaderScreenState extends State<EbookReaderScreen>
    with WidgetsBindingObserver {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final ScrollController _scrollController = ScrollController();
  EbookReaderViewModel? _viewModel;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final session = widget.authController.session;
    if (session != null) {
      _viewModel = EbookReaderViewModel(
        itemId: widget.itemId,
        session: session,
        libraryRepository: widget.libraryRepository,
        downloadService: widget.downloadService,
        database: widget.database,
        apiClient: widget.apiClient,
        logger: widget.logger,
        parser: widget.parser,
      );
      unawaited(_viewModel!.load());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      unawaited(_viewModel?.persistProgress());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scrollController.dispose();
    _viewModel?.dispose();
    super.dispose();
  }

  ({Color bg, Color fg, Color subtle}) _paletteFor(EbookReaderTheme theme) {
    return switch (theme) {
      EbookReaderTheme.light => (
        bg: const Color(0xFFFFFFFF),
        fg: const Color(0xFF1C1B1A),
        subtle: const Color(0xFF665E55),
      ),
      EbookReaderTheme.warmPaper => (
        bg: const Color(0xFFF6EFE2),
        fg: const Color(0xFF2B241D),
        subtle: const Color(0xFF6E6254),
      ),
      EbookReaderTheme.dark => (
        bg: const Color(0xFF181715),
        fg: const Color(0xFFEAE4DC),
        subtle: const Color(0xFFA79E92),
      ),
      EbookReaderTheme.amoled => (
        bg: const Color(0xFF000000),
        fg: const Color(0xFFE6E1D8),
        subtle: const Color(0xFF968E83),
      ),
    };
  }

  Future<void> _showAppearanceSheet(EbookReaderViewModel vm) async {
    final l10n = AppLocalizations.of(context);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return ListenableBuilder(
          listenable: vm,
          builder: (context, _) {
            final s = vm.settings;
            final theme = Theme.of(context);
            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      l10n.ebookReaderAppearanceTitle,
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        _themeChip(
                          vm,
                          EbookReaderTheme.light,
                          l10n.ebookReaderThemeLight,
                        ),
                        _themeChip(
                          vm,
                          EbookReaderTheme.warmPaper,
                          l10n.ebookReaderThemePaper,
                        ),
                        _themeChip(
                          vm,
                          EbookReaderTheme.dark,
                          l10n.ebookReaderThemeDark,
                        ),
                        _themeChip(
                          vm,
                          EbookReaderTheme.amoled,
                          l10n.ebookReaderThemeAmoled,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      '${l10n.ebookReaderFontSize}: ${s.fontSize.round()}',
                      style: theme.textTheme.labelLarge,
                    ),
                    Slider(
                      value: s.fontSize,
                      min: 13,
                      max: 26,
                      divisions: 13,
                      onChanged: (value) => unawaited(
                        vm.updateSettings(s.copyWith(fontSize: value)),
                      ),
                    ),
                    Text(
                      '${l10n.ebookReaderLineHeight}: '
                      '${s.lineHeight.toStringAsFixed(1)}',
                      style: theme.textTheme.labelLarge,
                    ),
                    Slider(
                      value: s.lineHeight,
                      min: 1.2,
                      max: 2.2,
                      divisions: 10,
                      onChanged: (value) => unawaited(
                        vm.updateSettings(s.copyWith(lineHeight: value)),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _themeChip(
    EbookReaderViewModel vm,
    EbookReaderTheme value,
    String label,
  ) {
    return ChoiceChip(
      label: Text(label),
      selected: vm.settings.theme == value,
      onSelected: (_) =>
          unawaited(vm.updateSettings(vm.settings.copyWith(theme: value))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final vm = _viewModel;
    if (vm == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return ListenableBuilder(
      listenable: vm,
      builder: (context, _) {
        final palette = _paletteFor(vm.settings.theme);
        final doc = vm.document;
        final isEpub = vm.format == EbookFormat.epub && doc != null;

        return Scaffold(
          key: _scaffoldKey,
          backgroundColor: palette.bg,
          appBar: AppBar(
            backgroundColor: palette.bg,
            foregroundColor: palette.fg,
            title: Text(
              vm.book?.title ?? doc?.title ?? l10n.ebookReaderTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            actions: <Widget>[
              if (widget.playerController != null &&
                  widget.playerController!.activeBook?.id == widget.itemId)
                ListenableBuilder(
                  listenable: widget.playerController!,
                  builder: (context, _) {
                    final playing = widget.playerController!.isPlaying;
                    return IconButton(
                      tooltip: playing ? l10n.playerPause : l10n.playerPlay,
                      icon: Icon(
                        playing
                            ? Icons.pause_circle_filled_rounded
                            : Icons.play_circle_fill_rounded,
                      ),
                      onPressed: () =>
                          unawaited(widget.playerController!.togglePlayPause()),
                    );
                  },
                ),
              if (isEpub)
                IconButton(
                  tooltip: l10n.ebookReaderTocTitle,
                  icon: const Icon(Icons.list_rounded),
                  onPressed: () => _scaffoldKey.currentState?.openEndDrawer(),
                ),
              IconButton(
                tooltip: l10n.ebookReaderAppearanceTitle,
                icon: const Icon(Icons.text_fields_rounded),
                onPressed: () => unawaited(_showAppearanceSheet(vm)),
              ),
            ],
          ),
          endDrawer: isEpub
              ? Drawer(
                  child: SafeArea(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            l10n.ebookReaderTocTitle,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        const Divider(height: 1),
                        Expanded(
                          child: ListView.builder(
                            itemCount: doc.chapters.length,
                            itemBuilder: (context, index) {
                              final ch = doc.chapters[index];
                              return ListTile(
                                title: Text(
                                  ch.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                selected: index == vm.currentChapterIndex,
                                onTap: () {
                                  Navigator.of(context).pop();
                                  unawaited(vm.goToChapter(index));
                                  if (_scrollController.hasClients) {
                                    _scrollController.jumpTo(0);
                                  }
                                },
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : null,
          body: _buildBody(context, vm, palette),
          bottomNavigationBar: isEpub
              ? _buildEpubFooter(context, vm, doc, palette)
              : (vm.format == EbookFormat.pdf &&
                    vm.localFilePath != null &&
                    !vm.isLoading &&
                    vm.errorMessage == null)
              ? _buildPdfFooter(context, vm, palette)
              : null,
        );
      },
    );
  }

  Widget _buildBody(
    BuildContext context,
    EbookReaderViewModel vm,
    ({Color bg, Color fg, Color subtle}) palette,
  ) {
    final l10n = AppLocalizations.of(context);
    if (vm.isLoading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            CircularProgressIndicator(value: vm.downloadProgress),
            const SizedBox(height: 12),
            Text(
              l10n.ebookReaderDownloading,
              style: TextStyle(color: palette.subtle),
            ),
          ],
        ),
      );
    }

    if (vm.errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            l10n.ebookReaderError,
            style: TextStyle(color: palette.fg),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    if (vm.format == EbookFormat.epub && vm.currentChapter != null) {
      final chapter = vm.currentChapter!;
      final s = vm.settings;
      return ListView.builder(
        controller: _scrollController,
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        itemCount: chapter.blocks.length,
        itemBuilder: (context, index) {
          return _buildBlock(chapter.blocks[index], s, palette);
        },
      );
    }

    if (vm.format == EbookFormat.pdf && vm.localFilePath != null) {
      final pdfWidget = widget.pdfViewBuilder != null
          ? widget.pdfViewBuilder!(
              context,
              vm.localFilePath!,
              vm.currentPage,
              (page, total) => unawaited(vm.onPdfPageChanged(page, total)),
            )
          : PdfViewer.file(
              vm.localFilePath!,
              initialPageNumber: vm.currentPage,
              params: PdfViewerParams(
                onViewerReady: (document, controller) {
                  unawaited(
                    vm.onPdfPageChanged(vm.currentPage, document.pages.length),
                  );
                },
                onPageChanged: (page) {
                  if (page != null) {
                    unawaited(vm.onPdfPageChanged(page, vm.totalPages));
                  }
                },
              ),
            );

      final invertForDark =
          vm.settings.theme == EbookReaderTheme.dark ||
          vm.settings.theme == EbookReaderTheme.amoled;
      if (!invertForDark) return pdfWidget;
      return ColorFiltered(
        colorFilter: const ColorFilter.matrix(<double>[
          -1, 0, 0, 0, 255, //
          0, -1, 0, 0, 255, //
          0, 0, -1, 0, 255, //
          0, 0, 0, 1, 0, //
        ]),
        child: pdfWidget,
      );
    }

    return Center(
      child: Text(
        l10n.ebookReaderUnsupportedFormat,
        style: TextStyle(color: palette.subtle),
      ),
    );
  }

  Widget _buildBlock(
    EbookBlock block,
    EbookReaderSettings settings,
    ({Color bg, Color fg, Color subtle}) palette,
  ) {
    final baseSize = switch (block.kind) {
      EbookBlockKind.heading1 => settings.fontSize * 1.45,
      EbookBlockKind.heading2 => settings.fontSize * 1.25,
      EbookBlockKind.heading3 => settings.fontSize * 1.1,
      _ => settings.fontSize,
    };
    final isHeading =
        block.kind == EbookBlockKind.heading1 ||
        block.kind == EbookBlockKind.heading2 ||
        block.kind == EbookBlockKind.heading3;

    final spans = <TextSpan>[
      if (block.kind == EbookBlockKind.listItem) const TextSpan(text: '•  '),
      for (final run in block.runs)
        TextSpan(
          text: run.text,
          style: TextStyle(
            fontWeight: isHeading || run.bold ? FontWeight.w700 : null,
            fontStyle: run.italic ? FontStyle.italic : null,
          ),
        ),
    ];

    final textWidget = RichText(
      text: TextSpan(
        style: TextStyle(
          fontSize: baseSize,
          height: settings.lineHeight,
          color: block.kind == EbookBlockKind.quote
              ? palette.subtle
              : palette.fg,
        ),
        children: spans,
      ),
    );

    if (block.kind == EbookBlockKind.quote) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Container(
          padding: const EdgeInsets.only(left: 12),
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: palette.subtle, width: 3)),
          ),
          child: textWidget,
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.only(
        top: isHeading ? 16 : 6,
        bottom: isHeading ? 8 : 6,
      ),
      child: textWidget,
    );
  }

  Widget _buildEpubFooter(
    BuildContext context,
    EbookReaderViewModel vm,
    EbookDocument doc,
    ({Color bg, Color fg, Color subtle}) palette,
  ) {
    final l10n = AppLocalizations.of(context);
    final hasPrev = vm.currentChapterIndex > 0;
    final hasNext = vm.currentChapterIndex < doc.chapters.length - 1;
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: palette.bg,
          border: Border(
            top: BorderSide(color: palette.subtle.withValues(alpha: 0.25)),
          ),
        ),
        child: Row(
          children: <Widget>[
            TextButton.icon(
              onPressed: hasPrev
                  ? () {
                      unawaited(vm.previousChapter());
                      if (_scrollController.hasClients) {
                        _scrollController.jumpTo(0);
                      }
                    }
                  : null,
              icon: const Icon(Icons.chevron_left_rounded),
              label: Text(l10n.ebookReaderPreviousChapter),
            ),
            Expanded(
              child: Text(
                l10n.ebookReaderChapterProgress(
                  vm.currentChapterIndex + 1,
                  doc.chapters.length,
                ),
                textAlign: TextAlign.center,
                style: TextStyle(color: palette.subtle, fontSize: 12),
              ),
            ),
            TextButton.icon(
              onPressed: hasNext
                  ? () {
                      unawaited(vm.nextChapter());
                      if (_scrollController.hasClients) {
                        _scrollController.jumpTo(0);
                      }
                    }
                  : null,
              icon: const Icon(Icons.chevron_right_rounded),
              label: Text(l10n.ebookReaderNextChapter),
              iconAlignment: IconAlignment.end,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPdfFooter(
    BuildContext context,
    EbookReaderViewModel vm,
    ({Color bg, Color fg, Color subtle}) palette,
  ) {
    final l10n = AppLocalizations.of(context);
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: palette.bg,
          border: Border(
            top: BorderSide(color: palette.subtle.withValues(alpha: 0.25)),
          ),
        ),
        child: Text(
          l10n.ebookReaderPageProgress(vm.currentPage, vm.totalPages),
          textAlign: TextAlign.center,
          style: TextStyle(color: palette.subtle, fontSize: 12),
        ),
      ),
    );
  }
}
