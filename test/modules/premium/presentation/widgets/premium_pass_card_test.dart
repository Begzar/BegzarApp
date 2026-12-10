import 'package:begzar/core/theme/app_fonts.dart';
import 'package:begzar/core/theme/app_palette.dart';
import 'package:begzar/core/theme/app_theme.dart';
import 'package:begzar/l10n/app_localizations.dart';
import 'package:begzar/modules/premium/presentation/widgets/premium_pass_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/coloured_shadows.dart';

const _designSize = Size(393, 852);
const _plan = 'Premium';
const _tier = 'Basic';
const _username = 'someone';
const _status = 'Active';

/// A pass in English: by default for an account that has never paid, with the
/// plan in the corner and the tier tag opposite it.
Future<void> _pumpCard(
  WidgetTester tester, {
  PremiumPassTone tone = PremiumPassTone.open,
  String? statusLabel,
  ThemeData? theme,
}) async {
  await tester.pumpWidget(
    ScreenUtilInit(
      designSize: _designSize,
      builder: (context, _) => MaterialApp(
        theme: theme,
        locale: const Locale('en'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('en')],
        home: Scaffold(
          body: PremiumPassCard(
            tone: tone,
            planLabel: _plan,
            username: _username,
            statusLabel: statusLabel,
            tierLabel: statusLabel == null ? _tier : null,
            body: const SizedBox.shrink(),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

String? _familyOf(WidgetTester tester, String text) =>
    tester.widget<Text>(find.text(text)).style?.fontFamily;

void main() {
  group('PremiumPassCard', () {
    // The mono face is for readings. A plan name and a tier are words, set
    // in the body face like the plan badge in the app bar.
    testWidgets('should set the plan label in the body face', (tester) async {
      await _pumpCard(tester);

      expect(_familyOf(tester, _plan.toUpperCase()), isNot(AppFaces.mono));
    });

    testWidgets('should set the tier tag in the body face', (tester) async {
      await _pumpCard(tester);

      expect(_familyOf(tester, _tier.toUpperCase()), isNot(AppFaces.mono));
    });

    // A live pass is told by its rim and its status; a glow under the card
    // would be a halo on top.
    testWidgets('should draw a live pass without a glow', (tester) async {
      await _pumpCard(
        tester,
        tone: PremiumPassTone.entitled,
        statusLabel: _status,
      );

      expect(
        colouredShadowsUnder(tester, find.byType(PremiumPassCard)),
        isEmpty,
      );
    });

    // A username is a reading, so it keeps the mono face the labels lost.
    testWidgets('should keep the username in the mono face', (tester) async {
      await _pumpCard(tester);

      expect(_familyOf(tester, _username), AppFaces.mono);
    });

    // The pass is drawn on the page's own palette in either theme: no
    // artwork of its own that kept a dark mode on a light page.
    for (final (name, theme, ink) in [
      ('light', AppTheme.light(fontFamily: 'Roboto'), AppPalette.light.text),
      ('dark', AppTheme.dark(fontFamily: 'Roboto'), AppPalette.dark.text),
    ]) {
      testWidgets('should draw a live pass in the page ink on a $name page', (
        tester,
      ) async {
        await _pumpCard(
          tester,
          tone: PremiumPassTone.entitled,
          statusLabel: _status,
          theme: theme,
        );

        expect(tester.widget<Text>(find.text(_username)).style?.color, ink);
      });
    }

    // The days left and the date are read off the stub, under the
    // perforation, rather than set over the card.
    testWidgets('should show the stub\'s readings', (tester) async {
      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: _designSize,
          builder: (context, _) => const MaterialApp(
            home: Scaffold(
              body: PremiumPassCard(
                tone: PremiumPassTone.entitled,
                planLabel: _plan,
                username: _username,
                statusLabel: _status,
                stub: [
                  PremiumPassStat(
                    label: 'Days left',
                    value: '23',
                    figure: true,
                  ),
                  PremiumPassStat(label: 'Expires', value: 'Jan 2, 2027'),
                ],
              ),
            ),
          ),
        ),
      );

      expect(find.text('Days left'), findsOneWidget);
      expect(find.text('23'), findsOneWidget);
      expect(find.text('Jan 2, 2027'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    // Nothing on the pass moves on its own, so a screen holding it settles.
    testWidgets('should be at rest after its first frame', (tester) async {
      await _pumpCard(
        tester,
        tone: PremiumPassTone.entitled,
        statusLabel: _status,
      );

      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('should draw an open pass in the page ink on a light page', (
      tester,
    ) async {
      await _pumpCard(tester, theme: AppTheme.light(fontFamily: 'Roboto'));

      expect(
        tester.widget<Text>(find.text(_username)).style?.color,
        AppPalette.light.text,
      );
    });
  });
}
