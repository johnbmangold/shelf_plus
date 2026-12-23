import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelf_plus/core/database/app_database.dart';
import 'package:shelf_plus/core/network/abs_api_client.dart';
import 'package:shelf_plus/core/theme/shelf_theme_tokens.dart';
import 'package:shelf_plus/features/auth/presentation/auth_controller.dart';
import 'package:shelf_plus/features/stats/domain/listening_stats.dart';
import 'package:shelf_plus/features/stats/presentation/stats_view_model.dart';
import 'package:shelf_plus/l10n/generated/app_localizations.dart';

/// Dashboard displaying listening time, daily/weekly streaks, activity chart,
/// and recent listening sessions.
class StatsScreen extends StatefulWidget {
  /// Creates a [StatsScreen].
  const new({
    required this.apiClient,
    required this.database,
    required this.authController,
    required this.bookDetailRouteBuilder,
    super.key,
  });

  /// Audiobookshelf API client.
  final AbsApiClient apiClient;

  /// Local Drift database for offline fallback.
  final AppDatabase database;

  /// Active auth controller providing the current server session.
  final AuthController authController;

  /// Builds the route path for opening a book detail page.
  final String Function(String itemId) bookDetailRouteBuilder;

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  StatsViewModel? _viewModel;

  @override
  void initState() {
    super.initState();
    final session = widget.authController.session;
    if (session != null) {
      final vm = StatsViewModel(
        apiClient: widget.apiClient,
        database: widget.database,
        session: session,
      );
      _viewModel = vm;
      unawaited(vm.load());
    }
  }

  @override
  void dispose() {
    _viewModel?.dispose();
    super.dispose();
  }

  static String _formatDuration(double seconds) {
    final totalMinutes = (seconds / 60).round();
    if (totalMinutes < 60) return '${totalMinutes}m';
    final hours = totalMinutes ~/ 60;
    final mins = totalMinutes % 60;
    return mins == 0 ? '${hours}h' : '${hours}h ${mins}m';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final tokens = context.shelfTokens;
    final vm = _viewModel;

    if (vm == null) {
      return Scaffold(appBar: AppBar(title: Text(l10n.statsTitle)));
    }

    return ListenableBuilder(
      listenable: vm,
      builder: (context, _) {
        final stats = vm.stats;
        return Scaffold(
          appBar: AppBar(
            title: Text(l10n.statsTitle),
            actions: <Widget>[
              IconButton(
                key: const Key('stats_refresh_button'),
                tooltip: l10n.homeSyncTooltip,
                onPressed: vm.isLoading ? null : () => unawaited(vm.load()),
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          body: stats == null
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: vm.load,
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      16,
                      16,
                      16 + MediaQuery.paddingOf(context).bottom,
                    ),
                    children: <Widget>[
                      if (stats.isOfflineFallback) ...<Widget>[
                        Card(
                          color: theme.colorScheme.secondaryContainer,
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: <Widget>[
                                Icon(
                                  Icons.cloud_off_rounded,
                                  size: 18,
                                  color: theme.colorScheme.onSecondaryContainer,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    l10n.statsOfflineNotice,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme
                                          .colorScheme
                                          .onSecondaryContainer,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      GridView.count(
                        crossAxisCount: 2,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        childAspectRatio: 1.6,
                        children: <Widget>[
                          _StatKpiCard(
                            key: const Key('stats_total_time_card'),
                            label: l10n.statsTotalTime,
                            value: _formatDuration(stats.totalTimeSec),
                            icon: Icons.headphones_rounded,
                          ),
                          _StatKpiCard(
                            key: const Key('stats_today_card'),
                            label: l10n.statsToday,
                            value: _formatDuration(stats.todaySec),
                            icon: Icons.today_rounded,
                          ),
                          _StatKpiCard(
                            key: const Key('stats_streak_card'),
                            label: l10n.statsCurrentStreak,
                            value: l10n.statsDaysCount(stats.currentStreakDays),
                            subtitle: l10n.statsLongestStreak(
                              stats.longestStreakDays,
                            ),
                            icon: Icons.local_fire_department_rounded,
                          ),
                          _StatKpiCard(
                            key: const Key('stats_finished_card'),
                            label: l10n.statsBooksFinished,
                            value: '${stats.finishedBooksCount}',
                            icon: Icons.check_circle_outline_rounded,
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              l10n.statsActivityTitle,
                              style: theme.textTheme.titleMedium,
                            ),
                          ),
                          SegmentedButton<bool>(
                            key: const Key('stats_range_toggle'),
                            showSelectedIcon: false,
                            segments: <ButtonSegment<bool>>[
                              ButtonSegment<bool>(
                                value: false,
                                label: Text(l10n.statsRange7Days),
                              ),
                              ButtonSegment<bool>(
                                value: true,
                                label: Text(l10n.statsRange30Days),
                              ),
                            ],
                            selected: <bool>{vm.show30Days},
                            onSelectionChanged: (sel) =>
                                vm.setShow30Days(sel.first),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: _ActivityBarChart(
                            points: vm.show30Days
                                ? stats.last30Days
                                : stats.last7Days,
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        l10n.statsRecentSessions,
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      if (stats.recentSessions.isEmpty)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Text(
                              l10n.statsNoSessions,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: tokens.subtleMetaText,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      else
                        Card(
                          child: Column(
                            children: <Widget>[
                              for (final session in stats.recentSessions)
                                ListTile(
                                  leading: const Icon(Icons.history_rounded),
                                  title: Text(
                                    session.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  subtitle: session.author != null
                                      ? Text(
                                          session.author!,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        )
                                      : null,
                                  trailing: Text(
                                    _formatDuration(session.timeListeningSec),
                                    style: theme.textTheme.labelMedium,
                                  ),
                                  onTap: () => unawaited(
                                    context.push(
                                      widget.bookDetailRouteBuilder(
                                        session.libraryItemId,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
        );
      },
    );
  }
}

class _StatKpiCard extends StatelessWidget {
  const new({
    required this.label,
    required this.value,
    required this.icon,
    this.subtitle,
    super.key,
  });

  final String label;
  final String value;
  final IconData icon;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = context.shelfTokens;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(icon, size: 18, color: theme.colorScheme.primary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    label,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: tokens.subtleMetaText,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(value, style: theme.textTheme.headlineSmall),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: tokens.subtleMetaText,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ActivityBarChart extends StatelessWidget {
  const new({required this.points});

  final List<DailyListeningPoint> points;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    var maxSec = 0.0;
    for (final p in points) {
      if (p.seconds > maxSec) maxSec = p.seconds;
    }
    final ceiling = maxSec > 0 ? maxSec : 1.0;

    return SizedBox(
      height: 120,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          for (final point in points)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: <Widget>[
                    Expanded(
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: FractionallySizedBox(
                          heightFactor: (point.seconds / ceiling).clamp(
                            0.04,
                            1.0,
                          ),
                          child: Container(
                            decoration: BoxDecoration(
                              color: point.seconds > 0
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (points.length <= 7) ...<Widget>[
                      const SizedBox(height: 6),
                      Text(
                        '${point.date.day}',
                        style: theme.textTheme.labelSmall,
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
