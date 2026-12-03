import 'package:begzar/l10n/app_localizations.dart';
import 'package:begzar/modules/scratchpad/presentation/controllers/scratchpad_notifier.dart';
import 'package:begzar/modules/scratchpad/presentation/screens/scratchpad_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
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
}
