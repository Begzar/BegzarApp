import 'package:begzar/l10n/app_localizations.dart';
import 'package:begzar/modules/scratchpad/domain/entities/source_kind.dart';
import 'package:begzar/modules/scratchpad/presentation/controllers/scratchpad_notifier.dart';
import 'package:begzar/modules/scratchpad/presentation/scratchpad_labels.dart';
import 'package:begzar/modules/scratchpad/presentation/screens/scratchpad_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:begzar/core/data/local/secure_storage/flutter_secure_storage_provider.dart';

import '../../support/memory_keyed_storage.dart';

Widget _app(ProviderContainer container, Locale locale) {
  return UncontrolledProviderScope(
    container: container,
    child: ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (context, _) => MaterialApp(
        locale: locale,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('en'), Locale('fa')],
        home: const ScratchpadScreen(),
      ),
    ),
  );
}

void main() {
  for (final locale in const [Locale('en'), Locale('fa')]) {
    testWidgets('the pages and sheets lay out in ${locale.languageCode}', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 2400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final container = ProviderContainer(
        overrides: [
          flutterSecureStorageProvider.overrideWithValue(MemoryKeyedStorage()),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(_app(container, locale));
      await tester.pumpAndSettle();

      // Without a subscription it starts on; the switch turns it off and on.
      expect(container.read(scratchpadProvider).enabled, isTrue);
      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();
      expect(container.read(scratchpadProvider).enabled, isFalse);
      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();
      expect(container.read(scratchpadProvider).enabled, isTrue);

      // A chain opens its path.
      final l10n = lookupAppLocalizations(locale);
      await tester.tap(find.textContaining('MASQUE').first);
      await tester.pumpAndSettle();
      expect(find.byType(ReorderableListView), findsOneWidget);

      // Its MASQUE hop opens its options; a custom profile asks for keys.
      await tester.tap(find.text('MASQUE').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(l10n.choiceCustom));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.choiceCustom));
      await tester.pumpAndSettle();
      expect(find.text(l10n.optionPrivateKey), findsOneWidget);
      await tester.tap(find.text(l10n.scratchpadDone));
      await tester.pumpAndSettle();

      // Anything can follow MASQUE, so another hop can still be added.
      expect(find.text(l10n.scratchpadAddHop), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  group('New chain', () {
    Future<ProviderContainer> openNew(WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 2400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final container = ProviderContainer(
        overrides: [
          flutterSecureStorageProvider.overrideWithValue(MemoryKeyedStorage()),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(_app(container, const Locale('en')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.text(
          lookupAppLocalizations(const Locale('en')).scratchpadAddChain,
        ),
      );
      await tester.pumpAndSettle();
      return container;
    }

    IconButton tick(WidgetTester tester) => tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Iconsax.tick_circle_copy),
    );

    testWidgets('should add nothing when the page is left unconfirmed', (
      tester,
    ) async {
      final container = await openNew(tester);
      final before = container.read(scratchpadProvider).chains.length;
      expect(container.read(scratchpadProvider).draft, isNotNull);
      // Nothing to confirm without a hop.
      expect(tick(tester).onPressed, isNull);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(container.read(scratchpadProvider).draft, isNull);
      expect(container.read(scratchpadProvider).chains.length, before);
    });

    testWidgets('should add the chain once it is confirmed', (tester) async {
      final container = await openNew(tester);
      final l10n = lookupAppLocalizations(const Locale('en'));
      final before = container.read(scratchpadProvider).chains.length;

      await tester.tap(find.text(l10n.scratchpadAddHop));
      await tester.pumpAndSettle();
      final warp = find.text(SourceKind.warp.label(l10n));
      await tester.scrollUntilVisible(
        warp,
        100,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(warp.last);
      await tester.pumpAndSettle();
      expect(container.read(scratchpadProvider).chains.length, before);

      await tester.tap(
        find.widgetWithIcon(IconButton, Iconsax.tick_circle_copy),
      );
      await tester.pumpAndSettle();
      final profile = container.read(scratchpadProvider);
      expect(profile.draft, isNull);
      expect(profile.chains.length, before + 1);
      expect(profile.chains.last.hops.single.kind, SourceKind.warp);
      // Back on the list.
      expect(find.byType(ScratchpadScreen), findsOneWidget);
      expect(
        find.widgetWithIcon(IconButton, Iconsax.tick_circle_copy),
        findsNothing,
      );
    });
  });
}
