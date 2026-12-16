/// The moments a free user may be shown something, each counted on its own.
enum AdMoment { launch, connect, failedConnect }

/// What one of those moments is spent on.
enum AdTurn { ad, upsell, nothing }

/// What the [count]th [moment], counted from one, shows.
///
/// Launches alternate an ad with nothing, and connects an ad with the premium
/// offer. A failed connect never shows an ad, and the offer waits for the
/// second one, so a single bad attempt is left alone.
AdTurn adTurnFor(AdMoment moment, int count) => switch ((moment, count.isOdd)) {
  (AdMoment.launch, true) || (AdMoment.connect, true) => AdTurn.ad,
  (AdMoment.connect, false) || (AdMoment.failedConnect, false) => AdTurn.upsell,
  (AdMoment.launch, false) || (AdMoment.failedConnect, true) => AdTurn.nothing,
};
