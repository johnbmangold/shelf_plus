import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shelf_plus/core/theme/shelf_theme_tokens.dart';
import 'package:shelf_plus/features/library/domain/library_models.dart';
import 'package:shelf_plus/features/player/presentation/listening_queue_controller.dart';
import 'package:shelf_plus/l10n/generated/app_localizations.dart';

/// Modal bottom sheet for inspecting, reordering, and clearing the Up Next
/// listening queue.
class ListeningQueueSheet extends StatelessWidget {
  /// Creates a [ListeningQueueSheet].
  const new({
    required this.queueController,
    required this.onPlayItem,
    this.nextInSeriesPreview,
    super.key,
  });

  /// Controller managing the persisted Up Next queue.
  final ListeningQueueController queueController;

  /// Callback invoked when tapping a queued book to play it immediately.
  final Future<void> Function(String itemId) onPlayItem;

  /// Optional preview of the next book in the active series when auto-play
  /// next in series is enabled and the queue is empty.
  final BookSummary? nextInSeriesPreview;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final tokens = context.shelfTokens;

    return SafeArea(
      child: ListenableBuilder(
        listenable: queueController,
        builder: (context, _) {
          final items = queueController.items;
          return ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.7,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 12, 8),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          l10n.queueTitle,
                          style: theme.textTheme.titleLarge,
                        ),
                      ),
                      if (items.isNotEmpty)
                        TextButton(
                          key: const Key('queue_clear_button'),
                          onPressed: () => unawaited(queueController.clear()),
                          child: Text(l10n.queueClear),
                        ),
                    ],
                  ),
                ),
                if (items.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          Icons.queue_music_rounded,
                          size: 40,
                          color: tokens.subtleMetaText,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          l10n.queueEmptyTitle,
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l10n.queueEmptySubtitle,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: tokens.subtleMetaText,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        if (nextInSeriesPreview != null) ...<Widget>[
                          const SizedBox(height: 16),
                          Card(
                            child: ListTile(
                              leading: const Icon(Icons.auto_awesome_rounded),
                              title: Text(l10n.queueAutoPlayNextLabel),
                              subtitle: Text(nextInSeriesPreview!.title),
                              onTap: () {
                                Navigator.of(context).pop();
                                unawaited(onPlayItem(nextInSeriesPreview!.id));
                              },
                            ),
                          ),
                        ],
                      ],
                    ),
                  )
                else
                  Flexible(
                    child: ReorderableListView.builder(
                      shrinkWrap: true,
                      itemCount: items.length,
                      onReorderItem: (oldIndex, newIndex) => unawaited(
                        queueController.reorder(
                          oldIndex,
                          newIndex > oldIndex ? newIndex + 1 : newIndex,
                        ),
                      ),
                      itemBuilder: (context, index) {
                        final book = items[index];
                        return ListTile(
                          key: ValueKey<String>('queue_item_${book.id}'),
                          leading: ReorderableDragStartListener(
                            index: index,
                            child: const Icon(Icons.drag_handle_rounded),
                          ),
                          title: Text(
                            book.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            book.authorsDisplay,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: IconButton(
                            key: Key('queue_remove_${book.id}'),
                            tooltip: l10n.queueRemoveTooltip,
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () =>
                                unawaited(queueController.removeAt(index)),
                          ),
                          onTap: () {
                            Navigator.of(context).pop();
                            unawaited(queueController.removeAt(index));
                            unawaited(onPlayItem(book.id));
                          },
                        );
                      },
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
