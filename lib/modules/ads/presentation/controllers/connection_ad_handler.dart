import 'dart:async';

import 'package:begzar/core/services/analytics_service.dart';
import 'package:begzar/modules/ads/application/services/ad_manager.dart';
import 'package:begzar/modules/ads/data/repositories/ad_rotation_repository.dart';
import 'package:begzar/modules/ads/domain/ad_rotation.dart';
import 'package:begzar/modules/ads/domain/entities/advertisement.dart';
import 'package:begzar/modules/ads/presentation/ad_banner_prewarmer.dart';
import 'package:begzar/modules/ads/presentation/controllers/ad_skip_warning_notifier.dart';
import 'package:begzar/modules/ads/presentation/controllers/connection_ad_gate_notifier.dart';
import 'package:begzar/modules/ads/presentation/controllers/post_connect_ad_notifier.dart';
import 'package:begzar/modules/ads/presentation/controllers/premium_upsell_notifier.dart';
import 'package:begzar/modules/connection/domain/entities/connection_entity.dart';
import 'package:begzar/modules/connection/domain/enums/connection_status_enum.dart';
import 'package:begzar/modules/connection/presentation/controllers/connection_notifier.dart';
import 'package:begzar/modules/premium/presentation/controllers/premium_notifier.dart';
import 'package:begzar/modules/settings/presentation/controllers/settings_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Decides what a free user is shown at launch, after a connect and after a
/// failed one: an ad, the premium offer or nothing, taken in turns.
///
/// Reached through `connectionAdHandlerProvider`. It used to be a singleton
/// that took a `WidgetRef` on every call, which meant the gate could only run
/// while some particular widget was alive to lend it one; it holds the
/// container's own [Ref] now and needs nothing from its caller.
class ConnectionAdHandler {
  ConnectionAdHandler(
    this._ref,
    this._adManager,
    this._prewarmer,
    this._rotation,
    this._analytics,
  );

  final Ref _ref;
  final AdManager _adManager;
  final AdBannerPrewarmer _prewarmer;
  final AdRotationRepository _rotation;
  final AnalyticsService _analytics;

  /// The tunnel session an ad has already run for, identified by its start.
  ///
  /// The gate hangs off the transition into connected, and one tunnel can
  /// produce that transition more than once in a process: a health-check
  /// probe that briefly answers "down" and then "up" again lands right back on
  /// connected without the tunnel ever having dropped. One ad per connect
  /// means one ad per tunnel, so the session is what is remembered.
  DateTime? _gatedSession;

  /// True while a gate is running, so a second transition cannot stack a
  /// second overlay on the first.
  bool _running = false;

  /// Records [ad] as on screen, without holding the overlay up for it.
  void _recordViewed(
    Advertisement ad,
    PromotionSource source,
    PromotionSlot slot,
  ) {
    unawaited(
      _analytics.logPromotionViewed(
        promotionId: ad.id,
        promotionName: ad.title,
        source: source,
        slot: slot,
      ),
    );
  }

  /// Whether this user is shown ads and premium offers at all.
  ///
  /// A launch restore that has not landed yet reads as signed out, which
  /// would put an ad in front of a subscriber, so it is waited for.
  Future<bool> _appliesToUser() async {
    if (_ref.read(settingsProvider.notifier).shouldBlockAds) return false;
    await _ref.read(premiumProvider.notifier).ensureRestored();
    return !_ref.read(premiumProvider).hasActiveSubscription;
  }

  /// Whether an ad, a premium offer or the skipped-ad warning has the screen,
  /// or is about to. Only one of them ever does.
  bool get _screenTaken =>
      _running ||
      _ref.read(postConnectAdProvider) != null ||
      _ref.read(premiumUpsellProvider) != null ||
      _ref.read(adSkipWarningPendingProvider) ||
      _ref.read(adSkipWarningShowRequestProvider) ||
      _ref.read(adSkipWarningVisibleProvider);

  /// Counts this launch, and shows an ad on every other one.
  ///
  /// It has no wait: it can be closed at once, and leaving it costs nothing,
  /// because no connect is being paid for.
  ///
  /// Only an ad already stored is shown: asking for the list here would post
  /// a connect nobody made, so a fresh install's first launch shows none.
  /// [stillWelcome] is asked last, once everything slow has answered, because
  /// by then the user may have moved on to connecting.
  Future<void> showAdOnLaunch({required bool Function() stillWelcome}) async {
    if (!await _appliesToUser()) return;
    if (await _rotation.next(AdMoment.launch) != AdTurn.ad) return;

    await initialize();
    final ad = _adManager.preparedAd;
    if (ad == null || _screenTaken || !stillWelcome()) return;

    _running = true;
    try {
      final wait = _ref
          .read(postConnectAdProvider.notifier)
          .showAndWait(ad, slot: PromotionSlot.launch);
      _recordViewed(ad, PromotionSource.prepared, PromotionSlot.launch);
      await wait;
    } finally {
      _close();
      // Another for the connect, drawn from the list already held.
      await _adManager.prepareNextAd();
      unawaited(_warmNextBanner());
    }
  }

  /// Counts a connect that failed, and offers premium on every other one.
  /// Never an ad: there is no connection for it to have paid for.
  Future<void> showOfferAfterFailedConnect() async {
    if (!await _appliesToUser()) return;
    if (await _rotation.next(AdMoment.failedConnect) != AdTurn.upsell) return;
    if (_screenTaken) return;
    // A retry made meanwhile is what the user is looking at now.
    if (_ref.read(connectionProvider).status != ConnectionStatus.error) return;
    _ref.read(premiumUpsellProvider.notifier).show(PremiumUpsell.failedConnect);
  }

  /// Shows an ad after one connect and the premium offer after the next.
  ///
  /// An ad prepared ahead of time is painted straight away. Only when nothing
  /// is prepared — first launch, or a lapsed cache — does the shimmer shell
  /// stand in while the list is fetched.
  ///
  /// This is also the one place the promotions list is asked for, because that
  /// request is what the backend counts as a successful connect. It is made
  /// once the tunnel is up and before anything is on screen, whichever turn
  /// this is, so the count follows connects rather than ads.
  ///
  /// [connection] must be the state that just reached connected. A tunnel this
  /// app adopted rather than dialled is not a connect the user performed, so it
  /// is not gated — reopening the app on a live tunnel used to show an ad for a
  /// session that had already paid for one.
  Future<void> showAdAfterConnection(ConnectionEntity connection) async {
    if (connection.adopted) return;

    final session = connection.connectedAt;
    if (session != null && session == _gatedSession) return;
    _gatedSession = session;

    if (!await _appliesToUser()) return;

    // The connect is now real and nothing is on screen yet: the moment the
    // list request stands for. It is not awaited on the fast path — what it
    // answers is the ad the *next* connect will show, and this one already has
    // one prepared and warmed.
    final prepared = _adManager.preparedAd;
    final listRequest = _adManager.refreshLocalAds();
    final turn = await _rotation.next(AdMoment.connect);
    if (_screenTaken) return;

    if (turn == AdTurn.upsell) {
      // No wait runs for this tunnel, so none may be left written down: the
      // last one, if it was walked out on, would cost this tunnel instead.
      _ref.read(connectionAdGateProvider.notifier).complete();
      unawaited(listRequest.then((_) => _warmNextBanner()));
      await _offerOnceSettled(session);
      return;
    }

    _running = true;
    final adNotifier = _ref.read(postConnectAdProvider.notifier);
    try {
      if (prepared != null) {
        await _openTimed(prepared);
        return;
      }

      // Nothing prepared. The shimmer stands in until that same request
      // answers — a second one would post a second connect.
      final waitFuture = adNotifier.showLoadingAndWait();
      await listRequest;
      final fetched = _adManager.preparedAd;
      if (fetched == null) {
        adNotifier.dismiss();
        unawaited(_analytics.logPromotionUnavailable());
        return;
      }

      adNotifier.showContent(fetched, enforceWait: true);
      _ref
          .read(connectionAdGateProvider.notifier)
          .start(seconds: fetched.duration);
      _recordViewed(
        fetched,
        PromotionSource.fetched,
        PromotionSlot.postConnect,
      );
      await waitFuture;
    } catch (e) {
      adNotifier.dismiss();
    } finally {
      _close();
      unawaited(listRequest.then((_) => _warmNextBanner()));
    }
  }

  /// How long a connection is left to itself before the offer comes up over it.
  static const _offerDelay = Duration(seconds: 3);

  /// Makes the offer a moment after the connect, so the connection is seen to
  /// have come up first. Only over that same connection, [session]: one
  /// dropped or dialled again meanwhile has moved on from it.
  Future<void> _offerOnceSettled(DateTime? session) async {
    await Future<void>.delayed(_offerDelay);
    if (!_ref.mounted || _screenTaken) return;
    final connection = _ref.read(connectionProvider);
    if (!connection.isActive || connection.connectedAt != session) return;
    if (_ref.read(premiumProvider).hasActiveSubscription) return;
    _ref.read(premiumUpsellProvider.notifier).show(PremiumUpsell.connected);
  }

  /// Puts a prepared [ad] up with its wait running, until it is dismissed.
  Future<void> _openTimed(Advertisement ad) {
    _ref.read(connectionAdGateProvider.notifier).start(seconds: ad.duration);
    final wait = _ref
        .read(postConnectAdProvider.notifier)
        .showAndWait(ad, enforceWait: true);
    _recordViewed(ad, PromotionSource.prepared, PromotionSlot.postConnect);
    return wait;
  }

  void _close() {
    _running = false;
    _ref.read(connectionAdGateProvider.notifier).complete();
    _ref.read(postConnectAdProvider.notifier).dismiss();
  }

  /// Warm the next connect's banner while the tunnel is up, so the following
  /// overlay paints without a download. Best-effort; a failure leaves the
  /// banner to load on screen.
  ///
  /// Picks from the answer to this connect's list request rather than making
  /// one of its own, which is why it is chained onto that future: asking again
  /// here would post a second connect for the same tunnel.
  Future<void> _warmNextBanner() async {
    try {
      final next = _adManager.preparedAd;
      if (next != null) {
        await _prewarmer.warm(next);
      }
    } catch (_) {
      // Prefetch is best-effort.
    }
  }

  /// Initialize (delegates to AdManager, then warms the first banner)
  ///
  /// Run once: the launch's ad waits on the same run the bootstrap started.
  Future<void> initialize() => _initialization ??= _initialize();

  Future<void>? _initialization;

  Future<void> _initialize() async {
    await _adManager.initialize();
    final ad = _adManager.preparedAd;
    if (ad != null) {
      unawaited(_prewarmer.warm(ad));
    }
  }
}
