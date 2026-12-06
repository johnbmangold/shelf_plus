import 'dart:ui' show DisplayFeatureType;

import 'package:material_ui/material_ui.dart';

/// Material 3 window width size classes used to adapt navigation, split panes,
/// and player layouts across phones, foldables, tablets, and desktops.
enum WindowSizeClass {
  /// Phone portrait (`width < 600dp`).
  compact,

  /// Foldables unfolded, small tablets portrait, phone landscape
  /// (`600dp <= width < 840dp`).
  medium,

  /// Tablets landscape, small desktop windows (`840dp <= width < 1200dp`).
  expanded,

  /// Large tablets and desktop displays (`width >= 1200dp`).
  large,
}

/// Breakpoint, foldable hinge, and responsive sizing helpers.
abstract final class AdaptiveLayout {
  /// Compact-to-medium breakpoint in logical pixels.
  static const double mediumBreakpoint = 600;

  /// Medium-to-expanded breakpoint in logical pixels.
  static const double expandedBreakpoint = 840;

  /// Width threshold for switching `NavigationRail` to its extended style.
  static const double extendedRailBreakpoint = 1024;

  /// Expanded-to-large breakpoint in logical pixels.
  static const double largeBreakpoint = 1200;

  /// Minimum available pane width required to render side-by-side split panes.
  static const double minSplitPaneAvailableWidth = 680;

  /// Maps a logical [width] to a Material 3 [WindowSizeClass].
  static WindowSizeClass sizeClassFromWidth(double width) {
    if (width >= largeBreakpoint) return WindowSizeClass.large;
    if (width >= expandedBreakpoint) return WindowSizeClass.expanded;
    if (width >= mediumBreakpoint) return WindowSizeClass.medium;
    return WindowSizeClass.compact;
  }

  /// Resolves the active [WindowSizeClass] for [context].
  static WindowSizeClass sizeClassOf(BuildContext context) =>
      sizeClassFromWidth(MediaQuery.sizeOf(context).width);

  /// Returns `true` on compact phone screens (`width < 600dp`).
  static bool isCompact(BuildContext context) =>
      sizeClassOf(context) == WindowSizeClass.compact;

  /// Returns `true` when root navigation should use a side `NavigationRail`.
  static bool useNavigationRail(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= mediumBreakpoint;

  /// Returns `true` when the side `NavigationRail` should render extended
  /// labels alongside icons.
  static bool useExtendedRail(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= extendedRailBreakpoint;

  /// Returns `true` when list/detail screens should render side-by-side panes.
  static bool useSplitPane(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= expandedBreakpoint;

  /// Returns `true` when the Full Player should use its side-by-side layout
  /// (landscape phones >= 600dp wide, foldables, tablets, and desktops).
  static bool useWidePlayer(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return size.width >= mediumBreakpoint &&
        (size.width > size.height || size.width >= expandedBreakpoint);
  }

  /// Returns the bounds of a vertical foldable hinge or fold splitting the
  /// viewport horizontally, or `null` when none is present.
  static Rect? verticalHingeBoundsOf(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    for (final feature in MediaQuery.displayFeaturesOf(context)) {
      if (feature.type != DisplayFeatureType.hinge &&
          feature.type != DisplayFeatureType.fold) {
        continue;
      }
      final bounds = feature.bounds;
      final isVertical = bounds.height > bounds.width;
      final splitsViewport = bounds.left > 0 && bounds.right < screenWidth;
      if (isVertical && splitsViewport) {
        return bounds;
      }
    }
    return null;
  }

  /// Computes the primary (left) pane width for split-pane layouts, aligning
  /// to a foldable's vertical hinge (translated into local pane coordinates)
  /// when present.
  static double splitPanePrimaryWidth(
    BuildContext context, {
    required double availableWidth,
    double defaultFraction = 0.42,
  }) {
    final safeAvailable = availableWidth < 0 ? 0.0 : availableWidth;
    final minPrimary = safeAvailable < 280.0 ? safeAvailable : 280.0;
    final maxPrimary = safeAvailable - 320.0 >= minPrimary
        ? safeAvailable - 320.0
        : minPrimary;
    final hinge = verticalHingeBoundsOf(context);
    if (hinge != null) {
      final screenWidth = MediaQuery.sizeOf(context).width;
      final leftInset = (screenWidth - safeAvailable).clamp(
        0.0,
        double.infinity,
      );
      final localHingeLeft = hinge.left - leftInset;
      return localHingeLeft.clamp(minPrimary, maxPrimary);
    }
    final upper = maxPrimary < 460.0 ? maxPrimary : 460.0;
    final lower = upper < 320.0 ? upper : 320.0;
    return (safeAvailable * defaultFraction).clamp(lower, upper);
  }
}

/// Centers [child] within [maxWidth] on medium/expanded/large screens while
/// acting as a zero-overhead pass-through on compact phone screens.
class AdaptiveCenteredBody extends StatelessWidget {
  /// Creates an [AdaptiveCenteredBody].
  const new({required this.child, this.maxWidth = 840, super.key});

  /// Content widget to constrain on wide screens.
  final Widget child;

  /// Maximum logical width on wide viewports.
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    if (AdaptiveLayout.isCompact(context)) {
      return child;
    }
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}
