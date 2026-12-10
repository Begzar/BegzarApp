import 'package:begzar/core/layout/television.dart';
import 'package:begzar/core/layout/television_phone_frame.dart';
import 'package:begzar/core/layout/wide_content_frame.dart';
import 'package:begzar/modules/ads/presentation/controllers/ad_overlay_back_handler.dart';
import 'package:begzar/modules/connection/presentation/controllers/other_vpn_notifier.dart';
import 'package:begzar/modules/main/presentation/controllers/bottom_nav_visibility_notifier.dart';
import 'package:begzar/modules/main/presentation/controllers/selected_tab_notifier.dart';
import 'package:begzar/modules/main/presentation/controllers/sign_in_handoff.dart';
import 'package:begzar/modules/main/presentation/observers/bottom_nav_modal_observer.dart';
import 'package:begzar/modules/main/presentation/screens/main_screen.dart';
import 'package:begzar/modules/main/presentation/widgets/nav_bar.dart';
import 'package:begzar/modules/main/presentation/widgets/other_vpn_alerts.dart';
import 'package:begzar/modules/premium/presentation/screens/premium_screen.dart';
import 'package:begzar/modules/settings/presentation/screens/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// The three tabs and the bar that switches them.
///
/// Each tab keeps its own [Navigator] inside an [IndexedStack], so switching
/// tabs preserves where the user was in each one.
class RootScreen extends ConsumerStatefulWidget {
  const RootScreen({super.key});

  @override
  ConsumerState<RootScreen> createState() => _RootScreenState();
}

class _RootScreenState extends ConsumerState<RootScreen> with SignInHandoff {
  final _navigatorKeys = {
    homeIndex: GlobalKey<NavigatorState>(),
    premiumIndex: GlobalKey<NavigatorState>(),
    settingIndex: GlobalKey<NavigatorState>(),
  };

  /// One observer per tab: a modal opened in one tab must not be counted
  /// against another's navigator.
  late final _modalObservers = {
    for (final index in _navigatorKeys.keys) index: BottomNavModalObserver(ref),
  };

  /// The rail's seats on a TV, by tab index.
  late final _railFocus = {
    for (final index in _navigatorKeys.keys)
      index: FocusNode(debugLabel: 'rail-$index'),
  };

  @override
  void dispose() {
    for (final node in _railFocus.values) {
      node.dispose();
    }
    super.dispose();
  }

  /// Which way the rail lies from the content: the screen's start edge.
  TraversalDirection get _towardRail =>
      Directionality.of(context) == TextDirection.rtl
      ? TraversalDirection.right
      : TraversalDirection.left;

  TraversalDirection get _towardContent =>
      _towardRail == TraversalDirection.left
      ? TraversalDirection.right
      : TraversalDirection.left;

  /// Sends the remote from the rail into the tab that is showing: back to
  /// what it last had focus on there, or else to the tab's first control.
  void _focusContent() {
    final scope =
        _navigatorKeys[ref.read(selectedTabProvider)]!.currentState?.focusNode;
    if (scope == null) return;
    FocusNode node = scope;
    while (node is FocusScopeNode && node.focusedChild != null) {
      node = node.focusedChild!;
    }
    // A node that skips traversal is the page's own, not a control the user
    // left; a tab that never had a control focused remembers only that.
    if (node is! FocusScopeNode &&
        node.canRequestFocus &&
        !node.skipTraversal) {
      node.requestFocus();
      return;
    }
    scope.traversalDescendants
        .where((candidate) => candidate is! FocusScopeNode)
        .firstOrNull
        ?.requestFocus();
  }

  /// Sends the remote from a tab's edge to the rail, onto the tab showing.
  /// Not while the rail is hidden under a sheet or dialog that has the screen.
  void _focusRail() {
    if (ref.read(hideBottomNavProvider)) return;
    _railFocus[ref.read(selectedTabProvider)]!.requestFocus();
  }

  /// Back pops within the current tab first, and only then returns to home.
  /// On home, back leaves the app.
  ///
  /// Anything covering the whole app answers first. The ad overlays are painted
  /// above the router, where a `PopScope` of their own would register with no
  /// route and never fire, so this route's is the only one the press reaches —
  /// and a press aimed at an overlay must not move the tabs underneath it.
  void _handleBack() {
    if (ref.read(adOverlayBackHandlerProvider).handleBack()) return;

    final selected = ref.read(selectedTabProvider);
    final navigator = _navigatorKeys[selected]!.currentState!;

    if (navigator.canPop()) {
      navigator.pop();
      return;
    }

    if (selected != homeIndex) {
      ref.read(selectedTabProvider.notifier).select(homeIndex);
      return;
    }

    // This scope never lets a pop through, so leaving the app is asked for.
    SystemNavigator.pop();
  }

  void _selectTab(int index) {
    ref.read(selectedTabProvider.notifier).select(index);
    // Entering the premium tab re-asks the server what the subscription is
    // worth, so the card is never showing a stale answer.
    if (index == premiumIndex) PremiumScreen.refreshOnEnter(ref);
  }

  /// Raises what the other-VPN check found, over whichever tab is showing:
  /// the home dial asks before a connect, and the premium list before it
  /// measures a server.
  void _listenForOtherVpn() {
    ref.listen(otherVpnProvider, (previous, next) {
      if (next == null) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        showOtherVpnAlert(context, ref, next.verdict);
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    listenForSignInHandoff();
    _listenForOtherVpn();

    final keyboardVisible = MediaQuery.of(context).viewInsets.bottom > 0;
    final hideBottomNav = ref.watch(hideBottomNavProvider);
    final selected = ref.watch(selectedTabProvider);
    final television = ref.watch(isTelevisionProvider);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        body: Stack(
          children: [
            // Each tab is a navigator of its own, and the arrows move focus
            // only within one, so on a TV the edge toward the rail is where
            // the remote crosses over.
            Actions(
              actions: {
                if (television)
                  DirectionalFocusIntent: _HandOffAtEdge(
                    edge: () => _towardRail,
                    onEdge: _focusRail,
                  ),
              },
              child: IndexedStack(
                index: selected,
                children: [
                  _tab(homeIndex, const MainScreen()),
                  _tab(premiumIndex, const PremiumScreen()),
                  _tab(settingIndex, const SettingsScreen()),
                ],
              ),
            ),
            // The bar floats over the tabs, so it hides for anything that
            // needs the room: a keyboard, or a modal covering the screen.
            if (television && !hideBottomNav)
              PositionedDirectional(
                top: 0,
                bottom: 0,
                start: NavBar.bottomInset.w,
                child: Actions(
                  actions: {
                    DirectionalFocusIntent: _HandOffAtEdge(
                      edge: () => _towardContent,
                      onEdge: _focusContent,
                      // Toward the content always means into the tab, never
                      // to whatever control of it happens to be nearest.
                      atEdgeOnly: true,
                    ),
                  },
                  child: NavBar(
                    selected: selected,
                    onSelect: _selectTab,
                    axis: Axis.vertical,
                    focusNodes: _railFocus,
                  ),
                ),
              )
            else if (!keyboardVisible && !hideBottomNav)
              Positioned(
                bottom:
                    NavBar.bottomInset.w + MediaQuery.paddingOf(context).bottom,
                left: 0,
                right: 0,
                child: NavBar(selected: selected, onSelect: _selectTab),
              ),
          ],
        ),
      ),
    );
  }

  Widget _tab(int index, Widget child) {
    final navigator = Navigator(
      key: _navigatorKeys[index],
      observers: [_modalObservers[index]!],
      pages: [
        MaterialPage(
          key: ValueKey('tab-$index-${child.runtimeType}'),
          child: child,
        ),
      ],
      onDidRemovePage: (page) {
        // Single-page tab navigator; the parent rebuilds `pages`.
      },
    );
    if (!ref.watch(isTelevisionProvider)) {
      return WideContentFrame(child: navigator);
    }
    return TelevisionPhoneFrame(child: navigator);
  }
}

/// Moves focus the way the arrows do, and past [edge] hands it to [onEdge]:
/// the arrows alone stop at the edge of a navigator.
class _HandOffAtEdge extends Action<DirectionalFocusIntent> {
  _HandOffAtEdge({
    required this.edge,
    required this.onEdge,
    this.atEdgeOnly = false,
  });

  final TraversalDirection Function() edge;
  final VoidCallback onEdge;

  /// Whether a press toward [edge] always hands over, rather than first
  /// looking for something nearer that way.
  final bool atEdgeOnly;

  @override
  void invoke(DirectionalFocusIntent intent) {
    final focus = FocusManager.instance.primaryFocus;
    if (focus == null) return;
    // A text field's arrows move its caret, as the default action leaves them.
    if (intent.ignoreTextFields && focus.context?.widget is EditableText) {
      return;
    }
    final toward = intent.direction == edge();
    if (toward && atEdgeOnly) return onEdge();
    if (focus.focusInDirection(intent.direction)) return;
    if (toward) return onEdge();
    _scrollPast(focus, intent.direction);
  }

  /// Past the last control up or down, the list scrolls on by most of a
  /// screen: rows that take no focus, a settings page's version row and the
  /// note under it, are otherwise out of a remote's reach, because only focus
  /// moving scrolls a list.
  static void _scrollPast(FocusNode focus, TraversalDirection direction) {
    final context = focus.context;
    if (context == null) return;
    final step = switch (direction) {
      TraversalDirection.down => 1.0,
      TraversalDirection.up => -1.0,
      _ => 0.0,
    };
    if (step == 0) return;
    final scrollable = Scrollable.maybeOf(context, axis: Axis.vertical);
    if (scrollable == null) return;
    final position = scrollable.position;
    final target = (position.pixels + step * position.viewportDimension * 0.8)
        .clamp(position.minScrollExtent, position.maxScrollExtent);
    if (target == position.pixels) return;
    position.animateTo(
      target,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOutCubic,
    );
  }
}
