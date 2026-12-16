import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What the premium offer follows, which decides its wording.
enum PremiumUpsell { connected, failedConnect }

/// The premium offer on screen, or null for none.
class PremiumUpsellNotifier extends Notifier<PremiumUpsell?> {
  @override
  PremiumUpsell? build() => null;

  void show(PremiumUpsell upsell) => state = upsell;

  void hide() => state = null;
}

final premiumUpsellProvider =
    NotifierProvider<PremiumUpsellNotifier, PremiumUpsell?>(
      PremiumUpsellNotifier.new,
    );
