import 'package:begzar/l10n/app_localizations.dart';
import 'package:begzar/modules/connection/domain/entities/connection_entity.dart';
import 'package:begzar/modules/connection/domain/enums/connection_status_enum.dart';
import 'package:begzar/modules/main/presentation/widgets/connecting_words.dart';
import 'package:begzar/modules/main/presentation/widgets/connection_status_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

const _connecting = ConnectionEntity(status: ConnectionStatus.connecting);

Widget _home(ConnectionEntity connection, {String locale = 'en'}) =>
    ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (context, _) => MaterialApp(
        locale: Locale(locale),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: ConnectionStatusText(connection: connection)),
      ),
    );

/// The words on screen, two while one is replacing the other.
List<String> _shown(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(
      of: find.byType(ConnectingWords),
      matching: find.byType(Text),
    ),
  ))
    text.data!,
];

void main() {
  for (final locale in AppLocalizations.supportedLocales) {
    test('${locale.languageCode} has words of its own, each once', () {
      final words = ConnectingWords.of(lookupAppLocalizations(locale));

      expect(words.length, greaterThan(40));
      expect(words.toSet(), hasLength(words.length));
      expect(words.where((word) => word.trim() != word || word.isEmpty), []);
      // Longer ones would be shrunk to fit beside the rest.
      expect(words.where((word) => word.length > 18), []);
    });
  }

  testWidgets('a word is replaced by another every seven seconds', (
    tester,
  ) async {
    await tester.pumpWidget(_home(_connecting));
    await tester.pump(const Duration(seconds: 1));
    final first = _shown(tester).single;

    await tester.pump(const Duration(seconds: 5));
    expect(_shown(tester), [first]);

    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 300));
    expect(_shown(tester), hasLength(2), reason: 'one leaves as one arrives');

    await tester.pump(const Duration(seconds: 1));
    expect(_shown(tester).single, isNot(first));
  });

  testWidgets('a screen reader hears that it is connecting', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_home(_connecting));
    await tester.pump(const Duration(seconds: 1));

    expect(find.bySemanticsLabel('Connecting'), findsOneWidget);
    expect(find.bySemanticsLabel(_shown(tester).single), findsNothing);
    semantics.dispose();
  });

  testWidgets('the words go once the tunnel is up', (tester) async {
    await tester.pumpWidget(_home(_connecting));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(
      _home(
        ConnectionEntity(
          status: ConnectionStatus.connected,
          connectedAt: DateTime.now(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(ConnectingWords), findsNothing);
  });
}
