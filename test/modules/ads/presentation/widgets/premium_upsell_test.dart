import 'package:begzar/core/theme/app_fonts.dart';
import 'package:begzar/l10n/app_localizations.dart';
import 'package:begzar/modules/ads/presentation/controllers/ad_overlay_back_handler.dart';
import 'package:begzar/modules/ads/presentation/controllers/premium_upsell_notifier.dart';
import 'package:begzar/modules/ads/presentation/widgets/connection_overlays.dart';
import 'package:begzar/modules/premium/domain/purchase_region.dart';
import 'package:begzar/modules/premium/presentation/controllers/premium_purchase_launcher.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

class _RecordingLauncher implements PremiumPurchaseLauncher {
  int opened = 0;

  @override
  Future<bool> open({bool renewal = false}) async {
    opened++;
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The app's own faces: the test font is all square glyphs, so a label's width
/// in it says nothing about the label on a phone.
Future<void> _loadFaces() async {
  for (final family in ['Poppins', 'Geist', 'Estedad']) {
    final loader = FontLoader(family);
    for (final weight in ['Regular', 'Medium', 'SemiBold']) {
      loader.addFont(rootBundle.load('assets/fonts/$family-$weight.ttf'));
    }
    await loader.load();
  }
}

/// The premium offer a free user gets between ads.
void main() {
  setUpAll(_loadFaces);

  Future<(ProviderContainer, AppLocalizations, _RecordingLauncher)> pump(
    WidgetTester tester,
    PremiumUpsell upsell, {
    Locale locale = const Locale('en'),
  }) async {
    const design = Size(393, 852);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = design;
    addTearDown(tester.view.reset);
    final launcher = _RecordingLauncher();
    final container = ProviderContainer(
      overrides: [
        premiumPurchaseLauncherProvider.overrideWithValue(launcher),
        purchaseDestinationProvider.overrideWith(
          (ref) async => PurchaseDestination.telegramBot,
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: ScreenUtilInit(
          designSize: design,
          builder: (_, _) => MaterialApp(
            locale: locale,
            theme: ThemeData(fontFamily: appFontFamilyFor(locale)),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: const ConnectionOverlays(child: Scaffold()),
          ),
        ),
      ),
    );
    container.read(premiumUpsellProvider.notifier).show(upsell);
    await tester.pumpAndSettle();
    return (
      container,
      AppLocalizations.of(tester.element(find.byType(ConnectionOverlays))),
      launcher,
    );
  }

  testWidgets('Maybe Later closes it and opens nothing', (tester) async {
    final (container, l10n, launcher) = await pump(
      tester,
      PremiumUpsell.connected,
    );
    expect(find.text(l10n.upsellTitle), findsOneWidget);
    await tester.tap(find.text(l10n.upsellLater));
    await tester.pumpAndSettle();
    expect(container.read(premiumUpsellProvider), isNull);
    expect(launcher.opened, 0);
  });

  testWidgets('Upgrade closes it and opens the purchase', (tester) async {
    final (container, l10n, launcher) = await pump(
      tester,
      PremiumUpsell.failedConnect,
    );
    expect(find.text(l10n.upsellFailedTitle), findsOneWidget);
    await tester.tap(find.text(l10n.upsellUpgrade));
    await tester.pumpAndSettle();
    expect(container.read(premiumUpsellProvider), isNull);
    expect(launcher.opened, 1);
  });

  testWidgets('back closes it', (tester) async {
    final (container, _, _) = await pump(tester, PremiumUpsell.connected);
    final back = container.read(adOverlayBackHandlerProvider);
    expect(back.handleBack(), isTrue);
    expect(container.read(premiumUpsellProvider), isNull);
    expect(back.handleBack(), isFalse);
  });

  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets('its labels fit in ${locale.languageCode}', (tester) async {
      final (_, l10n, _) = await pump(
        tester,
        PremiumUpsell.connected,
        locale: locale,
      );
      expect(tester.takeException(), isNull);
      for (final label in [l10n.upsellUpgrade, l10n.upsellLater]) {
        final text = tester.renderObject(find.text(label));
        expect((text as dynamic).didExceedMaxLines, isFalse, reason: label);
      }
    });
  }
}
